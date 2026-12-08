final Set<String> _failedImageUrls = <String>{};

bool isValidImageHttpUrl(String? raw) {
  if (raw == null) return false;
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return false;
  final uri = Uri.tryParse(trimmed);
  if (uri == null || !uri.hasScheme || uri.host.isEmpty) return false;
  return uri.scheme == 'http' || uri.scheme == 'https';
}

/// Optimizes oversized remote thumbnails (e.g., RFI 1280px images -> 480px)
/// matching React's resolveInitialImageSrc behavior.
String? resolveInitialImageSrc(String? rawUrl) {
  if (!isValidImageHttpUrl(rawUrl)) return null;
  var url = rawUrl!.trim();
  if (url.contains('s.rfi.fr') && url.contains('/w:1280/')) {
    url = url.replaceFirst('/w:1280/', '/w:480/');
  }
  return url;
}

bool hasImageFailed(String url) => _failedImageUrls.contains(url);

void markImageFailed(String url) {
  if (_failedImageUrls.length > 400) {
    _failedImageUrls.clear();
  }
  _failedImageUrls.add(url);
}

void clearFailedImages() {
  _failedImageUrls.clear();
}
