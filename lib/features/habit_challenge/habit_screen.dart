import 'package:flutter/material.dart';

import 'cooking_screen.dart';
import 'habit_widgets.dart';
import 'personal_plan_screen.dart';

class HabitScreen extends StatelessWidget {
  const HabitScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return HabitPage(
      children: [
        Row(
          children: [
            const Expanded(child: Text('Habit Challenge', style: habitHeading)),
            IconButton(
              tooltip: 'Rencana pribadi',
              icon: const Icon(Icons.event_note_outlined, color: habitOlive),
              onPressed: () => Navigator.of(context).push<void>(
                MaterialPageRoute(builder: (_) => const PersonalPlanScreen()),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        const _PaoCard(),
        const SizedBox(height: 24),
        const Row(
          children: [
            Expanded(child: Text('Tantanganmu', style: habitSection)),
            Text('1/3 selesai hari ini', style: habitDetail),
          ],
        ),
        const SizedBox(height: 10),
        const _ChallengeCard(
          title: 'Pakai stok tersisa',
          subtitle: 'Temukan menu dari pantry',
          detail: 'Tambahkan bahan ke pantry untuk mulai.',
          points: '+10 poin setelah memasak',
          badge: CircleAvatar(
            radius: 13,
            backgroundColor: Colors.white,
            child: Icon(Icons.check, color: habitOlive, size: 15),
          ),
          footer: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _CompletedChallenge(),
              SizedBox(height: 8),
              CookingPreviewButton(),
            ],
          ),
        ),
        const SizedBox(height: 16),
        const _ChallengeCard(
          title: 'Olah makanan sisa',
          subtitle: 'Beri makanan sisa ide baru',
          detail: 'Isi pantry untuk mencari resep.',
          points: '+10 poin setelah memasak',
          footer: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              HabitAction('Lihat resep olahan yang cocok'),
              SizedBox(height: 8),
              HabitAction('Sudah memasak? Pilih bahan yang dipakai'),
            ],
          ),
        ),
        const SizedBox(height: 16),
        const _ChallengeCard(
          title: 'Berbagi makanan',
          subtitle: 'Bagi makanan berlebih',
          tags: Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [HabitPill('Untuk teman'), HabitPill('Untuk tetangga')],
          ),
          detail: 'Posting penawaran makanan di Community untuk mendapat poin otomatis.',
          points: '+15 poin setelah berbagi',
          footer: HabitAction('Catat makanan yang dibagikan'),
        ),
        const SizedBox(height: 18),
        const Text(
          'Mulai lagi setiap hari. Setiap tantangan memberi poin sekali sehari; '
          'selesaikan satu untuk menjaga streak kamu.',
          textAlign: TextAlign.center,
          style: habitDetail,
        ),
      ],
    );
  }
}

class _PaoCard extends StatelessWidget {
  const _PaoCard();

  @override
  Widget build(BuildContext context) {
    return HabitPanel(
      child: Container(
        padding: const EdgeInsets.all(15),
        decoration: const BoxDecoration(gradient: habitGradient),
        child: Row(
          children: [
            Image.asset(
              'assets/images/pantry_mascot.png',
              width: 92,
              height: 96,
              fit: BoxFit.contain,
            ),
            const SizedBox(width: 14),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 12,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text('Pao', style: habitSection),
                      HabitPill('Level 1'),
                    ],
                  ),
                  SizedBox(height: 5),
                  Text(
                    '10 poin total',
                    style: TextStyle(
                      color: habitOlive,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  SizedBox(height: 5),
                  LinearProgressIndicator(
                    value: .2,
                    minHeight: 5,
                    borderRadius: BorderRadius.all(Radius.circular(5)),
                    color: habitOlive,
                    backgroundColor: Color(0xFFA9AA96),
                  ),
                  SizedBox(height: 5),
                  Text('10/50 pada level ini', style: habitDetail),
                  SizedBox(height: 6),
                  _Streak(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Streak extends StatelessWidget {
  const _Streak();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
      ),
      child: const Row(
        children: [
          Icon(Icons.local_fire_department, color: habitClay, size: 18),
          SizedBox(width: 6),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '1 hari streak',
                  style: TextStyle(
                    color: habitClay,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text('Teruskan kebiasaan baikmu!', style: habitDetail),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ChallengeCard extends StatelessWidget {
  const _ChallengeCard({
    required this.title,
    required this.subtitle,
    required this.detail,
    required this.points,
    required this.footer,
    this.tags,
    this.badge,
  });

  final String title;
  final String subtitle;
  final String detail;
  final String points;
  final Widget footer;
  final Widget? tags;
  final Widget? badge;

  @override
  Widget build(BuildContext context) {
    return HabitPanel(
      title: title,
      badge: badge,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(15, 12, 15, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(subtitle, style: const TextStyle(fontWeight: FontWeight.bold)),
            if (tags != null) ...[const SizedBox(height: 6), tags!],
            const SizedBox(height: 6),
            Text(detail, style: habitDetail),
            const SizedBox(height: 6),
            Text(points, style: habitPoints),
            const SizedBox(height: 8),
            footer,
          ],
        ),
      ),
    );
  }
}

class _CompletedChallenge extends StatelessWidget {
  const _CompletedChallenge();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: const Color(0xFFDFE3D4),
        borderRadius: BorderRadius.circular(10),
      ),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('✓ Selesai hari ini · +10 poin', style: habitPoints),
          Text('nasisissi', style: TextStyle(color: habitOlive, fontSize: 11)),
        ],
      ),
    );
  }
}
