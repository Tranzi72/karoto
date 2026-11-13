import 'package:flutter/material.dart';

import '../db/database.dart';
import '../models.dart';
import '../strings.dart';
import '../theme.dart';
import '../widgets/ingredient_picker.dart';
import '../widgets/affordability_icons.dart';
import '../widgets/karoto_dialog.dart';

class SettingsScreen extends StatefulWidget {
  final Color accent;
  final String background;
  final ValueChanged<Color> onAccentChanged;
  final ValueChanged<String> onBackgroundChanged;

  const SettingsScreen({
    super.key,
    required this.accent,
    required this.background,
    required this.onAccentChanged,
    required this.onBackgroundChanged,
  });

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _db = AppDatabase.instance;
  List<Ingredient> _ingredients = [];
  List<Tool> _tools = [];
  List<DishType> _types = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final i = await _db.ingredients();
    final t = await _db.tools();
    final d = await _db.dishTypes();
    if (!mounted) return;
    setState(() {
      _ingredients = i;
      _tools = t;
      _types = d;
      _loading = false;
    });
  }

  Future<void> _addIngredient() async {
    final nameController = TextEditingController();
    var unit = 'g';
    var affordability = 5.0;
    String? error;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => KarotoDialog(
          title: S.newIngredient,
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text(S.cancel),
            ),
            FilledButton(
              onPressed: () {
                if (nameController.text.trim().isEmpty) {
                  setLocal(() => error = S.required);
                  return;
                }
                Navigator.of(ctx).pop(true);
              },
              child: const Text(S.save),
            ),
          ],
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: nameController,
                  autofocus: true,
                  decoration: const InputDecoration(labelText: S.name),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    const Text('${S.unit}: '),
                    const SizedBox(width: 12),
                    DropdownButton<String>(
                      value: unit,
                      items: unitOptions.entries
                          .map(
                            (e) => DropdownMenuItem(
                              value: e.key,
                              child: Text(e.value),
                            ),
                          )
                          .toList(),
                      onChanged: (v) => setLocal(() => unit = v ?? unit),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                Text(
                  '${S.affordability}: ${affordability.round()}',
                  style: Theme.of(ctx).textTheme.titleSmall,
                ),
                Row(
                  children: [
                    const CarrotIcon(size: 20),
                    Expanded(
                      child: Slider(
                        value: affordability,
                        min: 1,
                        max: 10,
                        divisions: 9,
                        label: affordability.round().toString(),
                        onChanged: (v) => setLocal(() => affordability = v),
                      ),
                    ),
                    const SteakIcon(size: 20),
                  ],
                ),
                if (error != null)
                  Text(
                    error!,
                    style: TextStyle(
                      color: Theme.of(ctx).colorScheme.error,
                      fontSize: 12,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );

    if (ok != true) return;
    final name = nameController.text.trim();
    if (name.isEmpty) return;
    try {
      await _db.insertIngredient(
        Ingredient(
          name: name,
          unit: unit,
          affordability: affordability.round(),
          isCustom: true,
        ),
      );
    } catch (_) {
      _snack('Такой ингредиент уже есть');
    }
    await _load();
  }

  Future<void> _addNamed({
    required String title,
    required Future<int> Function(String) insert,
  }) async {
    final controller = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => KarotoDialog(
        title: title,
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text(S.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text(S.save),
          ),
        ],
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
          child: TextField(
            controller: controller,
            autofocus: true,
            decoration: const InputDecoration(labelText: S.name),
          ),
        ),
      ),
    );
    if (ok != true) return;
    final name = controller.text.trim();
    if (name.isEmpty) return;
    try {
      await insert(name);
    } catch (_) {
      _snack('Такая запись уже есть');
    }
    await _load();
  }

  void _snack(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    final customIngredients = _ingredients.where((i) => i.isCustom).toList();
    final customTools = _tools.where((t) => t.isCustom).toList();
    final customTypes = _types.where((t) => t.isCustom).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
      children: [
        _section(S.accentColor),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final c in _accentChoices)
              GestureDetector(
                onTap: () => widget.onAccentChanged(c),
                child: Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: c,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: widget.accent.toARGB32() == c.toARGB32()
                          ? Colors.black
                          : Colors.transparent,
                      width: 3,
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 24),
        _section(S.background),
        Wrap(
          spacing: 8,
          children: [
            for (final entry in KarotoTheme.backgroundStyles.entries)
              ChoiceChip(
                label: Text(entry.value),
                selected: widget.background == entry.key,
                onSelected: (_) => widget.onBackgroundChanged(entry.key),
              ),
          ],
        ),
        const SizedBox(height: 24),
        _section(S.customIngredients),
        for (final i in customIngredients)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(i.name),
            subtitle: Text(
              '${unitLabel(i.unit)} · ${S.affordability} ${i.affordability}',
            ),
            trailing: IconButton(
              icon: const Icon(Icons.delete_outline),
              onPressed: () async {
                await _db.deleteIngredient(i.id!);
                await _load();
              },
            ),
          ),
        TextButton.icon(
          onPressed: _addIngredient,
          icon: const Icon(Icons.add),
          label: const Text(S.newIngredient),
        ),
        const SizedBox(height: 16),
        _section(S.customTools),
        for (final t in customTools)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(t.name),
            trailing: IconButton(
              icon: const Icon(Icons.delete_outline),
              onPressed: () async {
                await _db.deleteTool(t.id!);
                await _load();
              },
            ),
          ),
        TextButton.icon(
          onPressed: () => _addNamed(
            title: S.newTool,
            insert: (name) => _db.insertTool(Tool(name: name, isCustom: true)),
          ),
          icon: const Icon(Icons.add),
          label: const Text(S.newTool),
        ),
        const SizedBox(height: 16),
        _section(S.customTypes),
        for (final t in customTypes)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(t.name),
            trailing: IconButton(
              icon: const Icon(Icons.delete_outline),
              onPressed: () async {
                await _db.deleteDishType(t.id!);
                await _load();
              },
            ),
          ),
        TextButton.icon(
          onPressed: () => _addNamed(
            title: S.newType,
            insert: (name) =>
                _db.insertDishType(DishType(name: name, isCustom: true)),
          ),
          icon: const Icon(Icons.add),
          label: const Text(S.newType),
        ),
        const SizedBox(height: 24),
        _section(S.notifications),
        Text(S.notificationsHint, style: Theme.of(context).textTheme.bodySmall),
        const SizedBox(height: 24),
        _section(S.about),
        Text(S.aboutText, style: Theme.of(context).textTheme.bodySmall),
      ],
    );
  }

  Widget _section(String title) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Text(title, style: Theme.of(context).textTheme.titleMedium),
  );

  static const _accentChoices = <Color>[
    KarotoTheme.deepSeaBlue,
    Color(0xFF2E7D32),
    Color(0xFF6A1B9A),
    Color(0xFFB71C1C),
    Color(0xFF37474F),
    Color(0xFF00695C),
    Color(0xFFEF6C00),
  ];
}
