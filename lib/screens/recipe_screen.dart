import 'package:flutter/material.dart';

import '../models/recipe.dart';
import '../services/recipe_api.dart';
import '../theme/panda_theme.dart';
import '../widgets/panda_chrome.dart';
import '../widgets/recipe_banner.dart';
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
  bool _quick = false, _loading = true;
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
  Widget build(BuildContext context) => ColoredBox(
    color: Colors.transparent,
    child: RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              const PandaPageHeading(
                title: 'Leftover Recipe',
                bottomSpacing: 8,
              ),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 6,
                ),
                child: FilledButton.icon(
                  onPressed: _create,
                  icon: const Icon(Icons.add),
                  label: const Text('Tambah resep'),
                ),
              ),
            ],
          ),
          Container(
            margin: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: PandaColors.warmCard,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: PandaColors.line),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  key: const Key('recipe-search'),
                  controller: _search,
                  maxLength: 120,
                  textInputAction: TextInputAction.search,
                  onSubmitted: (_) => _load(),
                  decoration: const InputDecoration(
                    labelText: 'Cari judul atau bahan',
                    counterText: '',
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
                    counterText: '',
                    helperMaxLines: 2,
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
                    OutlinedButton(onPressed: _load, child: const Text('Cari')),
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
              ],
            ),
          ),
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
                FilledButton(onPressed: _load, child: const Text('Coba lagi')),
              ],
            )
          else if (_recipes.isEmpty)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'Belum ada resep yang cocok.',
                textAlign: TextAlign.center,
              ),
            ),
          if (!_loading && _error == null)
            for (final recipe in _recipes)
              _RecipeCard(recipe: recipe, onOpen: () => _open(recipe)),
        ],
      ),
    ),
  );
}

class _RecipeCard extends StatelessWidget {
  const _RecipeCard({required this.recipe, required this.onOpen});

  final Recipe recipe;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: PandaColors.paper,
        border: Border.all(color: PandaColors.line),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          RecipeBanner(recipe: recipe),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Center(
              child: ClipOval(
                child: SizedBox.square(
                  dimension: 128,
                  child: RecipeImage(url: recipe.imageUrl),
                ),
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: PandaColors.dustyPink,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 12,
                  children: [
                    Text('${recipe.minutes} menit'),
                    Text('${recipe.portions} porsi'),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  recipe.ingredientLines.join(' · '),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const Divider(),
                Align(
                  alignment: Alignment.centerRight,
                  child: FilledButton(
                    onPressed: onOpen,
                    child: const Text('Lihat resep'),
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
