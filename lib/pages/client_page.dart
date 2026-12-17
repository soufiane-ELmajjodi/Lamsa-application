import 'package:flutter/material.dart' hide Text;

import '../l10n/app_text.dart';

import 'package:flutter/services.dart';

import '../services/location_service.dart';

class ClientPage extends StatefulWidget {
  const ClientPage({super.key});

  @override
  State<ClientPage> createState() => _ClientPageState();
}

class _ClientPageState extends State<ClientPage> {
  static const _ink = Color(0xFF242331);
  static const _muted = Color(0xFF898795);
  static const _purple = Color(0xFF8D74D8);

  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();

  bool _isLocating = false;
  String _latitude = '';
  String _longitude = '';

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  Future<void> _useLocation() async {
    setState(() => _isLocating = true);
    try {
      final position = await LocationService.getCurrentPosition();
      if (!mounted) return;
      setState(() {
        _latitude = position.latitude.toStringAsFixed(6);
        _longitude = position.longitude.toStringAsFixed(6);
      });
      _showMessage('Localisation obtenue avec succès.');
    } on LocationServiceException catch (e) {
      _showMessage(e.message);
    } catch (_) {
      _showMessage('Impossible de récupérer la localisation.');
    } finally {
      if (mounted) setState(() => _isLocating = false);
    }
  }

  void _orderRide() {
    final valid = _formKey.currentState?.validate() ?? false;
    if (!valid) return;
    if (_latitude.isEmpty) {
      _showMessage('Veuillez d’abord activer votre localisation.');
      return;
    }
    _showMessage(
      'Rendez-vous demandé pour ${_nameController.text.trim()} 💇\n'
      'Position : $_latitude, $_longitude',
    );
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Client',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        centerTitle: false,
      ),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(22, 8, 22, 28),
            children: [
              const Text(
                'Vos informations',
                style: TextStyle(
                  color: _ink,
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.4,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'Renseignez votre nom et votre numéro pour prendre rendez-vous.',
                style: TextStyle(color: _muted, fontSize: 13, height: 1.4),
              ),
              const SizedBox(height: 24),
              TextFormField(
                controller: _nameController,
                textCapitalization: TextCapitalization.words,
                decoration: _inputDecoration(
                  label: 'Nom complet',
                  icon: Icons.person_outline_rounded,
                ),
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'Le nom est requis'
                    : null,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _phoneController,
                keyboardType: TextInputType.phone,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: _inputDecoration(
                  label: 'Numéro de téléphone',
                  icon: Icons.phone_outlined,
                ),
                validator: (v) {
                  if (v == null || v.trim().isEmpty) {
                    return 'Le numéro est requis';
                  }
                  if (v.trim().length < 8) return 'Numéro invalide';
                  return null;
                },
              ),
              const SizedBox(height: 28),
              const Text(
                'Localisation',
                style: TextStyle(
                  color: _ink,
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.3,
                ),
              ),
              const SizedBox(height: 12),
              _buildLocationCard(),
              const SizedBox(height: 28),
              SizedBox(
                height: 54,
                child: ElevatedButton.icon(
                  onPressed: _orderRide,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _ink,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  icon: const Icon(Icons.event_available_rounded),
                  label: const Text(
                    'Prendre rendez-vous',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  InputDecoration _inputDecoration({
    required String label,
    required IconData icon,
  }) {
    return InputDecoration(
      labelText: label,
      labelStyle: const TextStyle(color: _muted, fontSize: 14),
      prefixIcon: Icon(icon, color: _purple, size: 21),
      filled: true,
      fillColor: Colors.white,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: Color(0xFFEDECF1)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: Color(0xFFEDECF1)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: _purple, width: 1.4),
      ),
    );
  }

  Widget _buildLocationCard() {
    final hasLocation = _latitude.isNotEmpty;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: hasLocation
              ? _purple.withValues(alpha: 0.4)
              : const Color(0xFFEDECF1),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: hasLocation
                  ? const Color(0xFFECE7FA)
                  : const Color(0xFFF1F0F4),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(
              hasLocation
                  ? Icons.my_location_rounded
                  : Icons.location_searching_rounded,
              color: hasLocation ? _purple : _muted,
              size: 22,
            ),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: hasLocation
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Position actuelle',
                        style: TextStyle(
                          color: _ink,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'Lat: $_latitude  ·  Lng: $_longitude',
                        style: const TextStyle(color: _muted, fontSize: 11),
                      ),
                    ],
                  )
                : const Text(
                    'Activez votre position pour que le coiffeur localise votre salon.',
                    style: TextStyle(color: _muted, fontSize: 12, height: 1.35),
                  ),
          ),
          const SizedBox(width: 8),
          TextButton(
            onPressed: _isLocating ? null : _useLocation,
            style: TextButton.styleFrom(foregroundColor: _purple),
            child: _isLocating
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(
                    hasLocation ? 'Actualiser' : 'Utiliser',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
          ),
        ],
      ),
    );
  }
}
