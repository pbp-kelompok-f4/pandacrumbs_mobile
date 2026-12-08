import 'package:flutter/material.dart';

import '../services/recipe_api.dart';

class RecipeProductPicker extends StatefulWidget {
  const RecipeProductPicker({super.key, required this.api});
  final RecipeApi api;
  @override
  State<RecipeProductPicker> createState() => _RecipeProductPickerState();
}

class _RecipeProductPickerState extends State<RecipeProductPicker> {
  final _query = TextEditingController();
  String _category = '';
  String? _error;
  bool _busy = false, _searched = false;
  List<Map<String, dynamic>> _products = [];
  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    if (_query.text.trim().length < 2) {
      setState(() => _error = 'Masukkan minimal dua karakter.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _products = [];
    });
    try {
      final products = await widget.api.products(_query.text.trim(), _category);
      if (mounted) {
        setState(() {
          _products = products;
          _searched = true;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Referensi bahan kemasan')),
    body: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const Text(
          'Data dari Open Food Facts. Pilih produk untuk mengisi nama, barcode, dan URL fotonya.',
        ),
        const SizedBox(height: 20),
        TextField(
          controller: _query,
          enabled: !_busy,
          maxLength: 80,
          textInputAction: TextInputAction.search,
          onSubmitted: (_) => _search(),
          decoration: const InputDecoration(
            labelText: 'Nama produk',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          isExpanded: true,
          initialValue: _category,
          decoration: const InputDecoration(
            labelText: 'Kategori',
            border: OutlineInputBorder(),
          ),
          items: const [
            DropdownMenuItem(value: '', child: Text('Semua kategori')),
            DropdownMenuItem(
              value: 'dairies',
              child: Text('Susu dan olahannya'),
            ),
            DropdownMenuItem(
              value: 'cereals-and-potatoes',
              child: Text('Sereal dan bahan pokok'),
            ),
            DropdownMenuItem(value: 'vegetables', child: Text('Sayuran')),
            DropdownMenuItem(value: 'snacks', child: Text('Camilan')),
          ],
          onChanged: _busy ? null : (v) => setState(() => _category = v ?? ''),
        ),
        const SizedBox(height: 16),
        FilledButton(
          onPressed: _busy ? null : _search,
          child: Text(_busy ? 'Mencari…' : 'Cari produk'),
        ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Text(
              _error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
        if (_searched && !_busy && _products.isEmpty && _error == null)
          const Padding(
            padding: EdgeInsets.all(16),
            child: Text(
              'Produk tidak ditemukan. Bahan tetap dapat ditulis secara manual.',
            ),
          ),
        for (final product in _products)
          Card(
            child: ListTile(
              title: Text(product['name']?.toString() ?? ''),
              subtitle: Text(
                [
                  if ((product['category']?.toString() ?? '').isNotEmpty)
                    product['category'].toString(),
                  if ((product['barcode']?.toString() ?? '').isNotEmpty)
                    'Barcode: ${product['barcode']}',
                ].join(' · '),
              ),
              trailing: const Icon(Icons.add),
              onTap: () => Navigator.pop(context, product),
            ),
          ),
      ],
    ),
  );
}
