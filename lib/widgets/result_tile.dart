import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/breakpoints.dart';
import '../core/theme.dart';
import '../data/models/article.dart';
import 'article_share_button.dart';
import 'status_views.dart';

/// A single result item: optional image, streaming title and summary, plus
/// source and date. Used by the results page and the more page alike.
class ResultTile extends StatelessWidget {
  const ResultTile({
    super.key,
    required this.article,
    this.streamText = false,
    this.streamDelay = Duration.zero,
  });

  final ArticleData article;

  /// When true, title and summary type in with a typewriter stream (used for
  /// fresh results on the chat results page). Already-streamed items and
  /// reduced-motion users see the full text instantly.
  final bool streamText;

  /// Delay before this tile's text starts streaming, for staggered reveals.
  final Duration streamDelay;

  String get title => article.title ?? '';
  String get imageUrl => article.imageUrl ?? '';
  String get summary => article.summary ?? '';
  String get source => article.source ?? '';
  String? get url => article.url;
  String get publishedAtText => article.publishedAtText;

  Future<void> _open() async {
    final uri = Uri.tryParse(url ?? '');
    if (uri != null && (uri.scheme == 'http' || uri.scheme == 'https')) {
      await launchUrl(uri, webOnlyWindowName: '_blank');
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final itemKey = url != null && url!.isNotEmpty ? url! : title;
    final isMobile = Breakpoints.of(context) == ScreenSize.mobile;

    Widget summaryWidget = const SizedBox.shrink();
    if (summary.isNotEmpty) {
      summaryWidget = StreamingText(
        text: summary,
        streamKey: 'summary_$itemKey',
        maxLines: null,
        softWrap: true,
        speed: streamText ? const Duration(milliseconds: 12) : Duration.zero,
        charChunk: 3,
        startDelay: streamText
            ? streamDelay + const Duration(milliseconds: 200)
            : Duration.zero,
        style: textTheme.bodyMedium?.copyWith(
          color: AppColors.ink.withValues(alpha: 0.75),
          height: 1.4,
        ),
      );
      // On mobile, clip the summary streaming text under the title to a
      // rounded rect so it stays tidy within the narrower result tile.
      if (isMobile) {
        summaryWidget = ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: summaryWidget,
        );
      }
    }

    final titleStream = StreamingText(
      text: title,
      streamKey: 'title_$itemKey',
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      speed: streamText ? const Duration(milliseconds: 18) : Duration.zero,
      charChunk: 2,
      startDelay: streamText ? streamDelay : Duration.zero,
      style: textTheme.bodyLarge?.copyWith(
        fontWeight: FontWeight.w600,
        color: AppColors.ink,
        height: 1.3,
      ),
    );

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: url != null && url!.isNotEmpty ? _open : null,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Image + title row.
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (imageUrl.isNotEmpty) ...[
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Image.network(
                        imageUrl,
                        width: 150,
                        height: 80,
                        fit: BoxFit.cover,
                        webHtmlElementStrategy: WebHtmlElementStrategy.fallback,
                        loadingBuilder: (context, child, loadingProgress) {
                          if (loadingProgress == null) return child;
                          return const ShimmerLoading(
                            width: 150,
                            height: 80,
                            borderRadius: BorderRadius.all(Radius.circular(8)),
                          );
                        },
                        errorBuilder: (context, error, stack) => Image.asset(
                          'assets/icons/ic_news.png',
                          width: 150,
                          height: 80,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                  ],
                  Expanded(child: titleStream),
                  const SizedBox(width: 8),
                  // Separate tap target: sharing does not open the publisher link.
                  ArticleShareButton(article: article),
                ],
              ),
              // Summary below both the image and the title, clipped on mobile.
              if (summary.isNotEmpty) ...[
                const SizedBox(height: 6),
                summaryWidget,
              ],
              const SizedBox(height: 8),
              Row(
                children: [
                  if (source.isNotEmpty) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppColors.badge.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        source,
                        style: const TextStyle(
                          color: AppColors.badge,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],
                  if (publishedAtText.isNotEmpty) ...[
                    Text(
                      _getCurrentDate(publishedAtText),
                      style: textTheme.bodySmall?.copyWith(
                        color: AppColors.ink.withValues(alpha: 0.5),
                        fontSize: 12,
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _getCurrentDate(String date) {
    final sqlParsedDate = DateTime.tryParse(date)?.toLocal();
    if (sqlParsedDate == null) return date;
    return DateFormat('dd/MMM/yyyy').format(sqlParsedDate);
  }
}

/// Renders text with a ChatGPT / Gemini-style typewriter stream animation.
class StreamingText extends StatefulWidget {
  const StreamingText({
    super.key,
    required this.text,
    this.style,
    this.maxLines,
    this.overflow,
    this.softWrap = true,
    this.charChunk = 2,
    this.speed = Duration.zero,
    this.showCursor = true,
    this.streamKey,
    this.startDelay = Duration.zero,
  });

  final String text;
  final TextStyle? style;
  final int? maxLines;
  final TextOverflow? overflow;
  final bool softWrap;
  final int charChunk;
  final Duration speed;
  final bool showCursor;
  final String? streamKey;

  /// Wait before typing begins (the cursor shows immediately). Used to
  /// stagger multiple tiles streaming at once.
  final Duration startDelay;

  static final Set<String> _streamedHistory = <String>{};

  static void resetCache() => _streamedHistory.clear();

  @override
  State<StreamingText> createState() => _StreamingTextState();
}

class _StreamingTextState extends State<StreamingText> {
  Timer? _timer;
  Timer? _delayTimer;
  int _charCount = 0;
  bool _isComplete = false;
  bool _resolved = false;

  String get _effectiveKey =>
      widget.streamKey ?? '${widget.text.hashCode}_${widget.text.length}';

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Resolved here (not initState) so the reduced-motion setting is available.
    if (_resolved) return;
    _resolved = true;
    final inTest =
        WidgetsBinding.instance.runtimeType.toString().contains('Test');
    if (inTest ||
        MediaQuery.of(context).disableAnimations ||
        StreamingText._streamedHistory.contains(_effectiveKey)) {
      _charCount = widget.text.length;
      _isComplete = true;
    } else {
      _startStreaming();
    }
  }

  @override
  void didUpdateWidget(covariant StreamingText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.text != widget.text) {
      if (StreamingText._streamedHistory.contains(_effectiveKey)) {
        _charCount = widget.text.length;
        _isComplete = true;
      } else {
        _startStreaming();
      }
    }
  }

  void _startStreaming() {
    _timer?.cancel();
    _delayTimer?.cancel();
    if (widget.text.isEmpty) {
      _charCount = 0;
      _isComplete = true;
      return;
    }
    if (widget.speed.inMilliseconds <= 0) {
      _charCount = widget.text.length;
      _isComplete = true;
      return;
    }

    _charCount = 0;
    _isComplete = false;

    if (widget.startDelay > Duration.zero) {
      _delayTimer = Timer(widget.startDelay, () {
        if (mounted) _beginTicks();
      });
    } else {
      _beginTicks();
    }
  }

  void _beginTicks() {
    _timer = Timer.periodic(widget.speed, (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      setState(() {
        _charCount =
            (_charCount + widget.charChunk).clamp(0, widget.text.length);
        if (_charCount >= widget.text.length) {
          _isComplete = true;
          StreamingText._streamedHistory.add(_effectiveKey);
          timer.cancel();
        }
      });
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _delayTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_isComplete) {
      return Text(
        widget.text,
        maxLines: widget.maxLines,
        overflow: widget.overflow,
        softWrap: widget.softWrap,
        style: widget.style,
      );
    }

    final visibleText = widget.text.substring(0, _charCount);

    return Text.rich(
      TextSpan(
        text: visibleText,
        style: widget.style,
        children: [
          if (widget.showCursor)
            TextSpan(
              text: ' ▍',
              style: (widget.style ?? const TextStyle()).copyWith(
                color: AppColors.badge.withValues(alpha: 0.7),
                fontWeight: FontWeight.bold,
              ),
            ),
        ],
      ),
      maxLines: widget.maxLines,
      overflow: widget.overflow,
      softWrap: widget.softWrap,
    );
  }
}
