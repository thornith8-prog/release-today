import 'package:flutter/material.dart';

import '../core/app_theme.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import 'ai_assistant_icon.dart';
import 'animations.dart';
import 'display_ad_slot.dart';
import 'pill_button.dart';
import 'result_tile.dart';

class ChatBubble extends StatelessWidget {
  const ChatBubble({
    super.key,
    required this.prompt,
  });

  final String prompt;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Align(
      alignment: Alignment.centerRight,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
          decoration: BoxDecoration(
            color: c.accentSoft,
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(18),
              topRight: Radius.circular(18),
              bottomLeft: Radius.circular(18),
              bottomRight: Radius.circular(6),
            ),
            border: Border.all(color: c.accent.withAlpha(70)),
          ),
          child: Text(
            prompt,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w500,
              color: c.ink,
              height: 1.45,
            ),
          ),
        ),
      ),
    );
  }
}

class ChatAssistantHeader extends StatelessWidget {
  const ChatAssistantHeader({
    super.key,
    required this.resultCount,
    this.isLoading = false,
  });

  final int resultCount;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final state = context.appState;

    return Row(
      children: [
        Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            color: c.accentSoft,
            shape: BoxShape.circle,
            border: Border.all(color: c.accent.withAlpha(65)),
          ),
          alignment: Alignment.center,
          child: AiAssistantIcon(size: 16, color: c.accent),
        ),
        const SizedBox(width: 8),
        Text(
          state.t('app_name'),
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: c.ink,
          ),
        ),
        if (!isLoading) ...[
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: c.accentSoft,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              state.t('results_count', {'count': resultCount}),
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: c.badge,
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class ChatTypingIndicator extends StatelessWidget {
  const ChatTypingIndicator({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final state = context.appState;
    final phrases = [
      state.t('searching_news'),
      state.t('searching_web'),
      state.t('searching_headlines'),
      state.t('searching_sources'),
      state.t('searching_gathering'),
      state.t('searching_preparing'),
    ];

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: c.accent.withAlpha(70)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          TypingDotsIndicator(color: c.accent),
          const SizedBox(width: 12),
          Flexible(child: AiTextShimmer(phrases: phrases)),
        ],
      ),
    );
  }
}

class ChatErrorBanner extends StatelessWidget {
  const ChatErrorBanner({
    super.key,
    required this.message,
    this.onRetry,
  });

  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final state = context.appState;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: c.danger.withAlpha(20),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: c.danger.withAlpha(90)),
      ),
      child: Row(
        children: [
          Icon(Icons.error_outline_rounded, size: 18, color: c.danger),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: TextStyle(fontSize: 13, color: c.danger),
            ),
          ),
          if (onRetry != null) ...[
            const SizedBox(width: 8),
            PillButton(
              label: state.t('retry'),
              variant: PillButtonVariant.outlined,
              compact: true,
              onPressed: onRetry,
            ),
          ],
        ],
      ),
    );
  }
}

class ChatEmpty extends StatelessWidget {
  const ChatEmpty({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final state = context.appState;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: c.field,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: c.line),
      ),
      child: Text(
        state.t('no_results_found'),
        style: TextStyle(fontSize: 13.5, color: c.muted),
      ),
    );
  }
}

class ChatTurnView extends StatelessWidget {
  const ChatTurnView({
    super.key,
    required this.turn,
    this.animateStream = true,
    this.onRetry,
  });

  final ChatTurn turn;
  final bool animateStream;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ChatAppearAnimation(
            child: ChatBubble(prompt: turn.prompt),
          ),
          const SizedBox(height: 14),
          ChatAssistantHeader(
            resultCount: turn.articles.length,
            isLoading: turn.isLoading,
          ),
          const SizedBox(height: 10),
          if (turn.isLoading)
            const ChatTypingIndicator()
          else if (turn.error != null)
            ChatErrorBanner(message: turn.error!, onRetry: onRetry)
          else if (turn.articles.isEmpty)
            const ChatEmpty()
          else
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < turn.articles.length; i++) ...[
                  ChatAppearAnimation(
                    delayMs: (i * 30).clamp(0, 210),
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: ResultTile(
                        article: turn.articles[i],
                        streamKey:
                            '${turn.id}:${turn.articles[i].id ?? i}:${turn.articles[i].title ?? ''}',
                        animateStream: animateStream,
                        searchQuery: turn.prompt,
                      ),
                    ),
                  ),
                  if ((i + 1) % 3 == 0)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: InFeedAdUnit(occurrenceIndex: i ~/ 3),
                    ),
                ],
                if (turn.articles.isNotEmpty && turn.articles.length < 3)
                  const Padding(
                    padding: EdgeInsets.only(bottom: 10),
                    child: InFeedAdUnit(occurrenceIndex: 0),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}
