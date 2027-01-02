import 'package:buildify_flutter/models/ai_server_models.dart';
import 'package:buildify_flutter/pages/service_detail_page.dart';
import 'package:buildify_flutter/pages/settings.dart';
import 'package:buildify_flutter/providers/ai_server_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:buildify_flutter/models/model_skill.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:google_fonts/google_fonts.dart';

class _Host extends AiServerController {
  _Host() : super(initialize: false) {
    state = state.copyWith(
      models: [
        ModelProfile.fromJson({'id': 'demo', 'name': 'Demo'}),
      ],
      selectedModelId: 'demo',
      downloads: const {
        'demo': ModelDownload(
          status: ModelDownloadStatus.downloaded,
          progress: 1,
        ),
      },
    );
  }
}

void main() {
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  testWidgets('project gear keeps the environment shortcut', (tester) async {
    var opened = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DetailSettingsMenuButton.project(
            onOpenEnvironment: () => opened = true,
            onOpenSettings: () {},
          ),
        ),
      ),
    );
    await tester.tap(find.byTooltip('Project settings'));
    await tester.pumpAndSettle();
    expect(find.text('Skills'), findsNothing);
    await tester.tap(find.text('Environment'));
    await tester.pumpAndSettle();
    expect(opened, isTrue);
    await tester.runAsync(() => GoogleFonts.pendingFonts());
  });

  testWidgets(
    'skills persist per model and only enabled instructions are sent',
    (tester) async {
      final host = _Host();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [aiServerProvider.overrideWith((_) => host)],
          child: const MaterialApp(home: ServiceDetailPage(modelId: 'demo')),
        ),
      );
      Future<void> openSkills() async {
        await tester.tap(find.byTooltip('Model settings'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Skills'));
        await tester.pumpAndSettle();
      }

      await openSkills();
      await tester.tap(find.text('Add skill'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(find.text('Enter a name'), findsOneWidget);
      await tester.enterText(find.byType(TextFormField).first, 'Brief');
      await tester.enterText(find.byType(TextFormField).last, 'Be concise.');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(await host.loadSkills('other'), isEmpty);
      expect(ModelSkill.messages(await host.loadSkills('demo'), 'Hello'), [
        {'role': 'system', 'content': 'Be concise.'},
        {'role': 'user', 'content': 'Hello'},
      ]);
      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();
      await tester.pageBack();
      await tester.pumpAndSettle();
      await openSkills();
      expect(tester.widget<Switch>(find.byType(Switch)).value, isFalse);
      expect(ModelSkill.messages(await host.loadSkills('demo'), 'Hello'), [
        {'role': 'user', 'content': 'Hello'},
      ]);
      await tester.tap(find.byTooltip('Remove Brief'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Remove'));
      await tester.pumpAndSettle();
      expect(await host.loadSkills('demo'), isEmpty);
      await tester.runAsync(() => GoogleFonts.pendingFonts());
    },
  );

  testWidgets('model overview opens settings without a delete action', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [aiServerProvider.overrideWith((_) => _Host())],
        child: const MaterialApp(home: ServiceDetailPage(modelId: 'demo')),
      ),
    );
    expect(find.byTooltip('Delete model'), findsNothing);
    expect(find.byIcon(Icons.delete_forever_outlined), findsNothing);
    await tester.tap(find.byTooltip('Model settings'));
    await tester.pumpAndSettle();
    expect(find.text('Skills'), findsOneWidget);
    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    expect(find.text('api security & auth'), findsOneWidget);
    await tester.runAsync(() => GoogleFonts.pendingFonts());
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byTooltip('Model settings'), findsOneWidget);
  });
}
