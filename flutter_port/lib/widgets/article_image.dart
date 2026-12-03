import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../core/app_theme.dart';
import '../utils/image_utils.dart';
import 'animations.dart';

/// Fast cached remote article image with RFI URL downscaling, memCache sizing,
/// shimmer placeholder, smooth fade-in, and local ic_news.png fallback.
class ArticleImage extends StatelessWidget {
  const ArticleImage({
    super.key,
    required this.imageUrl,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.borderRadius = BorderRadius.zero,
    this.memCacheWidth = 640,
    this.memCacheHeight,
  });

  final String? imageUrl;
  final double? width;
  final double? height;
  final BoxFit fit;
  final BorderRadius borderRadius;
  final int? memCacheWidth;
  final int? memCacheHeight;

  @override
  Widget build(BuildContext context) {
    final resolved = resolveInitialImageSrc(imageUrl);

    Widget content;
    if (resolved == null || hasImageFailed(resolved)) {
      content = _FallbackAsset(width: width, height: height, fit: fit);
    } else {
      content = CachedNetworkImage(
        imageUrl: resolved,
        width: width,
        height: height,
        fit: fit,
        memCacheWidth: memCacheWidth,
        memCacheHeight: memCacheHeight,
        fadeInDuration: const Duration(milliseconds: 220),
        placeholder: (_, __) => ShimmerBox(
          width: width,
          height: height,
          borderRadius: borderRadius,
        ),
        imageBuilder: (context, provider) {
          markImageLoaded(resolved);
          return Image(
            image: provider,
            width: width,
            height: height,
            fit: fit,
          );
        },
        errorWidget: (_, __, ___) {
          markImageFailed(resolved);
          return _FallbackAsset(width: width, height: height, fit: fit);
        },
      );
    }

    if (borderRadius == BorderRadius.zero) {
      return content;
    }
    return ClipRRect(borderRadius: borderRadius, child: content);
  }
}

class _FallbackAsset extends StatelessWidget {
  const _FallbackAsset({
    required this.width,
    required this.height,
    required this.fit,
  });

  final double? width;
  final double? height;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      width: width,
      height: height,
      color: c.field,
      alignment: Alignment.center,
      child: Image.asset(
        'assets/images/ic_news.png',
        width: 44,
        height: 44,
        fit: BoxFit.contain,
        errorBuilder: (_, __, ___) => Icon(
          Icons.article_outlined,
          size: 32,
          color: c.muted,
        ),
      ),
    );
  }
}
