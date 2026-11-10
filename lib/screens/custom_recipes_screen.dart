import 'package:flutter/material.dart';

import '../db/database.dart';
import '../models.dart';
import '../strings.dart';
import 'recipe_form_screen.dart';

class CustomRecipesScreen extends StatefulWidget {
  const CustomRecipesScreen({super.key});

  @override
  State<CustomRecipesScreen> createState() => _CustomRecipesScreenState();
}

class _CustomRecipesScreenState extends State<CustomRecipesScreen> {
  final _db = AppDatabase.instance;
  List<Recipe> _recipes = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final recipes = await _db.recipes(custom: true);
    if (!mounted) return;
    setState(() {
      _recipes = recipes;
    });
  }

  Future<void> _openForm([Recipe? recipe]) async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => RecipeFormScreen(recipe: recipe)),
    );
    if (changed == true) await _load();
  }

  @override
  Widget build(BuildContext context) {
    // Не блокируем экран спиннером: заглушка и «+» должны быть видны
    // сразу при запуске, ещё до того как база отдаст список.
    if (_recipes.isEmpty) {
      return Stack(
        children: [
          Center(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Text(S.recipesEmpty, textAlign: TextAlign.center),
            ),
          ),
          Positioned(
            right: 16,
            bottom: 16,
            child: SafeArea(
              child: FloatingActionButton(
                onPressed: () => _openForm(),
                child: const Icon(Icons.add),
              ),
            ),
          ),
        ],
      );
    }
    return Stack(
      children: [
        ListView.separated(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 96),
          itemCount: _recipes.length,
          separatorBuilder: (_, _) => const Divider(height: 1),
          itemBuilder: (context, i) {
            final r = _recipes[i];
            return ListTile(
              title: Text(r.name),
              subtitle: Text(
                [
                  '${r.ingredients.length} ингр.',
                  if (r.cookTimeSeconds != null)
                    _fmtTime(r.cookTimeSeconds!),
                ].join(' · '),
              ),
              onTap: () => _openForm(r),
              trailing: IconButton(
                icon: const Icon(Icons.delete_outline),
                onPressed: () async {
                  final ok = await showDialog<bool>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      title: Text(r.name),
                      content: const Text('Удалить рецепт?'),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.of(ctx).pop(false),
                          child: const Text(S.cancel),
                        ),
                        FilledButton(
                          onPressed: () => Navigator.of(ctx).pop(true),
                          child: const Text(S.delete),
                        ),
                      ],
                    ),
                  );
                  if (ok == true) {
                    await _db.deleteRecipe(r.id!);
                    await _load();
                  }
                },
              ),
            );
          },
        ),
        Positioned(
          right: 16,
          bottom: 16,
          child: SafeArea(
            child: FloatingActionButton(
              onPressed: () => _openForm(),
              child: const Icon(Icons.add),
            ),
          ),
        ),
      ],
    );
  }
}

String _fmtTime(int seconds) {
  final d = seconds ~/ 86400;
  final h = (seconds % 86400) ~/ 3600;
  final m = (seconds % 3600) ~/ 60;
  final parts = <String>[];
  if (d > 0) parts.add('$d${S.days}');
  if (h > 0) parts.add('$h${S.hours}');
  if (m > 0 || parts.isEmpty) parts.add('$m${S.minutes}');
  return parts.join(' ');
}

/// Общая карточка рецепта для базы данных.
class RecipeTile extends StatelessWidget {
  final Recipe recipe;
  final VoidCallback? onTap;

  const RecipeTile({super.key, required this.recipe, this.onTap});

  @override
  Widget build(BuildContext context) {
    return ListTile(
      title: Row(
        children: [
          Expanded(child: Text(recipe.name)),
          if (recipe.temporary)
            Container(
              margin: const EdgeInsets.only(left: 8),
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: Colors.amber.withValues(alpha: 0.25),
                borderRadius: BorderRadius.circular(4),
              ),
              child: const Text(
                S.temporaryRecipe,
                style: TextStyle(fontSize: 10),
              ),
            ),
        ],
      ),
      subtitle: Text('${recipe.ingredients.length} ингр.'),
      onTap: onTap,
    );
  }
}
