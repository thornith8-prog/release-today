import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/app_theme.dart';
import '../models/models.dart';
import '../services/repositories.dart';
import '../state/app_state.dart';
import '../utils/ads_utils.dart';
import '../widgets/article_image.dart';
import '../widgets/article_share_button.dart';
import '../widgets/display_ad_slot.dart';
import '../widgets/pill_button.dart';

class ArticleDetailScreen extends StatelessWidget {
  const ArticleDetailScreen({
    super.key,
    required this.article,
  });

  final ArticleData article;

  Future<void> _openOriginal(BuildContext context) async {
    final safe = toSafeHttpUrl(article.url);
    if (safe == null) return;
    unawaited(NewsRepository.trackClick(article.id));
    final ok = await launchUrl(
      Uri.parse(safe),
      mode: LaunchMode.externalApplication,
    );
    if (!ok && context.mounted) {
      context.appStateRead.showToast(
        context.appStateRead.t('could_not_open_link'),
        type: ToastType.error,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final state = context.appState;
    final title = (article.title ?? '').trim().isNotEmpty
        ? article.title!.trim()
        : state.t('article');
    final summary = (article.summary ?? '').trim();
    final source = (article.source ?? '').trim();
    final author = (article.author ?? '').trim();
    final category = (article.category ?? '').trim();
    final published = (article.publishedAt ?? '').trim();
    final safeLogo = toSafeHttpUrl(article.logoUrl);
    final safeUrl = toSafeHttpUrl(article.url);

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 40),
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 780),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Top action row
                Row(
                  children: [
                    PillButton(
                      label: state.t('back'),
                      icon: Icons.arrow_back_rounded,
                      variant: PillButtonVariant.outlined,
                      compact: true,
                      onPressed: state.canGoBack ? state.goBack : state.goHome,
                    ),
                    const Spacer(),
                    ArticleShareButton(article: article),
                  ],
                ),
                const SizedBox(height: 16),

                const DisplayAdSlot(placement: AdPlacementArea.articleTop),
                const SizedBox(height: 14),

                // Category & Source chips
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (source.isNotEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: c.field,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(color: c.line),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (safeLogo != null) ...[
                              ClipOval(
                                child: CachedNetworkImage(
                                  imageUrl: safeLogo,
                                  width: 16,
                                  height: 16,
                                  fit: BoxFit.cover,
                                  errorWidget: (_, __, ___) =>
                                      const SizedBox.shrink(),
                                ),
                              ),
                              const SizedBox(width: 6),
                            ],
                            Text(
                              source,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: c.ink,
                              ),
                            ),
                          ],
                        ),
                      ),
                    if (category.isNotEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: c.accentSoft,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          category,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: c.muted,
                          ),
                        ),
                      ),
                    if (published.isNotEmpty)
                      Text(
                        published,
                        style: TextStyle(fontSize: 12.5, color: c.muted),
                      ),
                  ],
                ),
                const SizedBox(height: 14),

                // Article Title
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 25,
                    fontWeight: FontWeight.w700,
                    color: c.ink,
                    height: 1.28,
                    letterSpacing: -0.4,
                  ),
                ),
                if (author.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    author,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: c.muted,
                    ),
                  ),
                ],
                const SizedBox(height: 18),

                // Hero Image
                AspectRatio(
                  aspectRatio: 16 / 9,
                  child: ArticleImage(
                    imageUrl: article.imageUrl,
                    fit: BoxFit.cover,
                    borderRadius: BorderRadius.circular(18),
                    memCacheWidth: 1080,
                  ),
                ),
                const SizedBox(height: 20),

                // Summary / Body
                if (summary.isNotEmpty)
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: c.field,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: c.line),
                    ),
                    child: SelectableText(
                      summary,
                      style: TextStyle(
                        fontSize: 15.5,
                        color: c.ink,
                        height: 1.65,
                      ),
                    ),
                  ),

                const SizedBox(height: 22),

                if (safeUrl != null)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: PillButton(
                      label: state.t('read_original_article'),
                      icon: Icons.open_in_new_rounded,
                      variant: PillButtonVariant.primary,
                      onPressed: () => _openOriginal(context),
                    ),
                  ),

                const SizedBox(height: 22),
                const DisplayAdSlot(placement: AdPlacementArea.articleBottom),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
