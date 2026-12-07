import 'package:flutter/material.dart';

import '../../services/recipe_api.dart';
import 'habit_widgets.dart';

class CookingScreen extends StatefulWidget {
  const CookingScreen({
    super.key,
    required this.api,
    required this.kind,
    required this.items,
  });
  final RecipeApi api;
  final String kind;
  final List<HabitRow> items;
  @override
  State<CookingScreen> createState() => _CookingState();
}

class _CookingState extends State<CookingScreen> {
  final form = GlobalKey<FormState>();
  String food = '';
  final quantities = <String, String>{};
  bool busy = false;
  String? error;

  Future<void> save() async {
    if (busy || !form.currentState!.validate()) return;
    if (!quantities.values.any((v) => (int.tryParse(v) ?? 0) > 0)) {
      setState(() => error = 'Pilih setidaknya satu bahan yang dipakai.');
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await widget.api.cookMeal(widget.kind, food.trim(), quantities);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted)
        setState(() {
          busy = false;
          error = e.toString();
        });
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: HabitPage(
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            onPressed: busy ? null : () => Navigator.pop(context),
            child: const Text('←  Kembali ke Habit Challenge'),
          ),
        ),
        Text(
          'Sudah memasak? ·\n${widget.kind == "pantry" ? "Pakai stok tersisa" : "Olah makanan sisa"}',
          style: habitHeading,
        ),
        const Text(
          'Isi nama masakan dan jumlah bahan pantry yang dipakai. Setelah disimpan, stok pantry otomatis berkurang dan kamu mendapat 10 poin (maksimal sekali per jenis tantangan per hari).',
        ),
        const SizedBox(height: 40),
        Form(
          key: form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                maxLength: 120,
                enabled: !busy,
                decoration: const InputDecoration(
                  labelText: 'Nama masakan *',
                  hintText: 'Contoh: nasi goreng',
                  border: OutlineInputBorder(),
                ),
                onChanged: (v) => food = v,
                validator: (v) =>
                    (v ?? '').trim().isEmpty ? 'Isi nama masakan.' : null,
              ),
              const SizedBox(height: 18),
              const Text(
                'Bahan dari pantry yang dipakai',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              if (widget.items.isEmpty)
                const Card(
                  child: ListTile(
                    title: Text('Pantry kamu masih kosong.'),
                    subtitle: Text(
                      'Tambahkan bahan terlebih dahulu sebelum mencatat aktivitas memasak.',
                    ),
                  ),
                ),
              for (final item in widget.items)
                Card(
                  child: ListTile(
                    title: Text('${item["name"]}'),
                    subtitle: Text(
                      'Tersedia ${item["quantity"]} ${item["unit"]}',
                    ),
                    trailing: SizedBox(
                      width: 88,
                      child: TextFormField(
                        initialValue: '0',
                        enabled: !busy,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          border: OutlineInputBorder(),
                        ),
                        onChanged: (v) => quantities['qty_${item["id"]}'] =
                            v.isEmpty ? '0' : v,
                        validator: (v) {
                          final n = int.tryParse((v ?? '').isEmpty ? '0' : v!);
                          return n == null ||
                                  n < 0 ||
                                  n > (item['quantity'] as num)
                              ? 'Cek jumlah'
                              : null;
                        },
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        if (error != null)
          Text(
            error!,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        const SizedBox(height: 32),
        Row(
          children: [
            Expanded(
              flex: 2,
              child: FilledButton(
                onPressed: busy || widget.items.isEmpty ? null : save,
                child: Text(busy ? 'Menyimpan…' : 'Simpan masakan'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: TextButton(
                onPressed: busy ? null : () => Navigator.pop(context),
                child: const Text('Batal'),
              ),
            ),
          ],
        ),
      ],
    ),
  );
}
