import 'package:flutter/material.dart';

import '../services/recipe_api.dart';
import '../theme/panda_theme.dart';
import 'account_screen.dart';
import 'recipe_product_picker.dart';

class PantryItemFormScreen extends StatefulWidget {
  const PantryItemFormScreen({super.key, required this.api, this.item});

  final RecipeApi api;
  final Map<String, dynamic>? item;

  @override
  State<PantryItemFormScreen> createState() => _PantryItemFormScreenState();
}

class _PantryItemFormScreenState extends State<PantryItemFormScreen> {
  static const _categories = [
    'Buah Segar',
    'Sayuran',
    'Susu',
    'Yogurt',
    'Protein',
    'Bahan Pokok',
    'Lainnya',
  ];
  static const _units = [
    'pcs',
    'kg',
    'gram',
    'liter',
    'pack',
    'botol',
    'kotak',
  ];
  static const _locations = ['Kulkas', 'Freezer', 'Rak Dapur'];

  final _form = GlobalKey<FormState>();
  late final TextEditingController _product,
      _name,
      _quantity,
      _expiry,
      _added,
      _barcode,
      _imageUrl;
  late String _category, _unit, _location;
  DateTime? _expiresOn;
  late DateTime _addedOn;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final item = widget.item;
    _product = TextEditingController(text: item?['product_name']?.toString());
    _name = TextEditingController(text: item?['name']?.toString());
    _barcode = TextEditingController(text: item?['barcode']?.toString());
    _imageUrl = TextEditingController(
      text: (item?['image_url'] ?? item?['photo_url'] ?? item?['image'])
          ?.toString(),
    );
    _quantity = TextEditingController(
      text: item?['quantity']?.toString() ?? '',
    );
    _expiresOn = DateTime.tryParse(item?['expires_on']?.toString() ?? '');
    _addedOn =
        DateTime.tryParse(item?['stored_on']?.toString() ?? '') ??
        DateUtils.dateOnly(DateTime.now());
    _expiry = TextEditingController(text: _formatDate(_expiresOn));
    _added = TextEditingController(text: _formatDate(_addedOn));
    _category = _selectedValue(_categories, item?['category'], _categories[0]);
    _unit = _selectedValue(_units, item?['unit'], _units[0]);
    _location = _selectedValue(_locations, item?['location'], _locations[0]);
  }

  String _selectedValue(List<String> options, dynamic value, String fallback) {
    final text = value?.toString();
    return options.contains(text) ? text! : fallback;
  }

  static String _formatDate(DateTime? date) {
    if (date == null) return '';
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    return '$day/$month/${date.year}';
  }

  static String _isoDate(DateTime date) {
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    return '${date.year}-$month-$day';
  }

  @override
  void dispose() {
    _product.dispose();
    _name.dispose();
    _quantity.dispose();
    _expiry.dispose();
    _added.dispose();
    _barcode.dispose();
    _imageUrl.dispose();
    super.dispose();
  }

  Future<void> _pickProduct() async {
    final product = await Navigator.push<Map<String, dynamic>>(
      context,
      MaterialPageRoute(builder: (_) => RecipeProductPicker(api: widget.api)),
    );
    if (product == null || !mounted) return;
    setState(() {
      final name = product['name']?.toString() ?? '';
      _product.text = name;
      if (_name.text.trim().isEmpty) _name.text = name;
      _barcode.text = product['barcode']?.toString() ?? '';
      _imageUrl.text =
          (product['image_url'] ?? product['image'])?.toString() ?? '';
    });
  }

  Future<void> _pickDate({required bool expiryDate}) async {
    final current = expiryDate ? _expiresOn : _addedOn;
    final selected = await showDatePicker(
      context: context,
      initialDate: current ?? DateUtils.dateOnly(DateTime.now()),
      firstDate: DateTime(2000),
      lastDate: expiryDate
          ? DateTime(2100)
          : DateUtils.dateOnly(DateTime.now()),
      helpText: expiryDate
          ? 'Pilih tanggal kedaluwarsa'
          : 'Pilih tanggal masuk',
    );
    if (selected == null || !mounted) return;
    setState(() {
      if (expiryDate) {
        _expiresOn = selected;
        _expiry.text = _formatDate(selected);
      } else {
        _addedOn = selected;
        _added.text = _formatDate(selected);
      }
    });
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (!await ensureRecipeLogin(context, widget.api) || !mounted) return;
      final quantity = int.parse(_quantity.text.trim());
      final id = int.tryParse(widget.item?['id']?.toString() ?? '');
      await widget.api.savePantryItem({
        'name': _name.text.trim(),
        'barcode': _barcode.text.trim(),
        'image_url': _imageUrl.text.trim(),
        'category': _category,
        'quantity': quantity,
        'unit': _unit,
        'location': _location,
        'expires_on': _isoDate(_expiresOn!),
        'stored_on': _isoDate(_addedOn),
      }, id: id);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _dateField(
    String label,
    TextEditingController controller,
    VoidCallback onTap,
  ) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: TextFormField(
      controller: controller,
      readOnly: true,
      enabled: !_busy,
      onTap: onTap,
      decoration: InputDecoration(
        labelText: label,
        hintText: 'DD/MM/YYYY',
        suffixIcon: const Icon(Icons.calendar_today_outlined, size: 19),
      ),
      validator: (value) =>
          value == null || value.isEmpty ? 'Pilih tanggal.' : null,
    ),
  );

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_busy,
    child: Scaffold(
      backgroundColor: PandaColors.paper,
      appBar: AppBar(
        title: Text(
          widget.item == null ? 'Tambah bahan makanan' : 'Ubah bahan',
        ),
      ),
      body: Theme(
        data: Theme.of(context).copyWith(
          inputDecorationTheme: const InputDecorationTheme(
            filled: true,
            fillColor: PandaColors.warmCard,
            contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 16),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.all(Radius.circular(14)),
              borderSide: BorderSide.none,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.all(Radius.circular(14)),
              borderSide: BorderSide.none,
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.all(Radius.circular(14)),
              borderSide: BorderSide.none,
            ),
            disabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.all(Radius.circular(14)),
              borderSide: BorderSide.none,
            ),
            errorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.all(Radius.circular(14)),
              borderSide: BorderSide.none,
            ),
            focusedErrorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.all(Radius.circular(14)),
              borderSide: BorderSide.none,
            ),
          ),
        ),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620),
            child: Form(
              key: _form,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
                children: [
                  Text(
                    widget.item == null
                        ? 'Lengkapi informasi bahan yang disimpan.'
                        : 'Perbarui informasi bahan di pantry.',
                    style: const TextStyle(
                      color: PandaColors.muted,
                      height: 1.45,
                    ),
                  ),
                  const SizedBox(height: 22),
                  TextFormField(
                    controller: _product,
                    readOnly: true,
                    enabled: !_busy,
                    onTap: _pickProduct,
                    decoration: const InputDecoration(
                      labelText: 'Cari Produk',
                      hintText: 'Nama Produk',
                      suffixIcon: Icon(Icons.search),
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _name,
                    enabled: !_busy,
                    minLines: 2,
                    maxLines: 3,
                    maxLength: 120,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(
                      labelText: 'Nama Bahan Makanan',
                      hintText: 'Contoh: Bayam segar',
                      alignLabelWithHint: true,
                    ),
                    validator: (value) => value == null || value.trim().isEmpty
                        ? 'Nama bahan wajib diisi.'
                        : null,
                  ),
                  const SizedBox(height: 4),
                  TextFormField(
                    controller: _barcode,
                    enabled: !_busy,
                    keyboardType: TextInputType.number,
                    maxLength: 80,
                    decoration: const InputDecoration(
                      labelText: 'Barcode (opsional)',
                      hintText: 'Contoh: 8991234567890',
                    ),
                  ),
                  const SizedBox(height: 4),
                  TextFormField(
                    controller: _imageUrl,
                    enabled: !_busy,
                    keyboardType: TextInputType.url,
                    textCapitalization: TextCapitalization.none,
                    maxLength: 500,
                    decoration: const InputDecoration(
                      labelText: 'URL foto (opsional)',
                      hintText: 'https://contoh.com/foto-makanan.jpg',
                    ),
                    validator: (value) {
                      final text = (value ?? '').trim();
                      if (text.isEmpty) return null;
                      final uri = Uri.tryParse(text);
                      if (uri == null ||
                          !{
                            'http',
                            'https',
                          }.contains(uri.scheme.toLowerCase()) ||
                          uri.host.isEmpty) {
                        return 'Masukkan URL foto HTTP atau HTTPS yang valid.';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 4),
                  DropdownButtonFormField<String>(
                    isExpanded: true,
                    initialValue: _category,
                    decoration: const InputDecoration(
                      labelText: 'Jenis Makanan',
                    ),
                    items: [
                      for (final category in _categories)
                        DropdownMenuItem(
                          value: category,
                          child: Text(category),
                        ),
                    ],
                    onChanged: _busy
                        ? null
                        : (value) =>
                              setState(() => _category = value ?? _category),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        flex: 3,
                        child: TextFormField(
                          controller: _quantity,
                          enabled: !_busy,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Jumlah Stok',
                            hintText: 'Contoh: 2',
                          ),
                          validator: (value) {
                            final quantity = int.tryParse((value ?? '').trim());
                            return quantity == null || quantity <= 0
                                ? 'Masukkan jumlah yang valid.'
                                : null;
                          },
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        flex: 2,
                        child: DropdownButtonFormField<String>(
                          isExpanded: true,
                          initialValue: _unit,
                          decoration: const InputDecoration(
                            labelText: 'Satuan',
                          ),
                          items: [
                            for (final unit in _units)
                              DropdownMenuItem(value: unit, child: Text(unit)),
                          ],
                          onChanged: _busy
                              ? null
                              : (value) =>
                                    setState(() => _unit = value ?? _unit),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  DropdownButtonFormField<String>(
                    isExpanded: true,
                    initialValue: _location,
                    decoration: const InputDecoration(
                      labelText: 'Lokasi Penyimpanan',
                    ),
                    items: [
                      for (final location in _locations)
                        DropdownMenuItem(
                          value: location,
                          child: Text(location),
                        ),
                    ],
                    onChanged: _busy
                        ? null
                        : (value) =>
                              setState(() => _location = value ?? _location),
                  ),
                  const SizedBox(height: 16),
                  _dateField(
                    'Tanggal Kedaluwarsa',
                    _expiry,
                    () => _pickDate(expiryDate: true),
                  ),
                  _dateField(
                    'Tanggal Masuk Penyimpanan',
                    _added,
                    () => _pickDate(expiryDate: false),
                  ),
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: Text(
                        _error!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ),
                  FilledButton(
                    onPressed: _busy ? null : _save,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(50),
                    ),
                    child: Text(_busy ? 'Menyimpan…' : 'Simpan bahan makanan'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
