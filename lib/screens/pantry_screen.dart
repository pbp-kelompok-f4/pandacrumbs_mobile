import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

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
  String? _categoryFilter;

  List<String> get _categories =>
      {for (final item in _items) _pantryCategory(item)}.toList()..sort();

  List<Map<String, dynamic>> get _filteredItems => _items
      .where(
        (item) =>
            _categoryFilter == null || _pantryCategory(item) == _categoryFilter,
      )
      .toList();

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
        _categoryFilter = null;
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
          if (_categoryFilter != null &&
              !items.any((item) => _pantryCategory(item) == _categoryFilter)) {
            _categoryFilter = null;
          }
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
      PageRouteBuilder<bool>(
        transitionDuration: const Duration(milliseconds: 300),
        reverseTransitionDuration: const Duration(milliseconds: 240),
        pageBuilder: (_, _, _) =>
            PantryItemFormScreen(api: widget.api, item: item),
        transitionsBuilder: (_, animation, _, child) {
          final curved = CurvedAnimation(
            parent: animation,
            curve: Curves.easeOutCubic,
            reverseCurve: Curves.easeInCubic,
          );
          return FadeTransition(
            opacity: curved,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0.06, 0),
                end: Offset.zero,
              ).animate(curved),
              child: child,
            ),
          );
        },
      ),
    );
    if (saved == true && mounted) await _load();
  }

  Future<void> _delete(Map<String, dynamic> item) async {
    final id = int.tryParse(item['id']?.toString() ?? '');
    final rawQuantity = num.tryParse(item['quantity']?.toString() ?? '');
    final available =
        rawQuantity != null &&
            rawQuantity > 0 &&
            rawQuantity.toDouble() == rawQuantity.toInt().toDouble()
        ? rawQuantity.toInt()
        : null;
    if (id == null) {
      showPandaMessage(context, 'ID bahan tidak tersedia.');
      return;
    }
    if (available == null || available <= 0) {
      showPandaMessage(context, 'Jumlah stok bahan tidak valid.');
      return;
    }

    final quantityController = TextEditingController(text: '1');
    final unit = item['unit']?.toString() ?? '';
    final amount = await showDialog<int>(
      context: context,
      builder: (context) {
        String? error;
        return StatefulBuilder(
          builder: (context, setDialogState) {
            final typedAmount = int.tryParse(quantityController.text.trim());
            final removesAll = typedAmount == available;
            return AlertDialog(
              title: const Text('Hapus jumlah stok'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${item['name'] ?? 'Bahan ini'} · tersedia $available $unit',
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Jika jumlah yang dihapus sama dengan stok, bahan akan dihapus seluruhnya.',
                    style: TextStyle(color: PandaColors.muted, fontSize: 13),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: quantityController,
                    autofocus: true,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: InputDecoration(
                      labelText: 'Jumlah yang dihapus ($unit)',
                      border: const OutlineInputBorder(),
                      errorText: error,
                    ),
                    onChanged: (_) => setDialogState(() => error = null),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Batal'),
                ),
                FilledButton(
                  onPressed: () {
                    final entered = int.tryParse(
                      quantityController.text.trim(),
                    );
                    if (entered == null || entered <= 0) {
                      setDialogState(
                        () => error = 'Masukkan jumlah di atas 0.',
                      );
                      return;
                    }
                    if (entered > available) {
                      setDialogState(
                        () => error = 'Jumlah melebihi stok yang tersedia.',
                      );
                      return;
                    }
                    Navigator.pop(context, entered);
                  },
                  child: Text(removesAll ? 'Hapus semua' : 'Hapus jumlah'),
                ),
              ],
            );
          },
        );
      },
    );
    quantityController.dispose();
    if (amount == null || !mounted) return;
    try {
      if (amount == available) {
        await widget.api.deletePantryItem(id);
      } else {
        await widget.api.savePantryItem({
          'name': item['name']?.toString() ?? '',
          'barcode': item['barcode']?.toString() ?? '',
          'image_url':
              (item['image_url'] ?? item['photo_url'] ?? item['image'])
                  ?.toString() ??
              '',
          'category':
              (item['category'] ?? item['food_type'])?.toString() ?? 'Lainnya',
          'quantity': available - amount,
          'unit': unit,
          'location':
              (item['location'] ?? item['storage_location'])?.toString() ??
              'Rak Dapur',
          'expires_on': _dateForForm(item['expires_on'] ?? item['expiry_date']),
          'stored_on': _dateForForm(item['stored_on'] ?? item['added_on']),
        }, id: id);
      }
      if (mounted) {
        await _load();
        if (mounted) {
          showPandaMessage(
            context,
            amount == available
                ? 'Bahan berhasil dihapus.'
                : 'Stok berhasil dikurangi $amount $unit.',
          );
        }
      }
    } catch (e) {
      if (mounted) showPandaMessage(context, e.toString());
    }
  }

  String _dateForForm(dynamic value) {
    final text = value?.toString() ?? '';
    if (text.isNotEmpty && text != 'null') return text.split('T').first;
    final now = DateTime.now();
    return '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
  }

  List<Widget> _itemSectionSlivers(List<Map<String, dynamic>> items) {
    final slivers = <Widget>[];
    for (final urgency in _ExpiryUrgency.values) {
      final urgencyItems = items
          .where((item) => _expiryUrgency(item) == urgency)
          .toList();
      if (urgencyItems.isEmpty) continue;

      slivers.add(
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 8),
            child: _ExpiryGroupHeader(
              urgency: urgency,
              count: urgencyItems.length,
            ),
          ),
        ),
      );

      final byLocation = <String, List<Map<String, dynamic>>>{};
      for (final item in urgencyItems) {
        byLocation.putIfAbsent(_pantryLocation(item), () => []).add(item);
      }
      final locations = byLocation.keys.toList()..sort();
      for (final location in locations) {
        final locationItems = byLocation[location]!
          ..sort((a, b) {
            final aDate = _expiryDate(a);
            final bDate = _expiryDate(b);
            if (aDate == null) return bDate == null ? 0 : 1;
            if (bDate == null) return -1;
            return aDate.compareTo(bDate);
          });
        slivers.add(
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(22, 8, 16, 8),
              child: _LocationGroupHeader(
                location: location,
                count: locationItems.length,
              ),
            ),
          ),
        );
        slivers.add(
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            sliver: SliverList.separated(
              itemCount: locationItems.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                final item = locationItems[index];
                return _PantryItemCard(
                  item: item,
                  onEdit: () => _openForm(item: item),
                  onDelete: () => _delete(item),
                );
              },
            ),
          ),
        );
      }
    }
    slivers.add(const SliverToBoxAdapter(child: SizedBox(height: 84)));
    return slivers;
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.transparent,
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
              SliverToBoxAdapter(
                child: _CategoryFilterBar(
                  categories: _categories,
                  selectedCategory: _categoryFilter,
                  onChanged: (category) =>
                      setState(() => _categoryFilter = category),
                ),
              ),
              if (_filteredItems.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: _NoCategoryResults(
                    category: _categoryFilter!,
                    onReset: () => setState(() => _categoryFilter = null),
                  ),
                )
              else
                ..._itemSectionSlivers(_filteredItems),
            ],
          ),
  );
}

enum _ExpiryUrgency { expired, almostExpired, safe, unknown }

String _pantryCategory(Map<String, dynamic> item) {
  final value = (item['category'] ?? item['food_type'])?.toString().trim();
  return value == null || value.isEmpty || value == 'null' ? 'Lainnya' : value;
}

String _pantryLocation(Map<String, dynamic> item) {
  final value = (item['location'] ?? item['storage_location'])
      ?.toString()
      .trim();
  return value == null || value.isEmpty || value == 'null'
      ? 'Lokasi belum diatur'
      : value;
}

DateTime? _expiryDate(Map<String, dynamic> item) {
  final value = (item['expires_on'] ?? item['expiry_date'])?.toString().trim();
  if (value == null || value.isEmpty || value == 'null') return null;
  final parsed = DateTime.tryParse(value);
  return parsed == null ? null : DateUtils.dateOnly(parsed.toLocal());
}

_ExpiryUrgency _expiryUrgency(Map<String, dynamic> item) {
  final expiry = _expiryDate(item);
  if (expiry == null) return _ExpiryUrgency.unknown;
  final today = DateUtils.dateOnly(DateTime.now());
  if (expiry.isBefore(today)) return _ExpiryUrgency.expired;
  if (expiry.difference(today).inDays <= 3) {
    return _ExpiryUrgency.almostExpired;
  }
  return _ExpiryUrgency.safe;
}

extension on _ExpiryUrgency {
  String get label => switch (this) {
    _ExpiryUrgency.expired => 'Kedaluwarsa',
    _ExpiryUrgency.almostExpired => 'Hampir basi',
    _ExpiryUrgency.safe => 'Aman',
    _ExpiryUrgency.unknown => 'Tanggal tidak tersedia',
  };

  String get description => switch (this) {
    _ExpiryUrgency.expired => 'Sudah melewati tanggal kedaluwarsa',
    _ExpiryUrgency.almostExpired => 'Kedaluwarsa dalam 3 hari atau kurang',
    _ExpiryUrgency.safe => 'Masa simpan masih lebih dari 3 hari',
    _ExpiryUrgency.unknown => 'Periksa tanggal kedaluwarsa bahan ini',
  };

  Color get color => switch (this) {
    _ExpiryUrgency.expired => const Color(0xFF9E3D2F),
    _ExpiryUrgency.almostExpired => const Color(0xFF8B5B13),
    _ExpiryUrgency.safe => PandaColors.oliveDark,
    _ExpiryUrgency.unknown => PandaColors.muted,
  };

  Color get background => switch (this) {
    _ExpiryUrgency.expired => const Color(0xFFFFE7E1),
    _ExpiryUrgency.almostExpired => const Color(0xFFFFF0D2),
    _ExpiryUrgency.safe => PandaColors.sagePale,
    _ExpiryUrgency.unknown => const Color(0xFFF0EEE9),
  };

  IconData get icon => switch (this) {
    _ExpiryUrgency.expired => Icons.error_outline_rounded,
    _ExpiryUrgency.almostExpired => Icons.warning_amber_rounded,
    _ExpiryUrgency.safe => Icons.check_circle_outline_rounded,
    _ExpiryUrgency.unknown => Icons.help_outline_rounded,
  };
}

class _CategoryFilterBar extends StatelessWidget {
  const _CategoryFilterBar({
    required this.categories,
    required this.selectedCategory,
    required this.onChanged,
  });

  final List<String> categories;
  final String? selectedCategory;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 2, 16, 4),
    child: Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: PandaColors.warmCard,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: PandaColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Filter kategori',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              ChoiceChip(
                label: const Text('Semua'),
                selected: selectedCategory == null,
                onSelected: (_) => onChanged(null),
              ),
              for (final category in categories)
                ChoiceChip(
                  label: Text(category),
                  selected: selectedCategory == category,
                  onSelected: (_) => onChanged(category),
                ),
            ],
          ),
        ],
      ),
    ),
  );
}

class _ExpiryGroupHeader extends StatelessWidget {
  const _ExpiryGroupHeader({required this.urgency, required this.count});

  final _ExpiryUrgency urgency;
  final int count;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    decoration: BoxDecoration(
      color: urgency.background,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: urgency.color.withValues(alpha: 0.22)),
    ),
    child: Row(
      children: [
        Icon(urgency.icon, color: urgency.color),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                urgency.label,
                style: TextStyle(
                  color: urgency.color,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                urgency.description,
                style: TextStyle(color: urgency.color, fontSize: 12),
              ),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.7),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Text(
            '$count',
            style: TextStyle(color: urgency.color, fontWeight: FontWeight.w700),
          ),
        ),
      ],
    ),
  );
}

class _LocationGroupHeader extends StatelessWidget {
  const _LocationGroupHeader({required this.location, required this.count});

  final String location;
  final int count;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      const Icon(Icons.kitchen_outlined, size: 17, color: PandaColors.muted),
      const SizedBox(width: 7),
      Expanded(
        child: Text(
          location,
          style: const TextStyle(
            color: PandaColors.ink,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      Text(
        '$count bahan',
        style: const TextStyle(color: PandaColors.muted, fontSize: 12),
      ),
    ],
  );
}

class _NoCategoryResults extends StatelessWidget {
  const _NoCategoryResults({required this.category, required this.onReset});

  final String category;
  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.filter_alt_off_outlined, size: 42),
          const SizedBox(height: 10),
          Text('Tidak ada bahan dalam kategori $category.'),
          TextButton(
            onPressed: onReset,
            child: const Text('Tampilkan semua kategori'),
          ),
        ],
      ),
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
    final imageUrl = _firstValue(['image_url', 'photo_url', 'image'], '');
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
              if (imageUrl.isNotEmpty) ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.network(
                    imageUrl,
                    width: 64,
                    height: 64,
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) => Container(
                      width: 64,
                      height: 64,
                      color: PandaColors.sagePale,
                      alignment: Alignment.center,
                      child: const Icon(
                        Icons.broken_image_outlined,
                        color: PandaColors.muted,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
              ],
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
                tooltip: 'Kurangi atau hapus stok',
                onPressed: onDelete,
                icon: const Icon(Icons.delete_outline),
                color: PandaColors.terracotta,
              ),
            ],
          ),
          if (imageUrl.isNotEmpty) const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              _ItemTag(_firstValue(['category', 'food_type'])),
              _ItemTag(quantity == '—' ? quantity : '$quantity $unit'),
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
