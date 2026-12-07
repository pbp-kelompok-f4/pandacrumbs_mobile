import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pandacrumbs_mobile/services/recipe_api.dart';

import 'recipe_api_test.dart' show MemoryCookies;

void main() {
  test(
    'cooking posts pantry quantities and CSRF to the atomic web form',
    () async {
      final paths = <String>[];
      final api = RecipeApi(
        cookies: MemoryCookies(),
        client: MockClient((req) async {
          paths.add(req.url.path);
          if (req.method == 'GET')
            return http.Response(
              '<input name="csrfmiddlewaretoken" value="test"><input name="qty_7">',
              200,
            );
          expect(req.bodyFields, {
            'csrfmiddlewaretoken': 'test',
            'food': 'Nasi',
            'qty_7': '2',
          });
          return http.Response(
            '',
            302,
            headers: {'location': '/habit-challenge/'},
            isRedirect: true,
          );
        }),
      );
      addTearDown(api.dispose);
      await api.cookMeal('pantry', 'Nasi', {'qty_7': '2'});
      expect(paths, [
        '/habit-challenge/pantry/cook/',
        '/habit-challenge/pantry/cook/save/',
      ]);
    },
  );
}
