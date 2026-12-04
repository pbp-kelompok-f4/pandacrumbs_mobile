import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pbp_django_auth/pbp_django_auth.dart';
import 'package:pandacrumbs_mobile/services/recipe_api.dart';

const recipeJson = <String, dynamic>{
  'id': 7,
  'author': 2,
  'author_name': 'Chef',
  'title': 'Soup',
  'ingredients': 'Carrot 100g\nWater 200ml',
  'steps': 'Boil\nServe',
  'portions': 2,
  'minutes': 15,
  'image_url': '',
  'created_at': '2026-12-03T10:00:00Z',
  'is_saved': false,
  'is_owner': true,
};

class MemoryCookies extends CookieRequest {
  String? persisted;
  @override
  Future init() async {
    initialized = true;
  }

  @override
  Future persist(String cookies) async {
    persisted = cookies;
  }

  @override
  Future<dynamic> login(String url, dynamic data) async {
    loggedIn = true;
    headers['cookie'] = 'sessionid=test-session';
    return {'status': true, 'username': data['username']};
  }

  @override
  Future<dynamic> logout(String url) async {
    loggedIn = false;
    return {'status': true};
  }
}

void main() {
  test('refreshed session cookies persist across app restarts', () async {
    final cookies = MemoryCookies();
    final api = RecipeApi(
      cookies: cookies,
      client: MockClient(
        (r) async => http.Response(
          '[]',
          200,
          headers: {
            'set-cookie': 'sessionid=renewed; expires=Fri, 04 Dec 2026 10:00:00 GMT; Max-Age=1800; Path=/; HttpOnly, csrftoken=csrf; Max-Age=3600; Path=/',
          },
        ),
      ),
    );
    await api.recipes();
    expect(cookies.cookies['sessionid']?.value, 'renewed');
    expect(
      cookies.cookies['sessionid']?.expireTimestamp,
      greaterThan(DateTime.now().millisecondsSinceEpoch ~/ 1000 + 1700),
    );
    expect(cookies.headers['cookie'], contains('sessionid=renewed'));
    expect(cookies.headers['cookie'], contains('csrftoken=csrf'));
    expect(jsonDecode(cookies.persisted!)['sessionid']['value'], 'renewed');
    api.dispose();
  });
  test(
    'filters encode selected ingredients and parse real recipe JSON',
    () async {
      final api = RecipeApi(
        cookies: MemoryCookies(),
        client: MockClient((r) async {
          expect(r.url.path, '/recipes/api/');
          expect(r.url.queryParametersAll['ingredient'], [
            'rice & egg',
            'carrot',
          ]);
          expect(r.url.queryParameters['q'], 'soup');
          expect(r.url.queryParameters['quick'], '1');
          return http.Response(jsonEncode([recipeJson]), 200);
        }),
      );
      final recipes = await api.recipes(
        query: 'soup',
        ingredients: ['rice & egg', 'carrot'],
        quick: true,
      );
      expect(recipes.single.title, 'Soup');
      expect(recipes.single.ingredientLines, ['Carrot 100g', 'Water 200ml']);
      expect(recipes.single.isOwner, true);
      api.dispose();
    },
  );

  test(
    'session cookie accompanies JSON create patch bookmark and empty delete',
    () async {
      final methods = <String>[];
      final api = RecipeApi(
        cookies: MemoryCookies(),
        client: MockClient((r) async {
          if (r.url.path == '/auth/logout/') {
            return http.Response('{"status":true}', 200);
          }
          methods.add(r.method);
          expect(r.headers['cookie'], 'sessionid=test-session');
          if (r.method == 'DELETE') return http.Response('', 204);
          expect(r.headers['content-type'], contains('application/json'));
          if (r.url.path.endsWith('bookmark/')) {
            expect(jsonDecode(r.body), {'saved': true});
            return http.Response(
              jsonEncode({...recipeJson, 'is_saved': true}),
              200,
            );
          }
          expect(jsonDecode(r.body)['title'], 'Soup');
          return http.Response(
            jsonEncode(recipeJson),
            r.method == 'POST' ? 201 : 200,
          );
        }),
      );
      await api.login('chef', 'test-only');
      expect(api.loggedIn, true);
      await api.saveRecipe({'title': 'Soup'});
      await api.saveRecipe({'title': 'Soup'}, id: 7);
      expect((await api.bookmark(7, true)).isSaved, true);
      await api.deleteRecipe(7);
      expect(methods, ['POST', 'PATCH', 'POST', 'DELETE']);
      await api.logout();
      expect(api.loggedIn, false);
      api.dispose();
    },
  );

  test(
    'validation and unavailable server responses are readable errors',
    () async {
      final badField = RecipeApi(
        cookies: MemoryCookies(),
        client: MockClient(
          (r) async =>
              http.Response('{"title":["This field may not be blank."]}', 400),
        ),
      );
      await expectLater(
        badField.saveRecipe({}),
        throwsA(
          isA<ApiException>().having(
            (e) => e.message,
            'message',
            contains('title'),
          ),
        ),
      );
      badField.dispose();
      final badServer = RecipeApi(
        cookies: MemoryCookies(),
        client: MockClient(
          (r) async => http.Response('<html>Bad gateway</html>', 502),
        ),
      );
      await expectLater(badServer.recipes(), throwsA(isA<ApiException>()));
      badServer.dispose();
    },
  );

  test('private session expiry clears login and stale cookie', () async {
    final cookies = MemoryCookies()..loggedIn = true;
    cookies.headers['cookie'] = 'sessionid=expired';
    final api = RecipeApi(
      cookies: cookies,
      client: MockClient(
        (r) async => http.Response(
          '{"detail":"Data autentikasi tidak diberikan.","code":"not_authenticated"}',
          403,
        ),
      ),
    );
    await expectLater(
      api.saveRecipe({'title': 'Soup'}),
      throwsA(isA<ApiException>()),
    );
    expect(api.loggedIn, false);
    expect(cookies.headers.containsKey('cookie'), false);
    api.dispose();
  });

  test('product lookup forwards category and returns references', () async {
    final api = RecipeApi(
      cookies: MemoryCookies(),
      client: MockClient((r) async {
        expect(r.url.path, '/api/products/');
        expect(r.url.queryParameters, {'q': 'milk', 'category': 'dairies'});
        return http.Response(
          '{"products":[{"name":"Milk","barcode":"123","category":"dairies","pantry_category":"Susu","image":""}]}',
          200,
        );
      }),
    );
    expect((await api.products('milk', 'dairies')).single['name'], 'Milk');
    api.dispose();
  });
}
