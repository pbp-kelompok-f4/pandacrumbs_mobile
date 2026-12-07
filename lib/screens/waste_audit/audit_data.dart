import 'dart:convert';

import 'audit_platform.dart' as platform;

const auditReasons = [
  'Rusak atau basi',
  'Kedaluwarsa',
  'Porsi berlebih',
  'Terlalu matang',
  'Lainnya',
];

const auditUnits = [
  'porsi',
  'buah',
  'gram',
  'kg',
  'ml',
  'liter',
  'ikat',
  'lembar',
  'papan',
  'pcs',
  'potong',
  'kemasan',
];

final _words = RegExp(r'[\p{L}\p{N}]+', unicode: true);

List<String> _tokens(String value) =>
    _words.allMatches(value.toLowerCase()).map((m) => m.group(0)!).toList();

String auditRupiah(int amount) =>
    'Rp${amount.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => '.')}';

String auditDate(DateTime date, {bool short = false}) {
  const months = [
    'Januari',
    'Februari',
    'Maret',
    'April',
    'Mei',
    'Juni',
    'Juli',
    'Agustus',
    'September',
    'Oktober',
    'November',
    'Desember',
  ];
  final month = months[date.month - 1];
  return '${date.day} ${short ? month.substring(0, 3) : month} ${date.year}';
}

class WasteRecord {
  const WasteRecord({
    required this.id,
    required this.name,
    required this.quantity,
    required this.unit,
    required this.date,
    required this.reason,
    this.loss,
  });

  final int id;
  final String name;
  final String quantity;
  final String unit;
  final DateTime date;
  final String reason;
  final int? loss;

  factory WasteRecord.fromJson(Map<String, dynamic> json) => WasteRecord(
    id: json['id'] as int,
    name: json['name'] as String,
    quantity: json['quantity'] as String,
    unit: json['unit'] as String,
    date: DateTime.parse(json['date'] as String),
    reason: json['reason'] as String,
    loss: json['loss'] as int?,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'quantity': quantity,
    'unit': unit,
    'date': date.toIso8601String(),
    'reason': reason,
    'loss': loss,
  };

  bool matchesName(String query) {
    final terms = _tokens(query);
    if (terms.isEmpty) return query.trim().isEmpty;
    final words = _tokens(name).toSet();
    return terms.every(words.contains);
  }
}

class AuditFilters {
  const AuditFilters({this.from, this.to, this.reason});

  final DateTime? from;
  final DateTime? to;
  final String? reason;

  int get count =>
      (from != null || to != null ? 1 : 0) + (reason != null ? 1 : 0);

  bool includes(WasteRecord record) {
    final date = DateTime(record.date.year, record.date.month, record.date.day);
    return (from == null || !date.isBefore(from!)) &&
        (to == null || !date.isAfter(to!)) &&
        (reason == null || record.reason == reason);
  }
}

class AuditSummary {
  AuditSummary(List<WasteRecord> records)
    : count = records.length,
      pricedCount = records.where((r) => r.loss != null).length,
      loss = records.fold(0, (total, r) => total + (r.loss ?? 0)),
      reasons = _rank(records.map((r) => r.reason)),
      foods = _rank(records.map((r) => r.name)).take(3).toList();

  final int count;
  final int pricedCount;
  final int loss;
  final List<MapEntry<String, int>> reasons;
  final List<MapEntry<String, int>> foods;

  static List<MapEntry<String, int>> _rank(Iterable<String> names) {
    final counts = <String, int>{};
    final labels = <String, String>{};
    for (final name in names) {
      final key = name.trim().replaceAll(RegExp(r'\s+'), ' ').toLowerCase();
      labels.putIfAbsent(key, () => name.trim());
      counts.update(key, (value) => value + 1, ifAbsent: () => 1);
    }
    final entries = counts.entries.toList()
      ..sort((a, b) {
        final byCount = b.value.compareTo(a.value);
        return byCount == 0 ? a.key.compareTo(b.key) : byCount;
      });
    return [
      for (final entry in entries) MapEntry(labels[entry.key]!, entry.value),
    ];
  }
}

class AuditStore {
  const AuditStore();

  Future<List<WasteRecord>> load() async {
    final json = await platform.readAuditData();
    if (json == null) return _demoRecords();
    final rows = jsonDecode(json) as List<dynamic>;
    return rows
        .map((row) => WasteRecord.fromJson(row as Map<String, dynamic>))
        .toList();
  }

  Future<void> save(List<WasteRecord> records) => platform.writeAuditData(
    jsonEncode(records.map((r) => r.toJson()).toList()),
  );
}

List<WasteRecord> _demoRecords() {
  const sample = [
    ('Ayam goreng', '1', 'porsi', 25, 'Porsi berlebih', 7500),
    ('Susu kemasan', '250', 'ml', 24, 'Kedaluwarsa', 6000),
    ('Bayam', '1', 'ikat', 23, 'Rusak atau basi', 4000),
    ('Ayam goreng', '1', 'potong', 22, 'Rusak atau basi', 2500),
    ('Nasi putih', '1', 'porsi', 21, 'Porsi berlebih', 2000),
    ('Ayam goreng', '2', 'potong', 20, 'Rusak atau basi', 4000),
    ('Nasi putih', '1', 'porsi', 19, 'Lainnya', 2000),
    ('Roti tawar', '2', 'lembar', 18, 'Kedaluwarsa', null),
  ];
  return [
    for (final (index, (name, qty, unit, day, reason, loss)) in sample.indexed)
      WasteRecord(
        id: index + 1,
        name: name,
        quantity: qty,
        unit: unit,
        date: DateTime(2026, 10, day),
        reason: reason,
        loss: loss,
      ),
  ];
}

enum ProductCategory {
  all('Semua', null),
  dairy('Susu & olahan', 'en:dairies'),
  drinks('Minuman lain', 'en:beverages'),
  snacks('Camilan', 'en:snacks');

  const ProductCategory(this.label, this.tag);
  final String label;
  final String? tag;
}

class AuditProduct {
  const AuditProduct(this.name, this.brand, this.packaging);

  final String name;
  final String brand;
  final String packaging;
}

class AuditProductResults {
  const AuditProductResults(this.products, {this.isOffline = false});

  final List<AuditProduct> products;
  final bool isOffline;
}

class AuditProductSearch {
  final _cache = <(String, ProductCategory), AuditProductResults>{};

  Future<AuditProductResults> search(
    String input,
    ProductCategory category,
  ) async {
    final tokens = _tokens(input);
    if (tokens.isEmpty) return const AuditProductResults([]);
    final query = tokens.join(' ');
    final key = (query, category);
    final cached = _cache[key];
    if (cached != null) return cached;
    final tag = category.tag;
    final uri = Uri.https('search.openfoodfacts.org', '/search', {
      'q': tag == null ? query : '$query categories:"$tag"',
      'fields':
          'code,product_name,product_name_id,product_name_en,brands,quantity',
      'langs': 'id,en',
      'page_size': '12',
    });
    try {
      final payload = jsonDecode(await platform.fetchAuditProducts(uri)) as Map;
      final rows = payload['hits'] as List;
      final products = <AuditProduct>[];
      final seen = <String>{};
      for (final row in rows.whereType<Map>()) {
        final name = _productName(row);
        final key = (row['code'] ?? name).toString();
        if (name.isEmpty || !seen.add(key)) continue;
        final brand = _asText(row['brands'])
            .replaceAll(RegExp(r'\b[a-z]{2}:'), '');
        products.add(AuditProduct(name, brand, _asText(row['quantity'])));
      }
      if (_cache.length >= 20) _cache.remove(_cache.keys.first);
      return _cache[key] = AuditProductResults(products);
    } catch (_) {
      return AuditProductResults([
        for (final (name, packaging, group) in _offline)
          if ((category == ProductCategory.all || category == group) &&
              tokens.every((term) => _tokens(name).contains(term)))
            AuditProduct(name, group.label, packaging),
      ], isOffline: true);
    }
  }

  static String _productName(Map row) {
    for (final key in ['product_name_id', 'product_name_en', 'product_name']) {
      final value = _asText(row[key]);
      if (value.isNotEmpty) return value;
    }
    return '';
  }

  static String _asText(Object? value) => switch (value) {
    String value => value.trim(),
    List value => value.whereType<String>().join(', ').trim(),
    Map value => _asText(value['id'] ?? value['en'] ?? value['main']),
    _ => '',
  };

  static const _offline = [
    ('Susu UHT Full Cream', '1 liter', ProductCategory.dairy),
    ('Susu UHT Cokelat', '250 ml', ProductCategory.dairy),
    ('Jus jeruk kemasan', '250 ml', ProductCategory.drinks),
    ('Biskuit gandum', '120 gram', ProductCategory.snacks),
  ];
}
