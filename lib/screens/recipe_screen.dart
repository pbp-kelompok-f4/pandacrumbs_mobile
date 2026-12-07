import 'package:flutter/material.dart';

import '../models/recipe.dart';
import '../services/recipe_api.dart';
import '../theme/panda_theme.dart';
import '../widgets/panda_chrome.dart';
import '../widgets/recipe_image.dart';
import 'account_screen.dart';
import 'recipe_detail_screen.dart';
import 'recipe_form_screen.dart';

class RecipeScreen extends StatefulWidget {
  const RecipeScreen({super.key, required this.api});
  final RecipeApi api;
  @override
  State<RecipeScreen> createState() => _RecipeScreenState();
}

class _RecipeScreenState extends State<RecipeScreen> {
  final _search = TextEditingController(),
      _ingredients = TextEditingController();
  String _tab = 'all';
  bool _quick = false, _loading = true, _showFilters = false;
  late bool _loggedIn;
  String? _username, _error;
  List<Recipe> _recipes = [];
  int _loadVersion = 0;

  @override
  void initState() {
    super.initState();
    _loggedIn = widget.api.loggedIn;
    _username = widget.api.username;
    widget.api.addListener(_sessionChanged);
    _load();
  }

  void _sessionChanged() {
    if (!mounted ||
        (_loggedIn == widget.api.loggedIn &&
            _username == widget.api.username)) {
      return;
    }
    _loggedIn = widget.api.loggedIn;
    _username = widget.api.username;
    if (!_loggedIn) _tab = 'all';
    _load();
  }

  @override
  void dispose() {
    widget.api.removeListener(_sessionChanged);
    _search.dispose();
    _ingredients.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final version = ++_loadVersion;
    setState(() {
      _loading = true;
      _error = null;
      _recipes = [];
    });
    try {
      final recipes = await widget.api.recipes(
        tab: _tab,
        query: _search.text.trim(),
        ingredients: _ingredients.text
            .split(',')
            .map((s) => s.trim())
            .where((s) => s.isNotEmpty)
            .take(12)
            .toList(),
        quick: _quick,
      );
      if (mounted && version == _loadVersion) {
        setState(() => _recipes = recipes);
      }
    } catch (e) {
      if (mounted && version == _loadVersion) {
        setState(() => _error = e.toString());
      }
    } finally {
      if (mounted && version == _loadVersion) setState(() => _loading = false);
    }
  }

  Future<void> _selectTab(String tab) async {
    if (tab != 'all' && !await ensureRecipeLogin(context, widget.api)) return;
    if (!mounted) return;
    setState(() => _tab = tab);
    await _load();
  }

  Future<void> _create() async {
    if (!await ensureRecipeLogin(context, widget.api) || !mounted) return;
    final result = await Navigator.push<Recipe>(
      context,
      MaterialPageRoute(builder: (_) => RecipeFormScreen(api: widget.api)),
    );
    if (result != null && mounted) {
      _search.clear();
      _ingredients.clear();
      _quick = false;
      _tab = 'mine';
      await _load();
    }
  }

  Future<void> _open(Recipe recipe) async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => RecipeDetailScreen(api: widget.api, id: recipe.id),
      ),
    );
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) => PandaPageBackdrop(
    child: RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 18, 12, 20),
            child: Row(
              children: [
                const Expanded(
                  child: Text(
                    'Leftover Recipe',
                    style: TextStyle(
                      fontFamily: 'Gloock',
                      fontSize: 30,
                      color: Color(0xFF302B24),
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Cari dan filter',
                  isSelected: _showFilters,
                  icon: const Icon(Icons.tune),
                  onPressed: () => setState(() => _showFilters = !_showFilters),
                ),
                IconButton(
                  tooltip: 'Tambah resep',
                  icon: const Icon(Icons.add),
                  onPressed: _create,
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_showFilters) ...[
                  TextField(
                    key: const Key('recipe-search'),
                    controller: _search,
                    maxLength: 120,
                    textInputAction: TextInputAction.search,
                    onSubmitted: (_) => _load(),
                    decoration: const InputDecoration(
                      labelText: 'Cari judul atau bahan',
                      prefixIcon: Icon(Icons.search),
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _ingredients,
                    maxLength: 480,
                    textInputAction: TextInputAction.search,
                    onSubmitted: (_) => _load(),
                    decoration: const InputDecoration(
                      labelText: 'Bahan tersedia (pisahkan koma)',
                      helperText: 'Semua bahan harus cocok, maksimal 12 bahan.',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      FilterChip(
                        label: const Text('Di bawah 30 menit'),
                        selected: _quick,
                        onSelected: (value) {
                          setState(() => _quick = value);
                          _load();
                        },
                      ),
                      OutlinedButton(
                        onPressed: _load,
                        child: const Text('Cari'),
                      ),
                      TextButton(
                        onPressed: () {
                          _search.clear();
                          _ingredients.clear();
                          _quick = false;
                          _load();
                        },
                        child: const Text('Reset'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final entry in {
                        'all': 'Semua',
                        'mine': 'Resep saya',
                        'saved': 'Tersimpan',
                      }.entries)
                        ChoiceChip(
                          label: Text(entry.value),
                          selected: _tab == entry.key,
                          onSelected: (_) => _selectTab(entry.key),
                        ),
                    ],
                  ),
                  const SizedBox(height: 20),
                ],
                if (_loading)
                  const Padding(
                    padding: EdgeInsets.all(24),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (_error != null)
                  Column(
                    children: [
                      Text(_error!),
                      const SizedBox(height: 12),
                      FilledButton(
                        onPressed: _load,
                        child: const Text('Coba lagi'),
                      ),
                    ],
                  )
                else if (_recipes.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      _quick ||
                              _search.text.trim().isNotEmpty ||
                              _ingredients.text.trim().isNotEmpty
                          ? 'Belum ada resep yang cocok.'
                          : switch (_tab) {
                              'mine' => 'Kamu belum membuat resep.',
                              'saved' => 'Belum ada resep tersimpan.',
                              _ => 'Belum ada resep.',
                            },
                      textAlign: TextAlign.center,
                    ),
                  ),
              ],
            ),
          ),
          if (!_loading && _error == null)
            for (final recipe in _recipes)
              _RecipeCard(
                category: '${recipe.portions} PORSI',
                title: recipe.title,
                ingredients: recipe.ingredientLines.join(' · '),
                author: 'Oleh ${recipe.authorName}',
                minutes: recipe.minutes,
                art: RecipeImage(url: recipe.imageUrl),
                onOpen: () => _open(recipe),
              ),
        ],
      ),
    ),
  );
}

class _RecipeCard extends StatelessWidget {
  const _RecipeCard({
    required this.category,
    required this.title,
    required this.ingredients,
    required this.author,
    required this.art,
    required this.onOpen,
    required this.minutes,
  });

  final int minutes;
  final String category;
  final String title;
  final String ingredients;
  final String author;
  final Widget art;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 22, 16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(34),
        boxShadow: [
          BoxShadow(
            color: PandaColors.ink.withValues(alpha: .18),
            blurRadius: 9,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 192,
            child: Stack(
              fit: StackFit.expand,
              children: [
                const ColoredBox(color: PandaColors.sagePale),
                art,
                Positioned(
                  right: 12,
                  bottom: 12,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFFEFB),
                      borderRadius: BorderRadius.circular(7),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x22000000),
                          blurRadius: 4,
                          offset: Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Text(
                      '$minutes menit',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 18),
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [Color(0xFFD7DAB8), Color(0xFFD77D59)],
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  category,
                  style: const TextStyle(
                    color: PandaColors.olive,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    letterSpacing: .4,
                  ),
                ),
                const SizedBox(height: 7),
                Text(
                  title,
                  style: const TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFF19382C),
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE7E6DA),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    ingredients,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Color(0xFF74766C),
                      fontSize: 12,
                      height: 1.2,
                    ),
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.only(top: 24, bottom: 12),
                  child: Divider(height: 1, color: Color(0x66FFFFFF)),
                ),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        author,
                        style: const TextStyle(
                          fontSize: 12,
                          color: PandaColors.ink,
                        ),
                      ),
                    ),
                    Material(
                      color: PandaColors.terracotta,
                      borderRadius: BorderRadius.circular(18),
                      child: InkWell(
                        onTap: onOpen,
                        borderRadius: BorderRadius.circular(18),
                        child: const Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 7,
                          ),
                          child: Text(
                            'Lihat resep',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
