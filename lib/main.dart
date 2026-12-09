import 'package:flutter/material.dart';
import 'package:pbp_django_auth/pbp_django_auth.dart';
import 'package:provider/provider.dart';

import 'features/habit_challenge/habit_screen.dart';
import 'screens/account_screen.dart';
import 'screens/community_screen.dart';
import 'screens/profile_screen.dart';
import 'screens/pantry_screen.dart';
import 'screens/recipe_screen.dart';
import 'screens/waste_audit_screen.dart';
import 'services/recipe_api.dart';
import 'theme/panda_theme.dart';
import 'widgets/panda_chrome.dart';
import 'widgets/panda_module_backdrop.dart';

export 'services/recipe_api.dart' show pandaBaseUrl;

void main() {
  runApp(const MyApp());
}

class MyApp extends StatefulWidget {
  const MyApp({super.key, this.api});
  final RecipeApi? api;

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  late final RecipeApi _api;
  bool _checkingSession = true;
  String? _loginMessage;

  @override
  void initState() {
    super.initState();
    _api = widget.api ?? RecipeApi();
    _checkSession();
  }

  Future<void> _checkSession() async {
    try {
      await _api.restoreSession();
    } catch (_) {
      _loginMessage = 'Sesi belum dapat dipulihkan. Silakan masuk kembali.';
    } finally {
      if (mounted) setState(() => _checkingSession = false);
    }
  }

  @override
  void dispose() {
    if (widget.api == null) _api.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider<RecipeApi>.value(
    value: _api,
    child: Provider<CookieRequest>.value(
      value: _api.cookieRequest,
      child: ListenableBuilder(
        listenable: _api,
        builder: (_, _) {
          final loggedIn = !_checkingSession && _api.loggedIn;
          return MaterialApp(
            // Switching the session also disposes any open private routes.
            key: ValueKey((_checkingSession, loggedIn, _api.username)),
            title: 'PandaCrumbs',
            debugShowCheckedModeBanner: false,
            theme: buildPandaTheme(),
            home: _checkingSession
                ? const Scaffold(
                    body: Center(child: CircularProgressIndicator()),
                  )
                : loggedIn
                ? CheckpointHome(api: _api)
                : AccountScreen(
                    api: _api,
                    initialLogin: true,
                    message: _loginMessage,
                  ),
          );
        },
      ),
    ),
  );
}

class CheckpointHome extends StatefulWidget {
  const CheckpointHome({super.key, required this.api});
  final RecipeApi api;

  @override
  State<CheckpointHome> createState() => _CheckpointHomeState();
}

class _CheckpointHomeState extends State<CheckpointHome> {
  int _selectedIndex = 0;
  bool _habitVisited = false;
  RecipeApi get _api => widget.api;

  void _selectTab(int index) => setState(() {
    _selectedIndex = index;
    if (index == 4) _habitVisited = true;
  });

  Widget _transitionPage(int index, Widget page) {
    final active = index == _selectedIndex;
    final offset = active
        ? Offset.zero
        : Offset(index < _selectedIndex ? -0.035 : 0.035, 0);
    return Positioned.fill(
      child: IgnorePointer(
        ignoring: !active,
        child: ExcludeSemantics(
          excluding: !active,
          child: AnimatedOpacity(
            opacity: active ? 1 : 0,
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOut,
            child: AnimatedSlide(
              offset: offset,
              duration: const Duration(milliseconds: 260),
              curve: Curves.easeOutCubic,
              child: TickerMode(enabled: active, child: page),
            ),
          ),
        ),
      ),
    );
  }

  void _openProfile() {
    FocusManager.instance.primaryFocus?.unfocus();
    final navigator = Navigator.of(context);
    navigator.push<void>(
      MaterialPageRoute(
        builder: (_) => ProfileScreen(
          api: _api,
          onNavigate: (index) {
            navigator.popUntil((route) => route.isFirst);
            _selectTab(index);
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pages = <Widget>[
      PantryScreen(api: _api),
      RecipeScreen(api: _api),
      WasteAuditScreen(
        api: _api,
        active: _selectedIndex == 2,
        onProfileTap: _openProfile,
      ),
      const CommunityScreen(),
      if (_habitVisited)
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
    ];
    return Scaffold(
      appBar: _selectedIndex == 2
          ? null
          : PandaAppBar(onProfileTap: _openProfile),
      body: PandaModuleBackdrop(
        child: ClipRect(
          child: Stack(
            children: [
              for (final (index, page) in pages.indexed)
                _transitionPage(index, page),
            ],
          ),
        ),
      ),
      bottomNavigationBar: PandaBottomNavigation(
        selectedIndex: _selectedIndex,
        onSelect: _selectTab,
      ),
    );
  }
}

Future<bool> showPandaAccountSheet(BuildContext context) async {
  final api = context.read<RecipeApi>();
  final result = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: PandaColors.paper,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (sheetContext) => _PandaAccountSheet(api: api),
  );
  return result ?? api.loggedIn;
}

class _PandaAccountSheet extends StatefulWidget {
  const _PandaAccountSheet({required this.api});

  final RecipeApi api;

  @override
  State<_PandaAccountSheet> createState() => _PandaAccountSheetState();
}

class _PandaAccountSheetState extends State<_PandaAccountSheet> {
  final _formKey = GlobalKey<FormState>();
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _submitting = false;
  bool _obscurePassword = true;
  String? _errorText;

  @override
  void dispose() {
    _usernameController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _handleLogin() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _submitting = true;
      _errorText = null;
    });

    try {
      await widget.api.login(
        _usernameController.text.trim(),
        _passwordController.text,
      );

      if (!mounted) return;
      final uname = widget.api.username ?? _usernameController.text.trim();
      Navigator.pop(context, true);
      showPandaMessage(context, 'Berhasil masuk sebagai $uname.');
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorText = 'Gagal terhubung ke server PWS: $e';
      });
    } finally {
      if (mounted) {
        setState(() => _submitting = false);
      }
    }
  }

  Future<void> _handleLogout() async {
    setState(() => _submitting = true);
    try {
      await widget.api.logout();
      if (!mounted) return;
      Navigator.pop(context, false);
      showPandaMessage(context, 'Kamu telah keluar dari akun.');
    } catch (_) {
      if (!mounted) return;
      Navigator.pop(context, false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final loggedIn = widget.api.loggedIn;
    final currentUser = widget.api.username ?? 'Pengguna PandaCrumbs';

    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(22, 14, 22, 24 + bottomInset),
        child: loggedIn
            ? Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: const Color(0xFFD9D5CA),
                        borderRadius: BorderRadius.circular(5),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  const Text(
                    'Akun PandaCrumbs',
                    style: TextStyle(
                      fontFamily: 'Gloock',
                      fontSize: 24,
                      color: PandaColors.ink,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: PandaColors.sagePale,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: const Color(0xFFC4D0B3)),
                    ),
                    child: Row(
                      children: [
                        const CircleAvatar(
                          backgroundColor: PandaColors.olive,
                          child: Icon(Icons.person, color: Colors.white),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                currentUser,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 15,
                                  color: PandaColors.ink,
                                ),
                              ),
                              const SizedBox(height: 2),
                              const Text(
                                'Terhubung ke server PWS',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: PandaColors.oliveDark,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  FilledButton.icon(
                    onPressed: _submitting ? null : _handleLogout,
                    icon: const Icon(Icons.logout_rounded, size: 18),
                    label: Text(_submitting ? 'Memproses...' : 'Keluar'),
                    style: FilledButton.styleFrom(
                      backgroundColor: PandaColors.terracotta,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: const StadiumBorder(),
                    ),
                  ),
                ],
              )
            : Form(
                key: _formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: const Color(0xFFD9D5CA),
                          borderRadius: BorderRadius.circular(5),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Masuk ke PandaCrumbs',
                      style: TextStyle(
                        fontFamily: 'Gloock',
                        fontSize: 24,
                        color: PandaColors.ink,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Login dengan akun web PandaCrumbs untuk membuat penawaran atau mengklaim makanan.',
                      style: TextStyle(
                        fontSize: 12.5,
                        height: 1.45,
                        color: PandaColors.muted,
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _usernameController,
                      decoration: InputDecoration(
                        labelText: 'Username',
                        filled: true,
                        fillColor: Colors.white,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      validator: (v) => v == null || v.trim().isEmpty
                          ? 'Username wajib diisi.'
                          : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _passwordController,
                      obscureText: _obscurePassword,
                      decoration: InputDecoration(
                        labelText: 'Password',
                        filled: true,
                        fillColor: Colors.white,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        suffixIcon: IconButton(
                          icon: Icon(
                            _obscurePassword
                                ? Icons.visibility_off_outlined
                                : Icons.visibility_outlined,
                          ),
                          onPressed: () => setState(
                            () => _obscurePassword = !_obscurePassword,
                          ),
                        ),
                      ),
                      validator: (v) => v == null || v.isEmpty
                          ? 'Password wajib diisi.'
                          : null,
                    ),
                    if (_errorText != null) ...[
                      const SizedBox(height: 10),
                      Text(
                        _errorText!,
                        style: const TextStyle(
                          color: PandaColors.terracottaDark,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: _submitting ? null : _handleLogin,
                      style: FilledButton.styleFrom(
                        backgroundColor: PandaColors.terracotta,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        shape: const StadiumBorder(),
                      ),
                      child: Text(
                        _submitting ? 'Sedang masuk...' : 'Masuk',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}
