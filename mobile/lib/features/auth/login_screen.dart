import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'auth_notifier.dart';

String? validateEmail(String? value) {
  final v = value?.trim() ?? '';
  if (v.isEmpty) return 'Enter your email';
  if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(v)) return 'Enter a valid email';
  return null;
}

String? validatePassword(String? value, {bool registering = false}) {
  final v = value ?? '';
  if (v.isEmpty) return 'Enter your password';
  if (registering && v.length < 8) return 'Use at least 8 characters';
  return null;
}

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _registering = false;
  bool _obscure = true;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;
    final notifier = ref.read(authStateProvider.notifier);
    final ok = _registering
        ? await notifier.register(_email.text, _password.text)
        : await notifier.login(_email.text, _password.text);
    if (!ok || !mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(_registering ? 'Account created' : 'Signed in')),
    );
    if (context.canPop()) context.pop(true);
  }

  void _toggleMode() {
    ref.read(authStateProvider.notifier).clearError();
    setState(() => _registering = !_registering);
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authStateProvider);
    return Scaffold(
      appBar: AppBar(title: Text(auth.isSignedIn ? 'Account' : (_registering ? 'Create account' : 'Sign in'))),
      body: SafeArea(
        child: switch (auth.status) {
          AuthStatus.unknown => const Center(child: CircularProgressIndicator()),
          AuthStatus.signedIn => _SignedInView(state: auth),
          AuthStatus.signedOut => _buildForm(context, auth),
        },
      ),
    );
  }

  Widget _buildForm(BuildContext context, AuthState auth) {
    final theme = Theme.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Form(
            key: _formKey,
            child: AutofillGroup(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Icon(Icons.account_circle_outlined, size: 64, color: theme.colorScheme.primary),
                  const SizedBox(height: 12),
                  Text(
                    _registering
                        ? 'Create an account to import statements, sync and use the AI assistant.'
                        : 'Sign in to import statements, sync and use the AI assistant.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 24),
                  TextFormField(
                    key: const Key('login_email'),
                    controller: _email,
                    enabled: !auth.busy,
                    keyboardType: TextInputType.emailAddress,
                    autofillHints: const [AutofillHints.email],
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(
                      labelText: 'Email',
                      prefixIcon: Icon(Icons.email_outlined),
                      border: OutlineInputBorder(),
                    ),
                    validator: validateEmail,
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    key: const Key('login_password'),
                    controller: _password,
                    enabled: !auth.busy,
                    obscureText: _obscure,
                    autofillHints: [
                      _registering ? AutofillHints.newPassword : AutofillHints.password
                    ],
                    textInputAction: _registering ? TextInputAction.next : TextInputAction.done,
                    onFieldSubmitted: (_) => _registering ? null : _submit(),
                    decoration: InputDecoration(
                      labelText: 'Password',
                      helperText: _registering ? 'At least 8 characters' : null,
                      prefixIcon: const Icon(Icons.lock_outline),
                      border: const OutlineInputBorder(),
                      suffixIcon: IconButton(
                        tooltip: _obscure ? 'Show password' : 'Hide password',
                        icon: Icon(_obscure ? Icons.visibility : Icons.visibility_off),
                        onPressed: () => setState(() => _obscure = !_obscure),
                      ),
                    ),
                    validator: (v) => validatePassword(v, registering: _registering),
                  ),
                  if (_registering) ...[
                    const SizedBox(height: 16),
                    TextFormField(
                      key: const Key('login_confirm'),
                      controller: _confirm,
                      enabled: !auth.busy,
                      obscureText: _obscure,
                      textInputAction: TextInputAction.done,
                      onFieldSubmitted: (_) => _submit(),
                      decoration: const InputDecoration(
                        labelText: 'Confirm password',
                        prefixIcon: Icon(Icons.lock_outline),
                        border: OutlineInputBorder(),
                      ),
                      validator: (v) => v != _password.text ? 'Passwords do not match' : null,
                    ),
                  ],
                  if (auth.error != null) ...[
                    const SizedBox(height: 16),
                    Card(
                      color: theme.colorScheme.errorContainer,
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Row(
                          children: [
                            Icon(Icons.error_outline, color: theme.colorScheme.onErrorContainer),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(auth.error!,
                                  style: TextStyle(color: theme.colorScheme.onErrorContainer)),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 24),
                  FilledButton(
                    key: const Key('login_submit'),
                    onPressed: auth.busy ? null : _submit,
                    child: auth.busy
                        ? const SizedBox(
                            height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2))
                        : Text(_registering ? 'Create account' : 'Sign in'),
                  ),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: auth.busy ? null : _toggleMode,
                    child: Text(_registering
                        ? 'Already have an account? Sign in'
                        : "Don't have an account? Create one"),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SignedInView extends ConsumerWidget {
  const _SignedInView({required this.state});
  final AuthState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.verified_user_outlined, size: 64, color: theme.colorScheme.primary),
            const SizedBox(height: 16),
            Text('Signed in as', style: theme.textTheme.bodyMedium),
            const SizedBox(height: 4),
            Text(state.user!.email, style: theme.textTheme.titleMedium),
            const SizedBox(height: 24),
            OutlinedButton.icon(
              key: const Key('sign_out'),
              icon: const Icon(Icons.logout),
              label: const Text('Sign out'),
              onPressed: state.busy ? null : () => ref.read(authStateProvider.notifier).logout(),
            ),
          ],
        ),
      ),
    );
  }
}
