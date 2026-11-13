import 'package:flutter/material.dart';

import '../db/database.dart';
import '../logic/search.dart';
import '../models.dart';
import '../strings.dart';
import '../widgets/recipe_detail_sheet.dart';

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final _db = AppDatabase.instance;

  double _minMatch = 50;
  final Set<int> _typeFilter = {};
  List<DishType> _types = [];
  List<SearchResult>? _results;
  bool _loading = true;

  // Данные для карточки рецепта.
  List<FridgeItem> _fridge = [];
  Map<int, Ingredient> _ingredients = {};
  Map<int, String> _tools = {};
  Map<int, String> _typesById = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final types = await _db.dishTypes();
    if (!mounted) return;
    setState(() {
      _types = types;
      _loading = false;
    });
  }

  Future<void> _search() async {
    setState(() => _loading = true);
    final recipes = await _db.recipes();
    final fridge = await _db.fridgeItems();
    final owned = await _db.ownedTools();
    final ingredients = await _db.ingredients();
    final tools = await _db.tools();
    final types = await _db.dishTypes();
    final byId = {for (final i in ingredients) i.id!: i};

    final results = RecipeSearch.run(
      recipes: recipes,
      fridge: fridge,
      ownedToolIds: owned,
      minMatchPercent: _minMatch,
      typeFilter: _typeFilter,
      ingredientById: byId,
    );
    if (!mounted) return;
    setState(() {
      _results = results;
      _fridge = fridge;
      _ingredients = byId;
      _tools = {for (final t in tools) t.id!: t.name};
      _typesById = {for (final t in types) t.id!: t.name};
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_results == null) {
      return _buildForm();
    }
    return _buildResults();
  }

  Widget _buildForm() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 96),
      children: [
        Text(S.searchHint, style: Theme.of(context).textTheme.bodySmall),
        const SizedBox(height: 24),
        Text('${S.minMatch}: ${_minMatch.round()}%',
            style: Theme.of(context).textTheme.titleMedium),
        Slider(
          value: _minMatch,
          min: 20,
          max: 90,
          divisions: 14,
          label: '${_minMatch.round()}%',
          onChanged: (v) => setState(() => _minMatch = v),
        ),
        const SizedBox(height: 16),
        Text(S.dishTypes, style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final t in _types)
              FilterChip(
                label: Text(t.name),
                selected: _typeFilter.contains(t.id),
                onSelected: (v) => setState(() {
                  if (v) {
                    _typeFilter.add(t.id!);
                  } else {
                    _typeFilter.remove(t.id);
                  }
                }),
              ),
          ],
        ),
        const SizedBox(height: 32),
        FilledButton(
          onPressed: _search,
          child: const Text(S.startSearch),
        ),
      ],
    );
  }

  Widget _buildResults() {
    final results = _results!;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  '${S.results}: ${results.length}',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              TextButton.icon(
                onPressed: () => setState(() => _results = null),
                icon: const Icon(Icons.tune, size: 18),
                label: const Text('Фильтры'),
              ),
            ],
          ),
        ),
        Expanded(
          child: results.isEmpty
              ? const Center(
                  child: Padding(
                    padding: EdgeInsets.all(32),
                    child: Text(S.noResults, textAlign: TextAlign.center),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.only(bottom: 96),
                  itemCount: results.length,
                  itemBuilder: (context, i) {
                    final r = results[i];
                    final showHeader = r.usesExpiring &&
                        (i == 0 || !results[i - 1].usesExpiring);
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (showHeader)
                          Container(
                            margin: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 8),
                            decoration: BoxDecoration(
                              color: Colors.orange.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Text(
                              S.usesExpiring,
                              style: TextStyle(fontWeight: FontWeight.w600),
                            ),
                          ),
                        ListTile(
                          title: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(child: Text(r.recipe.name)),
                              const SizedBox(width: 12),
                              Text(
                                '${r.matchPercent.round()}%',
                                style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  color: Theme.of(context).colorScheme.primary,
                                ),
                              ),
                            ],
                          ),
                          subtitle: r.missing.isEmpty
                              ? null
                              : Text(
                                  '${S.missing}: '
                                  '${r.missing.map((m) => m.name).join(', ')}',
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                          onTap: () => _showRecipe(r),
                        ),
                        const Divider(height: 1),
                      ],
                    );
                  },
                ),
        ),
      ],
    );
  }

  void _showRecipe(SearchResult result) {
    final lines = RecipeSearch.lines(
      recipe: result.recipe,
      fridge: _fridge,
      ingredientById: _ingredients,
    );
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => RecipeDetailSheet(
        recipe: result.recipe,
        toolNames: _tools,
        typeNames: _typesById,
        lines: lines,
      ),
    );
  }
}
