import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:pandacrumbs_mobile/models/recipe.dart';
import 'package:pandacrumbs_mobile/screens/recipe_screen.dart';
import 'package:pandacrumbs_mobile/services/recipe_api.dart';
import 'package:pandacrumbs_mobile/theme/panda_theme.dart';

import 'package:pandacrumbs_mobile/widgets/recipe_image.dart';

import 'recipe_api_test.dart' show recipeJson, MemoryCookies;

class RecipeServer extends RecipeApi {
  RecipeServer({bool signedIn = true})
    : this.withCookies(MemoryCookies()..loggedIn = signedIn);
  RecipeServer.withCookies(this.session, {http.Client? client})
    : super(cookies: session, client: client);
  final MemoryCookies session;
  final rows = <Map<String, dynamic>>[
    {...recipeJson},
  ];
  bool failLoad = false, failSave = false;
  @override
  Future<List<Recipe>> recipes({
    String tab = 'all',
    String query = '',
    List<String> ingredients = const [],
    bool quick = false,
  }) async {
    if (failLoad) throw const ApiException('Koneksi gagal');
    return rows
        .where(
          (r) =>
              (tab != 'saved' || r['is_saved'] == true) &&
              r['title'].toString().contains(query),
        )
        .map(Recipe.fromJson)
        .toList();
  }

  @override
  Future<Recipe> recipe(int id) async =>
      Recipe.fromJson(rows.firstWhere((r) => r['id'] == id));
  @override
  Future<Recipe> saveRecipe(Map<String, dynamic> fields, {int? id}) async {
    if (failSave) {
      session.loggedIn = false;
      throw const ApiException('Sesi berakhir.');
    }
    final row = {...recipeJson, ...fields, 'id': id ?? 8};
    rows.removeWhere((r) => r['id'] == row['id']);
    rows.add(row);
    return Recipe.fromJson(row);
  }

  @override
  Future<Recipe> bookmark(int id, bool saved) async {
    rows.firstWhere((r) => r['id'] == id)['is_saved'] = saved;
    return recipe(id);
  }

  @override
  Future<void> deleteRecipe(int id) async {
    rows.removeWhere((r) => r['id'] == id);
  }

  @override
  Future<List<Map<String, dynamic>>> products(
    String query,
    String category,
  ) async => [
    {'name': 'Milk', 'category': 'dairies', 'barcode': '123'},
  ];
}

Future<void> openRecipes(WidgetTester tester, RecipeServer api) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MaterialApp(
      theme: buildPandaTheme(),
      home: Scaffold(body: RecipeScreen(api: api)),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'narrow catalog keeps the recipe title above the image and opens details',
    (tester) async {
      final api = RecipeServer();
      const title = 'Sup sayuran dengan tahu dan sisa nasi semalam';
      api.rows.first['title'] = title;
      await openRecipes(tester, api);
      tester.view.physicalSize = const Size(320, 640);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text(title));
      await tester.pumpAndSettle();
      expect(
        tester.getBottomLeft(find.text(title)).dy,
        lessThan(tester.getTopLeft(find.byType(RecipeImage)).dy),
      );
      await tester.ensureVisible(find.text('Lihat resep'));
      await tester.tap(find.text('Lihat resep'));
      await tester.pumpAndSettle();
      expect(find.text('Detail resep'), findsOneWidget);
      expect(
        tester.getBottomLeft(find.text(title)).dy,
        lessThan(tester.getTopLeft(find.byType(RecipeImage)).dy),
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('live list opens actual details and bookmark updates saved tab', (
    tester,
  ) async {
    final api = RecipeServer();
    await openRecipes(tester, api);
    expect(find.text('Soup'), findsOneWidget);
    expect(find.text('Nasi goreng telur'), findsNothing);
    await tester.ensureVisible(find.text('Lihat resep'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lihat resep'));
    await tester.pumpAndSettle();
    expect(find.text('Carrot 100g'), findsOneWidget);
    expect(find.textContaining('Boil'), findsOneWidget);
    await tester.tap(find.byTooltip('Simpan resep'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Hapus bookmark'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Tersimpan'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tersimpan'));
    await tester.pumpAndSettle();
    expect(find.text('Soup'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('error retries and empty search shows honest empty state', (
    tester,
  ) async {
    final api = RecipeServer()..failLoad = true;
    await openRecipes(tester, api);
    expect(find.text('Koneksi gagal'), findsOneWidget);
    api.failLoad = false;
    await tester.tap(find.text('Coba lagi'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('recipe-search')), 'missing');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(find.text('Belum ada resep yang cocok.'), findsOneWidget);
  });

  testWidgets('form validates, retains failed input and returns saved recipe', (
    tester,
  ) async {
    final api = RecipeServer();
    await openRecipes(tester, api);
    await tester.tap(find.text('Tambah resep'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Simpan resep'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Simpan resep'));
    await tester.pumpAndSettle();
    expect(find.text('Wajib diisi.'), findsWidgets);
    for (final entry in {
      'title': 'Carrot soup',
      'ingredients': 'Carrot 100g',
      'steps': 'Boil carrots',
    }.entries) {
      await tester.enterText(
        find.byKey(Key('recipe-${entry.key}')),
        entry.value,
      );
    }
    api.failSave = true;
    await tester.ensureVisible(find.text('Simpan resep'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Simpan resep'));
    await tester.pumpAndSettle();
    expect(find.text('Carrot soup'), findsOneWidget);
    expect(find.text('Sesi berakhir.'), findsOneWidget);
    api.failSave = false;
    await tester.tap(find.text('Simpan resep'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Nama pengguna'),
      'chef',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Kata sandi'),
      'test-only',
    );
    final signIn = find.widgetWithText(FilledButton, 'Masuk');
    await tester.ensureVisible(signIn);
    await tester.tap(signIn);
    await tester.pumpAndSettle();
    expect(api.rows.last['steps'], 'Boil carrots');
    await tester.scrollUntilVisible(
      find.text('Carrot soup'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(find.text('Carrot soup'), findsOneWidget);
    expect(find.byType(RecipeScreen), findsOneWidget);
  });

  testWidgets('owner edits and deletion requires explicit confirmation', (
    tester,
  ) async {
    final api = RecipeServer();
    await openRecipes(tester, api);
    await tester.ensureVisible(find.text('Lihat resep'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lihat resep'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Ubah resep'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('recipe-title')), 'New soup');
    await tester.ensureVisible(find.text('Simpan resep'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Simpan resep'));
    await tester.pumpAndSettle();
    expect(find.text('New soup'), findsOneWidget);
    await tester.tap(find.byTooltip('Hapus resep'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Batal'));
    await tester.pumpAndSettle();
    expect(find.text('New soup'), findsOneWidget);
    await tester.tap(find.byTooltip('Hapus resep'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hapus'));
    await tester.pumpAndSettle();
    expect(find.text('Belum ada resep yang cocok.'), findsOneWidget);
  });

  testWidgets('another authors recipe has no edit or delete controls', (
    tester,
  ) async {
    final api = RecipeServer();
    api.rows[0]['is_owner'] = false;
    await openRecipes(tester, api);
    await tester.ensureVisible(find.text('Lihat resep'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lihat resep'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Ubah resep'), findsNothing);
    expect(find.byTooltip('Hapus resep'), findsNothing);
  });
  testWidgets('guest signs in before opening the recipe editor', (
    tester,
  ) async {
    final api = RecipeServer(signedIn: false);
    await openRecipes(tester, api);
    await tester.tap(find.text('Tambah resep'));
    await tester.pumpAndSettle();
    expect(find.text('Akun PandaCrumbs'), findsOneWidget);
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Nama pengguna'),
      'chef',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Kata sandi'),
      'test-only',
    );
    final signIn = find.widgetWithText(FilledButton, 'Masuk');
    await tester.ensureVisible(signIn);
    await tester.tap(signIn);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('recipe-title')), findsOneWidget);
    expect(find.text('Simpan resep'), findsOneWidget);
  });

  testWidgets('product reference selection appends an editable ingredient', (
    tester,
  ) async {
    final api = RecipeServer();
    await openRecipes(tester, api);
    await tester.tap(find.text('Tambah resep'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Cari referensi produk'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cari referensi produk'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Nama produk'),
      'milk',
    );
    await tester.tap(find.text('Cari produk'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Milk'));
    await tester.pumpAndSettle();
    final field = tester.widget<TextFormField>(
      find.byKey(const Key('recipe-ingredients')),
    );
    expect(field.controller!.text, 'Milk');
    await tester.enterText(
      find.byKey(const Key('recipe-ingredients')),
      'Milk 200ml',
    );
    expect(field.controller!.text, 'Milk 200ml');
  });
}
