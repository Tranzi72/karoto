import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:karoto/db/database.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

List<Map<String, dynamic>> _seed(String name) =>
    (jsonDecode(File('assets/seed/$name.json').readAsStringSync()) as List)
        .cast<Map<String, dynamic>>();

class _FakePaths extends PathProviderPlatform {
  _FakePaths(this.dir);
  final String dir;
  @override
  Future<String?> getApplicationDocumentsPath() async => dir;
}

void main() {
  group('встроенный набор данных', () {
    final recipes = _seed('recipes');
    final ingredientIds = _seed('ingredients').map((e) => e['id']).toSet();
    final toolIds = _seed('tools').map((e) => e['id']).toSet();
    final typeIds = _seed('dish_types').map((e) => e['id']).toSet();

    test('120 постоянных рецептов, отсортированы по алфавиту', () {
      expect(recipes, hasLength(120));
      expect(recipes.every((r) => r['temporary'] == 0), isTrue);
      final names = recipes.map((r) => r['name'] as String).toList();
      expect(names.toSet(), hasLength(names.length));
      String key(String s) => s.toLowerCase().replaceAll('ё', 'е');
      final sorted = [...names]..sort((a, b) => key(a).compareTo(key(b)));
      expect(names, sorted);
    });

    test('все ссылки на ингредиенты, инвентарь и типы существуют', () {
      for (final r in recipes) {
        for (final i in r['ingredients'] as List) {
          expect(ingredientIds, contains(i['ingredient_id']), reason: r['name']);
          expect(['g', 'kg', 'ml', 'l', 'piece', 'tbsp', 'tsp'],
              contains(i['unit']), reason: r['name']);
        }
        for (final t in r['tools'] as List) {
          expect(toolIds, contains(t), reason: r['name']);
        }
        expect(r['types'] as List, isNotEmpty, reason: r['name']);
        for (final t in r['types'] as List) {
          expect(typeIds, contains(t), reason: r['name']);
        }
      }
    });

    test('шаги пронумерованы подряд', () {
      for (final r in recipes) {
        final lines = (r['steps'] as String).split('\n');
        for (var i = 0; i < lines.length; i++) {
          expect(lines[i], startsWith('${i + 1}. '), reason: r['name']);
        }
      }
    });
  });

  group('засев базы', () {
    late Directory dir;
    final db = AppDatabase.instance;

    setUpAll(() {
      TestWidgetsFlutterBinding.ensureInitialized();
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    });

    setUp(() async {
      dir = await Directory.systemTemp.createTemp('karoto_seed');
      PathProviderPlatform.instance = _FakePaths(dir.path);
    });

    tearDown(() async {
      await db.closeForTest();
      await dir.delete(recursive: true);
    });

    test('новая установка получает все рецепты целиком', () async {
      final recipes = await db.recipes();
      expect(recipes, hasLength(120));
      expect(recipes.where((r) => r.temporary), isEmpty);
      final expectedLinks = _seed('recipes')
          .fold<int>(0, (sum, r) => sum + (r['ingredients'] as List).length);
      expect(recipes.fold<int>(0, (s, r) => s + r.ingredients.length),
          expectedLinks);
    });

    test('обновление удаляет временные рецепты и сохраняет связи', () async {
      // Имитируем установку со старым набором данных (seed_version = 2).
      final d = await db.db;
      final lukId = (await d.query('ingredient',
              where: 'name = ?', whereArgs: ['Лук']))
          .single['id'] as int;
      await d.update('ingredient', {'name': 'Лук репчатый'},
          where: 'id = ?', whereArgs: [lukId]);
      await d.insert('fridge_item', {
        'ingredient_id': lukId,
        'qty': 500,
        'unit': 'g',
        'added_on': 0,
      });
      final oldId = await d.insert('recipe', {
        'name': 'Яичница-глазунья',
        'is_custom': 0,
        'temporary': 1,
        'steps': '1. Старый рецепт',
      });
      await d.insert('recipe_ingredient', {
        'recipe_id': oldId,
        'ingredient_id': lukId,
        'qty': 1,
        'unit': 'piece',
      });
      await d.insert('recipe', {
        'name': 'Мой рецепт',
        'is_custom': 1,
        'temporary': 0,
        'steps': '1. Свой',
      });
      await d.update('setting', {'value': '2'},
          where: "key = 'seed_version'");
      await db.closeForTest();

      final names = (await db.recipes()).map((r) => r.name).toList();
      expect(names, isNot(contains('Яичница-глазунья')));
      expect(names, contains('Мой рецепт'));
      expect(names, hasLength(121));

      final d2 = await db.db;
      final orphans = await d2.rawQuery(
          'SELECT COUNT(*) AS c FROM recipe_ingredient '
          'WHERE recipe_id NOT IN (SELECT id FROM recipe)');
      expect(orphans.single['c'], 0);

      // Лук переименован на месте: продукт в холодильнике и рецепты
      // ссылаются на одну и ту же строку, дубля нет.
      final luk = await d2.query('ingredient',
          where: "name IN ('Лук', 'Лук репчатый')");
      expect(luk, hasLength(1));
      expect(luk.single['name'], 'Лук');
      expect(luk.single['id'], lukId);
      final borsch = (await db.recipes()).firstWhere((r) => r.name == 'Борщ');
      expect(borsch.ingredients.map((i) => i.ingredientId), contains(lukId));
      final version = await d2.query('setting', where: "key = 'seed_version'");
      expect(version.single['value'], '3');
    });
  });
}
