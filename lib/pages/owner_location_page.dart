import 'package:flutter/material.dart' hide Text;
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../l10n/app_text.dart';
import '../services/location_service.dart';
import '../theme/app_theme.dart';

/// Full-screen map used by professionals to set the exact salon position.
class OwnerLocationPage extends StatefulWidget {
  const OwnerLocationPage({super.key, this.initial});

  final LatLng? initial;

  @override
  State<OwnerLocationPage> createState() => _OwnerLocationPageState();
}

class _OwnerLocationPageState extends State<OwnerLocationPage> {
  static const _moroccoCenter = LatLng(31.7917, -7.0926);

  final _mapController = MapController();
  LatLng? _point;
  bool _locating = false;

  @override
  void initState() {
    super.initState();
    _point = widget.initial;
  }

  Future<void> _useCurrentPosition() async {
    if (_locating) return;
    setState(() => _locating = true);
    try {
      final position = await LocationService.getCurrentPosition();
      if (!mounted) return;
      final point = LatLng(position.latitude, position.longitude);
      setState(() => _point = point);
      _mapController.move(point, 17);
    } on LocationServiceException catch (error) {
      _showMessage(error.message);
    } catch (_) {
      _showMessage('Impossible de récupérer votre position.');
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('Localisation exacte'))),
      body: Stack(
        children: [
          FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: _point ?? _moroccoCenter,
              initialZoom: widget.initial == null ? 6 : 16,
              onTap: (_, point) => setState(() => _point = point),
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.lhla9.app',
              ),
              if (_point != null)
                MarkerLayer(
                  markers: [
                    Marker(
                      point: _point!,
                      width: 46,
                      height: 46,
                      child: Icon(
                        Icons.location_on_rounded,
                        color: palette.goldDeep,
                        size: 46,
                        shadows: const [
                          Shadow(color: Colors.black45, blurRadius: 6),
                        ],
                      ),
                    ),
                  ],
                ),
            ],
          ),
          PositionedDirectional(
            top: 12,
            end: 12,
            child: FloatingActionButton.small(
              heroTag: 'owner-location-current',
              onPressed: _locating ? null : _useCurrentPosition,
              tooltip: context.tr('Ma position'),
              backgroundColor: palette.surface,
              foregroundColor: palette.goldDeep,
              child: _locating
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.my_location_rounded),
            ),
          ),
          PositionedDirectional(
            start: 12,
            end: 12,
            bottom: 12,
            child: Material(
              color: palette.surface,
              borderRadius: BorderRadius.circular(20),
              elevation: 6,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Touchez la carte pour placer le point exact de votre salon.',
                      style: TextStyle(
                        color: palette.ink,
                        fontSize: 13,
                        height: 1.4,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _point == null
                          ? context.tr('Aucune position définie.')
                          : '${_point!.latitude.toStringAsFixed(5)}, '
                                '${_point!.longitude.toStringAsFixed(5)}',
                      style: TextStyle(color: palette.muted, fontSize: 11),
                    ),
                    const SizedBox(height: 14),
                    FilledButton.icon(
                      onPressed: _point == null
                          ? null
                          : () => Navigator.of(context).pop(_point),
                      icon: const Icon(Icons.check_rounded, size: 18),
                      label: Text(context.tr('Enregistrer')),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
