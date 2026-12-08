import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:pbp_django_auth/pbp_django_auth.dart';

import '../models/recipe.dart';
import '../screens/waste_audit/audit_data.dart';

part '../features/habit_challenge/habit_api.dart';
part '../screens/waste_audit/audit_api.dart';

const pandaBaseUrl = String.fromEnvironment(
  'API_BASE_URL',
  defaultValue: 'https://mohammad-adzka-pandacrumbs.pws.cs.ui.ac.id',
);

class ApiException implements Exception {
  const ApiException(this.message);
  final String message;
  @override
  String toString() => message;
}

class RecipeApi extends ChangeNotifier {
  RecipeApi({CookieRequest? cookies, http.Client? client, String? baseUrl})
    : _cookies = cookies ?? CookieRequest(),
      _client = client ?? http.Client(),
      _base = Uri.parse(baseUrl ?? pandaBaseUrl);

  final CookieRequest _cookies;
  final http.Client _client;
  final Uri _base;
  final Map<String, List<Map<String, dynamic>>> _productSearchCache = {};
  DateTime? _lastDirectProductSearch;
  static const _timeout = Duration(seconds: 30);
  late final Future<dynamic> _initialized = _cookies.init();
  int _sessionVersion = 0;
  String? username;
  bool get loggedIn => _cookies.loggedIn;
  CookieRequest get cookieRequest => _cookies;

  Uri _url(String path, [Map<String, dynamic>? query]) =>
      _base.resolve(path).replace(queryParameters: query);

  Future<void> initialize() async {
    await _initialized;
    notifyListeners();
  }

  Future<void> restoreSession() async {
    try {
      await initialize();
      if (loggedIn) {
        await _request('GET', '/waste-audit/api/summary/', needsSession: true);
      }
    } catch (_) {
      if (loggedIn) await _forgetSession();
      rethrow;
    }
  }

  Future<void> login(String username, String password) async {
    try {
      await _initialized;
      final data = await _cookies
          .login(_url('/auth/login/').toString(), {
            'username': username.trim(),
            'password': password,
          })
          .timeout(_timeout);
      if (data is! Map || data['status'] != true) {
        await _forgetSession();
        throw ApiException(
          data is Map
              ? data['message']?.toString() ?? 'Login gagal.'
              : 'Login gagal.',
        );
      }
      this.username = data['username'] as String?;
      _sessionVersion++;
      notifyListeners();
    } on ApiException {
      rethrow;
    } catch (_) {
      throw const ApiException(
        'Tidak dapat login. Periksa koneksi dan coba lagi.',
      );
    }
  }

  Future<void> register(
    String username,
    String password,
    String confirmation,
  ) async {
    final data = await _request(
      'POST',
      '/auth/register/',
      body: {
        'username': username.trim(),
        'password': password,
        'password_confirm': confirmation,
      },
    );
    if (data is! Map || data['status'] != true) {
      throw const ApiException('Akun belum dapat dibuat. Coba lagi.');
    }
  }

  Future<void> logout() async {
    await _request('POST', '/auth/logout/', body: {});
    await _forgetSession();
  }

  Future<void> _forgetSession() async {
    _sessionVersion++;
    _cookies.loggedIn = false;
    _cookies.cookies.clear();
    _cookies.headers.remove('cookie');
    _cookies.jsonData.clear();
    await _cookies.persist('{}');
    username = null;
    notifyListeners();
  }

  Future<dynamic> _request(
    String method,
    String path, {
    Map<String, dynamic>? query,
    Map<String, dynamic>? body,
    bool needsSession = false,
  }) async {
    try {
      await _initialized;
      if (needsSession && !loggedIn) {
        throw const ApiException('Masuk untuk membuka Food Waste Audit.');
      }
      final requestSession = _sessionVersion;
      if (kIsWeb) {
        dynamic browserClient = _client;
        browserClient.withCredentials = true;
      }
      final request = http.Request(method, _url(path, query))
        ..followRedirects = false;
      request.headers.addAll({
        ..._cookies.headers,
        'Accept': 'application/json',
      });
      final csrfToken = _cookies.cookies['csrftoken']?.value;
      if (csrfToken != null &&
          {'POST', 'PUT', 'PATCH', 'DELETE'}.contains(method)) {
        request.headers['X-CSRFToken'] = csrfToken;
      }
      if (body != null) {
        request.headers['Content-Type'] = 'application/json; charset=UTF-8';
        request.body = jsonEncode(body);
      }
      final response = await _client
          .send(request)
          .then(http.Response.fromStream)
          .timeout(_timeout);
      if (needsSession && (!loggedIn || _sessionVersion != requestSession)) {
        throw const ApiException('Sesi berubah. Silakan buka ulang Audit.');
      }
      await _saveCookies(response);
      if (needsSession && _sessionVersion != requestSession) {
        throw const ApiException('Sesi berubah. Silakan buka ulang Audit.');
      }
      if (response.statusCode == 204) return null;
      final dynamic data;
      try {
        data = jsonDecode(utf8.decode(response.bodyBytes));
      } on FormatException {
        throw const ApiException(
          'Server tidak mengirim data JSON. Coba lagi nanti.',
        );
      }
      if (response.statusCode < 200 || response.statusCode >= 300) {
        if (response.statusCode == 401 ||
            (response.statusCode == 403 &&
                (needsSession ||
                    query?['tab'] == 'mine' ||
                    query?['tab'] == 'saved' ||
                    (data is Map && data['code'] == 'not_authenticated')))) {
          await _forgetSession();
          throw const ApiException('Sesi berakhir. Silakan masuk kembali.');
        }
        if (data is Map) {
          final message = data['detail'] ?? data['error'] ?? data['message'];
          throw ApiException(
            message?.toString() ??
                data.entries
                    .map(
                      (e) =>
                          '${e.key}: ${e.value is List ? (e.value as List).join(' ') : e.value}',
                    )
                    .join('\n'),
          );
        }
        throw ApiException('Permintaan gagal (${response.statusCode}).');
      }
      return data;
    } on ApiException {
      rethrow;
    } on TimeoutException {
      throw const ApiException(
        'Server terlalu lama merespons. Periksa hasil sebelum mengulangi penyimpanan.',
      );
    } catch (_) {
      throw const ApiException(
        'Tidak dapat menghubungi server. Periksa koneksi dan coba lagi.',
      );
    }
  }

  Future<void> _saveCookies(http.Response response) async {
    final header = response.headers['set-cookie'];
    if (header == null) return;
    // Django refreshes Max-Age on each request; keep the persisted session current.
    for (final raw in header.split(RegExp(r',(?=\s*[^;,=\s]+=)'))) {
      final parts = raw.split(';');
      final pair = parts.first.trim();
      final equals = pair.indexOf('=');
      if (equals < 1) continue;
      final name = pair.substring(0, equals);
      final value = pair.substring(equals + 1);
      final age = RegExp(
        r'(?:^|;)\s*max-age=(-?\d+)',
        caseSensitive: false,
      ).firstMatch(raw);
      final seconds = int.tryParse(age?.group(1) ?? '');
      if (value.isEmpty || (seconds != null && seconds <= 0)) {
        _cookies.cookies.remove(name);
      } else {
        _cookies.cookies[name] = Cookie(
          name,
          value,
          seconds == null
              ? null
              : DateTime.now().millisecondsSinceEpoch ~/ 1000 + seconds,
        );
      }
    }
    _cookies.headers['cookie'] = _cookies.cookies.entries
        .map((e) => '${e.key}=${e.value.value}')
        .join('; ');
    await _cookies.persist(jsonEncode(_cookies.cookies));
  }

  Future<void> _submitPantryForm(
    String path,
    Map<String, dynamic> fields, {
    required String successMessage,
  }) async {
    await _initialized;
    if (kIsWeb) {
      dynamic browserClient = _client;
      browserClient.withCredentials = true;
    }
    final formUrl = _url(path);
    final page = await _client
        .get(formUrl, headers: _cookies.headers)
        .timeout(_timeout);
    await _saveCookies(page);
    final token = RegExp(r'name="csrfmiddlewaretoken"\s+value="([^"]+)"')
        .firstMatch(page.body)
        ?.group(1);
    if (page.statusCode == 401 ||
        (page.isRedirect &&
            page.headers['location']?.contains('/accounts/login/') == true)) {
      await _forgetSession();
      throw const ApiException('Sesi berakhir. Silakan masuk kembali.');
    }
    if (page.statusCode != 200 || token == null) {
      throw const ApiException(
        'Form pantry tidak tersedia. Periksa koneksi dan sesi akun.',
      );
    }

    final request = http.Request('POST', formUrl)
      ..headers.addAll({
        for (final entry in _cookies.headers.entries)
          if (entry.key.toLowerCase() != 'content-type') entry.key: entry.value,
        if (!kIsWeb) 'Referer': formUrl.toString(),
        if (!kIsWeb) 'Origin': formUrl.origin,
        if (!kIsWeb) 'X-CSRFToken': token,
      })
      ..bodyFields = {
        'csrfmiddlewaretoken': token,
        for (final entry in fields.entries) entry.key: '${entry.value}',
      }
      ..followRedirects = kIsWeb;
    final response = await _client
        .send(request)
        .then(http.Response.fromStream)
        .timeout(_timeout);
    await _saveCookies(response);

    final location = response.headers['location'];
    if (response.isRedirect && location != null) {
      final destination = formUrl.resolve(location);
      if (destination.path == '/pantry/') return;
      if (destination.path.startsWith('/accounts/login/')) {
        await _forgetSession();
        throw const ApiException('Sesi berakhir. Silakan masuk kembali.');
      }
    }
    if (response.statusCode == 200 && response.body.contains(successMessage)) {
      return;
    }
    if (response.statusCode == 403) {
      final body = response.body.toLowerCase();
      if (body.contains('origin checking failed')) {
        throw const ApiException(
          'Asal aplikasi web belum diizinkan oleh server. Tambahkan URL aplikasi ke DJANGO_CSRF_TRUSTED_ORIGINS.',
        );
      }
      if (body.contains('csrf cookie not set')) {
        throw const ApiException(
          'Cookie keamanan CSRF tidak diterima. Keluar lalu masuk kembali.',
        );
      }
      if (body.contains('csrf token') && body.contains('incorrect')) {
        throw const ApiException(
          'Token CSRF tidak cocok dengan sesi. Keluar lalu masuk kembali.',
        );
      }
      if (kIsWeb) {
        throw ApiException(
          'Server menolak origin ${Uri.base.origin}. Tambahkan origin ini ke DJANGO_CSRF_TRUSTED_ORIGINS pada backend, lalu deploy ulang.',
        );
      }
      throw const ApiException(
        'Server menolak formulir pantry. Periksa sesi dan token keamanan.',
      );
    }
    if (response.statusCode == 200 && response.body.contains('data-form')) {
      throw const ApiException(
        'Data pantry ditolak. Periksa kategori, jumlah, lokasi, dan tanggal.',
      );
    }
    throw const ApiException(
      'Penyimpanan belum terkonfirmasi. Muat ulang pantry sebelum mencoba lagi.',
    );
  }

  Recipe _recipe(dynamic data) {
    try {
      return Recipe.fromJson(Map<String, dynamic>.from(data as Map));
    } catch (_) {
      throw const ApiException('Data resep dari server tidak valid.');
    }
  }

  Future<List<Recipe>> recipes({
    String tab = 'all',
    String query = '',
    List<String> ingredients = const [],
    bool quick = false,
  }) async {
    final data = await _request(
      'GET',
      '/recipes/api/',
      query: {
        'tab': tab,
        if (query.isNotEmpty) 'q': query,
        if (ingredients.isNotEmpty) 'ingredient': ingredients,
        if (quick) 'quick': '1',
      },
    );
    if (data is! List) {
      throw const ApiException('Daftar resep dari server tidak valid.');
    }
    return data.map(_recipe).toList();
  }

  Future<Recipe> recipe(int id) async =>
      _recipe(await _request('GET', '/recipes/api/$id/'));
  Future<Recipe> saveRecipe(Map<String, dynamic> fields, {int? id}) async =>
      _recipe(
        await _request(
          id == null ? 'POST' : 'PATCH',
          id == null ? '/recipes/api/' : '/recipes/api/$id/',
          body: fields,
        ),
      );
  Future<void> deleteRecipe(int id) async {
    await _request('DELETE', '/recipes/api/$id/');
  }

  Future<Recipe> bookmark(int id, bool saved) async => _recipe(
    await _request(
      'POST',
      '/recipes/api/$id/bookmark/',
      body: {'saved': saved},
    ),
  );
  Future<List<Map<String, dynamic>>> products(
    String query,
    String category,
  ) async {
    if (query.trim().length < 2) {
      throw const ApiException('Masukkan minimal dua karakter.');
    }
    try {
      final data = await _request(
        'GET',
        '/api/products/',
        query: {'q': query.trim(), 'category': category},
      );
      if (data is! Map || data['products'] is! List) {
        throw const ApiException('Data produk tidak valid.');
      }
      return (data['products'] as List)
          .map((product) => Map<String, dynamic>.from(product as Map))
          .toList();
    } on ApiException catch (error) {
      final message = error.message.toLowerCase();
      if (kIsWeb ||
          !loggedIn ||
          message.contains('membatasi') ||
          message.contains('sesi berakhir')) {
        rethrow;
      }
      return _searchOpenFoodFacts(query.trim(), category);
    }
  }

  Future<List<Map<String, dynamic>>> _searchOpenFoodFacts(
    String query,
    String category,
  ) async {
    final cacheKey = '${query.toLowerCase()}|${category.toLowerCase()}';
    final cached = _productSearchCache[cacheKey];
    if (cached != null) return cached;

    final now = DateTime.now();
    final previousSearch = _lastDirectProductSearch;
    if (previousSearch != null &&
        now.difference(previousSearch) < const Duration(seconds: 7)) {
      throw const ApiException(
        'Pencarian produk baru saja dilakukan. Tunggu beberapa detik sebelum mencoba lagi.',
      );
    }
    _lastDirectProductSearch = now;

    final url = Uri.https('world.openfoodfacts.org', '/cgi/search.pl', {
      'search_terms': query,
      'search_simple': '1',
      'action': 'process',
      'json': '1',
      'page_size': '8',
      'fields': 'code,product_name,categories,image_front_small_url',
      if (category.isNotEmpty) ...{
        'tagtype_0': 'categories',
        'tag_contains_0': 'contains',
        'tag_0': category,
      },
    });

    try {
      final response = await _client
          .get(
            url,
            headers: const {
              'Accept': 'application/json',
              'User-Agent': 'PandaCrumbsMobile/1.0 (github.com/pbp-kelompok-f4/pandacrumbs_mobile)',
            },
          )
          .timeout(_timeout);
      if (response.statusCode == 429) {
        throw const ApiException(
          'Open Food Facts sedang membatasi pencarian. Coba lagi beberapa saat.',
        );
      }
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw ApiException(
          'Open Food Facts mengembalikan status ${response.statusCode}.',
        );
      }
      final payload = jsonDecode(utf8.decode(response.bodyBytes));
      if (payload is! Map || payload['products'] is! List) {
        throw const ApiException('Format respons Open Food Facts tidak valid.');
      }
      final products = <Map<String, dynamic>>[];
      for (final raw in payload['products'] as List) {
        if (raw is! Map || raw['product_name'] == null) continue;
        products.add({
          'name': raw['product_name'].toString(),
          'barcode': raw['code']?.toString() ?? '',
          'category': raw['categories']?.toString() ?? '',
          'image': raw['image_front_small_url']?.toString() ?? '',
        });
      }
      _productSearchCache[cacheKey] = products;
      return products;
    } on TimeoutException {
      throw const ApiException(
        'Open Food Facts terlalu lama merespons. Coba lagi nanti.',
      );
    } on ApiException {
      rethrow;
    } catch (_) {
      throw const ApiException(
        'Open Food Facts belum dapat dihubungi dari perangkat ini.',
      );
    }
  }

  @override
  void dispose() {
    _client.close();
    super.dispose();
  }
}
