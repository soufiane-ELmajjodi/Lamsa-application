import 'dart:async';

import 'package:flutter/material.dart' hide Text;
import 'package:flutter/services.dart';

import '../../l10n/app_text.dart';
import '../../services/auth_service.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import 'auth_scaffold.dart';

/// Masks an e-mail address so the verification screen never shows it in full:
/// `salma@example.ma` → `s•••a@e•••.ma`.
String maskEmail(String email) {
  final value = email.trim();
  final at = value.indexOf('@');
  if (at <= 0 || at == value.length - 1) return '•••';
  final local = value.substring(0, at);
  final domain = value.substring(at + 1);
  final maskedLocal = local.length <= 2
      ? '${local[0]}•••'
      : '${local[0]}•••${local[local.length - 1]}';
  final dot = domain.lastIndexOf('.');
  final String maskedDomain;
  if (dot > 0) {
    final tld = domain.substring(dot);
    maskedDomain = '${domain[0]}•••$tld';
  } else {
    maskedDomain = '${domain[0]}•••';
  }
  return '$maskedLocal@$maskedDomain';
}

/// Masks a phone number: `+212612345678` → `+212 ••• ••• 78`.
String maskPhone(String phone) {
  final cleaned = phone.replaceAll(RegExp(r'[^\d+]'), '');
  final hasPlus = cleaned.startsWith('+');
  final digits = hasPlus ? cleaned.substring(1) : cleaned;
  if (digits.length <= 4) return '••••';
  final prefixLength = hasPlus ? 3 : 2;
  final head = digits.substring(
    0,
    digits.length > prefixLength ? prefixLength : digits.length,
  );
  final tail = digits.substring(digits.length - 2);
  return '${hasPlus ? '+' : ''}$head ••• ••• $tail';
}

/// `mm:ss` countdown used for the code validity.
String formatOtpCountdown(int seconds) {
  final safe = seconds < 0 ? 0 : seconds;
  final minutes = (safe ~/ 60).toString().padLeft(2, '0');
  final secs = (safe % 60).toString().padLeft(2, '0');
  return '$minutes:$secs';
}

/// Six-digit code sent by e-mail (Resend) or WhatsApp (Meta Cloud API) after
/// sign-up or when an unverified account tries to log in. The app stays
/// locked until this succeeds, then returns to the signed-in home.
class VerifyEmailPage extends StatefulWidget {
  const VerifyEmailPage({
    super.key,
    this.email = '',
    this.identifier,
    this.channel = VerificationChannel.email,
    this.initialResendSeconds = 60,
    this.expiresInMinutes = 5,
  });

  final String email;
  final String? identifier;
  final VerificationChannel channel;
  final int initialResendSeconds;
  final int expiresInMinutes;

  @override
  State<VerifyEmailPage> createState() => _VerifyEmailPageState();
}

class _VerifyEmailPageState extends State<VerifyEmailPage> {
  final _code = TextEditingController();

  String get _identifier => (widget.identifier?.trim().isNotEmpty ?? false)
      ? widget.identifier!.trim()
      : widget.email.trim();

  bool get _isPhone => widget.channel == VerificationChannel.phone;

  int get _expiresTotal => widget.expiresInMinutes.clamp(1, 60) * 60;

  Timer? _timer;
  late int _secondsLeft;
  late int _expiresLeft;
  bool _verifying = false;
  bool _resending = false;

  @override
  void initState() {
    super.initState();
    _secondsLeft = widget.initialResendSeconds.clamp(0, 900);
    _expiresLeft = _expiresTotal;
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
    if (_secondsLeft <= 0 && _expiresLeft <= 0) return;
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return;
      if (_secondsLeft <= 0 && _expiresLeft <= 0) {
        timer.cancel();
        return;
      }
      setState(() {
        if (_secondsLeft > 0) _secondsLeft--;
        if (_expiresLeft > 0) _expiresLeft--;
      });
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
      // AuthGate now renders the signed-in home underneath.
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
      setState(() {
        _secondsLeft = seconds.clamp(0, 900);
        // A fresh code gets a fresh expiry countdown.
        _expiresLeft = _expiresTotal;
      });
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
    final masked = _isPhone ? maskPhone(_identifier) : maskEmail(_identifier);
    final expires = widget.expiresInMinutes.clamp(1, 60);
    return AuthScaffold(
      title: _isPhone ? 'Vérifiez votre WhatsApp' : 'Vérifiez votre e-mail',
      subtitle: _isPhone
          ? 'Nous avons envoyé un code à 6 chiffres via WhatsApp au '
                '$masked. Saisissez-le pour activer votre compte.'
          : 'Nous avons envoyé un code à 6 chiffres à $masked. '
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
                ? 'Le code expire dans $expires minutes. Vérifiez WhatsApp.'
                : 'Le code expire dans $expires minutes. Pensez à vérifier '
                      'vos courriers indésirables.',
            textAlign: TextAlign.center,
            style: TextStyle(color: palette.muted, fontSize: 11.5, height: 1.4),
          ),
          const SizedBox(height: 12),
          Container(
            key: const ValueKey('otp-expiry-countdown'),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(
              color: _expiresLeft > 0
                  ? palette.surfaceAlt.withValues(alpha: 0.7)
                  : palette.danger.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              _expiresLeft > 0
                  ? 'Code valide encore ${formatOtpCountdown(_expiresLeft)}'
                  : 'Code expiré. Renvoyez un code.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: _expiresLeft > 0 ? palette.inkSoft : palette.danger,
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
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
