import '../models/models.dart';
import 'env.dart';

enum ShareTarget { telegram, facebook, linkedin, x }

class ArticleShare {
  ArticleShare._();

  static String? shareUrl(ArticleData article) {
    if (article.id != null) {
      return '${Env.shareBaseUrl}/s/${article.id}';
    }
    return toSafeHttpUrl(article.url);
  }

  static String? targetUrl(ShareTarget target, ArticleData article) {
    final url = shareUrl(article);
    if (url == null || url.isEmpty) return null;
    final title = (article.title ?? '').trim();

    switch (target) {
      case ShareTarget.telegram:
        final params = <String, String>{'url': url};
        if (title.isNotEmpty) params['text'] = title;
        return Uri.https('t.me', '/share/url', params).toString();
      case ShareTarget.facebook:
        return Uri.https('www.facebook.com', '/sharer/sharer.php', {'u': url})
            .toString();
      case ShareTarget.linkedin:
        return Uri.https(
          'www.linkedin.com',
          '/sharing/share-offsite/',
          {'url': url},
        ).toString();
      case ShareTarget.x:
        final params = <String, String>{'url': url};
        if (title.isNotEmpty) params['text'] = title;
        return Uri.https('x.com', '/intent/tweet', params).toString();
    }
  }
}
