import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../config/app_config.dart';
import '../theme/app_theme.dart';

/// Network image with a premium loading/fallback treatment.
class SalonImage extends StatelessWidget {
  const SalonImage({
    super.key,
    required this.url,
    this.icon = Icons.storefront_rounded,
    this.fit = BoxFit.cover,
    this.fadeIn = true,
  });

  final String url;
  final IconData icon;
  final BoxFit fit;
  final bool fadeIn;

  @override
  Widget build(BuildContext context) {
    if (url.isEmpty) return _Fallback(icon: icon);
    return CachedNetworkImage(
      imageUrl: AppConfig.mediaUrl(url),
      fit: fit,
      width: double.infinity,
      height: double.infinity,
      fadeInDuration: fadeIn
          ? const Duration(milliseconds: 320)
          : Duration.zero,
      fadeOutDuration: const Duration(milliseconds: 120),
      placeholder: (context, _) => _Fallback(icon: icon, loading: true),
      errorWidget: (context, _, _) => _Fallback(icon: icon),
    );
  }
}

class _Fallback extends StatelessWidget {
  const _Fallback({required this.icon, this.loading = false});

  final IconData icon;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: palette.isDark
              ? [const Color(0xFF2A2620), const Color(0xFF171614)]
              : [palette.beigeSoft, palette.surfaceAlt],
        ),
      ),
      child: Center(
        child: loading
            ? SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 1.6,
                  color: palette.goldDeep,
                ),
              )
            : Icon(icon, color: palette.goldDeep, size: 34),
      ),
    );
  }
}
