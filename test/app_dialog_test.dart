import 'package:buildify_flutter/backend/embedded_backend.dart';
import 'package:buildify_flutter/pages/settings.dart';
import 'package:buildify_flutter/providers/ai_server_provider.dart';
import 'package:buildify_flutter/widgets/app_dialog.dart';
import 'package:flutter/material.dart';
import 'package:buildify_flutter/services/guided_tour_service.dart';
import 'package:buildify_flutter/widgets/guided_tour_overlay.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

void main() {
  testWidgets(
    'guided popup advances, goes back and closes without leaving its page',
    (tester) async {
      FlutterSecureStorage.setMockInitialValues({});
      await tester.binding.setSurfaceSize(const Size(320, 680));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final key = GlobalKey();
      final container = ProviderContainer();
      addTearDown(container.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            builder:
                (context, child) => MediaQuery(
                  data: MediaQuery.of(
                    context,
                  ).copyWith(textScaler: TextScaler.linear(1.5)),
                  child: child!,
                ),
            home: GuidedTourOverlay(
              child: Scaffold(body: Center(child: Text('Anchor', key: key))),
            ),
          ),
        ),
      );
      container.read(guidedTourNotifierProvider.notifier).startTour([
        for (final title in ['Select a service', 'Review your settings'])
          GuidedTourStep(
            title: title,
            description: 'Choose the model to host on this device.',
            targetKey: key,
          ),
      ]);
      await tester.pump();
      await tester.runAsync(() => GoogleFonts.pendingFonts());
      await tester.pump();
      for (final label in ['NEXT', 'BACK', 'NEXT', 'GOT IT!']) {
        final button = find.text(label);
        await tester.ensureVisible(button);
        await tester.pump();
        await tester.tap(button);
        await tester.pump();
      }
      expect(find.byType(AppDialog), findsNothing);
      expect(find.text('Anchor'), findsOneWidget);
    },
  );

  for (final width in [320.0, 1180.0]) {
    testWidgets('project popup validates before saving at $width', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(Size(width, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      const project = BackendProject(
        id: 'demo',
        name: 'Demo service',
        repoProvider: 'Static',
        url: '',
        lastDeployedAt: null,
        isLive: false,
        subdomain: 'demo',
      );
      final backend = EmbeddedBackendService(autoHydrate: false);
      addTearDown(backend.dispose);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [embeddedBackendProvider.overrideWithValue(backend)],
          child: MaterialApp(
            builder:
                (context, child) => MediaQuery(
                  data: MediaQuery.of(
                    context,
                  ).copyWith(textScaler: TextScaler.linear(1.5)),
                  child: child!,
                ),
            home: Scaffold(
              body: Consumer(
                builder:
                    (context, ref, _) => TextButton(
                      onPressed:
                          () => showSubdomainDialog(context, ref, project),
                      child: const Text('Open'),
                    ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      expect(find.byType(AppDialog), findsOneWidget);
      expect(find.byType(BackdropFilter), findsNothing);
      expect(find.text('demo'), findsOneWidget);
      await tester.enterText(find.byType(TextFormField), 'www');
      await tester.pumpAndSettle();
      await tester.tap(find.text('SAVE'));
      await tester.pumpAndSettle();
      expect(find.text('This subdomain is reserved.'), findsOneWidget);
      await tester.tap(find.text('CANCEL'));
      await tester.pumpAndSettle();
      expect(find.byType(AppDialog), findsNothing);
      await tester.runAsync(() => GoogleFonts.pendingFonts());
      await tester.pump();
    });
  }
}
