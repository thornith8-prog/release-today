import 'package:flutter/material.dart';

import '../core/app_theme.dart';
import '../models/models.dart';
import '../state/app_state.dart';

class ArticleBookmarkButton extends StatelessWidget {
  const ArticleBookmarkButton({
    super.key,
    required this.article,
    this.onDarkBackground = false,
    this.compact = false,
    this.showLabel = false,
  });

  final ArticleData article;
  final bool onDarkBackground;
  final bool compact;
  final bool showLabel;

  void _toggle(BuildContext context) {
    final state = context.appStateRead;
    final nowSaved = state.toggleSaveArticle(article);
    state.showToast(
      state.t(nowSaved ? 'article_saved_toast' : 'article_unsaved_toast'),
      type: nowSaved ? ToastType.success : ToastType.info,
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final state = context.appState;
    final saved = state.isArticleSaved(article);
    final label = state.t(saved ? 'unsave_article' : 'save_article');

    if (showLabel) {
      return InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: () => _toggle(context),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            color: saved ? c.accentSoft : c.card,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: saved ? c.accent : c.line,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                saved ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
                size: 16,
                color: saved ? c.accent : c.ink,
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: saved ? c.accent : c.ink,
                ),
              ),
            ],
          ),
        ),
      );
    }

    final size = compact ? 30.0 : 34.0;
    final iconSize = compact ? 16.0 : 18.0;
    final bg = saved
        ? c.accent
        : (onDarkBackground
            ? Colors.black.withAlpha(135)
            : c.field);
    final borderColor = saved
        ? c.accent
        : (onDarkBackground ? Colors.white.withAlpha(45) : c.line);
    final fg = saved
        ? c.onAccent
        : (onDarkBackground ? Colors.white : c.ink);

    return Tooltip(
      message: label,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(999),
          onTap: () => _toggle(context),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            width: size,
            height: size,
            decoration: BoxDecoration(
              color: bg,
              shape: BoxShape.circle,
              border: Border.all(color: borderColor),
            ),
            alignment: Alignment.center,
            child: Icon(
              saved ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
              size: iconSize,
              color: fg,
            ),
          ),
        ),
      ),
    );
  }
}
