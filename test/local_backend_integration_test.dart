// Opt-in test against the isolated local Django smoke fixture, never production.
import 'package:flutter_test/flutter_test.dart';
import 'package:pbp_django_auth/pbp_django_auth.dart';
import 'package:pandacrumbs_mobile/services/recipe_api.dart';

class LocalCookies extends CookieRequest {
  @override
  Future init() async {
    initialized = true;
  }

  @override
  Future persist(String cookies) async {}
}

void main() {
  test(
    'real Django session supports recipe CRUD and private bookmarks',
    () async {
      final api = RecipeApi(
        cookies: LocalCookies(),
        baseUrl: 'http://127.0.0.1:8765',
      );
      await api.login('recipe_smoke', 'local-test-only');
      final created = await api.saveRecipe({
        'title': 'Integration soup',
        'ingredients': 'Carrot 100g',
        'steps': 'Boil',
        'portions': 2,
        'minutes': 15,
        'image_url': '',
      });
      expect(created.isOwner, true);
      final updated = await api.saveRecipe({
        'title': 'Updated integration soup',
      }, id: created.id);
      expect(updated.title, 'Updated integration soup');
      expect((await api.bookmark(created.id, true)).isSaved, true);
      expect(
        (await api.recipes(tab: 'saved')).map((r) => r.id),
        contains(created.id),
      );
      await api.bookmark(created.id, false);
      expect(
        (await api.recipes(tab: 'saved')).map((r) => r.id),
        isNot(contains(created.id)),
      );
      await api.deleteRecipe(created.id);
      expect(
        (await api.recipes()).map((r) => r.id),
        isNot(contains(created.id)),
      );
      await api.logout();
      expect(api.loggedIn, false);
      await expectLater(
        api.saveRecipe({'title': 'Guest'}),
        throwsA(isA<ApiException>()),
      );
      api.dispose();
    },
    skip: !const bool.fromEnvironment('RUN_LOCAL_BACKEND_TEST'),
  );
}
