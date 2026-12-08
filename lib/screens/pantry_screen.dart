import 'package:flutter/material.dart';

import '../theme/panda_theme.dart';

class PantryScreen extends StatelessWidget {
  const PantryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: PandaColors.paper,
      child: Center(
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
            ],
          ),
        ),
      ),
    );
  }
}
