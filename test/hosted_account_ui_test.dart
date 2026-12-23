import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:buildify_flutter/pages/hosted_account_page.dart';
import 'package:buildify_flutter/providers/hosted_account_provider.dart';
import 'package:buildify_flutter/services/hosted_account_service.dart';

class FakeAccountService implements AccountService {
  FakeAccountService({this.isConfigured = true, this.currentAccount});
  final changes = StreamController<HostedAccount?>.broadcast();
  @override
  final bool isConfigured;
  @override
  HostedAccount? currentAccount;
  bool failLogin = false;
  int loginCalls = 0;
  int verificationCalls = 0;
  int resendCalls = 0;
  Completer<AccountResult>? pendingLogin;
  @override
  Stream<HostedAccount?> get accountChanges async* {
    yield currentAccount;
    yield* changes.stream;
  }

  @override
  Future<AccountResult> signUp({
    required String name,
    required String email,
    required String password,
  }) async => const AccountResult(needsVerification: true);
  @override
  Future<AccountResult> signIn({
    required String email,
    required String password,
  }) async {
    loginCalls++;
    if (failLogin) {
      throw const AccountFailure('Email or password is incorrect.');
    }
    return pendingLogin?.future ?? const AccountResult(needsVerification: true);
  }

  @override
  Future<void> verifyEmail({
    required String email,
    required String code,
  }) async {
    verificationCalls++;
    currentAccount = const HostedAccount(
      id: 'test-id',
      email: 'test@example.com',
      name: 'Test',
    );
    changes.add(currentAccount);
  }

  @override
  Future<void> resendVerification(String email) async {
    resendCalls++;
  }

  @override
  Future<void> signOut() async {
    currentAccount = null;
    changes.add(null);
  }
}

void main() {
  Future<void> mount(WidgetTester tester, FakeAccountService service) async {
    addTearDown(service.changes.close);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [hostedAccountServiceProvider.overrideWithValue(service)],
        child: MaterialApp(
          routes: {
            '/':
                (_) => HostedAccountGate(
                  signedInBuilder:
                      (_) => const Scaffold(body: Text('Signed-in dashboard')),
                ),
            '/projects': (_) => const Scaffold(body: Text('Local dashboard')),
            '/account': (_) => const HostedAccountPage(),
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> fillLogin(WidgetTester tester) async {
    await tester.enterText(
      find.byKey(const Key('account-email')),
      'test@example.com',
    );
    await tester.enterText(
      find.byKey(const Key('account-password')),
      'password123',
    );
    await tester.pump();
  }

  for (final configured in [false, true]) {
    testWidgets('phone fields accept taps and typing (hosted=$configured)', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await mount(tester, FakeAccountService(isConfigured: configured));

      Future<void> typeInto(String key, String value) async {
        final field = find.byKey(Key('account-$key'));
        await tester.ensureVisible(field);
        await tester.tap(field);
        await tester.pumpAndSettle();
        final input = tester.widget<EditableText>(
          find.descendant(of: field, matching: find.byType(EditableText)),
        );
        expect(input.focusNode.hasFocus, isTrue);
        expect(tester.testTextInput.isVisible, isTrue);
        tester.testTextInput.enterText(value);
        await tester.pump();
        expect(input.controller.text, value);
      }

      await typeInto('email', 'test@example.com');
      await typeInto('password', 'password123');
      expect(find.textContaining('This build supports'), findsNothing);
      final signup = find.text('[ CREATE AN ACCOUNT ]');
      await tester.ensureVisible(signup);
      await tester.tap(signup);
      await tester.pumpAndSettle();
      await typeInto('name', 'Test');
      await typeInto('email', 'signup@example.com');
      await typeInto('password', 'password123');
      await typeInto('confirm-password', 'password123');
      expect(find.textContaining('This build supports'), findsNothing);
      expect(
        tester.widget<FilledButton>(find.byType(FilledButton)).onPressed !=
            null,
        configured,
      );
    });
  }

  testWidgets(
    'missing cloud configuration disables sign-in but allows local hosting',
    (tester) async {
      await mount(tester, FakeAccountService(isConfigured: false));
      await fillLogin(tester);
      await tester.pump();
      expect(find.textContaining('local-only build'), findsOneWidget);
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, '[ AUTHENTICATE_SESSION -> ]'),
            )
            .onPressed,
        isNull,
      );
      await tester.ensureVisible(find.text('Continue with local hosting'));
      await tester.tap(find.text('Continue with local hosting'));
      await tester.pumpAndSettle();
      expect(find.text('Local dashboard'), findsOneWidget);
    },
  );
  testWidgets('submit follows changes to every field and keyboard submission', (
    tester,
  ) async {
    final service = FakeAccountService();
    await mount(tester, service);
    Future<void> change(String field, String value, bool enabled) async {
      await tester.enterText(find.byKey(Key('account-$field')), value);
      await tester.pump();
      expect(
        tester.widget<FilledButton>(find.byType(FilledButton)).onPressed !=
            null,
        enabled,
        reason: field,
      );
    }

    await change('password', 'password123', false);
    await change('email', 'test@example.com', true);
    await change('email', 'bad', false);
    await change('password', 'new password', false);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    expect(service.loginCalls, 0);
    await tester.ensureVisible(find.text('[ CREATE AN ACCOUNT ]'));
    await tester.tap(find.text('[ CREATE AN ACCOUNT ]'));
    await tester.pump();
    await change('email', 'test@example.com', false);
    await change('confirm-password', 'password123', false);
    await change('password', 'password123', false);
    await change('name', 'Test', true);
    await change('password', 'password124', false);
    await change('confirm-password', 'password124', true);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    await change('code', '12345', false);
    await change('code', '123456', true);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(service.verificationCalls, 1);
    expect(find.text('Signed-in dashboard'), findsOneWidget);
  });

  testWidgets('failed login displays feedback and permits retry', (
    tester,
  ) async {
    final service = FakeAccountService()..failLogin = true;
    await mount(tester, service);
    await fillLogin(tester);
    await tester.tap(find.text('[ AUTHENTICATE_SESSION -> ]'));
    await tester.pumpAndSettle();
    expect(find.text('Email or password is incorrect.'), findsOneWidget);
    expect(
      tester
          .widget<FilledButton>(
            find.widgetWithText(FilledButton, '[ AUTHENTICATE_SESSION -> ]'),
          )
          .onPressed,
      isNotNull,
    );
    expect(tester.takeException(), isNull);
  });
  testWidgets('signup leads to code verification and back returns to login', (
    tester,
  ) async {
    await mount(tester, FakeAccountService());
    await tester.tap(find.text('[ CREATE AN ACCOUNT ]'));
    await tester.pump();
    await tester.enterText(find.byKey(const Key('account-name')), 'Test');
    await fillLogin(tester);
    final confirmation = find.byKey(const Key('account-confirm-password'));
    final submit = find.text('[ INITIALIZE ACCOUNT -> ]');
    await tester.enterText(confirmation, 'different123');
    await tester.pump();
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNull,
    );
    expect(find.text('Passwords do not match.'), findsOneWidget);
    expect(find.byKey(const Key('account-code')), findsNothing);
    await tester.enterText(confirmation, 'password123');
    await tester.pump();
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await tester.pump();
    expect(find.byKey(const Key('account-code')), findsOneWidget);
    expect(find.text('Resend in 60s'), findsOneWidget);
    await tester.tap(find.text('Back to sign in'));
    await tester.pump();
    expect(find.text('[ AUTHENTICATE_SESSION -> ]'), findsOneWidget);
    expect(find.byKey(const Key('account-name')), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets(
    'unconfirmed login permits resend and a valid code enters account session',
    (tester) async {
      final service = FakeAccountService();
      await mount(tester, service);
      await fillLogin(tester);
      await tester.tap(find.text('[ AUTHENTICATE_SESSION -> ]'));
      await tester.pump();
      await tester.tap(find.text('Resend verification email'));
      await tester.pump();
      expect(service.resendCalls, 1);
      await tester.enterText(find.byKey(const Key('account-code')), '123456');
      await tester.pump();
      await tester.tap(find.text('Verify email'));
      await tester.pumpAndSettle();
      expect(service.verificationCalls, 1);
      expect(find.text('Signed-in dashboard'), findsOneWidget);
    },
  );
  testWidgets('restored account opens the signed-in view', (tester) async {
    await mount(
      tester,
      FakeAccountService(
        currentAccount: const HostedAccount(
          id: 'test-id',
          email: 'test@example.com',
          name: 'Test',
        ),
      ),
    );
    expect(find.text('Signed-in dashboard'), findsOneWidget);
    unawaited(
      Navigator.of(
        tester.element(find.text('Signed-in dashboard')),
      ).pushNamed<void>('/account'),
    );
    await tester.pumpAndSettle();
    expect(find.text('Your account'), findsOneWidget);
    expect(find.text('test@example.com'), findsOneWidget);
    await tester.tap(find.text('Sign out'));
    await tester.pumpAndSettle();
    expect(find.text('[ AUTHENTICATE_SESSION -> ]'), findsOneWidget);
  });
  testWidgets('confirmed sign-in enters the dashboard without a code', (
    tester,
  ) async {
    final service =
        FakeAccountService()..pendingLogin = Completer<AccountResult>();
    await mount(tester, service);
    await fillLogin(tester);
    await tester.tap(find.text('[ AUTHENTICATE_SESSION -> ]'));
    await tester.pump();
    expect(service.loginCalls, 1);
    service.currentAccount = const HostedAccount(
      id: 'test-id',
      email: 'test@example.com',
      name: 'Test',
    );
    service.changes.add(service.currentAccount);
    service.pendingLogin!.complete(const AccountResult());
    await tester.pumpAndSettle();
    expect(find.text('Signed-in dashboard'), findsOneWidget);
    expect(find.byKey(const Key('account-code')), findsNothing);
  });

  testWidgets('pending login prevents duplicate submission', (tester) async {
    final service =
        FakeAccountService()..pendingLogin = Completer<AccountResult>();
    await mount(tester, service);
    await fillLogin(tester);
    await tester.tap(find.text('[ AUTHENTICATE_SESSION -> ]'));
    await tester.pump();
    expect(find.text('Please wait…'), findsOneWidget);
    expect(
      tester
          .widget<FilledButton>(
            find.widgetWithText(FilledButton, 'Please wait…'),
          )
          .onPressed,
      isNull,
    );
    expect(service.loginCalls, 1);
    service.pendingLogin!.complete(
      const AccountResult(needsVerification: true),
    );
    await tester.pump();
    await tester.pumpWidget(const SizedBox());
  });
}
