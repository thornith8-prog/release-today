import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/analytics.dart';
import '../core/app_theme.dart';
import '../core/article_share.dart';
import '../models/models.dart';
import '../services/repositories.dart';
import '../state/app_state.dart';
import 'editorial_icons.dart';

class ArticleShareButton extends StatelessWidget {
  const ArticleShareButton({
    super.key,
    required this.article,
    this.onDarkBackground = false,
    this.compact = false,
  });

  final ArticleData article;
  final bool onDarkBackground;
  final bool compact;

  Future<void> _handleSelection(BuildContext context, String value) async {
    final state = context.appStateRead;
    final shareUrl = ArticleShare.shareUrl(article);
    if (value == 'copy') {
      if (shareUrl == null || shareUrl.isEmpty) {
        state.showToast(state.t('failed_to_copy_link'), type: ToastType.error);
        return;
      }
      try {
        await Clipboard.setData(ClipboardData(text: shareUrl));
        unawaited(
          NewsRepository.trackShare(article.id, platform: 'copy_link'),
        );
        AppAnalytics.trackArticleShare(
          'copy_link',
          articleId: article.id,
          source: article.source,
        );
        state.showToast(state.t('link_copied'), type: ToastType.success);
      } catch (_) {
        state.showToast(state.t('failed_to_copy_link'), type: ToastType.error);
      }
      return;
    }

    ShareTarget? target;
    switch (value) {
      case 'telegram':
        target = ShareTarget.telegram;
        break;
      case 'facebook':
        target = ShareTarget.facebook;
        break;
      case 'linkedin':
        target = ShareTarget.linkedin;
        break;
      case 'x':
        target = ShareTarget.x;
        break;
    }
    if (target == null) return;

    final targetUrl = ArticleShare.targetUrl(target, article);
    if (targetUrl == null || targetUrl.isEmpty) {
      state.showToast(
        state.t('could_not_open_share_page'),
        type: ToastType.error,
      );
      return;
    }
    final uri = Uri.tryParse(targetUrl);
    if (uri == null) return;
    unawaited(
      NewsRepository.trackShare(article.id, platform: value),
    );
    AppAnalytics.trackArticleShare(
      value,
      articleId: article.id,
      source: article.source,
    );
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok) {
      state.showToast(
        state.t('could_not_open_share_page'),
        type: ToastType.error,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final state = context.appState;

    return PopupMenuButton<String>(
      tooltip: state.t('share'),
      color: c.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: c.line),
      ),
      onSelected: (value) => _handleSelection(context, value),
      itemBuilder: (ctx) => [
        PopupMenuItem(
          value: 'copy',
          child: _ShareMenuRow(
            icon: Icons.link_rounded,
            label: state.t('copy_link'),
          ),
        ),
        const PopupMenuDivider(height: 1),
        PopupMenuItem(
          value: 'telegram',
          child: _ShareMenuRow(
            iconWidget: TelegramSocialIcon(size: 16, color: c.ink),
            label: 'Telegram',
          ),
        ),
        PopupMenuItem(
          value: 'facebook',
          child: _ShareMenuRow(
            iconWidget: FacebookSocialIcon(size: 16, color: c.ink),
            label: 'Facebook',
          ),
        ),
        PopupMenuItem(
          value: 'linkedin',
          child: _ShareMenuRow(
            iconWidget: LinkedInSocialIcon(size: 16, color: c.ink),
            label: 'LinkedIn',
          ),
        ),
        PopupMenuItem(
          value: 'x',
          child: _ShareMenuRow(
            iconWidget: XSocialIcon(size: 14, color: c.ink),
            label: 'X',
          ),
        ),
      ],
      child: Container(
        width: compact ? 30 : 34,
        height: compact ? 30 : 34,
        decoration: BoxDecoration(
          color: onDarkBackground
              ? Colors.black.withAlpha(115)
              : c.field,
          shape: BoxShape.circle,
          border: Border.all(
            color: onDarkBackground ? Colors.white.withAlpha(60) : c.line,
          ),
        ),
        alignment: Alignment.center,
        child: Icon(
          Icons.share_outlined,
          size: compact ? 14 : 16,
          color: onDarkBackground ? Colors.white : c.ink,
        ),
      ),
    );
  }
}

class _ShareMenuRow extends StatelessWidget {
  const _ShareMenuRow({this.icon, this.iconWidget, required this.label})
      : assert(icon != null || iconWidget != null);

  final IconData? icon;
  final Widget? iconWidget;
  final String label;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Row(
      children: [
        iconWidget ?? Icon(icon!, size: 16, color: c.ink),
        const SizedBox(width: 10),
        Text(
          label,
          style: TextStyle(fontSize: 13, color: c.ink),
        ),
      ],
    );
  }
}
