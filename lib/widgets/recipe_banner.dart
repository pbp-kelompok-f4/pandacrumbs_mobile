import 'package:flutter/material.dart';

import '../models/recipe.dart';
import '../theme/panda_theme.dart';

class RecipeBanner extends StatelessWidget {
  const RecipeBanner({super.key, required this.recipe});

  final Recipe recipe;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      gradient: const LinearGradient(
        colors: [PandaColors.terracotta, Color(0xFFDD8A65), Color(0xFFD5E2C0)],
      ),
      borderRadius: BorderRadius.circular(16),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          recipe.title,
          style: const TextStyle(
            fontFamily: 'Poppins',
            fontSize: 19,
            fontWeight: FontWeight.w600,
            color: PandaColors.ink,
          ),
        ),
        Text(
          'Oleh ${recipe.authorName}',
          style: const TextStyle(color: PandaColors.ink),
        ),
      ],
    ),
  );
}
