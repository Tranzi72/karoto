import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:karoto/models.dart';
import 'package:karoto/theme.dart';
import 'package:karoto/widgets/recipe_detail_sheet.dart';

/// Рендерит последовательность кадров карточки рецепта со столовыми ложками.
/// Кадры складываются в test/frames/ и затем собираются в видео через ffmpeg.
///
/// Запуск:
///   MATERIAL_ICONS=... flutter test test/demo_frames_test.dart --update-goldens

Ingredient ing(int id, String name, String unit) =>
    Ingredient(id: id, name: name, unit: unit, affordability: 3);

Recipe spoonRecipe() => Recipe(
      id: 1,
      name: 'Салат с горчичной заправкой',
      isCustom: false,
      temporary: true,
      cookTimeSeconds: 600,
      steps: '1. Нарезать огурцы и помидоры, добавить зелень.\n'
          '2. Смешать масло, уксус, горчицу и мёд.\n'
          '3. Залить заправкой, посолить и перемешать.',
      ingredients: const [
        RecipeIngredient(recipeId: 1, ingredientId: 1, qty: 200, unit: 'g'),
        RecipeIngredient(recipeId: 1, ingredientId: 2, qty: 200, unit: 'g'),
        RecipeIngredient(recipeId: 1, ingredientId: 3, qty: 30, unit: 'g'),
        RecipeIngredient(recipeId: 1, ingredientId: 4, qty: 2, unit: 'tbsp'),
        RecipeIngredient(recipeId: 1, ingredientId: 5, qty: 1, unit: 'tbsp'),
        RecipeIngredient(recipeId: 1, ingredientId: 6, qty: 1, unit: 'tsp'),
        RecipeIngredient(recipeId: 1, ingredientId: 7, qty: 1, unit: 'tsp'),
        RecipeIngredient(recipeId: 1, ingredientId: 8, qty: 1, unit: 'tsp'),
      ],
      toolIds: const [1, 2],
      typeIds: const [1],
    );

void main() {
  setUpAll(() async {
    final font = File('assets/fonts/OpenSans.ttf').readAsBytesSync();
    final loader = FontLoader('OpenSans')
      ..addFont(Future.value(ByteData.view(font.buffer)));
    await loader.load();

    final iconPath = Platform.environment['MATERIAL_ICONS'];
    if (iconPath != null && File(iconPath).existsSync()) {
      final icons = File(iconPath).readAsBytesSync();
      final iconLoader = FontLoader('MaterialIcons')
        ..addFont(Future.value(ByteData.view(icons.buffer)));
      await iconLoader.load();
    }
  });

  // Это генератор кадров, а не проверка: без --update-goldens он сравнивает
  // с уже записанными PNG и падает. Пропускаем в обычном прогоне тестов.
  final renderFrames =
      Platform.environment['RENDER_DEMO_FRAMES'] == '1';

  testWidgets('кадры карточки рецепта', skip: !renderFrames, (tester) async {
    // Логический размер телефона 360x740 — карточка гарантированно не влезает.
    tester.view.physicalSize = const Size(1080, 1560);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    final recipe = spoonRecipe();
    final names = {
      1: ing(1, 'Огурец', 'g'),
      2: ing(2, 'Помидор', 'g'),
      3: ing(3, 'Лук зелёный', 'g'),
      4: ing(4, 'Масло растительное', 'tbsp'),
      5: ing(5, 'Уксус', 'tbsp'),
      6: ing(6, 'Горчица', 'tsp'),
      7: ing(7, 'Мёд', 'tsp'),
      8: ing(8, 'Соль', 'tsp'),
    };

    // Масло и горчица есть, уксуса мало, мёда нет.
    final lines = [
      IngredientLine(
          ingredient: names[1]!,
          qty: 200,
          unit: 'g',
          availability: IngredientAvailability.have),
      IngredientLine(
          ingredient: names[2]!,
          qty: 200,
          unit: 'g',
          availability: IngredientAvailability.have),
      IngredientLine(
          ingredient: names[3]!,
          qty: 30,
          unit: 'g',
          availability: IngredientAvailability.have),
      IngredientLine(
          ingredient: names[4]!,
          qty: 2,
          unit: 'tbsp',
          availability: IngredientAvailability.have),
      IngredientLine(
          ingredient: names[5]!,
          qty: 1,
          unit: 'tbsp',
          availability: IngredientAvailability.partial),
      IngredientLine(
          ingredient: names[6]!,
          qty: 1,
          unit: 'tsp',
          availability: IngredientAvailability.have),
      IngredientLine(
          ingredient: names[7]!,
          qty: 1,
          unit: 'tsp',
          availability: IngredientAvailability.missing),
      IngredientLine(
          ingredient: names[8]!,
          qty: 1,
          unit: 'tsp',
          availability: IngredientAvailability.have),
    ];

    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: KarotoTheme.build(),
        home: Scaffold(
          body: RecipeDetailSheet(
            recipe: recipe,
            toolNames: const {1: 'Нож', 2: 'Разделочная доска'},
            typeNames: const {1: 'Закуска'},
            lines: lines,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final scrollable = find.byType(Scrollable).last;

    // Кадр 0: верх карточки.
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('frames/frame_00.png'),
    );

    // 18 кадров плавной прокрутки вниз.
    for (var i = 1; i <= 18; i++) {
      await tester.drag(scrollable, const Offset(0, -22));
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('frames/frame_${i.toString().padLeft(2, '0')}.png'),
      );
    }
  });
}
