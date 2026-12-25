import 'package:flutter/material.dart' hide Text;
import 'package:flutter/material.dart' as material;

import '../l10n/app_text.dart';
import '../models/professional_profile.dart';
import '../services/api_client.dart';
import '../services/reviews_service.dart';
import '../theme/app_layout.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../widgets/liquid_glass.dart';
import '../widgets/premium_glass.dart';
import '../widgets/premium_profile_card.dart';
import '../widgets/premium_widgets.dart';
import '../widgets/section_header.dart';
import '../widgets/rating_stars.dart';
import '../widgets/salon_image.dart';

/// Public profile of one professional: aggregate stars and verified reviews.
class ProfessionalProfilePage extends StatefulWidget {
  const ProfessionalProfilePage({
    super.key,
    required this.professionalId,
    this.initialName,
    this.initialAvatarUrl,
    this.service,
  });

  final String professionalId;
  final String? initialName;
  final String? initialAvatarUrl;
  final ReviewsService? service;

  @override
  State<ProfessionalProfilePage> createState() =>
      _ProfessionalProfilePageState();
}

class _ProfessionalProfilePageState extends State<ProfessionalProfilePage> {
  late final ReviewsService _service = widget.service ?? ReviewsService();
  ProfessionalProfile? _profile;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final profile = await _service.professionalProfile(widget.professionalId);
      if (!mounted) return;
      setState(() {
        _profile = profile;
        _loading = false;
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.message;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Impossible de charger ce profil professionnel.';
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Scaffold(
      appBar: AppBar(
        title: material.Text(
          widget.initialName ?? 'Profil professionnel',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
      body: SafeArea(
        child: ContentWidth(
          max: 860,
          child: RefreshIndicator(onRefresh: _load, child: _buildBody(palette)),
        ),
      ),
    );
  }

  Widget _buildBody(AppPalette palette) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return ListView(
        padding: const EdgeInsets.all(24),
        children: [
          EmptyState(
            icon: Icons.person_search_outlined,
            title: 'Profil indisponible',
            message: _error!,
            action: FilledButton(
              onPressed: _load,
              child: const Text('Réessayer'),
            ),
          ),
        ],
      );
    }
    final profile = _profile;
    if (profile == null) return const SizedBox.shrink();

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
      children: [
        _ProfileHeader(profile: profile),
        const SizedBox(height: 18),
        _SalonCard(salon: profile.salon),
        if (profile.services.isNotEmpty) ...[
          const SizedBox(height: 24),
          const SectionHeader(
            eyebrow: 'PRESTATIONS',
            title: 'Ses services',
          ),
          const SizedBox(height: 10),
          _ServicesCard(services: profile.services),
        ],
        const SizedBox(height: 24),
        SectionHeader(
          eyebrow: 'AVIS CLIENTS',
          title: profile.isNew
              ? 'Nouveau talent'
              : '${profile.reviewCount} avis vérifié${profile.reviewCount > 1 ? 's' : ''}',
          subtitle: 'Publiés après une réservation terminée.',
        ),
        const SizedBox(height: 10),
        if (profile.reviews.isEmpty)
          _NewTalentCard(name: profile.name)
        else
          for (final review in profile.reviews)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _ReviewCard(review: review),
            ),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.verified_outlined, size: 13, color: palette.muted),
            const SizedBox(width: 5),
            Flexible(
              child: Text(
                'Seuls les clients ayant terminé une réservation peuvent laisser un avis.',
                textAlign: TextAlign.center,
                style: TextStyle(color: palette.muted, fontSize: 10),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _ProfileHeader extends StatelessWidget {
  const _ProfileHeader({required this.profile});

  final ProfessionalProfile profile;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final bio = profile.bio?.trim() ?? '';
    final title = profile.title?.trim() ?? '';
    return DarkGlassCard(
      radius: 28,
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              GradientRingAvatar(
                label: Formatters.initials(profile.name),
                imageUrl: profile.avatarUrl,
                size: 80,
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    material.Text(
                      profile.name,
                      style: text.headlineSmall?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        height: 1.15,
                      ),
                    ),
                    if (title.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      material.Text(
                        title,
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.66),
                          fontSize: 12.5,
                        ),
                      ),
                    ],
                    const SizedBox(height: 10),
                    RatingStars(
                      rating: profile.rating,
                      reviewCount: profile.reviewCount,
                      size: 13,
                      onDark: true,
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (bio.isNotEmpty) ...[
            const SizedBox(height: 14),
            material.Text(
              bio,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.72),
                fontSize: 12.5,
                height: 1.5,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _SalonCard extends StatelessWidget {
  const _SalonCard({required this.salon});

  final ProfessionalSalonSummary salon;

  @override
  Widget build(BuildContext context) {
    return PremiumGlassPanel(
      radius: 18,
      glow: 0.6,
      padding: const EdgeInsets.all(10),
      child: Row(
        children: [
          SizedBox(
            width: 46,
            height: 46,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: SalonImage(url: salon.coverImage),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                material.Text(
                  salon.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                material.Text(
                  salon.city,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.62),
                    fontSize: 10.5,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                context.tr('SALON'),
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.5),
                  fontSize: 7.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.1,
                ),
              ),
              const SizedBox(height: 2),
              RatingStars(
                rating: salon.rating,
                reviewCount: salon.reviewCount,
                size: 9.5,
                onDark: true,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ServicesCard extends StatelessWidget {
  const _ServicesCard({required this.services});

  final List<ProfessionalProfileService> services;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return LiquidGlass(
      radius: 20,
      blur: 16,
      glow: 0.35,
      frost: 0.12,
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
      child: Column(
        children: [
          for (var index = 0; index < services.length; index++) ...[
            if (index > 0) Divider(height: 1, color: palette.border),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
              child: Row(
                children: [
                  Expanded(
                    child: material.Text(
                      services[index].name,
                      style: TextStyle(
                        color: palette.ink,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Text(
                    Formatters.duration(services[index].durationMinutes),
                    style: TextStyle(color: palette.muted, fontSize: 10.5),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    Formatters.price(services[index].price),
                    style: TextStyle(
                      color: palette.ink,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _NewTalentCard extends StatelessWidget {
  const _NewTalentCard({required this.name});

  final String name;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return LiquidGlass(
      radius: 20,
      blur: 16,
      glow: 0.35,
      frost: 0.12,
      padding: const EdgeInsets.all(18),
      child: Column(
        children: [
          Icon(Icons.auto_awesome_rounded, color: palette.gold, size: 26),
          const SizedBox(height: 8),
          material.Text(
            '$name est un nouveau talent',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: palette.ink,
              fontSize: 13,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Pas encore d’avis. Les premiers clients peuvent découvrir ce professionnel dès maintenant.',
            textAlign: TextAlign.center,
            style: TextStyle(color: palette.muted, fontSize: 11, height: 1.45),
          ),
        ],
      ),
    );
  }
}

class _ReviewCard extends StatelessWidget {
  const _ReviewCard({required this.review});

  final ProfessionalReview review;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return LiquidGlass(
      radius: 18,
      blur: 16,
      glow: 0.25,
      frost: 0.1,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 15,
                backgroundColor: palette.beigeSoft,
                child: Text(
                  Formatters.initials(review.authorName),
                  style: TextStyle(
                    color: palette.goldDeep,
                    fontSize: 9,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: material.Text(
                  review.authorName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: palette.ink,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Text(
                Formatters.shortDate(review.createdAt),
                style: TextStyle(color: palette.muted, fontSize: 9.5),
              ),
            ],
          ),
          const SizedBox(height: 8),
          RatingStars(
            rating: review.rating.toDouble(),
            reviewCount: 1,
            size: 11,
            showCount: false,
          ),
          if (review.comment != null && review.comment!.trim().isNotEmpty) ...[
            const SizedBox(height: 6),
            material.Text(
              review.comment!,
              style: TextStyle(
                color: palette.inkSoft,
                fontSize: 12,
                height: 1.45,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
