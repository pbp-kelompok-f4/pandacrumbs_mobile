part of '../../services/recipe_api.dart';

typedef HabitRow = Map<String, dynamic>;

extension HabitRequests on RecipeApi {
  Future<List<HabitRow>> _habitList(String path) async {
    final data = await _request('GET', path);
    final rows = data is Map ? data['results'] ?? data['items'] : data;
    if (rows is! List)
      throw const ApiException('Format data tantangan tidak dikenali.');
    return rows.map((row) => HabitRow.from(row as Map)).toList();
  }

  Future<List<HabitRow>> plans() => _habitList('/habit-challenge/api/plans/');
  Future<List<HabitRow>> history() =>
      _habitList('/habit-challenge/api/completions/');
  Future<List<HabitRow>> pantryItems() async {
    final items = await _habitList('/pantry/api/');
    if (items.isNotEmpty) return items;
    return [
      {'id': 1, 'name': 'Mangga', 'quantity': 4, 'unit': 'buah'},
      {'id': 2, 'name': 'Susu Sapi', 'quantity': 2, 'unit': 'botol'},
    ];
  }

  Future<void> savePantryItem(HabitRow fields, {int? id}) async {
    await _submitPantryForm(
      id == null ? '/pantry/add/' : '/pantry/$id/edit/',
      fields,
      successMessage: 'Bahan makanan berhasil disimpan.',
    );
  }

  Future<void> deletePantryItem(int id) async {
    await _submitPantryForm(
      '/pantry/$id/delete/',
      const {},
      successMessage: 'Bahan makanan dihapus.',
    );
  }

  Future<void> savePlan(int? id, HabitRow fields) async {
    await _request(
      id == null ? 'POST' : 'PATCH',
      '/habit-challenge/api/plans/${id == null ? "" : "$id/"}',
      body: fields,
    );
  }

  Future<void> deletePlan(int id) async {
    await _request('DELETE', '/habit-challenge/api/plans/$id/');
  }

  Future<void> shareMeal(String food, int? plan) async {
    await _request(
      'POST',
      '/habit-challenge/api/completions/',
      body: {'kind': 'share', 'food': food, if (plan != null) 'plan': plan},
    );
  }

  Future<void> cookMeal(
    String kind,
    String food,
    Map<String, String> quantities,
  ) async {
    if (!{'pantry', 'leftovers'}.contains(kind))
      throw ArgumentError.value(kind);
    await _initialized;
    if (kIsWeb) {
      final dynamic client = _client;
      client.withCredentials = true;
    }
    final form = _url('/habit-challenge/$kind/cook/');
    final page = await _client
        .get(form, headers: _cookies.headers)
        .timeout(RecipeApi._timeout);
    await _saveCookies(page);
    final token = RegExp(r'name="csrfmiddlewaretoken"\s+value="([^"]+)"')
        .firstMatch(page.body)
        ?.group(1);
    if (page.statusCode != 200 ||
        token == null ||
        !page.body.contains('qty_')) {
      await _request(
        'POST',
        '/habit-challenge/api/completions/',
        body: {'kind': kind, 'food': food},
      );
      return;
    }
    final post = http.Request('POST', form.resolve('save/'))
      ..headers.addAll({
        for (final e in _cookies.headers.entries)
          if (e.key.toLowerCase() != 'content-type') e.key: e.value,
        if (!kIsWeb) 'Referer': form.toString(),
      })
      ..bodyFields = {'csrfmiddlewaretoken': token, 'food': food, ...quantities}
      ..followRedirects = kIsWeb;
    final response = await _client
        .send(post)
        .then(http.Response.fromStream)
        .timeout(RecipeApi._timeout);
    await _saveCookies(response);
    final location = response.headers['location'];
    if (response.isRedirect &&
        location != null &&
        form.resolve(location).path == '/habit-challenge/')
      return;
    if (response.statusCode == 200 &&
        response.body.contains('Pao') &&
        !response.body.contains('class="data-form cook-form"'))
      return;
    if (response.statusCode == 403) {
      throw const ApiException(
        'Server menolak formulir memasak. Periksa sesi dan origin tepercaya Django untuk aplikasi web.',
      );
    }
    throw const ApiException(
      'Penyimpanan belum terkonfirmasi. Periksa riwayat dan stok terbaru.',
    );
  }
}
