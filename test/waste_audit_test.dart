import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandacrumbs_mobile/screens/waste_audit/audit_data.dart';
import 'package:pandacrumbs_mobile/screens/waste_audit_screen.dart';
import 'package:pandacrumbs_mobile/theme/panda_theme.dart';

class _MemoryStore extends AuditStore {
  _MemoryStore(this.records);
  List<WasteRecord> records;

  @override
  Future<List<WasteRecord>> load() async => List.of(records);

  @override
  Future<void> save(List<WasteRecord> values) async =>
      records = List.of(values);
}

WasteRecord _record(int id, String name, String reason, int? loss) =>
    WasteRecord(
      id: id,
      name: name,
      quantity: '1',
      unit: 'porsi',
      date: DateTime(2026, 10, 23 + id),
      reason: reason,
      loss: loss,
    );

Future<void> _mount(WidgetTester tester, _MemoryStore store) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(390, 844);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
  await tester.pumpWidget(
    MaterialApp(
      theme: buildPandaTheme(),
      home: Scaffold(
        body: WasteAuditScreen(onNavigate: (_) {}, store: store),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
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
    await tester.tap(find.text('buah').last);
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
