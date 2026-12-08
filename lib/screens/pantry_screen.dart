import 'dart:async';

import 'package:flutter/material.dart';

import '../services/recipe_api.dart';
import '../theme/panda_theme.dart';
import '../widgets/panda_chrome.dart';
import 'account_screen.dart';
import 'pantry_item_form_screen.dart';

class PantryScreen extends StatefulWidget {
  const PantryScreen({super.key, required this.api});

  final RecipeApi api;

  @override
  State<PantryScreen> createState() => _PantryScreenState();
}

class _PantryScreenState extends State<PantryScreen> {
  List<Map<String, dynamic>> _items = [];
  bool _loading = true;
  bool _wasLoggedIn = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _wasLoggedIn = widget.api.loggedIn;
    widget.api.addListener(_sessionChanged);
    if (_wasLoggedIn) {
      unawaited(_load());
    } else {
      _loading = false;
    }
  }

  @override
  void dispose() {
    widget.api.removeListener(_sessionChanged);
    super.dispose();
  }

  void _sessionChanged() {
    final loggedIn = widget.api.loggedIn;
    if (loggedIn == _wasLoggedIn) return;
    _wasLoggedIn = loggedIn;
    if (loggedIn) {
      unawaited(_load());
    } else if (mounted) {
      setState(() {
        _items = [];
        _loading = false;
        _error = null;
      });
    }
  }

  Future<void> _load() async {
    if (!widget.api.loggedIn) {
      if (mounted) {
        setState(() {
          _items = [];
          _loading = false;
          _error = null;
        });
      }
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final items = await widget.api.pantryItems();
      if (mounted) {
        setState(() {
          _items = items;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _loading = false;
        });
      }
    }
  }

  Future<void> _openForm({Map<String, dynamic>? item}) async {
    if (!await ensureRecipeLogin(context, widget.api) || !mounted) return;
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => PantryItemFormScreen(api: widget.api, item: item),
      ),
    );
    if (saved == true && mounted) await _load();
  }

  Future<void> _delete(Map<String, dynamic> item) async {
    final id = int.tryParse(item['id']?.toString() ?? '');
    if (id == null) {
      showPandaMessage(context, 'ID bahan tidak tersedia.');
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hapus bahan?'),
        content: Text('Hapus ${item['name'] ?? 'bahan ini'} dari pantry?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await widget.api.deletePantryItem(id);
      if (mounted) {
        await _load();
        if (mounted) showPandaMessage(context, 'Bahan berhasil dihapus.');
      }
    } catch (e) {
      if (mounted) showPandaMessage(context, e.toString());
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: PandaColors.paper,
    floatingActionButton: _items.isEmpty || _loading || _error != null
        ? null
        : FloatingActionButton(
            tooltip: 'Tambah bahan makanan',
            onPressed: () => _openForm(),
            backgroundColor: PandaColors.terracotta,
            foregroundColor: Colors.white,
            child: const Icon(Icons.add, size: 30),
          ),
    body: _loading
        ? const Center(child: CircularProgressIndicator())
        : _error != null
        ? _PantryLoadError(message: _error!, onRetry: _load)
        : _items.isEmpty
        ? _EmptyPantry(onAdd: () => _openForm())
        : CustomScrollView(
            slivers: [
              const SliverToBoxAdapter(
                child: PandaPageHeading(
                  title: 'Smart Pantry',
                  bottomSpacing: 8,
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 88),
                sliver: SliverList.separated(
                  itemCount: _items.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                  itemBuilder: (context, index) {
                    final item = _items[index];
                    return _PantryItemCard(
                      item: item,
                      onEdit: () => _openForm(item: item),
                      onDelete: () => _delete(item),
                    );
                  },
                ),
              ),
            ],
          ),
  );
}

class _EmptyPantry extends StatelessWidget {
  const _EmptyPantry({required this.onAdd});

  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Image.asset(
            'assets/images/panda_logo.png',
            width: 150,
            height: 150,
            fit: BoxFit.contain,
          ),
          const SizedBox(height: 18),
          const Text(
            'Pantry masih kosong.\nBahan makanan yang ditambahkan akan muncul di sini.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 15,
              height: 1.5,
              color: PandaColors.muted,
            ),
          ),
          const SizedBox(height: 25),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 390),
            child: SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: onAdd,
                icon: const Icon(Icons.add, size: 22),
                label: const Text('Tambah Bahan Makanan'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: PandaColors.terracotta,
                  side: const BorderSide(
                    color: PandaColors.terracotta,
                    width: 2.5,
                  ),
                  shape: const StadiumBorder(),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 14,
                  ),
                  textStyle: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class _PantryLoadError extends StatelessWidget {
  const _PantryLoadError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.cloud_off_outlined,
            size: 48,
            color: PandaColors.muted,
          ),
          const SizedBox(height: 12),
          const Text('Pantry belum dapat dimuat.', textAlign: TextAlign.center),
          const SizedBox(height: 8),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(color: PandaColors.muted),
          ),
          const SizedBox(height: 16),
          FilledButton(onPressed: onRetry, child: const Text('Coba lagi')),
        ],
      ),
    ),
  );
}

class _PantryItemCard extends StatelessWidget {
  const _PantryItemCard({
    required this.item,
    required this.onEdit,
    required this.onDelete,
  });

  final Map<String, dynamic> item;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  String _firstValue(List<String> keys, [String fallback = '—']) {
    for (final key in keys) {
      final value = item[key]?.toString().trim();
      if (value != null && value.isNotEmpty && value != 'null') return value;
    }
    return fallback;
  }

  @override
  Widget build(BuildContext context) {
    final quantity = item['quantity']?.toString() ?? '—';
    final unit = item['unit']?.toString() ?? '';
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 10, 14),
      decoration: BoxDecoration(
        color: PandaColors.warmCard,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: PandaColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  _firstValue(['name'], 'Bahan makanan'),
                  style: const TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                    color: PandaColors.ink,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Ubah bahan',
                onPressed: onEdit,
                icon: const Icon(Icons.edit_outlined),
              ),
              IconButton(
                tooltip: 'Hapus bahan',
                onPressed: onDelete,
                icon: const Icon(Icons.delete_outline),
                color: PandaColors.terracotta,
              ),
            ],
          ),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              _ItemTag(_firstValue(['category', 'food_type'])),
              _ItemTag(quantity == '—' ? quantity : '$quantity $unit'),
              _ItemTag(_firstValue(['location', 'storage_location'])),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            'Kedaluwarsa: ${_firstValue(['expires_on', 'expiry_date'])}',
            style: const TextStyle(fontSize: 13, color: PandaColors.muted),
          ),
          Text(
            'Tanggal masuk: ${_firstValue(['stored_on', 'added_on'])}',
            style: const TextStyle(fontSize: 13, color: PandaColors.muted),
          ),
        ],
      ),
    );
  }
}

class _ItemTag extends StatelessWidget {
  const _ItemTag(this.label);

  final String label;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    decoration: BoxDecoration(
      color: PandaColors.sagePale,
      borderRadius: BorderRadius.circular(16),
    ),
    child: Text(
      label,
      style: const TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        color: PandaColors.oliveDark,
      ),
    ),
  );
}
