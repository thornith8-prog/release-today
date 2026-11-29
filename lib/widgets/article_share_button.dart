import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/article_share.dart';
import '../core/theme.dart';
import '../data/models/article.dart';

enum _ShareAction { copy, telegram, facebook, linkedin, x }

/// Small circular share icon that opens a menu: Copy link, Telegram,
/// Facebook, LinkedIn, X. All options share the same Release Today link
/// (see [ArticleShare]). Renders nothing when the article has no id.
class ArticleShareButton extends StatelessWidget {
  const ArticleShareButton({super.key, required this.article});

  final ArticleData article;

  static const _targets = {
    _ShareAction.telegram: ShareTarget.telegram,
    _ShareAction.facebook: ShareTarget.facebook,
    _ShareAction.linkedin: ShareTarget.linkedin,
    _ShareAction.x: ShareTarget.x,
  };

  Future<void> _onSelected(BuildContext context, _ShareAction action) async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (action == _ShareAction.copy) {
      final link = ArticleShare.shareUrl(article);
      if (link == null) return;
      try {
        await Clipboard.setData(ClipboardData(text: link));
        messenger?.showSnackBar(SnackBar(content: Text('link_copied'.tr)));
      } catch (_) {
        messenger?.showSnackBar(
          SnackBar(content: Text('failed_to_copy_link'.tr)),
        );
      }
      return;
    }
    final uri = ArticleShare.targetUri(_targets[action]!, article);
    if (uri == null) return;
    final ok = await launchUrl(uri, webOnlyWindowName: '_blank');
    if (!ok) {
      messenger?.showSnackBar(
        SnackBar(content: Text('could_not_open_share_page'.tr)),
      );
    }
  }

  PopupMenuItem<_ShareAction> _item(
    _ShareAction value,
    String label,
    Widget icon,
  ) {
    return PopupMenuItem<_ShareAction>(
      value: value,
      child: Row(
        children: [
          SizedBox(width: 22, child: Center(child: icon)),
          const SizedBox(width: 12),
          Text(label),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (ArticleShare.shareUrl(article) == null) return const SizedBox.shrink();

    return PopupMenuButton<_ShareAction>(
      tooltip: 'share'.tr,
      color: context.colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: context.colors.line),
      ),
      onSelected: (a) => _onSelected(context, a),
      itemBuilder: (_) => [
        _item(_ShareAction.copy, 'copy_link'.tr,
            Icon(Icons.link, size: 20, color: context.colors.ink)),
        const PopupMenuDivider(),
        _item(_ShareAction.telegram, 'Telegram',
            const Icon(Icons.telegram, size: 20, color: Color(0xFF229ED9))),
        _item(_ShareAction.facebook, 'Facebook',
            const Icon(Icons.facebook, size: 20, color: Color(0xFF1877F2))),
        _item(_ShareAction.linkedin, 'LinkedIn',
            const _Glyph('in', Color(0xFF0A66C2))),
        _item(_ShareAction.x, 'X',
            _Glyph('𝕏', context.colors.ink, fg: context.colors.surface)),
      ],
      child: Container(
        width: 32,
        height: 32,
        decoration: BoxDecoration(
          color: context.colors.surface.withValues(alpha: 0.9),
          shape: BoxShape.circle,
        ),
        child: Icon(Icons.share, size: 18, color: context.colors.ink),
      ),
    );
  }
}

/// Text badge for brands that Material Icons doesn't include.
class _Glyph extends StatelessWidget {
  const _Glyph(this.text, this.color, {this.fg = Colors.white});

  final String text;
  final Color color;
  final Color fg;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 20,
      height: 20,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: fg,
          fontWeight: FontWeight.w800,
          fontSize: 12,
          height: 1,
        ),
      ),
    );
  }
}
