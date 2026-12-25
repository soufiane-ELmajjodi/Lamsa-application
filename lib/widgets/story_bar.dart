import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:flutter/material.dart' as material;

import '../config/app_config.dart';
import '../l10n/app_text.dart';
import '../models/feed_post.dart';
import '../theme/app_theme.dart';

/// Instagram-style story circles at the top of the discovery feed.
class StoryBar extends StatelessWidget {
  const StoryBar({
    super.key,
    required this.groups,
    required this.isProvider,
    required this.onOpenGroup,
    required this.onCreateStory,
    required this.onCreatePost,
  });

  final List<FeedStoryGroup> groups;
  final bool isProvider;
  final ValueChanged<int> onOpenGroup;
  final VoidCallback onCreateStory;
  final VoidCallback onCreatePost;

  @override
  Widget build(BuildContext context) {
    if (groups.isEmpty && !isProvider) return const SizedBox.shrink();
    final palette = AppPalette.of(context);
    return SizedBox(
      height: 96,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        children: [
          if (isProvider) ...[
            _ActionCircle(
              label: context.tr('Story'),
              icon: Icons.add_rounded,
              onTap: onCreateStory,
              accent: palette.gold,
            ),
            _ActionCircle(
              label: context.tr('Post'),
              icon: Icons.photo_camera_outlined,
              onTap: onCreatePost,
              accent: palette.accent,
            ),
            const SizedBox(width: 4),
          ],
          for (var index = 0; index < groups.length; index++)
            _StoryCircle(group: groups[index], onTap: () => onOpenGroup(index)),
        ],
      ),
    );
  }
}

class _ActionCircle extends StatelessWidget {
  const _ActionCircle({
    required this.label,
    required this.icon,
    required this.onTap,
    required this.accent,
  });

  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 72,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Column(
          children: [
            Container(
              width: 62,
              height: 62,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.1),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.45),
                  style: BorderStyle.solid,
                ),
              ),
              child: Icon(icon, color: Colors.white, size: 28),
            ),
            const SizedBox(height: 5),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 10,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StoryCircle extends StatelessWidget {
  const _StoryCircle({required this.group, required this.onTap});

  final FeedStoryGroup group;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final image = group.salon.coverImage ?? group.stories.first.mediaUrl;
    return SizedBox(
      width: 72,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Column(
          children: [
            Container(
              width: 64,
              height: 64,
              padding: const EdgeInsets.all(2.6),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: group.seen
                    ? null
                    : LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          palette.gold,
                          palette.accent,
                          palette.gender == AppGenderTheme.women
                              ? const Color(0xFFE58AA8)
                              : const Color(0xFF7CA7D9),
                        ],
                      ),
                color: group.seen ? Colors.white.withValues(alpha: 0.28) : null,
              ),
              child: Container(
                padding: const EdgeInsets.all(2),
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  color: Color(0xFF0B0B0B),
                ),
                child: ClipOval(
                  child: image.isEmpty
                      ? ColoredBox(
                          color: palette.inkSoft,
                          child: Center(
                            child: Text(
                              group.salon.name.isEmpty
                                  ? '?'
                                  : group.salon.name[0].toUpperCase(),
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        )
                      : CachedNetworkImage(
                          imageUrl: AppConfig.mediaUrl(image),
                          fit: BoxFit.cover,
                          placeholder: (_, _) =>
                              ColoredBox(color: palette.inkSoft),
                          errorWidget: (_, _, _) => ColoredBox(
                            color: palette.inkSoft,
                            child: Center(
                              child: Text(
                                group.salon.name.isEmpty
                                    ? '?'
                                    : group.salon.name[0].toUpperCase(),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ),
                        ),
                ),
              ),
            ),
            const SizedBox(height: 5),
            material.Text(
              group.salon.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: material.TextStyle(
                color: Colors.white.withValues(alpha: 0.92),
                fontSize: 9.5,
                fontWeight: group.seen ? FontWeight.w500 : FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
