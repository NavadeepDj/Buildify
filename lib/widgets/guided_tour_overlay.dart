import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/guided_tour_service.dart';
import '../theme/app_palette.dart';
import '../theme/app_theme.dart';
import 'app_dialog.dart';

/// Overlay widget that renders the spotlight cutout and tooltip card over its child.
class GuidedTourOverlay extends ConsumerStatefulWidget {
  const GuidedTourOverlay({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<GuidedTourOverlay> createState() => _GuidedTourOverlayState();
}

class _GuidedTourOverlayState extends ConsumerState<GuidedTourOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulseController;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    );
    ref.listenManual(
      guidedTourNotifierProvider.select((tour) => tour.isActive),
      (_, active) {
        if (active) {
          _pulseController.repeat(reverse: true);
        } else {
          _pulseController.stop();
        }
      },
      fireImmediately: true,
    );
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  Rect? _getRectForTarget(GlobalKey targetKey) {
    final ctx = targetKey.currentContext;
    if (ctx == null || !ctx.mounted) return null;
    try {
      final renderBox = ctx.findRenderObject() as RenderBox?;
      if (renderBox == null || !renderBox.attached || !renderBox.hasSize) {
        return null;
      }

      final position = renderBox.localToGlobal(Offset.zero);
      final size = renderBox.size;
      return position & size;
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final tourState = ref.watch(guidedTourNotifierProvider);
    final tourNotifier = ref.read(guidedTourNotifierProvider.notifier);

    if (!tourState.isActive || tourState.currentStep == null) {
      return widget.child;
    }

    final currentStep = tourState.currentStep!;
    final targetRect = _getRectForTarget(currentStep.targetKey);
    final screenSize = MediaQuery.sizeOf(context);

    // Padding around highlighted target
    const padding = 8.0;
    final paddedRect =
        targetRect != null
            ? RRect.fromRectAndRadius(
              targetRect.inflate(padding),
              const Radius.circular(12),
            )
            : null;

    return Stack(
      children: [
        widget.child,

        // 1. Dark spotlight background with hole cutout
        Positioned.fill(
          child: CustomPaint(
            painter: _SpotlightPainter(
              targetRect: paddedRect,
              overlayColor: AppTheme.popupBarrier,
            ),
          ),
        ),

        // 2. Animated focus border around the target element
        if (paddedRect != null)
          Positioned(
            left: paddedRect.left,
            top: paddedRect.top,
            width: paddedRect.width,
            height: paddedRect.height,
            child: AnimatedBuilder(
              animation: _pulseController,
              builder: (context, _) {
                final opacity = 0.4 + (_pulseController.value * 0.6);
                return Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: AppPalette.text.withValues(alpha: opacity),
                      width: 2.5,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: AppPalette.text.withValues(alpha: opacity * 0.4),
                        blurRadius: 12,
                        spreadRadius: 2,
                      ),
                    ],
                  ),
                );
              },
            ),
          ),

        // 3. Floating Tooltip Card
        _buildTooltipCard(
          context: context,
          screenSize: screenSize,
          targetRect: paddedRect,
          currentStep: currentStep,
          tourState: tourState,
          notifier: tourNotifier,
        ),
      ],
    );
  }

  Widget _buildTooltipCard({
    required BuildContext context,
    required Size screenSize,
    required RRect? targetRect,
    required GuidedTourStep currentStep,
    required GuidedTourState tourState,
    required GuidedTourNotifier notifier,
  }) {
    // Keep the highlighted control visible by using the space above or
    // below it. On short screens the dialog itself can scroll.
    final top = MediaQuery.paddingOf(context).top;
    final bottom = MediaQuery.paddingOf(context).bottom;
    final available = screenSize.height - top - bottom;
    final above = (targetRect?.top ?? top) - top;
    final below = screenSize.height - bottom - (targetRect?.bottom ?? bottom);
    final preferAbove = currentStep.tooltipPosition == TooltipPosition.top;
    final useAbove =
        preferAbove
            ? above >= 280 || above > below
            : below < 280 && above > below;
    final split = targetRect != null && (useAbove ? above : below) >= 240;
    return Positioned(
      top:
          top +
          (split && !useAbove ? available - below : 0.0).clamp(0.0, available),
      bottom:
          bottom +
          (split && useAbove ? available - above : 0.0).clamp(0.0, available),
      left: 0,
      right: 0,
      child: ClipRect(
        child: AppDialog(
          key: ValueKey(tourState.currentStepIndex),
          title: currentStep.title,
          icon: Icons.tips_and_updates_outlined,
          caption:
              'Step ${tourState.currentStepIndex + 1} of ${tourState.steps.length}',
          onClose: notifier.completeTour,
          content: Text(currentStep.description),
          actions: [
            OutlinedButton(
              onPressed: notifier.completeTour,
              child: const Text('SKIP'),
            ),
            if (!tourState.isFirstStep)
              OutlinedButton(
                onPressed: notifier.previousStep,
                child: const Text('BACK'),
              ),
            FilledButton(
              onPressed: notifier.nextStep,
              child: Text(tourState.isLastStep ? 'GOT IT!' : 'NEXT'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Custom painter that draws a dark translucent background with a hole cutout over the target element.
class _SpotlightPainter extends CustomPainter {
  _SpotlightPainter({required this.targetRect, required this.overlayColor});

  final RRect? targetRect;
  final Color overlayColor;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = overlayColor;

    if (targetRect == null) {
      canvas.drawRect(Offset.zero & size, paint);
      return;
    }

    final backgroundPath =
        Path()..addRect(Rect.fromLTWH(0, 0, size.width, size.height));
    final cutoutPath = Path()..addRRect(targetRect!);

    final combinedPath = Path.combine(
      PathOperation.difference,
      backgroundPath,
      cutoutPath,
    );
    canvas.drawPath(combinedPath, paint);
  }

  @override
  bool shouldRepaint(covariant _SpotlightPainter oldDelegate) {
    return oldDelegate.targetRect != targetRect ||
        oldDelegate.overlayColor != overlayColor;
  }
}
