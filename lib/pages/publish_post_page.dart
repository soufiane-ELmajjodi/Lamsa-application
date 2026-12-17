import 'dart:typed_data';

import 'package:flutter/material.dart' hide Text;
import 'package:image_picker/image_picker.dart';

import '../l10n/app_text.dart';
import '../services/api_client.dart';
import '../services/feed_service.dart';
import '../state/app_state.dart';
import '../theme/app_layout.dart';
import '../theme/app_theme.dart';
import '../widgets/section_header.dart';
import 'subscription_page.dart';

/// Owner-facing composer for the discovery feed (photo or short video).
class PublishPostPage extends StatefulWidget {
  const PublishPostPage({
    super.key,
    required this.salonId,
    required this.salonName,
    this.videoAllowed = true,
  });

  final String salonId;
  final String salonName;

  /// Video publishing is part of the PRO plan; the API enforces the same
  /// permission, this flag just explains the lock before an upload.
  final bool videoAllowed;

  @override
  State<PublishPostPage> createState() => _PublishPostPageState();
}

class _PublishPostPageState extends State<PublishPostPage> {
  final _feed = FeedService();
  final _caption = TextEditingController();
  Uint8List? _bytes;
  String? _filename;
  String? _contentType;
  bool _isVideo = false;
  bool _publishing = false;
  String? _theme;

  @override
  void dispose() {
    _caption.dispose();
    super.dispose();
  }

  Future<void> _pick({required bool video}) async {
    final picker = ImagePicker();
    final XFile? file;
    try {
      file = video
          ? await picker.pickVideo(
              source: ImageSource.gallery,
              maxDuration: const Duration(seconds: 60),
            )
          : await picker.pickImage(
              source: ImageSource.gallery,
              imageQuality: 88,
              maxWidth: 1800,
              maxHeight: 2400,
            );
    } catch (_) {
      _show('Impossible de sélectionner ce média.');
      return;
    }
    if (file == null) return;
    final bytes = await file.readAsBytes();
    if (!mounted) return;
    setState(() {
      _bytes = bytes;
      _filename = file!.name;
      _contentType = file.mimeType ?? _mimeFor(file.name, isVideo: video);
      _isVideo = video;
    });
  }

  String _mimeFor(String name, {required bool isVideo}) {
    final lower = name.toLowerCase();
    if (lower.endsWith('.png')) return 'image/png';
    if (lower.endsWith('.webp')) return 'image/webp';
    if (lower.endsWith('.mov')) return 'video/quicktime';
    if (lower.endsWith('.webm')) return 'video/webm';
    if (lower.endsWith('.mp4')) return 'video/mp4';
    return isVideo ? 'video/mp4' : 'image/jpeg';
  }

  Future<void> _publish() async {
    final bytes = _bytes;
    if (bytes == null || _publishing) {
      if (bytes == null) _show('Choisissez une photo ou une vidéo.');
      return;
    }
    if (_isVideo && !widget.videoAllowed) {
      _showVideoLocked();
      return;
    }
    setState(() => _publishing = true);
    try {
      await _feed.publish(
        salonId: widget.salonId,
        bytes: bytes,
        filename: _filename ?? (_isVideo ? 'video.mp4' : 'photo.jpg'),
        contentType: _contentType,
        caption: _caption.text,
        theme: _theme,
      );
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on ApiException catch (error) {
      _show(error.message);
    } catch (_) {
      _show('Publication impossible pour le moment.');
    } finally {
      if (mounted) setState(() => _publishing = false);
    }
  }

  void _show(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _showVideoLocked() async {
    final open = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Portfolio vidéo'),
        content: const Text(
          'La publication de vidéos fait partie de la formule PRO. '
          'Votre formule actuelle permet de publier des photos.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Plus tard'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Voir les offres'),
          ),
        ],
      ),
    );
    if (open == true && mounted) {
      await Navigator.of(
        context,
      ).push(MaterialPageRoute<void>(builder: (_) => const SubscriptionPage()));
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final categories = appState.allCategories;
    return Scaffold(
      appBar: AppBar(title: const Text('Nouvelle publication')),
      body: SafeArea(
        child: ContentWidth(
          max: 640,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(22, 12, 22, 32),
            children: [
              SectionHeader(
                eyebrow: widget.salonName.toUpperCase(),
                title: 'Montrez votre savoir-faire',
                subtitle: 'Publiez une photo ou une courte vidéo dans le feed beauté.',
              ),
              const SizedBox(height: 18),
              Container(
                height: 220,
                decoration: BoxDecoration(
                  color: palette.surfaceAlt,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: palette.border),
                ),
                clipBehavior: Clip.antiAlias,
                child: _bytes == null
                    ? Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.perm_media_outlined,
                            color: palette.goldDeep,
                            size: 38,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Aucun média sélectionné',
                            style: TextStyle(
                              color: palette.muted,
                              fontSize: 12.5,
                            ),
                          ),
                        ],
                      )
                    : _isVideo
                    ? Stack(
                        fit: StackFit.expand,
                        children: [
                          const ColoredBox(color: Color(0xFF151515)),
                          Center(
                            child: Icon(
                              Icons.play_circle_fill_rounded,
                              color: palette.accent,
                              size: 64,
                            ),
                          ),
                          Positioned(
                            left: 12,
                            right: 12,
                            bottom: 10,
                            child: Text(
                              _filename ?? 'Vidéo',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 11,
                              ),
                            ),
                          ),
                        ],
                      )
                    : Image.memory(_bytes!, fit: BoxFit.cover),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _publishing ? null : () => _pick(video: false),
                      icon: const Icon(Icons.photo_outlined, size: 18),
                      label: const Text('Photo'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _publishing
                          ? null
                          : widget.videoAllowed
                          ? () => _pick(video: true)
                          : _showVideoLocked,
                      icon: Icon(
                        widget.videoAllowed
                            ? Icons.videocam_outlined
                            : Icons.lock_outline_rounded,
                        size: 18,
                      ),
                      label: const Text('Vidéo'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              TextField(
                controller: _caption,
                maxLines: 4,
                maxLength: 2200,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  labelText: context.tr('Légende'),
                  hintText: 'Décrivez le soin, l’ambiance, le résultat…',
                  alignLabelWithHint: true,
                ),
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<String?>(
                initialValue: _theme,
                decoration: const InputDecoration(
                  labelText: 'Thème beauté',
                  prefixIcon: Icon(Icons.auto_awesome_outlined),
                ),
                items: [
                  const DropdownMenuItem<String?>(
                    value: null,
                    child: Text('Aucun thème'),
                  ),
                  for (final category in categories)
                    DropdownMenuItem<String?>(
                      value: category.slug,
                      child: Text(category.name),
                    ),
                ],
                onChanged: _publishing
                    ? null
                    : (value) => setState(() => _theme = value),
              ),
              const SizedBox(height: 26),
              FilledButton.icon(
                onPressed: _publishing ? null : _publish,
                style: FilledButton.styleFrom(
                  backgroundColor: palette.action,
                  foregroundColor: palette.onAction,
                  minimumSize: const Size.fromHeight(52),
                ),
                icon: _publishing
                    ? SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: palette.onAction,
                        ),
                      )
                    : const Icon(Icons.publish_rounded, size: 18),
                label: Text(
                  _publishing ? 'Publication…' : 'Publier dans le feed',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
