import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/app_theme.dart';
import '../state/app_state.dart';
import 'ai_assistant_icon.dart';

/// Rounded 24px prompt search bar matching React `PromptSearchBar.tsx`.
/// Supports multiline auto-grow, Enter to submit / Shift+Enter for newline on desktop.
class PromptSearchBar extends StatefulWidget {
  const PromptSearchBar({
    super.key,
    required this.onSubmit,
    this.initialValue = '',
    this.placeholder,
    this.isLoading = false,
    this.showHint = false,
    this.autoFocus = false,
  });

  final ValueChanged<String> onSubmit;
  final String initialValue;
  final String? placeholder;
  final bool isLoading;
  final bool showHint;
  final bool autoFocus;

  @override
  State<PromptSearchBar> createState() => _PromptSearchBarState();
}

class _PromptSearchBarState extends State<PromptSearchBar> {
  late final TextEditingController _controller;
  late final FocusNode _focusNode;
  bool _focused = false;
  bool _hasText = false;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialValue);
    _hasText = widget.initialValue.trim().isNotEmpty;
    _controller.addListener(_onTextChanged);
    _focusNode = FocusNode(onKeyEvent: _handleKeyEvent);
    _focusNode.addListener(() {
      if (mounted) {
        setState(() => _focused = _focusNode.hasFocus);
      }
    });
  }

  void _onTextChanged() {
    final nextHasText = _controller.text.trim().isNotEmpty;
    if (nextHasText != _hasText) {
      setState(() => _hasText = nextHasText);
    }
  }

  KeyEventResult _handleKeyEvent(FocusNode node, KeyEvent event) {
    if (event is KeyDownEvent &&
        event.logicalKey == LogicalKeyboardKey.enter &&
        !HardwareKeyboard.instance.isShiftPressed) {
      _submit();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  void _submit() {
    if (widget.isLoading) return;
    final query = _controller.text.trim();
    if (query.isEmpty) return;
    widget.onSubmit(query);
    _controller.clear();
  }

  @override
  void dispose() {
    _controller.removeListener(_onTextChanged);
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final state = context.appState;
    final canSubmit = _hasText && !widget.isLoading;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
          decoration: BoxDecoration(
            color: c.card,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: _focused ? c.accent : c.line,
              width: _focused ? 1.5 : 1.0,
            ),
            boxShadow: [
              BoxShadow(
                color: _focused
                    ? c.accent.withAlpha(context.isDarkMode ? 55 : 28)
                    : Colors.black.withAlpha(context.isDarkMode ? 72 : 16),
                blurRadius: _focused ? 22 : 16,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Padding(
                padding: const EdgeInsets.only(bottom: 3),
                child: Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: c.accentSoft,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: c.accent.withAlpha(55)),
                  ),
                  alignment: Alignment.center,
                  child: AiAssistantIcon(size: 18, color: c.accent),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: _controller,
                  focusNode: _focusNode,
                  autofocus: widget.autoFocus,
                  minLines: 1,
                  maxLines: 5,
                  textInputAction: TextInputAction.send,
                  onSubmitted: (_) => _submit(),
                  style: TextStyle(
                    fontSize: 14.5,
                    color: c.ink,
                    height: 1.4,
                  ),
                  decoration: InputDecoration(
                    hintText: widget.placeholder ?? state.t('search_news'),
                    hintStyle: TextStyle(color: c.muted, fontSize: 14.5),
                    filled: false,
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(vertical: 8),
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Tooltip(
                message: state.t('search'),
                child: InkWell(
                  borderRadius: BorderRadius.circular(999),
                  onTap: canSubmit ? _submit : null,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: canSubmit ? c.accent : c.field,
                      shape: BoxShape.circle,
                    ),
                    child: Center(
                      child: widget.isLoading
                          ? SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: c.muted,
                              ),
                            )
                          : Icon(
                              Icons.arrow_upward_rounded,
                              size: 18,
                              color: canSubmit ? c.onAccent : c.muted,
                            ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Text(
          widget.showHint
              ? '${state.t('shift_enter_hint')} · Power by Khmer LLM Lab © 2026'
              : 'Power by Khmer LLM Lab © 2026',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 11.5, color: c.muted),
        ),
      ],
    );
  }
}
