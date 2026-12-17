import 'package:flutter/material.dart' hide Text;
import 'package:image_picker/image_picker.dart';

import '../l10n/app_text.dart';
import '../services/api_client.dart';
import '../services/auth_service.dart';
import '../state/app_state.dart';
import '../theme/app_layout.dart';
import '../theme/app_theme.dart';
import '../widgets/premium_widgets.dart';
import '../widgets/section_header.dart';

class EditProfilePage extends StatefulWidget {
  const EditProfilePage({super.key});

  @override
  State<EditProfilePage> createState() => _EditProfilePageState();
}

class _EditProfilePageState extends State<EditProfilePage> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _phone;
  bool _saving = false;
  bool _avatarBusy = false;

  @override
  void initState() {
    super.initState();
    final user = appState.user;
    _name = TextEditingController(text: user?.name ?? '');
    _phone = TextEditingController(text: user?.phone ?? '');
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    if (appState.user == null) {
      Navigator.of(context).pop();
      return;
    }
    setState(() => _saving = true);
    try {
      await appState.updateProfile(
        name: _name.text.trim(),
        phone: _phone.text.trim(),
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text(context.tr('Profil mis à jour.'))),
        );
      Navigator.of(context).pop();
    } on AuthException catch (error) {
      _showError(error.message);
    } on ApiException catch (error) {
      _showError(error.message);
    } catch (_) {
      _showError(context.tr('Impossible d’enregistrer vos informations.'));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _showError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _pickAvatar() async {
    if (_avatarBusy) return;
    final picked = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
      maxWidth: 1200,
      maxHeight: 1200,
    );
    if (picked == null || !mounted) return;
    setState(() => _avatarBusy = true);
    try {
      final bytes = await picked.readAsBytes();
      await appState.uploadAvatar(
        bytes: bytes,
        filename: picked.name,
        contentType: picked.mimeType,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text(context.tr('Photo de profil mise à jour.'))),
        );
    } on AuthException catch (error) {
      _showError(error.message);
    } on ApiException catch (error) {
      _showError(error.message);
    } catch (_) {
      _showError(context.tr('Impossible de choisir cette image.'));
    } finally {
      if (mounted) setState(() => _avatarBusy = false);
    }
  }

  Future<void> _removeAvatar() async {
    if (_avatarBusy) return;
    setState(() => _avatarBusy = true);
    try {
      await appState.removeAvatar();
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text(context.tr('Photo de profil retirée.'))),
        );
    } on ApiException catch (error) {
      _showError(error.message);
    } catch (_) {
      _showError(context.tr('Impossible d’enregistrer vos informations.'));
    } finally {
      if (mounted) setState(() => _avatarBusy = false);
    }
  }

  String? _validateName(String? value) {
    if ((value ?? '').trim().length < 2) {
      return context.tr('Nom invalide');
    }
    return null;
  }

  String? _validatePhone(String? value) {
    final phone = (value ?? '').replaceAll(RegExp(r'[\s.\-]'), '');
    if (phone.isEmpty) return null;
    if (!RegExp(r'^(?:\+212|00212|212|0)?[5-7]\d{8}$').hasMatch(phone)) {
      return context.tr('Numéro marocain invalide (ex. 0612345678)');
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final user = appState.user;
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('Modifier mon profil'))),
      body: SafeArea(
        child: ContentWidth(
          max: 620,
          child: user == null
              ? const SizedBox.shrink()
              : Form(
                  key: _formKey,
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(22, 12, 22, 32),
                    children: [
                      Center(
                        child: Stack(
                          alignment: Alignment.bottomRight,
                          children: [
                            AppAvatar(
                              label: user.initials,
                              imageUrl: user.avatarUrl,
                              size: 104,
                              ring: true,
                            ),
                            Positioned(
                              right: 0,
                              bottom: 0,
                              child: Material(
                                color: palette.ink,
                                shape: const CircleBorder(),
                                child: InkWell(
                                  customBorder: const CircleBorder(),
                                  onTap: _avatarBusy ? null : _pickAvatar,
                                  child: Padding(
                                    padding: const EdgeInsets.all(8),
                                    child: _avatarBusy
                                        ? const SizedBox(
                                            width: 18,
                                            height: 18,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              color: Colors.white,
                                            ),
                                          )
                                        : Icon(
                                            Icons.photo_camera_outlined,
                                            size: 18,
                                            color: palette.isDark
                                                ? palette.background
                                                : Colors.white,
                                          ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 4),
                      Center(
                        child: TextButton(
                          onPressed: _avatarBusy ? null : _pickAvatar,
                          child: Text(context.tr('Changer la photo')),
                        ),
                      ),
                      if (user.avatarUrl != null)
                        Center(
                          child: TextButton(
                            onPressed: _avatarBusy ? null : _removeAvatar,
                            child: Text(context.tr('Retirer la photo')),
                          ),
                        ),
                      const SizedBox(height: 14),
                      SectionHeader(
                        eyebrow: 'MON PROFIL',
                        title: context.tr('Vos informations'),
                        subtitle: context.tr(
                          'Mettez à jour votre nom et votre numéro.',
                        ),
                      ),
                      const SizedBox(height: 18),
                      TextFormField(
                        controller: _name,
                        textCapitalization: TextCapitalization.words,
                        textInputAction: TextInputAction.next,
                        decoration: InputDecoration(
                          labelText: context.tr('Nom complet'),
                          prefixIcon: const Icon(Icons.person_outline_rounded),
                        ),
                        validator: _validateName,
                      ),
                      const SizedBox(height: 14),
                      TextFormField(
                        controller: _phone,
                        keyboardType: TextInputType.phone,
                        textInputAction: TextInputAction.done,
                        decoration: InputDecoration(
                          labelText: context.tr('Téléphone'),
                          prefixIcon: const Icon(Icons.phone_outlined),
                        ),
                        validator: _validatePhone,
                      ),
                      if (user.email.isNotEmpty) ...[
                        const SizedBox(height: 14),
                        TextFormField(
                          initialValue: user.email,
                          enabled: false,
                          decoration: InputDecoration(
                            labelText: context.tr('Adresse e-mail'),
                            prefixIcon: const Icon(Icons.mail_outline_rounded),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          context.tr(
                            'L’adresse e-mail ne peut pas être modifiée ici.',
                          ),
                          style: TextStyle(
                            color: palette.muted,
                            fontSize: 11.5,
                          ),
                        ),
                      ],
                      const SizedBox(height: 26),
                      FilledButton(
                        onPressed: _saving ? null : _save,
                        style: FilledButton.styleFrom(
                          backgroundColor: palette.action,
                          foregroundColor: palette.onAction,
                          minimumSize: const Size.fromHeight(52),
                        ),
                        child: _saving
                            ? SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: palette.onAction,
                                ),
                              )
                            : Text(context.tr('Enregistrer')),
                      ),
                    ],
                  ),
                ),
        ),
      ),
    );
  }
}
