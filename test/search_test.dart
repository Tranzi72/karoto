import 'package:flutter_test/flutter_test.dart';
import 'package:karoto/logic/search.dart';
import 'package:karoto/models.dart';

Ingredient ing(int id, String name, int aff) =>
    Ingredient(id: id, name: name, unit: 'g', affordability: aff);

Recipe recipe(
  int id,
  String name, {
  required List<int> ingIds,
  List<int> tools = const [],
  List<int> types = const [],
}) =>
    Recipe(
      id: id,
      name: name,
      isCustom: false,
      ingredients: [
        for (final i in ingIds)
          RecipeIngredient(
            recipeId: id,
            ingredientId: i,
            qty: 100,
            unit: 'g',
          ),
      ],
      toolIds: tools,
      typeIds: types,
    );

FridgeItem fridge(int ingId, {DateTime? expires, DateTime? added}) => FridgeItem(
      ingredientId: ingId,
      qty: 1,
      unit: 'g',
      expiresOn: expires,
      addedOn: added ?? DateTime.now(),
    );

void main() {
  final ingredients = {
    1: ing(1, 'Морковь', 1),
    2: ing(2, 'Говядина', 10),
    3: ing(3, 'Лук', 1),
  };

  List<SearchResult> run({
    required List<Recipe> recipes,
    required List<FridgeItem> fridgeItems,
    Set<int> owned = const {10, 11},
    double min = 20,
    Set<int> types = const {},
  }) =>
      RecipeSearch.run(
        recipes: recipes,
        fridge: fridgeItems,
        ownedToolIds: owned,
        minMatchPercent: min,
        typeFilter: types,
        ingredientById: ingredients,
      );

  test('рецепт с отсутствующим инструментом не показывается даже при 100%', () {
    final r = recipe(1, 'Требует блендер', ingIds: [1], tools: [99]);
    final results = run(
      recipes: [r],
      fridgeItems: [fridge(1)],
    );
    expect(results, isEmpty);
  });

  test('совпадение считается по наличию ингредиентов', () {
    final r = recipe(1, 'Два из трёх', ingIds: [1, 2, 3]);
    final results = run(
      recipes: [r],
      fridgeItems: [fridge(1), fridge(2)],
      min: 20,
    );
    expect(results, hasLength(1));
    expect(results.first.matchPercent, closeTo(66.67, 0.1));
  });

  test('порог отсекает слабые совпадения', () {
    final r = recipe(1, 'Один из трёх', ingIds: [1, 2, 3]);
    expect(run(recipes: [r], fridgeItems: [fridge(1)], min: 50), isEmpty);
    expect(run(recipes: [r], fridgeItems: [fridge(1)], min: 20), hasLength(1));
  });

  test('скоропортящийся продукт даёт абсолютный приоритет', () {
    final soon = recipe(1, 'А-рецепт', ingIds: [1]);
    final fresh = recipe(2, 'Б-рецепт', ingIds: [1, 2]);
    final results = run(
      recipes: [soon, fresh],
      fridgeItems: [
        fridge(1,
            expires: DateTime.now().add(const Duration(days: 1)),
            added: DateTime.now().subtract(const Duration(days: 10))),
        fridge(2),
      ],
    );
    expect(results.first.recipe.name, 'А-рецепт');
    expect(results.first.usesExpiring, isTrue);
  });

  test('при 100% совпадении сортировка по алфавиту', () {
    final b = recipe(1, 'Блюдо Б', ingIds: [1]);
    final a = recipe(2, 'Блюдо А', ingIds: [1]);
    final results = run(recipes: [b, a], fridgeItems: [fridge(1)]);
    expect(results.map((r) => r.recipe.name).toList(), ['Блюдо А', 'Блюдо Б']);
  });

  test('при равном совпадении дешёвые недостающие продукты идут первыми', () {
    final cheapMissing = recipe(1, 'Не хватает лука', ingIds: [1, 3]);
    final priceyMissing = recipe(2, 'Не хватает говядины', ingIds: [1, 2]);
    final results = run(
      recipes: [priceyMissing, cheapMissing],
      fridgeItems: [fridge(1)],
    );
    expect(results.first.recipe.name, 'Не хватает лука');
  });

  test('фильтр по типу блюда', () {
    final soup = recipe(1, 'Суп', ingIds: [1], types: [5]);
    final salad = recipe(2, 'Салат', ingIds: [1], types: [6]);
    final results = run(
      recipes: [soup, salad],
      fridgeItems: [fridge(1)],
      types: {6},
    );
    expect(results.map((r) => r.recipe.name).toList(), ['Салат']);
  });

  group('срок годности', () {
    test('порог — 10% срока хранения', () {
      final item = FridgeItem(
        ingredientId: 1,
        qty: 1,
        unit: 'g',
        addedOn: DateTime.now().subtract(const Duration(days: 90)),
        expiresOn: DateTime.now().add(const Duration(days: 10)),
      );
      // срок хранения 100 дней, 10% = 10 дней, осталось 10 → скоро
      expect(item.notifyThresholdDays, 10);
      expect(item.isExpiringSoon, isTrue);
    });

    test('минимум один день', () {
      final item = FridgeItem(
        ingredientId: 1,
        qty: 1,
        unit: 'g',
        addedOn: DateTime.now().subtract(const Duration(days: 2)),
        expiresOn: DateTime.now().add(const Duration(days: 1)),
      );
      // срок хранения 3 дня, 10% = 0.3 → округляем вверх до 1
      expect(item.notifyThresholdDays, 1);
      expect(item.isExpiringSoon, isTrue);
    });

    test('без срока годности уведомлений нет', () {
      final item = FridgeItem(
        ingredientId: 1,
        qty: 1,
        unit: 'g',
        addedOn: DateTime.now(),
      );
      expect(item.isExpiringSoon, isFalse);
      expect(item.daysLeft, isNull);
    });
  });
}
