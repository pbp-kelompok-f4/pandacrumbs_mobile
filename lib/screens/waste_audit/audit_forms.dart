import 'package:flutter/material.dart';

import '../../services/recipe_api.dart';
import '../../widgets/panda_chrome.dart';
import '../account_screen.dart';
import 'audit_data.dart';
import 'audit_style.dart';

class AuditRecordForm extends StatefulWidget {
  const AuditRecordForm({
    super.key,
    required this.api,
    this.record,
    required this.onSave,
  });

  final RecipeApi api;
  final WasteRecord? record;
  final Future<void> Function(WasteRecord) onSave;

  @override
  State<AuditRecordForm> createState() => _AuditRecordFormState();
}

class _AuditRecordFormState extends State<AuditRecordForm> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _name, _quantity, _loss;
  late final String? _sessionUser;
  late DateTime _date;
  String? _unit, _reason;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _sessionUser = widget.api.username;
    final r = widget.record;
    _name = TextEditingController(text: r?.name);
    _quantity = TextEditingController(text: r?.quantity);
    final loss = r?.loss;
    _loss = TextEditingController(
      text: loss == null ? null : auditMoneyNumber(loss),
    );
    _date = r?.date ?? DateUtils.dateOnly(DateTime.now());
    _unit = r?.unit;
    _reason = r?.reason;
  }

  @override
  void dispose() {
    _name.dispose();
    _quantity.dispose();
    _loss.dispose();
    super.dispose();
  }

  Future<void> _pickProduct() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final product = await Navigator.of(context).push<AuditProduct>(
      MaterialPageRoute(
        builder: (_) =>
            _AuditProductPage(api: widget.api, sessionUser: _sessionUser),
      ),
    );
    if (mounted && product != null) _name.text = product.name;
  }

  Future<void> _save() async {
    if (_saving ||
        !widget.api.loggedIn ||
        widget.api.username != _sessionUser ||
        !_form.currentState!.validate()) {
      return;
    }
    FocusManager.instance.primaryFocus?.unfocus();
    final amount = _loss.text.trim();
    final r = WasteRecord(
      id: widget.record?.id ?? 0,
      name: _name.text.trim(),
      quantity: _quantity.text.trim().replaceAll('.', ','),
      unit: _unit!,
      date: _date,
      reason: _reason!,
      loss: amount.isEmpty
          ? null
          : num.parse(amount.replaceAll('.', '').replaceAll(',', '.')),
    );
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.onSave(r);
      if (mounted) {
        setState(() => _saving = false);
        Navigator.of(context).pop(true);
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = error is ApiException
              ? error.message
              : 'Catatan gagal disimpan. Coba lagi.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final editing = widget.record != null;
    return PopScope(
      canPop: !_saving,
      child: _AuditPage(
        api: widget.api,
        sessionUser: _sessionUser,
        actionBar: AuditActionBar(
          includeBottomInset: true,
          child: AuditPill(
            _saving
                ? 'Menyimpan…'
                : editing
                ? 'Simpan perubahan'
                : 'Simpan catatan',
            key: const ValueKey('audit-save'),
            onTap: _saving ? null : _save,
            colors: AuditStyle.coralButton,
            ink: const Color(0xFF372017),
            border: const Color(0xFFCE6746),
            minimumHeight: 48,
            fontSize: 14,
            shadow: true,
          ),
        ),
        children: [
          _AuditBack(enabled: !_saving),
          const SizedBox(height: 14),
          Text(
            editing ? 'Ubah catatan' : 'Tambah catatan',
            style: AuditStyle.heading(31),
          ),
          const SizedBox(height: 7),
          Text(
            editing
                ? 'Koreksi informasi makanan yang tercatat.'
                : 'Catat makanan yang terbuang dan alasannya.',
            style: AuditStyle.text(14, color: AuditStyle.muted),
          ),
          const SizedBox(height: 16),
          Form(
            key: _form,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _AuditField(
                  'Nama makanan',
                  TextFormField(
                    key: const ValueKey('audit-name'),
                    controller: _name,
                    keyboardType: TextInputType.text,
                    textCapitalization: TextCapitalization.sentences,
                    style: AuditStyle.text(14, color: AuditStyle.forest),
                    decoration: auditInput(hint: 'Misalnya, ayam goreng'),
                    validator: (value) {
                      final name = value?.trim() ?? '';
                      if (name.isEmpty) return 'Masukkan nama makanan.';
                      if (name.length > 120) {
                        return 'Nama maksimal 120 karakter.';
                      }
                      return null;
                    },
                  ),
                ),
                if (!editing) ...[
                  const SizedBox(height: 8),
                  _AuditLookup(onTap: _saving ? null : _pickProduct),
                ],
                const SizedBox(height: 22),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: _AuditField(
                        'Jumlah',
                        TextFormField(
                          controller: _quantity,
                          key: const ValueKey('audit-quantity'),
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          style: AuditStyle.text(14, color: AuditStyle.forest),
                          decoration: auditInput(hint: 'Misalnya, 2'),
                          validator: (value) {
                            final raw = value?.trim() ?? '';
                            final quantity = double.tryParse(
                              raw.replaceAll(',', '.'),
                            );
                            if (!RegExp(r'^\d{1,8}(?:[.,]\d{1,2})?$')
                                    .hasMatch(raw) ||
                                quantity == null ||
                                !quantity.isFinite ||
                                quantity <= 0) {
                              return 'Masukkan jumlah positif, maksimal 2 angka desimal.';
                            }
                            return null;
                          },
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _AuditField(
                        'Satuan',
                        _AuditDropdown(
                          fieldKey: const ValueKey('audit-unit'),
                          options: auditUnits,
                          initial: _unit,
                          hint: 'Pilih satuan',
                          onChanged: (value) => _unit = value,
                          requiredField: true,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 17),
                _AuditDateField(
                  'Tanggal terbuang',
                  date: _date,
                  onPick: (value) {
                    if (value != null) setState(() => _date = value);
                  },
                ),
                const SizedBox(height: 17),
                _AuditField(
                  'Alasan',
                  _AuditDropdown(
                    fieldKey: const ValueKey('audit-reason'),
                    options: auditReasons,
                    initial: _reason,
                    hint: 'Pilih alasan',
                    onChanged: (value) => _reason = value,
                    requiredField: true,
                  ),
                ),
                const SizedBox(height: 17),
                _AuditField(
                  'Perkiraan kerugian (opsional)',
                  TextFormField(
                    key: const ValueKey('audit-loss'),
                    controller: _loss,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    style: AuditStyle.text(14, color: AuditStyle.forest),
                    decoration: auditInput(hint: 'Misalnya, 5.000')
                        .copyWith(prefixText: 'Rp '),
                    validator: (value) {
                      final raw = value?.trim() ?? '';
                      if (raw.isEmpty) return null;
                      if (!RegExp(
                            r'^(?:\d{1,10}|\d{1,3}(?:\.\d{3}){1,3})(?:,\d{1,2})?$',
                          ).hasMatch(raw) ||
                          num.parse(
                                raw.replaceAll('.', '').replaceAll(',', '.'),
                              ) >=
                              10000000000) {
                        return 'Masukkan nilai rupiah yang valid.';
                      }
                      return null;
                    },
                  ),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    _error!,
                    style: AuditStyle.text(
                      13,
                      color: AuditStyle.orangeInk,
                      bold: true,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class AuditFilterSheet extends StatefulWidget {
  const AuditFilterSheet({super.key, required this.filters});

  final AuditFilters filters;

  @override
  State<AuditFilterSheet> createState() => _AuditFilterSheetState();
}

class _AuditFilterSheetState extends State<AuditFilterSheet> {
  late DateTime? _from = widget.filters.from;
  late DateTime? _to = widget.filters.to;
  late String? _reason = widget.filters.reason;

  bool get _valid => _from == null || _to == null || !_to!.isBefore(_from!);

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 11, 16, 28),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 550),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Center(
                child: Container(
                  width: 46,
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0xFFCDCBC0),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 7),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Filter catatan',
                      style: AuditStyle.heading(26),
                    ),
                  ),
                  IconButton.filledTonal(
                    tooltip: 'Tutup filter',
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(
                      Icons.close,
                      size: 20,
                      color: AuditStyle.forest,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              _AuditDateField(
                'Dari tanggal',
                date: _from,
                onPick: (value) => setState(() => _from = value),
                allowClear: true,
              ),
              const SizedBox(height: 13),
              _AuditDateField(
                'Sampai tanggal',
                date: _to,
                onPick: (value) => setState(() => _to = value),
                allowClear: true,
              ),
              const SizedBox(height: 13),
              _AuditField(
                'Alasan',
                _AuditDropdown(
                  options: ['Semua alasan', ...auditReasons],
                  initial: _reason ?? 'Semua alasan',
                  hint: 'Semua alasan',
                  onChanged: (value) => setState(
                    () => _reason = value == 'Semua alasan' ? null : value,
                  ),
                ),
              ),
              if (!_valid) ...[
                const SizedBox(height: 8),
                Text(
                  'Tanggal akhir harus sama atau setelah tanggal awal.',
                  style: AuditStyle.text(13, color: AuditStyle.orangeInk),
                ),
              ],
              const SizedBox(height: 24),
              Row(
                children: [
                  Expanded(
                    flex: 1,
                    child: AuditPill(
                      'Reset',
                      onTap: () => Navigator.pop(context, const AuditFilters()),
                      border: AuditStyle.greenBorder,
                      minimumHeight: 48,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: AuditPill(
                      'Terapkan',
                      onTap: _valid
                          ? () => Navigator.pop(
                              context,
                              AuditFilters(
                                from: _from,
                                to: _to,
                                reason: _reason,
                              ),
                            )
                          : null,
                      colors: AuditStyle.coralButton,
                      ink: const Color(0xFF372017),
                      border: const Color(0xFFCE6746),
                      minimumHeight: 48,
                      fontSize: 14,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class AuditDeleteDialog extends StatelessWidget {
  const AuditDeleteDialog({super.key, required this.record});

  final WasteRecord record;

  @override
  Widget build(BuildContext context) => Dialog(
    backgroundColor: AuditStyle.paper,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(21)),
    insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 420),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 22, 16, 18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Hapus catatan?', style: AuditStyle.heading(26)),
            const SizedBox(height: 15),
            Text(
              '${record.name} · ${auditDate(record.date, short: true)}',
              style: AuditStyle.text(15, bold: true),
            ),
            const SizedBox(height: 7),
            Text(
              'Catatan ini akan dihapus dari riwayat.',
              style: AuditStyle.text(13, color: AuditStyle.muted),
            ),
            const SizedBox(height: 24),
            Row(
              children: [
                Expanded(
                  child: AuditPill(
                    'Batal',
                    onTap: () => Navigator.pop(context, false),
                    border: AuditStyle.greenBorder,
                    minimumHeight: 48,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: AuditPill(
                    'Hapus catatan',
                    onTap: () => Navigator.pop(context, true),
                    colors: AuditStyle.dangerButton,
                    ink: Colors.white,
                    border: const Color(0xFF96392F),
                    minimumHeight: 48,
                    fontSize: 14,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

class _AuditProductPage extends StatefulWidget {
  const _AuditProductPage({required this.api, required this.sessionUser});

  final RecipeApi api;
  final String? sessionUser;

  @override
  State<_AuditProductPage> createState() => _AuditProductPageState();
}

class _AuditProductPageState extends State<_AuditProductPage> {
  final _query = TextEditingController();
  final _lookup = AuditProductSearch();
  ProductCategory _category = ProductCategory.all;
  List<AuditProduct>? _result;
  bool _searchFailed = false;
  bool _loading = false;
  int _requestId = 0;

  @override
  void dispose() {
    _query.dispose();
    _lookup.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    final query = _query.text.trim();
    if (query.isEmpty) return;
    FocusManager.instance.primaryFocus?.unfocus();
    final requestId = ++_requestId;
    setState(() {
      _loading = true;
      _searchFailed = false;
      _result = null;
    });
    try {
      final result = await _lookup.search(query, _category);
      if (mounted && _requestId == requestId) setState(() => _result = result);
    } catch (_) {
      if (mounted && _requestId == requestId) {
        setState(() => _searchFailed = true);
      }
    } finally {
      if (mounted && _requestId == requestId) setState(() => _loading = false);
    }
  }

  void _selectCategory(ProductCategory category) {
    if (category == _category) return;
    setState(() => _category = category);
    if (_query.text.trim().isNotEmpty) _search();
  }

  @override
  Widget build(BuildContext context) {
    final results = _result;
    return _AuditPage(
      api: widget.api,
      sessionUser: widget.sessionUser,
      children: [
        const _AuditBack(),
        const SizedBox(height: 14),
        Text('Produk kemasan', style: AuditStyle.heading(31)),
        const SizedBox(height: 7),
        Text(
          'Referensi dari Open Food Facts',
          style: AuditStyle.text(14, color: AuditStyle.muted),
        ),
        const SizedBox(height: 32),
        TextField(
          controller: _query,
          key: const ValueKey('audit-product-query'),
          textInputAction: TextInputAction.search,
          onSubmitted: (_) => _search(),
          style: AuditStyle.text(14, color: AuditStyle.forest, bold: true),
          decoration: auditInput(
            hint: 'Cari produk, misalnya susu UHT',
            suffix: IconButton(
              onPressed: _search,
              tooltip: 'Cari produk',
              icon: const Icon(Icons.search, size: 20),
            ),
          ),
        ),
        const SizedBox(height: 18),
        Text('Kategori', style: AuditStyle.text(13, bold: true)),
        const SizedBox(height: 7),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            for (final category in ProductCategory.values)
              IntrinsicWidth(
                child: AuditPill(
                  category.label,
                  selected: category == _category,
                  onTap: () => _selectCategory(category),
                  colors: category == _category
                      ? AuditStyle.greenButton
                      : AuditStyle.inactiveButton,
                  border: category == _category
                      ? AuditStyle.greenBorder
                      : const Color(0xFFD9CCAB),
                ),
              ),
          ],
        ),
        const SizedBox(height: 21),
        if (_loading)
          const Center(
            child: Padding(
              padding: EdgeInsets.all(20),
              child: CircularProgressIndicator(color: AuditStyle.olive),
            ),
          )
        else if (_searchFailed)
          Text(
            'Open Food Facts sedang tidak terjangkau. Coba lagi atau isi nama makanan secara manual.',
            style: AuditStyle.text(13, color: AuditStyle.orangeInk),
          )
        else if (results != null) ...[
          if (results.isEmpty)
            Container(
              padding: const EdgeInsets.all(20),
              decoration: AuditStyle.surface(
                AuditStyle.inactiveButton,
                border: AuditStyle.line,
                radius: 18,
              ),
              child: Column(
                children: [
                  Text('Tidak ada produk', style: AuditStyle.heading(24)),
                  const SizedBox(height: 8),
                  Text(
                    'Coba kata kunci atau kategori lain.',
                    textAlign: TextAlign.center,
                    style: AuditStyle.text(14, color: AuditStyle.muted),
                  ),
                ],
              ),
            )
          else ...[
            Text(
              '${results.length} produk',
              style: AuditStyle.text(13, color: AuditStyle.muted, bold: true),
            ),
            const SizedBox(height: 10),
            for (final product in results)
              Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(13),
                decoration: BoxDecoration(
                  color: AuditStyle.paper,
                  border: Border.all(color: AuditStyle.line),
                  borderRadius: BorderRadius.circular(17),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(product.name, style: AuditStyle.text(18, bold: true)),
                    if (product.brand.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        product.brand,
                        style: AuditStyle.text(13, color: AuditStyle.muted),
                      ),
                    ],
                    if (product.packaging.isNotEmpty) ...[
                      const SizedBox(height: 5),
                      Text(
                        'Kemasan ${product.packaging}',
                        style: AuditStyle.text(13, color: AuditStyle.muted),
                      ),
                    ],
                    const SizedBox(height: 11),
                    AuditPill(
                      'Pilih produk',
                      onTap: () => Navigator.pop(context, product),
                      colors: AuditStyle.coralButton,
                      ink: const Color(0xFF372017),
                      border: const Color(0xFFCE6746),
                      shadow: true,
                    ),
                  ],
                ),
              ),
          ],
        ],
      ],
    );
  }
}

class _AuditPage extends StatelessWidget {
  const _AuditPage({
    required this.api,
    required this.sessionUser,
    required this.children,
    this.actionBar,
  });

  final RecipeApi api;
  final String? sessionUser;
  final List<Widget> children;
  final Widget? actionBar;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: api,
    builder: (context, _) {
      final signedIn = api.loggedIn && api.username == sessionUser;
      return Scaffold(
        backgroundColor: AuditStyle.cream,
        appBar: PandaAppBar(
          onProfileTap: () async {
            await Navigator.of(context).push<void>(
              MaterialPageRoute(builder: (_) => AccountScreen(api: api)),
            );
            if (context.mounted &&
                (!api.loggedIn || api.username != sessionUser)) {
              Navigator.of(context).maybePop();
            }
          },
        ),
        bottomNavigationBar: signedIn ? actionBar : null,
        body: AuditBackdrop(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 22),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 588),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: signedIn
                      ? children
                      : [
                          const _AuditBack(),
                          const SizedBox(height: 16),
                          Text(
                            'Sesi Audit berakhir.',
                            style: AuditStyle.heading(24),
                          ),
                          const Text(
                            'Kembali ke tab Waste Audit untuk masuk kembali.',
                          ),
                        ],
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}

class _AuditBack extends StatelessWidget {
  const _AuditBack({this.enabled = true});

  final bool enabled;

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.centerLeft,
    child: SizedBox(
      width: 106,
      child: AuditPill(
        '‹  Kembali',
        onTap: enabled ? () => Navigator.maybePop(context) : null,
        border: AuditStyle.greenBorder,
        minimumHeight: 44,
      ),
    ),
  );
}

class _AuditLookup extends StatelessWidget {
  const _AuditLookup({required this.onTap});

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Material(
    type: MaterialType.transparency,
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Ink(
        decoration: AuditStyle.surface(
          AuditStyle.greenButton,
          border: AuditStyle.greenBorder,
          radius: 12,
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  'Cari produk kemasan',
                  style: AuditStyle.text(
                    14,
                    color: AuditStyle.forest,
                    bold: true,
                  ),
                ),
              ),
              const Icon(
                Icons.chevron_right,
                size: 20,
                color: AuditStyle.forest,
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _AuditField extends StatelessWidget {
  const _AuditField(this.label, this.child);

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(label, style: AuditStyle.text(13, bold: true)),
      const SizedBox(height: 5),
      Semantics(label: label, child: child),
    ],
  );
}

class _AuditDropdown extends StatelessWidget {
  const _AuditDropdown({
    required this.options,
    required this.initial,
    required this.hint,
    required this.onChanged,
    this.requiredField = false,
    this.fieldKey,
  });

  final List<String> options;
  final String? initial;
  final String hint;
  final ValueChanged<String?> onChanged;
  final bool requiredField;
  final Key? fieldKey;

  @override
  Widget build(BuildContext context) {
    final selected = initial;
    final values = selected != null && !options.contains(selected)
        ? [selected, ...options]
        : options;
    return DropdownButtonFormField<String>(
      key: fieldKey,
      initialValue: selected,
      decoration: auditInput(hint: hint),
      style: AuditStyle.text(14, color: AuditStyle.forest),
      itemHeight: null,
      isExpanded: true,
      icon: const Icon(Icons.expand_more, size: 18),
      items: [
        for (final value in values)
          DropdownMenuItem(
            value: value,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Text(value),
            ),
          ),
      ],
      onChanged: onChanged,
      validator: requiredField
          ? (value) => value == null ? '$hint.' : null
          : null,
    );
  }
}

class _AuditDateField extends StatelessWidget {
  const _AuditDateField(
    this.label, {
    required this.date,
    required this.onPick,
    this.allowClear = false,
  });

  final String label;
  final DateTime? date;
  final ValueChanged<DateTime?> onPick;
  final bool allowClear;

  Future<void> _choose(BuildContext context) async {
    final today = DateUtils.dateOnly(DateTime.now());
    final initial = date ?? today;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(1900),
      lastDate: initial.isAfter(today) ? initial : today,
      helpText: label,
      cancelText: 'Batal',
      confirmText: 'Pilih',
    );
    if (picked != null && context.mounted) onPick(picked);
  }

  @override
  Widget build(BuildContext context) => _AuditField(
    label,
    Material(
      color: AuditStyle.paper,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(11),
        side: const BorderSide(color: AuditStyle.line),
      ),
      child: InkWell(
        onTap: () => _choose(context),
        borderRadius: BorderRadius.circular(11),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 46),
          child: Padding(
            padding: const EdgeInsets.only(left: 13, right: 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    date == null ? 'Pilih tanggal' : auditDate(date!),
                    style: AuditStyle.text(
                      14,
                      color: date == null
                          ? AuditStyle.muted
                          : AuditStyle.forest,
                    ),
                  ),
                ),
                if (allowClear && date != null)
                  IconButton(
                    icon: const Icon(Icons.close, size: 18),
                    tooltip: 'Hapus $label',
                    onPressed: () => onPick(null),
                  )
                else
                  const Padding(
                    padding: EdgeInsets.all(4),
                    child: Icon(
                      Icons.calendar_today_outlined,
                      size: 16,
                      color: AuditStyle.forest,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
