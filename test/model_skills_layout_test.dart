import 'dart:io';
import 'dart:ui' as ui;
import 'package:buildify_flutter/models/ai_server_models.dart';
import 'package:buildify_flutter/models/model_skill.dart';
import 'package:buildify_flutter/pages/model_skills_page.dart';
import 'package:buildify_flutter/providers/ai_server_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

class _SkillsHost extends AiServerController {
  _SkillsHost() : super(initialize: false);
  bool fail = true;
  List<ModelSkill> stored = [];
  @override
  Future<List<ModelSkill>> loadSkills(String modelId) async => stored;
  @override
  Future<void> saveSkills(String modelId, List<ModelSkill> skills) async {
    if (fail) throw Exception('Storage unavailable');
    stored = skills;
  }
}

void main() {
  final capture = Platform.environment['BUILDIFY_UI_SNAPSHOTS'] == '1';
  setUpAll(() async {
    if (capture) {
      final icons = FontLoader('MaterialIcons')
        ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
      await icons.load();
    }
  });
  for (final (width, scale) in [
    (390.0, 1.0),
    (320.0, 2.0),
    (1180.0, 1.0),
    (1180.0, 1.5),
  ]) {
    testWidgets('skill template, retry and edit at $width x $scale', (
      tester,
    ) async {
      tester.view.physicalSize = Size(width, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetViewInsets);
      final host = _SkillsHost();
      final key = GlobalKey();
      final model = ModelProfile.fromJson({
        'id': 'demo',
        'name':
            scale == 1
                ? 'TinyLlama 1.1B Q4'
                : 'Model with a very long name and quantization label Q4_K_M',
      });
      await tester.pumpWidget(
        RepaintBoundary(
          key: key,
          child: ProviderScope(
            overrides: [aiServerProvider.overrideWith((_) => host)],
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              builder:
                  (context, child) => MediaQuery(
                    data: MediaQuery.of(
                      context,
                    ).copyWith(textScaler: TextScaler.linear(scale)),
                    child: child!,
                  ),
              home: ModelSkillsPage(model: model),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      Future<void> snapshot(String state) async {
        await tester.runAsync(() => GoogleFonts.pendingFonts());
        await tester.pumpAndSettle();
        if (!capture) return;
        final boundary =
            key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        await tester.runAsync(() async {
          final image = await boundary.toImage();
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          await File(
            'build/skills-$width-$scale-$state.png',
          ).writeAsBytes(bytes!.buffer.asUint8List());
          image.dispose();
        });
      }

      await snapshot('list');
      await tester.scrollUntilVisible(find.text('3 PRESETS'), 150);
      expect(find.text('3 PRESETS'), findsOneWidget);
      expect(find.text('ENABLED SKILLS'), findsNothing);
      final add = find.byTooltip('Add Code review skill');
      await tester.scrollUntilVisible(add, 150);
      await tester.pumpAndSettle();
      await tester.tap(add);
      await tester.pumpAndSettle();
      await snapshot('editor');
      expect(find.text('Code review'), findsOneWidget);
      expect(find.text('11/60'), findsOneWidget);
      tester.view.viewInsets = const FakeViewPadding(bottom: 280);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField).first, 'Review');
      await tester.pumpAndSettle();
      expect(find.text('6/60'), findsOneWidget);
      await tester.tap(find.text('SAVE'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Could not save'), findsOneWidget);
      expect(find.text('Review'), findsOneWidget);
      host.fail = false;
      await tester.tap(find.text('SAVE'));
      tester.view.resetViewInsets();
      await tester.pumpAndSettle();
      expect(host.stored.single.name, 'Review');
      await tester.scrollUntilVisible(find.text('1 ACTIVE'), -150);
      expect(find.text('1 ACTIVE'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('3 PRESETS'), 150);
      expect(find.text('3 PRESETS'), findsOneWidget);
      final edit = find.byTooltip('Edit Review');
      await tester.scrollUntilVisible(edit, -150);
      await tester.pumpAndSettle();
      await tester.tap(edit);
      await tester.pumpAndSettle();
      expect(find.text('edit skill'), findsOneWidget);
      await tester.tap(find.text('CANCEL'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }
}
