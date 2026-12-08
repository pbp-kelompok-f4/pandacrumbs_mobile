import 'package:flutter/material.dart';

import '../services/recipe_api.dart';
import '../widgets/panda_chrome.dart';
import 'account_screen.dart';
import 'waste_audit/audit_data.dart';
import 'waste_audit/audit_forms.dart';
import 'waste_audit/audit_style.dart';

class WasteAuditScreen extends StatefulWidget {
  const WasteAuditScreen({
    super.key,
    required this.api,
    this.active = true,
    this.store,
  });

  final RecipeApi api;
  final bool active;
  final AuditStore? store;

  @override
  State<WasteAuditScreen> createState() => _WasteAuditScreenState();
}

class _WasteAuditScreenState extends State<WasteAuditScreen> {
  final _search = TextEditingController();
  var _filters = const AuditFilters();
  List<WasteRecord>? _records;
  var _history = false;
  var _loadingFailed = false;
  var _loading = false;
  var _writing = false;
  AuditStore get _store => widget.store ?? DjangoAuditStore(widget.api);

  @override
  void initState() {
    super.initState();
    if (widget.active && widget.api.loggedIn) _load();
  }

  @override
  void didUpdateWidget(WasteAuditScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.active &&
        widget.active &&
        widget.api.loggedIn &&
        _records == null) {
      _load();
    }
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (_loading || !widget.active || !widget.api.loggedIn) return;
    setState(() {
      _loading = true;
      _loadingFailed = false;
    });
    try {
      final records = await _store.load();
      if (mounted) {
        setState(() {
          _records = records;
          _loadingFailed = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loadingFailed = true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _write(Future<List<WasteRecord>> Function() change) async {
    if (!mounted || !widget.api.loggedIn || _writing) {
      throw const ApiException('Silakan buka ulang Food Waste Audit.');
    }
    setState(() => _writing = true);
    try {
      final records = await change();
      if (mounted) setState(() => _records = records);
    } finally {
      if (mounted) setState(() => _writing = false);
    }
  }

  Future<void> _openAccount() => Navigator.of(context).push<void>(
    MaterialPageRoute(builder: (_) => AccountScreen(api: widget.api)),
  );

  Future<void> _openForm([WasteRecord? current]) async {
    if (_records == null || _writing) return;
    FocusManager.instance.primaryFocus?.unfocus();
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => AuditRecordForm(
          api: widget.api,
          record: current,
          onSave: (record) => _write(() async {
            final saved = await _store.save(record, id: current?.id);
            return current == null
                ? [saved, ..._records!]
                : [
                    for (final r in _records!)
                      if (r.id == current.id) saved else r,
                  ];
          }),
        ),
      ),
    );
    if (!mounted || saved != true) return;
    setState(() {
      _history = true;
      if (current == null) {
        _search.clear();
        _filters = const AuditFilters();
      }
    });
    showPandaMessage(
      context,
      current == null
          ? 'Catatan berhasil disimpan.'
          : 'Perubahan berhasil disimpan.',
    );
  }

  Future<void> _delete(WasteRecord record) async {
    FocusManager.instance.primaryFocus?.unfocus();
    final confirmed = await showDialog<bool>(
      context: context,
      barrierColor: const Color(0x6825251D),
      builder: (_) => AuditDeleteDialog(record: record),
    );
    if (!mounted || confirmed != true || _writing) return;
    try {
      await _write(() async {
        await _store.delete(record.id);
        return _records!.where((r) => r.id != record.id).toList();
      });
      if (mounted) showPandaMessage(context, 'Catatan ${record.name} dihapus.');
    } catch (error) {
      if (mounted) {
        showPandaMessage(
          context,
          error is ApiException
              ? error.message
              : 'Catatan gagal dihapus. Coba lagi.',
        );
      }
    }
  }

  Future<void> _openFilters() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final result = await showModalBottomSheet<AuditFilters>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      barrierColor: const Color(0x6825251D),
      backgroundColor: AuditStyle.paper,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => AuditFilterSheet(filters: _filters),
    );
    if (mounted && result != null) setState(() => _filters = result);
  }

  void _setHistory(bool enabled) {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _history = enabled);
  }

  @override
  Widget build(BuildContext context) {
    final loggedIn = widget.api.loggedIn;
    final filtered = loggedIn
        ? _records?.where(_filters.includes).toList()
        : null;
    return Column(
      children: [
        SizedBox(
          height: 68 + MediaQuery.paddingOf(context).top,
          child: PandaAppBar(onProfileTap: _openAccount),
        ),
        Expanded(
          child: AuditBackdrop(
            summary: !_history,
            child: !loggedIn
                ? Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(16),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 440),
                        child: _AuditEmpty(
                          title: 'Masuk untuk membuka Food Waste Audit',
                          subtitle: 'Riwayat dan ringkasan tersimpan di akun PandaCrumbs kamu.',
                          button: 'Masuk',
                          onTap: _openAccount,
                        ),
                      ),
                    ),
                  )
                : filtered == null
                ? _loadingView()
                : _content(filtered),
          ),
        ),
        if (filtered != null)
          AuditActionBar(
            child: AuditPill(
              '+ Tambah catatan',
              key: const ValueKey('audit-add'),
              colors: AuditStyle.addButton,
              ink: AuditStyle.orangeInk,
              border: AuditStyle.coral,
              borderWidth: 2,
              fontSize: 14,
              minimumHeight: 48,
              shadow: true,
              onTap: _writing ? null : _openForm,
            ),
          ),
      ],
    );
  }

  Widget _loadingView() => Center(
    child: _loadingFailed
        ? Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Catatan gagal dimuat.'),
              TextButton(onPressed: _load, child: const Text('Coba lagi')),
            ],
          )
        : const CircularProgressIndicator(color: AuditStyle.olive),
  );

  Widget _content(List<WasteRecord> filtered) => SingleChildScrollView(
    key: PageStorageKey(_history ? 'audit-history' : 'audit-summary'),
    padding: const EdgeInsets.fromLTRB(16, 16, 16, 18),
    keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
    child: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 588),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Food Waste Audit', style: AuditStyle.heading(31)),
            const SizedBox(height: 6),
            Text(
              'Lihat apa yang terbuang dan perkiraan kerugiannya.',
              style: AuditStyle.text(13, color: AuditStyle.muted),
            ),
            const SizedBox(height: 15),
            _AuditTabs(history: _history, onChanged: _setHistory),
            const SizedBox(height: 12),
            if (_history)
              ..._historyContent(filtered)
            else
              ..._summaryContent(filtered),
          ],
        ),
      ),
    ),
  );

  List<Widget> _summaryContent(List<WasteRecord> records) {
    final summary = AuditSummary(records);
    return [
      Row(
        children: [
          Expanded(
            child: Text(
              _filters.count == 0
                  ? 'Semua catatan'
                  : _filters.reason ?? 'Periode dipilih',
              style: AuditStyle.text(14, color: AuditStyle.forest, bold: true),
            ),
          ),
          _filterButton(),
        ],
      ),
      const SizedBox(height: 4),
      _AuditSummaryPanel(summary: summary),
    ];
  }

  List<Widget> _historyContent(List<WasteRecord> filtered) {
    final matches = filtered.where((r) => r.matchesName(_search.text)).toList()
      ..sort((a, b) {
        final byDate = b.date.compareTo(a.date);
        return byDate == 0 ? b.id.compareTo(a.id) : byDate;
      });
    final hasQuery = _search.text.trim().isNotEmpty;
    final noRecords = _records!.isEmpty;
    return [
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: TextField(
              controller: _search,
              key: const ValueKey('audit-search'),
              onChanged: (_) => setState(() {}),
              textInputAction: TextInputAction.search,
              style: AuditStyle.text(
                13,
                color: AuditStyle.forest,
                bold: hasQuery,
              ),
              decoration: auditInput(
                hint: 'Cari makanan terbuang',
                suffix: hasQuery
                    ? IconButton(
                        tooltip: 'Hapus pencarian',
                        icon: const Icon(Icons.close, size: 17),
                        onPressed: () => setState(_search.clear),
                      )
                    : null,
              ),
            ),
          ),
          const SizedBox(width: 10),
          _filterButton(),
        ],
      ),
      if (_filters.count > 0) ...[
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerLeft,
          child: Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              if (_filters.reason != null)
                _filterChip(
                  _filters.reason!,
                  AuditFilters(from: _filters.from, to: _filters.to),
                ),
              if (_filters.from != null || _filters.to != null)
                _filterChip(
                  'Periode dipilih',
                  AuditFilters(reason: _filters.reason),
                ),
            ],
          ),
        ),
      ],
      const SizedBox(height: 10),
      Text(
        '${matches.length} catatan',
        style: AuditStyle.text(13, color: AuditStyle.muted, bold: true),
      ),
      const SizedBox(height: 9),
      if (matches.isEmpty)
        _AuditEmpty(
          title: noRecords ? 'Belum ada catatan' : 'Tidak ada hasil',
          subtitle: noRecords
              ? 'Tambahkan makanan terbuang untuk mulai mencatat.'
              : 'Coba kata kunci atau filter lain.',
          button: noRecords ? 'Tambah catatan' : 'Atur ulang pencarian',
          onTap: noRecords
              ? _openForm
              : () => setState(() {
                  _search.clear();
                  _filters = const AuditFilters();
                }),
        ),
      for (final record in matches)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: _AuditRecordCard(
            key: ValueKey('audit-record-${record.id}'),
            record: record,
            onEdit: _writing ? null : () => _openForm(record),
            onDelete: _writing ? null : () => _delete(record),
          ),
        ),
    ];
  }

  Widget _filterButton() => SizedBox(
    width: 88,
    child: AuditPill(
      _filters.count == 0 ? 'Filter' : '${_filters.count} filter',
      key: const ValueKey('audit-filter'),
      onTap: _openFilters,
      shadow: true,
      border: AuditStyle.greenBorder,
      colors: _filters.count == 0
          ? AuditStyle.greenButton
          : const [Color(0xFFF1F5E4), Color(0xFFD4E4B8)],
    ),
  );

  Widget _filterChip(String label, AuditFilters remaining) => InputChip(
    label: Text(
      label,
      style: AuditStyle.text(12, color: AuditStyle.forest, bold: true),
    ),
    onDeleted: () => setState(() => _filters = remaining),
    deleteIcon: const Icon(Icons.close, size: 14),
    deleteButtonTooltipMessage: 'Hapus filter $label',
    backgroundColor: const Color(0xFFE4EDCF),
    side: const BorderSide(color: AuditStyle.greenBorder),
    shape: const StadiumBorder(),
  );
}

class _AuditTabs extends StatelessWidget {
  const _AuditTabs({required this.history, required this.onChanged});

  final bool history;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: AuditStyle.surface(
      AuditStyle.tray,
      radius: 26,
      border: AuditStyle.line,
    ),
    child: Padding(
      padding: const EdgeInsets.all(4),
      child: Row(
        children: [
          Expanded(child: _tab('Ringkasan', !history, () => onChanged(false))),
          const SizedBox(width: 6),
          Expanded(child: _tab('Riwayat', history, () => onChanged(true))),
        ],
      ),
    ),
  );

  Widget _tab(String label, bool selected, VoidCallback onTap) => AuditPill(
    label,
    onTap: selected ? null : onTap,
    selected: selected,
    minimumHeight: 40,
    colors: selected ? AuditStyle.selectedButton : AuditStyle.inactiveButton,
    ink: selected ? Colors.white : AuditStyle.forest,
    border: selected ? AuditStyle.olive : null,
    shadow: selected,
  );
}

class _AuditSummaryPanel extends StatelessWidget {
  const _AuditSummaryPanel({required this.summary});

  final AuditSummary summary;

  @override
  Widget build(BuildContext context) {
    final reason = summary.reasons.firstOrNull;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _AuditMetric(
          title: 'Perkiraan kerugian',
          value: summary.pricedCount == 0 ? '—' : auditRupiah(summary.loss),
          caption: summary.pricedCount == 0
              ? 'Belum ada nilai kerugian.'
              : 'Nilai diisi pada ${summary.pricedCount} dari ${summary.count} catatan',
          colors: AuditStyle.peach,
          border: const Color(0xFFDBAC90),
          ink: AuditStyle.ink,
          size: 38,
          minHeight: 116,
        ),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, constraints) {
            final children = [
              _AuditMetric(
                title: 'Catatan terbuang',
                value: '${summary.count} catatan',
                caption: 'Jumlah kejadian',
                colors: AuditStyle.sage,
                border: const Color(0xFFACBF8B),
                ink: const Color(0xFF324627),
                size: 23,
              ),
              _AuditMetric(
                title: 'Alasan paling sering',
                value: reason?.key ?? '—',
                caption: reason == null
                    ? 'Belum ada catatan'
                    : 'Tercatat ${reason.value} kali',
                colors: AuditStyle.honey,
                border: const Color(0xFFDAC07E),
                ink: const Color(0xFF594017),
                size: 17,
              ),
            ];
            return constraints.maxWidth < 274
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      children[0],
                      const SizedBox(height: 10),
                      children[1],
                    ],
                  )
                : Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: children[0]),
                      const SizedBox(width: 12),
                      Expanded(child: children[1]),
                    ],
                  );
          },
        ),
        const SizedBox(height: 13),
        _AuditRanking(foods: summary.foods),
      ],
    );
  }
}

class _AuditMetric extends StatelessWidget {
  const _AuditMetric({
    required this.title,
    required this.value,
    required this.caption,
    required this.colors,
    required this.border,
    required this.ink,
    required this.size,
    this.minHeight = 102,
  });

  final String title, value, caption;
  final List<Color> colors;
  final Color border, ink;
  final double size, minHeight;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: AuditStyle.surface(
      colors,
      border: border,
      radius: size > 30 ? 20 : 17,
      shadows: AuditStyle.cardShadows,
    ),
    child: ConstrainedBox(
      constraints: BoxConstraints(minHeight: minHeight),
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: size > 30 ? 16 : 12,
          vertical: 11,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: AuditStyle.text(12, color: ink, bold: true)),
            const SizedBox(height: 6),
            Text(
              value,
              style: AuditStyle.text(
                size,
                color: ink,
                bold: true,
              ).copyWith(height: 1.13),
            ),
            const SizedBox(height: 8),
            Text(caption, style: AuditStyle.text(12, color: ink)),
          ],
        ),
      ),
    ),
  );
}

class _AuditRanking extends StatelessWidget {
  const _AuditRanking({required this.foods});

  final List<MapEntry<String, int>> foods;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(14, 12, 14, 13),
    decoration: AuditStyle.surface(
      AuditStyle.ranking,
      border: const Color(0xFFD9BD83),
      radius: 18,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Paling sering terbuang', style: AuditStyle.heading(20)),
        const SizedBox(height: 4),
        Text(
          foods.isEmpty
              ? 'Belum ada makanan dalam ringkasan ini.'
              : 'Jumlah kejadian per makanan',
          style: AuditStyle.text(12, color: AuditStyle.muted),
        ),
        if (foods.isNotEmpty) const SizedBox(height: 4),
        for (final food in foods)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 7),
            child: Row(
              children: [
                Expanded(
                  flex: 4,
                  child: Text(
                    food.key,
                    overflow: TextOverflow.ellipsis,
                    style: AuditStyle.text(13, bold: true),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 6,
                  child: Semantics(
                    label: '${food.key}, ${food.value} kali',
                    child: Container(
                      height: 7,
                      clipBehavior: Clip.antiAlias,
                      decoration: BoxDecoration(
                        color: const Color(0xFFECDCC1),
                        borderRadius: BorderRadius.circular(5),
                      ),
                      alignment: Alignment.centerLeft,
                      child: FractionallySizedBox(
                        widthFactor: food.value / foods.first.value,
                        heightFactor: 1,
                        child: DecoratedBox(
                          decoration: AuditStyle.surface(AuditStyle.bars),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                SizedBox(
                  width: 46,
                  child: Text(
                    '${food.value} kali',
                    textAlign: TextAlign.end,
                    style: AuditStyle.text(
                      12,
                      color: AuditStyle.muted,
                      bold: true,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    ),
  );
}

class _AuditRecordCard extends StatelessWidget {
  const _AuditRecordCard({
    super.key,
    required this.record,
    required this.onEdit,
    required this.onDelete,
  });

  final WasteRecord record;
  final VoidCallback? onEdit, onDelete;

  @override
  Widget build(BuildContext context) {
    final (end, border, badgeEnd, ink) = switch (record.reason) {
      'Rusak atau basi' => (0xFFE4EDCD, 0xFFBCCBA5, 0xFFCCE3A2, 0xFF354B1D),
      'Kedaluwarsa' => (0xFFF9DFC9, 0xFFE3BEA4, 0xFFFFC9AA, 0xFF743218),
      'Porsi berlebih' => (0xFFF8E8BD, 0xFFE2CC91, 0xFFFFDF79, 0xFF60470D),
      'Terlalu matang' => (0xFFF7E7CE, 0xFFDBC39D, 0xFFF5D8A5, 0xFF6E4B24),
      _ => (0xFFE9ECDF, 0xFFCBD2C0, 0xFFE9ECDF, 0xFF445037),
    };
    return Container(
      padding: const EdgeInsets.fromLTRB(13, 10, 13, 8),
      decoration: AuditStyle.surface(
        [AuditStyle.paper, Color(end)],
        border: Color(border),
        shadows: const [
          BoxShadow(
            color: Color(0x173E5422),
            blurRadius: 5,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  record.name,
                  style: AuditStyle.text(16, bold: true),
                ),
              ),
              const SizedBox(width: 10),
              Text(
                record.loss == null ? '—' : auditRupiah(record.loss!),
                style: AuditStyle.text(
                  15,
                  color: AuditStyle.forest,
                  bold: true,
                ),
              ),
            ],
          ),
          Text(
            '${record.quantity} ${record.unit} · ${auditDate(record.date, short: true)}',
            style: AuditStyle.text(12, color: AuditStyle.muted),
          ),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Container(
                width: 156,
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: AuditStyle.surface([
                  Color(end),
                  Color(badgeEnd),
                ], radius: 7),
                child: Text(
                  record.reason,
                  style: AuditStyle.text(12, color: Color(ink), bold: true),
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: 72,
                    child: AuditPill(
                      'Ubah',
                      onTap: onEdit,
                      minimumHeight: 40,
                      fontSize: 12,
                      border: AuditStyle.greenBorder,
                    ),
                  ),
                  const SizedBox(width: 5),
                  SizedBox(
                    width: 72,
                    child: AuditPill(
                      'Hapus',
                      onTap: onDelete,
                      colors: AuditStyle.deleteButton,
                      minimumHeight: 40,
                      fontSize: 12,
                      ink: AuditStyle.orangeInk,
                      border: const Color(0xFFE5B49C),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _AuditEmpty extends StatelessWidget {
  const _AuditEmpty({
    required this.title,
    required this.subtitle,
    required this.button,
    required this.onTap,
  });

  final String title, subtitle, button;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(top: 10),
    padding: const EdgeInsets.all(20),
    decoration: AuditStyle.surface(
      AuditStyle.inactiveButton,
      border: AuditStyle.line,
      radius: 18,
    ),
    child: Column(
      children: [
        Text(title, textAlign: TextAlign.center, style: AuditStyle.heading(24)),
        const SizedBox(height: 10),
        Text(
          subtitle,
          textAlign: TextAlign.center,
          style: AuditStyle.text(14, color: AuditStyle.muted),
        ),
        const SizedBox(height: 16),
        AuditPill(button, onTap: onTap, border: AuditStyle.greenBorder),
      ],
    ),
  );
}
