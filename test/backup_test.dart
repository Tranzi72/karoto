import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:karoto/db/database.dart';
import 'package:karoto/logic/backup.dart';
import 'package:karoto/models.dart';
import 'package:karoto/theme.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _FakePaths extends PathProviderPlatform {
  _FakePaths(this.dir);
  final String dir;
  @override
  Future<String?> getApplicationDocumentsPath() async => dir;
}

void main() {
  late Directory dir;
  final db = AppDatabase.instance;
  late Backup backup;

  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('karoto_backup');
    PathProviderPlatform.instance = _FakePaths(dir.path);
    backup = Backup(db);
  });

  tearDown(() async {
    await db.closeForTest();
    await dir.delete(recursive: true);
  });

  /// Наполняет базу пользовательскими данными.
  Future<void> seedUserData() async {
    await db.insertIngredient(const Ingredient(
      name: 'Секретный соус',
      unit: 'ml',
      affordability: 7,
      isCustom: true,
    ));
    await db.insertTool(const Tool(name: 'Чудо-печь', isCustom: true));
    await db.insertDishType(const DishType(name: 'Тестовый тип', isCustom: true));

    final ingredients = await db.ingredients();
    final tools = await db.tools();
    final types = await db.dishTypes();
    final sauce = ingredients.firstWhere((i) => i.name == 'Секретный соус');
    final oven = tools.firstWhere((t) => t.name == 'Чудо-печь');
    final dinner = types.firstWhere((t) => t.name == 'Тестовый тип');

    await db.saveRecipe(Recipe(
      name: 'Мой личный рецепт',
      isCustom: true,
      cookTimeSeconds: 1800,
      steps: '1. Смешать всё',
      ingredients: [
        RecipeIngredient(
          recipeId: 0,
          ingredientId: sauce.id!,
          qty: 2,
          unit: 'tbsp',
        ),
      ],
      toolIds: [oven.id!],
      typeIds: [dinner.id!],
    ));

    await db.addFridgeItem(FridgeItem(
      ingredientId: sauce.id!,
      qty: 250,
      unit: 'ml',
      expiresOn: DateTime(2026, 12, 20),
      addedOn: DateTime(2026, 12, 1),
    ));
    await db.setToolOwned(oven.id!, true);
    await db.setSetting(KarotoTheme.accentKey, '4283215696');
    await db.setSetting(KarotoTheme.backgroundKey, 'dark');
  }

  group('экспорт', () {
    test('пользовательский экспорт содержит только свои данные', () async {
      await seedUserData();
      final raw = await backup.export(BackupKind.userContent);
      final data = jsonDecode(raw) as Map<String, dynamic>;

      expect(data['app'], 'karoto');
      expect(data['format'], 'user-content');
      expect(data['custom_recipes'], hasLength(1));
      expect(data['custom_ingredients'], hasLength(1));
      expect(data['custom_tools'], hasLength(1));
      expect(data['custom_dish_types'], hasLength(1));

      // Полные данные в пользовательский экспорт не попадают.
      expect(data.containsKey('fridge'), isFalse);
      expect(data.containsKey('settings'), isFalse);
      expect(data.containsKey('owned_tools'), isFalse);
    });

    test('полный экспорт содержит холодильник, настройки и инвентарь', () async {
      await seedUserData();
      final raw = await backup.export(BackupKind.full);
      final data = jsonDecode(raw) as Map<String, dynamic>;

      expect(data['format'], 'full');
      expect(data['fridge'], hasLength(1));
      expect(data['owned_tools'], hasLength(1));
      expect(data['settings'], isA<Map>());
      expect((data['settings'] as Map)['background_style'], 'dark');
    });

    test('встроенные рецепты в экспорт не попадают', () async {
      final raw = await backup.export(BackupKind.full);
      final data = jsonDecode(raw) as Map<String, dynamic>;
      expect(data['custom_recipes'], isEmpty);
    });

    test('имя файла различает типы и содержит дату', () {
      final now = DateTime(2026, 3, 7);
      expect(Backup.fileNameFor(BackupKind.full, now),
          'karoto-full-2026-03-07.json');
      expect(Backup.fileNameFor(BackupKind.userContent, now),
          'karoto-content-2026-03-07.json');
    });
  });

  group('проверка формата', () {
    test('пользовательский файл не принимается полным импортом', () async {
      await seedUserData();
      final raw = await backup.export(BackupKind.userContent);
      expect(
        () => backup.parse(raw, BackupKind.full),
        throwsA(isA<BackupException>()),
      );
    });

    test('полный файл не принимается импортом пользовательского контента',
        () async {
      await seedUserData();
      final raw = await backup.export(BackupKind.full);
      expect(
        () => backup.parse(raw, BackupKind.userContent),
        throwsA(isA<BackupException>()),
      );
    });

    test('чужой файл отклоняется', () {
      expect(
        () => backup.parse('{"app":"other","format":"full"}',
            BackupKind.full),
        throwsA(isA<BackupException>()),
      );
      expect(
        () => backup.parse('не json', BackupKind.full),
        throwsA(isA<BackupException>()),
      );
    });

    test('файл из будущей версии отклоняется', () async {
      await seedUserData();
      final data =
          jsonDecode(await backup.export(BackupKind.full)) as Map<String, dynamic>;
      data['version'] = 99;
      expect(
        () => backup.parse(jsonEncode(data), BackupKind.full),
        throwsA(isA<BackupException>()),
      );
    });
  });

  group('добавляющий импорт', () {
    test('добавляет новое и не дублирует существующее', () async {
      await seedUserData();
      final raw = await backup.export(BackupKind.userContent);

      // Импорт в ту же базу: всё уже есть, ничего не добавляется.
      final same = await backup.importAdditive(
        backup.parse(raw, BackupKind.userContent),
      );
      expect(same.isEmpty, isTrue);

      final recipes = await db.recipes(custom: true);
      expect(recipes, hasLength(1));
    });

    test('в пустую базу добавляет всё', () async {
      await seedUserData();
      final raw = await backup.export(BackupKind.userContent);
      await db.clearUserData();

      final summary = await backup.importAdditive(
        backup.parse(raw, BackupKind.userContent),
      );
      expect(summary.recipes, 1);
      expect(summary.ingredients, 1);
      expect(summary.tools, 1);
      expect(summary.dishTypes, 1);

      final recipes = await db.recipes(custom: true);
      expect(recipes.single.name, 'Мой личный рецепт');
      expect(recipes.single.ingredients.single.unit, 'tbsp');
      expect(recipes.single.toolIds, hasLength(1));
      expect(recipes.single.typeIds, hasLength(1));
    });

    test('не трогает холодильник и настройки', () async {
      await seedUserData();
      // Пользовательский экспорт не содержит холодильника и настроек,
      // поэтому добавление не может их изменить.
      final raw = await backup.export(BackupKind.userContent);
      await db.clearUserData();
      await db.setSetting(KarotoTheme.backgroundKey, 'white');

      await backup.importAdditive(backup.parse(raw, BackupKind.userContent));

      expect(await db.fridgeItems(), isEmpty);
      expect(await db.getSetting(KarotoTheme.backgroundKey), 'white');
    });
  });

  group('полный импорт', () {
    test('заменяет пользовательские данные и восстанавливает всё', () async {
      await seedUserData();
      final raw = await backup.export(BackupKind.full);

      // Меняем состояние: другой рецепт, другой фон, пустой холодильник.
      await db.clearUserData();
      await db.setSetting(KarotoTheme.backgroundKey, 'white');
      await db.insertIngredient(const Ingredient(
        name: 'Лишний ингредиент',
        unit: 'g',
        affordability: 3,
        isCustom: true,
      ));

      final summary = await backup.importFull(
        backup.parse(raw, BackupKind.full),
      );

      expect(summary.recipes, 1);
      expect(summary.fridgeItems, 1);
      expect(summary.ownedTools, 1);
      expect(summary.settingsApplied, isTrue);

      final recipes = await db.recipes(custom: true);
      expect(recipes.single.name, 'Мой личный рецепт');

      // Лишний ингредиент стёрт.
      final names = (await db.ingredients()).map((i) => i.name).toList();
      expect(names, isNot(contains('Лишний ингредиент')));
      expect(names, contains('Секретный соус'));

      expect(await db.getSetting(KarotoTheme.backgroundKey), 'dark');
      expect(await db.fridgeItems(), hasLength(1));
      expect(await db.ownedTools(), hasLength(1));
    });

    test('встроенные рецепты переживают полный импорт', () async {
      await seedUserData();
      final raw = await backup.export(BackupKind.full);
      await backup.importFull(backup.parse(raw, BackupKind.full));

      final builtIn = await db.recipes(custom: false);
      expect(builtIn, hasLength(120));
    });
  });

  group('удаление данных', () {
    test('стирает пользовательское и оставляет встроенное', () async {
      await seedUserData();
      await db.clearUserData();

      expect(await db.recipes(custom: true), isEmpty);
      expect(await db.recipes(custom: false), hasLength(120));
      expect(await db.fridgeItems(), isEmpty);
      expect(await db.ownedTools(), isEmpty);

      final custom = (await db.ingredients()).where((i) => i.isCustom);
      expect(custom, isEmpty);
    });

    test('не осиротяет встроенные рецепты', () async {
      await seedUserData();
      // Встроенный рецепт, ссылающийся на пользовательский ингредиент.
      final sauce = (await db.ingredients())
          .firstWhere((i) => i.name == 'Секретный соус');
      await db.saveRecipe(Recipe(
        name: 'Встроенный с особым соусом',
        isCustom: false,
        steps: '1. Полить соусом',
        ingredients: [
          RecipeIngredient(
            recipeId: 0,
            ingredientId: sauce.id!,
            qty: 1,
            unit: 'tbsp',
          ),
        ],
      ));

      await db.clearUserData();

      final d = await db.db;
      final orphans = await d.rawQuery(
        'SELECT COUNT(*) AS c FROM recipe_ingredient '
        'WHERE ingredient_id NOT IN (SELECT id FROM ingredient)',
      );
      expect(orphans.single['c'], 0);

      // Ингредиент остался, потому что на него ссылается встроенный рецепт.
      final names = (await db.ingredients()).map((i) => i.name).toList();
      expect(names, contains('Секретный соус'));
    });
  });
}
