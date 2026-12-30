import 'package:flutter/material.dart' hide Text;
import 'package:latlong2/latlong.dart';

import '../../l10n/app_text.dart';

import '../../models/professional_registration.dart';
import '../../models/user.dart';
import '../../services/auth_service.dart';
import '../../services/social_auth_service.dart';
import '../../state/app_state.dart';
import '../coiffeur_page.dart';
import '../../theme/app_theme.dart';
import '../../widgets/city_picker.dart';
import '../../widgets/social_auth_buttons.dart';
import '../owner_location_page.dart';
import 'auth_scaffold.dart';
import 'verify_email_page.dart';

class RegisterPage extends StatefulWidget {
  const RegisterPage({super.key, this.initialRole, this.socialPending});

  /// When set, the role picker is skipped and the matching form is shown
  /// directly (separate client / professional registration flows).
  final UserRole? initialRole;

  /// Provider-verified identity (Google / Apple) that still needs its missing
  /// details before the account is created. Only role, phone and — for
  /// professionals — the business profile are asked.
  final SocialRegistrationRequired? socialPending;

  @override
  State<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _password = TextEditingController();
  final _businessName = TextEditingController();
  final _city = TextEditingController();
  final _address = TextEditingController();
  final _description = TextEditingController();
  final _logoUrl = TextEditingController();
  final _otherSpecialties = TextEditingController();

  UserRole? _role;
  final Set<String> _categories = {};
  final Set<String> _specialties = {};
  LatLng? _location;
  int _step = 0;
  bool _obscure = true;
  bool _loading = false;
  SocialProvider? _socialBusy;
  SocialRegistrationRequired? _socialPending;
  VerificationChannel _channel = VerificationChannel.email;
  String? _selectionError;

  bool get _isProvider => _role == UserRole.provider;

  @override
  void initState() {
    super.initState();
    _socialPending = widget.socialPending;
    final initial = widget.initialRole;
    if (initial != null) {
      _role = initial;
      _step = initial == UserRole.provider ? 1 : 2;
    }
  }

  List<String> get _availableSpecialties => {
    for (final category in _activityOptions)
      if (_categories.contains(category.id)) ...category.specialties,
  }.toList();

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _phone.dispose();
    _password.dispose();
    _businessName.dispose();
    _city.dispose();
    _address.dispose();
    _description.dispose();
    _logoUrl.dispose();
    _otherSpecialties.dispose();
    super.dispose();
  }

  void _continue() {
    if (_step == 0) {
      if (_role == null) {
        setState(() => _selectionError = 'Choisissez un type de compte.');
        return;
      }
      setState(() {
        _selectionError = null;
        _step = _isProvider ? 1 : 2;
      });
      return;
    }

    if (_step == 1) {
      if (_categories.isEmpty) {
        setState(() => _selectionError = 'Sélectionnez au moins une activité.');
        return;
      }
      setState(() {
        _selectionError = null;
        _step = 2;
      });
    }
  }

  void _backStep() {
    if (widget.initialRole != null) {
      if (_isProvider && _step == 2) {
        setState(() {
          _selectionError = null;
          _step = 1;
        });
        return;
      }
      Navigator.of(context).maybePop();
      return;
    }
    setState(() {
      _selectionError = null;
      _step = _step == 2 && !_isProvider ? 0 : _step - 1;
    });
  }

  void _toggleCategory(String category) {
    setState(() {
      if (!_categories.add(category)) _categories.remove(category);
      _specialties.removeWhere(
        (specialty) => !_availableSpecialties.contains(specialty),
      );
      _selectionError = null;
    });
  }

  void _toggleSpecialty(String specialty) {
    setState(() {
      if (!_specialties.add(specialty)) _specialties.remove(specialty);
    });
  }

  ProfessionalRegistration _professionalRegistration() {
    return ProfessionalRegistration(
      businessName: _businessName.text.trim(),
      city: _city.text.trim(),
      address: _address.text.trim(),
      categories: _categories.toList(),
      specialties: {
        ..._specialties,
        if (_categories.contains('other'))
          ..._otherSpecialties.text
              .split(',')
              .map((service) => service.trim())
              .where((service) => service.isNotEmpty),
      }.toList(),
      description: _description.text.trim(),
      logoUrl: _logoUrl.text.trim(),
      latitude: _location?.latitude,
      longitude: _location?.longitude,
    );
  }

  /// Leaves the auth flow once a session is live. Keep the AuthGate root route
  /// underneath (it now renders the signed-in app) so sign-out and session
  /// expiry keep working.
  void _finishSignedIn(User user) {
    if (user.role == UserRole.provider || _isProvider) {
      // A new professional lands on the dashboard so the chosen plan and
      // its features are visible immediately.
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute<void>(builder: (_) => const CoiffeurPage()),
        (route) => route.isFirst,
      );
    } else {
      Navigator.of(context).popUntil((route) => route.isFirst);
    }
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    if (_isProvider && _categories.isEmpty) {
      _showError('Sélectionnez au moins une activité professionnelle.');
      return;
    }
    setState(() => _loading = true);
    try {
      final social = _socialPending;
      if (social != null) {
        final user = await appState.completeSocialRegistration(
          pending: social,
          role: _role!,
          phone: _phone.text.trim().isEmpty ? null : _phone.text.trim(),
          professionalRegistration: _isProvider
              ? _professionalRegistration()
              : null,
        );
        if (!mounted) return;
        _finishSignedIn(user);
        return;
      }
      final phoneChannel = _channel == VerificationChannel.phone;
      final pending = await appState.signUp(
        _name.text.trim(),
        phoneChannel ? '' : _email.text.trim(),
        _password.text,
        role: _role!,
        channel: _channel,
        phone: (phoneChannel || _isProvider) ? _phone.text.trim() : null,
        professionalRegistration: _isProvider
            ? _professionalRegistration()
            : null,
      );
      if (!mounted) return;
      if (pending.verifiedUser != null) {
        // Verification disabled server-side: the session is already active.
        _finishSignedIn(pending.verifiedUser!);
        return;
      }
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => VerifyEmailPage(
            email: pending.email,
            identifier: pending.destination,
            channel: pending.channel,
            initialResendSeconds: pending.resendAfterSeconds,
            expiresInMinutes: pending.expiresInMinutes,
          ),
        ),
      );
    } on AuthException catch (error) {
      _showError(error.message);
    } catch (_) {
      _showError('Inscription impossible pour le moment.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _socialSignUp(SocialProvider provider) async {
    if (_socialBusy != null || _loading) return;
    setState(() => _socialBusy = provider);
    try {
      final result = provider == SocialProvider.google
          ? await appState.signInWithGoogle()
          : await appState.signInWithApple();
      if (!mounted) return;
      switch (result) {
        case SocialSignedIn(:final user):
          // Existing verified account: the session is already live.
          _finishSignedIn(user);
        case SocialRegistrationRequired():
          // New identity: keep the chosen role/steps and only ask for what
          // the provider did not supply (phone, business profile).
          setState(() {
            _socialPending = result;
            _selectionError = null;
          });
      }
    } on SocialAuthException catch (error) {
      _showError(error.message);
    } on AuthException catch (error) {
      _showError(error.message);
    } catch (_) {
      _showError('Inscription impossible pour le moment.');
    } finally {
      if (mounted) setState(() => _socialBusy = null);
    }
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
    final fixedRole = widget.initialRole != null;
    final title = !fixedRole
        ? 'Créer un compte'
        : _isProvider
        ? 'Créer un compte professionnel'
        : 'Créer un compte client';
    final progressStep = fixedRole
        ? (_isProvider ? (_step == 1 ? 0 : 1) : 0)
        : (_isProvider
              ? (_step == 0
                    ? 0
                    : _step == 1
                    ? 1
                    : 2)
              : (_step == 0 ? 0 : 1));
    final progressTotal = fixedRole
        ? (_isProvider ? 2 : 1)
        : (_isProvider ? 3 : 2);
    return AuthScaffold(
      title: title,
      subtitle: _step == 1
          ? 'Personnalisez votre espace selon vos activités.'
          : fixedRole && !_isProvider
          ? 'Renseignez vos informations pour commencer.'
          : 'Une expérience adaptée à vos besoins, en quelques étapes.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _RegistrationProgress(step: progressStep, total: progressTotal),
          const SizedBox(height: 20),
          if (_socialPending case final pending?) ...[
            _VerifiedSocialIdentity(pending: pending),
            const SizedBox(height: 8),
            Text(
              'Complétez uniquement les informations manquantes pour créer votre compte.',
              style: TextStyle(
                color: palette.muted,
                fontSize: 11.5,
                height: 1.35,
              ),
            ),
          ] else
            SocialAuthSection(
              title: 'Inscription rapide',
              busy: _socialBusy,
              onPressed: (_socialBusy != null || _loading)
                  ? null
                  : _socialSignUp,
            ),
          const SizedBox(height: 18),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 260),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            // Only keep the current step mounted: retaining the outgoing step
            // during the fade would duplicate the Form GlobalKey when the user
            // goes back and forward within 260 ms.
            layoutBuilder: (currentChild, previousChildren) =>
                currentChild ?? const SizedBox.shrink(),
            child: switch (_step) {
              0 => _buildAccountTypeStep(palette),
              1 => _buildActivityStep(palette),
              _ => _buildFormStep(palette),
            },
          ),
          const SizedBox(height: 20),
          if (_step != 2)
            FilledButton(onPressed: _continue, child: const Text('Continuer')),
          if (_step == 2) _buildSubmitAndBack(palette),
        ],
      ),
    );
  }

  Widget _buildAccountTypeStep(AppPalette palette) {
    return Column(
      key: const ValueKey('account-type'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Quel type de compte souhaitez-vous créer ?',
          style: Theme.of(context).textTheme.titleLarge
              ?.copyWith(color: palette.ink, fontSize: 22, height: 1.25),
        ),
        const SizedBox(height: 18),
        _RoleCard(
          role: UserRole.client,
          description:
              'Je souhaite réserver des rendez-vous et découvrir des services.',
          selected: _role == UserRole.client,
          onTap: () => setState(() {
            _role = UserRole.client;
            _selectionError = null;
          }),
        ),
        const SizedBox(height: 12),
        _RoleCard(
          role: UserRole.provider,
          description: 'Je souhaite inscrire mon établissement et proposer mes services.',
          selected: _role == UserRole.provider,
          onTap: () => setState(() {
            _role = UserRole.provider;
            _selectionError = null;
          }),
        ),
        if (_selectionError != null) ...[
          const SizedBox(height: 10),
          _InlineError(message: _selectionError!),
        ],
      ],
    );
  }

  Widget _buildActivityStep(AppPalette palette) {
    return Column(
      key: const ValueKey('professional-activities'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Quelle est votre activité professionnelle ?',
          style: Theme.of(context).textTheme.titleLarge
              ?.copyWith(color: palette.ink, fontSize: 22, height: 1.25),
        ),
        const SizedBox(height: 6),
        Text(
          'Choisissez une ou plusieurs activités.',
          style: TextStyle(color: palette.muted, fontSize: 13),
        ),
        const SizedBox(height: 16),
        for (final activity in _activityOptions) ...[
          _ActivityCard(
            activity: activity,
            selected: _categories.contains(activity.id),
            onTap: () => _toggleCategory(activity.id),
          ),
          const SizedBox(height: 10),
        ],
        if (_selectionError != null) ...[
          const SizedBox(height: 2),
          _InlineError(message: _selectionError!),
        ],
        const SizedBox(height: 4),
        Text(
          '${_categories.length} activité${_categories.length == 1 ? '' : 's'} sélectionnée${_categories.length == 1 ? '' : 's'}',
          style: TextStyle(
            color: palette.goldDeep,
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }

  Widget _buildFormStep(AppPalette palette) {
    return Form(
      key: _formKey,
      child: Column(
        key: const ValueKey('registration-form'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            _isProvider ? 'Votre compte professionnel' : 'Vos informations',
            style: Theme.of(context).textTheme.titleLarge
                ?.copyWith(color: palette.ink, fontSize: 22),
          ),
          const SizedBox(height: 6),
          Text(
            _isProvider
                ? 'Créez votre profil établissement et commencez à préparer vos services.'
                : 'Renseignez vos coordonnées pour créer votre compte client.',
            style: TextStyle(color: palette.muted, fontSize: 13, height: 1.4),
          ),
          const SizedBox(height: 20),
          if (_socialPending == null) ...[
            _verificationMethod(palette),
            const SizedBox(height: 16),
            _textField(
              controller: _name,
              label: 'Nom complet',
              icon: Icons.person_outline_rounded,
              capitalization: TextCapitalization.words,
              validator: (value) => (value == null || value.trim().length < 2)
                  ? context.tr('Nom complet requis')
                  : null,
            ),
            const SizedBox(height: 13),
            if (_channel == VerificationChannel.email) ...[
              _textField(
                controller: _email,
                label: 'Adresse e-mail',
                icon: Icons.mail_outline_rounded,
                keyboardType: TextInputType.emailAddress,
                autocorrect: false,
                validator: _validateEmail,
              ),
              const SizedBox(height: 13),
            ],
            if (_channel == VerificationChannel.phone || _isProvider) ...[
              _textField(
                controller: _phone,
                label: _channel == VerificationChannel.phone
                    ? 'Numéro de téléphone'
                    : 'Téléphone',
                icon: _channel == VerificationChannel.phone
                    ? Icons.chat_outlined
                    : Icons.phone_outlined,
                keyboardType: TextInputType.phone,
                validator: _validatePhone,
              ),
              const SizedBox(height: 13),
            ],
            TextFormField(
              controller: _password,
              obscureText: _obscure,
              decoration: InputDecoration(
                labelText: context.tr('Mot de passe'),
                prefixIcon: const Icon(Icons.lock_outline_rounded),
                suffixIcon: IconButton(
                  tooltip: context.tr(_obscure ? 'Afficher' : 'Masquer'),
                  onPressed: () => setState(() => _obscure = !_obscure),
                  icon: Icon(
                    _obscure
                        ? Icons.visibility_off_rounded
                        : Icons.visibility_rounded,
                  ),
                ),
              ),
              validator: _validatePassword,
              onFieldSubmitted: (_) => _submit(),
            ),
          ] else ...[
            // Social sign-up: e-mail and name come from Google / Apple, the
            // only missing profile field is the phone (required for pros).
            _textField(
              controller: _phone,
              label: _isProvider
                  ? 'Téléphone'
                  : 'Numéro de téléphone (facultatif)',
              icon: _isProvider ? Icons.phone_outlined : Icons.chat_outlined,
              keyboardType: TextInputType.phone,
              validator: _isProvider ? _validatePhone : _validateOptionalPhone,
            ),
            const SizedBox(height: 6),
            Text(
              _isProvider
                  ? 'Requis pour votre établissement.'
                  : 'Utilisé par les professionnels pour vous joindre.',
              style: TextStyle(color: palette.muted, fontSize: 11),
            ),
          ],
          if (_isProvider) ...[
            const SizedBox(height: 22),
            _sectionTitle('Votre établissement'),
            const SizedBox(height: 12),
            _textField(
              controller: _businessName,
              label: 'Nom de l’établissement',
              icon: Icons.storefront_outlined,
              capitalization: TextCapitalization.words,
              validator: (value) => (value == null || value.trim().length < 2)
                  ? context.tr('Nom de l’établissement requis')
                  : null,
            ),
            const SizedBox(height: 13),
            _textField(
              controller: _city,
              label: 'Ville',
              icon: Icons.location_city_outlined,
              capitalization: TextCapitalization.words,
              suffixIcon: IconButton(
                tooltip: context.tr('Choisir dans la liste'),
                onPressed: _pickCity,
                icon: const Icon(Icons.expand_more_rounded),
              ),
              validator: (value) => (value == null || value.trim().length < 2)
                  ? context.tr('Ville requise')
                  : null,
            ),
            const SizedBox(height: 13),
            _textField(
              controller: _address,
              label: 'Adresse professionnelle',
              icon: Icons.location_on_outlined,
              capitalization: TextCapitalization.sentences,
              validator: (value) => (value == null || value.trim().length < 4)
                  ? context.tr('Adresse complète requise')
                  : null,
            ),
            const SizedBox(height: 22),
            _sectionTitle('Localisation exacte'),
            const SizedBox(height: 6),
            Text(
              'Placez le point exact de votre établissement sur la carte.',
              style: TextStyle(color: palette.muted, fontSize: 12, height: 1.4),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: _pickLocation,
              icon: Icon(
                _location == null
                    ? Icons.map_outlined
                    : Icons.check_circle_rounded,
                size: 18,
              ),
              label: Text(
                _location == null
                    ? 'Choisir sur la carte'
                    : 'Modifier la position',
              ),
            ),
            if (_location != null) ...[
              const SizedBox(height: 6),
              Text(
                '${_location!.latitude.toStringAsFixed(5)}, '
                '${_location!.longitude.toStringAsFixed(5)}',
                style: TextStyle(color: palette.muted, fontSize: 11),
              ),
            ] else ...[
              const SizedBox(height: 6),
              const Text(
                'Recommandée pour apparaître sur la carte.',
                style: TextStyle(color: Color(0xFFB26A00), fontSize: 11),
              ),
            ],
            const SizedBox(height: 13),
            TextFormField(
              controller: _description,
              minLines: 2,
              maxLines: 4,
              maxLength: 2000,
              decoration: InputDecoration(
                labelText: context.tr('Présentation (facultatif)'),
                alignLabelWithHint: true,
                prefixIcon: const Icon(Icons.notes_rounded),
              ),
            ),
            const SizedBox(height: 4),
            _textField(
              controller: _logoUrl,
              label: 'URL du logo ou de la photo (facultatif)',
              icon: Icons.image_outlined,
              keyboardType: TextInputType.url,
              autocorrect: false,
              validator: (value) {
                final url = value?.trim() ?? '';
                if (url.isNotEmpty &&
                    (!url.startsWith('https://') &&
                        !url.startsWith('http://'))) {
                  return context.tr(
                    'Saisissez une URL commençant par http:// ou https://',
                  );
                }
                return null;
              },
            ),
            const SizedBox(height: 22),
            _sectionTitle('Services proposés'),
            const SizedBox(height: 6),
            Text(
              'Sélectionnez vos spécialités. Vous pourrez les compléter depuis votre espace professionnel.',
              style: TextStyle(color: palette.muted, fontSize: 12, height: 1.4),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final specialty in _availableSpecialties)
                  FilterChip(
                    label: Text(specialty),
                    selected: _specialties.contains(specialty),
                    onSelected: (_) => _toggleSpecialty(specialty),
                  ),
              ],
            ),
            if (_categories.contains('other')) ...[
              const SizedBox(height: 12),
              TextField(
                controller: _otherSpecialties,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  labelText: context.tr('Autres prestations'),
                  hintText: context.tr(
                    'Séparez les prestations par une virgule',
                  ),
                  prefixIcon: const Icon(Icons.add_circle_outline_rounded),
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }

  Widget _buildSubmitAndBack(AppPalette palette) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FilledButton(
          onPressed: _loading ? null : _submit,
          child: _loading
              ? const SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : Text(
                  _isProvider
                      ? 'Créer mon espace professionnel'
                      : 'Créer mon compte',
                ),
        ),
        TextButton(
          onPressed: _loading ? null : _backStep,
          child: Text('Retour', style: TextStyle(color: palette.muted)),
        ),
        const SizedBox(height: 4),
        Text(
          'En continuant, vous acceptez nos conditions d’utilisation.',
          style: TextStyle(color: palette.muted, fontSize: 11.5),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }

  Widget _verificationMethod(AppPalette palette) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Inscription avec',
          style: TextStyle(
            color: palette.ink,
            fontSize: 12,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: _ChannelCard(
                icon: Icons.mail_outline_rounded,
                title: 'E-mail',
                subtitle: 'Compte e-mail',
                selected: _channel == VerificationChannel.email,
                onTap: () => setState(() {
                  _channel = VerificationChannel.email;
                  _selectionError = null;
                }),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _ChannelCard(
                icon: Icons.chat_rounded,
                title: 'WhatsApp',
                subtitle: 'Code WhatsApp',
                selected: _channel == VerificationChannel.phone,
                onTap: () => setState(() {
                  _channel = VerificationChannel.phone;
                  _selectionError = null;
                }),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          _channel == VerificationChannel.phone
              ? 'Vous recevrez votre code de vérification sur WhatsApp.'
              : 'Vous vous connecterez avec votre adresse e-mail.',
          style: TextStyle(color: palette.muted, fontSize: 11),
        ),
      ],
    );
  }

  Widget _sectionTitle(String title) => Text(
    title,
    style: TextStyle(
      color: AppPalette.of(context).ink,
      fontSize: 15,
      fontWeight: FontWeight.w800,
    ),
  );

  Widget _textField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    String? Function(String?)? validator,
    TextInputType? keyboardType,
    TextCapitalization capitalization = TextCapitalization.none,
    bool autocorrect = true,
    Widget? suffixIcon,
  }) => TextFormField(
    controller: controller,
    keyboardType: keyboardType,
    textCapitalization: capitalization,
    autocorrect: autocorrect,
    decoration: InputDecoration(
      labelText: context.tr(label),
      prefixIcon: Icon(icon),
      suffixIcon: suffixIcon,
    ),
    validator: validator,
  );

  Future<void> _pickCity() async {
    final picked = await showCityPicker(context, state: appState);
    if (picked != null && mounted) {
      setState(() => _city.text = picked);
    }
  }

  Future<void> _pickLocation() async {
    final point = await Navigator.of(context).push<LatLng>(
      MaterialPageRoute(builder: (_) => OwnerLocationPage(initial: _location)),
    );
    if (point != null && mounted) {
      setState(() => _location = point);
    }
  }

  String? _validateEmail(String? value) {
    final email = value?.trim() ?? '';
    if (email.isEmpty) return context.tr('E-mail requis');
    if (!RegExp(r'^[\w.+-]+@[\w-]+\.[\w.-]+$').hasMatch(email)) {
      return context.tr('E-mail invalide');
    }
    return null;
  }

  String? _validatePhone(String? value) {
    final phone = (value ?? '').replaceAll(RegExp(r'[\s.\-]'), '');
    if (phone.isEmpty) return context.tr('Téléphone requis');
    if (!RegExp(r'^(?:\+212|00212|212|0)?[5-7]\d{8}$').hasMatch(phone)) {
      return context.tr('Numéro marocain invalide (ex. 0612345678)');
    }
    return null;
  }

  String? _validateOptionalPhone(String? value) {
    if ((value ?? '').trim().isEmpty) return null;
    return _validatePhone(value);
  }

  String? _validatePassword(String? value) {
    if (value == null || value.length < 8) {
      return context.tr('Au moins 8 caractères');
    }
    if (!RegExp(r'[A-Za-z]').hasMatch(value)) {
      return context.tr('Ajoutez au moins une lettre');
    }
    if (!RegExp(r'\d').hasMatch(value)) {
      return context.tr('Ajoutez au moins un chiffre');
    }
    return null;
  }
}

class _ChannelCard extends StatelessWidget {
  const _ChannelCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Semantics(
      button: true,
      selected: selected,
      label: title,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(18),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOutCubic,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: selected
                  ? palette.accent.withValues(alpha: 0.12)
                  : palette.surface.withValues(alpha: 0.45),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: selected
                    ? palette.accent.withValues(alpha: 0.5)
                    : palette.border,
                width: selected ? 1.4 : 1,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  icon,
                  color: selected ? palette.accent : palette.goldDeep,
                  size: 22,
                ),
                const SizedBox(height: 8),
                Text(
                  title,
                  style: TextStyle(
                    color: palette.ink,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: palette.muted, fontSize: 9.5),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Shows the identity verified by Google / Apple during social sign-up.
class _VerifiedSocialIdentity extends StatelessWidget {
  const _VerifiedSocialIdentity({required this.pending});

  final SocialRegistrationRequired pending;

  bool get _isApple => pending.provider == 'apple';

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final name = pending.fullName.trim();
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: palette.surfaceAlt.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: palette.border),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: _isApple ? const Color(0xFF000000) : Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: _isApple ? const Color(0xFF000000) : palette.border,
              ),
            ),
            child: _isApple
                ? const Icon(Icons.apple, color: Colors.white, size: 22)
                : Image.asset(
                    'assets/images/google_g_logo.png',
                    width: 20,
                    height: 20,
                    filterQuality: FilterQuality.medium,
                  ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.verified_rounded,
                      size: 14,
                      color: palette.success,
                    ),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        _isApple
                            ? 'Compte vérifié avec Apple'
                            : 'Compte vérifié avec Google',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: palette.ink,
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
                if (name.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: palette.inkSoft,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
                Text(
                  pending.email,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: palette.muted, fontSize: 11),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ActivityOption {
  const _ActivityOption({
    required this.id,
    required this.title,
    required this.description,
    required this.icon,
    required this.specialties,
  });

  final String id;
  final String title;
  final String description;
  final IconData icon;
  final List<String> specialties;
}

const _activityOptions = <_ActivityOption>[
  _ActivityOption(
    id: 'barber',
    title: 'Barber / Barbier',
    description: 'Coupes, dégradés, barbe et rasage.',
    icon: Icons.content_cut_rounded,
    specialties: ['Coupes & dégradés', 'Taille de barbe', 'Rasage'],
  ),
  _ActivityOption(
    id: 'hairdresser',
    title: 'Coiffeur / Coiffeuse',
    description: 'Coupe, coloration et coiffage.',
    icon: Icons.face_3_rounded,
    specialties: ['Coupes', 'Coloration', 'Brushing & coiffage'],
  ),
  _ActivityOption(
    id: 'beauty',
    title: 'Salon de beauté / Esthétique',
    description: 'Soins beauté et mise en valeur.',
    icon: Icons.auto_awesome_rounded,
    specialties: [
      'Soins du visage',
      'Soins de la peau',
      'Manucure',
      'Pédicure',
    ],
  ),
  _ActivityOption(
    id: 'massage',
    title: 'Massage & Bien-être',
    description: 'Massages relaxants et bien-être.',
    icon: Icons.self_improvement_rounded,
    specialties: ['Massage relaxant', 'Massage thérapeutique', 'Bien-être'],
  ),
  _ActivityOption(
    id: 'spa',
    title: 'Spa & Hammam',
    description: 'Hammam, sauna et rituels du corps.',
    icon: Icons.spa_rounded,
    specialties: ['Hammam', 'Sauna', 'Soins du corps'],
  ),
  _ActivityOption(
    id: 'facial',
    title: 'Soins du visage',
    description: 'Rituels experts et soins de la peau.',
    icon: Icons.face_retouching_natural_rounded,
    specialties: ['Nettoyage profond', 'Hydratation', 'Soin anti-âge'],
  ),
  _ActivityOption(
    id: 'nails',
    title: 'Manucure & Pédicure',
    description: 'Beauté des mains, des pieds et des ongles.',
    icon: Icons.brush_rounded,
    specialties: ['Manucure', 'Pédicure', 'Nail art'],
  ),
  _ActivityOption(
    id: 'lashes_brows',
    title: 'Beauté du regard',
    description: 'Cils, sourcils et maquillage du regard.',
    icon: Icons.remove_red_eye_rounded,
    specialties: [
      'Extensions de cils',
      'Rehaussement de cils',
      'Soin des sourcils',
    ],
  ),
  _ActivityOption(
    id: 'body',
    title: 'Soins du corps',
    description: 'Gommages, enveloppements et soins ciblés.',
    icon: Icons.water_drop_rounded,
    specialties: ['Gommage', 'Enveloppement', 'Soin du corps'],
  ),
  _ActivityOption(
    id: 'other',
    title: 'Autres services',
    description: 'Ajoutez toute autre prestation à votre activité.',
    icon: Icons.add_circle_outline_rounded,
    specialties: [],
  ),
];

class _RegistrationProgress extends StatelessWidget {
  const _RegistrationProgress({required this.step, required this.total});

  final int step;
  final int total;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              'ÉTAPE ${step + 1} SUR $total',
              style: TextStyle(
                color: palette.goldDeep,
                fontSize: 10,
                fontWeight: FontWeight.w800,
                letterSpacing: 1,
              ),
            ),
            const Spacer(),
            Text(
              '${((step + 1) / total * 100).round()}%',
              style: TextStyle(color: palette.muted, fontSize: 11),
            ),
          ],
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: LinearProgressIndicator(
            value: (step + 1) / total,
            minHeight: 5,
            backgroundColor: palette.surfaceAlt,
            color: palette.gold,
          ),
        ),
      ],
    );
  }
}

class _RoleCard extends StatelessWidget {
  const _RoleCard({
    required this.role,
    required this.description,
    required this.selected,
    required this.onTap,
  });

  final UserRole role;
  final String description;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final client = role == UserRole.client;
    return Semantics(
      button: true,
      selected: selected,
      label: context.tr('${role.label} — $description'),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: selected ? palette.beigeSoft : palette.surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: selected ? palette.gold : palette.border,
              width: selected ? 1.6 : 1,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: selected ? palette.ink : palette.surfaceAlt,
                  borderRadius: BorderRadius.circular(15),
                ),
                child: Icon(
                  client ? Icons.person_rounded : Icons.storefront_rounded,
                  color: selected
                      ? (palette.isDark ? palette.background : Colors.white)
                      : palette.goldDeep,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      role.label,
                      style: TextStyle(
                        color: palette.ink,
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      description,
                      style: TextStyle(
                        color: palette.muted,
                        fontSize: 11.5,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                selected
                    ? Icons.check_circle_rounded
                    : Icons.radio_button_unchecked_rounded,
                color: selected ? palette.goldDeep : palette.border,
                size: 21,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ActivityCard extends StatelessWidget {
  const _ActivityCard({
    required this.activity,
    required this.selected,
    required this.onTap,
  });

  final _ActivityOption activity;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Semantics(
      button: true,
      selected: selected,
      label: context.tr('${activity.title} — ${activity.description}'),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: selected ? palette.beigeSoft : palette.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: selected ? palette.gold : palette.border,
              width: selected ? 1.5 : 1,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: selected ? palette.ink : palette.surfaceAlt,
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(
                  activity.icon,
                  color: selected
                      ? (palette.isDark ? palette.background : Colors.white)
                      : palette.goldDeep,
                  size: 21,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      activity.title,
                      style: TextStyle(
                        color: palette.ink,
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      activity.description,
                      style: TextStyle(
                        color: palette.muted,
                        fontSize: 11,
                        height: 1.3,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: selected ? palette.gold : Colors.transparent,
                  border: Border.all(
                    color: selected ? palette.gold : palette.border,
                    width: 1.3,
                  ),
                ),
                child: selected
                    ? const Icon(
                        Icons.check_rounded,
                        size: 15,
                        color: Colors.white,
                      )
                    : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _InlineError extends StatelessWidget {
  const _InlineError({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) => Text(
    message,
    style: TextStyle(
      color: Theme.of(context).colorScheme.error,
      fontSize: 12,
      fontWeight: FontWeight.w600,
    ),
  );
}
