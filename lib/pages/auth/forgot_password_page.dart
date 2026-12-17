import 'dart:async';

import 'package:flutter/material.dart' hide Text;
import 'package:flutter/services.dart';

import '../../l10n/app_text.dart';
import '../../services/auth_service.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import 'auth_scaffold.dart';

/// Password reset through a 6-digit e-mail code. The final step issues a new
/// session, so the user lands directly in the app once the reset succeeds.
class ForgotPasswordPage extends StatefulWidget {
  const ForgotPasswordPage({super.key});

  @override
  State<ForgotPasswordPage> createState() => _ForgotPasswordPageState();
}

class _ForgotPasswordPageState extends State<ForgotPasswordPage> {
  final _email = TextEditingController();
  final _code = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  Timer? _timer;
  int _step = 0;
  int _secondsLeft = 0;
  bool _loading = false;
  bool _obscure = true;

  @override
  void dispose() {
    _timer?.cancel();
    _email.dispose();
    _code.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  void _startTimer(int seconds) {
    _timer?.cancel();
    setState(() => _secondsLeft = seconds.clamp(0, 600));
    if (_secondsLeft <= 0) return;
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return;
      if (_secondsLeft <= 1) {
        timer.cancel();
        setState(() => _secondsLeft = 0);
      } else {
        setState(() => _secondsLeft--);
      }
    });
  }

  Future<void> _sendCode() async {
    final email = _email.text.trim();
    if (!RegExp(r'^[\w.+-]+@[\w-]+\.[\w.-]+$').hasMatch(email)) {
      _show('Veuillez saisir un e-mail valide.');
      return;
    }
    setState(() => _loading = true);
    try {
      final seconds = await appState.requestPasswordReset(email);
      if (!mounted) return;
      setState(() => _step = 1);
      _startTimer(seconds);
      _show('Un code à 6 chiffres vous a été envoyé.');
    } on AuthException catch (error) {
      _show(error.message);
    } catch (_) {
      _show('Impossible d’envoyer le code pour le moment.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _reset() async {
    final code = _code.text.trim();
    if (!RegExp(r'^\d{6}$').hasMatch(code)) {
      _show('Saisissez le code à 6 chiffres.');
      return;
    }
    if (_password.text.length < 8) {
      _show('Le mot de passe doit contenir au moins 8 caractères.');
      return;
    }
    if (_password.text != _confirm.text) {
      _show('Les deux mots de passe ne correspondent pas.');
      return;
    }
    setState(() => _loading = true);
    try {
      await appState.resetPassword(
        email: _email.text.trim(),
        code: code,
        newPassword: _password.text,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text('Mot de passe réinitialisé.')),
        );
      Navigator.of(context).popUntil((route) => route.isFirst);
    } on AuthException catch (error) {
      _show(error.message);
    } catch (_) {
      _show('Réinitialisation impossible pour le moment.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _resend() async {
    if (_secondsLeft > 0 || _loading) return;
    setState(() => _loading = true);
    try {
      final seconds = await appState.requestPasswordReset(_email.text.trim());
      if (!mounted) return;
      _startTimer(seconds);
      _show('Un nouveau code vous a été envoyé.');
    } on AuthException catch (error) {
      _show(error.message);
    } catch (_) {
      _show('Impossible de renvoyer le code pour le moment.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _show(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return AuthScaffold(
      title: 'Mot de passe oublié',
      subtitle: _step == 0
          ? 'Saisissez votre e-mail pour recevoir un code de vérification.'
          : 'Saisissez le code reçu et choisissez un nouveau mot de passe.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextFormField(
            controller: _email,
            enabled: _step == 0,
            keyboardType: TextInputType.emailAddress,
            autocorrect: false,
            decoration: InputDecoration(
              labelText: context.tr('Adresse e-mail'),
              prefixIcon: const Icon(Icons.mail_outline_rounded),
            ),
            onFieldSubmitted: (_) => _step == 0 ? _sendCode() : null,
          ),
          if (_step == 1) ...[
            const SizedBox(height: 14),
            TextField(
              controller: _code,
              keyboardType: TextInputType.number,
              textAlign: TextAlign.center,
              maxLength: 6,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(6),
              ],
              style: TextStyle(
                color: palette.ink,
                fontSize: 26,
                fontWeight: FontWeight.w800,
                letterSpacing: 10,
              ),
              decoration: const InputDecoration(
                counterText: '',
                hintText: '000000',
                labelText: 'Code à 6 chiffres',
              ),
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _password,
              obscureText: _obscure,
              decoration: InputDecoration(
                labelText: context.tr('Nouveau mot de passe'),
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
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _confirm,
              obscureText: _obscure,
              decoration: InputDecoration(
                labelText: context.tr('Confirmer le mot de passe'),
                prefixIcon: const Icon(Icons.lock_outline_rounded),
              ),
              onFieldSubmitted: (_) => _reset(),
            ),
            TextButton(
              onPressed: _secondsLeft > 0 ? null : _resend,
              child: Text(
                _secondsLeft > 0
                    ? 'Renvoyer le code dans $_secondsLeft s'
                    : 'Renvoyer le code',
              ),
            ),
          ],
          const SizedBox(height: 18),
          FilledButton(
            onPressed: _loading ? null : (_step == 0 ? _sendCode : _reset),
            style: FilledButton.styleFrom(
              backgroundColor: palette.action,
              foregroundColor: palette.onAction,
              minimumSize: const Size.fromHeight(52),
            ),
            child: _loading
                ? SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: palette.onAction,
                    ),
                  )
                : Text(_step == 0 ? 'Recevoir un code' : 'Réinitialiser'),
          ),
        ],
      ),
    );
  }
}
