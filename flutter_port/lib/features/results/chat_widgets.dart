import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/theme.dart';
import '../../data/models/article.dart';
import '../../data/models/chat_turn.dart';
import '../../widgets/brand_logo.dart';
import '../../widgets/result_tile.dart';

/// Chat AI bubbles, typing indicator, error banner, empty card, and turn view
/// matching React `ChatWidgets.tsx` with BrandLogo and full multi-line text wrapping.
class ChatBubble extends StatelessWidget {
  const ChatBubble({
    super.key,
    required this.isUser,
    required this.child,
  });

  final bool isUser;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    if (isUser) {
      return Align(
        alignment: Alignment.centerRight,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: MediaQuery.sizeOf(context).width >= 640 ? 640 : 320,
          ),
          child: Container(
            margin: const EdgeInsets.symmetric(vertical: 2),
            decoration: BoxDecoration(
              color: p.field,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(18),
                topRight: Radius.circular(18),
                bottomLeft: Radius.circular(18),
                bottomRight: Radius.circular(4),
              ),
              border: Border.all(color: p.line.withValues(alpha: 0.5)),
            ),
            child: child,
          ),
        ),
      );
    }

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(vertical: 2),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: p.line),
      ),
      child: child,
    );
  }
}

class ChatAssistantHeader extends StatelessWidget {
  const ChatAssistantHeader({
    super.key,
    required this.count,
    this.onRetry,
  });

  final int count;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: p.line.withValues(alpha: 0.6)),
        ),
      ),
      child: Row(
        children: [
          const BrandLogo(size: 24),
          const SizedBox(width: 8),
          Expanded(
            child: Wrap(
              spacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  'app_name'.tr,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: p.ink,
                  ),
                ),
                if (count > 0) ...[
                  Text('·', style: TextStyle(fontSize: 12, color: p.muted)),
                  Text(
                    'results_count'.trParams({'count': '$count'}),
                    style: TextStyle(
                      fontSize: 12,
                      color: p.muted,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (onRetry != null)
            IconButton(
              onPressed: onRetry,
              tooltip: 'retry'.tr,
              icon: Icon(Icons.refresh_rounded, size: 17, color: p.muted),
            ),
        ],
      ),
    );
  }
}

class ChatTypingIndicator extends StatelessWidget {
  const ChatTypingIndicator({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: 16,
          height: 16,
          child: CircularProgressIndicator(strokeWidth: 2, color: p.accent),
        ),
        const SizedBox(width: 10),
        Text(
          'searching_news'.tr,
          style: TextStyle(
            fontSize: 13,
            fontStyle: FontStyle.italic,
            fontWeight: FontWeight.w600,
            color: p.muted,
          ),
        ),
      ],
    );
  }
}

class ChatErrorBanner extends StatelessWidget {
  const ChatErrorBanner({
    super.key,
    required this.message,
    required this.onRetry,
  });

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 4),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: p.danger.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: p.danger.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.error_outline, size: 18, color: p.danger),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  message,
                  softWrap: true,
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.4,
                    color: p.danger,
                  ),
                ),
              ),
            ],
          ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: onRetry,
              child: Text(
                'retry'.tr,
                style: TextStyle(color: p.danger, fontWeight: FontWeight.w600),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class ChatEmpty extends StatelessWidget {
  const ChatEmpty({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 8),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: p.field,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: p.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.chat_bubble_outline_rounded, size: 26, color: p.muted),
          const SizedBox(height: 10),
          Text(
            message,
            softWrap: true,
            style: TextStyle(fontSize: 14, color: p.muted),
          ),
        ],
      ),
    );
  }
}

class ChatTurnView extends StatelessWidget {
  const ChatTurnView({
    super.key,
    required this.turn,
    required this.onRetry,
    required this.onOpenArticle,
  });

  final ChatTurn turn;
  final VoidCallback onRetry;
  final ValueChanged<ArticleData> onOpenArticle;

  String _formatTime(String iso) {
    final dt = DateTime.tryParse(iso)?.toLocal();
    if (dt == null) return '';
    final ampm = dt.hour >= 12 ? 'PM' : 'AM';
    final hour = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
    final min = dt.minute.toString().padLeft(2, '0');
    return '${hour.toString().padLeft(2, '0')}:$min $ampm';
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final timeText = _formatTime(turn.timestamp);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ChatBubble(
          isUser: true,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    turn.prompt,
                    softWrap: true,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                      height: 1.45,
                      color: p.ink,
                    ),
                  ),
                ),
                if (timeText.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    timeText,
                    style: TextStyle(
                      fontSize: 11,
                      color: p.muted,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        if (turn.isLoading && turn.articles.isEmpty)
          const ChatBubble(
            isUser: false,
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: ChatTypingIndicator(),
            ),
          )
        else if (turn.error != null && turn.articles.isEmpty)
          ChatErrorBanner(message: turn.error!, onRetry: onRetry)
        else if (turn.articles.isEmpty)
          ChatEmpty(message: 'no_results_found'.tr)
        else
          ChatBubble(
            isUser: false,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ChatAssistantHeader(
                  count: turn.articles.length,
                  onRetry: onRetry,
                ),
                ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: turn.articles.length,
                  separatorBuilder: (_, __) =>
                      Divider(height: 1, color: p.line.withValues(alpha: 0.6)),
                  itemBuilder: (_, idx) => ResultTile(
                    article: turn.articles[idx],
                    onTap: () => onOpenArticle(turn.articles[idx]),
                  ),
                ),
              ],
            ),
          ),
        const SizedBox(height: 24),
      ],
    );
  }
}
