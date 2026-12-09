import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:pbp_django_auth/pbp_django_auth.dart';
import 'package:provider/provider.dart';

import '../main.dart';
import '../models/community_offer.dart';
import '../theme/panda_theme.dart';
import '../widgets/panda_chrome.dart';

class CommunityScreen extends StatefulWidget {
  const CommunityScreen({super.key});

  @override
  State<CommunityScreen> createState() => _CommunityScreenState();
}

class _CommunityScreenState extends State<CommunityScreen> {
  List<CommunityOffer> _offers = [];
  bool _loading = true;
  String? _errorMessage;
  String _selectedFilter = 'Semua';
  bool _showForm = false;
  CommunityOffer? _editingOffer;

  static const _filters = <String>[
    'Semua',
    'Tersedia',
    'Diklaim / Selesai',
    'Penawaran Saya',
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _loadOffers();
    });
  }

  Future<void> _loadOffers() async {
    final request = context.read<CookieRequest>();
    setState(() {
      _loading = true;
      _errorMessage = null;
    });

    try {
      final items = await CommunityApiService.fetchOffers(request);
      if (!mounted) return;
      setState(() {
        _offers = items;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.toString().replaceFirst('Exception: ', '');
        _loading = false;
      });
    }
  }

  List<CommunityOffer> get _filteredOffers {
    switch (_selectedFilter) {
      case 'Tersedia':
        return _offers.where((o) => o.isAvailable).toList();
      case 'Diklaim / Selesai':
        return _offers.where((o) => !o.isAvailable).toList();
      case 'Penawaran Saya':
        return _offers.where((o) => o.isOwner).toList();
      default:
        return _offers;
    }
  }

  Future<void> _handleOpenCreateForm() async {
    final request = context.read<CookieRequest>();
    if (!request.loggedIn) {
      final loggedIn = await showPandaAccountSheet(context);
      if (!loggedIn || !mounted) return;
      await _loadOffers();
    }
    setState(() {
      _editingOffer = null;
      _showForm = true;
    });
  }

  void _handleOpenEditForm(CommunityOffer offer) {
    setState(() {
      _editingOffer = offer;
      _showForm = true;
    });
  }

  Future<void> _handleDeleteOffer(CommunityOffer offer) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Hapus penawaran'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${offer.title} · sisa ${offer.remainingPortions}/${offer.portions} porsi',
            ),
            const SizedBox(height: 6),
            const Text(
              'Penawaran yang dihapus tidak dapat dikembalikan lagi.',
              style: TextStyle(color: PandaColors.muted, fontSize: 13),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Hapus penawaran'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;
    final request = context.read<CookieRequest>();
    try {
      await CommunityApiService.deleteOffer(request, offer.id);
      if (!mounted) return;
      showPandaMessage(context, 'Penawaran berhasil dihapus.');
      await _loadOffers();
    } catch (e) {
      if (!mounted) return;
      showPandaMessage(context, e.toString().replaceFirst('Exception: ', ''));
    }
  }

  void _openOfferDetail(CommunityOffer offer) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: PandaColors.paper,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => _OfferDetailSheet(
        offer: offer,
        onActionSuccess: () async {
          Navigator.pop(sheetContext);
          await _loadOffers();
        },
      ),
    );
  }

  List<Widget> _offerSectionSlivers(List<CommunityOffer> items) {
    final slivers = <Widget>[];
    for (final group in _OfferStatusGroup.values) {
      final groupItems = items
          .where((item) => _offerStatusGroup(item) == group)
          .toList();
      if (groupItems.isEmpty) continue;

      slivers.add(
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 8),
            child: _StatusGroupHeader(
              group: group,
              count: groupItems.length,
            ),
          ),
        ),
      );

      final byCategory = <String, List<CommunityOffer>>{};
      for (final item in groupItems) {
        final cat = item.category.trim().isEmpty ? 'Lainnya' : item.category;
        byCategory.putIfAbsent(cat, () => []).add(item);
      }
      final categories = byCategory.keys.toList()..sort();

      for (final category in categories) {
        final categoryItems = byCategory[category]!
          ..sort((a, b) => a.pickupDeadline.compareTo(b.pickupDeadline));

        slivers.add(
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(22, 8, 16, 8),
              child: _CategoryGroupHeader(
                category: category,
                count: categoryItems.length,
              ),
            ),
          ),
        );

        slivers.add(
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            sliver: SliverList.separated(
              itemCount: categoryItems.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                final offer = categoryItems[index];
                return _CommunityOfferCard(
                  offer: offer,
                  onTap: () => _openOfferDetail(offer),
                  onEdit: offer.isOwner
                      ? () => _handleOpenEditForm(offer)
                      : null,
                  onDelete: offer.isOwner
                      ? () => _handleDeleteOffer(offer)
                      : null,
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
  Widget build(BuildContext context) {
    final request = context.watch<CookieRequest>();

    if (_showForm) {
      return Scaffold(
        backgroundColor: Colors.transparent,
        body: SingleChildScrollView(
          padding: const EdgeInsets.only(bottom: 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
                child: InkWell(
                  onTap: () => setState(() {
                    _showForm = false;
                    _editingOffer = null;
                  }),
                  borderRadius: BorderRadius.circular(12),
                  child: const Padding(
                    padding: EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.arrow_back_rounded,
                          color: PandaColors.oliveDark,
                          size: 19,
                        ),
                        SizedBox(width: 8),
                        Text(
                          'Kembali ke daftar penawaran',
                          style: TextStyle(
                            color: PandaColors.oliveDark,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              _CommunityOfferForm(
                initialOffer: _editingOffer,
                onCancel: () => setState(() {
                  _showForm = false;
                  _editingOffer = null;
                }),
                onSaved: () async {
                  setState(() {
                    _showForm = false;
                    _editingOffer = null;
                  });
                  await _loadOffers();
                },
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: _offers.isEmpty || _loading || _errorMessage != null
          ? null
          : FloatingActionButton(
              tooltip: 'Buat penawaran makanan',
              onPressed: _handleOpenCreateForm,
              backgroundColor: PandaColors.terracotta,
              foregroundColor: Colors.white,
              child: const Icon(Icons.add, size: 30),
            ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _errorMessage != null
          ? _CommunityLoadError(
              message: _errorMessage!,
              onRetry: _loadOffers,
            )
          : _offers.isEmpty
          ? _EmptyCommunity(onAdd: _handleOpenCreateForm)
          : RefreshIndicator(
              color: PandaColors.terracotta,
              onRefresh: _loadOffers,
              child: CustomScrollView(
                slivers: [
                  const SliverToBoxAdapter(
                    child: PandaPageHeading(
                      title: 'Community Sharing',
                      bottomSpacing: 8,
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: _CommunityFilterBar(
                      filters: _filters,
                      selectedFilter: _selectedFilter,
                      loggedIn: request.loggedIn,
                      username: request.jsonData['username']?.toString(),
                      onChanged: (filter) =>
                          setState(() => _selectedFilter = filter),
                      onLoginTap: () async {
                        final ok = await showPandaAccountSheet(context);
                        if (ok && mounted) await _loadOffers();
                      },
                    ),
                  ),
                  if (_filteredOffers.isEmpty)
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: _NoFilterResults(
                        filter: _selectedFilter,
                        onReset: () =>
                            setState(() => _selectedFilter = 'Semua'),
                      ),
                    )
                  else
                    ..._offerSectionSlivers(_filteredOffers),
                ],
              ),
            ),
    );
  }
}

enum _OfferStatusGroup { available, closed }

_OfferStatusGroup _offerStatusGroup(CommunityOffer offer) {
  return offer.isAvailable
      ? _OfferStatusGroup.available
      : _OfferStatusGroup.closed;
}

extension on _OfferStatusGroup {
  String get label => switch (this) {
    _OfferStatusGroup.available => 'Siap diambil',
    _OfferStatusGroup.closed => 'Habis / selesai',
  };

  String get description => switch (this) {
    _OfferStatusGroup.available =>
      'Makanan layak konsumsi yang masih bisa diklaim',
    _OfferStatusGroup.closed =>
      'Porsi sudah habis diklaim atau melewati batas waktu',
  };

  Color get color => switch (this) {
    _OfferStatusGroup.available => PandaColors.oliveDark,
    _OfferStatusGroup.closed => PandaColors.muted,
  };

  Color get background => switch (this) {
    _OfferStatusGroup.available => PandaColors.sagePale,
    _OfferStatusGroup.closed => const Color(0xFFF0EEE9),
  };

  IconData get icon => switch (this) {
    _OfferStatusGroup.available => Icons.check_circle_outline_rounded,
    _OfferStatusGroup.closed => Icons.history_toggle_off_rounded,
  };
}

class _CommunityFilterBar extends StatelessWidget {
  const _CommunityFilterBar({
    required this.filters,
    required this.selectedFilter,
    required this.loggedIn,
    required this.username,
    required this.onChanged,
    required this.onLoginTap,
  });

  final List<String> filters;
  final String selectedFilter;
  final bool loggedIn;
  final String? username;
  final ValueChanged<String> onChanged;
  final VoidCallback onLoginTap;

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
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Filter penawaran',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              if (!loggedIn)
                InkWell(
                  onTap: onLoginTap,
                  borderRadius: BorderRadius.circular(14),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: PandaColors.sagePale,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Text(
                      'Masuk akun',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: PandaColors.oliveDark,
                      ),
                    ),
                  ),
                )
              else
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: PandaColors.sagePale,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(
                    '@${username ?? 'aktif'}',
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: PandaColors.oliveDark,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              for (final filter in filters)
                ChoiceChip(
                  label: Text(filter),
                  selected: selectedFilter == filter,
                  onSelected: (_) => onChanged(filter),
                ),
            ],
          ),
        ],
      ),
    ),
  );
}

class _StatusGroupHeader extends StatelessWidget {
  const _StatusGroupHeader({required this.group, required this.count});

  final _OfferStatusGroup group;
  final int count;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    decoration: BoxDecoration(
      color: group.background,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: group.color.withValues(alpha: 0.22)),
    ),
    child: Row(
      children: [
        Icon(group.icon, color: group.color),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                group.label,
                style: TextStyle(
                  color: group.color,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                group.description,
                style: TextStyle(color: group.color, fontSize: 12),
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
            style: TextStyle(color: group.color, fontWeight: FontWeight.w700),
          ),
        ),
      ],
    ),
  );
}

class _CategoryGroupHeader extends StatelessWidget {
  const _CategoryGroupHeader({required this.category, required this.count});

  final String category;
  final int count;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      const Icon(
        Icons.restaurant_menu_outlined,
        size: 17,
        color: PandaColors.muted,
      ),
      const SizedBox(width: 7),
      Expanded(
        child: Text(
          category,
          style: const TextStyle(
            color: PandaColors.ink,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      Text(
        '$count penawaran',
        style: const TextStyle(color: PandaColors.muted, fontSize: 12),
      ),
    ],
  );
}

class _NoFilterResults extends StatelessWidget {
  const _NoFilterResults({required this.filter, required this.onReset});

  final String filter;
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
          Text('Tidak ada penawaran dalam kategori $filter.'),
          TextButton(
            onPressed: onReset,
            child: const Text('Tampilkan semua penawaran'),
          ),
        ],
      ),
    ),
  );
}

class _EmptyCommunity extends StatelessWidget {
  const _EmptyCommunity({required this.onAdd});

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
            'Belum ada penawaran komunitas.\nMakanan berlebih yang dibagikan akan muncul di sini.',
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
                label: const Text('Buat Penawaran Makanan'),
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

class _CommunityLoadError extends StatelessWidget {
  const _CommunityLoadError({required this.message, required this.onRetry});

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
          const Text(
            'Penawaran komunitas belum dapat dimuat.',
            textAlign: TextAlign.center,
          ),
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

class _CommunityOfferCard extends StatelessWidget {
  const _CommunityOfferCard({
    required this.offer,
    required this.onTap,
    this.onEdit,
    this.onDelete,
  });

  final CommunityOffer offer;
  final VoidCallback onTap;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: PandaColors.warmCard,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: PandaColors.line),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 10, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      offer.title,
                      style: const TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                        color: PandaColors.ink,
                      ),
                    ),
                  ),
                  if (onEdit != null)
                    IconButton(
                      tooltip: 'Ubah penawaran',
                      onPressed: onEdit,
                      icon: const Icon(Icons.edit_outlined),
                    ),
                  if (onDelete != null)
                    IconButton(
                      tooltip: 'Hapus penawaran',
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
                  _ItemTag(offer.displayStatus),
                  _ItemTag(
                    'Sisa ${offer.remainingPortions}/${offer.portions} porsi',
                  ),
                  _ItemTag('@${offer.donorUsername}'),
                  if (offer.hasCoordinates) const _ItemTag('Pin peta'),
                ],
              ),
              const SizedBox(height: 10),
              if (offer.description.isNotEmpty) ...[
                Text(
                  offer.description,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    color: PandaColors.ink,
                  ),
                ),
                const SizedBox(height: 6),
              ],
              Text(
                'Titik jemput: ${offer.pickupLocation}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 13, color: PandaColors.muted),
              ),
              Text(
                'Batas ambil: ${_formatDateTime(offer.pickupDeadline)}',
                style: const TextStyle(fontSize: 13, color: PandaColors.muted),
              ),
              const SizedBox(height: 10),
              Align(
                alignment: Alignment.centerRight,
                child: Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: FilledButton(
                    onPressed: onTap,
                    style: FilledButton.styleFrom(
                      backgroundColor: offer.isAvailable && !offer.isOwner
                          ? PandaColors.terracotta
                          : PandaColors.olive,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      textStyle: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    child: Text(
                      offer.isAvailable && !offer.isOwner
                          ? 'Detail & Klaim'
                          : 'Lihat detail',
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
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

class _OfferDetailSheet extends StatefulWidget {
  const _OfferDetailSheet({
    required this.offer,
    required this.onActionSuccess,
  });

  final CommunityOffer offer;
  final VoidCallback onActionSuccess;

  @override
  State<_OfferDetailSheet> createState() => _OfferDetailSheetState();
}

class _OfferDetailSheetState extends State<_OfferDetailSheet> {
  final _noteController = TextEditingController();
  int _portionsToClaim = 1;
  bool _submittingClaim = false;
  bool _loadingClaims = true;
  List<FoodClaimItem> _claims = [];

  @override
  void initState() {
    super.initState();
    _loadClaims();
  }

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _loadClaims() async {
    final request = context.read<CookieRequest>();
    try {
      final list = await CommunityApiService.fetchClaims(
        request,
        widget.offer.id,
      );
      if (!mounted) return;
      setState(() {
        _claims = list;
        _loadingClaims = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loadingClaims = false);
    }
  }

  Future<void> _submitClaim() async {
    final request = context.read<CookieRequest>();
    if (!request.loggedIn) {
      final loggedIn = await showPandaAccountSheet(context);
      if (!loggedIn || !mounted) return;
    }

    setState(() => _submittingClaim = true);
    try {
      await CommunityApiService.claimOffer(
        request,
        widget.offer.id,
        portions: _portionsToClaim,
        note: _noteController.text.trim(),
      );
      if (!mounted) return;
      showPandaMessage(
        context,
        'Berhasil mengklaim $_portionsToClaim porsi ${widget.offer.title}!',
      );
      widget.onActionSuccess();
    } catch (e) {
      if (!mounted) return;
      showPandaMessage(context, e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) {
        setState(() => _submittingClaim = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final offer = widget.offer;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, 12, 20, 24 + bottomInset),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 42,
                  height: 4,
                  decoration: BoxDecoration(
                    color: PandaColors.line,
                    borderRadius: BorderRadius.circular(5),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Align(
                alignment: Alignment.centerLeft,
                child: _ItemTag(offer.category),
              ),
              const SizedBox(height: 8),
              Text(
                offer.title,
                style: const TextStyle(
                  fontFamily: 'Gloock',
                  fontSize: 26,
                  color: PandaColors.ink,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                offer.description.isEmpty
                    ? 'Makanan layak konsumsi siap dibagikan oleh @${offer.donorUsername}.'
                    : offer.description,
                style: const TextStyle(
                  fontSize: 13.5,
                  height: 1.5,
                  color: PandaColors.muted,
                ),
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: PandaColors.warmCard,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: PandaColors.line),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Pemberi: @${offer.donorUsername}',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: PandaColors.ink,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Tersedia: ${offer.remainingPortions} dari ${offer.portions} porsi',
                      style: const TextStyle(
                        fontSize: 13,
                        color: PandaColors.muted,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Titik jemput: ${offer.pickupLocation}',
                      style: const TextStyle(
                        fontSize: 13,
                        color: PandaColors.muted,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Batas ambil: ${_formatDateTime(offer.pickupDeadline)}',
                      style: const TextStyle(
                        fontSize: 13,
                        color: PandaColors.muted,
                      ),
                    ),
                    if (offer.contactInfo.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        'Kontak: ${offer.contactInfo}',
                        style: const TextStyle(
                          fontSize: 13,
                          color: PandaColors.muted,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (offer.hasCoordinates) ...[
                const SizedBox(height: 14),
                ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: SizedBox(
                    height: 170,
                    child: FlutterMap(
                      options: MapOptions(
                        initialCenter: LatLng(offer.latitude!, offer.longitude!),
                        initialZoom: 15.5,
                      ),
                      children: [
                        TileLayer(
                          urlTemplate:
                              'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                          userAgentPackageName: 'com.pandacrumbs.mobile',
                        ),
                        MarkerLayer(
                          markers: [
                            Marker(
                              point: LatLng(offer.latitude!, offer.longitude!),
                              width: 40,
                              height: 40,
                              alignment: Alignment.topCenter,
                              child: const Icon(
                                Icons.location_pin,
                                color: PandaColors.terracotta,
                                size: 40,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Koordinat pin: ${offer.latitude!.toStringAsFixed(6)}, ${offer.longitude!.toStringAsFixed(6)}',
                  style: const TextStyle(fontSize: 11.5, color: PandaColors.muted),
                ),
              ],
              if (offer.isAvailable && !offer.isOwner) ...[
                const SizedBox(height: 18),
                const Text(
                  'Ajukan Klaim Porsi',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: PandaColors.ink,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    const Text(
                      'Jumlah porsi:',
                      style: TextStyle(fontSize: 13, color: PandaColors.ink),
                    ),
                    const Spacer(),
                    IconButton(
                      onPressed: _portionsToClaim > 1
                          ? () => setState(() => _portionsToClaim--)
                          : null,
                      icon: const Icon(Icons.remove_circle_outline),
                      color: PandaColors.oliveDark,
                    ),
                    Text(
                      '$_portionsToClaim',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    IconButton(
                      onPressed: _portionsToClaim < offer.remainingPortions
                          ? () => setState(() => _portionsToClaim++)
                          : null,
                      icon: const Icon(Icons.add_circle_outline),
                      color: PandaColors.oliveDark,
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _noteController,
                  decoration: const InputDecoration(
                    labelText: 'Catatan untuk pemberi (opsional)',
                    hintText: 'Misal: diambil pukul 19.30',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 14),
                FilledButton(
                  onPressed: _submittingClaim ? null : _submitClaim,
                  style: FilledButton.styleFrom(
                    backgroundColor: PandaColors.terracotta,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  child: Text(
                    _submittingClaim
                        ? 'Memproses klaim...'
                        : 'Klaim $_portionsToClaim Porsi',
                  ),
                ),
              ],
              const SizedBox(height: 18),
              const Text(
                'Riwayat Klaim',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: PandaColors.ink,
                ),
              ),
              const SizedBox(height: 8),
              if (_loadingClaims)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 10),
                  child: Center(
                    child: SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  ),
                )
              else if (_claims.isEmpty)
                const Text(
                  'Belum ada yang mengklaim penawaran ini.',
                  style: TextStyle(fontSize: 13, color: PandaColors.muted),
                )
              else
                Column(
                  children: [
                    for (final claim in _claims)
                      Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: PandaColors.warmCard,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: PandaColors.line),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                '@${claim.claimerUsername}${claim.note.isNotEmpty ? ' · "${claim.note}"' : ''}',
                                style: const TextStyle(fontSize: 12.5),
                              ),
                            ),
                            _ItemTag('${claim.portionsClaimed} porsi'),
                          ],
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
}

class _CommunityOfferForm extends StatefulWidget {
  const _CommunityOfferForm({
    required this.initialOffer,
    required this.onCancel,
    required this.onSaved,
  });

  final CommunityOffer? initialOffer;
  final VoidCallback onCancel;
  final VoidCallback onSaved;

  @override
  State<_CommunityOfferForm> createState() => _CommunityOfferFormState();
}

class _CommunityOfferFormState extends State<_CommunityOfferForm> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleController;
  late final TextEditingController _descriptionController;
  late final TextEditingController _portionsController;
  late final TextEditingController _locationController;
  late final TextEditingController _contactController;
  late String _category;
  late DateTime _deadline;
  LatLng? _pickedPoint;
  bool _saving = false;

  static const _defaultMapCenter = LatLng(-6.3646, 106.8286);

  static const _categories = <String>[
    'Makanan Siap Santap',
    'Bahan Pokok',
    'Roti dan Kue',
    'Buah dan Sayur',
    'Minuman',
    'Lainnya',
  ];

  @override
  void initState() {
    super.initState();
    final initial = widget.initialOffer;
    _titleController = TextEditingController(text: initial?.title ?? '');
    _descriptionController = TextEditingController(
      text: initial?.description ?? '',
    );
    _portionsController = TextEditingController(
      text: (initial?.portions ?? 2).toString(),
    );
    _locationController = TextEditingController(
      text: initial?.pickupLocation ?? '',
    );
    _contactController = TextEditingController(
      text: initial?.contactInfo ?? '',
    );
    _category =
        initial != null && _categories.contains(initial.category)
        ? initial.category
        : _categories.first;
    _deadline =
        initial?.pickupDeadline ?? DateTime.now().add(const Duration(hours: 6));
    if (initial?.latitude != null && initial?.longitude != null) {
      _pickedPoint = LatLng(initial!.latitude!, initial.longitude!);
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _portionsController.dispose();
    _locationController.dispose();
    _contactController.dispose();
    super.dispose();
  }

  Future<void> _pickDeadline() async {
    final pickedDate = await showDatePicker(
      context: context,
      initialDate: _deadline,
      firstDate: DateTime.now().subtract(const Duration(days: 1)),
      lastDate: DateTime.now().add(const Duration(days: 60)),
    );
    if (pickedDate == null || !mounted) return;

    final pickedTime = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_deadline),
    );
    if (!mounted) return;

    setState(() {
      _deadline = DateTime(
        pickedDate.year,
        pickedDate.month,
        pickedDate.day,
        pickedTime?.hour ?? _deadline.hour,
        pickedTime?.minute ?? _deadline.minute,
      );
    });
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final request = context.read<CookieRequest>();
    final portions = int.parse(_portionsController.text.trim());

    final payload = <String, dynamic>{
      'title': _titleController.text.trim(),
      'category': _category,
      'description': _descriptionController.text.trim(),
      'portions': portions,
      'pickup_location': _locationController.text.trim(),
      'contact_info': _contactController.text.trim(),
      'pickup_deadline': _deadline.toUtc().toIso8601String(),
      'latitude': _pickedPoint != null
          ? double.parse(_pickedPoint!.latitude.toStringAsFixed(6))
          : null,
      'longitude': _pickedPoint != null
          ? double.parse(_pickedPoint!.longitude.toStringAsFixed(6))
          : null,
    };

    setState(() => _saving = true);
    try {
      if (widget.initialOffer == null) {
        await CommunityApiService.createOffer(request, payload);
        if (!mounted) return;
        showPandaMessage(context, 'Penawaran makanan berhasil dibagikan!');
      } else {
        await CommunityApiService.updateOffer(
          request,
          widget.initialOffer!.id,
          payload,
        );
        if (!mounted) return;
        showPandaMessage(context, 'Perubahan penawaran berhasil disimpan.');
      }
      widget.onSaved();
    } catch (e) {
      if (!mounted) return;
      showPandaMessage(context, e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: PandaColors.warmCard,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: PandaColors.line),
        ),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                widget.initialOffer == null
                    ? 'Buat Penawaran'
                    : 'Ubah Penawaran',
                style: const TextStyle(
                  fontFamily: 'Gloock',
                  fontSize: 28,
                  height: 1.12,
                  letterSpacing: -.45,
                  color: PandaColors.ink,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Lengkapi detail makanan agar penerima bisa segera mengklaim dan menjemputnya.',
                style: TextStyle(fontSize: 13, color: PandaColors.muted),
              ),
              const SizedBox(height: 18),
              TextFormField(
                controller: _titleController,
                decoration: const InputDecoration(
                  labelText: 'Nama makanan *',
                  hintText: 'Contoh: Nasi Uduk',
                  border: OutlineInputBorder(),
                ),
                validator: (v) => v == null || v.trim().isEmpty
                    ? 'Nama makanan wajib diisi.'
                    : null,
              ),
              const SizedBox(height: 14),
              DropdownButtonFormField<String>(
                initialValue: _category,
                decoration: const InputDecoration(
                  labelText: 'Kategori *',
                  border: OutlineInputBorder(),
                ),
                items: _categories
                    .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                    .toList(),
                onChanged: (v) {
                  if (v != null) setState(() => _category = v);
                },
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _portionsController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Jumlah porsi *',
                  hintText: 'Contoh: 3',
                  border: OutlineInputBorder(),
                ),
                validator: (v) {
                  final numVal = int.tryParse(v?.trim() ?? '');
                  if (numVal == null || numVal <= 0) {
                    return 'Masukkan jumlah porsi minimal 1.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _descriptionController,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Deskripsi kondisi makanan *',
                  hintText: 'Contoh: Baru dimasak sore ini, kemasan rapat',
                  border: OutlineInputBorder(),
                ),
                validator: (v) => v == null || v.trim().isEmpty
                    ? 'Deskripsi kondisi makanan wajib diisi.'
                    : null,
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _locationController,
                decoration: const InputDecoration(
                  labelText: 'Titik pengambilan *',
                  hintText: 'Contoh: Lobi Asrama UI / Stasiun Pondok Cina',
                  border: OutlineInputBorder(),
                ),
                validator: (v) => v == null || v.trim().isEmpty
                    ? 'Titik pengambilan wajib diisi.'
                    : null,
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Pin Lokasi di Peta (opsional)',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: PandaColors.ink,
                      ),
                    ),
                  ),
                  if (_pickedPoint != null)
                    TextButton(
                      onPressed: () => setState(() => _pickedPoint = null),
                      child: const Text('Hapus pin'),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: SizedBox(
                  height: 195,
                  child: FlutterMap(
                    options: MapOptions(
                      initialCenter: _pickedPoint ?? _defaultMapCenter,
                      initialZoom: 15,
                      onTap: (_, point) => setState(() => _pickedPoint = point),
                    ),
                    children: [
                      TileLayer(
                        urlTemplate:
                            'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                        userAgentPackageName: 'com.pandacrumbs.mobile',
                      ),
                      if (_pickedPoint != null)
                        MarkerLayer(
                          markers: [
                            Marker(
                              point: _pickedPoint!,
                              width: 40,
                              height: 40,
                              alignment: Alignment.topCenter,
                              child: const Icon(
                                Icons.location_pin,
                                color: PandaColors.terracotta,
                                size: 40,
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 5),
              Text(
                _pickedPoint != null
                    ? 'Pin terpilih: ${_pickedPoint!.latitude.toStringAsFixed(6)}, ${_pickedPoint!.longitude.toStringAsFixed(6)}'
                    : 'Ketuk area peta untuk memasang titik jemput.',
                style: const TextStyle(fontSize: 12, color: PandaColors.muted),
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _contactController,
                decoration: const InputDecoration(
                  labelText: 'Kontak pemberi *',
                  hintText: 'Contoh: WA 081234567890',
                  border: OutlineInputBorder(),
                ),
                validator: (v) =>
                    v == null || v.trim().isEmpty ? 'Kontak wajib diisi.' : null,
              ),
              const SizedBox(height: 14),
              InkWell(
                onTap: _pickDeadline,
                child: InputDecorator(
                  decoration: const InputDecoration(
                    labelText: 'Batas waktu pengambilan *',
                    border: OutlineInputBorder(),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          _formatDateTime(_deadline),
                          style: const TextStyle(fontSize: 14),
                        ),
                      ),
                      const Icon(Icons.event_available_outlined, size: 20),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  TextButton(
                    onPressed: _saving ? null : widget.onCancel,
                    child: const Text('Batal'),
                  ),
                  const Spacer(),
                  FilledButton(
                    onPressed: _saving ? null : _submit,
                    style: FilledButton.styleFrom(
                      backgroundColor: PandaColors.terracotta,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 12,
                      ),
                    ),
                    child: Text(
                      _saving
                          ? 'Menyimpan...'
                          : (widget.initialOffer == null
                                ? 'Bagikan penawaran'
                                : 'Simpan perubahan'),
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
}

String _formatDateTime(DateTime date) {
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'Mei',
    'Jun',
    'Jul',
    'Agu',
    'Sep',
    'Okt',
    'Nov',
    'Des',
  ];
  final hour = date.hour.toString().padLeft(2, '0');
  final minute = date.minute.toString().padLeft(2, '0');
  return '${date.day} ${months[date.month - 1]} ${date.year}, $hour:$minute';
}