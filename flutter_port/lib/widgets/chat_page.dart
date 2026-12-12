import 'package:flutter/material.dart';

import '../core/app_theme.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import 'chat_widgets.dart';
import 'pill_button.dart';
import 'prompt_search_bar.dart';

class ChatPage extends StatefulWidget {
  const ChatPage({
    super.key,
    required this.turns,
    required this.onSubmitFollowUp,
    this.topicTitle,
    this.isSearching = false,
    this.hasOlderEntries = false,
    this.loadingOlderEntries = false,
    this.onLoadOlderEntries,
    this.onRetryTurn,
    this.animateLatestStream = true,
  });

  final List<ChatTurn> turns;
  final ValueChanged<String> onSubmitFollowUp;
  final String? topicTitle;
  final bool isSearching;
  final bool hasOlderEntries;
  final bool loadingOlderEntries;
  final VoidCallback? onLoadOlderEntries;
  final ValueChanged<ChatTurn>? onRetryTurn;
  final bool animateLatestStream;

  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {
  final ScrollController _scrollController = ScrollController();
  bool _showJumpToLatest = false;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  @override
  void didUpdateWidget(covariant ChatPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.turns.length > oldWidget.turns.length) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToBottom());
    }
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final pos = _scrollController.position;
    final farFromBottom = (pos.maxScrollExtent - pos.pixels) > 220;
    if (farFromBottom != _showJumpToLatest) {
      setState(() => _showJumpToLatest = farFromBottom);
    }
  }

  void _scrollToBottom() {
    if (!_scrollController.hasClients) return;
    _scrollController.animateTo(
      _scrollController.position.maxScrollExtent,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final state = context.appState;

    return Column(
      children: [
        if (widget.topicTitle != null && widget.topicTitle!.trim().isNotEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
            decoration: BoxDecoration(
              color: c.card,
              border: Border(bottom: BorderSide(color: c.line)),
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 820),
                child: Row(
                  children: [
                    IconButton(
                      onPressed: state.canGoBack ? state.goBack : state.goHome,
                      icon: Icon(Icons.arrow_back_rounded, size: 19, color: c.ink),
                      visualDensity: VisualDensity.compact,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        widget.topicTitle!.trim(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: c.ink,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

        Expanded(
          child: Stack(
            children: [
              Builder(
                builder: (context) {
                  if (widget.turns.isEmpty && !widget.isSearching) {
                    return ListView(
                      padding: const EdgeInsets.fromLTRB(16, 18, 16, 28),
                      children: [
                        Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 820),
                            child: ChatEmpty(
                              query: widget.topicTitle,
                              onSelectSuggestion: widget.onSubmitFollowUp,
                            ),
                          ),
                        ),
                      ],
                    );
                  }
                  final hasLoadOlder = widget.hasOlderEntries &&
                      widget.onLoadOlderEntries != null;
                  final totalItems =
                      widget.turns.length + (hasLoadOlder ? 1 : 0);
                  return ListView.builder(
                    controller: _scrollController,
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    padding: const EdgeInsets.fromLTRB(16, 18, 16, 28),
                    itemCount: totalItems,
                    itemBuilder: (context, index) {
                      if (hasLoadOlder && index == 0) {
                        return Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 820),
                            child: Padding(
                              padding: const EdgeInsets.only(bottom: 18),
                              child: Center(
                                child: PillButton(
                                  label: widget.loadingOlderEntries
                                      ? state.t('loading_older_entries')
                                      : state.t('load_older_entries'),
                                  variant: PillButtonVariant.outlined,
                                  compact: true,
                                  loading: widget.loadingOlderEntries,
                                  onPressed: widget.loadingOlderEntries
                                      ? null
                                      : widget.onLoadOlderEntries,
                                ),
                              ),
                            ),
                          ),
                        );
                      }

                      final turnIndex = hasLoadOlder ? index - 1 : index;
                      final turn = widget.turns[turnIndex];
                      return Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 820),
                          child: ChatTurnView(
                            turn: turn,
                            animateStream: widget.animateLatestStream &&
                                turnIndex == widget.turns.length - 1,
                            onRetry: widget.onRetryTurn != null
                                ? () => widget.onRetryTurn!(turn)
                                : null,
                            onSelectSuggestion: widget.onSubmitFollowUp,
                          ),
                        ),
                      );
                    },
                  );
                },
              ),

              // Jump-to-latest FAB
              if (_showJumpToLatest)
                Positioned(
                  right: 20,
                  bottom: 14,
                  child: Tooltip(
                    message: state.t('scroll_to_latest'),
                    child: FloatingActionButton.small(
                      backgroundColor: c.accent,
                      foregroundColor: c.onAccent,
                      onPressed: _scrollToBottom,
                      child: const Icon(Icons.arrow_downward_rounded, size: 18),
                    ),
                  ),
                ),
            ],
          ),
        ),

        // Follow-up prompt composer
        SafeArea(
          top: false,
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            decoration: BoxDecoration(
              color: c.card,
              border: Border(top: BorderSide(color: c.line)),
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 820),
                child: PromptSearchBar(
                  isLoading: widget.isSearching,
                  showHint: MediaQuery.sizeOf(context).width >= 960,
                  onSubmit: widget.onSubmitFollowUp,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
