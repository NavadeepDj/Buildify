import 'package:buildify_flutter/providers/registered_devices_provider.dart';
import 'package:buildify_flutter/services/registered_devices_service.dart';
import 'package:buildify_flutter/widgets/registered_device_list.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

RegisteredDevice row(String id, String name, String platform, {int? seconds}) =>
    RegisteredDevice(
      id: id,
      name: name,
      platform: platform,
      revoked: false,
      lastHeartbeat: seconds == null ? null : DateTime.utc(2026),
      remaining: seconds == null ? null : Duration(seconds: seconds),
      elapsed: Stopwatch()..start(),
    );

void main() {
  final rows = [
    row(
      'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',
      'My laptop',
      'windows',
      seconds: 60,
    ),
    row(
      'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb',
      'V2141',
      'android',
      seconds: 60,
    ),
    row(
      'cccccccc-cccc-4ccc-8ccc-cccccccccccc',
      'Old laptop',
      'windows',
      seconds: -1,
    ),
    row('dddddddd-dddd-4ddd-8ddd-dddddddddddd', 'Unseen phone', 'android'),
  ];

  testWidgets(
    'Connected shows both platforms; history shows offline and unknown',
    (tester) async {
      Future<void> mount(bool history) async {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              registeredDevicesProvider(
                'owner',
              ).overrideWith((ref) async => rows),
            ],
            child: MaterialApp(
              home: Scaffold(
                body: SingleChildScrollView(
                  child: RegisteredDeviceList(owner: 'owner', history: history),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
      }

      await mount(false);
      expect(find.text('My laptop'), findsOneWidget);
      expect(find.text('V2141'), findsOneWidget);
      expect(find.text('Connected'), findsNWidgets(2));
      expect(find.text('Old laptop'), findsNothing);
      await mount(true);
      expect(find.text('My laptop'), findsNothing);
      expect(find.text('Old laptop'), findsOneWidget);
      expect(find.text('Offline'), findsOneWidget);
      expect(find.text('Status unknown'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'missing backend gives an explicit message without fabricated devices',
    (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            registeredDevicesProvider('owner').overrideWith(
              (ref) async =>
                  throw const DeviceListFailure(
                    'Device status service needs an update.',
                  ),
            ),
          ],
          child: const MaterialApp(
            home: Scaffold(
              body: RegisteredDeviceList(owner: 'owner', history: false),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.text('Device status service needs an update.'),
        findsOneWidget,
      );
      expect(find.text('Connected'), findsNothing);
      await tester.pumpWidget(const SizedBox());
    },
  );
}
