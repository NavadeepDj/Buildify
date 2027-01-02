import 'dart:convert';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:uuid/uuid.dart';

import 'management_account_service.dart';
import 'management_api_config.dart';

const _uuid =
    r'[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}';
final _uuidPattern = RegExp('^$_uuid\$');
final _secretPattern = RegExp(r'^[A-Za-z0-9_-]{42}[AEIMQUYcgkosw048]$');

class DeviceEnrollmentFailure implements Exception {
  const DeviceEnrollmentFailure(this.message, {this.statusCode});
  final String message;
  final int? statusCode;
}

enum LocalDeviceEnrollment { none, pending, saved }

enum DeviceEnrollmentPlatform {
  android('Android device'),
  windows('Windows PC');

  const DeviceEnrollmentPlatform(this.defaultName);
  final String defaultName;
}

class DeviceEnrollmentService {
  DeviceEnrollmentService({
    required this.config,
    required this.sessions,
    required this.platform,
    this.storage = const MethodChannel('buildify.ai/device-enrollment-storage'),
    this.clientFactory = http.Client.new,
  });

  final ManagementApiConfig config;
  final ManagementSessionSource sessions;
  final DeviceEnrollmentPlatform platform;
  final MethodChannel storage;
  final http.Client Function() clientFactory;
  bool _busy = false;

  /// Only an explicitly enrolled device can publish presence. Never enroll as
  /// a side effect of opening the app or reading its device list.
  Future<bool> heartbeat(String owner) async {
    final scope = _scope(owner);
    final record = await _read(scope);
    if (record?.deviceId == null) return false;
    _scope(owner);
    final data = await _request(
      'POST',
      '/v1/agent/heartbeat',
      'hny_device_${record!.deviceId}.${record.secret}',
      expected: 200,
      deviceCredential: true,
    );
    _scope(owner);
    final now = DateTime.tryParse(data['server_time'] as String? ?? '');
    final until = DateTime.tryParse(data['online_until'] as String? ?? '');
    if (data['id'] != record.deviceId ||
        now == null ||
        until == null ||
        until.difference(now).inSeconds != 90) {
      throw _invalidResponse;
    }
    return true;
  }

  Future<LocalDeviceEnrollment> localState(String owner) async {
    final scope = _scope(owner);
    final record = await _read(scope);
    if (record == null) return LocalDeviceEnrollment.none;
    return record.deviceId == null
        ? LocalDeviceEnrollment.pending
        : LocalDeviceEnrollment.saved;
  }

  Future<String> verifyOrRegister(String owner, String displayName) =>
      _exclusive(() async {
        final scope = _scope(owner);
        final session = await sessions.read();
        if (session == null || session.userId != owner) throw _signIn;
        var record = await _read(scope);
        if (record == null) {
          final name = displayName.trim();
          if (name.isEmpty ||
              name.runes.length > 80 ||
              RegExp(r'[\x00-\x1f\x7f]').hasMatch(name)) {
            throw const DeviceEnrollmentFailure(
              'Enter a device name up to 80 characters.',
            );
          }
          final random = Random.secure();
          record = _EnrollmentRecord(
            const Uuid().v4(),
            name,
            base64UrlEncode(
              List.generate(32, (_) => random.nextInt(256)),
            ).replaceAll('=', ''),
          );
          await _save(scope, record);
        }
        _scope(owner);
        if (record.deviceId == null) {
          final data = await _request(
            'POST',
            '/v1/devices',
            session.accessToken,
            expected: 201,
            json: {
              'enrollment_id': record.enrollmentId,
              'display_name': record.name,
              'platform': platform.name,
              'protocol_version': 'v1',
              'capabilities': <String>[],
              'credential_secret': record.secret,
            },
          );
          final id = data['id'];
          if (id is! String ||
              !_uuidPattern.hasMatch(id) ||
              data['enrollment_id'] != record.enrollmentId ||
              data['platform'] != platform.name ||
              data['status'] != 'active' ||
              data['credential_version'] != 1) {
            throw _invalidResponse;
          }
          _scope(owner);
          final bound = _EnrollmentRecord(
            record.enrollmentId,
            record.name,
            record.secret,
            id,
          );
          await _save(scope, bound, previous: record);
          record = bound;
        }
        _scope(owner);
        final id = record.deviceId!;
        final data = await _request(
          'GET',
          '/v1/agent/device',
          'hny_device_$id.${record.secret}',
          expected: 200,
          deviceCredential: true,
        );
        if (data['id'] != id ||
            data['credential_version'] != 1 ||
            data['protocol_version'] != 'v1') {
          throw _invalidResponse;
        }
        _scope(owner);
        return id;
      });

  Future<void> revoke(String owner) => _exclusive(() async {
    final scope = _scope(owner);
    final record = await _read(scope);
    if (record == null || record.deviceId == null) return;
    final id = record.deviceId!;
    final session = await sessions.read();
    if (session == null || session.userId != owner) throw _signIn;
    _scope(owner);
    final data = await _request(
      'POST',
      '/v1/devices/$id/revoke',
      session.accessToken,
      expected: 200,
    );
    if (data['id'] != id || data['status'] != 'revoked') throw _invalidResponse;
    await _storage<void>('delete', scope, expected: record.encode());
  });

  String _scope(String owner) {
    if (!_uuidPattern.hasMatch(owner) || !sessions.isCurrentUser(owner)) {
      throw _signIn;
    }
    return '${config.baseUri.host}_$owner';
  }

  Future<T> _exclusive<T>(Future<T> Function() operation) async {
    if (_busy) {
      throw const DeviceEnrollmentFailure(
        'An enrollment action is already running.',
      );
    }
    _busy = true;
    try {
      return await operation();
    } finally {
      _busy = false;
    }
  }

  Future<_EnrollmentRecord?> _read(String scope) async {
    final raw = await _storage<String>('read', scope);
    if (raw == null) return null;
    try {
      final data = jsonDecode(raw) as Map<String, dynamic>;
      final enrollmentId = data['enrollmentId'] as String;
      final name = data['name'] as String;
      final secret = data['secret'] as String;
      final id = data['deviceId'] as String?;
      if (_uuidPattern.hasMatch(enrollmentId) &&
          _secretPattern.hasMatch(secret) &&
          name.isNotEmpty &&
          (id == null || _uuidPattern.hasMatch(id))) {
        return _EnrollmentRecord(enrollmentId, name, secret, id);
      }
    } catch (_) {
      // Keep unreadable state intact rather than create a second enrollment.
    }
    throw _storageFailure;
  }

  Future<void> _save(
    String scope,
    _EnrollmentRecord record, {
    _EnrollmentRecord? previous,
  }) async {
    final value = record.encode();
    await _storage<void>(
      'write',
      scope,
      value: value,
      expected: previous?.encode(),
    );
    if (await _storage<String>('read', scope) != value) throw _storageFailure;
  }

  Future<T?> _storage<T>(
    String method,
    String scope, {
    String? value,
    String? expected,
  }) async {
    try {
      return await storage.invokeMethod<T>(method, {
        'scope': scope,
        if (value != null) 'value': value,
        if (expected != null) 'expected': expected,
      });
    } catch (_) {
      throw _storageFailure;
    }
  }

  Future<Map<String, dynamic>> _request(
    String method,
    String path,
    String token, {
    required int expected,
    bool deviceCredential = false,
    Map<String, dynamic>? json,
  }) async {
    final client = clientFactory();
    try {
      return await (() async {
        final request =
            http.Request(
                method,
                config.baseUri.replace(path: '${config.baseUri.path}$path'),
              )
              ..followRedirects = false
              ..headers.addAll({
                'Authorization': 'Bearer $token',
                'apikey': config.publicKey,
                'Accept': 'application/json',
              });
        if (json != null) {
          request.body = jsonEncode(json);
          request.headers['Content-Type'] = 'application/json';
        }
        final response = await client.send(request);
        switch (response.statusCode) {
          case 401:
            throw deviceCredential
                ? const DeviceEnrollmentFailure(
                  'The stored credential is no longer accepted. Revoke this registration to start again.',
                  statusCode: 401,
                )
                : _signIn;
          case 403:
            throw const DeviceEnrollmentFailure(
              'This account is not enabled for the device enrollment pilot. Ask the pilot backend owner to enable it.',
              statusCode: 403,
            );
          case 404:
            throw const DeviceEnrollmentFailure(
              'The device enrollment endpoint is unavailable in this build.',
              statusCode: 404,
            );
          case 409:
            throw const DeviceEnrollmentFailure(
              'This enrollment could not be resumed. The saved credential was kept.',
            );
          case 429:
            throw const DeviceEnrollmentFailure(
              'Too many requests. Wait a moment and retry.',
            );
        }
        if (response.statusCode != expected) throw _unavailable;
        final bytes = <int>[];
        await for (final chunk in response.stream) {
          if (bytes.length + chunk.length > 8192) throw _invalidResponse;
          bytes.addAll(chunk);
        }
        try {
          final envelope =
              jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
          final requestId = envelope['request_id'];
          if (requestId is! String ||
              !_uuidPattern.hasMatch(requestId) ||
              response.headers['x-request-id'] != requestId) {
            throw _invalidResponse;
          }
          return envelope['data'] as Map<String, dynamic>;
        } catch (_) {
          throw _invalidResponse;
        }
      })().timeout(const Duration(seconds: 12));
    } on DeviceEnrollmentFailure {
      rethrow;
    } catch (_) {
      throw _unavailable;
    } finally {
      client.close();
    }
  }
}

class _EnrollmentRecord {
  const _EnrollmentRecord(
    this.enrollmentId,
    this.name,
    this.secret, [
    this.deviceId,
  ]);
  final String enrollmentId;
  final String name;
  final String secret;
  final String? deviceId;

  String encode() => jsonEncode({
    'enrollmentId': enrollmentId,
    'name': name,
    'secret': secret,
    'deviceId': deviceId,
  });
}

const _signIn = DeviceEnrollmentFailure(
  'Sign in again to manage device enrollment.',
);
const _unavailable = DeviceEnrollmentFailure(
  'Could not reach the enrollment service. Try again.',
);
const _invalidResponse = DeviceEnrollmentFailure(
  'The enrollment service returned an invalid response.',
);
const _storageFailure = DeviceEnrollmentFailure(
  'The device could not access its secure credential storage.',
);
