import 'package:flutter/material.dart';

import 'screens/community_screen.dart';
import 'screens/profile_screen.dart';
import 'services/recipe_api.dart';
import 'features/habit_challenge/habit_screen.dart';
import 'screens/pantry_screen.dart';
import 'screens/recipe_screen.dart';
import 'screens/waste_audit_screen.dart';
import 'theme/panda_theme.dart';
import 'widgets/panda_chrome.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key, this.api});
  final RecipeApi? api;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'PandaCrumbs',
      debugShowCheckedModeBanner: false,
      theme: buildPandaTheme(),
      home: CheckpointHome(api: api),
    );
  }
}

class CheckpointHome extends StatefulWidget {
  const CheckpointHome({super.key, this.api});
  final RecipeApi? api;

  @override
  State<CheckpointHome> createState() => _CheckpointHomeState();
}

class _CheckpointHomeState extends State<CheckpointHome> {
  int _selectedIndex = 0;
  late final RecipeApi _api;

  @override
  void initState() {
    super.initState();
    _api = widget.api ?? RecipeApi();
    _api.initialize().catchError((Object error) {
      if (mounted) {
        showPandaMessage(
          context,
          'Sesi belum dapat dipulihkan. Silakan masuk kembali.',
        );
      }
    });
  }

  @override
  void dispose() {
    if (widget.api == null) _api.dispose();
    super.dispose();
  }

  void _selectTab(int index) => setState(() => _selectedIndex = index);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: _selectedIndex == 2
          ? null
          : PandaAppBar(
              onProfileTap: () => Navigator.push<void>(
                context,
                MaterialPageRoute(
                  builder: (_) =>
                      ProfileScreen(api: _api, onNavigate: _selectTab),
                ),
              ),
            ),
      body: IndexedStack(
        index: _selectedIndex,
        children: [
          const PantryScreen(),
          RecipeScreen(api: _api),
          WasteAuditScreen(onNavigate: _selectTab),
          const CommunityScreen(),
          if (_selectedIndex == 4)
            ListenableBuilder(
              listenable: _api,
              builder: (_, _) => HabitScreen(
                key: ValueKey((_api.loggedIn, _api.username)),
                api: _api,
                onNavigate: _selectTab,
              ),
            )
          else
            const SizedBox.shrink(),
        ],
      ),
      bottomNavigationBar: PandaBottomNavigation(
        selectedIndex: _selectedIndex,
        onSelect: _selectTab,
      ),
    );
  }
}
