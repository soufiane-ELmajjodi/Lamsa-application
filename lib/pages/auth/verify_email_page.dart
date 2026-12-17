import 'dart:async';

import 'package:flutter/material.dart' hide Text;
import 'package:flutter/services.dart';

import '../../l10n/app_text.dart';
import '../../services/auth_service.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import 'auth_scaffold.dart';

/// Six-digit code sent by e-mail after sign-up or when an unverified account
/// tries to log in. The app stays locked until this succeeds.
class VerifyEmailPage extends StatefulWidget {
  const VerifyEmailPage({
    super.key,
    this.email = '',
    this.identifier,
    this.channel = VerificationChannel.email,
    this.initialResendSeconds = 60,
  });

  final String email;
  final String? identifier;
  final VerificationChannel channel;
  final int initialResendSeconds;

  @override
  State<VerifyEmailPage> createState() => _VerifyEmailPageState();
}

class _VerifyEmailPageState extends State<VerifyEmailPage> {
  final _code = TextEditingController();

  String get _identifier => (widget.identifier?.trim().isNotEmpty ?? false)
      ? widget.identifier!.trim()
      : widget.email.trim();

  bool get _isPhone => widget.channel == VerificationChannel.phone;

  Timer? _timer;
  late int _secondsLeft;
  bool _verifying = false;
  bool _resending = false;

  @override
  void initState() {
    super.initState();
    _secondsLeft = widget.initialResendSeconds.clamp(0, 600);
    _startTimer();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _code.dispose();
    super.dispose();
  }

  void _startTimer() {
    _timer?.cancel();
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

  Future<void> _verify() async {
    final code = _code.text.trim();
    if (!RegExp(r'^\d{6}$').hasMatch(code)) {
      _show('Saisissez le code à 6 chiffres.');
      return;
    }
    setState(() => _verifying = true);
    try {
      if (_isPhone) {
        await appState.verifyPhone(phone: _identifier, code: code);
      } else {
        await appState.verifyEmail(email: _identifier, code: code);
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              _isPhone ? 'Numéro vérifié.' : 'Adresse e-mail vérifiée.',
            ),
          ),
        );
      Navigator.of(context).popUntil((route) => route.isFirst);
    } on AuthException catch (error) {
      _show(error.message);
    } catch (_) {
      _show('Vérification impossible pour le moment.');
    } finally {
      if (mounted) setState(() => _verifying = false);
    }
  }

  Future<void> _resend() async {
    if (_secondsLeft > 0 || _resending) return;
    setState(() => _resending = true);
    try {
      final seconds = _isPhone
          ? await appState.resendPhoneVerification(_identifier)
          : await appState.resendVerification(_identifier);
      if (!mounted) return;
      setState(() => _secondsLeft = seconds.clamp(0, 600));
      _startTimer();
      _show('Un nouveau code vous a été envoyé.');
    } on AuthException catch (error) {
      _show(error.message);
    } catch (_) {
      _show('Impossible de renvoyer le code pour le moment.');
    } finally {
      if (mounted) setState(() => _resending = false);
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
      title: _isPhone ? 'Vérifiez votre téléphone' : 'Vérifiez votre e-mail',
      subtitle: _isPhone
          ? 'Nous avons envoyé un code à 6 chiffres via WhatsApp au '
                '$_identifier. Saisissez-le pour activer votre compte.'
          : 'Nous avons envoyé un code à 6 chiffres à $_identifier. '
                'Saisissez-le pour activer votre compte.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _code,
            keyboardType: TextInputType.number,
            textAlign: TextAlign.center,
            maxLength: 6,
            autofocus: true,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(6),
            ],
            style: TextStyle(
              color: palette.ink,
              fontSize: 30,
              fontWeight: FontWeight.w800,
              letterSpacing: 12,
            ),
            decoration: const InputDecoration(
              counterText: '',
              hintText: '000000',
              hintStyle: TextStyle(letterSpacing: 12),
            ),
            onSubmitted: (_) => _verify(),
          ),
          const SizedBox(height: 8),
          Text(
            _isPhone
                ? 'Le code expire dans quelques minutes. Vérifiez WhatsApp.'
                : 'Le code expire dans quelques minutes. Pensez à vérifier '
                      'vos courriers indésirables.',
            textAlign: TextAlign.center,
            style: TextStyle(color: palette.muted, fontSize: 11.5, height: 1.4),
          ),
          const SizedBox(height: 22),
          FilledButton(
            onPressed: _verifying ? null : _verify,
            style: FilledButton.styleFrom(
              backgroundColor: palette.action,
              foregroundColor: palette.onAction,
              minimumSize: const Size.fromHeight(52),
            ),
            child: _verifying
                ? SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: palette.onAction,
                    ),
                  )
                : Text(
                    context.tr(
                      _isPhone ? 'Vérifier mon numéro' : 'Vérifier mon e-mail',
                    ),
                  ),
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: _secondsLeft > 0 || _resending ? null : _resend,
            child: Text(
              _secondsLeft > 0
                  ? 'Renvoyer le code dans $_secondsLeft s'
                  : 'Renvoyer le code',
            ),
          ),
        ],
      ),
    );
  }
}
