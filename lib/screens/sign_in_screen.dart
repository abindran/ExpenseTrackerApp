import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/providers.dart';

/// Sign-in / sign-up screen backed by Clerk's Frontend API.
///
/// States:
///   • credentials — email + password form (sign-in or sign-up mode)
///   • verification — OTP code sent to email during sign-up
class SignInScreen extends ConsumerStatefulWidget {
  const SignInScreen({super.key});

  @override
  ConsumerState<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends ConsumerState<SignInScreen> {
  // ── Form controllers ───────────────────────────────────────────────────────
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _codeCtrl = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  // ── State ──────────────────────────────────────────────────────────────────
  bool _isSignUp = false;
  bool _loading = false;
  bool _obscurePassword = true;
  String? _error;

  /// Non-null when Clerk has sent an email OTP and we're waiting for the code.
  String? _pendingSignUpId;

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    _codeCtrl.dispose();
    super.dispose();
  }

  // ── Actions ────────────────────────────────────────────────────────────────

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _loading = true;
      _error = null;
    });

    final notifier = ref.read(clerkAuthProvider.notifier);
    final email = _emailCtrl.text.trim();
    final password = _passwordCtrl.text;

    final result = _isSignUp
        ? await notifier.signUp(email, password)
        : await notifier.signIn(email, password);

    if (!mounted) return;

    switch (result) {
      case ClerkSuccess():
        // _AuthGate rebuilds automatically via clerkAuthProvider.
        break;
      case ClerkNeedsVerification(:final signUpId):
        setState(() {
          _pendingSignUpId = signUpId;
          _loading = false;
        });
      case ClerkError(:final message):
        setState(() {
          _error = message;
          _loading = false;
        });
    }
  }

  Future<void> _verifyCode() async {
    if (_codeCtrl.text.trim().isEmpty) return;
    setState(() {
      _loading = true;
      _error = null;
    });

    final result = await ref
        .read(clerkAuthProvider.notifier)
        .verifyEmail(_pendingSignUpId!, _codeCtrl.text.trim());

    if (!mounted) return;

    switch (result) {
      case ClerkSuccess():
        break;
      case ClerkError(:final message):
        setState(() {
          _error = message;
          _loading = false;
        });
      default:
        setState(() => _loading = false);
    }
  }

  // ── Build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 32),
            child: _pendingSignUpId != null
                ? _VerifyEmailForm(
                    email: _emailCtrl.text.trim(),
                    controller: _codeCtrl,
                    loading: _loading,
                    error: _error,
                    onSubmit: _verifyCode,
                    onBack: () => setState(() => _pendingSignUpId = null),
                  )
                : _CredentialsForm(
                    formKey: _formKey,
                    emailCtrl: _emailCtrl,
                    passwordCtrl: _passwordCtrl,
                    isSignUp: _isSignUp,
                    loading: _loading,
                    error: _error,
                    obscurePassword: _obscurePassword,
                    onToggleObscure: () =>
                        setState(() => _obscurePassword = !_obscurePassword),
                    onSubmit: _submit,
                    onToggleMode: () => setState(() {
                      _isSignUp = !_isSignUp;
                      _error = null;
                    }),
                  ),
          ),
        ),
      ),
    );
  }
}

// ── Credentials form ──────────────────────────────────────────────────────────

class _CredentialsForm extends StatelessWidget {
  const _CredentialsForm({
    required this.formKey,
    required this.emailCtrl,
    required this.passwordCtrl,
    required this.isSignUp,
    required this.loading,
    required this.error,
    required this.obscurePassword,
    required this.onToggleObscure,
    required this.onSubmit,
    required this.onToggleMode,
  });

  final GlobalKey<FormState> formKey;
  final TextEditingController emailCtrl;
  final TextEditingController passwordCtrl;
  final bool isSignUp;
  final bool loading;
  final String? error;
  final bool obscurePassword;
  final VoidCallback onToggleObscure;
  final VoidCallback onSubmit;
  final VoidCallback onToggleMode;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Form(
      key: formKey,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Icon(Icons.receipt_long_rounded, size: 64, color: cs.primary),
          const SizedBox(height: 20),
          Text(
            'Expense Tracker',
            textAlign: TextAlign.center,
            style: Theme.of(context)
                .textTheme
                .headlineSmall
                ?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 32),
          TextFormField(
            controller: emailCtrl,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            decoration: const InputDecoration(
              labelText: 'Email',
              border: OutlineInputBorder(),
            ),
            validator: (v) =>
                (v == null || !v.contains('@')) ? 'Enter a valid email' : null,
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: passwordCtrl,
            obscureText: obscurePassword,
            textInputAction: TextInputAction.done,
            onFieldSubmitted: (_) => onSubmit(),
            decoration: InputDecoration(
              labelText: 'Password',
              border: const OutlineInputBorder(),
              suffixIcon: IconButton(
                icon: Icon(
                    obscurePassword ? Icons.visibility : Icons.visibility_off),
                onPressed: onToggleObscure,
              ),
            ),
            validator: (v) => (v == null || v.length < 8)
                ? 'Password must be at least 8 characters'
                : null,
          ),
          if (error != null) ...[
            const SizedBox(height: 12),
            Text(error!,
                textAlign: TextAlign.center,
                style: TextStyle(color: cs.error, fontSize: 13)),
          ],
          const SizedBox(height: 24),
          FilledButton(
            onPressed: loading ? null : onSubmit,
            child: loading
                ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : Text(isSignUp ? 'Create account' : 'Sign in'),
          ),
          const SizedBox(height: 12),
          TextButton(
            onPressed: loading ? null : onToggleMode,
            child: Text(isSignUp
                ? 'Already have an account? Sign in'
                : "Don't have an account? Sign up"),
          ),
        ],
      ),
    );
  }
}

// ── OTP verification form ─────────────────────────────────────────────────────

class _VerifyEmailForm extends StatelessWidget {
  const _VerifyEmailForm({
    required this.email,
    required this.controller,
    required this.loading,
    required this.error,
    required this.onSubmit,
    required this.onBack,
  });

  final String email;
  final TextEditingController controller;
  final bool loading;
  final String? error;
  final VoidCallback onSubmit;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Icon(Icons.mark_email_unread_outlined, size: 64, color: cs.primary),
        const SizedBox(height: 20),
        Text('Check your email',
            textAlign: TextAlign.center,
            style: Theme.of(context)
                .textTheme
                .headlineSmall
                ?.copyWith(fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        Text(
          'We sent a 6-digit code to $email',
          textAlign: TextAlign.center,
          style: TextStyle(color: cs.onSurfaceVariant),
        ),
        const SizedBox(height: 32),
        TextField(
          controller: controller,
          keyboardType: TextInputType.number,
          textAlign: TextAlign.center,
          maxLength: 6,
          style: const TextStyle(fontSize: 24, letterSpacing: 8),
          decoration: const InputDecoration(
            counterText: '',
            border: OutlineInputBorder(),
            hintText: '------',
          ),
          onSubmitted: (_) => onSubmit(),
        ),
        if (error != null) ...[
          const SizedBox(height: 12),
          Text(error!,
              textAlign: TextAlign.center,
              style: TextStyle(color: cs.error, fontSize: 13)),
        ],
        const SizedBox(height: 24),
        FilledButton(
          onPressed: loading ? null : onSubmit,
          child: loading
              ? const SizedBox(
                  height: 20,
                  width: 20,
                  child: CircularProgressIndicator(strokeWidth: 2))
              : const Text('Verify'),
        ),
        const SizedBox(height: 12),
        TextButton(
          onPressed: onBack,
          child: const Text('Back'),
        ),
      ],
    );
  }
}
