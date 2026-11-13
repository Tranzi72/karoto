import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:karoto/models.dart';
import 'package:karoto/theme.dart';
import 'package:karoto/widgets/recipe_detail_sheet.dart';

/// Проверяет, что карточка рецепта непрозрачна.
///
/// Прошлая версия рисовалась без собственного фона, и на затемнённой
/// подложке текст просвечивал. Рендер на белом Scaffold этого не ловил,
/// потому что прозрачное и белое выглядят одинаково. Здесь карточка
/// кладётся поверх ярко-красной подложки: если фон не закрашен,
/// пиксели останутся красными.

Ingredient ing(int id, String name, String unit) =>
    Ingredient(id: id, name: name, unit: unit, affordability: 3);

Recipe recipe() => Recipe(
      id: 1,
      name: 'Тестовый рецепт',
      isCustom: false,
      cookTimeSeconds: 600,
      steps: '1. Шаг один.\n2. Шаг два.',
      ingredients: const [
        RecipeIngredient(recipeId: 1, ingredientId: 1, qty: 200, unit: 'g'),
        RecipeIngredient(recipeId: 1, ingredientId: 2, qty: 1, unit: 'tbsp'),
      ],
      toolIds: const [1],
      typeIds: const [1],
    );

void main() {
  setUpAll(() async {
    final font = File('assets/fonts/OpenSans.ttf').readAsBytesSync();
    final loader = FontLoader('OpenSans')
      ..addFont(Future.value(ByteData.view(font.buffer)));
    await loader.load();
  });

  testWidgets('карточка рецепта имеет непрозрачный фон', (tester) async {
    tester.view.physicalSize = const Size(1080, 1560);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    final lines = [
      IngredientLine(
          ingredient: ing(1, 'Огурец', 'g'),
          qty: 200,
          unit: 'g',
          availability: IngredientAvailability.have),
      IngredientLine(
          ingredient: ing(2, 'Масло растительное', 'tbsp'),
          qty: 1,
          unit: 'tbsp',
          availability: IngredientAvailability.have),
    ];

    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: KarotoTheme.build(),
        home: Scaffold(
          body: Stack(
            children: [
              // Яркая подложка: любой незакрашенный пиксель будет виден.
              Positioned.fill(
                child: Container(color: const Color(0xFFFF0000)),
              ),
              RecipeDetailSheet(
                recipe: recipe(),
                toolNames: const {1: 'Нож'},
                typeNames: const {1: 'Закуска'},
                lines: lines,
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byType(RepaintBoundary).first,
    );

    // toImage/toByteData требуют настоящего асинхронного цикла,
    // иначе тест зависает навсегда.
    late Uint8List bytes;
    late int width;
    late int height;
    await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 1.0);
      final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      bytes = data!.buffer.asUint8List();
      width = image.width;
      height = image.height;
      image.dispose();
    });

    // Считаем пиксели, совпадающие с подложкой (чистый красный).
    var redPixels = 0;
    var sampled = 0;
    for (var y = 0; y < height; y += 7) {
      for (var x = 0; x < width; x += 7) {
        final i = (y * width + x) * 4;
        final r = bytes[i];
        final g = bytes[i + 1];
        final b = bytes[i + 2];
        sampled++;
        if (r > 240 && g < 40 && b < 40) redPixels++;
      }
    }

    // Подложка видна только над карточкой (сверху), не внутри неё.
    // Если карточка прозрачна, красный занимает почти весь кадр.
    final ratio = redPixels / sampled;
    expect(
      ratio,
      lessThan(0.35),
      reason: 'Карточка просвечивает: ${(ratio * 100).toStringAsFixed(1)}% '
          'пикселей — цвет подложки',
    );
  });
}
