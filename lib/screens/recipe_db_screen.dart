import 'package:flutter/material.dart';

import '../db/database.dart';
import '../models.dart';
import '../strings.dart';
import '../widgets/ingredient_picker.dart';

class RecipeDbScreen extends StatefulWidget {
  const RecipeDbScreen({super.key});

  @override
  State<RecipeDbScreen> createState() => _RecipeDbScreenState();
}

class _RecipeDbScreenState extends State<RecipeDbScreen> {
  final _db = AppDatabase.instance;
  List<Recipe> _recipes = [];
  Map<int, Ingredient> _ingredients = {};
  Map<int, String> _tools = {};
  Map<int, String> _types = {};
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final recipes = await _db.recipes(custom: false);
    final ingredients = await _db.ingredients();
    final tools = await _db.tools();
    final types = await _db.dishTypes();
    if (!mounted) return;
    setState(() {
      _recipes = recipes;
      _ingredients = {for (final i in ingredients) i.id!: i};
      _tools = {for (final t in tools) t.id!: t.name};
      _types = {for (final t in types) t.id!: t.name};
      _loading = false;
    });
  }

  void _show(Recipe recipe) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.75,
        maxChildSize: 0.95,
        builder: (context, controller) => ListView(
          controller: controller,
          padding: const EdgeInsets.all(20),
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    recipe.name,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                if (recipe.temporary)
                  Chip(
                    label: const Text(S.temporaryRecipe,
                        style: TextStyle(fontSize: 11)),
                    visualDensity: VisualDensity.compact,
                  ),
              ],
            ),
            const SizedBox(height: 8),
            if (recipe.cookTimeSeconds != null)
              Text('${S.cookTime}: ${_fmtTime(recipe.cookTimeSeconds!)}'),
            const SizedBox(height: 16),
            Text(S.ingredients,
                style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            for (final ri in recipe.ingredients)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Text(
                  '• ${_ingredients[ri.ingredientId]?.name ?? '—'} — '
                  '${_fmtQty(ri.qty)} ${unitLabel(ri.unit)}',
                ),
              ),
            const SizedBox(height: 16),
            if (recipe.toolIds.isNotEmpty) ...[
              Text(S.tools, style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final id in recipe.toolIds)
                    Chip(
                      label: Text(_tools[id] ?? '—'),
                      visualDensity: VisualDensity.compact,
                    ),
                ],
              ),
              const SizedBox(height: 16),
            ],
            if (recipe.typeIds.isNotEmpty) ...[
              Text(S.dishTypes,
                  style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final id in recipe.typeIds)
                    Chip(
                      label: Text(_types[id] ?? '—'),
                      visualDensity: VisualDensity.compact,
                    ),
                ],
              ),
              const SizedBox(height: 16),
            ],
            Text(S.steps, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            Text(recipe.steps.isEmpty ? S.noSteps : recipe.steps),
            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_recipes.isEmpty) {
      return const Center(child: Text(S.dbEmpty));
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 96),
      itemCount: _recipes.length,
      separatorBuilder: (_, _) => const Divider(height: 1),
      itemBuilder: (context, i) {
        final r = _recipes[i];
        return ListTile(
          title: Row(
            children: [
              Expanded(child: Text(r.name)),
              if (r.temporary)
                Container(
                  margin: const EdgeInsets.only(left: 8),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: Colors.amber.withValues(alpha: 0.25),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: const Text(S.temporaryRecipe,
                      style: TextStyle(fontSize: 10)),
                ),
            ],
          ),
          subtitle: Text('${r.ingredients.length} ингр.'),
          onTap: () => _show(r),
        );
      },
    );
  }
}

String _fmtQty(double q) =>
    q == q.roundToDouble() ? q.toInt().toString() : q.toString();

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
