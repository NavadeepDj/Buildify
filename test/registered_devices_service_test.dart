import 'dart:convert';

import 'package:buildify_flutter/services/registered_devices_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'helpers/management_fixtures.dart';

const pcId = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';
const phoneId = 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb';

Map<String, Object?> device(
  String id,
  String platform, {
  bool revoked = false,
  int? seconds = 60,
}) => {
  'id': id,
  'display_name': platform == 'windows' ? 'My laptop' : 'V2141',
  'platform': platform,
  'status': revoked ? 'revoked' : 'active',
  'last_heartbeat_at':
      seconds == null
          ? null
          : DateTime.utc(
            2100,
          ).subtract(Duration(seconds: 90 - seconds)).toIso8601String(),
  'online_until':
      seconds == null || revoked
          ? null
          : DateTime.utc(
            2100,
          ).add(Duration(seconds: seconds)).toIso8601String(),
};

http.Response page(List<Map<String, Object?>> devices, {String? next}) =>
    http.Response(
      jsonEncode({
        'request_id': requestId,
        'data': {
          'server_time': DateTime.utc(2100).toIso8601String(),
          'devices': devices,
          'next_cursor': next,
        },
      }),
      200,
      headers: {'x-request-id': requestId},
    );

void main() {
  test(
    'reads registered Windows and Android with server-relative presence',
    () async {
      final sessions = FakeSessions();
      final service = RegisteredDevicesService(
        config: config,
        sessions: sessions,
        clientFactory:
            () => MockClient((request) async {
              expect(request.url.path, '/functions/v1/management/v1/devices');
              expect(request.url.queryParameters, isEmpty);
              expect(
                request.headers['Authorization'],
                'Bearer synthetic-first',
              );
              expect(request.followRedirects, false);
              return page([
                device(pcId, 'windows'),
                device(phoneId, 'android', seconds: -1),
              ]);
            }),
      );
      final rows = await service.fetch(userA);
      expect(rows[0].name, 'My laptop');
      expect(rows[0].presence, DevicePresence.online);
      expect(rows[1].presence, DevicePresence.offline);
    },
  );

  test('unknown and revoked devices cannot appear connected', () async {
    final service = RegisteredDevicesService(
      config: config,
      sessions: FakeSessions(),
      clientFactory:
          () => MockClient(
            (_) async => page([
              device(pcId, 'windows', seconds: null),
              device(phoneId, 'android', revoked: true),
            ]),
          ),
    );
    final rows = await service.fetch(userA);
    expect(rows.map((r) => r.presence), [
      DevicePresence.unknown,
      DevicePresence.revoked,
    ]);
  });

  test(
    'monotonic expiry does not need a new catalog sync or device wall clock',
    () async {
      final elapsed = Stopwatch()..start();
      final row = RegisteredDevice(
        id: pcId,
        name: 'Laptop',
        platform: 'windows',
        revoked: false,
        lastHeartbeat: DateTime.utc(2100),
        remaining: const Duration(milliseconds: 1),
        elapsed: elapsed,
      );
      await Future<void>.delayed(const Duration(milliseconds: 5));
      expect(row.presence, DevicePresence.offline);
    },
  );

  test('paginates by stable device ID without owner selectors', () async {
    var calls = 0;
    final service = RegisteredDevicesService(
      config: config,
      sessions: FakeSessions(),
      clientFactory:
          () => MockClient((request) async {
            calls++;
            if (calls == 1) return page([device(pcId, 'windows')], next: pcId);
            expect(request.url.queryParameters, {'after': pcId});
            return page([device(phoneId, 'android')]);
          }),
    );
    expect(await service.fetch(userA), hasLength(2));
    expect(calls, 2);
  });

  test(
    'rejects stale account results and never reads a foreign account',
    () async {
      final sessions = FakeSessions();
      final service = RegisteredDevicesService(
        config: config,
        sessions: sessions,
        clientFactory:
            () => MockClient((_) async {
              sessions.current = null;
              return page([device(pcId, 'windows')]);
            }),
      );
      await expectLater(
        service.fetch(userB),
        throwsA(isA<DeviceListFailure>()),
      );
      await expectLater(
        service.fetch(userA),
        throwsA(isA<DeviceListFailure>()),
      );
    },
  );

  test('401 refreshes once; repeated rejection requires sign-in', () async {
    var calls = 0;
    final sessions = FakeSessions();
    final service = RegisteredDevicesService(
      config: config,
      sessions: sessions,
      clientFactory:
          () => MockClient((_) async {
            calls++;
            return http.Response('private-provider-details', 401);
          }),
    );
    await expectLater(service.fetch(userA), throwsA(isA<DeviceListFailure>()));
    expect(calls, 2);
    expect(sessions.reads, [false, true]);
  });

  test(
    'missing endpoint, rate limits and provider errors never become fake empty lists',
    () async {
      for (final status in [404, 405, 429, 500]) {
        final service = RegisteredDevicesService(
          config: config,
          sessions: FakeSessions(),
          clientFactory:
              () => MockClient(
                (_) async => http.Response('private-provider-details', status),
              ),
        );
        await expectLater(
          service.fetch(userA),
          throwsA(
            isA<DeviceListFailure>().having(
              (e) => e.message,
              'redacted',
              isNot(contains('private-provider-details')),
            ),
          ),
        );
      }
    },
  );

  test(
    'rejects duplicate identities, invalid deadlines, cursors and oversized responses',
    () async {
      final responses = [
        page([device(pcId, 'windows'), device(pcId, 'windows')]),
        page([device(pcId, 'windows', seconds: 200)]),
        page([device(pcId, 'linux')]),
        page([device(pcId, 'windows')], next: phoneId),
        http.Response('x' * 140000, 200),
      ];
      for (final response in responses) {
        final service = RegisteredDevicesService(
          config: config,
          sessions: FakeSessions(),
          clientFactory: () => MockClient((_) async => response),
        );
        await expectLater(
          service.fetch(userA),
          throwsA(isA<DeviceListFailure>()),
        );
      }
    },
  );
}
