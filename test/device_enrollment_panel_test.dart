import 'dart:async';

import 'package:buildify_flutter/services/device_enrollment_service.dart';
import 'package:buildify_flutter/services/management_account_service.dart';
import 'package:buildify_flutter/services/management_api_config.dart';
import 'package:buildify_flutter/widgets/device_enrollment_panel.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _Sessions implements ManagementSessionSource {
  @override
  bool isCurrentUser(String id) => true;
  @override
  Future<ManagementSession?> read({bool refresh = false}) async => null;
}

class _Service extends DeviceEnrollmentService {
  _Service()
    : super(
        config: ManagementApiConfig(
          baseUri: Uri.parse('https://example.test/functions/v1/management'),
          publicKey: 'test',
        ),
        sessions: _Sessions(),
        platform: DeviceEnrollmentPlatform.android,
      );

  LocalDeviceEnrollment state = LocalDeviceEnrollment.none;
  Completer<String>? action;
  String? submittedName;
  bool storageFailure = false;

  @override
  Future<LocalDeviceEnrollment> localState(String owner) async {
    if (storageFailure) throw const DeviceEnrollmentFailure('storage');
    return state;
  }

  @override
  Future<String> verifyOrRegister(String owner, String displayName) async {
    submittedName = displayName;
    final result = await action!.future;
    state = LocalDeviceEnrollment.saved;
    return result;
  }

  @override
  Future<void> revoke(String owner) async {
    await action!.future;
    state = LocalDeviceEnrollment.none;
  }
}

void main() {
  Widget panel(_Service service, {String owner = 'owner'}) => ProviderScope(
    key: ValueKey(owner),
    overrides: [deviceEnrollmentServiceProvider.overrideWithValue(service)],
    child: MaterialApp(
      home: Scaffold(body: DeviceEnrollmentPanel(owner: owner)),
    ),
  );

  testWidgets('pending retry keeps name locked and verifies only after reply', (
    tester,
  ) async {
    final service = _Service()..state = LocalDeviceEnrollment.pending;
    service.action = Completer<String>();
    await tester.pumpWidget(panel(service));
    await tester.pumpAndSettle();
    expect(find.textContaining('name cannot change'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
    await tester.tap(find.text('Retry registration'));
    await tester.pump();
    expect(service.submittedName, 'Android device');
    expect(find.text('Retrying…'), findsOneWidget);
    expect(
      tester.widget<OutlinedButton>(find.byType(OutlinedButton)).onPressed,
      isNull,
    );
    service.action!.complete('device-id');
    await tester.pumpAndSettle();
    expect(find.textContaining('Verified by the server'), findsOneWidget);
    await tester.pumpWidget(panel(service, owner: 'second'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Verified by the server'), findsNothing);
    expect(find.textContaining('Verify its credential'), findsOneWidget);
  });

  testWidgets(
    'saved credentials require verification and storage failure disables actions',
    (tester) async {
      final service = _Service()..state = LocalDeviceEnrollment.saved;
      await tester.pumpWidget(panel(service));
      await tester.pumpAndSettle();
      expect(find.text('Verify device'), findsOneWidget);
      expect(find.textContaining('Verified by the server'), findsNothing);
      service.storageFailure = true;
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(panel(service));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Secure credential storage is unavailable'),
        findsOneWidget,
      );
      expect(
        tester.widget<OutlinedButton>(find.byType(OutlinedButton)).onPressed,
        isNull,
      );
    },
  );

  testWidgets('failed registration keeps the pending record and offers retry', (
    tester,
  ) async {
    final service = _Service();
    service.action = Completer<String>();
    await tester.pumpWidget(panel(service));
    await tester.pumpAndSettle();
    expect(find.text('Register this device'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'My phone');
    await tester.tap(find.text('Register this device'));
    await tester.pump();
    expect(find.text('Registering…'), findsOneWidget);
    service.state = LocalDeviceEnrollment.pending;
    service.action!.completeError(
      const DeviceEnrollmentFailure(
        'Could not reach the enrollment service. Try again.',
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Could not reach the enrollment service'),
      findsOneWidget,
    );
    expect(find.text('Retry registration'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
    service.action = Completer<String>()..complete('device-id');
    await tester.tap(find.text('Retry registration'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Verified by the server'), findsOneWidget);
  });

  testWidgets('revocation changes the view only after acknowledgement', (
    tester,
  ) async {
    final service = _Service()..state = LocalDeviceEnrollment.saved;
    service.action = Completer<String>();
    await tester.pumpWidget(panel(service));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Revoke registration'));
    await tester.pump();
    expect(find.text('Verify device'), findsOneWidget);
    expect(find.text('Revoking…'), findsOneWidget);
    expect(find.text('Register this device'), findsNothing);
    expect(
      tester
          .widget<TextButton>(find.widgetWithText(TextButton, 'Revoking…'))
          .onPressed,
      isNull,
    );
    service.action!.complete('acknowledged');
    await tester.pumpAndSettle();
    expect(find.text('Register this device'), findsOneWidget);
    expect(find.text('Device registration revoked.'), findsOneWidget);
  });
}
