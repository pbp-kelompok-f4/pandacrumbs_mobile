import 'package:flutter/material.dart';

import '../../screens/account_screen.dart';
import '../../services/recipe_api.dart';
import 'habit_widgets.dart';
import 'personal_plan_screen.dart';
import 'cooking_screen.dart';

class HabitScreen extends StatefulWidget {
  const HabitScreen({super.key, required this.api, required this.onNavigate});
  final RecipeApi api;
  final ValueChanged<int> onNavigate;
  @override
  State<HabitScreen> createState() => _HabitState();
}

class _HabitState extends State<HabitScreen> {
  Future<List<List<HabitRow>>> load() => Future.wait([
    widget.api.history(),
    widget.api.pantryItems(),
    widget.api.plans(),
  ]);
  late Future<List<List<HabitRow>>> data = load();
  void refresh() => setState(() => data = load());
  Future<void> cook(String kind, List<HabitRow> items) async {
    await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) =>
            CookingScreen(api: widget.api, kind: kind, items: items),
      ),
    );
    if (mounted) refresh();
  }

  Future<void> share(List<HabitRow> plans) async {
    final saved = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _ShareDialog(api: widget.api, plans: plans),
    );
    if (saved == true && mounted) refresh();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.api.loggedIn)
      return HabitPage(
        children: [
          const Text('Habit Challenge', style: habitHeading),
          const Text('Masuk untuk melihat tantangan dan stok pantry kamu.'),
          FilledButton(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => AccountScreen(api: widget.api)),
            ),
            child: const Text('Masuk'),
          ),
        ],
      );
    return FutureBuilder<List<List<HabitRow>>>(
      future: data,
      builder: (context, s) {
        if (s.connectionState != ConnectionState.done)
          return const Center(child: CircularProgressIndicator());
        if (s.hasError)
          return HabitPage(
            children: [
              Text('${s.error}'),
              TextButton(onPressed: refresh, child: const Text('Coba lagi')),
            ],
          );
        final history = s.data![0];
        final today = DateUtils.dateOnly(DateTime.now());
        final day = isoDay(today);
        final items = s.data![1]
            .where(
              (v) =>
                  '${v["expires_on"]}'.compareTo(day) >= 0 &&
                  (v['quantity'] as num) > 0,
            )
            .toList();
        final plans = s.data![2];
        final days = {for (final h in history) h['completed_on']};
        final done = {
          for (final h in history)
            if (h['completed_on'] == day) h['kind']: h,
        };
        final total = history
            .where((h) => h['completed_on'].toString().compareTo(day) <= 0)
            .fold<int>(0, (v, h) => v + (h['points'] as int));
        var level = 1;
        while (total >= 25 * level * (level + 1)) {
          level++;
        }
        final earned = total - 25 * level * (level - 1);
        var cursor = days.contains(day)
            ? today
            : today.subtract(const Duration(days: 1));
        var streak = 0;
        while (days.contains(isoDay(cursor))) {
          streak++;
          cursor = cursor.subtract(const Duration(days: 1));
        }
        return HabitPage(
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text('Habit Challenge', style: habitHeading),
                ),
                IconButton(
                  tooltip: 'Muat ulang',
                  onPressed: refresh,
                  icon: const Icon(Icons.refresh),
                ),
                IconButton(
                  tooltip: 'Rencana pribadi',
                  icon: const Icon(Icons.event_note_outlined),
                  onPressed: () async {
                    await Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => PersonalPlanScreen(
                          api: widget.api,
                          history: history,
                        ),
                      ),
                    );
                    if (mounted) refresh();
                  },
                ),
              ],
            ),
            HabitPanel(
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: const BoxDecoration(gradient: habitGradient),
                child: Row(
                  children: [
                    Image.asset('assets/images/pantry_mascot.png', width: 90),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Pao · Level $level', style: habitSection),
                          Text('$total poin total'),
                          LinearProgressIndicator(value: earned / (50 * level)),
                          Text('$earned/${50 * level} pada level ini'),
                          HabitPill('$streak hari streak'),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),
            Row(
              children: [
                const Expanded(child: Text('Tantanganmu', style: habitSection)),
                Text('${done.length}/3 selesai hari ini', style: habitDetail),
              ],
            ),
            for (final e in challengeNames.entries)
              Padding(
                padding: const EdgeInsets.only(top: 14),
                child: HabitPanel(
                  title: e.value,
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(switch (e.key) {
                          'pantry' => 'Temukan menu dari pantry',
                          'leftovers' => 'Beri makanan sisa ide baru',
                          _ => 'Bagi makanan berlebih',
                        }, style: const TextStyle(fontWeight: FontWeight.bold)),
                        Text(
                          e.key == 'share'
                              ? 'Untuk teman · Untuk tetangga'
                              : items.isEmpty
                              ? 'Tambahkan bahan ke pantry untuk mulai.'
                              : items.take(4).map((v) => v['name']).join(' · '),
                          style: habitDetail,
                        ),
                        Text(
                          '+${e.key == "share" ? 15 : 10} poin',
                          style: habitPoints,
                        ),
                        if (done.containsKey(e.key))
                          Text('✓ Selesai hari ini · ${done[e.key]!["food"]}')
                        else if (e.key == 'share')
                          FilledButton(
                            onPressed: () => share(
                              plans
                                  .where(
                                    (p) =>
                                        p['kind'] == 'share' &&
                                        '${p["starts_on"]}'.compareTo(day) <=
                                            0 &&
                                        '${p["ends_on"]}'.compareTo(day) >= 0,
                                  )
                                  .toList(),
                            ),
                            child: const Text('Catat makanan yang dibagikan'),
                          )
                        else ...[
                          TextButton(
                            onPressed: () =>
                                widget.onNavigate(items.isEmpty ? 0 : 1),
                            child: Text(
                              items.isEmpty ? 'Lihat pantry' : 'Lihat resep',
                            ),
                          ),
                          FilledButton(
                            onPressed: () => cook(e.key, items),
                            child: const Text(
                              'Sudah memasak? Pilih bahan yang dipakai',
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _ShareDialog extends StatefulWidget {
  const _ShareDialog({required this.api, required this.plans});
  final RecipeApi api;
  final List<HabitRow> plans;
  @override
  State<_ShareDialog> createState() => _ShareState();
}

class _ShareState extends State<_ShareDialog> {
  String name = '';
  int? plan;
  bool busy = false;
  String? error;
  Future<void> save() async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await widget.api.shareMeal(name.trim(), plan);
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
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Catat makanan yang dibagikan'),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            maxLength: 120,
            decoration: const InputDecoration(labelText: 'Nama makanan'),
            onChanged: (v) => setState(() => name = v),
          ),
          if (widget.plans.isNotEmpty)
            DropdownButtonFormField<int>(
              decoration: const InputDecoration(
                labelText: 'Rencana (opsional)',
              ),
              items: [
                for (final p in widget.plans)
                  DropdownMenuItem(
                    value: p['id'] as int,
                    child: Text(p['title']),
                  ),
              ],
              onChanged: (v) => plan = v,
            ),
          if (error != null) Text(error!),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: busy ? null : () => Navigator.pop(context),
        child: const Text('Batal'),
      ),
      FilledButton(
        onPressed: busy || name.trim().isEmpty ? null : save,
        child: const Text('Simpan'),
      ),
    ],
  );
}
