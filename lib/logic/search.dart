import '../models.dart';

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
    final byCost =
        a.missingAffordability.compareTo(b.missingAffordability);
    if (byCost != 0) return byCost;

    // 5. Затем по алфавиту.
    return a.recipe.name.toLowerCase().compareTo(b.recipe.name.toLowerCase());
  }
}
