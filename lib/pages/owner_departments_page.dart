import 'package:flutter/material.dart' hide Text;

import '../l10n/app_text.dart';
import '../services/api_client.dart';
import '../services/owner_tools_service.dart';
import '../theme/app_layout.dart';
import '../theme/app_theme.dart';
import '../widgets/section_header.dart';

/// BUSINESS: organise services into departments.
class OwnerDepartmentsPage extends StatefulWidget {
  const OwnerDepartmentsPage({
    super.key,
    required this.salonId,
    required this.salonName,
    this.tools,
  });

  final String salonId;
  final String salonName;
  final OwnerToolsService? tools;

  @override
  State<OwnerDepartmentsPage> createState() => _OwnerDepartmentsPageState();
}

class _OwnerDepartmentsPageState extends State<OwnerDepartmentsPage> {
  late final OwnerToolsService _tools = widget.tools ?? ApiOwnerToolsService();
  List<DepartmentInfo> _departments = const [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (!mounted) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final rows = await _tools.departments(widget.salonId);
      if (!mounted) return;
      setState(() {
        _departments = rows;
        _loading = false;
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Impossible de charger les départements.';
      });
    }
  }

  void _show(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _edit([DepartmentInfo? department]) async {
    final name = TextEditingController(text: department?.name ?? '');
    final description = TextEditingController(
      text: department?.description ?? '',
    );
    var active = department?.isActive ?? true;
    var saving = false;
    String? localError;
    try {
      final saved = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => StatefulBuilder(
          builder: (dialogContext, setDialogState) => AlertDialog(
            title: Text(
              department == null
                  ? 'Nouveau département'
                  : 'Modifier le département',
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: name,
                    decoration: const InputDecoration(labelText: 'Nom'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: description,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Description (facultatif)',
                    ),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Actif'),
                    value: active,
                    onChanged: (value) => setDialogState(() => active = value),
                  ),
                  if (localError != null)
                    Text(
                      localError!,
                      style: const TextStyle(color: Colors.red, fontSize: 12),
                    ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: saving
                    ? null
                    : () => Navigator.of(dialogContext).pop(false),
                child: const Text('Annuler'),
              ),
              FilledButton(
                onPressed: saving
                    ? null
                    : () async {
                        if (name.text.trim().length < 2) {
                          setDialogState(() => localError = 'Nom trop court.');
                          return;
                        }
                        setDialogState(() {
                          saving = true;
                          localError = null;
                        });
                        try {
                          if (department == null) {
                            await _tools.createDepartment(
                              widget.salonId,
                              name: name.text.trim(),
                              description: description.text.trim(),
                              isActive: active,
                            );
                          } else {
                            await _tools.updateDepartment(
                              department.id,
                              name: name.text.trim(),
                              description: description.text.trim(),
                              isActive: active,
                            );
                          }
                          if (dialogContext.mounted) {
                            Navigator.of(dialogContext).pop(true);
                          }
                        } on ApiException catch (error) {
                          if (!dialogContext.mounted) return;
                          setDialogState(() {
                            saving = false;
                            localError = error.message;
                          });
                        } catch (_) {
                          if (!dialogContext.mounted) return;
                          setDialogState(() {
                            saving = false;
                            localError = 'Enregistrement impossible.';
                          });
                        }
                      },
                child: Text(saving ? '…' : 'Enregistrer'),
              ),
            ],
          ),
        ),
      );
      if (saved == true && mounted) {
        await _load();
        if (mounted) _show('Département enregistré.');
      }
    } finally {
      // Leave controllers to GC while the dialog closes.
    }
  }

  Future<void> _delete(DepartmentInfo department) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Supprimer ce département ?'),
        content: Text(
          'Les prestations de « ${department.name} » resteront disponibles sans département.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Supprimer'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await _tools.deleteDepartment(department.id);
      if (!mounted) return;
      await _load();
      if (mounted) _show('Département supprimé.');
    } on ApiException catch (error) {
      _show(error.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Départements'),
        actions: [
          IconButton(
            tooltip: 'Nouveau département',
            onPressed: _loading ? null : () => _edit(),
            icon: const Icon(Icons.add_rounded),
          ),
        ],
      ),
      body: SafeArea(
        child: ContentWidth(
          max: 760,
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(20, 10, 20, 32),
                    children: [
                      SectionHeader(
                        eyebrow: widget.salonName.toUpperCase(),
                        title: 'Vos départements',
                        subtitle: 'Regroupez vos prestations par département, puis affectez chaque prestation depuis sa fiche.',
                      ),
                      const SizedBox(height: 14),
                      if (_error != null)
                        _Note(text: _error!, color: palette.danger)
                      else if (_departments.isEmpty)
                        const _Note(
                          text: 'Aucun département. Par exemple : Coiffure, Soins, Onglerie.',
                        )
                      else
                        for (final department in _departments)
                          Container(
                            margin: const EdgeInsets.only(bottom: 10),
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: palette.surface,
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(color: palette.border),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.account_tree_outlined,
                                  color: department.isActive
                                      ? palette.goldDeep
                                      : palette.muted,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        department.name,
                                        style: TextStyle(
                                          color: palette.ink,
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                      Text(
                                        department.description ??
                                            '${department.serviceCount} prestation(s)',
                                        style: TextStyle(
                                          color: palette.muted,
                                          fontSize: 11,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                PopupMenuButton<String>(
                                  onSelected: (value) => value == 'edit'
                                      ? _edit(department)
                                      : _delete(department),
                                  itemBuilder: (context) => const [
                                    PopupMenuItem(
                                      value: 'edit',
                                      child: Text('Modifier'),
                                    ),
                                    PopupMenuItem(
                                      value: 'delete',
                                      child: Text('Supprimer'),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                      const SizedBox(height: 10),
                      FilledButton.icon(
                        onPressed: _loading ? null : () => _edit(),
                        style: FilledButton.styleFrom(
                          backgroundColor: palette.action,
                          foregroundColor: palette.onAction,
                          minimumSize: const Size.fromHeight(50),
                        ),
                        icon: const Icon(Icons.account_tree_outlined, size: 18),
                        label: const Text('Créer un département'),
                      ),
                    ],
                  ),
                ),
        ),
      ),
    );
  }
}

class _Note extends StatelessWidget {
  const _Note({required this.text, this.color});

  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: palette.surfaceAlt,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Text(
        text,
        style: TextStyle(color: color ?? palette.muted, fontSize: 12),
      ),
    );
  }
}
