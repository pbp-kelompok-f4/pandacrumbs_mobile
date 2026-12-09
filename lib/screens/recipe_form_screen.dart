import 'package:flutter/material.dart';

import '../models/recipe.dart';
import '../services/recipe_api.dart';
import 'account_screen.dart';
import 'recipe_product_picker.dart';

class RecipeFormScreen extends StatefulWidget {
  const RecipeFormScreen({super.key, required this.api, this.recipe});
  final RecipeApi api;
  final Recipe? recipe;
  @override
  State<RecipeFormScreen> createState() => _RecipeFormScreenState();
}

class _RecipeFormScreenState extends State<RecipeFormScreen> {
  final _form = GlobalKey<FormState>();
  late final Map<String, TextEditingController> _fields;
  bool _busy = false;
  String? _error;
  @override
  void initState() {
    super.initState();
    final r = widget.recipe;
    _fields = {
      'title': r?.title ?? '',
      'ingredients': r?.ingredients ?? '',
      'steps': r?.steps ?? '',
      'portions': '${r?.portions ?? 2}',
      'minutes': '${r?.minutes ?? 15}',
      'image_url': r?.imageUrl ?? '',
    }.map((key, value) => MapEntry(key, TextEditingController(text: value)));
  }

  @override
  void dispose() {
    for (final c in _fields.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (!await ensureRecipeLogin(context, widget.api) || !mounted) {
        if (mounted) setState(() => _busy = false);
        return;
      }
      final recipe = await widget.api.saveRecipe({
        for (final name in ['title', 'ingredients', 'steps', 'image_url'])
          name: _fields[name]!.text.trim(),
        'portions': int.parse(_fields['portions']!.text.trim()),
        'minutes': int.parse(_fields['minutes']!.text.trim()),
      }, id: widget.recipe?.id);
      if (mounted) {
        setState(() => _busy = false);
        Navigator.pop(context, recipe);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _busy = false;
        });
      }
    }
  }

  Future<void> _pickProduct() async {
    final product = await Navigator.push<Map<String, dynamic>>(
      context,
      MaterialPageRoute(builder: (_) => RecipeProductPicker(api: widget.api)),
    );
    final name = product?['name']?.toString().trim() ?? '';
    if (name.isEmpty || !mounted) return;
    final existing = _fields['ingredients']!.text.trimRight();
    _fields['ingredients']!.text =
        '${existing.isEmpty ? '' : '$existing\n'}$name';
  }

  Widget _field(
    String name,
    String label, {
    int lines = 1,
    bool number = false,
    int? limit,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 18),
    child: TextFormField(
      key: Key('recipe-$name'),
      controller: _fields[name],
      enabled: !_busy,
      minLines: lines,
      maxLines: lines == 1 ? 1 : lines + 4,
      maxLength: limit,
      keyboardType: number
          ? TextInputType.number
          : lines > 1
          ? TextInputType.multiline
          : TextInputType.text,
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
        alignLabelWithHint: true,
      ),
      validator: (value) {
        final s = value?.trim() ?? '';
        if (name == 'image_url') {
          if (s.isEmpty) return null;
          final uri = Uri.tryParse(s);
          return uri == null ||
                  !['http', 'https'].contains(uri.scheme) ||
                  uri.host.isEmpty
              ? 'Masukkan URL http atau https yang valid.'
              : null;
        }
        if (s.isEmpty) return 'Wajib diisi.';
        if (number) {
          final n = int.tryParse(s);
          if (n == null || n < 1 || n > 32767) {
            return 'Gunakan bilangan bulat 1–32767.';
          }
        }
        if (limit != null && s.length > limit) {
          return 'Maksimal $limit karakter.';
        }
        return null;
      },
    ),
  );

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_busy,
    child: Scaffold(
      appBar: AppBar(
        title: Text(widget.recipe == null ? 'Tambah resep' : 'Ubah resep'),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Form(
            key: _form,
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Bagikan cara mengolah bahan sisa. Tulis satu bahan beserta takaran dan satu langkah per baris.',
                  ),
                  const SizedBox(height: 24),
                  _field('title', 'Judul resep', limit: 120),
                  _field('ingredients', 'Bahan dan takaran', lines: 4),
                  OutlinedButton.icon(
                    onPressed: _busy ? null : _pickProduct,
                    icon: const Icon(Icons.search),
                    label: const Text('Cari referensi produk'),
                  ),
                  const Padding(
                    padding: EdgeInsets.only(top: 8, bottom: 20),
                    child: Text(
                      'Referensi produk bersifat opsional. Lengkapi takaran sendiri.',
                    ),
                  ),
                  _field('steps', 'Langkah memasak', lines: 5),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: _field('portions', 'Porsi', number: true),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: _field('minutes', 'Waktu (menit)', number: true),
                      ),
                    ],
                  ),
                  _field('image_url', 'URL foto (opsional)', limit: 200),
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 16),
                      child: Text(
                        _error!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ),
                  FilledButton(
                    onPressed: _busy ? null : _save,
                    child: Text(_busy ? 'Menyimpan…' : 'Simpan resep'),
                  ),
                  const SizedBox(height: 24),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
