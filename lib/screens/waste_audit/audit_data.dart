import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

const _reasonLabels = {
  'spoiled': 'Rusak atau basi',
  'expired': 'Kedaluwarsa',
  'excess': 'Porsi berlebih',
  'other': 'Lainnya',
};
final auditReasons = List<String>.unmodifiable(_reasonLabels.values);
const auditUnits = ['porsi', 'gram', 'kg', 'ml', 'liter', 'pcs'];

final _words = RegExp(r'[\p{L}\p{N}]+', unicode: true);

List<String> _tokens(String value) =>
    _words.allMatches(value.toLowerCase()).map((m) => m.group(0)!).toList();

String auditMoneyNumber(num amount) {
  final parts = amount.toStringAsFixed(2).split('.');
  final whole = parts[0].replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (_) => '.',
  );
  return parts[1] == '00' ? whole : '$whole,${parts[1]}';
}

String auditRupiah(num amount) => 'Rp${auditMoneyNumber(amount)}';

String _auditDateIso(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-'
    '${date.month.toString().padLeft(2, '0')}-'
    '${date.day.toString().padLeft(2, '0')}';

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
  final num? loss;

  factory WasteRecord.fromJson(Map<String, dynamic> json) {
    final unit = json['unit'] as String;
    final reason = json['reason'] as String;
    final quantity = num.parse(json['quantity'].toString())
        .toString()
        .replaceFirst(RegExp(r'\.0+$'), '')
        .replaceAll('.', ',');
    final loss = json['estimated_loss'];
    return WasteRecord(
      id: json['id'] as int,
      name: json['food_name'] as String,
      quantity: quantity,
      unit: unit,
      date: DateTime.parse(json['wasted_on'] as String),
      reason:
          _reasonLabels[reason] ??
          (json['reason_display'] as String? ?? reason),
      loss: loss == null ? null : num.parse(loss.toString()),
    );
  }

  Map<String, Object?> toJson() => {
    'food_name': name,
    'quantity': quantity.replaceAll(',', '.'),
    'unit': unit,
    'wasted_on': _auditDateIso(date),
    'reason': _reasonLabels.entries
        .firstWhere((entry) => entry.value == reason)
        .key,
    'estimated_loss': loss?.toStringAsFixed(2),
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
      loss = records.fold<num>(0, (total, r) => total + (r.loss ?? 0)),
      reasons = _rank(records.map((r) => r.reason)),
      foods = _rank(records.map((r) => r.name)).take(3).toList();

  final int count;
  final int pricedCount;
  final num loss;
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

abstract interface class AuditStore {
  Future<List<WasteRecord>> load();
  Future<WasteRecord> save(WasteRecord record, {int? id});
  Future<void> delete(int id);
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

class AuditProductSearch {
  final _client = http.Client();
  final _cache = <(String, ProductCategory), List<AuditProduct>>{};

  void dispose() => _client.close();

  Future<List<AuditProduct>> search(
    String input,
    ProductCategory category,
  ) async {
    final tokens = _tokens(input);
    if (tokens.isEmpty) return const [];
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
    final response = await _client
        .get(
          uri,
          headers: {
            'Accept': 'application/json',
            if (!kIsWeb) 'User-Agent': 'PandaCrumbs/1.0 (PBP Fasilkom UI)',
          },
        )
        .timeout(const Duration(seconds: 8));
    if (response.statusCode != 200) {
      throw StateError('Open Food Facts: HTTP ${response.statusCode}');
    }
    final payload = jsonDecode(utf8.decode(response.bodyBytes)) as Map;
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
    return _cache[key] = products;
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
}
