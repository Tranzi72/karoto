import 'package:flutter/material.dart';

import '../models.dart';
import '../strings.dart';
import 'karoto_dialog.dart';

export '../logic/units.dart' show unitOptions, unitLabel;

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

    return KarotoDialog(
      title: widget.title,
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text(S.cancel),
        ),
      ],
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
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
            Flexible(
              child: list.isEmpty
                  ? const Padding(
                      padding: EdgeInsets.all(24),
                      child: Text('Ничего не найдено'),
                    )
                  : ListView.builder(
                      shrinkWrap: true,
                      itemCount: list.length,
                      itemBuilder: (context, i) {
                        final ing = list[i];
                        return ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(ing.name),
                          onTap: () => Navigator.of(context).pop(ing),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

