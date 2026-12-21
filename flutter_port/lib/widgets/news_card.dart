import 'dart:async';
import 'dart:ui';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../core/app_theme.dart';
import '../models/models.dart';
import '../services/repositories.dart';
import '../state/app_state.dart';
import 'article_bookmark_button.dart';
import 'article_image.dart';
import 'article_share_button.dart';

class NewsCard extends StatefulWidget {
  const NewsCard({
    super.key,
    required this.article,
    this.width = 286,
    this.height = 240,
  });

  final ArticleData article;
  final double? width;
  final double height;

  @override
  State<NewsCard> createState() => _NewsCardState();
}

class _NewsCardState extends State<NewsCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final state = context.appStateRead;
    final a = widget.article;
    final title = (a.title ?? '').trim().isNotEmpty ? a.title!.trim() : 'Untitled';
    final published = (a.publishedAt ?? '').trim();
    final safeLogo = toSafeHttpUrl(a.logoUrl);

    return RepaintBoundary(
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: () {
          unawaited(NewsRepository.trackClick(a.id));
          state.openArticle(a);
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: _hovered ? c.accent.withAlpha(155) : c.line,
            ),
            boxShadow: [
              BoxShadow(
                color: (_hovered ? c.accent : Colors.black)
                    .withAlpha(_hovered ? 46 : 20),
                blurRadius: _hovered ? 20 : 10,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(17),
            child: Stack(
              fit: StackFit.expand,
              children: [
                // Background image with subtle hover zoom
                AnimatedScale(
                  scale: _hovered ? 1.04 : 1.0,
                  duration: const Duration(milliseconds: 260),
                  curve: Curves.easeOut,
                  child: ArticleImage(
                    imageUrl: a.imageUrl,
                    fit: BoxFit.cover,
                    memCacheWidth: 640,
                  ),
                ),

                // Gradient scrim
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.black.withAlpha(40),
                        Colors.black.withAlpha(35),
                        Colors.black.withAlpha(195),
                      ],
                      stops: const [0.0, 0.45, 1.0],
                    ),
                  ),
                ),

                // Top row: date badge + share button
                Positioned(
                  top: 10,
                  left: 10,
                  right: 10,
                  child: Row(
                    children: [
                      if (published.isNotEmpty)
                        Flexible(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.black.withAlpha(135),
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: Colors.white.withAlpha(45),
                              ),
                            ),
                            child: Text(
                              published,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w600,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                      const Spacer(),
                      ArticleBookmarkButton(
                        article: a,
                        onDarkBackground: true,
                        compact: true,
                      ),
                      const SizedBox(width: 6),
                      ArticleShareButton(
                        article: a,
                        onDarkBackground: true,
                        compact: true,
                      ),
                    ],
                  ),
                ),

                // Bottom frosted glass title box + source logo
                Positioned(
                  left: 10,
                  right: 10,
                  bottom: 10,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                      child: Container(
                        padding: const EdgeInsets.all(11),
                        decoration: BoxDecoration(
                          color: const Color(0xFF080D1B).withAlpha(178),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: Colors.white.withAlpha(38),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                                height: 1.32,
                              ),
                            ),
                            if ((a.source ?? '').trim().isNotEmpty) ...[
                              const SizedBox(height: 7),
                              Row(
                                children: [
                                  if (safeLogo != null) ...[
                                    ClipOval(
                                      child: CachedNetworkImage(
                                        imageUrl: safeLogo,
                                        width: 18,
                                        height: 18,
                                        memCacheWidth: 48,
                                        memCacheHeight: 48,
                                        fit: BoxFit.cover,
                                        errorWidget: (_, __, ___) =>
                                            const SizedBox.shrink(),
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                  ],
                                  Expanded(
                                    child: Text(
                                      a.source!.trim(),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w500,
                                        color: Colors.white.withAlpha(215),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
    );
  }
}
