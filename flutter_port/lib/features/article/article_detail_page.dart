import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/theme.dart';
import '../../data/models/article.dart';
import '../../widgets/article_share_button.dart';

/// Complete ArticleDetailPage matching React:
/// - Clean back header + responsive hero image with safe fallback
/// - Unclamped multi-line title & summary
/// - Unboxed `source · date` metadata row
/// - Monochrome accent CTA button to open original article
class ArticleDetailPage extends StatelessWidget {
  const ArticleDetailPage({
    super.key,
    required this.article,
    required this.onBack,
    required this.onOpenExternalUrl,
  });

  final ArticleData article;
  final VoidCallback onBack;
  final ValueChanged<String> onOpenExternalUrl;

  String _formatDate(String? raw) {
    if (raw == null || raw.trim().isEmpty) return '';
    final dt = DateTime.tryParse(raw.trim());
    if (dt == null) return raw.trim();
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    final local = dt.toLocal();
    final day = local.day.toString().padLeft(2, '0');
    return '$day/${months[local.month - 1]}/${local.year}';
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final isWide = MediaQuery.sizeOf(context).width >= 640;
    final dateText = _formatDate(article.publishedAt);
    final imageUrl = (article.imageUrl ?? '').trim();
    final source = (article.source ?? '').trim();
    final summary = (article.summary ?? '').trim();
    final url = (article.url ?? '').trim();

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(isWide ? 24 : 16, 16, isWide ? 24 : 16, 36),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Back Bar
              Container(
                padding: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  border: Border(bottom: BorderSide(color: p.line)),
                ),
                child: Row(
                  children: [
                    IconButton(
                      onPressed: onBack,
                      tooltip: 'back'.tr,
                      icon: Icon(Icons.arrow_back_rounded, color: p.ink),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        (article.title ?? '').trim().isNotEmpty
                            ? article.title!.trim()
                            : 'article'.tr,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: p.ink,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              if (imageUrl.isNotEmpty) ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: Container(
                    width: double.infinity,
                    height: isWide ? 280 : 210,
                    color: p.field,
                    child: Image.network(
                      imageUrl,
                      key: ValueKey(imageUrl),
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => Center(
                        child: Image.asset(
                          'assets/icons/ic_news.png',
                          fit: BoxFit.contain,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
              ],

              Text(
                article.title ?? '',
                softWrap: true,
                style: TextStyle(
                  fontSize: isWide ? 24 : 20,
                  fontWeight: FontWeight.w700,
                  height: 1.35,
                  color: p.ink,
                ),
              ),

              if (source.isNotEmpty || dateText.isNotEmpty) ...[
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (source.isNotEmpty)
                      Text(
                        source,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: p.badge,
                        ),
                      ),
                    if (source.isNotEmpty && dateText.isNotEmpty)
                      Text('·', style: TextStyle(fontSize: 12.5, color: p.muted)),
                    if (dateText.isNotEmpty)
                      Text(
                        dateText,
                        style: TextStyle(
                          fontSize: 12.5,
                          color: p.muted,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                  ],
                ),
              ],

              if (summary.isNotEmpty) ...[
                const SizedBox(height: 14),
                Text(
                  summary,
                  softWrap: true,
                  style: TextStyle(
                    fontSize: 15,
                    height: 1.65,
                    color: p.ink.withValues(alpha: 0.9),
                  ),
                ),
              ],

              const SizedBox(height: 18),
              Align(
                alignment: Alignment.centerRight,
                child: ArticleShareButton(article: article),
              ),

              if (url.isNotEmpty) ...[
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: () => onOpenExternalUrl(url),
                  style: FilledButton.styleFrom(
                    backgroundColor: p.accent,
                    foregroundColor: p.onAccent,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 12,
                    ),
                    shape: const StadiumBorder(),
                  ),
                  icon: const Icon(Icons.open_in_new_rounded, size: 18),
                  label: Text('read_original_article'.tr),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
