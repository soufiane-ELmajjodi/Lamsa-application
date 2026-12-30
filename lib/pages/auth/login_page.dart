import 'package:flutter/material.dart' hide Text;

import '../../l10n/app_text.dart';

import '../../services/auth_service.dart';
import '../../services/social_auth_service.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/social_auth_buttons.dart';
import 'auth_scaffold.dart';
import 'forgot_password_page.dart';
import 'register_page.dart';
import 'verify_email_page.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();

  bool _obscure = true;
  bool _loading = false;
  SocialProvider? _socialBusy;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _loading = true);
    try {
      await appState.signIn(_email.text.trim(), _password.text);
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on EmailNotVerifiedException catch (error) {
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => VerifyEmailPage(
            email: error.email,
            identifier: error.destination,
            channel: error.channel,
            initialResendSeconds: error.resendAfterSeconds ?? 60,
            expiresInMinutes: error.expiresInMinutes,
          ),
        ),
      );
    } on AuthException catch (e) {
      _showError(e.message);
    } catch (_) {
      _showError('Connexion impossible pour le moment.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _socialSignIn(SocialProvider provider) async {
    if (_socialBusy != null || _loading) return;
    setState(() => _socialBusy = provider);
    try {
      final result = provider == SocialProvider.google
          ? await appState.signInWithGoogle()
          : await appState.signInWithApple();
      if (!mounted) return;
      switch (result) {
        case SocialSignedIn():
          // Existing verified account: the session is live.
          Navigator.of(context).pop(true);
        case SocialRegistrationRequired():
          // New identity: only the missing details are asked before the
          // account is created (role, phone / business profile).
          await Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => RegisterPage(socialPending: result),
            ),
          );
          if (!mounted) return;
          if (appState.user != null) Navigator.of(context).pop(true);
      }
    } on SocialAuthException catch (error) {
      _showError(error.message);
    } on AuthException catch (error) {
      _showError(error.message);
    } catch (_) {
      _showError('Connexion impossible pour le moment.');
    } finally {
      if (mounted) setState(() => _socialBusy = null);
    }
  }

  Future<void> _openRegister() async {
    final ok = await Navigator.of(context)
        .push<bool>(MaterialPageRoute(builder: (_) => const RegisterPage()));
    if (ok == true && mounted) Navigator.of(context).pop(true);
  }

  void _showError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return AuthScaffold(
      title: 'Bienvenue',
      subtitle: 'Connectez-vous pour réserver vos prestations.',
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SocialAuthSection(
              title: 'Connexion rapide',
              busy: _socialBusy,
              onPressed: (_socialBusy != null || _loading)
                  ? null
                  : _socialSignIn,
            ),
            const SizedBox(height: 18),
            TextFormField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              autocorrect: false,
              decoration: InputDecoration(
                labelText: context.tr('E-mail ou téléphone'),
                prefixIcon: const Icon(Icons.alternate_email_rounded),
              ),
              validator: _validateIdentifier,
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _password,
              obscureText: _obscure,
              decoration: InputDecoration(
                labelText: context.tr('Mot de passe'),
                prefixIcon: const Icon(Icons.lock_outline_rounded),
                suffixIcon: IconButton(
                  onPressed: () => setState(() => _obscure = !_obscure),
                  icon: Icon(
                    _obscure
                        ? Icons.visibility_off_rounded
                        : Icons.visibility_rounded,
                  ),
                ),
              ),
              validator: (v) => (v == null || v.isEmpty)
                  ? context.tr('Mot de passe requis')
                  : null,
              onFieldSubmitted: (_) => _submit(),
            ),
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const ForgotPasswordPage()),
                ),
                child: const Text('Mot de passe oublié ?'),
              ),
            ),
            const SizedBox(height: 8),
            FilledButton(
              onPressed: (_loading || _socialBusy != null) ? null : _submit,
              child: _loading
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Text('Se connecter'),
            ),
            const SizedBox(height: 18),
            Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  'Pas encore de compte ?',
                  style: TextStyle(color: palette.muted, fontSize: 13),
                ),
                TextButton(
                  onPressed: _openRegister,
                  child: const Text('Créer un compte'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  String? _validateIdentifier(String? v) {
    final value = v?.trim() ?? '';
    if (value.isEmpty) return context.tr('E-mail ou téléphone requis');
    final isEmail = RegExp(r'^[\w.+-]+@[\w-]+\.[\w.-]+$').hasMatch(value);
    final phone = value.replaceAll(RegExp(r'[\s.\-]'), '');
    final isPhone = RegExp(r'^(?:\+212|00212|212|0)?[5-7]\d{8}$')
        .hasMatch(phone);
    if (!isEmail && !isPhone) {
      return context.tr('E-mail ou numéro marocain invalide');
    }
    return null;
  }
}
