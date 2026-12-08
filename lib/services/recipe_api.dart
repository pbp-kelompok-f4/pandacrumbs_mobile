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
    final data = await _request(
      'GET',
      '/api/products/',
      query: {'q': query, 'category': category},
    );
    if (data is! Map || data['products'] is! List) {
      throw const ApiException('Data produk tidak valid.');
    }
    return (data['products'] as List)
        .map((p) => Map<String, dynamic>.from(p as Map))
        .toList();
  }

  @override
  void dispose() {
    _client.close();
    super.dispose();
  }
}
