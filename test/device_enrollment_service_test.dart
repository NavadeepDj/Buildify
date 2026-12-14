import 'dart:convert';

import 'package:buildify_flutter/services/device_enrollment_service.dart';
import 'package:buildify_flutter/services/management_account_service.dart';
import 'package:buildify_flutter/services/management_api_config.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const _owner = '11111111-1111-4111-8111-111111111111';
const _other = '22222222-2222-4222-8222-222222222222';
const _device = '33333333-3333-4333-8333-333333333333';
const _request = '44444444-4444-4444-8444-444444444444';

class _Sessions implements ManagementSessionSource {
  String owner = _owner;

  @override
  bool isCurrentUser(String id) => id == owner;

  @override
  Future<ManagementSession?> read({bool refresh = false}) async =>
      ManagementSession(userId: owner, accessToken: 'owner-token');
}

http.Response _response(int status, Map<String, Object?> data) => http.Response(
  jsonEncode({'data': data, 'request_id': _request}),
  status,
  headers: {'x-request-id': _request},
);

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('test.device-enrollment-storage');
  final values = <String, String>{};
  late _Sessions sessions;
  late bool rejectWrite;

  setUp(() {
    values.clear();
    sessions = _Sessions();
    rejectWrite = false;
    binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
      call,
    ) async {
      final scope = call.arguments['scope'] as String;
      switch (call.method) {
        case 'read':
          return values[scope];
        case 'write':
          if (!rejectWrite) values[scope] = call.arguments['value'] as String;
        case 'delete':
          values.remove(scope);
      }
      return null;
    });
  });

  tearDown(
    () =>
        binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, null),
  );

  DeviceEnrollmentService service(
    MockClientHandler handler, {
    DeviceEnrollmentPlatform platform = DeviceEnrollmentPlatform.android,
  }) => DeviceEnrollmentService(
    config: ManagementApiConfig(
      baseUri: Uri.parse('https://test.supabase.co/functions/v1/management'),
      publicKey: 'publishable',
    ),
    sessions: sessions,
    platform: platform,
    storage: channel,
    clientFactory: () => MockClient(handler),
  );

  test(
    'a failed secure-storage read-back stops enrollment before network access',
    () async {
      rejectWrite = true;
      final client = service(
        (_) async => throw StateError('unexpected request'),
      );
      await expectLater(
        client.verifyOrRegister(_owner, 'Second phone'),
        throwsA(
          isA<DeviceEnrollmentFailure>().having(
            (error) => error.message,
            'message',
            contains('secure credential storage'),
          ),
        ),
      );
      expect(values, isEmpty);
    },
  );

  test('pilot access and missing route give distinct feedback', () async {
    for (final status in [403, 404]) {
      values.clear();
      final client = service((_) async => _response(status, {}));
      await expectLater(
        client.verifyOrRegister(_owner, 'Android device'),
        throwsA(
          isA<DeviceEnrollmentFailure>().having(
            (error) => error.message,
            'message',
            contains(
              status == 403
                  ? 'account is not enabled'
                  : 'endpoint is unavailable',
            ),
          ),
        ),
      );
      expect(await client.localState(_owner), LocalDeviceEnrollment.pending);
    }
  });

  test(
    'presence never enrolls implicitly and uses only the stored device credential',
    () async {
      var calls = 0;
      final client = service((request) async {
        calls++;
        expect(request.method, 'POST');
        expect(request.url.path, '/functions/v1/management/v1/agent/heartbeat');
        expect(request.body, isEmpty);
        expect(
          request.headers['Authorization'],
          startsWith('Bearer hny_device_$_device.'),
        );
        expect(
          request.headers['Authorization'],
          isNot(contains('owner-token')),
        );
        final now = DateTime.utc(2026, 12, 14);
        return _response(200, {
          'id': _device,
          'server_time': now.toIso8601String(),
          'online_until':
              now.add(const Duration(seconds: 90)).toIso8601String(),
        });
      });
      expect(await client.heartbeat(_owner), false);
      expect(calls, 0);
      values['test.supabase.co_$_owner'] = jsonEncode({
        'enrollmentId': _request,
        'name': 'Windows PC',
        'secret': 'A' * 43,
        'deviceId': _device,
      });
      expect(await client.heartbeat(_owner), true);
      expect(calls, 1);
      sessions.owner = _other;
      await expectLater(
        client.heartbeat(_owner),
        throwsA(isA<DeviceEnrollmentFailure>()),
      );
      expect(calls, 1);
    },
  );

  for (final platform in DeviceEnrollmentPlatform.values) {
    test(
      '${platform.name}: retry after restart preserves the saved credential',
      () async {
        String? staged;
        var enrollments = 0;
        Future<http.Response> handler(http.Request request) async {
          final path = request.url.path;
          if (path.endsWith('/v1/devices')) {
            expect(request.headers['authorization'], 'Bearer owner-token');
            expect(values, hasLength(1));
            final entry =
                jsonDecode(values.values.single) as Map<String, dynamic>;
            final payload = jsonDecode(request.body) as Map<String, dynamic>;
            expect(payload['platform'], platform.name);
            expect(payload['credential_secret'], entry['secret']);
            expect(payload['enrollment_id'], entry['enrollmentId']);
            expect(payload['display_name'], 'Second phone');
            staged ??= request.body;
            expect(request.body, staged);
            if (++enrollments == 1) {
              throw const FormatException('lost response');
            }
            return _response(201, {
              'id': _device,
              'enrollment_id': entry['enrollmentId'],
              'platform': platform.name,
              'status': 'active',
              'credential_version': 1,
            });
          }
          if (path.endsWith('/v1/agent/device')) {
            final entry =
                jsonDecode(values.values.single) as Map<String, dynamic>;
            expect(entry['deviceId'], _device);
            expect(
              request.headers['authorization'],
              'Bearer hny_device_$_device.${entry['secret']}',
            );
            return _response(200, {
              'id': _device,
              'credential_version': 1,
              'protocol_version': 'v1',
            });
          }
          expect(path, endsWith('/v1/devices/$_device/revoke'));
          expect(request.headers['authorization'], 'Bearer owner-token');
          return _response(200, {'id': _device, 'status': 'revoked'});
        }

        DeviceEnrollmentService reopened() =>
            service(handler, platform: platform);
        await expectLater(
          reopened().verifyOrRegister(_owner, 'Second phone'),
          throwsA(isA<DeviceEnrollmentFailure>()),
        );
        expect(
          await reopened().localState(_owner),
          LocalDeviceEnrollment.pending,
        );
        expect(
          await reopened().verifyOrRegister(_owner, 'Ignored edit'),
          _device,
        );
        expect(
          await reopened().localState(_owner),
          LocalDeviceEnrollment.saved,
        );
        expect(await reopened().verifyOrRegister(_owner, ''), _device);
        expect(enrollments, 2);
        sessions.owner = _other;
        expect(await reopened().localState(_other), LocalDeviceEnrollment.none);
        await expectLater(
          reopened().verifyOrRegister(_owner, 'Second phone'),
          throwsA(isA<DeviceEnrollmentFailure>()),
        );
        sessions.owner = _owner;
        await reopened().revoke(_owner);
        expect(values, isEmpty);
      },
    );
  }
}
