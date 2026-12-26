import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/analytics.dart';
import '../core/app_theme.dart';
import '../models/models.dart';
import '../services/repositories.dart';
import '../state/app_state.dart';
import '../utils/ads_utils.dart';
import '../utils/reading_utils.dart';
import '../widgets/article_image.dart';
import '../widgets/article_share_button.dart';
import '../widgets/display_ad_slot.dart';
import '../widgets/pill_button.dart';

class ArticleDetailScreen extends StatefulWidget {
  const ArticleDetailScreen({
    super.key,
    required this.article,
    this.embeddedInSplitPane = false,
  });

  final ArticleData article;
  final bool embeddedInSplitPane;

  @override
  State<ArticleDetailScreen> createState() => _ArticleDetailScreenState();
}

class _ArticleDetailScreenState extends State<ArticleDetailScreen> {
  final ScrollController _scrollCtrl = ScrollController();
  double _readProgress = 0.0;

  @override
  void initState() {
    super.initState();
    _scrollCtrl.addListener(_onScroll);
  }

  @override
  void didUpdateWidget(covariant ArticleDetailScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.article.id != widget.article.id ||
        oldWidget.article.url != widget.article.url) {
      _readProgress = 0.0;
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.jumpTo(0);
      }
    }
  }

  @override
  void dispose() {
    _scrollCtrl.removeListener(_onScroll);
    _scrollCtrl.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollCtrl.hasClients) return;
    final max = _scrollCtrl.position.maxScrollExtent;
    final next = max <= 0 ? 0.0 : (_scrollCtrl.offset / max).clamp(0.0, 1.0);
    if ((next - _readProgress).abs() >= 0.01) {
      setState(() => _readProgress = next);
    }
  }

  Future<void> _openOriginal(BuildContext context) async {
    final safe = toSafeHttpUrl(widget.article.url);
    if (safe == null) return;
    unawaited(NewsRepository.trackClick(widget.article.id));
    AppAnalytics.trackOutboundArticle(
      articleId: widget.article.id,
      source: widget.article.source,
      url: safe,
    );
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
    final article = widget.article;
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
    final readingMinutes = estimateReadingMinutes(article);
    final bodyFontSize = state.readerFontSize.bodyFontSize;

    return Column(
      children: [
        // Top scroll reading progress bar
        SizedBox(
          height: 3,
          child: LinearProgressIndicator(
            value: _readProgress,
            backgroundColor: Colors.transparent,
            valueColor: AlwaysStoppedAnimation<Color>(c.accent),
          ),
        ),
        Expanded(
          child: ListView(
            controller: _scrollCtrl,
            padding: EdgeInsets.fromLTRB(
              widget.embeddedInSplitPane ? 16 : 18,
              16,
              widget.embeddedInSplitPane ? 16 : 18,
              40,
            ),
            children: [
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 780),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Top action row: Back (omitted in split pane), Reader font size, Share
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        alignment: widget.embeddedInSplitPane
                            ? WrapAlignment.end
                            : WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          if (!widget.embeddedInSplitPane)
                            PillButton(
                              label: state.t('back'),
                              icon: Icons.arrow_back_rounded,
                              variant: PillButtonVariant.outlined,
                              compact: true,
                              onPressed:
                                  state.canGoBack ? state.goBack : state.goHome,
                            ),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _FontSizeControl(
                                current: state.readerFontSize,
                                onSelect: state.setReaderFontSize,
                              ),
                              const SizedBox(width: 8),
                              ArticleShareButton(article: article),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),

                      const DisplayAdSlot(
                        placement: AdPlacementArea.articleTop,
                      ),
                      const SizedBox(height: 14),

                      // Source, Category, Published date, Reading time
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
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.schedule_rounded,
                                size: 14,
                                color: c.muted,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                state.t('min_read', {'min': readingMinutes}),
                                style: TextStyle(fontSize: 12.5, color: c.muted),
                              ),
                            ],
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

                      // Summary / Body with adjustable reader font size
                      if (summary.isNotEmpty)
                        Container(
                          padding: const EdgeInsets.all(18),
                          decoration: BoxDecoration(
                            color: c.card,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: c.line),
                          ),
                          child: SelectableText(
                            summary,
                            style: TextStyle(
                              fontSize: bodyFontSize,
                              color: c.ink,
                              height: 1.7,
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
                      const DisplayAdSlot(
                        placement: AdPlacementArea.articleBottom,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _FontSizeControl extends StatelessWidget {
  const _FontSizeControl({
    required this.current,
    required this.onSelect,
  });

  final ReaderFontSize current;
  final ValueChanged<ReaderFontSize> onSelect;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    const options = [
      (size: ReaderFontSize.sm, label: 'A-'),
      (size: ReaderFontSize.md, label: 'A'),
      (size: ReaderFontSize.lg, label: 'A+'),
    ];
    return Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: c.field,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: c.line),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: options.map((opt) {
          final active = opt.size == current;
          return InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: () => onSelect(opt.size),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
              decoration: BoxDecoration(
                color: active ? c.card : Colors.transparent,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                opt.label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: active ? c.accent : c.muted,
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}
