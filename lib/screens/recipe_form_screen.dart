import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../db/database.dart';
import '../logic/units.dart';
import '../models.dart';
import '../strings.dart';
import '../widgets/ingredient_picker.dart';
import '../widgets/karoto_dialog.dart';

/// Форма создания и редактирования пользовательского рецепта.
class RecipeFormScreen extends StatefulWidget {
  final Recipe? recipe;

  const RecipeFormScreen({super.key, this.recipe});

  @override
  State<RecipeFormScreen> createState() => _RecipeFormScreenState();
}

class _IngredientRow {
  Ingredient? ingredient;
  final qtyController = TextEditingController();
  String unit = 'g';
}

class _RecipeFormScreenState extends State<RecipeFormScreen> {
  final _db = AppDatabase.instance;
  final _nameController = TextEditingController();
  final _stepsController = TextEditingController();
  final _daysController = TextEditingController();
  final _hoursController = TextEditingController();
  final _minutesController = TextEditingController();

  final List<_IngredientRow> _rows = [];
  List<Ingredient> _ingredients = [];
  List<Tool> _tools = [];
  List<DishType> _types = [];
  Set<int> _selectedTools = {};
  Set<int> _selectedTypes = {};
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final ingredients = await _db.ingredients();
    final tools = await _db.tools();
    final types = await _db.dishTypes();
    if (!mounted) return;

    final r = widget.recipe;
    if (r != null) {
      _nameController.text = r.name;
      _stepsController.text = r.steps;
      if (r.cookTimeSeconds != null) {
        final total = r.cookTimeSeconds!;
        final d = total ~/ 86400;
        final h = (total % 86400) ~/ 3600;
        final m = (total % 3600) ~/ 60;
        if (d > 0) _daysController.text = d.toString();
        if (h > 0) _hoursController.text = h.toString();
        if (m > 0) _minutesController.text = m.toString();
      }
      _selectedTools = r.toolIds.toSet();
      _selectedTypes = r.typeIds.toSet();
      for (final ri in r.ingredients) {
        final ing = ingredients.where((i) => i.id == ri.ingredientId).firstOrNull;
        if (ing == null) continue;
        final row = _IngredientRow()
          ..ingredient = ing
          ..unit = ri.unit;
        row.qtyController.text = _fmtQty(ri.qty);
        _rows.add(row);
      }
    }
    if (_rows.isEmpty) _rows.add(_IngredientRow());

    setState(() {
      _ingredients = ingredients;
      _tools = tools;
      _types = types;
      _loading = false;
    });
  }

  @override
  void dispose() {
    _nameController.dispose();
    _stepsController.dispose();
    _daysController.dispose();
    _hoursController.dispose();
    _minutesController.dispose();
    for (final r in _rows) {
      r.qtyController.dispose();
    }
    super.dispose();
  }

  Future<void> _pickIngredient(_IngredientRow row) async {
    final used = _rows
        .where((r) => r != row && r.ingredient != null)
        .map((r) => r.ingredient!.id!)
        .toSet();
    final picked = await showDialog<Ingredient>(
      context: context,
      builder: (_) => IngredientPicker(
        ingredients: _ingredients,
        excluded: used,
      ),
    );
    if (picked != null) {
      setState(() {
        row.ingredient = picked;
        row.unit = picked.unit;
      });
    }
  }

  Future<void> _pickTools() async {
    final result = await showDialog<Set<int>>(
      context: context,
      builder: (ctx) => _MultiSelectDialog(
        title: S.pickTools,
        items: {for (final t in _tools) t.id!: t.name},
        selected: _selectedTools,
      ),
    );
    if (result != null) setState(() => _selectedTools = result);
  }

  Future<void> _pickTypes() async {
    final result = await showDialog<Set<int>>(
      context: context,
      builder: (ctx) => _MultiSelectDialog(
        title: S.pickTypes,
        items: {for (final t in _types) t.id!: t.name},
        selected: _selectedTypes,
      ),
    );
    if (result != null) setState(() => _selectedTypes = result);
  }

  /// Собирает время из трёх полей: дни, часы, минуты.
  int? _readCookTime() {
    int? parse(TextEditingController c) {
      final t = c.text.trim();
      if (t.isEmpty) return 0;
      return int.tryParse(t);
    }

    final d = parse(_daysController);
    final h = parse(_hoursController);
    final m = parse(_minutesController);
    if (d == null || h == null || m == null) return null;
    final total = d * 86400 + h * 3600 + m * 60;
    return total == 0 ? null : total;
  }

  Future<void> _confirmDelete() async {
    final recipe = widget.recipe;
    final recipeId = recipe?.id;
    if (recipe == null || recipeId == null) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(recipe.name),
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
    if (ok != true) return;
    await _db.deleteRecipe(recipeId);
    if (!mounted) return;
    Navigator.of(context).pop(true);
  }

  Future<void> _save() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      setState(() => _error = S.required);
      return;
    }
    final ings = <RecipeIngredient>[];
    for (final row in _rows) {
      if (row.ingredient == null) continue;
      final qty = double.tryParse(row.qtyController.text.replaceAll(',', '.'));
      if (qty == null || qty <= 0) {
        setState(() => _error = 'Проверьте количество ингредиентов');
        return;
      }
      ings.add(RecipeIngredient(
        recipeId: widget.recipe?.id ?? 0,
        ingredientId: row.ingredient!.id!,
        // Храним в базовых единицах: 1 кг -> 1000 г, 1 л -> 1000 мл.
        qty: toBase(qty, row.unit),
        unit: baseUnit(row.unit),
      ));
    }

    final recipe = Recipe(
      id: widget.recipe?.id,
      name: name,
      isCustom: true,
      temporary: false,
      cookTimeSeconds: _readCookTime(),
      steps: _stepsController.text.trim(),
      ingredients: ings,
      toolIds: _selectedTools.toList(),
      typeIds: _selectedTypes.toList(),
    );

    await _db.saveRecipe(recipe);
    if (!mounted) return;
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return Scaffold(
        appBar: AppBar(title: const Text(S.newRecipe)),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    final toolNames = _tools
        .where((t) => _selectedTools.contains(t.id))
        .map((t) => t.name)
        .toList();
    final typeNames = _types
        .where((t) => _selectedTypes.contains(t.id))
        .map((t) => t.name)
        .toList();

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.recipe == null ? S.newRecipe : S.editRecipe),
        leading: IconButton(
          icon: const Icon(Icons.close),
          onPressed: () => Navigator.of(context).pop(false),
        ),
        actions: [
          if (widget.recipe != null)
            IconButton(
              icon: const Icon(Icons.delete_outline),
              tooltip: S.delete,
              onPressed: _confirmDelete,
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
        children: [
          TextField(
            controller: _nameController,
            decoration: const InputDecoration(labelText: S.recipeName),
          ),
          const SizedBox(height: 20),
          Text(S.ingredients,
              style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          for (var i = 0; i < _rows.length; i++) _buildRow(i),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => setState(() => _rows.add(_IngredientRow())),
              icon: const Icon(Icons.add),
              label: const Text(S.addIngredientRow),
            ),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: _pickTools,
            icon: const Icon(Icons.handyman_outlined),
            label: Text(toolNames.isEmpty ? S.pickTools : S.pickTools),
          ),
          if (toolNames.isNotEmpty) _tags(toolNames),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: _pickTypes,
            icon: const Icon(Icons.local_dining_outlined),
            label: const Text(S.pickTypes),
          ),
          if (typeNames.isNotEmpty) _tags(typeNames),
          const SizedBox(height: 20),
          Text(S.cookTime, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: _timeField(
                  controller: _daysController,
                  hint: 'дд',
                  label: S.days,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _timeField(
                  controller: _hoursController,
                  hint: 'чч',
                  label: S.hours,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _timeField(
                  controller: _minutesController,
                  hint: 'мм',
                  label: S.minutes,
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          TextField(
            controller: _stepsController,
            minLines: 5,
            maxLines: null,
            decoration: const InputDecoration(labelText: S.steps),
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(_error!, style: const TextStyle(color: Colors.red)),
          ],
          const SizedBox(height: 24),
          FilledButton(onPressed: _save, child: const Text(S.save)),
        ],
      ),
    );
  }

  Widget _buildRow(int index) {
    final row = _rows[index];
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 3,
            child: InkWell(
              onTap: () => _pickIngredient(row),
              child: InputDecorator(
                decoration: const InputDecoration(),
                child: Text(
                  row.ingredient?.name ?? S.ingredient,
                  overflow: TextOverflow.ellipsis,
                  style: row.ingredient == null
                      ? TextStyle(
                          color: Theme.of(context)
                              .hintColor
                              .withValues(alpha: 0.7),
                        )
                      : null,
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 2,
            child: TextField(
              controller: row.qtyController,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(
                labelText: S.amountShort,
                floatingLabelBehavior: FloatingLabelBehavior.always,
              ),
            ),
          ),
          const SizedBox(width: 8),
          DropdownButton<String>(
            value: row.unit,
            items: unitOptions.entries
                .map((e) =>
                    DropdownMenuItem(value: e.key, child: Text(e.value)))
                .toList(),
            onChanged: (v) => setState(() => row.unit = v ?? row.unit),
          ),
          IconButton(
            icon: const Icon(Icons.delete_outline),
            tooltip: S.delete,
            onPressed: _rows.length == 1
                ? null
                : () => setState(() {
                      _rows.removeAt(index).qtyController.dispose();
                    }),
          ),
        ],
      ),
    );
  }

    Widget _timeField({
    required TextEditingController controller,
    required String hint,
    required String label,
  }) {
    return TextField(
      controller: controller,
      keyboardType: TextInputType.number,
      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
      decoration: InputDecoration(
        hintText: hint,
        labelText: label,
        floatingLabelBehavior: FloatingLabelBehavior.always,
      ),
    );
  }

  Widget _tags(List<String> names) {
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (final n in names)
            Chip(
              label: Text(n),
              visualDensity: VisualDensity.compact,
            ),
        ],
      ),
    );
  }
}

class _MultiSelectDialog extends StatefulWidget {
  final String title;
  final Map<int, String> items;
  final Set<int> selected;

  const _MultiSelectDialog({
    required this.title,
    required this.items,
    required this.selected,
  });

  @override
  State<_MultiSelectDialog> createState() => _MultiSelectDialogState();
}

class _MultiSelectDialogState extends State<_MultiSelectDialog> {
  late final Set<int> _selected = {...widget.selected};

  @override
  Widget build(BuildContext context) {
    return KarotoDialog(
      title: widget.title,
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text(S.cancel),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_selected),
          child: const Text(S.ok),
        ),
      ],
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.symmetric(vertical: 8),
        children: [
          for (final entry in widget.items.entries)
            CheckboxListTile(
              title: Text(entry.value),
              value: _selected.contains(entry.key),
              onChanged: (v) => setState(() {
                if (v == true) {
                  _selected.add(entry.key);
                } else {
                  _selected.remove(entry.key);
                }
              }),
            ),
        ],
      ),
    );
  }
}

String _fmtQty(double q) =>
    q == q.roundToDouble() ? q.toInt().toString() : q.toString();
