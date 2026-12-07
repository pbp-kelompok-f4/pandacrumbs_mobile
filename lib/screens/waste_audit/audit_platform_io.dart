import 'dart:convert';
import 'dart:io';

File _auditFile() {
  final temp = Directory.systemTemp;
  final home =
      Platform.environment['LOCALAPPDATA'] ??
      Platform.environment['XDG_DATA_HOME'] ??
      Platform.environment['HOME'];
  final base = Platform.isAndroid && temp.path.endsWith('cache')
      ? temp.parent.path
      : home ?? temp.path;
  return File(
    '$base${Platform.pathSeparator}PandaCrumbs'
    '${Platform.pathSeparator}waste-audit.json',
  );
}

Future<String?> readAuditData() async {
  final file = _auditFile();
  return await file.exists() ? file.readAsString() : null;
}

Future<void> writeAuditData(String payload) async {
  final file = _auditFile();
  await file.parent.create(recursive: true);
  final pending = File('${file.path}.tmp');
  await pending.writeAsString(payload, flush: true);
  await pending.rename(file.path);
}

Future<String> fetchAuditProducts(Uri uri) async {
  final client = HttpClient()
    ..connectionTimeout = const Duration(seconds: 8)
    ..userAgent = 'PandaCrumbs/1.0 (PBP Fasilkom UI)';
  try {
    final request = await client.getUrl(uri);
    request.headers.set(HttpHeaders.acceptHeader, 'application/json');
    final response = await request.close().timeout(const Duration(seconds: 8));
    if (response.statusCode != HttpStatus.ok) {
      throw HttpException('Open Food Facts returned ${response.statusCode}');
    }
    return await response
        .transform(utf8.decoder)
        .join()
        .timeout(const Duration(seconds: 8));
  } finally {
    client.close(force: true);
  }
}
