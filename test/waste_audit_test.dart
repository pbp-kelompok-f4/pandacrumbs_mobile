import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pandacrumbs_mobile/screens/profile_screen.dart';
import 'package:pandacrumbs_mobile/screens/waste_audit/audit_data.dart';
import 'package:pandacrumbs_mobile/screens/waste_audit_screen.dart';
import 'package:pandacrumbs_mobile/services/recipe_api.dart';
import 'package:pandacrumbs_mobile/theme/panda_theme.dart';

import 'recipe_api_test.dart' show MemoryCookies;

class _MemoryStore implements AuditStore {
  _MemoryStore(this.records);
  List<WasteRecord> records;
  int loads = 0;

  @override
  Future<List<WasteRecord>> load() async {
    loads++;
    return List.of(records);
  }

  @override
  Future<WasteRecord> save(WasteRecord value, {int? id}) async {
    final saved = WasteRecord.fromJson({'id': id ?? 1, ...value.toJson()});
    records = [saved, ...records.where((record) => record.id != saved.id)];
    return saved;
  }

  @override
  Future<void> delete(int id) async =>
      records.removeWhere((record) => record.id == id);
}

WasteRecord _record(int id, String name, String reason, num? loss) =>
    WasteRecord(
      id: id,
      name: name,
      quantity: '1',
      unit: 'porsi',
      date: DateTime(2026, 10, 23 + id),
      reason: reason,
      loss: loss,
    );

Future<RecipeApi> _mount(
  WidgetTester tester,
  _MemoryStore store, {
  bool signedIn = true,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(390, 844);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
  final api = RecipeApi(
    cookies: MemoryCookies(),
    client: MockClient((_) async => http.Response('{}', 200)),
  );
  addTearDown(api.dispose);
  if (signedIn) await api.login('audit-test', 'test-only');
  await tester.pumpWidget(
    MaterialApp(
      theme: buildPandaTheme(),
      home: Scaffold(
        body: ListenableBuilder(
          listenable: api,
          builder: (context, _) => WasteAuditScreen(
            key: ValueKey((api.loggedIn, api.username)),
            api: api,
            onProfileTap: () => Navigator.of(context).push<void>(
              MaterialPageRoute(builder: (_) => ProfileScreen(api: api)),
            ),
            store: store,
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return api;
}

void main() {
  testWidgets('Audit pages open the shared profile and preserve a draft', (
    tester,
  ) async {
    await _mount(tester, _MemoryStore([]));

    Future<void> visitProfile() async {
      await tester.tap(find.byIcon(Icons.person_outline_rounded));
      await tester.pumpAndSettle();
      expect(find.byType(ProfileScreen), findsOneWidget);
      await tester.tap(find.byIcon(Icons.arrow_back_rounded));
      await tester.pumpAndSettle();
    }

    await visitProfile();
    expect(find.text('Food Waste Audit'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('audit-add')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('audit-name')), 'Jeruk');
    await visitProfile();
    expect(find.text('Jeruk'), findsOneWidget);

    await tester.tap(find.text('Cari produk kemasan'));
    await tester.pumpAndSettle();
    await visitProfile();
    expect(find.text('Produk kemasan'), findsOneWidget);
  });

  testWidgets(
    'Guest cannot load Audit, signed-in account starts empty, logout hides it',
    (tester) async {
      final store = _MemoryStore([]);
      final api = await _mount(tester, store, signedIn: false);
      expect(find.text('Masuk untuk membuka Food Waste Audit'), findsOneWidget);
      expect(find.byKey(const ValueKey('audit-add')), findsNothing);
      expect(store.loads, 0);
      await tester.tap(find.text('Masuk'));
      await tester.pumpAndSettle();
      expect(find.text('Akun PandaCrumbs'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      await api.login('audit-test', 'test-only');
      await tester.pumpAndSettle();
      expect(find.text('0 catatan'), findsOneWidget);
      expect(find.text('Rp28.000'), findsNothing);
      expect(store.loads, 1);
      await api.logout();
      await tester.pumpAndSettle();
      expect(find.text('Masuk untuk membuka Food Waste Audit'), findsOneWidget);
      expect(find.byKey(const ValueKey('audit-add')), findsNothing);
    },
  );

  test(
    'Django Audit uses the signed-in session and server-owned record IDs',
    () async {
      final requests = <String>[];
      var expired = false;
      final api = RecipeApi(
        cookies: MemoryCookies(),
        client: MockClient((request) async {
          requests.add('${request.method} ${request.url.path}');
          expect(request.headers['cookie'], 'sessionid=test-session');
          if (expired) return http.Response('{"detail":"Masuk dahulu."}', 403);
          if (request.method == 'GET') return http.Response('[]', 200);
          if (request.method == 'DELETE') return http.Response('', 204);
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          expect(body, {
            'food_name': 'Jeruk',
            'quantity': '1',
            'unit': 'porsi',
            'wasted_on': '2026-10-24',
            'reason': 'spoiled',
            'estimated_loss': '4500.50',
          });
          return http.Response(jsonEncode({'id': 42, ...body}), 200);
        }),
      );
      addTearDown(api.dispose);
      final store = DjangoAuditStore(api);
      await expectLater(store.load(), throwsA(isA<ApiException>()));
      expect(requests, isEmpty);
      await api.login('audit-test', 'test-only');
      expect(await store.load(), isEmpty);
      final record = _record(1, 'Jeruk', 'Rusak atau basi', 4500.50);
      final saved = await store.save(record);
      expect(saved.id, 42);
      expect(saved.loss, 4500.50);
      await store.save(saved, id: saved.id);
      await store.delete(saved.id);
      expect(requests, [
        'GET /waste-audit/api/',
        'POST /waste-audit/api/',
        'PATCH /waste-audit/api/42/',
        'DELETE /waste-audit/api/42/',
      ]);
      expired = true;
      await expectLater(store.load(), throwsA(isA<ApiException>()));
      expect(api.loggedIn, isFalse);
    },
  );

  test('Whole-word matching and inclusive combined audit filters', () {
    final ayam = _record(1, 'Ayam-Goreng', 'Rusak atau basi', 4000);
    final bayam = _record(2, 'Bayam', 'Rusak atau basi', null);
    expect(ayam.matchesName('AYAM'), isTrue);
    expect(ayam.matchesName('ayam goreng'), isTrue);
    expect(bayam.matchesName('ayam'), isFalse);
    expect(ayam.matchesName('ayam bakar'), isFalse);
    final sameDay = AuditFilters(
      from: ayam.date,
      to: ayam.date,
      reason: ayam.reason,
    );
    expect(sameDay.includes(ayam), isTrue);
    expect(sameDay.includes(bayam), isFalse);
    final summary = AuditSummary([
      ayam,
      bayam,
      _record(3, 'ayam-goreng', ayam.reason, 500),
    ]);
    expect(summary.loss, 4500);
    expect(summary.pricedCount, 2);
    expect(summary.foods.first.value, 2);
  });

  testWidgets('Compact summary, live search and reason filter', (tester) async {
    final store = _MemoryStore([
      _record(1, 'Ayam goreng', 'Rusak atau basi', 4000),
      _record(2, 'Bayam', 'Kedaluwarsa', 2000),
    ]);
    await _mount(tester, store);
    expect(find.text('Perkiraan kerugian').hitTestable(), findsOneWidget);
    expect(find.text('Catatan terbuang').hitTestable(), findsOneWidget);
    expect(find.text('Alasan paling sering').hitTestable(), findsOneWidget);
    await tester.tap(find.text('Riwayat'));
    await tester.pumpAndSettle();
    final search = find.byKey(const ValueKey('audit-search'));
    await tester.enterText(search, 'ayam');
    await tester.pumpAndSettle();
    expect(find.text('Ayam goreng'), findsOneWidget);
    expect(find.text('Bayam'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('audit-filter')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Semua alasan'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Rusak atau basi').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Terapkan'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ringkasan'));
    await tester.pumpAndSettle();
    expect(find.text('Rp4.000'), findsOneWidget);
    expect(find.text('1 catatan'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Validate, create, update and confirm deletion', (tester) async {
    final store = _MemoryStore([]);
    await _mount(tester, store);
    await tester.tap(find.byKey(const ValueKey('audit-add')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('audit-save')));
    await tester.pumpAndSettle();
    expect(find.text('Masukkan nama makanan.'), findsOneWidget);
    await tester.enterText(find.byKey(const ValueKey('audit-name')), 'Jeruk');
    await tester.enterText(find.byKey(const ValueKey('audit-quantity')), '2');
    await tester.tap(find.byKey(const ValueKey('audit-unit')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('pcs').last);
    await tester.pumpAndSettle();
    final reason = find.byKey(const ValueKey('audit-reason'));
    await tester.ensureVisible(reason);
    await tester.tap(reason);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Rusak atau basi').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('audit-save')));
    await tester.pumpAndSettle();
    expect(store.records.single.name, 'Jeruk');
    expect(store.records.single.loss, isNull);
    await tester.tap(find.text('Ubah'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('audit-quantity')), '3');
    await tester.enterText(find.byKey(const ValueKey('audit-loss')), '5.000');
    await tester.tap(find.byKey(const ValueKey('audit-save')));
    await tester.pumpAndSettle();
    expect(store.records.single.quantity, '3');
    expect(store.records.single.loss, 5000);
    await tester.tap(find.text('Hapus'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Batal'));
    await tester.pumpAndSettle();
    expect(store.records, hasLength(1));
    await tester.tap(find.text('Hapus'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hapus catatan'));
    await tester.pumpAndSettle();
    expect(store.records, isEmpty);
    expect(find.text('Belum ada catatan'), findsOneWidget);
  });
}
