import 'dart:convert';

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter/services.dart' show rootBundle;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

import '../models.dart';

/// Локальная база данных. Всё хранится на устройстве, сети нет.
class AppDatabase {
  AppDatabase._();
  static final AppDatabase instance = AppDatabase._();

  /// Версия встроенного набора данных. Увеличивайте при изменении
  /// assets/seed/*.json, чтобы новые записи доехали до существующих установок.
  static const _seedVersion = 3;

  Database? _db;
  Future<Database>? _opening;

  /// Мемоизируем именно Future, а не результат: иначе два одновременных
  /// обращения на старте открывают базу дважды, оба видят «файла нет»
  /// и оба пытаются засеять данные — второй падает на UNIQUE-ограничении,
  /// и экран навсегда остаётся в состоянии загрузки.
  Future<Database> get db {
    final existing = _db;
    if (existing != null) return Future.value(existing);
    return _opening ??= _open().then(
      (value) {
        _db = value;
        return value;
      },
      onError: (Object error, StackTrace stack) {
        // Сбрасываем кэш неудачного открытия, иначе все последующие
        // обращения получат ту же ошибку и экран навсегда останется пустым.
        _opening = null;
        throw error;
      },
    );
  }

  /// Закрывает базу и сбрасывает кэш, чтобы тест мог «перезапустить»
  /// приложение поверх того же файла.
  @visibleForTesting
  Future<void> closeForTest() async {
    final existing = _db ?? await _opening;
    _db = null;
    _opening = null;
    await existing?.close();
  }

  Future<Database> _open() async {
    final dir = await getApplicationDocumentsDirectory();
    final path = p.join(dir.path, 'karoto.db');
    final database = await openDatabase(
      path,
      version: 1,
      onCreate: (db, version) async {
        await _createSchema(db);
      },
    );
    // Засеваем при первом запуске и досеваем при обновлении набора данных.
    // Версия набора хранится в настройках, поэтому новые рецепты появляются
    // без переустановки, а уже существующие не дублируются.
    final seeded = Sqflite.firstIntValue(
          await database.rawQuery(
            "SELECT COUNT(*) FROM setting WHERE key = 'seed_version'",
          ),
        ) ??
        0;
    final storedVersion = seeded == 0
        ? 0
        : int.tryParse(
              (await database.query('setting',
                      where: "key = 'seed_version'", limit: 1))
                  .first['value'] as String,
            ) ??
            0;
    if (storedVersion < _seedVersion) {
      await _seed(database);
      await database.insert(
        'setting',
        {'key': 'seed_version', 'value': _seedVersion.toString()},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
    return database;
  }

  Future<void> _createSchema(Database db) async {
    await db.execute('''
      CREATE TABLE ingredient(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL UNIQUE,
        unit TEXT NOT NULL,
        affordability INTEGER NOT NULL DEFAULT 5,
        is_custom INTEGER NOT NULL DEFAULT 0
      )
    ''');
    await db.execute('''
      CREATE TABLE tool(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL UNIQUE,
        is_custom INTEGER NOT NULL DEFAULT 0
      )
    ''');
    await db.execute('''
      CREATE TABLE dish_type(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL UNIQUE,
        is_custom INTEGER NOT NULL DEFAULT 0
      )
    ''');
    await db.execute('''
      CREATE TABLE recipe(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        is_custom INTEGER NOT NULL DEFAULT 0,
        temporary INTEGER NOT NULL DEFAULT 0,
        cook_time_seconds INTEGER,
        steps TEXT NOT NULL DEFAULT ''
      )
    ''');
    await db.execute('''
      CREATE TABLE recipe_ingredient(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        recipe_id INTEGER NOT NULL,
        ingredient_id INTEGER NOT NULL,
        qty REAL NOT NULL,
        unit TEXT NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE recipe_tool(
        recipe_id INTEGER NOT NULL,
        tool_id INTEGER NOT NULL,
        PRIMARY KEY(recipe_id, tool_id)
      )
    ''');
    await db.execute('''
      CREATE TABLE recipe_type(
        recipe_id INTEGER NOT NULL,
        dish_type_id INTEGER NOT NULL,
        PRIMARY KEY(recipe_id, dish_type_id)
      )
    ''');
    await db.execute('''
      CREATE TABLE fridge_item(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        ingredient_id INTEGER NOT NULL,
        qty REAL NOT NULL,
        unit TEXT NOT NULL,
        expires_on INTEGER,
        added_on INTEGER NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE owned_tool(
        tool_id INTEGER PRIMARY KEY
      )
    ''');
    await db.execute('''
      CREATE TABLE setting(
        key TEXT PRIMARY KEY,
        value TEXT NOT NULL
      )
    ''');
  }

  /// Идемпотентно засевает встроенный набор данных.
  /// Вызывается при первом запуске и после повышения [_seedVersion],
  /// поэтому не должна падать на уже существующих записях.
  Future<void> _seed(Database db) async {
    final ingredients = jsonDecode(
      await rootBundle.loadString('assets/seed/ingredients.json'),
    ) as List<dynamic>;
    final tools =
        jsonDecode(await rootBundle.loadString('assets/seed/tools.json'))
            as List<dynamic>;
    final types =
        jsonDecode(await rootBundle.loadString('assets/seed/dish_types.json'))
            as List<dynamic>;
    final recipes =
        jsonDecode(await rootBundle.loadString('assets/seed/recipes.json'))
            as List<dynamic>;

    await db.transaction((txn) async {
      Future<int> idByName(String table, String name) async {
        final rows =
            await txn.query(table, where: 'name = ?', whereArgs: [name], limit: 1);
        return rows.first['id'] as int;
      }

      // Временные встроенные рецепты заменены постоянными — убираем их
      // у существующих установок. Пользовательские рецепты не трогаем.
      const temporaryBuiltIns =
          'SELECT id FROM recipe WHERE is_custom = 0 AND temporary = 1';
      for (final table in ['recipe_ingredient', 'recipe_tool', 'recipe_type']) {
        await txn.delete(table, where: 'recipe_id IN ($temporaryBuiltIns)');
      }
      await txn.delete('recipe', where: 'is_custom = 0 AND temporary = 1');

      // Встроенные ингредиенты, переименованные в наборе данных, переименовываем
      // на месте: так продукты в холодильнике остаются привязаны к рецептам,
      // а не превращаются в дубль со старым названием.
      for (final raw in ingredients) {
        final m = raw as Map<String, dynamic>;
        final formerly = (m['formerly'] as List<dynamic>?) ?? const [];
        if (formerly.isEmpty) continue;
        final name = m['name'] as String;
        final taken = await txn.query('ingredient',
            where: 'name = ?', whereArgs: [name], limit: 1);
        if (taken.isNotEmpty) continue;
        for (final old in formerly) {
          final renamed = await txn.update(
            'ingredient',
            {'name': name},
            where: 'name = ? AND is_custom = 0',
            whereArgs: [old as String],
          );
          if (renamed > 0) break;
        }
      }

      final ingIds = <String, int>{};
      for (final raw in ingredients) {
        final m = raw as Map<String, dynamic>;
        final name = m['name'] as String;
        await txn.insert(
          'ingredient',
          {
            'name': name,
            'unit': m['unit'] as String,
            'affordability': m['affordability'] as int,
            'is_custom': 0,
          },
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );
        ingIds[m['id'] as String] = await idByName('ingredient', name);
      }

      final toolIds = <String, int>{};
      for (final raw in tools) {
        final m = raw as Map<String, dynamic>;
        final name = m['name'] as String;
        await txn.insert(
          'tool',
          {'name': name, 'is_custom': 0},
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );
        toolIds[m['id'] as String] = await idByName('tool', name);
      }

      final typeIds = <String, int>{};
      for (final raw in types) {
        final m = raw as Map<String, dynamic>;
        final name = m['name'] as String;
        await txn.insert(
          'dish_type',
          {'name': name, 'is_custom': 0},
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );
        typeIds[m['id'] as String] = await idByName('dish_type', name);
      }

      for (final raw in recipes) {
        final m = raw as Map<String, dynamic>;
        final name = m['name'] as String;

        // Рецепт с таким названием уже есть — не дублируем.
        final existing = await txn.query(
          'recipe',
          where: 'name = ? AND is_custom = 0',
          whereArgs: [name],
          limit: 1,
        );
        if (existing.isNotEmpty) continue;

        final recipeId = await txn.insert('recipe', {
          'name': name,
          'is_custom': 0,
          'temporary': m['temporary'] as int? ?? 1,
          'cook_time_seconds': (m['cook_time_min'] as int?) == null
              ? null
              : (m['cook_time_min'] as int) * 60,
          'steps': m['steps'] as String? ?? '',
        });
        for (final ing in (m['ingredients'] as List<dynamic>)) {
          final im = ing as Map<String, dynamic>;
          final iid = ingIds[im['ingredient_id'] as String];
          if (iid == null) continue;
          await txn.insert('recipe_ingredient', {
            'recipe_id': recipeId,
            'ingredient_id': iid,
            'qty': (im['qty'] as num).toDouble(),
            'unit': im['unit'] as String,
          });
        }
        for (final t in (m['tools'] as List<dynamic>)) {
          final tid = toolIds[t as String];
          if (tid == null) continue;
          await txn.insert('recipe_tool', {'recipe_id': recipeId, 'tool_id': tid});
        }
        for (final t in (m['types'] as List<dynamic>)) {
          final tid = typeIds[t as String];
          if (tid == null) continue;
          await txn.insert('recipe_type', {'recipe_id': recipeId, 'dish_type_id': tid});
        }
      }
    });
  }

  // ---------- Ингредиенты ----------

  Future<List<Ingredient>> ingredients() async {
    final d = await db;
    final rows = await d.query('ingredient', orderBy: 'name COLLATE NOCASE');
    return rows.map(Ingredient.fromMap).toList();
  }

  Future<int> insertIngredient(Ingredient i) async {
    final d = await db;
    return d.insert('ingredient', i.toMap());
  }

  Future<void> deleteIngredient(int id) async {
    final d = await db;
    await d.delete('ingredient', where: 'id = ? AND is_custom = 1', whereArgs: [id]);
  }

  // ---------- Инвентарь ----------

  Future<List<Tool>> tools() async {
    final d = await db;
    final rows = await d.query('tool', orderBy: 'name COLLATE NOCASE');
    return rows.map(Tool.fromMap).toList();
  }

  Future<int> insertTool(Tool t) async {
    final d = await db;
    return d.insert('tool', t.toMap());
  }

  Future<void> deleteTool(int id) async {
    final d = await db;
    await d.delete('tool', where: 'id = ? AND is_custom = 1', whereArgs: [id]);
  }

  Future<Set<int>> ownedTools() async {
    final d = await db;
    final rows = await d.query('owned_tool');
    return rows.map((r) => r['tool_id'] as int).toSet();
  }

  Future<void> setToolOwned(int toolId, bool owned) async {
    final d = await db;
    if (owned) {
      await d.insert('owned_tool', {'tool_id': toolId},
          conflictAlgorithm: ConflictAlgorithm.ignore);
    } else {
      await d.delete('owned_tool', where: 'tool_id = ?', whereArgs: [toolId]);
    }
  }

  // ---------- Типы блюд ----------

  Future<List<DishType>> dishTypes() async {
    final d = await db;
    final rows = await d.query('dish_type', orderBy: 'name COLLATE NOCASE');
    return rows.map(DishType.fromMap).toList();
  }

  Future<int> insertDishType(DishType t) async {
    final d = await db;
    return d.insert('dish_type', t.toMap());
  }

  Future<void> deleteDishType(int id) async {
    final d = await db;
    await d.delete('dish_type', where: 'id = ? AND is_custom = 1', whereArgs: [id]);
  }

  // ---------- Рецепты ----------

  Future<List<Recipe>> recipes({bool? custom}) async {
    final d = await db;
    final rows = await d.query(
      'recipe',
      where: custom == null ? null : 'is_custom = ?',
      whereArgs: custom == null ? null : [custom ? 1 : 0],
      orderBy: 'name COLLATE NOCASE',
    );
    final result = <Recipe>[];
    for (final row in rows) {
      result.add(await _hydrateRecipe(d, row));
    }
    return result;
  }

  Future<Recipe> _hydrateRecipe(Database d, Map<String, Object?> row) async {
    final id = row['id'] as int;
    final ingRows = await d.query('recipe_ingredient',
        where: 'recipe_id = ?', whereArgs: [id]);
    final toolRows =
        await d.query('recipe_tool', where: 'recipe_id = ?', whereArgs: [id]);
    final typeRows =
        await d.query('recipe_type', where: 'recipe_id = ?', whereArgs: [id]);
    return Recipe(
      id: id,
      name: row['name'] as String,
      isCustom: (row['is_custom'] as int) == 1,
      temporary: (row['temporary'] as int? ?? 0) == 1,
      cookTimeSeconds: row['cook_time_seconds'] as int?,
      steps: row['steps'] as String? ?? '',
      ingredients: ingRows.map(RecipeIngredient.fromMap).toList(),
      toolIds: toolRows.map((r) => r['tool_id'] as int).toList(),
      typeIds: typeRows.map((r) => r['dish_type_id'] as int).toList(),
    );
  }

  Future<int> saveRecipe(Recipe recipe) async {
    final d = await db;
    return d.transaction((txn) async {
      int recipeId;
      final data = {
        'name': recipe.name,
        'is_custom': recipe.isCustom ? 1 : 0,
        'temporary': recipe.temporary ? 1 : 0,
        'cook_time_seconds': recipe.cookTimeSeconds,
        'steps': recipe.steps,
      };
      if (recipe.id == null) {
        recipeId = await txn.insert('recipe', data);
      } else {
        recipeId = recipe.id!;
        await txn.update('recipe', data, where: 'id = ?', whereArgs: [recipeId]);
        await txn.delete('recipe_ingredient',
            where: 'recipe_id = ?', whereArgs: [recipeId]);
        await txn.delete('recipe_tool',
            where: 'recipe_id = ?', whereArgs: [recipeId]);
        await txn.delete('recipe_type',
            where: 'recipe_id = ?', whereArgs: [recipeId]);
      }
      for (final ing in recipe.ingredients) {
        await txn.insert('recipe_ingredient', {
          'recipe_id': recipeId,
          'ingredient_id': ing.ingredientId,
          'qty': ing.qty,
          'unit': ing.unit,
        });
      }
      for (final t in recipe.toolIds) {
        await txn.insert('recipe_tool', {'recipe_id': recipeId, 'tool_id': t});
      }
      for (final t in recipe.typeIds) {
        await txn.insert('recipe_type', {'recipe_id': recipeId, 'dish_type_id': t});
      }
      return recipeId;
    });
  }

  Future<void> deleteRecipe(int id) async {
    final d = await db;
    await d.transaction((txn) async {
      await txn.delete('recipe_ingredient', where: 'recipe_id = ?', whereArgs: [id]);
      await txn.delete('recipe_tool', where: 'recipe_id = ?', whereArgs: [id]);
      await txn.delete('recipe_type', where: 'recipe_id = ?', whereArgs: [id]);
      await txn.delete('recipe', where: 'id = ? AND is_custom = 1', whereArgs: [id]);
    });
  }

  // ---------- Холодильник ----------

  Future<List<FridgeItem>> fridgeItems() async {
    final d = await db;
    final rows = await d.query('fridge_item', orderBy: 'added_on DESC');
    return rows.map(FridgeItem.fromMap).toList();
  }

  Future<int> addFridgeItem(FridgeItem item) async {
    final d = await db;
    return d.insert('fridge_item', item.toMap());
  }

  Future<void> updateFridgeItem(FridgeItem item) async {
    final d = await db;
    await d.update(
      'fridge_item',
      item.toMap(),
      where: 'id = ?',
      whereArgs: [item.id],
    );
  }

  /// Есть ли уже такой продукт с тем же сроком годности (или тоже без срока).
  /// [exceptId] позволяет исключить редактируемую запись из проверки.
  Future<bool> fridgeItemExists({
    required int ingredientId,
    required DateTime? expiresOn,
    int? exceptId,
  }) async {
    final d = await db;
    final rows = await d.query(
      'fridge_item',
      where: 'ingredient_id = ?',
      whereArgs: [ingredientId],
    );
    bool sameDay(DateTime a, DateTime b) =>
        a.year == b.year && a.month == b.month && a.day == b.day;
    for (final row in rows) {
      final id = row['id'] as int;
      if (exceptId != null && id == exceptId) continue;
      final raw = row['expires_on'] as int?;
      final existing = raw == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(raw);
      if (existing == null && expiresOn == null) return true;
      if (existing != null && expiresOn != null &&
          sameDay(existing, expiresOn)) {
        return true;
      }
    }
    return false;
  }

  Future<void> deleteFridgeItem(int id) async {
    final d = await db;
    await d.delete('fridge_item', where: 'id = ?', whereArgs: [id]);
  }

  Future<void> clearFridge() async {
    final d = await db;
    await d.delete('fridge_item');
  }

  /// Стирает всё, что создал пользователь: свои рецепты, ингредиенты,
  /// инвентарь и типы блюд, содержимое холодильника и отметки владения.
  /// Встроенные справочники и рецепты остаются нетронутыми.
  Future<void> clearUserData() async {
    final d = await db;
    await d.transaction((txn) async {
      // Связи пользовательских рецептов удаляем до самих рецептов.
      final custom = await txn.query(
        'recipe',
        columns: ['id'],
        where: 'is_custom = 1',
      );
      final ids = custom.map((r) => r['id'] as int).toList();
      for (final id in ids) {
        await txn.delete('recipe_ingredient',
            where: 'recipe_id = ?', whereArgs: [id]);
        await txn.delete('recipe_tool',
            where: 'recipe_id = ?', whereArgs: [id]);
        await txn.delete('recipe_type',
            where: 'recipe_id = ?', whereArgs: [id]);
      }
      await txn.delete('recipe', where: 'is_custom = 1');

      // Ингредиент, на который ссылается встроенный рецепт, удалить нельзя:
      // это осиротит рецепт. Такие оставляем, остальные пользовательские — убираем.
      await txn.rawDelete('''
        DELETE FROM ingredient
        WHERE is_custom = 1
          AND id NOT IN (SELECT ingredient_id FROM recipe_ingredient)
      ''');
      await txn.rawDelete('''
        DELETE FROM tool
        WHERE is_custom = 1
          AND id NOT IN (SELECT tool_id FROM recipe_tool)
      ''');
      await txn.rawDelete('''
        DELETE FROM dish_type
        WHERE is_custom = 1
          AND id NOT IN (SELECT dish_type_id FROM recipe_type)
      ''');

      await txn.delete('fridge_item');
      await txn.delete('owned_tool');
    });
  }

  // ---------- Настройки ----------

  Future<String?> getSetting(String key) async {
    final d = await db;
    final rows =
        await d.query('setting', where: 'key = ?', whereArgs: [key], limit: 1);
    if (rows.isEmpty) return null;
    return rows.first['value'] as String;
  }

  Future<void> setSetting(String key, String value) async {
    final d = await db;
    await d.insert('setting', {'key': key, 'value': value},
        conflictAlgorithm: ConflictAlgorithm.replace);
  }
}
