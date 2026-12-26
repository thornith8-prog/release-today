import 'dart:async';

import 'package:flutter/material.dart';

import '../core/analytics.dart';
import '../core/app_theme.dart';
import '../models/models.dart';
import '../services/repositories.dart';
import '../state/app_state.dart';
import 'animations.dart';
import 'article_image.dart';
import 'article_share_button.dart';

class ResultTile extends StatefulWidget {
  const ResultTile({
    super.key,
    required this.article,
    required this.streamKey,
    this.animateStream = true,
    this.searchQuery,
    this.selected = false,
    this.onTapOverride,
  });

  final ArticleData article;
  final String streamKey;
  final bool animateStream;
  final String? searchQuery;
  final bool selected;
  final VoidCallback? onTapOverride;

  @override
  State<ResultTile> createState() => _ResultTileState();
}

class _ResultTileState extends State<ResultTile> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final state = context.appStateRead;
    final a = widget.article;
    final title = (a.title ?? '').trim().isNotEmpty ? a.title!.trim() : 'Untitled';
    final summary = (a.summary ?? '').trim();
    final source = (a.source ?? '').trim();
    final published = (a.publishedAt ?? '').trim();
    final wide = MediaQuery.sizeOf(context).width >= 600;

    return RepaintBoundary(
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: () {
          unawaited(
            NewsRepository.trackClick(
              a.id,
              searchQuery: widget.searchQuery,
            ),
          );
          AppAnalytics.trackOutboundArticle(
            articleId: a.id,
            source: a.source,
            url: a.url,
          );
          if (widget.onTapOverride != null) {
            widget.onTapOverride!();
          } else {
            state.openArticle(a);
          }
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: widget.selected
                ? c.accentSoft.withAlpha(115)
                : _hovered
                    ? c.field
                    : c.card,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: widget.selected
                  ? c.accent
                  : _hovered
                      ? c.accent.withAlpha(115)
                      : c.line,
              width: widget.selected ? 1.4 : 1.0,
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ArticleImage(
                imageUrl: a.imageUrl,
                width: wide ? 132 : 94,
                height: wide ? 96 : 76,
                borderRadius: BorderRadius.circular(12),
                memCacheWidth: 320,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: StreamingText(
                            text: title,
                            cacheKey: '${widget.streamKey}:title',
                            animate: widget.animateStream,
                            speedMs: 18,
                            charsPerTick: 2,
                            maxLines: 2,
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: _hovered ? c.accent : c.ink,
                              height: 1.35,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        ArticleShareButton(article: a, compact: true),
                      ],
                    ),
                    if (summary.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      StreamingText(
                        text: summary,
                        cacheKey: '${widget.streamKey}:summary',
                        animate: widget.animateStream,
                        speedMs: 12,
                        charsPerTick: 3,
                        startDelayMs: 200,
                        maxLines: 3,
                        style: TextStyle(
                          fontSize: 13,
                          color: c.muted,
                          height: 1.45,
                        ),
                      ),
                    ],
                    if (source.isNotEmpty || published.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          if (source.isNotEmpty)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: c.accentSoft,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                source,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: c.badge,
                                ),
                              ),
                            ),
                          if (published.isNotEmpty)
                            Text(
                              published,
                              style: TextStyle(fontSize: 11.5, color: c.muted),
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ),
    );
  }
}
