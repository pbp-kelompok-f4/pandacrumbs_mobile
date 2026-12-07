import 'package:material_ui/material_ui.dart';

import '../models/recipe.dart';
import '../services/recipe_api.dart';
import '../widgets/panda_chrome.dart';
import '../widgets/recipe_image.dart';
import 'account_screen.dart';
import 'recipe_form_screen.dart';

class RecipeDetailScreen extends StatefulWidget {
  const RecipeDetailScreen({super.key, required this.api, required this.id});
  final RecipeApi api;
  final int id;
  @override
  State<RecipeDetailScreen> createState() => _RecipeDetailScreenState();
}

class _RecipeDetailScreenState extends State<RecipeDetailScreen> {
  late Future<Recipe> _recipe;
  bool _busy = false;
  @override
  void initState() {
    super.initState();
    _recipe = widget.api.recipe(widget.id);
  }

  Future<void> _bookmark(Recipe recipe) async {
    if (!await ensureRecipeLogin(context, widget.api) || !mounted) return;
    setState(() => _busy = true);
    try {
      final updated = await widget.api.bookmark(recipe.id, !recipe.isSaved);
      if (mounted) {
        setState(() {
          _recipe = Future.value(updated);
        });
      }
    } catch (e) {
      if (mounted) showPandaMessage(context, e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _edit(Recipe recipe) async {
    final updated = await Navigator.push<Recipe>(
      context,
      MaterialPageRoute(
        builder: (_) => RecipeFormScreen(api: widget.api, recipe: recipe),
      ),
    );
    if (updated != null && mounted) {
      setState(() {
        _recipe = Future.value(updated);
      });
    }
  }

  Future<void> _delete(Recipe recipe) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hapus resep?'),
        content: Text(
          '“${recipe.title}” akan dihapus dari website dan aplikasi, termasuk bookmark terkait.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _busy = true);
    try {
      await widget.api.deleteRecipe(recipe.id);
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) showPandaMessage(context, e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<Recipe>(
    future: _recipe,
    builder: (context, snapshot) {
      final recipe = snapshot.data;
      return Scaffold(
        appBar: AppBar(
          title: const Text('Detail resep'),
          actions: [
            if (recipe != null) ...[
              IconButton(
                tooltip: recipe.isSaved ? 'Hapus bookmark' : 'Simpan resep',
                onPressed: _busy ? null : () => _bookmark(recipe),
                icon: Icon(
                  recipe.isSaved ? Icons.bookmark : Icons.bookmark_border,
                ),
              ),
              if (recipe.isOwner) ...[
                IconButton(
                  tooltip: 'Ubah resep',
                  onPressed: _busy ? null : () => _edit(recipe),
                  icon: const Icon(Icons.edit_outlined),
                ),
                IconButton(
                  tooltip: 'Hapus resep',
                  onPressed: _busy ? null : () => _delete(recipe),
                  icon: const Icon(Icons.delete_outline),
                ),
              ],
            ],
          ],
        ),
        body: snapshot.connectionState != ConnectionState.done
            ? const Center(child: CircularProgressIndicator())
            : snapshot.hasError
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(snapshot.error.toString()),
                      const SizedBox(height: 16),
                      FilledButton(
                        onPressed: () => setState(() {
                          _recipe = widget.api.recipe(widget.id);
                        }),
                        child: const Text('Coba lagi'),
                      ),
                    ],
                  ),
                ),
              )
            : ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  if (_busy) const LinearProgressIndicator(),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(22),
                    child: RecipeImage(url: recipe!.imageUrl, height: 220),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    recipe.title,
                    style: const TextStyle(fontFamily: 'Gloock', fontSize: 28),
                  ),
                  const SizedBox(height: 8),
                  Text('Oleh ${recipe.authorName}'),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 10,
                    children: [
                      Chip(
                        avatar: const Icon(Icons.schedule, size: 18),
                        label: Text('${recipe.minutes} menit'),
                      ),
                      Chip(
                        avatar: const Icon(Icons.people_outline, size: 18),
                        label: Text('${recipe.portions} porsi'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Text(
                    'Bahan dan takaran',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 12),
                  for (final ingredient in recipe.ingredientLines)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text(ingredient),
                    ),
                  const SizedBox(height: 20),
                  Text(
                    'Langkah memasak',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 12),
                  for (final (index, step) in recipe.stepLines.indexed)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 16),
                      child: Text(
                        '${index + 1}. $step',
                        style: const TextStyle(height: 1.6),
                      ),
                    ),
                ],
              ),
      );
    },
  );
}
