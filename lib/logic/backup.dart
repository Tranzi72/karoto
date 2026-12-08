import 'dart:convert';

import '../db/database.dart';
import '../models.dart';
import '../theme.dart';

/// Что именно сохраняется в файл.
enum BackupKind {
  /// Только то, что создал пользователь: свои рецепты, ингредиенты,
  /// инвентарь и типы блюд.
  userContent,

  /// Всё вышеперечисленное плюс настройки, отметки инвентаря
  /// и содержимое холодильника.
  full,
}

/// Ошибка чтения файла. Текст показывается пользователю как есть.
class BackupException implements Exception {
  final String message;
  const BackupException(this.message);
  @override
  String toString() => message;
}

/// Что реально добавилось при импорте.
class ImportSummary {
  final int ingredients;
  final int tools;
  final int dishTypes;
  final int recipes;
  final int fridgeItems;
  final int ownedTools;
  final bool settingsApplied;

  const ImportSummary({
    this.ingredients = 0,
    this.tools = 0,
    this.dishTypes = 0,
    this.recipes = 0,
    this.fridgeItems = 0,
    this.ownedTools = 0,
    this.settingsApplied = false,
  });

  bool get isEmpty =>
      ingredients == 0 &&
      tools == 0 &&
      dishTypes == 0 &&
      recipes == 0 &&
      fridgeItems == 0 &&
      ownedTools == 0 &&
      !settingsApplied;
}

/// Экспорт и импорт данных Karoto.
///
/// Файл — обычный JSON с явной меткой формата. Внутри сущности ссылаются
/// друг на друга по названиям, а не по числовым id: id различаются между
/// установками, названия — нет. Поэтому файл переносится между телефонами.
class Backup {
  static const appTag = 'karoto';
  static const formatUser = 'user-content';
  static const formatFull = 'full';
  static const version = 1;

  final AppDatabase db;

  Backup([AppDatabase? database]) : db = database ?? AppDatabase.instance;

  // ---------- Экспорт ----------

  Future<String> export(BackupKind kind) async {
    final ingredients = await db.ingredients();
    final tools = await db.tools();
    final types = await db.dishTypes();
    final recipes = await db.recipes(custom: true);

    final ingById = {for (final i in ingredients) i.id!: i};
    final toolById = {for (final t in tools) t.id!: t};
    final typeById = {for (final t in types) t.id!: t};

    final payload = <String, Object?>{
      'app': appTag,
      'format': kind == BackupKind.full ? formatFull : formatUser,
      'version': version,
      'exported_at': DateTime.now().toUtc().toIso8601String(),
      'custom_ingredients': [
        for (final i in ingredients.where((i) => i.isCustom))
          {
            'name': i.name,
            'unit': i.unit,
            'affordability': i.affordability,
          },
      ],
      'custom_tools': [
        for (final t in tools.where((t) => t.isCustom)) {'name': t.name},
      ],
      'custom_dish_types': [
        for (final t in types.where((t) => t.isCustom)) {'name': t.name},
      ],
      'custom_recipes': [
        for (final r in recipes)
          {
            'name': r.name,
            'cook_time_seconds': r.cookTimeSeconds,
            'steps': r.steps,
            'ingredients': [
              for (final ri in r.ingredients)
                {
                  'name': ingById[ri.ingredientId]?.name ?? '',
                  'qty': ri.qty,
                  'unit': ri.unit,
                },
            ],
            'tools': [
              for (final id in r.toolIds)
                if (toolById[id] != null) {'name': toolById[id]!.name},
            ],
            'dish_types': [
              for (final id in r.typeIds)
                if (typeById[id] != null) {'name': typeById[id]!.name},
            ],
          },
      ],
    };

    if (kind == BackupKind.full) {
      final fridge = await db.fridgeItems();
      final owned = await db.ownedTools();
      payload['settings'] = {
        'accent_color': await db.getSetting(KarotoTheme.accentKey),
        'background_style': await db.getSetting(KarotoTheme.backgroundKey),
      };
      payload['owned_tools'] = [
        for (final id in owned)
          if (toolById[id] != null) {'name': toolById[id]!.name},
      ];
      payload['fridge'] = [
        for (final f in fridge)
          {
            'name': ingById[f.ingredientId]?.name ?? '',
            'qty': f.qty,
            'unit': f.unit,
            'expires_on': f.expiresOn?.millisecondsSinceEpoch,
            'added_on': f.addedOn.millisecondsSinceEpoch,
          },
      ];
    }

    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  /// Имя файла с датой, чтобы копии не перезаписывали друг друга.
  static String fileNameFor(BackupKind kind, [DateTime? now]) {
    final d = now ?? DateTime.now();
    final stamp = '${d.year}-${_two(d.month)}-${_two(d.day)}';
    final suffix = kind == BackupKind.full ? 'full' : 'content';
    return 'karoto-$suffix-$stamp.json';
  }

  static String _two(int v) => v.toString().padLeft(2, '0');

  // ---------- Импорт ----------

  /// Разбирает файл и проверяет, что он того формата, который выбран.
  /// Бросает [BackupException] с понятным текстом, если файл не подходит.
  Map<String, dynamic> parse(String raw, BackupKind expected) {
    dynamic decoded;
    try {
      decoded = jsonDecode(raw);
    } catch (_) {
      throw const BackupException('Файл повреждён или это не JSON.');
    }
    if (decoded is! Map<String, dynamic>) {
      throw const BackupException('Файл повреждён или это не JSON.');
    }
    if (decoded['app'] != appTag) {
      throw const BackupException('Это не файл резервной копии Karoto.');
    }

    final format = decoded['format'];
    final isFull = format == formatFull;
    if (format != formatFull && format != formatUser) {
      throw const BackupException('Неизвестный формат файла.');
    }

    if (expected == BackupKind.userContent && isFull) {
      throw const BackupException(
        'Это полный экспорт. Выберите «Полный импорт».',
      );
    }
    if (expected == BackupKind.full && !isFull) {
      throw const BackupException(
        'Это экспорт только пользовательского контента. '
        'Выберите «Импорт пользовательского контента».',
      );
    }

    final fileVersion = decoded['version'];
    if (fileVersion is int && fileVersion > version) {
      throw const BackupException(
        'Файл создан более новой версией приложения.',
      );
    }
    return decoded;
  }

  /// Добавляет то, чего ещё нет. Ничего не удаляет и не перезаписывает.
  Future<ImportSummary> importAdditive(
    Map<String, dynamic> payload,
  ) async {
    final existingIngredients = await db.ingredients();
    final existingTools = await db.tools();
    final existingTypes = await db.dishTypes();
    final existingRecipes = await db.recipes(custom: true);

    final ingByName = {for (final i in existingIngredients) i.name: i};
    final toolByName = {for (final t in existingTools) t.name: t};
    final typeByName = {for (final t in existingTypes) t.name: t};
    final recipeNames = {for (final r in existingRecipes) r.name};

    var addedIngredients = 0;
    var addedTools = 0;
    var addedTypes = 0;
    var addedRecipes = 0;

    for (final raw in _list(payload['custom_ingredients'])) {
      final name = _str(raw['name']);
      if (name.isEmpty || ingByName.containsKey(name)) continue;
      final unit = _str(raw['unit'], fallback: 'g');
      final affordability = _int(raw['affordability'], fallback: 5);
      final id = await db.insertIngredient(Ingredient(
        name: name,
        unit: unit,
        affordability: affordability,
        isCustom: true,
      ));
      ingByName[name] = Ingredient(
        id: id,
        name: name,
        unit: unit,
        affordability: affordability,
        isCustom: true,
      );
      addedIngredients++;
    }

    for (final raw in _list(payload['custom_tools'])) {
      final name = _str(raw['name']);
      if (name.isEmpty || toolByName.containsKey(name)) continue;
      final id = await db.insertTool(Tool(name: name, isCustom: true));
      toolByName[name] = Tool(id: id, name: name, isCustom: true);
      addedTools++;
    }

    for (final raw in _list(payload['custom_dish_types'])) {
      final name = _str(raw['name']);
      if (name.isEmpty || typeByName.containsKey(name)) continue;
      final id = await db.insertDishType(DishType(name: name, isCustom: true));
      typeByName[name] = DishType(id: id, name: name, isCustom: true);
      addedTypes++;
    }

    for (final raw in _list(payload['custom_recipes'])) {
      final name = _str(raw['name']);
      if (name.isEmpty || recipeNames.contains(name)) continue;

      final ings = <RecipeIngredient>[];
      for (final ri in _list(raw['ingredients'])) {
        final ingName = _str(ri['name']);
        if (ingName.isEmpty) continue;
        var ing = ingByName[ingName];
        if (ing == null) {
          // Ингредиент не входит в экспорт, потому что он встроенный,
          // но в этой установке его нет — создаём как пользовательский.
          final id = await db.insertIngredient(Ingredient(
            name: ingName,
            unit: _str(ri['unit'], fallback: 'g'),
            affordability: 5,
            isCustom: true,
          ));
          ing = Ingredient(
            id: id,
            name: ingName,
            unit: _str(ri['unit'], fallback: 'g'),
            affordability: 5,
            isCustom: true,
          );
          ingByName[ingName] = ing;
          addedIngredients++;
        }
        ings.add(RecipeIngredient(
          recipeId: 0,
          ingredientId: ing.id!,
          qty: _double(ri['qty']),
          unit: _str(ri['unit'], fallback: ing.unit),
        ));
      }

      final toolIds = <int>[];
      for (final t in _list(raw['tools'])) {
        final toolName = _str(t['name']);
        final tool = toolByName[toolName];
        if (tool?.id != null) toolIds.add(tool!.id!);
      }

      final typeIds = <int>[];
      for (final t in _list(raw['dish_types'])) {
        final typeName = _str(t['name']);
        final type = typeByName[typeName];
        if (type?.id != null) typeIds.add(type!.id!);
      }

      await db.saveRecipe(Recipe(
        name: name,
        isCustom: true,
        cookTimeSeconds: raw['cook_time_seconds'] as int?,
        steps: _str(raw['steps']),
        ingredients: ings,
        toolIds: toolIds,
        typeIds: typeIds,
      ));
      recipeNames.add(name);
      addedRecipes++;
    }

    return ImportSummary(
      ingredients: addedIngredients,
      tools: addedTools,
      dishTypes: addedTypes,
      recipes: addedRecipes,
    );
  }

  /// Заменяет пользовательские данные содержимым файла.
  /// Встроенные рецепты и справочники не трогает.
  Future<ImportSummary> importFull(Map<String, dynamic> payload) async {
    await db.clearUserData();

    final summary = await importAdditive(payload);

    // Настройки и инвентарь применяются только при полном импорте.
    var settingsApplied = false;
    final settings = payload['settings'];
    if (settings is Map) {
      final accent = settings['accent_color'];
      final background = settings['background_style'];
      if (accent is String && accent.isNotEmpty) {
        await db.setSetting(KarotoTheme.accentKey, accent);
        settingsApplied = true;
      }
      if (background is String && background.isNotEmpty) {
        await db.setSetting(KarotoTheme.backgroundKey, background);
        settingsApplied = true;
      }
    }

    final tools = await db.tools();
    final toolByName = {for (final t in tools) t.name: t};
    var owned = 0;
    for (final raw in _list(payload['owned_tools'])) {
      final name = _str(raw['name']);
      final tool = toolByName[name];
      if (tool?.id == null) continue;
      await db.setToolOwned(tool!.id!, true);
      owned++;
    }

    final ingredients = await db.ingredients();
    final ingByName = {for (final i in ingredients) i.name: i};
    var fridge = 0;
    for (final raw in _list(payload['fridge'])) {
      final name = _str(raw['name']);
      final ing = ingByName[name];
      if (ing?.id == null) continue;
      final expires = raw['expires_on'];
      final added = raw['added_on'];
      await db.addFridgeItem(FridgeItem(
        ingredientId: ing!.id!,
        qty: _double(raw['qty']),
        unit: _str(raw['unit'], fallback: ing.unit),
        expiresOn: expires is int
            ? DateTime.fromMillisecondsSinceEpoch(expires)
            : null,
        addedOn: added is int
            ? DateTime.fromMillisecondsSinceEpoch(added)
            : DateTime.now(),
      ));
      fridge++;
    }

    return ImportSummary(
      ingredients: summary.ingredients,
      tools: summary.tools,
      dishTypes: summary.dishTypes,
      recipes: summary.recipes,
      fridgeItems: fridge,
      ownedTools: owned,
      settingsApplied: settingsApplied,
    );
  }

  // ---------- Удаление ----------

  /// Стирает все пользовательские данные. Встроенные рецепты остаются.
  Future<void> eraseAll() => db.clearUserData();

  // ---------- Разбор значений ----------

  static List<Map<String, dynamic>> _list(Object? raw) {
    if (raw is! List) return const [];
    return [
      for (final item in raw)
        if (item is Map) item.cast<String, dynamic>(),
    ];
  }

  static String _str(Object? raw, {String fallback = ''}) {
    if (raw is String) return raw.trim();
    return fallback;
  }

  static int _int(Object? raw, {int fallback = 0}) {
    if (raw is int) return raw;
    if (raw is num) return raw.round();
    return fallback;
  }

  static double _double(Object? raw, {double fallback = 0}) {
    if (raw is num) return raw.toDouble();
    return fallback;
  }
}
