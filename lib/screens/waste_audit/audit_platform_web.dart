import 'dart:js_interop';

const _storageKey = 'pandacrumbs.waste-audit.v1';

@JS('localStorage')
external _Storage get _storage;

extension type _Storage(JSObject _) implements JSObject {
  external String? getItem(String key);
  external void setItem(String key, String value);
}

@JS('fetch')
external JSPromise<_Response> _fetch(String url);

extension type _Response(JSObject _) implements JSObject {
  external bool get ok;
  external int get status;
  external JSPromise<JSString> text();
}

Future<String?> readAuditData() async => _storage.getItem(_storageKey);

Future<void> writeAuditData(String payload) async {
  _storage.setItem(_storageKey, payload);
}

Future<String> fetchAuditProducts(Uri uri) async {
  final response = await _fetch(uri.toString()).toDart
      .timeout(const Duration(seconds: 8));
  if (!response.ok) {
    throw StateError('Open Food Facts returned ${response.status}');
  }
  return (await response.text().toDart.timeout(const Duration(seconds: 8)))
      .toDart;
}
