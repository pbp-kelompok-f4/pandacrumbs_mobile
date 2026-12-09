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
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadOffers());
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
        _errorMessage = 'Gagal memuat penawaran komunitas: $e';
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

  int get _availableCount => _offers.where((o) => o.isAvailable).length;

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
        backgroundColor: PandaColors.paper,
        title: const Text(
          'Hapus penawaran?',
          style: TextStyle(fontFamily: 'Gloock', color: PandaColors.ink),
        ),
        content: Text(
          'Penawaran "${offer.title}" akan dihapus secara permanen.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text(
              'Batal',
              style: TextStyle(color: PandaColors.muted),
            ),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: FilledButton.styleFrom(
              backgroundColor: PandaColors.terracotta,
            ),
            child: const Text('Hapus'),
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
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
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

  @override
  Widget build(BuildContext context) {
    return PandaPageBackdrop(
      child: _showForm ? _buildFormView() : _buildFeedView(),
    );
  }

  Widget _buildFeedView() {
    final offers = _filteredOffers;
    final request = context.watch<CookieRequest>();

    return RefreshIndicator(
      color: PandaColors.terracotta,
      onRefresh: _loadOffers,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(bottom: 28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const PandaPageHeading(
              title: 'Community Sharing',
              subtitle:
                  'Bagikan makanan berlebih yang masih layak konsumsi atau klaim porsi dari warga sekitar.',
              bottomSpacing: 14,
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 17),
              child: Row(
                children: [
                  OutlinedButton.icon(
                    onPressed: _handleOpenCreateForm,
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: const Text('Buat penawaran'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: PandaColors.terracottaDark,
                      side: const BorderSide(
                        color: PandaColors.terracotta,
                        width: 1.6,
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 10,
                      ),
                      textStyle: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                      shape: const StadiumBorder(),
                    ),
                  ),
                  const Spacer(),
                  if (!request.loggedIn)
                    TextButton.icon(
                      onPressed: () async {
                        final ok = await showPandaAccountSheet(context);
                        if (ok && mounted) _loadOffers();
                      },
                      icon: const Icon(Icons.login_rounded, size: 16),
                      label: const Text('Masuk'),
                      style: TextButton.styleFrom(
                        foregroundColor: PandaColors.oliveDark,
                      ),
                    )
                  else
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: PandaColors.sagePale,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: const Color(0xFFC4D0B3)),
                      ),
                      child: Text(
                        '@${request.jsonData['username'] ?? 'aktif'}',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: PandaColors.oliveDark,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 17),
              padding: const EdgeInsets.fromLTRB(16, 15, 16, 15),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFFC7D9A6), Color(0xFFEBF1DB)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: const Color(0xFFB4C992)),
              ),
              child: Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.volunteer_activism_outlined,
                      color: PandaColors.olive,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '$_availableCount penawaran siap diambil',
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: PandaColors.ink,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          'Total ${_offers.length} penawaran tercatat di komunitas PandaCrumbs.',
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: PandaColors.oliveDark,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 17),
              child: Row(
                children: [
                  for (final filter in _filters)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(filter),
                        selected: _selectedFilter == filter,
                        onSelected: (_) =>
                            setState(() => _selectedFilter = filter),
                        selectedColor: PandaColors.sage,
                        backgroundColor: Colors.white,
                        labelStyle: TextStyle(
                          fontSize: 11.5,
                          fontWeight: _selectedFilter == filter
                              ? FontWeight.w700
                              : FontWeight.w500,
                          color: PandaColors.ink,
                        ),
                        side: BorderSide(
                          color: _selectedFilter == filter
                              ? PandaColors.olive
                              : const Color(0xFFD5DACB),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            if (_loading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 48),
                child: Center(
                  child: CircularProgressIndicator(
                    color: PandaColors.terracotta,
                  ),
                ),
              )
            else if (_errorMessage != null)
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 17),
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: PandaColors.warmCard,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFE5AE9C)),
                ),
                child: Column(
                  children: [
                    Text(
                      _errorMessage!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: PandaColors.terracottaDark,
                      ),
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: _loadOffers,
                      icon: const Icon(Icons.refresh_rounded, size: 16),
                      label: const Text('Coba lagi'),
                    ),
                  ],
                ),
              )
            else if (offers.isEmpty)
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 17),
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: const Color(0xFFD4DCC8)),
                ),
                child: Column(
                  children: [
                    const Icon(
                      Icons.ramen_dining_outlined,
                      size: 38,
                      color: PandaColors.olive,
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'Belum ada penawaran di kategori ini',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14.5,
                        color: PandaColors.ink,
                      ),
                    ),
                    const SizedBox(height: 5),
                    const Text(
                      'Punya makanan berlebih yang masih layak santap? Yuk bagikan ke komunitas!',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12,
                        height: 1.45,
                        color: PandaColors.muted,
                      ),
                    ),
                    const SizedBox(height: 14),
                    FilledButton.icon(
                      onPressed: _handleOpenCreateForm,
                      icon: const Icon(Icons.add_rounded, size: 17),
                      label: const Text('Buat penawaran pertama'),
                      style: FilledButton.styleFrom(
                        backgroundColor: PandaColors.terracotta,
                        foregroundColor: Colors.white,
                        shape: const StadiumBorder(),
                      ),
                    ),
                  ],
                ),
              )
            else
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 17),
                child: Column(
                  children: [
                    for (final offer in offers)
                      _CommunityOfferCard(
                        offer: offer,
                        onTap: () => _openOfferDetail(offer),
                        onEdit: offer.isOwner
                            ? () => _handleOpenEditForm(offer)
                            : null,
                        onDelete: offer.isOwner
                            ? () => _handleDeleteOffer(offer)
                            : null,
                      ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildFormView() {
    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(17, 14, 17, 12),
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
    );
  }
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
    final badgeBg = offer.isAvailable
        ? const Color(0xFFDCE8C8)
        : const Color(0xFFEACBD0);
    final badgeFg = offer.isAvailable
        ? PandaColors.oliveDark
        : const Color(0xFF6B323D);

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFD4DCC8)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x14493726),
            blurRadius: 6,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 15, 16, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: PandaColors.sagePale,
                      borderRadius: BorderRadius.circular(7),
                    ),
                    child: Text(
                      offer.category.toUpperCase(),
                      style: const TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.4,
                        color: PandaColors.oliveDark,
                      ),
                    ),
                  ),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: badgeBg,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      offer.displayStatus,
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: badgeFg,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                offer.title,
                style: const TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: PandaColors.ink,
                ),
              ),
              if (offer.description.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  offer.description,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12.5,
                    height: 1.4,
                    color: PandaColors.muted,
                  ),
                ),
              ],
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 11),
                child: Divider(height: 1, color: Color(0xFFE3E7DC)),
              ),
              _InfoLine(
                icon: Icons.restaurant_outlined,
                text:
                    'Sisa ${offer.remainingPortions} dari ${offer.portions} porsi',
              ),
              const SizedBox(height: 6),
              _InfoLine(
                icon: Icons.location_on_outlined,
                text: offer.hasCoordinates
                    ? '${offer.pickupLocation} (Pin peta tersedia)'
                    : offer.pickupLocation,
              ),
              const SizedBox(height: 6),
              _InfoLine(
                icon: Icons.schedule_rounded,
                text: 'Ambil sebelum ${_formatDateTime(offer.pickupDeadline)}',
              ),
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 11),
                child: Divider(height: 1, color: Color(0xFFE3E7DC)),
              ),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Oleh @${offer.donorUsername}',
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: PandaColors.oliveDark,
                      ),
                    ),
                  ),
                  if (onEdit != null) ...[
                    OutlinedButton.icon(
                      onPressed: onEdit,
                      icon: const Icon(Icons.edit_outlined, size: 13),
                      label: const Text('Ubah'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: PandaColors.oliveDark,
                        side: const BorderSide(color: Color(0xFF9AA78A)),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        textStyle: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                  ],
                  if (onDelete != null) ...[
                    OutlinedButton.icon(
                      onPressed: onDelete,
                      icon: const Icon(Icons.delete_outline_rounded, size: 13),
                      label: const Text('Hapus'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: PandaColors.terracottaDark,
                        side: const BorderSide(color: Color(0xFFE5AE9C)),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        textStyle: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                  ],
                  FilledButton(
                    onPressed: onTap,
                    style: FilledButton.styleFrom(
                      backgroundColor: offer.isAvailable && !offer.isOwner
                          ? PandaColors.terracotta
                          : PandaColors.olive,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 13,
                        vertical: 7,
                      ),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      textStyle: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    child: Text(
                      offer.isAvailable && !offer.isOwner
                          ? 'Detail & Klaim'
                          : 'Lihat detail',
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

class _InfoLine extends StatelessWidget {
  const _InfoLine({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 15, color: PandaColors.olive),
        const SizedBox(width: 7),
        Expanded(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 12, color: PandaColors.ink),
          ),
        ),
      ],
    );
  }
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
        padding: EdgeInsets.fromLTRB(22, 12, 22, 24 + bottomInset),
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
                    color: const Color(0xFFD9D5CA),
                    borderRadius: BorderRadius.circular(5),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                offer.category.toUpperCase(),
                style: const TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  color: PandaColors.olive,
                ),
              ),
              const SizedBox(height: 4),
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
                  color: PandaColors.sagePale,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFC4D0B3)),
                ),
                child: Column(
                  children: [
                    _InfoLine(
                      icon: Icons.person_outline_rounded,
                      text: 'Pemberi: @${offer.donorUsername}',
                    ),
                    const SizedBox(height: 8),
                    _InfoLine(
                      icon: Icons.restaurant_outlined,
                      text:
                          'Tersedia ${offer.remainingPortions} dari ${offer.portions} porsi',
                    ),
                    const SizedBox(height: 8),
                    _InfoLine(
                      icon: Icons.location_on_outlined,
                      text: 'Titik jemput: ${offer.pickupLocation}',
                    ),
                    const SizedBox(height: 8),
                    _InfoLine(
                      icon: Icons.schedule_rounded,
                      text:
                          'Batas ambil: ${_formatDateTime(offer.pickupDeadline)}',
                    ),
                    if (offer.contactInfo.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      _InfoLine(
                        icon: Icons.chat_bubble_outline_rounded,
                        text: 'Kontak: ${offer.contactInfo}',
                      ),
                    ],
                  ],
                ),
              ),
              if (offer.hasCoordinates) ...[
                const SizedBox(height: 14),
                ClipRRect(
                  borderRadius: BorderRadius.circular(14),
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
                  style: const TextStyle(fontSize: 11, color: PandaColors.muted),
                ),
              ],
              if (offer.isAvailable && !offer.isOwner) ...[
                const SizedBox(height: 18),
                const Text(
                  'Ajukan Klaim Porsi',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: PandaColors.oliveDark,
                  ),
                ),
                const SizedBox(height: 10),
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
                  decoration: InputDecoration(
                    hintText: 'Catatan untuk pemberi (misal: jam ambil)',
                    filled: true,
                    fillColor: Colors.white,
                    isDense: true,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(11),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                FilledButton.icon(
                  onPressed: _submittingClaim ? null : _submitClaim,
                  icon: const Icon(Icons.check_circle_outline_rounded, size: 18),
                  label: Text(
                    _submittingClaim
                        ? 'Memproses klaim...'
                        : 'Klaim $_portionsToClaim Porsi Sekarang',
                  ),
                  style: FilledButton.styleFrom(
                    backgroundColor: PandaColors.terracotta,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: const StadiumBorder(),
                  ),
                ),
              ],
              const SizedBox(height: 18),
              const Text(
                'Riwayat Klaim',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: PandaColors.oliveDark,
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
                  style: TextStyle(fontSize: 12, color: PandaColors.muted),
                )
              else
                Column(
                  children: [
                    for (final claim in _claims)
                      Container(
                        margin: const EdgeInsets.only(bottom: 6),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 9,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: const Color(0xFFDCE2D2)),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                '@${claim.claimerUsername}${claim.note.isNotEmpty ? ' · "${claim.note}"' : ''}',
                                style: const TextStyle(fontSize: 12),
                              ),
                            ),
                            Text(
                              '${claim.portionsClaimed} porsi',
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: PandaColors.oliveDark,
                              ),
                            ),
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
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 17),
      padding: const EdgeInsets.fromLTRB(19, 22, 19, 20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(21),
        border: Border.all(color: const Color(0xFFD1D3C5)),
      ),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              widget.initialOffer == null
                  ? 'Buat Penawaran Makanan'
                  : 'Ubah Penawaran Makanan',
              style: const TextStyle(
                fontFamily: 'Gloock',
                fontSize: 28,
                height: 1.15,
                color: PandaColors.ink,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Lengkapi detail makanan agar penerima bisa segera mengklaim dan menjemputnya.',
              style: TextStyle(fontSize: 12.5, color: PandaColors.muted),
            ),
            const SizedBox(height: 18),
            TextFormField(
              controller: _titleController,
              decoration: _formDecoration('Nama makanan *', 'Contoh: Nasi Uduk'),
              validator: (v) => v == null || v.trim().isEmpty
                  ? 'Nama makanan wajib diisi.'
                  : null,
            ),
            const SizedBox(height: 14),
            DropdownButtonFormField<String>(
              initialValue: _category,
              decoration: _formDecoration('Kategori *', null),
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
              decoration: _formDecoration('Jumlah porsi *', 'Contoh: 3'),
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
              decoration: _formDecoration(
                'Deskripsi kondisi makanan *',
                'Contoh: Baru dimasak sore ini, kemasan tertutup rapat',
              ),
              validator: (v) => v == null || v.trim().isEmpty
                  ? 'Deskripsi kondisi makanan wajib diisi.'
                  : null,
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _locationController,
              decoration: _formDecoration(
                'Titik pengambilan *',
                'Contoh: Lobi Asrama UI / Stasiun Pondok Cina',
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
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: PandaColors.oliveDark,
                    ),
                  ),
                ),
                if (_pickedPoint != null)
                  TextButton(
                    onPressed: () => setState(() => _pickedPoint = null),
                    style: TextButton.styleFrom(
                      foregroundColor: PandaColors.terracottaDark,
                      padding: EdgeInsets.zero,
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      textStyle: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    child: const Text('Hapus pin'),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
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
              style: const TextStyle(fontSize: 11, color: PandaColors.muted),
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _contactController,
              decoration: _formDecoration(
                'Kontak pemberi *',
                'Contoh: WA 081234567890',
              ),
              validator: (v) =>
                  v == null || v.trim().isEmpty ? 'Kontak wajib diisi.' : null,
            ),
            const SizedBox(height: 14),
            InkWell(
              onTap: _pickDeadline,
              borderRadius: BorderRadius.circular(11),
              child: InputDecorator(
                decoration: _formDecoration('Batas waktu pengambilan *', null),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        _formatDateTime(_deadline),
                        style: const TextStyle(fontSize: 13),
                      ),
                    ),
                    const Icon(Icons.event_available_outlined, size: 18),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 22),
            Row(
              children: [
                OutlinedButton(
                  onPressed: _saving ? null : widget.onCancel,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: PandaColors.oliveDark,
                    side: const BorderSide(color: Color(0xFF9AA78A)),
                    shape: const StadiumBorder(),
                  ),
                  child: const Text('Batal'),
                ),
                const Spacer(),
                FilledButton.icon(
                  onPressed: _saving ? null : _submit,
                  icon: const Icon(Icons.check_rounded, size: 17),
                  label: Text(
                    _saving
                        ? 'Menyimpan...'
                        : (widget.initialOffer == null
                              ? 'Bagikan penawaran'
                              : 'Simpan perubahan'),
                  ),
                  style: FilledButton.styleFrom(
                    backgroundColor: PandaColors.terracotta,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 12,
                    ),
                    shape: const StadiumBorder(),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  InputDecoration _formDecoration(String label, String? hint) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      filled: true,
      fillColor: PandaColors.paper,
      isDense: true,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(11)),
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