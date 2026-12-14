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
    this.hasError = false,
    this.onRetry,
  });

  final String prompt;
  final bool hasError;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final state = context.appState;
    final bubble = ConstrainedBox(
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
    );

    if (hasError && onRetry != null) {
      return Row(
        mainAxisAlignment: MainAxisAlignment.end,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Flexible(child: bubble),
          const SizedBox(width: 8),
          Tooltip(
            message: state.t('retry'),
            child: InkWell(
              borderRadius: BorderRadius.circular(999),
              onTap: onRetry,
              child: Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: c.danger.withAlpha(24),
                  shape: BoxShape.circle,
                  border: Border.all(color: c.danger.withAlpha(90)),
                ),
                alignment: Alignment.center,
                child: Icon(
                  Icons.refresh_rounded,
                  size: 18,
                  color: c.danger,
                ),
              ),
            ),
          ),
        ],
      );
    }

    return Align(
      alignment: Alignment.centerRight,
      child: bubble,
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
  const ChatEmpty({
    super.key,
    this.query,
    this.onRetry,
    this.onSelectSuggestion,
  });

  final String? query;
  final VoidCallback? onRetry;
  final ValueChanged<String>? onSelectSuggestion;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final state = context.appState;
    final cleanQuery = (query ?? '').trim();
    final heading = cleanQuery.isNotEmpty
        ? state.t('no_results_title_query', {'query': cleanQuery})
        : state.t('no_results_title');
    final suggestions = [
      state.t('starter_prompt_1'),
      state.t('starter_prompt_2'),
      state.t('starter_prompt_3'),
      state.t('starter_prompt_4'),
    ];
    final tips = [
      state.t('no_results_tip_1'),
      state.t('no_results_tip_2'),
      state.t('no_results_tip_3'),
    ];

    void triggerSuggestion(String q) {
      if (onSelectSuggestion != null) {
        onSelectSuggestion!(q);
      } else {
        state.openResults(query: q);
      }
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: c.line),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(context.isDarkMode ? 48 : 10),
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: c.accentSoft,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: c.accent.withAlpha(65)),
                ),
                alignment: Alignment.center,
                child: Icon(Icons.search_off_rounded, size: 22, color: c.accent),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      heading,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: c.ink,
                        height: 1.35,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      state.t('no_results_found'),
                      style: TextStyle(
                        fontSize: 13.5,
                        color: c.muted,
                        height: 1.5,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Divider(color: c.line.withAlpha(180), height: 1),
          const SizedBox(height: 14),
          Text(
            state.t('no_results_tips_heading'),
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: c.ink,
            ),
          ),
          const SizedBox(height: 8),
          for (final tip in tips)
            Padding(
              padding: const EdgeInsets.only(bottom: 5),
              child: Text(
                '· $tip',
                style: TextStyle(
                  fontSize: 13,
                  color: c.muted,
                  height: 1.45,
                ),
              ),
            ),
          const SizedBox(height: 12),
          Divider(color: c.line.withAlpha(180), height: 1),
          const SizedBox(height: 14),
          Text(
            state.t('no_results_try_suggested'),
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: c.ink,
            ),
          ),
          const SizedBox(height: 10),
          LayoutBuilder(
            builder: (context, constraints) {
              final twoCols = constraints.maxWidth >= 480;
              final itemWidth = twoCols
                  ? (constraints.maxWidth - 8) / 2
                  : constraints.maxWidth;
              return Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final s in suggestions)
                    SizedBox(
                      width: itemWidth,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () => triggerSuggestion(s),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: c.surface,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: c.line),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  s,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w500,
                                    color: c.ink,
                                    height: 1.35,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Icon(
                                Icons.north_east_rounded,
                                size: 15,
                                color: c.muted,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
          const SizedBox(height: 16),
          Divider(color: c.line.withAlpha(180), height: 1),
          const SizedBox(height: 14),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            children: [
              if (onRetry != null)
                PillButton(
                  label: state.t('retry'),
                  icon: Icons.refresh_rounded,
                  compact: true,
                  onPressed: onRetry,
                ),
              PillButton(
                label: state.t('browse_latest_news'),
                icon: Icons.newspaper_rounded,
                variant: PillButtonVariant.outlined,
                compact: true,
                onPressed: () => state.openPage(AppRouteType.more),
              ),
            ],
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
    this.animateStream = true,
    this.onRetry,
    this.onSelectSuggestion,
  });

  final ChatTurn turn;
  final bool animateStream;
  final VoidCallback? onRetry;
  final ValueChanged<String>? onSelectSuggestion;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ChatAppearAnimation(
            child: ChatBubble(
              prompt: turn.prompt,
              hasError: turn.error != null && !turn.isLoading,
              onRetry: onRetry,
            ),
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
            ChatEmpty(
              query: turn.prompt,
              onRetry: onRetry,
              onSelectSuggestion: onSelectSuggestion,
            )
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
