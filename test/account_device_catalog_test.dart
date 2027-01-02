import 'package:buildify_flutter/providers/device_catalog_provider.dart';
import 'package:buildify_flutter/providers/registered_devices_provider.dart';
import 'package:buildify_flutter/widgets/account_device_catalog.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'distinguishes repeated names and clears selection on account change',
    (tester) async {
      final synced = DateTime.utc(2026, 12, 9, 12);
      const first = 'e7bea941-19a0-4e96-84cd-ed13939fe98a';
      const second = '42dc8231-324e-42dd-b721-09b4be5a3812';
      final overrides = [
        registeredDevicesProvider('owner-a').overrideWith((ref) async => []),
        registeredDevicesProvider('owner-b').overrideWith((ref) async => []),
        catalogDevicesProvider('owner-a').overrideWith(
          (ref) async => [
            (id: first, name: 'V2141', platform: 'android', synced: synced),
            (id: second, name: 'V2141', platform: 'android', synced: synced),
          ],
        ),
        catalogProjectsProvider((
          accountId: 'owner-a',
          deviceId: first,
        )).overrideWith((ref) async => [(id: 'project-a', name: 'Private A')]),
        catalogDevicesProvider('owner-b').overrideWith(
          (ref) async => [
            (
              id: first,
              name: 'Other phone',
              platform: 'android',
              synced: synced,
            ),
          ],
        ),
        catalogProjectsProvider((
          accountId: 'owner-b',
          deviceId: first,
        )).overrideWith((ref) async => [(id: 'project-b', name: 'Private B')]),
      ];

      Widget screen(String owner) => ProviderScope(
        overrides: overrides,
        child: MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: AccountDeviceCatalog(accountId: owner),
            ),
          ),
        ),
      );

      await tester.pumpWidget(screen('owner-a'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('No devices are currently reporting'),
        findsOneWidget,
      );
      expect(find.text('V2141'), findsNothing);
      await tester.tap(find.text('History'));
      await tester.pumpAndSettle();
      expect(find.text('V2141'), findsNWidgets(2));
      expect(find.textContaining('Device ID: e7bea941-19a0'), findsOneWidget);
      expect(find.textContaining('Device ID: 42dc8231-324e'), findsOneWidget);
      expect(find.byTooltip('Full device ID: $first'), findsOneWidget);
      expect(
        find.textContaining('not a connection or disconnection time'),
        findsOneWidget,
      );

      await tester.tap(find.text('V2141').first);
      await tester.pumpAndSettle();
      expect(find.text('Private A'), findsOneWidget);

      await tester.pumpWidget(screen('owner-b'));
      await tester.pumpAndSettle();
      expect(find.text('Private A'), findsNothing);
      expect(find.text('Private B'), findsNothing);
      expect(find.text('Other phone'), findsNothing);
      await tester.tap(find.text('History'));
      await tester.pumpAndSettle();
      expect(find.text('Other phone'), findsOneWidget);
      expect(find.textContaining('Device ID:'), findsNothing);
      await tester.tap(find.text('Other phone'));
      await tester.pumpAndSettle();
      expect(find.text('Private B'), findsOneWidget);
    },
  );
}
