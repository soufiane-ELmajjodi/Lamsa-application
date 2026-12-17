import 'dart:typed_data';

import 'package:flutter/material.dart' hide Text;
import 'package:image_picker/image_picker.dart';

import '../l10n/app_text.dart';
import '../services/api_client.dart';
import '../services/feed_service.dart';
import '../theme/app_layout.dart';
import '../theme/app_theme.dart';
import 'subscription_page.dart';

/// Instagram-style story composer: photo or short video, alive for 24 hours.
class StoryComposerPage extends StatefulWidget {
  const StoryComposerPage({
    super.key,
    required this.salonId,
    required this.salonName,
    this.videoAllowed = true,
    this.service,
  });

  final String salonId;
  final String salonName;
  final bool videoAllowed;
  final FeedService? service;

  @override
  State<StoryComposerPage> createState() => _StoryComposerPageState();
}

class _StoryComposerPageState extends State<StoryComposerPage> {
  late final FeedService _feed = widget.service ?? FeedService();
  final _caption = TextEditingController();
  Uint8List? _bytes;
  String? _filename;
  String? _contentType;
  bool _isVideo = false;
  bool _publishing = false;

  @override
  void dispose() {
    _caption.dispose();
    super.dispose();
  }

  Future<void> _pick({required bool video}) async {
    if (video && !widget.videoAllowed) {
      _showVideoLocked();
      return;
    }
    final picker = ImagePicker();
    final XFile? file;
    try {
      file = video
          ? await picker.pickVideo(
              source: ImageSource.gallery,
              maxDuration: const Duration(seconds: 30),
            )
          : await picker.pickImage(
              source: ImageSource.gallery,
              imageQuality: 88,
              maxWidth: 1600,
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
    if (bytes == null) {
      _show('Choisissez une photo ou une vidéo.');
      return;
    }
    if (_isVideo && !widget.videoAllowed) {
      _showVideoLocked();
      return;
    }
    if (_publishing) return;
    setState(() => _publishing = true);
    try {
      await _feed.publishStory(
        salonId: widget.salonId,
        bytes: bytes,
        filename: _filename ?? (_isVideo ? 'story.mp4' : 'story.jpg'),
        contentType: _contentType,
        caption: _caption.text,
      );
      if (mounted) Navigator.of(context).pop(true);
    } on ApiException catch (error) {
      _show(error.message);
    } catch (_) {
      _show('Publication de la story impossible.');
    } finally {
      if (mounted) setState(() => _publishing = false);
    }
  }

  Future<void> _showVideoLocked() async {
    final open = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Story vidéo'),
        content: const Text(
          'Les stories vidéo font partie de la formule PRO. '
          'Vous pouvez publier une story photo avec votre formule actuelle.',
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

  void _show(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Scaffold(
      backgroundColor: const Color(0xFF0E0D0B),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        foregroundColor: Colors.white,
        elevation: 0,
        title: Text(
          widget.salonName,
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
        ),
      ),
      body: SafeArea(
        child: ContentWidth(
          max: 560,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
            children: [
              const Text(
                'Nouvelle story',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.6,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Visible 24 heures auprès des clients. '
                'Ajoutez une photo ou une courte vidéo.',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.65),
                  fontSize: 12,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 16),
              Container(
                height: 360,
                decoration: BoxDecoration(
                  color: const Color(0xFF1A1916),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.1),
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: _bytes == null
                    ? Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.auto_awesome_outlined,
                            color: palette.gold,
                            size: 42,
                          ),
                          const SizedBox(height: 10),
                          Text(
                            'Choisissez un média pour votre story',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.6),
                              fontSize: 12,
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
                              color: palette.gold,
                              size: 64,
                            ),
                          ),
                          Positioned(
                            left: 14,
                            right: 14,
                            bottom: 12,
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
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        side: BorderSide(
                          color: Colors.white.withValues(alpha: 0.25),
                        ),
                      ),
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
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        side: BorderSide(
                          color: Colors.white.withValues(alpha: 0.25),
                        ),
                      ),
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
              const SizedBox(height: 14),
              TextField(
                controller: _caption,
                maxLines: 2,
                maxLength: 500,
                style: const TextStyle(color: Colors.white),
                decoration: InputDecoration(
                  labelText: context.tr('Légende (facultatif)'),
                  labelStyle: TextStyle(
                    color: Colors.white.withValues(alpha: 0.6),
                  ),
                  counterStyle: TextStyle(
                    color: Colors.white.withValues(alpha: 0.4),
                  ),
                  filled: true,
                  fillColor: const Color(0xFF1A1916),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: _publishing ? null : _publish,
                style: FilledButton.styleFrom(
                  backgroundColor: palette.gold,
                  foregroundColor: palette.onGold,
                  minimumSize: const Size.fromHeight(52),
                ),
                icon: _publishing
                    ? SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: palette.onGold,
                        ),
                      )
                    : const Icon(Icons.add_circle_outline_rounded, size: 18),
                label: Text(
                  _publishing ? 'Publication…' : 'Publier ma story',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
