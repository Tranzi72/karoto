import 'package:flutter/material.dart';

import '../db/database.dart';
import '../logic/units.dart';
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
  Map<int, Ingredient> _ingredients = {};
  Map<int, String> _tools = {};
  Map<int, String> _types = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final recipes = await _db.recipes(custom: true);
    final ingredients = await _db.ingredients();
    final tools = await _db.tools();
    final types = await _db.dishTypes();
    if (!mounted) return;
    setState(() {
      _recipes = recipes;
      _ingredients = {for (final i in ingredients) i.id!: i};
      _tools = {for (final t in tools) t.id!: t.name};
      _types = {for (final t in types) t.id!: t.name};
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
        ListView.builder(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 96),
          itemCount: _recipes.length,
          itemBuilder: (context, i) => _RecipeCard(
            recipe: _recipes[i],
            ingredientNames: _ingredients,
            toolNames: _tools,
            typeNames: _types,
            onEdit: () => _openForm(_recipes[i]),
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
}

/// Карточка рецепта: всё содержимое видно сразу, без перехода в редактирование.
class _RecipeCard extends StatelessWidget {
  final Recipe recipe;
  final Map<int, Ingredient> ingredientNames;
  final Map<int, String> toolNames;
  final Map<int, String> typeNames;
  final VoidCallback onEdit;

  const _RecipeCard({
    required this.recipe,
    required this.ingredientNames,
    required this.toolNames,
    required this.typeNames,
    required this.onEdit,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ingredients = recipe.ingredients
        .map((ri) {
          final name = ingredientNames[ri.ingredientId]?.name;
          if (name == null) return null;
          return '$name — ${formatQty(ri.qty, ri.unit)}';
        })
        .whereType<String>()
        .toList();
    final tools = recipe.toolIds
        .map((id) => toolNames[id])
        .whereType<String>()
        .toList();
    final types = recipe.typeIds
        .map((id) => typeNames[id])
        .whereType<String>()
        .toList();

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onEdit,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 8, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      recipe.name,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(Icons.edit_outlined, size: 20),
                    tooltip: S.editRecipe,
                    onPressed: onEdit,
                  ),
                ],
              ),
              if (recipe.cookTimeSeconds != null) ...[
                const SizedBox(height: 2),
                Text(
                  '${S.cookTime}: ${formatDuration(recipe.cookTimeSeconds!)}',
                  style: theme.textTheme.bodySmall,
                ),
              ],
              if (ingredients.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(S.ingredients, style: theme.textTheme.labelLarge),
                const SizedBox(height: 4),
                for (final line in ingredients)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 2),
                    child: Text('• $line', style: theme.textTheme.bodyMedium),
                  ),
              ],
              if (tools.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(S.tools, style: theme.textTheme.labelLarge),
                const SizedBox(height: 6),
                _chips(tools),
              ],
              if (types.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(S.dishTypes, style: theme.textTheme.labelLarge),
                const SizedBox(height: 6),
                _chips(types),
              ],
              if (recipe.steps.trim().isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(S.steps, style: theme.textTheme.labelLarge),
                const SizedBox(height: 4),
                Text(recipe.steps.trim(), style: theme.textTheme.bodyMedium),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _chips(List<String> names) => Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (final n in names)
            Chip(
              label: Text(n),
              visualDensity: VisualDensity.compact,
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
        ],
      );
}

/// Форматирует длительность: 1 ч 20 м.
String formatDuration(int seconds) {
  final d = seconds ~/ 86400;
  final h = (seconds % 86400) ~/ 3600;
  final m = (seconds % 3600) ~/ 60;
  final parts = <String>[];
  if (d > 0) parts.add('$d${S.days}');
  if (h > 0) parts.add('$h${S.hours}');
  if (m > 0 || parts.isEmpty) parts.add('$m${S.minutes}');
  return parts.join(' ');
}
