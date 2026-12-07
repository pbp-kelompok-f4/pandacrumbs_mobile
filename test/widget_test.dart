import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandacrumbs_mobile/main.dart';

import 'recipe_screen_test.dart' show RecipeServer;

void main() {
  testWidgets('team navigation and profile reach the connected recipe module', (
    tester,
  ) async {
    final api = RecipeServer();
    await tester.pumpWidget(MyApp(api: api));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    for (final label in [
      'Pantry',
      'Recipe',
      'Waste Audit',
      'Community',
      'Habit',
    ]) {
      expect(find.text(label), findsOneWidget);
    }
    await tester.tap(find.text('Recipe'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Leftover Recipe'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.person_outline_rounded));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Akun PandaCrumbs'), findsOneWidget);
    expect(find.text('Keluar'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
