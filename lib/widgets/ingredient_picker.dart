import 'package:flutter/material.dart';

import '../models.dart';
import '../strings.dart';

/// Диалог выбора ингредиента с поиском по подстроке.
class IngredientPicker extends StatefulWidget {
  final List<Ingredient> ingredients;
  final Set<int> excluded;
  final String title;

  const IngredientPicker({
    super.key,
    required this.ingredients,
    this.excluded = const {},
    this.title = 'Выбор ингредиента',
  });

  @override
  State<IngredientPicker> createState() => _IngredientPickerState();
}

class _IngredientPickerState extends State<IngredientPicker> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final list = widget.ingredients
        .where((i) => !widget.excluded.contains(i.id))
        .where((i) =>
            _query.isEmpty ||
            i.name.toLowerCase().contains(_query.toLowerCase()))
        .toList();

    return AlertDialog(
      title: Text(widget.title),
      content: SizedBox(
        width: double.maxFinite,
        height: 400,
        child: Column(
          children: [
            TextField(
              autofocus: true,
              decoration: const InputDecoration(
                hintText: 'Поиск',
                prefixIcon: Icon(Icons.search),
              ),
              onChanged: (v) => setState(() => _query = v),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: list.isEmpty
                  ? const Center(child: Text('Ничего не найдено'))
                  : ListView.builder(
                      itemCount: list.length,
                      itemBuilder: (context, i) {
                        final ing = list[i];
                        return ListTile(
                          title: Text(ing.name),
                          subtitle: Text('${_unitLabel(ing.unit)} · '
                              'доступность ${ing.affordability}'),
                          onTap: () => Navigator.of(context).pop(ing),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text(S.cancel),
        ),
      ],
    );
  }
}

String _unitLabel(String unit) => switch (unit) {
      'g' => 'г',
      'ml' => 'мл',
      'piece' => 'шт',
      _ => unit,
    };

String unitLabel(String unit) => _unitLabel(unit);

const unitOptions = <String, String>{
  'g': 'г',
  'ml': 'мл',
  'piece': 'шт',
};
