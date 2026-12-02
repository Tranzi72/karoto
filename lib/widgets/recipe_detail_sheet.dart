import 'package:flutter/material.dart';

import '../logic/units.dart';
import '../models.dart';
import '../strings.dart';

/// Общая карточка рецепта: цветная шапка с названием и всё содержимое.
/// Используется в базе рецептов и в результатах поиска.
class RecipeDetailSheet extends StatelessWidget {
  final Recipe recipe;
  final Map<int, String> toolNames;
  final Map<int, String> typeNames;

  /// Строки ингредиентов с рассчитанной доступностью.
  /// Если null — ингредиенты показываются без цветовой разметки.
  final List<IngredientLine>? lines;

  /// Справочник ингредиентов для показа названий, когда [lines] нет
  /// (например, в базе рецептов).
  final Map<int, Ingredient> ingredientNames;

  const RecipeDetailSheet({
    super.key,
    required this.recipe,
    required this.toolNames,
    required this.typeNames,
    this.lines,
    this.ingredientNames = const {},
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = theme.colorScheme.primary;
    // Нижний отступ учитывает системную панель навигации: без него
    // последние шаги рецепта уходят под неё и не прокручиваются в видимую зону.
    final bottomInset = MediaQuery.viewPaddingOf(context).bottom;

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.8,
      maxChildSize: 0.95,
      builder: (context, controller) => Material(
        // Карточка должна быть непрозрачной: под ней затемнённый фон,
        // и без собственной заливки текст читается поверх него.
        color: theme.scaffoldBackgroundColor,
        clipBehavior: Clip.antiAlias,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
        child: Column(
          children: [
            Container(
              width: double.infinity,
              color: accent,
              padding: const EdgeInsets.fromLTRB(20, 16, 8, 16),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      recipe.name,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  if (recipe.temporary)
                    Container(
                      margin: const EdgeInsets.only(right: 4),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.22),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: const Text(
                        S.temporaryRecipe,
                        style: TextStyle(color: Colors.white, fontSize: 10),
                      ),
                    ),
                  IconButton(
                    icon: const Icon(Icons.close, color: Colors.white),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Scrollbar(
                controller: controller,
                child: ListView(
                  controller: controller,
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: EdgeInsets.fromLTRB(20, 16, 20, 32 + bottomInset),
                  children: [
                    if (recipe.cookTimeSeconds != null) ...[
                      _section(theme, S.cookTime),
                      Text(formatDuration(recipe.cookTimeSeconds!)),
                      const SizedBox(height: 16),
                    ],
                    _section(theme, S.ingredients),
                    const SizedBox(height: 4),
                    if (lines != null)
                      for (final line in lines!) _ingredientRow(context, line)
                    else
                      for (final ri in recipe.ingredients)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 3),
                          child: Text(_plainLine(ri)),
                        ),
                    if (recipe.toolIds.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      _section(theme, S.tools),
                      const SizedBox(height: 6),
                      _chips([
                        for (final id in recipe.toolIds) toolNames[id] ?? '—',
                      ]),
                    ],
                    if (recipe.typeIds.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      _section(theme, S.dishTypes),
                      const SizedBox(height: 6),
                      _chips([
                        for (final id in recipe.typeIds) typeNames[id] ?? '—',
                      ]),
                    ],
                    const SizedBox(height: 16),
                    _section(theme, S.steps),
                    const SizedBox(height: 4),
                    Text(
                      recipe.steps.trim().isEmpty ? S.noSteps : recipe.steps,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _ingredientRow(BuildContext context, IngredientLine line) {
    final theme = Theme.of(context);
    final color = switch (line.availability) {
      IngredientAvailability.have => Colors.green.shade700,
      IngredientAvailability.partial => Colors.orange.shade800,
      IngredientAvailability.missing => Colors.red.shade700,
    };
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 3, right: 8),
            child: Icon(Icons.circle, size: 9, color: color),
          ),
          Expanded(
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(text: '${line.ingredient.name} — '),
                  TextSpan(
                    text: formatQty(line.qty, line.unit),
                    style: TextStyle(color: color, fontWeight: FontWeight.w600),
                  ),
                ],
              ),
              style: theme.textTheme.bodyMedium,
            ),
          ),
        ],
      ),
    );
  }

  String _plainLine(RecipeIngredient ri) {
    final qty = formatQty(ri.qty, ri.unit);
    final name = ingredientNames[ri.ingredientId]?.name;
    return name == null ? '• $qty' : '• $name — $qty';
  }

  Widget _section(ThemeData theme, String title) =>
      Text(title, style: theme.textTheme.titleMedium);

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
