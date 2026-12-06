import 'package:flutter/material.dart';

import 'habit_widgets.dart';

class PersonalPlanScreen extends StatelessWidget {
  const PersonalPlanScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: habitBackground,
      body: HabitPage(
        children: [
          Row(
            children: [
              const Expanded(
                child: Text('Rencana pribadimu', style: habitHeading),
              ),
              IconButton(
                tooltip: 'Kembali ke Habit Challenge',
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.close, color: habitOlive),
              ),
            ],
          ),
          const Align(
            alignment: Alignment.centerLeft,
            child: SizedBox(
              width: 142,
              child: HabitAction('+ Buat rencana', outlined: true),
            ),
          ),
          const SizedBox(height: 18),
          const _PlanCard(),
          const Padding(
            padding: EdgeInsets.fromLTRB(18, 22, 18, 46),
            child: Text(
              'Pilih rencana saat mencatat tantangan harian untuk menambah progresnya.',
              textAlign: TextAlign.center,
              style: habitDetail,
            ),
          ),
          const Row(
            children: [
              Expanded(child: Text('Langkah kecilmu', style: habitSection)),
              Text('Aktivitas terbaru', style: habitDetail),
            ],
          ),
          const SizedBox(height: 10),
          const Divider(color: habitSage),
          const ListTile(
            contentPadding: EdgeInsets.zero,
            leading: CircleAvatar(
              radius: 16,
              backgroundColor: habitSage,
              child: Icon(Icons.check, color: habitOlive, size: 15),
            ),
            title: Text(
              'Pakai stok tersisa',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
            ),
            subtitle: Text('nasisissi · 6 Des 2026', style: habitDetail),
            trailing: Text('+10 poin', style: habitPoints),
          ),
          const Divider(color: habitSage),
        ],
      ),
    );
  }
}

class _PlanCard extends StatelessWidget {
  const _PlanCard();

  @override
  Widget build(BuildContext context) {
    return const HabitPanel(
      title: 'Pakai stok tersisa',
      badge: HabitPill('Aktif', foreground: habitOlive),
      child: Padding(
        padding: EdgeInsets.fromLTRB(15, 16, 15, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'aldnaskdnasl',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            SizedBox(height: 7),
            Text('6 Des 2026 – 24 Des 2026', style: habitDetail),
            SizedBox(height: 7),
            Text('Sayuran · ssssssss', style: habitDetail),
            SizedBox(height: 23),
            LinearProgressIndicator(
              value: 0,
              minHeight: 5,
              backgroundColor: Color(0xFF808080),
              borderRadius: BorderRadius.all(Radius.circular(5)),
            ),
            SizedBox(height: 12),
            Text('0/7 hari aktif', style: habitDetail),
            SizedBox(height: 30),
            Wrap(
              spacing: 18,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                SizedBox(width: 140, child: HabitAction('Ubah rencana')),
                Text(
                  'Hapus',
                  style: TextStyle(
                    color: Color(0xFF9E3827),
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
