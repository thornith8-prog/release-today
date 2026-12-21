import 'dart:js_interop';

@JS('document.querySelector')
external _DomElement? _querySelector(String selectors);

@JS()
extension type _DomElement(JSObject _) implements JSObject {
  external String? getAttribute(String qualifiedName);
}

String? readAdSenseMetaTagContent([String name = 'google-adsense-account']) {
  final safeName = name.replaceAll('"', '');
  if (safeName.isEmpty) return null;
  final element = _querySelector('meta[name="$safeName"]');
  final content = element?.getAttribute('content')?.trim();
  return (content != null && content.isNotEmpty) ? content : null;
}

Uri? resolveAdsTxtUri() => Uri.base.resolve('/ads.txt');
