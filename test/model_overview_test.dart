import 'package:buildify_flutter/models/ai_server_models.dart';
import 'package:buildify_flutter/pages/service_detail_page.dart';
import 'package:buildify_flutter/pages/ai_model_select_page.dart';
import 'package:buildify_flutter/pages/projects_home_page.dart';
import 'package:buildify_flutter/widgets/model_service_name_dialog.dart';
import 'package:buildify_flutter/pages/settings.dart';
import 'package:buildify_flutter/providers/ai_server_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:buildify_flutter/models/model_skill.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:google_fonts/google_fonts.dart';

class _Host extends AiServerController {
  bool failSave = false;
  void start() => state = state.copyWith(status: ServerStatus.running);

  @override
  Future<void> saveServiceName(String modelId, String name) async {
    if (failSave) throw Exception('storage unavailable');
    await super.saveServiceName(modelId, name);
  }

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

  testWidgets(
    'picker asks before opening preview and remembers a trimmed name',
    (tester) async {
      FlutterSecureStorage.setMockInitialValues({
        'buildify_tour_ai_models': '1',
        'buildify_has_completed_guided_tour': '1',
      });
      final host = _Host();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [aiServerProvider.overrideWith((_) => host)],
          child: const MaterialApp(home: AiModelSelectPage()),
        ),
      );
      Future<void> open() async {
        await tester.scrollUntilVisible(
          find.text('CONTINUE'),
          240,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pump();
        await tester.tap(find.text('CONTINUE'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        expect(find.text('Name your service'), findsOneWidget);
      }

      await open();
      await tester.enterText(find.byType(TextFormField), '   ');
      await tester.pump();
      expect(
        tester
            .widget<FilledButton>(find.widgetWithText(FilledButton, 'Continue'))
            .onPressed,
        isNull,
      );
      await tester.tap(find.text('Cancel'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(await host.loadServiceName('demo'), isNull);
      await open();
      await tester.enterText(find.byType(TextFormField), '  My Chat  ');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(find.byType(ServiceDetailPage), findsOneWidget);
      expect(find.text('My Chat'), findsWidgets);
      final restarted = _Host();
      addTearDown(restarted.dispose);
      expect(await restarted.loadServiceName('demo'), 'My Chat');
      expect(await restarted.loadServiceName('other'), isNull);
      await tester.runAsync(() => GoogleFonts.pendingFonts());
      await tester.pump();
    },
  );

  for (final width in [360.0, 1280.0]) {
    for (final scale in [1.0, 1.5]) {
      testWidgets('service name retry at width $width and scale $scale', (
        tester,
      ) async {
        await tester.binding.setSurfaceSize(Size(width, 800));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final host = _Host();
        await host.saveServiceName('demo', 'Existing');
        host.failSave = true;
        await tester.pumpWidget(
          ProviderScope(
            overrides: [aiServerProvider.overrideWith((_) => host)],
            child: MaterialApp(
              home: Builder(
                builder:
                    (context) => TextButton(
                      onPressed:
                          () => showDialog<bool>(
                            context: context,
                            builder:
                                (context) => MediaQuery(
                                  data: MediaQuery.of(context).copyWith(
                                    textScaler: TextScaler.linear(scale),
                                    viewInsets: const EdgeInsets.only(
                                      bottom: 260,
                                    ),
                                  ),
                                  child: ModelServiceNameDialog(
                                    model: host.selectedModel,
                                  ),
                                ),
                          ),
                      child: const Text('Open'),
                    ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();
        expect(find.text('Existing'), findsOneWidget);
        await tester.enterText(find.byType(TextFormField), 'A' * 48);
        await tester.pump();
        await tester.tap(find.text('Continue'));
        await tester.pumpAndSettle();
        expect(find.textContaining('Could not save'), findsOneWidget);
        expect(await host.loadServiceName('demo'), 'Existing');
        host.failSave = false;
        await tester.tap(find.text('Continue'));
        await tester.pumpAndSettle();
        expect(await host.loadServiceName('demo'), 'A' * 48);
        expect(tester.takeException(), isNull);
        await tester.runAsync(() => GoogleFonts.pendingFonts());
        await tester.pump();
      });
    }
  }

  testWidgets('active dashboard card uses the saved service name', (
    tester,
  ) async {
    FlutterSecureStorage.setMockInitialValues({
      'buildify_user_tour_status': '1',
      'buildify_has_completed_guided_tour': '1',
    });
    final host = _Host()..start();
    await host.saveServiceName('demo', 'Support bot');
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          aiServerProvider.overrideWith((_) => host),
          backendProjectsProvider.overrideWith((_) => Stream.value(const [])),
        ],
        child: const MaterialApp(home: ProjectsHomePage()),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Support bot'), findsOneWidget);
    await tester.runAsync(() => GoogleFonts.pendingFonts());
    await tester.pump();
  });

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
