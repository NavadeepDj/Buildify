import 'package:buildify_flutter/models/ai_server_models.dart';
import 'package:buildify_flutter/pages/ai_model_select_page.dart';
import 'package:buildify_flutter/providers/ai_server_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

class _PickerHost extends AiServerController {
  _PickerHost() : super(initialize: false) {
    state = state.copyWith(
      models: [
        ModelProfile.fromJson({
          'id': 'qwen2-1_5b-q4',
          'name': 'Qwen2 1.5B Instruct Q4 with a long model name',
        }),
      ],
    );
  }
}

void main() {
  for (final (width, scale) in [
    (320.0, 2.0),
    (360.0, 1.0),
    (390.0, 1.5),
    (1180.0, 1.0),
    (1180.0, 2.0),
  ]) {
    testWidgets('model picker at width $width and scale $scale', (
      tester,
    ) async {
      FlutterSecureStorage.setMockInitialValues({
        'buildify_tour_ai_models': '1',
        'buildify_has_completed_guided_tour': '1',
      });
      await tester.binding.setSurfaceSize(Size(width, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        ProviderScope(
          overrides: [aiServerProvider.overrideWith((_) => _PickerHost())],
          child: MaterialApp(
            builder:
                (context, child) => MediaQuery(
                  data: MediaQuery.of(
                    context,
                  ).copyWith(textScaler: TextScaler.linear(scale)),
                  child: child!,
                ),
            home: const AiModelSelectPage(),
          ),
        ),
      );
      await tester.runAsync(() => GoogleFonts.pendingFonts());
      await tester.pump();
      final list = find.byType(Scrollable).first;
      for (final label in [
        'model setup assistant',
        'GUIDED',
        'OPEN',
        'medium',
        'clone from repository',
        'optimized',
        'quantization',
        'CONTINUE',
      ]) {
        final target = find.text(label);
        await tester.scrollUntilVisible(target, 180, scrollable: list);
        await tester.pump();
        expect(target.hitTestable(), findsOneWidget, reason: label);
        if (label == 'clone from repository') {
          await tester.tap(target);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 400));
          expect(find.text('import model'), findsOneWidget);
          await tester.tap(find.text('paste url'));
          await tester.pump();
          await tester.tap(find.byTooltip('Close'));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 400));
        }
      }
      expect(find.byType(BackdropFilter), findsNothing);
      expect(find.byType(ImageFiltered), findsNothing);
      await tester.tap(find.text('CONTINUE'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('name your service'), findsOneWidget);
      await tester.runAsync(() => GoogleFonts.pendingFonts());
      await tester.pump();
      expect(tester.takeException(), isNull);
    });
  }
}
