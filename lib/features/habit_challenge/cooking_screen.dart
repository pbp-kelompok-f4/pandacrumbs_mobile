import 'package:flutter/material.dart';

import 'habit_widgets.dart';

class CookingPreviewButton extends StatelessWidget {
  const CookingPreviewButton({super.key});

  @override
  Widget build(BuildContext context) => PopupMenuButton<bool>(
    tooltip: 'Pilih tampilan pantry',
    onSelected: (filled) => Navigator.of(context).push<void>(
      MaterialPageRoute(builder: (_) => CookingScreen(filled: filled)),
    ),
    itemBuilder: (_) => const [
      PopupMenuItem(value: false, child: Text('Pantry kosong')),
      PopupMenuItem(value: true, child: Text('Pantry berisi bahan')),
    ],
    child: const HabitAction('Sudah memasak? Pilih bahan yang dipakai'),
  );
}

class CookingScreen extends StatelessWidget {
  const CookingScreen({super.key, required this.filled});

  final bool filled;

  InputDecoration field(String hint) => InputDecoration(
    hintText: hint,
    filled: true,
    fillColor: Colors.white,
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: const BorderSide(color: Color(0xFFD8D6D0)),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: const BorderSide(color: Color(0xFFD8D6D0)),
    ),
  );

  @override
  Widget build(BuildContext context) {
    const label = TextStyle(fontSize: 16, fontWeight: FontWeight.bold);
    return Scaffold(
      backgroundColor: habitBackground,
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 0),
              sliver: SliverList.list(
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      style: TextButton.styleFrom(
                        foregroundColor: habitOlive,
                        padding: EdgeInsets.zero,
                      ),
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.arrow_back, size: 16),
                      label: const Text('Kembali ke Habit Challenge'),
                    ),
                  ),
                  const Text(
                    'Sudah memasak? ·\nPakai stok tersisa',
                    style: habitHeading,
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Isi nama masakan dan jumlah bahan pantry yang dipakai. Setelah disimpan, stok pantry otomatis berkurang dan kamu mendapat 10 poin (maksimal sekali per jenis tantangan per hari).',
                    style: TextStyle(color: habitMuted),
                  ),
                  const SizedBox(height: 48),
                  const Text('Nama masakan *', style: label),
                  const SizedBox(height: 6),
                  TextField(decoration: field('Contoh: nasi goreng')),
                  const SizedBox(height: 28),
                  const Text('Bahan dari pantry yang dipakai', style: label),
                  const SizedBox(height: 9),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 20,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFBFAF6),
                      border: Border.all(
                        color: filled ? const Color(0xFFDED9CB) : habitSage,
                      ),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      children: [
                        if (!filled)
                          const Padding(
                            padding: EdgeInsets.only(right: 14),
                            child: Icon(Icons.auto_awesome, color: habitOlive),
                          ),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                filled ? 'ikannn' : 'Pantry kamu masih kosong.',
                                style: label.copyWith(
                                  color: filled ? habitInk : habitOlive,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                filled ? 'Tersedia 1000 pcs' : 'Tambahkan bahan terlebih dahulu sebelum mencatat aktivitas memasak.',
                                style: const TextStyle(color: habitMuted),
                              ),
                            ],
                          ),
                        ),
                        if (filled)
                          SizedBox(
                            width: 78,
                            child: TextFormField(
                              initialValue: '0',
                              keyboardType: TextInputType.number,
                              textAlign: TextAlign.center,
                              decoration: field('0'),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            SliverFillRemaining(
              hasScrollBody: false,
              child: Align(
                alignment: filled
                    ? Alignment.topCenter
                    : Alignment.bottomCenter,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 40, 24, 54),
                  child: Row(
                    children: [
                      Expanded(
                        flex: 7,
                        child: Container(
                          alignment: Alignment.center,
                          height: 50,
                          decoration: BoxDecoration(
                            color: filled ? habitClay : const Color(0xFFD1AF9B),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Text(
                            'Simpan masakan',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        flex: 4,
                        child: TextButton(
                          style: TextButton.styleFrom(
                            backgroundColor: habitSage,
                            foregroundColor: habitInk,
                            minimumSize: const Size(0, 50),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          onPressed: () => Navigator.pop(context),
                          child: const Text('Batal'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
