import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandacrumbs_mobile/main.dart';
import 'package:pandacrumbs_mobile/services/recipe_api.dart';

import 'recipe_screen_test.dart' show RecipeServer;

class _GateApi extends RecipeServer {
  _GateApi({super.signedIn, this.restoration});

  final Future<void>? restoration;
  String? registeredUsername;

  @override
  Future<void> register(
    String username,
    String password,
    String confirmation,
  ) async {
    if (username == 'taken') {
      throw const ApiException('Username sudah digunakan.');
    }
    registeredUsername = username;
  }

  @override
  Future<void> restoreSession() async {
    await restoration;
    await initialize();
  }

  @override
  Future<void> logout() async {
    session.loggedIn = false;
    username = null;
    notifyListeners();
  }
}

void main() {
  testWidgets(
    'registration validates, reports duplicate and returns to login',
    (tester) async {
      final api = _GateApi(signedIn: false);
      await tester.binding.setSurfaceSize(const Size(412, 915));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(MyApp(api: api));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Daftar akun'));
      await tester.tap(find.text('Daftar akun'));
      await tester.pumpAndSettle();

      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), 'taken');
      await tester.enterText(fields.at(1), 'local-password');
      await tester.enterText(fields.at(2), 'different');
      final submit = find.widgetWithText(FilledButton, 'Daftar');
      await tester.ensureVisible(submit);
      await tester.tap(submit);
      await tester.pumpAndSettle();
      expect(find.text('Kedua kata sandi harus sama.'), findsOneWidget);
      expect(api.registeredUsername, isNull);

      await tester.enterText(fields.at(2), 'local-password');
      await tester.ensureVisible(submit);
      await tester.tap(submit);
      await tester.pumpAndSettle();
      expect(find.text('Username sudah digunakan.'), findsOneWidget);

      await tester.enterText(fields.at(0), 'demo_panda');
      await tester.ensureVisible(submit);
      await tester.tap(submit);
      await tester.pumpAndSettle();
      expect(api.registeredUsername, 'demo_panda');
      expect(
        find.text('Akun berhasil dibuat. Masuk dengan kata sandimu.'),
        findsOneWidget,
      );
      expect(find.text('demo_panda'), findsOneWidget);
      expect(find.byType(CheckpointHome, skipOffstage: false), findsNothing);
    },
  );

  testWidgets('features stay hidden until login and close on logout', (
    tester,
  ) async {
    final api = _GateApi(signedIn: false);
    await tester.pumpWidget(MyApp(api: api));
    await tester.pumpAndSettle();

    final signIn = find.widgetWithText(FilledButton, 'Masuk');
    expect(signIn, findsOneWidget);
    expect(find.byType(CheckpointHome, skipOffstage: false), findsNothing);

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'demo');
    await tester.enterText(fields.at(1), 'demo-password');
    await tester.ensureVisible(signIn);
    await tester.tap(signIn);
    await tester.pumpAndSettle();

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
    await tester.pumpAndSettle();
    expect(find.text('Leftover Recipe'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.person_outline_rounded));
    await tester.pumpAndSettle();
    expect(find.text('Akun PandaCrumbs'), findsOneWidget);
    await tester.tap(find.text('Keluar'));
    await tester.pumpAndSettle();

    expect(signIn, findsOneWidget);
    expect(find.byType(CheckpointHome, skipOffstage: false), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('session restoration finishes before opening features', (
    tester,
  ) async {
    final pending = Completer<void>();
    final api = _GateApi(restoration: pending.future);
    await tester.pumpWidget(MyApp(api: api));
    expect(find.byType(CheckpointHome, skipOffstage: false), findsNothing);
    expect(find.widgetWithText(FilledButton, 'Masuk'), findsNothing);

    pending.complete();
    await tester.pumpAndSettle();
    expect(find.byType(CheckpointHome), findsOneWidget);
  });
}
