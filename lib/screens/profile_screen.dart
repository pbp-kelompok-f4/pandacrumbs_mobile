import 'package:flutter/material.dart';

import '../services/recipe_api.dart';
import '../theme/panda_theme.dart';
import '../widgets/panda_chrome.dart';
import 'account_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({
    super.key,
    required this.api,
    this.onNavigate,
  });

  final RecipeApi api;
  final ValueChanged<int>? onNavigate;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  late String _displayName;
  late String _username;
  String _bio = 'Menjaga kebiasaan baik setiap hari.';
  bool _warmTheme = true;
  bool _dailyReminder = true;
  int _points = 0;
  int _streak = 0;
  int _completedCount = 0;

  @override
  void initState() {
    super.initState();
    _syncFromApi();
  }

  void _syncFromApi() {
    final apiUser = (widget.api.username ?? '').trim();
    _displayName = apiUser.isNotEmpty ? apiUser : 'Tamu';
    _username = apiUser.isNotEmpty ? apiUser.toLowerCase() : 'belum_masuk';
    if (widget.api.loggedIn) {
      widget.api.history().then((rows) {
        if (!mounted) return;
        final totalPoints = rows.fold<int>(
          0,
          (sum, h) => sum + ((h['points'] as int?) ?? 0),
        );
        final days = rows.map((h) => '${h['completed_on']}').toSet();
        var streak = 0;
        var cursor = DateTime.now();
        while (days.contains(cursor.toIso8601String().substring(0, 10))) {
          streak++;
          cursor = cursor.subtract(const Duration(days: 1));
        }
        setState(() {
          _points = totalPoints;
          _streak = streak;
          _completedCount = rows.length;
        });
      }).catchError((_) {});
    } else {
      _points = 0;
      _streak = 0;
      _completedCount = 0;
    }
  }

  Future<void> _openEditProfile() async {
    final nameController = TextEditingController(text: _displayName);
    final usernameController = TextEditingController(text: _username);
    final bioController = TextEditingController(text: _bio);
    final formKey = GlobalKey<FormState>();

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: PandaColors.paper,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          20,
          20,
          MediaQuery.of(ctx).viewInsets.bottom + 24,
        ),
        child: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Ubah Profil',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        color: PandaColors.ink,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(ctx, false),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: nameController,
                decoration: InputDecoration(
                  labelText: 'Nama tampilan',
                  filled: true,
                  fillColor: PandaColors.cream,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: const BorderSide(color: PandaColors.line),
                  ),
                ),
                validator: (v) =>
                    (v ?? '').trim().isEmpty ? 'Nama tidak boleh kosong.' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: usernameController,
                decoration: InputDecoration(
                  labelText: 'Username',
                  prefixText: '@',
                  filled: true,
                  fillColor: PandaColors.cream,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: const BorderSide(color: PandaColors.line),
                  ),
                ),
                validator: (v) => (v ?? '').trim().isEmpty
                    ? 'Username tidak boleh kosong.'
                    : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: bioController,
                maxLines: 2,
                maxLength: 100,
                decoration: InputDecoration(
                  labelText: 'Bio',
                  filled: true,
                  fillColor: PandaColors.cream,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: const BorderSide(color: PandaColors.line),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: PandaColors.terracotta,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(24),
                  ),
                ),
                onPressed: () {
                  if (formKey.currentState!.validate()) {
                    Navigator.pop(ctx, true);
                  }
                },
                child: const Text('Simpan perubahan'),
              ),
            ],
          ),
        ),
      ),
    );

    if (saved == true && mounted) {
      setState(() {
        _displayName = nameController.text.trim();
        _username = usernameController.text.trim().replaceAll('@', '');
        _bio = bioController.text.trim().isEmpty
            ? 'Menjaga kebiasaan baik setiap hari.'
            : bioController.text.trim();
      });
      showPandaMessage(context, 'Profil berhasil diperbarui.');
    }

    nameController.dispose();
    usernameController.dispose();
    bioController.dispose();
  }

  void _navigateToTab(int index) {
    Navigator.pop(context);
    widget.onNavigate?.call(index);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: PandaPageBackdrop(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.arrow_back_rounded),
                    color: PandaColors.ink,
                  ),
                  const SizedBox(width: 4),
                  const Text(
                    'Profilku',
                    style: TextStyle(
                      fontFamily: 'Playfair Display',
                      fontSize: 28,
                      fontWeight: FontWeight.w700,
                      color: PandaColors.ink,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _ProfileHeroCard(
                displayName: _displayName,
                username: _username,
                bio: _bio,
                points: _points,
                streak: _streak,
                completedCount: _completedCount,
                onEditTap: _openEditProfile,
              ),
              const SizedBox(height: 22),
              const Text(
                'Akun & aktivitas',
                style: TextStyle(
                  fontFamily: 'Playfair Display',
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: PandaColors.ink,
                ),
              ),
              const SizedBox(height: 10),
              _ProfileMenuTile(
                icon: Icons.assignment_turned_in_outlined,
                iconBg: PandaColors.sagePale,
                iconColor: PandaColors.oliveDark,
                title: 'Riwayat tantangan',
                onTap: () => _navigateToTab(4),
              ),
              _ProfileMenuTile(
                icon: Icons.inventory_2_outlined,
                iconBg: PandaColors.warmCard,
                iconColor: PandaColors.terracottaDark,
                title: 'Pantry saya',
                onTap: () => _navigateToTab(0),
              ),
              _ProfileMenuTile(
                icon: Icons.bookmark_border_rounded,
                iconBg: PandaColors.warmCard,
                iconColor: PandaColors.terracotta,
                title: 'Resep tersimpan',
                onTap: () => _navigateToTab(1),
              ),
              _ProfileMenuTile(
                icon: Icons.notifications_none_rounded,
                iconBg: const Color(0xFFFDF3DC),
                iconColor: const Color(0xFFB38222),
                title: 'Notifikasi',
                onTap: () => showPandaMessage(
                  context,
                  _dailyReminder
                      ? 'Notifikasi pengingat harian aktif.'
                      : 'Notifikasi pengingat harian nonaktif.',
                ),
              ),
              _ProfileMenuTile(
                icon: Icons.settings_outlined,
                iconBg: PandaColors.sagePale,
                iconColor: PandaColors.oliveDark,
                title: 'Pengaturan akun',
                onTap: () async {
                  await Navigator.push<void>(
                    context,
                    MaterialPageRoute(
                      builder: (_) => AccountScreen(api: widget.api),
                    ),
                  );
                  if (mounted) setState(_syncFromApi);
                },
              ),
              _ProfileMenuTile(
                icon: Icons.help_outline_rounded,
                iconBg: PandaColors.warmCard,
                iconColor: PandaColors.terracottaDark,
                title: 'Bantuan',
                onTap: () => showPandaMessage(
                  context,
                  'Hubungi tim PandaCrumbs jika butuh bantuan.',
                ),
              ),
              const SizedBox(height: 20),
              const Text(
                'Preferensi',
                style: TextStyle(
                  fontFamily: 'Playfair Display',
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: PandaColors.ink,
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: _PreferenceCard(
                      icon: Icons.palette_outlined,
                      iconBg: PandaColors.sagePale,
                      iconColor: PandaColors.terracottaDark,
                      label: _warmTheme ? 'Tema hangat' : 'Tema standar',
                      active: _warmTheme,
                      onTap: () => setState(() => _warmTheme = !_warmTheme),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _PreferenceCard(
                      icon: Icons.notifications_active_outlined,
                      iconBg: const Color(0xFFFDF3DC),
                      iconColor: const Color(0xFFB38222),
                      label: _dailyReminder
                          ? 'Pengingat harian aktif'
                          : 'Pengingat nonaktif',
                      active: _dailyReminder,
                      onTap: () =>
                          setState(() => _dailyReminder = !_dailyReminder),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProfileHeroCard extends StatelessWidget {
  const _ProfileHeroCard({
    required this.displayName,
    required this.username,
    required this.bio,
    required this.points,
    required this.streak,
    required this.completedCount,
    required this.onEditTap,
  });

  final String displayName;
  final String username;
  final String bio;
  final int points;
  final int streak;
  final int completedCount;
  final VoidCallback onEditTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFFC89B7B),
            Color(0xFFD6BCA2),
            Color(0xFFD5DCC3),
          ],
        ),
        boxShadow: [
          BoxShadow(
            color: PandaColors.ink.withValues(alpha: 0.08),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: PandaColors.cream,
                  border: Border.all(color: PandaColors.paper, width: 2.5),
                ),
                clipBehavior: Clip.antiAlias,
                child: Image.asset(
                  'assets/images/pantry_mascot.png',
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => const Icon(
                    Icons.pets_rounded,
                    size: 36,
                    color: PandaColors.terracotta,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            displayName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontFamily: 'Playfair Display',
                              fontSize: 24,
                              fontWeight: FontWeight.w700,
                              color: PandaColors.ink,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: PandaColors.paper.withValues(alpha: 0.9),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: const Text(
                            'Level 1',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: PandaColors.ink,
                            ),
                          ),
                        ),
                      ],
                    ),
                    Text(
                      '@$username',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: PandaColors.oliveDark,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      bio,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: PandaColors.ink,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _StatPill(
                  icon: Icons.auto_awesome_rounded,
                  iconColor: PandaColors.olive,
                  value: '$points',
                  label: 'poin',
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _StatPill(
                  icon: Icons.local_fire_department_rounded,
                  iconColor: PandaColors.terracotta,
                  value: '$streak hari',
                  label: 'streak',
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _StatPill(
                  icon: Icons.check_rounded,
                  iconColor: PandaColors.oliveDark,
                  value: '$completedCount',
                  label: 'tantangan\nselesai',
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFB57859),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(22),
              ),
            ),
            onPressed: onEditTap,
            child: const Text(
              'Ubah profil',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatPill extends StatelessWidget {
  const _StatPill({
    required this.icon,
    required this.iconColor,
    required this.value,
    required this.label,
  });

  final IconData icon;
  final Color iconColor;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(
        color: PandaColors.paper.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Icon(icon, size: 18, color: iconColor),
          const SizedBox(width: 6),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: PandaColors.ink,
                  ),
                ),
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 10.5,
                    height: 1.1,
                    color: PandaColors.muted,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ProfileMenuTile extends StatelessWidget {
  const _ProfileMenuTile({
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    required this.title,
    required this.onTap,
  });

  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final String title;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: PandaColors.paper,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: PandaColors.line),
            ),
            child: Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: iconBg,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, size: 18, color: iconColor),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                      color: PandaColors.ink,
                    ),
                  ),
                ),
                const Icon(
                  Icons.chevron_right_rounded,
                  color: PandaColors.muted,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PreferenceCard extends StatelessWidget {
  const _PreferenceCard({
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    required this.label,
    required this.active,
    required this.onTap,
  });

  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: PandaColors.paper,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: active ? PandaColors.olive : PandaColors.line,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: iconBg,
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, size: 18, color: iconColor),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  label,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: PandaColors.ink,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
