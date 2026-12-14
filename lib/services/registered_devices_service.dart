import 'dart:convert';

import 'package:http/http.dart' as http;

import 'management_account_service.dart';
import 'management_api_config.dart';

enum DevicePresence { online, offline, unknown, revoked }

class RegisteredDevice {
  RegisteredDevice({
    required this.id,
    required this.name,
    required this.platform,
    required this.revoked,
    required this.lastHeartbeat,
    required this.remaining,
    required this.elapsed,
  });
  final String id;
  final String name;
  final String platform;
  final bool revoked;
  final DateTime? lastHeartbeat;
  final Duration? remaining;
  final Stopwatch elapsed;

  DevicePresence get presence {
    if (revoked) return DevicePresence.revoked;
    if (lastHeartbeat == null || remaining == null) {
      return DevicePresence.unknown;
    }
    return elapsed.elapsed < remaining!
        ? DevicePresence.online
        : DevicePresence.offline;
  }
}

class DeviceListFailure implements Exception {
  const DeviceListFailure(this.message);
  final String message;
  @override
  String toString() => message;
}

class RegisteredDevicesService {
  RegisteredDevicesService({
    required this.config,
    required this.sessions,
    this.clientFactory = http.Client.new,
  });
  final ManagementApiConfig config;
  final ManagementSessionSource sessions;
  final http.Client Function() clientFactory;
  static final _uuid = RegExp(
    r'^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
    caseSensitive: false,
  );

  Future<List<RegisteredDevice>> fetch(String owner) async {
    final items = <RegisteredDevice>[];
    final seen = <String>{};
    String? cursor;
    for (var page = 0; page < 100; page++) {
      // Subtract request latency with a monotonic clock; a slow response must
      // not extend a device's server-issued online deadline.
      final elapsed = Stopwatch()..start();
      Map<String, dynamic>? data;
      for (var attempt = 0; attempt < 2; attempt++) {
        final session = await sessions.read(refresh: attempt == 1);
        if (session == null ||
            session.userId != owner ||
            !sessions.isCurrentUser(owner)) {
          throw const DeviceListFailure('Sign in again to see devices.');
        }
        final client = clientFactory();
        try {
          final request =
              http.Request(
                  'GET',
                  config.baseUri.replace(
                    path: '${config.baseUri.path}/v1/devices',
                    queryParameters: cursor == null ? null : {'after': cursor},
                  ),
                )
                ..followRedirects = false
                ..headers.addAll({
                  'Authorization': 'Bearer ${session.accessToken}',
                  'apikey': config.publicKey,
                  'Accept': 'application/json',
                });
          data = await (() async {
            final response = await client.send(request);
            if (response.statusCode == 401 && attempt == 0) {
              await response.stream.drain<void>();
              return null;
            }
            if (response.statusCode == 401) {
              throw const DeviceListFailure('Sign in again to see devices.');
            }
            if (response.statusCode == 404 || response.statusCode == 405) {
              throw const DeviceListFailure(
                'The device status service needs an update. Existing phone history is still available.',
              );
            }
            if (response.statusCode == 429) {
              throw const DeviceListFailure(
                'Too many device requests. Wait a moment and refresh.',
              );
            }
            if (response.statusCode != 200) {
              throw const DeviceListFailure(
                'Could not load device status. Check your connection and refresh.',
              );
            }
            final bytes = <int>[];
            await for (final chunk in response.stream) {
              if (bytes.length + chunk.length > 131072) {
                throw const FormatException();
              }
              bytes.addAll(chunk);
            }
            final envelope =
                jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
            final id = envelope['request_id'];
            if (id is! String ||
                !_uuid.hasMatch(id) ||
                response.headers['x-request-id'] != id) {
              throw const FormatException();
            }
            return envelope['data'] as Map<String, dynamic>;
          })().timeout(const Duration(seconds: 12));
          if (!sessions.isCurrentUser(owner)) {
            throw const DeviceListFailure('Account changed. Refresh devices.');
          }
          if (data != null) break;
        } on DeviceListFailure {
          rethrow;
        } catch (_) {
          throw const DeviceListFailure(
            'Could not load device status. Check your connection and refresh.',
          );
        } finally {
          client.close();
        }
      }
      if (data == null) {
        throw const DeviceListFailure('Sign in again to see devices.');
      }
      try {
        final serverTime = DateTime.parse(data['server_time'] as String);
        final rows = data['devices'] as List;
        if (rows.length > 100) throw const FormatException();
        for (final row in rows) {
          final id = row['id'] as String;
          final name = row['display_name'] as String;
          final platform = row['platform'] as String;
          final status = row['status'];
          if (!_uuid.hasMatch(id) ||
              !seen.add(id) ||
              name.trim().isEmpty ||
              name.runes.length > 80 ||
              !{'android', 'windows'}.contains(platform) ||
              !{'active', 'revoked'}.contains(status)) {
            throw const FormatException();
          }
          final last =
              row['last_heartbeat_at'] == null
                  ? null
                  : DateTime.parse(row['last_heartbeat_at'] as String);
          final until =
              row['online_until'] == null
                  ? null
                  : DateTime.parse(row['online_until'] as String);
          if ((last == null && until != null) ||
              (until != null && until.difference(last!).inSeconds != 90)) {
            throw const FormatException();
          }
          final remaining = until?.difference(serverTime);
          if (remaining != null && remaining > const Duration(seconds: 90)) {
            throw const FormatException();
          }
          items.add(
            RegisteredDevice(
              id: id,
              name: name,
              platform: platform,
              revoked: status == 'revoked',
              lastHeartbeat: last,
              remaining: remaining,
              elapsed: elapsed,
            ),
          );
        }
        final next = data['next_cursor'];
        if (next == null) return items;
        if (next is! String ||
            !_uuid.hasMatch(next) ||
            next == cursor ||
            rows.isEmpty ||
            rows.last['id'] != next) {
          throw const FormatException();
        }
        cursor = next;
      } catch (_) {
        throw const DeviceListFailure(
          'The device service returned an invalid response. Refresh to retry.',
        );
      }
    }
    throw const DeviceListFailure(
      'Too many devices to load. Contact the service administrator.',
    );
  }
}
