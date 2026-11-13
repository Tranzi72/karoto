import '../models.dart';
import 'units.dart';

/// Логика подбора рецептов.
///
/// Правила из спецификации:
/// 1. Рецепт, требующий инструмент, которого нет в инвентаре, не показывается
///    никогда — даже при 100% совпадении продуктов.
/// 2. Совпадение считается по наличию ингредиентов в холодильнике.
/// 3. Результаты ниже порога пользователя отбрасываются.
/// 4. Рецепты с продуктами, срок которых скоро истекает, идут первыми.
class RecipeSearch {
  /// Возвращает отсортированный список результатов.
  static List<SearchResult> run({
    required List<Recipe> recipes,
    required List<FridgeItem> fridge,
    required Set<int> ownedToolIds,
    required double minMatchPercent, // 20..90
    required Set<int> typeFilter, // пусто = все типы
    required Map<int, Ingredient> ingredientById,
  }) {
    // Какие ингредиенты есть в холодильнике и какие скоро истекают.
    final available = <int>{};
    final expiring = <int>{};
    for (final item in fridge) {
      available.add(item.ingredientId);
      if (item.isExpiringSoon) expiring.add(item.ingredientId);
    }

    final results = <SearchResult>[];

    for (final recipe in recipes) {
      // Фильтр по инвентарю — жёсткий.
      final missingTool =
          recipe.toolIds.any((id) => !ownedToolIds.contains(id));
      if (missingTool) continue;

      // Фильтр по типу блюда.
      if (typeFilter.isNotEmpty &&
          !recipe.typeIds.any(typeFilter.contains)) {
        continue;
      }

      if (recipe.ingredients.isEmpty) continue;

      final missing = <Ingredient>[];
      var have = 0;
      var usesExpiring = false;
      for (final ri in recipe.ingredients) {
        if (available.contains(ri.ingredientId)) {
          have++;
          if (expiring.contains(ri.ingredientId)) usesExpiring = true;
        } else {
          final ing = ingredientById[ri.ingredientId];
          if (ing != null) missing.add(ing);
        }
      }

      final percent = have / recipe.ingredients.length * 100;
      if (percent + 1e-9 < minMatchPercent) continue;

      results.add(SearchResult(
        recipe: recipe,
        matchPercent: percent,
        missing: missing,
        usesExpiring: usesExpiring,
      ));
    }

    results.sort(_compare);
    return results;
  }

  /// Раскладывает ингредиенты рецепта по доступности для карточки рецепта.
  ///
  /// - зелёный: продукта достаточно;
  /// - оранжевый: продукт есть, но мало или в другой системе измерения;
  /// - красный: продукта нет.
  ///
  /// Ложки (ст. л./ч. л.) несоизмеримы ни с чем, поэтому для них достаточно
  /// самого факта наличия продукта в холодильнике.
  static List<IngredientLine> lines({
    required Recipe recipe,
    required List<FridgeItem> fridge,
    required Map<int, Ingredient> ingredientById,
  }) {
    // Суммарное количество по каждому продукту в базовых единицах.
    final totals = <int, double>{};
    final units = <int, String>{};
    final present = <int>{};
    for (final item in fridge) {
      present.add(item.ingredientId);
      final base = baseUnit(item.unit);
      final existingUnit = units[item.ingredientId];
      if (existingUnit == null) {
        units[item.ingredientId] = base;
        totals[item.ingredientId] = item.qty;
      } else if (existingUnit == base) {
        totals[item.ingredientId] = (totals[item.ingredientId] ?? 0) + item.qty;
      } else {
        // Разные системы измерения у одного продукта — считаем, что
        // количество неизвестно, но продукт есть.
        totals[item.ingredientId] = -1;
      }
    }

    return [
      for (final ri in recipe.ingredients)
        IngredientLine(
          ingredient: ingredientById[ri.ingredientId] ??
              Ingredient(
                id: ri.ingredientId,
                name: '—',
                unit: ri.unit,
                affordability: 5,
              ),
          qty: ri.qty,
          unit: ri.unit,
          availability: _availability(
            ri: ri,
            present: present,
            totals: totals,
            units: units,
          ),
        ),
    ];
  }

  static IngredientAvailability _availability({
    required RecipeIngredient ri,
    required Set<int> present,
    required Map<int, double> totals,
    required Map<int, String> units,
  }) {
    if (!present.contains(ri.ingredientId)) {
      return IngredientAvailability.missing;
    }
    // Ложки: достаточно факта наличия.
    if (ri.unit == 'tbsp' || ri.unit == 'tsp') {
      return IngredientAvailability.have;
    }
    final total = totals[ri.ingredientId];
    final fridgeUnit = units[ri.ingredientId];
    if (total == null || total < 0) {
      // Смешанные единицы — точное количество неизвестно.
      return IngredientAvailability.partial;
    }
    final recipeBase = baseUnit(ri.unit);
    if (fridgeUnit != recipeBase) {
      // Разные системы измерения (например, штуки против граммов).
      return IngredientAvailability.partial;
    }
    final needed = toBase(ri.qty, ri.unit);
    return total + 1e-9 >= needed
        ? IngredientAvailability.have
        : IngredientAvailability.partial;
  }

  static int _compare(SearchResult a, SearchResult b) {
    // 1. Скоропортящиеся продукты — абсолютный приоритет.
    if (a.usesExpiring != b.usesExpiring) {
      return a.usesExpiring ? -1 : 1;
    }
    // 2. Совпадение по убыванию.
    final byMatch = b.matchPercent.compareTo(a.matchPercent);
    if (byMatch != 0) return byMatch;

    // 3. При равном совпадении: 100% — по алфавиту.
    if ((a.matchPercent - 100).abs() < 1e-9) {
      return a.recipe.name.toLowerCase().compareTo(b.recipe.name.toLowerCase());
    }

    // 4. Иначе — сначала более дешёвые недостающие продукты.
    final byCost = a.missingAffordability.compareTo(b.missingAffordability);
    if (byCost != 0) return byCost;

    // 5. Затем по алфавиту.
    return a.recipe.name.toLowerCase().compareTo(b.recipe.name.toLowerCase());
  }
}
