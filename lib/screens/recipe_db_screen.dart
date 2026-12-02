import 'package:flutter/material.dart';

import '../db/database.dart';
import '../models.dart';
import '../strings.dart';
import '../widgets/recipe_detail_sheet.dart';

class RecipeDbScreen extends StatefulWidget {
  const RecipeDbScreen({super.key});

  @override
  State<RecipeDbScreen> createState() => _RecipeDbScreenState();
}

class _RecipeDbScreenState extends State<RecipeDbScreen> {
  final _db = AppDatabase.instance;
  List<Recipe> _recipes = [];
  Map<int, String> _tools = {};
  Map<int, String> _types = {};
  Map<int, Ingredient> _ingredients = {};
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final recipes = await _db.recipes(custom: false);
    final tools = await _db.tools();
    final types = await _db.dishTypes();
    final ingredients = await _db.ingredients();
    if (!mounted) return;
    setState(() {
      _recipes = recipes;
      _tools = {for (final t in tools) t.id!: t.name};
      _types = {for (final t in types) t.id!: t.name};
      _ingredients = {for (final i in ingredients) i.id!: i};
      _loading = false;
    });
  }

  void _show(Recipe recipe) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => RecipeDetailSheet(
        recipe: recipe,
        toolNames: _tools,
        typeNames: _types,
        ingredientNames: _ingredients,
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
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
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
          subtitle: Text('${r.ingredients.length} ингр.'),
          onTap: () => _show(r),
        );
      },
    );
  }
}
