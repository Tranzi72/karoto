/// Модели данных приложения Karoto.
library;

class Ingredient {
  final int? id;
  final String name;
  final String unit; // g, ml, piece
  final int affordability; // 1..10
  final bool isCustom;

  const Ingredient({
    this.id,
    required this.name,
    required this.unit,
    required this.affordability,
    this.isCustom = false,
  });

  factory Ingredient.fromMap(Map<String, Object?> m) => Ingredient(
        id: m['id'] as int?,
        name: m['name'] as String,
        unit: m['unit'] as String,
        affordability: m['affordability'] as int,
        isCustom: (m['is_custom'] as int? ?? 0) == 1,
      );

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'name': name,
        'unit': unit,
        'affordability': affordability,
        'is_custom': isCustom ? 1 : 0,
      };
}

class Tool {
  final int? id;
  final String name;
  final bool isCustom;

  const Tool({this.id, required this.name, this.isCustom = false});

  factory Tool.fromMap(Map<String, Object?> m) => Tool(
        id: m['id'] as int?,
        name: m['name'] as String,
        isCustom: (m['is_custom'] as int? ?? 0) == 1,
      );

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'name': name,
        'is_custom': isCustom ? 1 : 0,
      };
}

class DishType {
  final int? id;
  final String name;
  final bool isCustom;

  const DishType({this.id, required this.name, this.isCustom = false});

  factory DishType.fromMap(Map<String, Object?> m) => DishType(
        id: m['id'] as int?,
        name: m['name'] as String,
        isCustom: (m['is_custom'] as int? ?? 0) == 1,
      );

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'name': name,
        'is_custom': isCustom ? 1 : 0,
      };
}

class RecipeIngredient {
  final int? id;
  final int recipeId;
  final int ingredientId;
  final double qty;
  final String unit;

  const RecipeIngredient({
    this.id,
    required this.recipeId,
    required this.ingredientId,
    required this.qty,
    required this.unit,
  });

  factory RecipeIngredient.fromMap(Map<String, Object?> m) => RecipeIngredient(
        id: m['id'] as int?,
        recipeId: m['recipe_id'] as int,
        ingredientId: m['ingredient_id'] as int,
        qty: (m['qty'] as num).toDouble(),
        unit: m['unit'] as String,
      );

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'recipe_id': recipeId,
        'ingredient_id': ingredientId,
        'qty': qty,
        'unit': unit,
      };
}

class Recipe {
  final int? id;
  final String name;
  final bool isCustom;
  final bool temporary;
  final int? cookTimeSeconds;
  final String steps;
  final List<RecipeIngredient> ingredients;
  final List<int> toolIds;
  final List<int> typeIds;

  const Recipe({
    this.id,
    required this.name,
    required this.isCustom,
    this.temporary = false,
    this.cookTimeSeconds,
    this.steps = '',
    this.ingredients = const [],
    this.toolIds = const [],
    this.typeIds = const [],
  });

  Recipe copyWith({
    int? id,
    String? name,
    bool? isCustom,
    bool? temporary,
    int? cookTimeSeconds,
    String? steps,
    List<RecipeIngredient>? ingredients,
    List<int>? toolIds,
    List<int>? typeIds,
  }) =>
      Recipe(
        id: id ?? this.id,
        name: name ?? this.name,
        isCustom: isCustom ?? this.isCustom,
        temporary: temporary ?? this.temporary,
        cookTimeSeconds: cookTimeSeconds ?? this.cookTimeSeconds,
        steps: steps ?? this.steps,
        ingredients: ingredients ?? this.ingredients,
        toolIds: toolIds ?? this.toolIds,
        typeIds: typeIds ?? this.typeIds,
      );
}

class FridgeItem {
  final int? id;
  final int ingredientId;
  final double qty;
  final String unit;
  final DateTime? expiresOn;
  final DateTime addedOn;

  const FridgeItem({
    this.id,
    required this.ingredientId,
    required this.qty,
    required this.unit,
    this.expiresOn,
    required this.addedOn,
  });

  factory FridgeItem.fromMap(Map<String, Object?> m) => FridgeItem(
        id: m['id'] as int?,
        ingredientId: m['ingredient_id'] as int,
        qty: (m['qty'] as num).toDouble(),
        unit: m['unit'] as String,
        expiresOn: m['expires_on'] == null
            ? null
            : DateTime.fromMillisecondsSinceEpoch(m['expires_on'] as int),
        addedOn: DateTime.fromMillisecondsSinceEpoch(m['added_on'] as int),
      );

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'ingredient_id': ingredientId,
        'qty': qty,
        'unit': unit,
        'expires_on': expiresOn?.millisecondsSinceEpoch,
        'added_on': addedOn.millisecondsSinceEpoch,
      };

  /// Сколько дней осталось до истечения срока.
  int? get daysLeft {
    if (expiresOn == null) return null;
    final today = DateTime.now();
    final a = DateTime(today.year, today.month, today.day);
    final b = DateTime(expiresOn!.year, expiresOn!.month, expiresOn!.day);
    return b.difference(a).inDays;
  }

  /// Срок хранения в днях — от момента добавления до истечения.
  int? get shelfLifeDays {
    if (expiresOn == null) return null;
    final a = DateTime(addedOn.year, addedOn.month, addedOn.day);
    final b = DateTime(expiresOn!.year, expiresOn!.month, expiresOn!.day);
    return b.difference(a).inDays;
  }

  /// Порог уведомления: 10% срока хранения, но не меньше одного дня.
  int get notifyThresholdDays {
    final life = shelfLifeDays;
    if (life == null) return 1;
    final tenPercent = (life * 0.10).ceil();
    return tenPercent > 1 ? tenPercent : 1;
  }

  bool get isExpiringSoon {
    final left = daysLeft;
    if (left == null) return false;
    return left <= notifyThresholdDays;
  }

  bool get isExpired {
    final left = daysLeft;
    return left != null && left < 0;
  }
}

class SearchResult {
  final Recipe recipe;
  final double matchPercent;
  final List<Ingredient> missing;
  final bool usesExpiring;

  const SearchResult({
    required this.recipe,
    required this.matchPercent,
    required this.missing,
    required this.usesExpiring,
  });

  /// Суммарная доступность недостающих ингредиентов — чем меньше, тем лучше.
  int get missingAffordability =>
      missing.fold<int>(0, (sum, i) => sum + i.affordability);
}

/// Насколько ингредиент рецепта покрыт холодильником.
enum IngredientAvailability {
  /// Есть в достаточном количестве.
  have,

  /// Есть, но мало или в другой системе измерения.
  partial,

  /// Нет вообще.
  missing,
}

/// Строка ингредиента в карточке рецепта с рассчитанной доступностью.
class IngredientLine {
  final Ingredient ingredient;
  final double qty;
  final String unit;
  final IngredientAvailability availability;

  const IngredientLine({
    required this.ingredient,
    required this.qty,
    required this.unit,
    required this.availability,
  });
}
