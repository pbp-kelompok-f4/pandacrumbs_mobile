part of '../../services/recipe_api.dart';

class DjangoAuditStore implements AuditStore {
  const DjangoAuditStore(this.api);

  final RecipeApi api;
  static const _path = '/waste-audit/api/';

  @override
  Future<List<WasteRecord>> load() async {
    final data = await api._request('GET', _path, needsSession: true);
    if (data is! List) {
      throw const ApiException('Daftar catatan Audit tidak valid.');
    }
    return data.map<WasteRecord>(_record).toList();
  }

  @override
  Future<WasteRecord> save(WasteRecord record, {int? id}) async => _record(
    await api._request(
      id == null ? 'POST' : 'PATCH',
      id == null ? _path : '$_path$id/',
      body: record.toJson(),
      needsSession: true,
    ),
  );

  @override
  Future<void> delete(int id) async {
    await api._request('DELETE', '$_path$id/', needsSession: true);
  }

  static WasteRecord _record(dynamic data) {
    try {
      return WasteRecord.fromJson(Map<String, dynamic>.from(data as Map));
    } catch (_) {
      throw const ApiException('Data catatan Audit tidak valid.');
    }
  }
}
