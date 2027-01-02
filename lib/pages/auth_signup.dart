part of 'auth_page.dart';

class _SignupLayout extends StatefulWidget {
  const _SignupLayout({required this.child});

  final Widget child;

  @override
  State<_SignupLayout> createState() => _SignupLayoutState();
}

class _SignupLayoutState extends State<_SignupLayout>
    with SingleTickerProviderStateMixin {
  late final AnimationController _meshController;

  @override
  void initState() {
    super.initState();
    _meshController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 18),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _meshController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _SignupColors.background,
      body: Stack(
        children: [
          _SignupMeshBackground(animation: _meshController),
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 480),
                  child: widget.child,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SignupCard extends StatelessWidget {
  const _SignupCard({
    required this.formKey,
    required this.hidePassword,
    required this.submitting,
    required this.signupMethod,
    required this.countryCode,
    required this.errorMessage,
    required this.nameController,
    required this.emailController,
    required this.phoneController,
    required this.passwordController,
    required this.onLogin,
    required this.onSignupMethodChanged,
    required this.onCountryCodeChanged,
    required this.onTogglePassword,
    required this.onSubmit,
  });

  final GlobalKey<FormState> formKey;
  final bool hidePassword;
  final bool submitting;
  final AuthMethod signupMethod;
  final String countryCode;
  final String? errorMessage;
  final TextEditingController nameController;
  final TextEditingController emailController;
  final TextEditingController phoneController;
  final TextEditingController passwordController;
  final VoidCallback onLogin;
  final ValueChanged<AuthMethod> onSignupMethodChanged;
  final ValueChanged<String> onCountryCodeChanged;
  final VoidCallback onTogglePassword;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: _SignupColors.card,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: _SignupColors.border),
          ),
          child: Form(
            key: formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const _SignupBrandMark(),
                const SizedBox(height: 24),
                Text(
                  'create your account',
                  style: const TextStyle(
                    color: _SignupColors.text,
                    fontFamily: 'monospace',
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.5,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'choose your verification method to activate your account.',
                  style: const TextStyle(
                    color: _SignupColors.muted,
                    fontFamily: 'monospace',
                    fontSize: 13,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 20),
                if (errorMessage != null) ...[
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: _SignupColors.error.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: _SignupColors.error.withValues(alpha: 0.4),
                      ),
                    ),
                    child: Text(
                      errorMessage!,
                      style: const TextStyle(
                        color: _SignupColors.error,
                        fontFamily: 'monospace',
                        fontSize: 12,
                        height: 1.4,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                ],

                // Signup verification method selector
                const Text(
                  'verification method:',
                  style: TextStyle(
                    color: _SignupColors.text,
                    fontFamily: 'monospace',
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: _MethodTab(
                        label: 'Email Link',
                        icon: Icons.alternate_email,
                        isSelected: signupMethod == AuthMethod.email,
                        onTap: () => onSignupMethodChanged(AuthMethod.email),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _MethodTab(
                        label: 'Phone OTP',
                        icon: Icons.phone_android,
                        isSelected: signupMethod == AuthMethod.phone,
                        onTap: () => onSignupMethodChanged(AuthMethod.phone),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  signupMethod == AuthMethod.email
                      ? 'A single-use link (valid for 30m) will be sent to your email.'
                      : 'A 6-digit SMS OTP code (valid for 5m) will be sent to your phone.',
                  style: const TextStyle(
                    color: _SignupColors.muted,
                    fontFamily: 'monospace',
                    fontSize: 11,
                  ),
                ),
                const SizedBox(height: 18),

                Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: _SignupField(
                    controller: nameController,
                    label: 'display name',
                    hint: 'your name or handle',
                    icon: Icons.person_outline,
                    validator: (value) => _required(value, 'name'),
                  ),
                ),
                if (signupMethod == AuthMethod.email) ...[
                  _SignupField(
                    controller: emailController,
                    label: 'email address',
                    hint: 'you@example.com',
                    icon: Icons.alternate_email,
                    keyboardType: TextInputType.emailAddress,
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return 'email is required';
                      }
                      if (!value.contains('@') || !value.contains('.')) {
                        return 'enter a valid email address';
                      }
                      return null;
                    },
                  ),
                ] else ...[
                  // Phone Number with Country Code
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        height: 52,
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        decoration: BoxDecoration(
                          color: _SignupColors.field,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: _SignupColors.border.withValues(alpha: 0.65),
                          ),
                        ),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<String>(
                            value: countryCode,
                            dropdownColor: AppPalette.bg,
                            borderRadius: AppTheme.popupRadius,
                            style: Theme.of(
                              context,
                            ).textTheme.bodyMedium?.copyWith(
                              color: _SignupColors.text,
                              fontSize: 13,
                            ),
                            items: const [
                              DropdownMenuItem(
                                value: '+1',
                                child: Text('+1 US/CA'),
                              ),
                              DropdownMenuItem(
                                value: '+44',
                                child: Text('+44 UK'),
                              ),
                              DropdownMenuItem(
                                value: '+91',
                                child: Text('+91 India'),
                              ),
                              DropdownMenuItem(
                                value: '+49',
                                child: Text('+49 DE'),
                              ),
                              DropdownMenuItem(
                                value: '+33',
                                child: Text('+33 FR'),
                              ),
                              DropdownMenuItem(
                                value: '+81',
                                child: Text('+81 JP'),
                              ),
                              DropdownMenuItem(
                                value: '+61',
                                child: Text('+61 AU'),
                              ),
                              DropdownMenuItem(
                                value: '+86',
                                child: Text('+86 CN'),
                              ),
                              DropdownMenuItem(
                                value: '+55',
                                child: Text('+55 BR'),
                              ),
                              DropdownMenuItem(
                                value: '+234',
                                child: Text('+234 NG'),
                              ),
                            ],
                            onChanged: (val) {
                              if (val != null) onCountryCodeChanged(val);
                            },
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _SignupField(
                          controller: phoneController,
                          label: 'phone number',
                          hint: '4155552671',
                          icon: Icons.phone_outlined,
                          keyboardType: TextInputType.phone,
                          validator: (value) {
                            if (value == null || value.trim().isEmpty) {
                              return 'phone number is required';
                            }
                            final digits = value.replaceAll(RegExp(r'\D'), '');
                            if (digits.length < 7 || digits.length > 15) {
                              return 'valid phone number required';
                            }
                            return null;
                          },
                        ),
                      ),
                    ],
                  ),
                ],

                const SizedBox(height: 16),
                _SignupField(
                  controller: passwordController,
                  label: 'password',
                  hint: 'minimum 8 characters',
                  icon: Icons.lock_outline,
                  obscureText: hidePassword,
                  suffixIcon: IconButton(
                    onPressed: onTogglePassword,
                    tooltip: hidePassword ? 'show password' : 'hide password',
                    icon: Icon(
                      hidePassword
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                      color: _SignupColors.muted,
                      size: 20,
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
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: FilledButton(
                    onPressed: submitting ? null : onSubmit,
                    style: FilledButton.styleFrom(
                      backgroundColor: _SignupColors.primary,
                      foregroundColor: _SignupColors.background,
                      disabledBackgroundColor: _SignupColors.primary.withValues(
                        alpha: 0.5,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(6),
                      ),
                    ),
                    child:
                        submitting
                            ? const SizedBox(
                              height: 18,
                              width: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: _SignupColors.background,
                              ),
                            )
                            : Text('verify & signup'),
                  ),
                ),
                const SizedBox(height: 24),
                Center(
                  child: TextButton(
                    onPressed: onLogin,
                    child: const Text('already have an account? login'),
                  ),
                ),
                const SizedBox(height: 8),
                const Center(
                  child: Text(
                    'by continuing, you agree to our terms and privacy policy.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: _SignupColors.muted,
                      fontFamily: 'monospace',
                      fontSize: 10,
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static String? _required(String? value, String label) {
    return value == null || value.trim().isEmpty ? '$label is required' : null;
  }
}

class _MethodTab extends StatelessWidget {
  const _MethodTab({
    required this.label,
    required this.icon,
    required this.isSelected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
        decoration: BoxDecoration(
          color:
              isSelected
                  ? _SignupColors.primary.withValues(alpha: 0.12)
                  : _SignupColors.field,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color:
                isSelected
                    ? const Color(0xFF2DD4BF)
                    : _SignupColors.border.withValues(alpha: 0.5),
            width: isSelected ? 1.5 : 1,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 16,
              color: isSelected ? const Color(0xFF2DD4BF) : _SignupColors.muted,
            ),
            const SizedBox(width: 8),
            Text(
              label,
              style: TextStyle(
                color: isSelected ? _SignupColors.text : _SignupColors.muted,
                fontFamily: 'monospace',
                fontSize: 12,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SignupField extends StatelessWidget {
  const _SignupField({
    required this.controller,
    required this.label,
    required this.hint,
    required this.icon,
    required this.validator,
    this.keyboardType,
    this.obscureText = false,
    this.suffixIcon,
  });

  final TextEditingController controller;
  final String label;
  final String hint;
  final IconData icon;
  final String? Function(String?) validator;
  final TextInputType? keyboardType;
  final bool obscureText;
  final Widget? suffixIcon;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      validator: validator,
      keyboardType: keyboardType,
      obscureText: obscureText,
      style: const TextStyle(
        color: _SignupColors.text,
        fontFamily: 'monospace',
        fontSize: 14,
      ),
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        prefixIcon: Icon(icon, color: _SignupColors.muted, size: 20),
        suffixIcon: suffixIcon,
        labelStyle: const TextStyle(
          color: _SignupColors.muted,
          fontFamily: 'monospace',
          fontSize: 12,
        ),
        hintStyle: const TextStyle(
          color: _SignupColors.muted,
          fontFamily: 'monospace',
          fontSize: 13,
        ),
        filled: true,
        fillColor: _SignupColors.field,
        errorStyle: const TextStyle(
          color: _SignupColors.error,
          fontFamily: 'monospace',
          fontSize: 10,
        ),
        border: _fieldBorder(_SignupColors.border),
        enabledBorder: _fieldBorder(_SignupColors.border),
        focusedBorder: _fieldBorder(const Color(0xFF2DD4BF)),
        errorBorder: _fieldBorder(_SignupColors.error),
        focusedErrorBorder: _fieldBorder(_SignupColors.error),
      ),
    );
  }

  InputBorder _fieldBorder(Color color) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(8),
    borderSide: BorderSide(color: color.withValues(alpha: 0.65)),
  );
}

class _SignupBrandMark extends StatelessWidget {
  const _SignupBrandMark();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 36,
          height: 36,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: _SignupColors.primary,
            borderRadius: BorderRadius.circular(8),
          ),
          child: const Text(
            '>_',
            style: TextStyle(
              color: _SignupColors.background,
              fontFamily: 'monospace',
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        const SizedBox(width: 12),
        const Text(
          'HostAny',
          style: TextStyle(
            color: _SignupColors.text,
            fontFamily: 'monospace',
            fontSize: 16,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.5,
          ),
        ),
      ],
    );
  }
}

class _SignupMeshBackground extends StatelessWidget {
  const _SignupMeshBackground({required this.animation});

  final Animation<double> animation;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: animation,
      builder:
          (context, child) =>
              Transform.scale(scale: 1 + animation.value * 0.08, child: child),
      child: ImageFiltered(
        imageFilter: ImageFilter.blur(sigmaX: 70, sigmaY: 70),
        child: Stack(
          fit: StackFit.expand,
          children: [
            Container(color: _SignupColors.background),
            Align(
              alignment: Alignment.topLeft,
              child: _glow(const Color(0xFF6F6F6A), 0.2),
            ),
            Align(
              alignment: Alignment.bottomRight,
              child: _glow(const Color(0xFF4E5552), 0.14),
            ),
          ],
        ),
      ),
    );
  }

  Widget _glow(Color color, double opacity) {
    return FractionallySizedBox(
      widthFactor: 0.75,
      heightFactor: 0.65,
      child: DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            colors: [color.withValues(alpha: opacity), Colors.transparent],
          ),
        ),
      ),
    );
  }
}

class _SignupColors {
  static const background = Color(0xFF131312);
  static const card = Color(0x6620201E);
  static const field = Color(0x662A2A29);
  static const border = Color(0x1AFFFFFF);
  static const primary = Color(0xFFFFFFFF);
  static const text = Color(0xFFE5E2E0);
  static const muted = Color(0x99C4C7C8);
  static const error = Color(0xFFFFB4AB);
}
