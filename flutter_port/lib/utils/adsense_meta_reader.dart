import 'adsense_meta_reader_stub.dart'
    if (dart.library.js_interop) 'adsense_meta_reader_web.dart' as impl;

String? readAdSenseMetaTagContent([String name = 'google-adsense-account']) {
  return impl.readAdSenseMetaTagContent(name);
}

Uri? resolveAdsTxtUri() => impl.resolveAdsTxtUri();
