import 'package:flutter/material.dart';

import '../../services/recipe_api.dart';
import 'habit_widgets.dart';

const challengeNames = {
  'pantry': 'Pakai stok tersisa',
  'leftovers': 'Olah makanan sisa',
  'share': 'Berbagi makanan',
};
String isoDay(DateTime value) => value.toIso8601String().substring(0, 10);

class PersonalPlanScreen extends StatefulWidget {
  const PersonalPlanScreen({super.key, required this.api, this.history});
  final RecipeApi api;
  final List<HabitRow>? history;
  @override
  State<PersonalPlanScreen> createState() => _PlanState();
}

class _PlanState extends State<PersonalPlanScreen> {
  late Future<List<HabitRow>> plans = widget.api.plans();
  late final history = widget.history == null
      ? widget.api.history()
      : Future.value(widget.history!);
  bool deleting = false;
  void refresh() => setState(() => plans = widget.api.plans());
  Future<void> edit([HabitRow? plan]) async {
    if (await Navigator.push<bool>(
              context,
              MaterialPageRoute(
                builder: (_) => _PlanEditor(api: widget.api, plan: plan),
              ),
            ) ==
            true &&
        mounted) {
      refresh();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Rencana pribadi berhasil disimpan.')),
      );
    }
  }

  Future<void> remove(HabitRow plan) async {
    if (await showDialog<bool>(
              context: context,
              builder: (c) => AlertDialog(
                title: Text('Hapus ${plan["title"]}?'),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(c, false),
                    child: const Text('Batal'),
                  ),
                  TextButton(
                    onPressed: () => Navigator.pop(c, true),
                    child: const Text('Hapus'),
                  ),
                ],
              ),
            ) !=
            true ||
        !mounted ||
        deleting)
      return;
    setState(() => deleting = true);
    try {
      await widget.api.deletePlan(plan['id']);
      if (mounted) refresh();
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$e')));
    } finally {
      if (mounted) setState(() => deleting = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Rencana pribadimu', style: habitSection)),
    body: FutureBuilder<List<HabitRow>>(
      future: plans,
      builder: (context, s) => HabitPage(
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: OutlinedButton(
              onPressed: () => edit(),
              child: const Text('+ Buat rencana'),
            ),
          ),
          if (s.connectionState != ConnectionState.done)
            const LinearProgressIndicator()
          else if (s.hasError) ...[
            Text('${s.error}'),
            TextButton(onPressed: refresh, child: const Text('Coba lagi')),
          ] else if (s.data!.isEmpty)
            const Text('Belum ada rencana pribadi.')
          else
            for (final p in s.data!)
              Padding(
                padding: const EdgeInsets.only(top: 14),
                child: HabitPanel(
                  title: p['kind_display'],
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(p['title'], style: habitSection),
                        Text('${p["starts_on"]} – ${p["ends_on"]}'),
                        Text(
                          [p['category_display'], p['food']]
                              .whereType<String>()
                              .where((v) => v.isNotEmpty)
                              .join(' · '),
                        ),
                        const SizedBox(height: 16),
                        LinearProgressIndicator(
                          value: (p['progress_percent'] as num) / 100,
                        ),
                        Text(
                          '${p["completed_days"]}/${p["target_days"]} hari aktif',
                        ),
                        Wrap(
                          children: [
                            TextButton(
                              onPressed: () => edit(p),
                              child: const Text('Ubah rencana'),
                            ),
                            TextButton(
                              onPressed: deleting ? null : () => remove(p),
                              child: const Text('Hapus'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          const SizedBox(height: 32),
          const Text('Langkah kecilmu', style: habitSection),
          FutureBuilder<List<HabitRow>>(
            future: history,
            builder: (context, snapshot) {
              if (snapshot.hasError) return Text('${snapshot.error}');
              if (!snapshot.hasData) return const LinearProgressIndicator();
              return Column(
                children: [
                  if (snapshot.data!.isEmpty)
                    const Text('Belum ada aktivitas.'),
                  for (final h in snapshot.data!)
                    ListTile(
                      title: Text(h['kind_display']),
                      subtitle: Text('${h["food"]} · ${h["completed_on"]}'),
                      trailing: Text(
                        '+${h["points"]} poin',
                        style: habitPoints,
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    ),
  );
}

class _PlanEditor extends StatefulWidget {
  const _PlanEditor({required this.api, this.plan});
  final RecipeApi api;
  final HabitRow? plan;
  @override
  State<_PlanEditor> createState() => _EditorState();
}

class _EditorState extends State<_PlanEditor> {
  late final data = <String, dynamic>{
    'title': '',
    'food': '',
    'kind': 'pantry',
    'category': '',
    'target_days': 7,
    'starts_on': isoDay(DateTime.now()),
    'ends_on': isoDay(DateTime.now().add(const Duration(days: 6))),
    ...?widget.plan,
  };
  bool busy = false;
  String? error;
  Future<void> save() async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await widget.api.savePlan(widget.plan?['id'], {
        for (final k in [
          'title',
          'food',
          'kind',
          'category',
          'target_days',
          'starts_on',
          'ends_on',
        ])
          k: k == 'target_days'
              ? (int.tryParse('${data[k]}') ?? 7)
              : data[k],
      });
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted)
        setState(() {
          busy = false;
          error = '$e';
        });
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(widget.plan == null ? 'Buat rencana' : 'Ubah rencana'),
    ),
    body: HabitPage(
      children: [
        for (final entry in {
          'title': 'Nama rencana',
          'food': 'Bahan sasaran',
          'target_days': 'Target hari aktif',
          'starts_on': 'Tanggal mulai (YYYY-MM-DD)',
          'ends_on': 'Tanggal selesai (YYYY-MM-DD)',
        }.entries)
          TextFormField(
            initialValue: '${data[entry.key]}',
            decoration: InputDecoration(labelText: entry.value),
            onChanged: (v) => data[entry.key] = v.trim(),
          ),
        for (final entry in {
          'kind': challengeNames,
          'category': {
            '': 'Semua kategori',
            'en:dairies': 'Produk susu',
            'en:breads': 'Roti',
            'en:vegetables': 'Sayuran',
            'en:fruits': 'Buah',
            'en:cereals': 'Sereal',
            'en:snacks': 'Camilan',
            'en:beverages': 'Minuman',
          },
        }.entries)
          DropdownButtonFormField<String>(
            initialValue: data[entry.key],
            items: entry.value.entries
                .map(
                  (o) => DropdownMenuItem(value: o.key, child: Text(o.value)),
                )
                .toList(),
            onChanged: (v) => data[entry.key] = v,
          ),
        if (error != null) Text(error!),
        FilledButton(
          onPressed: busy ? null : save,
          child: Text(busy ? 'Menyimpan…' : 'Simpan rencana'),
        ),
      ],
    ),
  );
}
