import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import '../theme/app_palette.dart';
import '../theme/app_theme.dart';

const _caption = TextStyle(
  fontSize: 8,
  height: 1.25,
  letterSpacing: .8,
  fontWeight: FontWeight.bold,
  color: Color(0xff8e9192),
);

Future<T?> showAppDialog<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool barrierDismissible = true,
}) => showDialog<T>(
  context: context,
  builder: builder,
  barrierColor: AppTheme.popupBarrier,
  barrierDismissible: barrierDismissible,
);

ThemeData appDialogTheme() {
  final theme = AppTheme.dark;
  final button = ButtonStyle(
    textStyle: WidgetStatePropertyAll(
      theme.textTheme.labelLarge?.copyWith(
        fontSize: 10,
        height: 1.2,
        letterSpacing: 1,
        fontWeight: FontWeight.bold,
      ),
    ),
    shape: WidgetStatePropertyAll(
      RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
    ),
    padding: const WidgetStatePropertyAll(
      EdgeInsets.symmetric(horizontal: 20, vertical: 12),
    ),
  );
  const border = OutlineInputBorder(
    borderRadius: AppTheme.popupRadius,
    borderSide: BorderSide(color: Color(0x26ffffff)),
  );
  return theme.copyWith(
    filledButtonTheme: FilledButtonThemeData(
      style: button.merge(theme.filledButtonTheme.style),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: button.merge(theme.outlinedButtonTheme.style),
    ),
    inputDecorationTheme: theme.inputDecorationTheme.copyWith(
      fillColor: const Color(0x0dffffff),
      hintStyle: theme.textTheme.bodyMedium?.copyWith(color: _caption.color),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      enabledBorder: border,
      focusedBorder: border.copyWith(
        borderSide: const BorderSide(color: Colors.white),
      ),
      errorMaxLines: 5,
    ),
  );
}

/// The same surface is used for forms and larger, independently scrolling views.
class AppDialogPanel extends StatelessWidget {
  const AppDialogPanel({super.key, required this.child, this.maxWidth = 448});
  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: appDialogTheme(),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 4, sigmaY: 4),
        child: Dialog(
          backgroundColor: AppPalette.bg,
          shape: AppTheme.popupShape,
          clipBehavior: Clip.antiAlias,
          constraints: BoxConstraints(maxWidth: maxWidth),
          insetPadding: const EdgeInsets.all(16),
          child: child,
        ),
      ),
    );
  }
}

class AppDialog extends StatelessWidget {
  const AppDialog({
    super.key,
    required this.title,
    required this.icon,
    required this.content,
    this.caption,
    this.actions = const [],
    this.destructive = false,
    this.showClose = false,
    this.onClose,
    this.maxWidth = 448,
  });
  final String title;
  final IconData icon;
  final String? caption;
  final Widget content;
  final List<Widget> actions;
  final bool destructive;
  final bool showClose;
  final VoidCallback? onClose;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    final color = destructive ? AppPalette.error : Colors.white;
    final bodyPadding = Padding(
      padding: const EdgeInsets.all(24),
      child: LayoutBuilder(
        builder: (context, box) {
          final body = Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                spacing: 10,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Wrap(
                    spacing: 10,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Icon(icon, size: 20, color: color),
                      Semantics(
                        header: true,
                        namesRoute: true,
                        child: Text(
                          title,
                          style: TextStyle(
                            fontSize: 18,
                            height: 24 / 18,
                            letterSpacing: -.36,
                            fontWeight: FontWeight.bold,
                            color: color,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (caption != null)
                    Text(caption!.toUpperCase(), style: _caption),
                  if (showClose || onClose != null)
                    IconButton(
                      tooltip:
                          MaterialLocalizations.of(context).closeButtonTooltip,
                      onPressed: onClose ?? () => Navigator.pop(context),
                      icon: const Icon(Icons.close, size: 20),
                    ),
                ],
              ),
              const SizedBox(height: 20),
              content,
            ],
          );
          final footer = Wrap(
            alignment: WrapAlignment.end,
            spacing: 12,
            runSpacing: 8,
            children: actions,
          );
          // Let actions scroll with the form if a keyboard leaves very little height.
          if (box.maxHeight < 200 || actions.isEmpty) {
            return SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  body,
                  if (actions.isNotEmpty) ...[
                    const SizedBox(height: 20),
                    footer,
                  ],
                ],
              ),
            );
          }
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Flexible(child: SingleChildScrollView(child: body)),
              const SizedBox(height: 20),
              footer,
            ],
          );
        },
      ),
    );
    return AppDialogPanel(maxWidth: maxWidth, child: bodyPadding);
  }
}

class DialogField extends StatelessWidget {
  const DialogField({super.key, required this.label, required this.child});
  final String label;
  final Widget child;
  static Widget counter(
    BuildContext context, {
    required int currentLength,
    required bool isFocused,
    required int? maxLength,
  }) => Text('$currentLength/$maxLength', style: _caption);

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(label.toUpperCase(), style: _caption),
      const SizedBox(height: 6),
      Semantics(label: label, child: child),
    ],
  );
}
