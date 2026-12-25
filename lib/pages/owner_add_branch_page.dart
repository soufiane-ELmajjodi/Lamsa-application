import 'package:flutter/material.dart' hide Text;

import '../l10n/app_text.dart';
import '../services/api_client.dart';
import '../services/owner_tools_service.dart';
import '../theme/app_layout.dart';
import '../theme/app_theme.dart';
import '../widgets/section_header.dart';

/// BUSINESS: add another establishment to the same professional account.
class OwnerAddBranchPage extends StatefulWidget {
  const OwnerAddBranchPage({super.key, this.tools, this.firstSalon = false});

  final OwnerToolsService? tools;

  /// First establishment of a professional account: available on every plan.
  final bool firstSalon;

  @override
  State<OwnerAddBranchPage> createState() => _OwnerAddBranchPageState();
}

class _OwnerAddBranchPageState extends State<OwnerAddBranchPage> {
  late final OwnerToolsService _tools = widget.tools ?? ApiOwnerToolsService();
  final _name = TextEditingController();
  final _address = TextEditingController();
  final _phone = TextEditingController();
  List<CityOption> _cities = const [];
  String? _cityId;
  bool _loadingCities = true;
  bool _citiesError = false;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadCities();
  }

  @override
  void dispose() {
    _name.dispose();
    _address.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _loadCities() async {
    if (mounted) {
      setState(() {
        _loadingCities = true;
        _citiesError = false;
      });
    }
    try {
      final cities = await _tools.cities();
      if (!mounted) return;
      setState(() {
        _cities = cities;
        _loadingCities = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loadingCities = false;
        _citiesError = true;
      });
    }
  }

  Future<void> _save() async {
    final cityId = _cityId;
    if (_name.text.trim().length < 2 ||
        _address.text.trim().length < 4 ||
        cityId == null) {
      setState(() => _error = 'Renseignez le nom, l’adresse et la ville.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await _tools.createBranch(
        name: _name.text.trim(),
        address: _address.text.trim(),
        cityId: cityId,
        phone: _phone.text.trim().isEmpty ? null : _phone.text.trim(),
      );
      if (mounted) Navigator.of(context).pop(true);
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = error.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = 'Impossible de créer cet établissement.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.firstSalon ? 'Mon établissement' : 'Nouvel établissement',
        ),
      ),
      body: SafeArea(
        child: ContentWidth(
          max: 620,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
            children: [
              const SectionHeader(
                eyebrow: 'MULTI-BRANCHE',
                title: 'Ajouter un établissement',
                subtitle: 'Il sera rattaché à votre compte professionnel et gérable comme le premier.',
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _name,
                decoration: const InputDecoration(
                  labelText: 'Nom de l’établissement',
                  prefixIcon: Icon(Icons.storefront_outlined),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _address,
                decoration: const InputDecoration(
                  labelText: 'Adresse',
                  prefixIcon: Icon(Icons.location_on_outlined),
                ),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: _cityId,
                decoration: const InputDecoration(
                  labelText: 'Ville',
                  prefixIcon: Icon(Icons.map_outlined),
                ),
                items: [
                  for (final city in _cities)
                    DropdownMenuItem(value: city.id, child: Text(city.name)),
                ],
                onChanged: _loadingCities
                    ? null
                    : (value) => setState(() => _cityId = value),
              ),
              if (_citiesError) ...[
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Impossible de charger les villes.',
                        style: TextStyle(color: palette.danger, fontSize: 12),
                      ),
                    ),
                    TextButton(
                      onPressed: _loadCities,
                      child: const Text('Réessayer'),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 12),
              TextField(
                controller: _phone,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                  labelText: 'Téléphone (facultatif)',
                  prefixIcon: Icon(Icons.phone_outlined),
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 10),
                Text(
                  _error!,
                  style: TextStyle(color: palette.danger, fontSize: 12),
                ),
              ],
              const SizedBox(height: 22),
              FilledButton(
                onPressed: _saving ? null : _save,
                style: FilledButton.styleFrom(
                  backgroundColor: palette.action,
                  foregroundColor: palette.onAction,
                  minimumSize: const Size.fromHeight(52),
                ),
                child: Text(
                  _saving
                      ? 'Création…'
                      : widget.firstSalon
                      ? 'Créer mon établissement'
                      : 'Créer l’établissement',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
