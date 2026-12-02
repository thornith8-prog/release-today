import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../data/models/article.dart';
import 'article_share_button.dart';

/// Responsive article row/card for ResultsPage, MorePage, and AgentPage.
///
/// Key improvements:
/// - Titles wrap cleanly across unlimited lines (`softWrap: true`, no truncation).
/// - Stacks vertically on narrow mobile screens (< 560px) and lays out horizontally
///   on wider phones, tablets, and desktop windows.
/// - Clean unboxed metadata (`source · date`) without pill clutter.
class ResultTile extends StatelessWidget {
  const ResultTile({
    super.key,
    required this.article,
    this.onTap,
  });

  final ArticleData article;
  final VoidCallback? onTap;

  String _formatDate(String? raw) {
    if (raw == null || raw.trim().isEmpty) return '';
    final dt = DateTime.tryParse(raw.trim());
    if (dt == null) return raw.trim();
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    final local = dt.toLocal();
    return '${months[local.month - 1]} ${local.day}, ${local.year}';
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final title = (article.title ?? '').trim();
    final summary = (article.summary ?? '').trim();
    final source = (article.source ?? '').trim();
    final dateText = _formatDate(article.publishedAt);
    final imageUrl = (article.imageUrl ?? '').trim();

    return LayoutBuilder(
      builder: (context, constraints) {
        final isCompact = constraints.maxWidth < 560;

        final thumb = ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Container(
            width: isCompact ? double.infinity : 156,
            height: isCompact ? 176 : 96,
            color: p.field,
            child: imageUrl.isEmpty
                ? Icon(Icons.article_outlined, color: p.muted, size: 28)
                : Image.network(
                    imageUrl,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => Center(
                      child: Icon(
                        Icons.broken_image_outlined,
                        color: p.muted,
                        size: 26,
                      ),
                    ),
                  ),
          ),
        );

        final body = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (title.isNotEmpty)
              Text(
                title,
                softWrap: true,
                style: TextStyle(
                  fontSize: isCompact ? 15.5 : 16,
                  fontWeight: FontWeight.w600,
                  height: 1.4,
                  color: p.ink,
                ),
              ),
            if (summary.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                summary,
                softWrap: true,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13.5,
                  height: 1.45,
                  color: p.muted,
                ),
              ),
            ],
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 6,
                    runSpacing: 2,
                    children: [
                      if (source.isNotEmpty)
                        Text(
                          source,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: p.ink,
                          ),
                        ),
                      if (source.isNotEmpty && dateText.isNotEmpty)
                        Text(
                          '·',
                          style: TextStyle(fontSize: 12, color: p.muted),
                        ),
                      if (dateText.isNotEmpty)
                        Text(
                          dateText,
                          style: TextStyle(
                            fontSize: 12,
                            color: p.muted,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                    ],
                  ),
                ),
                ArticleShareButton(article: article),
              ],
            ),
          ],
        );

        return InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            child: isCompact
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      thumb,
                      const SizedBox(height: 12),
                      body,
                    ],
                  )
                : Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      thumb,
                      const SizedBox(width: 14),
                      Expanded(child: body),
                    ],
                  ),
          ),
        );
      },
    );
  }
}
