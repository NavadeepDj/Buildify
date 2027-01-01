import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/user_model.dart';
import '../models/verification_models.dart';
import '../providers/ai_server_provider.dart';
import '../providers/auth_provider.dart';
import '../theme/app_palette.dart';
import '../theme/app_theme.dart';
import '../widgets/buildify_logo.dart';
import 'verification_page.dart';

part 'auth_signup.dart';

class AuthPage extends ConsumerStatefulWidget {
  const AuthPage({super.key});

  @override
  ConsumerState<AuthPage> createState() => _AuthPageState();
}

class _AuthPageState extends ConsumerState<AuthPage> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _isLogin = true;
  bool _hidePassword = true;
  bool _submitting = false;
  AuthMethod _signupMethod = AuthMethod.email;
  String _selectedCountryCode = '+1';
  String? _errorMessage;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _toggleMode(bool isLogin) {
    if (_isLogin == isLogin) return;
    setState(() {
      _isLogin = isLogin;
      _errorMessage = null;
    });
    _formKey.currentState?.reset();
  }

  Future<void> _submit() async {
    if (_submitting) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _submitting = true;
      _errorMessage = null;
    });

    try {
      final authService = ref.read(authServiceProvider);

      if (_isLogin) {
        final result = await authService.login(
          identifier: _emailController.text,
          password: _passwordController.text,
        );

        if (!mounted) return;
        setState(() => _submitting = false);

        if (result.isSuccess) {
          final user = result.user as User;
          ref.read(currentUserProvider.notifier).state = user;
          ref.read(embeddedBackendProvider).devLogin(userName: user.name);
          Navigator.of(context).pushReplacementNamed('/projects');
        } else if (result.status == AuthStatus.pendingVerification) {
          // Redirect user to verification page to complete pending verification
          if (result.challenge != null) {
            Navigator.of(context).push(
              MaterialPageRoute(
                builder:
                    (_) => VerificationPage(
                      challenge: result.challenge,
                      user: result.user as User?,
                    ),
              ),
            );
          } else {
            setState(() {
              _errorMessage =
                  'Account requires verification, but no active challenge found. Please re-register or contact support.';
            });
          }
        } else {
          setState(() => _errorMessage = result.message);
        }
      } else {
        // Signup flow
        final result = await authService.signUp(
          name: _nameController.text,
          password: _passwordController.text,
          email:
              _signupMethod == AuthMethod.email ? _emailController.text : null,
          phone:
              _signupMethod == AuthMethod.phone ? _phoneController.text : null,
          defaultCountryCode: _selectedCountryCode,
          method: _signupMethod,
        );

        if (!mounted) return;
        setState(() => _submitting = false);

        if (result.status == AuthStatus.pendingVerification &&
            result.challenge != null) {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder:
                  (_) => VerificationPage(
                    challenge: result.challenge,
                    user: result.user as User?,
                  ),
            ),
          );
        } else {
          setState(() => _errorMessage = result.message);
        }
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _errorMessage =
              'Unable to complete authentication. Please try again.';
        });
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_isLogin) {
      return _SignupLayout(
        child: _SignupCard(
          formKey: _formKey,
          hidePassword: _hidePassword,
          submitting: _submitting,
          signupMethod: _signupMethod,
          countryCode: _selectedCountryCode,
          errorMessage: _errorMessage,
          nameController: _nameController,
          emailController: _emailController,
          phoneController: _phoneController,
          passwordController: _passwordController,
          onLogin: () => _toggleMode(true),
          onSignupMethodChanged: (method) {
            setState(() {
              _signupMethod = method;
              _errorMessage = null;
            });
          },
          onCountryCodeChanged: (code) {
            setState(() => _selectedCountryCode = code);
          },
          onTogglePassword:
              () => setState(() => _hidePassword = !_hidePassword),
          onSubmit: _submit,
        ),
      );
    }

    return Scaffold(
      backgroundColor: _AuthColors.background,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, viewport) {
            const padding = EdgeInsets.symmetric(horizontal: 16, vertical: 24);
            return SingleChildScrollView(
              padding: padding,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: viewport.deflate(padding).maxHeight,
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 480),
                    child: _AuthCard(
                      formKey: _formKey,
                      hidePassword: _hidePassword,
                      submitting: _submitting,
                      errorMessage: _errorMessage,
                      emailController: _emailController,
                      passwordController: _passwordController,
                      onSignup: () => _toggleMode(false),
                      onTogglePassword:
                          () => setState(() => _hidePassword = !_hidePassword),
                      onSubmit: _submit,
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _AuthCard extends StatelessWidget {
  const _AuthCard({
    required this.formKey,
    required this.hidePassword,
    required this.submitting,
    required this.errorMessage,
    required this.emailController,
    required this.passwordController,
    required this.onSignup,
    required this.onTogglePassword,
    required this.onSubmit,
  });

  final GlobalKey<FormState> formKey;
  final bool hidePassword;
  final bool submitting;
  final String? errorMessage;
  final TextEditingController emailController;
  final TextEditingController passwordController;
  final VoidCallback onSignup;
  final VoidCallback onTogglePassword;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: _AuthColors.card,
            borderRadius: BorderRadius.circular(12),
            boxShadow: const [
              BoxShadow(
                color: Colors.black38,
                blurRadius: 42,
                offset: Offset(0, 22),
              ),
            ],
          ),
          child: Form(
            key: formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Center(child: _BrandMark()),
                const SizedBox(height: 12),
                Text(
                  'welcome back, engineer.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: _AuthColors.primary,
                    fontFamily: _AuthColors.font,
                    fontSize: 18,
                    height: 24 / 18,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.45,
                  ),
                ),
                const SizedBox(height: 48),
                const Divider(
                  height: 1,
                  thickness: 1,
                  color: _AuthColors.border,
                ),
                const SizedBox(height: 24),
                if (errorMessage != null) ...[
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: _AuthColors.error.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: _AuthColors.error.withValues(alpha: 0.4),
                      ),
                    ),
                    child: Text(
                      errorMessage!,
                      style: const TextStyle(
                        color: _AuthColors.error,
                        fontFamily: _AuthColors.font,
                        fontSize: 12,
                        height: 1.4,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                ],

                _AuthField(
                  controller: emailController,
                  label: 'DEVELOPER_HANDLE / EMAIL',
                  semanticLabel: 'Email, phone, or username',
                  hint: 'user@example.com',
                  icon: Icons.terminal,
                  headerAction: const Text(
                    'REQ_FIELD',
                    style: _AuthColors.micro,
                  ),
                  keyboardType: TextInputType.text,
                  validator: (value) => _required(value, 'credentials'),
                ),
                const SizedBox(height: 16),
                _AuthField(
                  controller: passwordController,
                  label: 'PASSPHRASE / TOKEN',
                  hint: '\u2022' * 16,
                  icon: Icons.key_outlined,
                  obscureText: hidePassword,
                  headerAction: _AuthAction(
                    label: 'FORGOT_KEY?',
                    semanticLabel: 'Forgot password?',
                    style: _AuthColors.micro.copyWith(
                      decoration: TextDecoration.underline,
                    ),
                    onPressed: () {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('password reset is coming soon.'),
                        ),
                      );
                    },
                  ),
                  suffixIcon: Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: Center(
                      widthFactor: 1,
                      child: _AuthAction(
                        label: hidePassword ? '[ SHOW ]' : '[ HIDE ]',
                        semanticLabel:
                            hidePassword ? 'Show password' : 'Hide password',
                        style: _AuthColors.micro,
                        background: _AuthColors.raised,
                        onPressed: onTogglePassword,
                      ),
                    ),
                  ),
                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return 'password is required';
                    }
                    if (value.length < 8) {
                      return 'use at least 8 characters';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: FilledButton(
                    onPressed: submitting ? null : onSubmit,
                    style: FilledButton.styleFrom(
                      backgroundColor: _AuthColors.primary,
                      foregroundColor: _AuthColors.background,
                      disabledBackgroundColor: _AuthColors.primary.withValues(
                        alpha: 0.5,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    child:
                        submitting
                            ? const SizedBox(
                              height: 18,
                              width: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: _AuthColors.background,
                              ),
                            )
                            : Text(
                              '[ AUTHENTICATE_SESSION -> ]',
                              style: _AuthColors.label.copyWith(
                                color: const Color(0xFF2F3131),
                              ),
                            ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Center(
          child: Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 6,
            children: [
              Text(
                'New to HostAny?',
                style: const TextStyle(
                  color: _AuthColors.muted,
                  fontFamily: _AuthColors.font,
                  fontSize: 10,
                ),
              ),
              _AuthAction(
                label: '[ CREATE AN ACCOUNT ]',
                style: _AuthColors.label.copyWith(color: _AuthColors.primary),
                onPressed: onSignup,
              ),
            ],
          ),
        ),
        const Text(
          'by continuing, you agree to our terms and privacy policy.',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: _AuthColors.muted,
            fontFamily: _AuthColors.font,
            fontSize: 10,
            height: 1.4,
          ),
        ),
      ],
    );
  }

  static String? _required(String? value, String label) {
    return value == null || value.trim().isEmpty ? '$label is required' : null;
  }
}

class _AuthField extends StatelessWidget {
  const _AuthField({
    required this.controller,
    required this.label,
    required this.hint,
    required this.icon,
    required this.validator,
    this.keyboardType,
    this.obscureText = false,
    this.suffixIcon,
    this.headerAction,
    this.semanticLabel,
  });

  final TextEditingController controller;
  final String label;
  final String hint;
  final IconData icon;
  final String? Function(String?) validator;
  final TextInputType? keyboardType;
  final bool obscureText;
  final Widget? suffixIcon;
  final Widget? headerAction;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: Text(label, style: _AuthColors.label)),
            if (headerAction != null) headerAction!,
          ],
        ),
        const SizedBox(height: 6),
        Semantics(
          label: semanticLabel ?? label,
          child: TextFormField(
            controller: controller,
            validator: validator,
            keyboardType: keyboardType,
            obscureText: obscureText,
            style: const TextStyle(
              color: _AuthColors.text,
              fontFamily: _AuthColors.font,
              fontSize: 14,
              height: 20 / 14,
            ),
            decoration: InputDecoration(
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 12,
              ),
              hintText: hint,
              prefixIcon: Icon(icon, color: _AuthColors.muted, size: 16),
              prefixIconConstraints: const BoxConstraints(minWidth: 36),
              suffixIcon: suffixIcon,
              suffixIconConstraints: const BoxConstraints(minHeight: 44),
              hintStyle: const TextStyle(color: _AuthColors.hint),
              filled: true,
              fillColor: WidgetStateColor.resolveWith(
                (states) =>
                    states.contains(WidgetState.focused)
                        ? _AuthColors.focusedField
                        : _AuthColors.field,
              ),
              errorStyle: const TextStyle(
                color: _AuthColors.error,
                fontSize: 10,
              ),
              border: _fieldBorder(Colors.transparent),
              enabledBorder: _fieldBorder(Colors.transparent),
              focusedBorder: _fieldBorder(_AuthColors.border),
              errorBorder: _fieldBorder(_AuthColors.error),
              focusedErrorBorder: _fieldBorder(_AuthColors.error),
            ),
          ),
        ),
      ],
    );
  }

  InputBorder _fieldBorder(Color color) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(8),
    borderSide: BorderSide(color: color.withValues(alpha: 0.65)),
  );
}

class _AuthAction extends StatelessWidget {
  const _AuthAction({
    required this.label,
    required this.style,
    required this.onPressed,
    this.semanticLabel,
    this.background,
  });

  final String label;
  final TextStyle style;
  final VoidCallback onPressed;
  final String? semanticLabel;
  final Color? background;

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        foregroundColor: style.color,
        backgroundColor: background,
        minimumSize: const Size(0, 24),
        padding:
            background == null
                ? EdgeInsets.zero
                : const EdgeInsets.symmetric(horizontal: 8),
        visualDensity: VisualDensity.standard,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
      ),
      child: Text(label, style: style, semanticsLabel: semanticLabel),
    );
  }
}

class _BrandMark extends StatelessWidget {
  const _BrandMark();

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          width: 56,
          height: 56,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: _AuthColors.raised,
            borderRadius: BorderRadius.circular(8),
          ),
          child: const BuildifyLogo(size: 40),
        ),
        const Positioned(
          right: -4,
          top: -4,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: _AuthColors.primary,
              shape: BoxShape.circle,
            ),
            child: SizedBox.square(dimension: 10),
          ),
        ),
      ],
    );
  }
}

class _AuthColors {
  static const font = 'Space Mono';
  static const background = Color(0xFF131312);
  static const card = Color(0x9920201E);
  static const field = Color(0xFF0E0E0D);
  static const focusedField = Color(0xFF1C1C1A);
  static const raised = Color(0xFF2A2A29);
  static const border = Color(0xFF353533);
  static const primary = Color(0xFFFFFFFF);
  static const text = Color(0xFFE5E2E0);
  static const muted = Color(0xFFC4C7C8);
  static const hint = Color(0xFF747676);
  static const error = Color(0xFFFFB4AB);

  static const label = TextStyle(
    fontFamily: font,
    fontSize: 10,
    height: 1.2,
    letterSpacing: 1,
    fontWeight: FontWeight.w700,
    color: muted,
  );
  static const micro = TextStyle(
    fontFamily: font,
    fontSize: 8,
    height: 1.25,
    letterSpacing: 0.8,
    fontWeight: FontWeight.w700,
    color: muted,
  );
}
