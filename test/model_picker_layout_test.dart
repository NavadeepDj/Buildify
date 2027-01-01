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
    (320.0, 1.0),
    (320.0, 2.0),
    (360.0, 1.0),
    (392.0, 1.0),
    (430.0, 1.0),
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
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width, 800);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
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
        'OPTIMIZED',
        'QUANTIZATION',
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
      for (final (label, value) in [
        ('PARAMETERS', '1.5B'),
        ('QUANTIZATION', 'Q4_0'),
        ('VRAM REQ', '~1.2GB'),
      ]) {
        final heading = tester.getRect(find.text(label));
        final spec = tester.getRect(find.text(value));
        expect(spec.top, greaterThan(heading.bottom), reason: label);
        expect(spec.left, closeTo(heading.left, 1), reason: label);
      }
      final card = tester.widget<AnimatedContainer>(
        find
            .ancestor(
              of: find.text('QUANTIZATION'),
              matching: find.byType(AnimatedContainer),
            )
            .first,
      );
      final outline = card.foregroundDecoration as BoxDecoration;
      expect(outline.border, isNotNull);
      expect(outline.borderRadius, BorderRadius.circular(16));
      expect(card.clipBehavior, Clip.antiAlias);
      final button = tester.getRect(
        find.widgetWithText(ElevatedButton, 'CONTINUE'),
      );
      expect(button.height, greaterThanOrEqualTo(48));
      final size = tester.getCenter(find.text('size: 940mb'));
      if (scale == 1) {
        expect(button.width, lessThanOrEqualTo(130));
        expect(tester.getSize(find.text('QUANTIZATION')).height, lessThan(18));
        expect(tester.getSize(find.text('CONTINUE')).height, lessThan(28));
        expect(size.dy, closeTo(button.center.dy, 1));
        expect(size.dx, lessThan(button.left));
        expect(
          tester.getCenter(find.text('PARAMETERS')).dy,
          closeTo(tester.getCenter(find.text('VRAM REQ')).dy, 1),
        );
      } else if (width < 400) {
        expect(size.dy, lessThan(button.top));
      }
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
