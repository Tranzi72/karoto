import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:karoto/models.dart';
import 'package:karoto/theme.dart';
import 'package:karoto/widgets/recipe_detail_sheet.dart';

/// Карточка рецепта с длинным списком ингредиентов и шагов должна
/// прокручиваться до последнего шага, и он не должен прятаться под
/// системной панелью навигации (edge-to-edge на Android 15+).

const navBar = 48.0;

Recipe longRecipe() => Recipe(
  id: 1,
  name: 'Борщ',
  isCustom: false,
  cookTimeSeconds: 7200,
  steps: [
    for (var i = 1; i <= 7; i++) '$i. Шаг номер $i, довольно длинный текст.',
  ].join('\n'),
  ingredients: [
    for (var i = 1; i <= 12; i++)
      RecipeIngredient(recipeId: 1, ingredientId: i, qty: 100, unit: 'g'),
  ],
  toolIds: const [1, 2, 3, 4, 5],
  typeIds: const [1, 2],
);

Future<void> openSheet(WidgetTester tester, Widget sheet) async {
  tester.view.physicalSize = const Size(1080, 2040);
  tester.view.devicePixelRatio = 3.0;
  tester.view.viewPadding = const FakeViewPadding(top: 72, bottom: navBar * 3);
  tester.view.padding = const FakeViewPadding(top: 72, bottom: navBar * 3);
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    MaterialApp(
      theme: KarotoTheme.build(),
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => showModalBottomSheet(
              context: context,
              isScrollControlled: true,
              backgroundColor: Colors.transparent,
              builder: (_) => sheet,
            ),
            child: const Text('open'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('последний шаг прокручивается выше панели навигации', (
    tester,
  ) async {
    await openSheet(
      tester,
      RecipeDetailSheet(
        recipe: longRecipe(),
        toolNames: const {
          1: 'Нож',
          2: 'Доска',
          3: 'Кастрюля',
          4: 'Тёрка',
          5: 'Половник',
        },
        typeNames: const {1: 'Обед', 2: 'Основное блюдо'},
      ),
    );

    final screenH = tester.view.physicalSize.height / 3.0;
    final steps = find.textContaining('7. Шаг номер 7', skipOffstage: false);

    // Прокручиваем до конца.
    for (var i = 0; i < 10; i++) {
      await tester.drag(find.byType(ListView), const Offset(0, -400));
      await tester.pumpAndSettle();
    }
    expect(steps, findsOneWidget);
    expect(
      tester.getRect(steps).bottom,
      lessThanOrEqualTo(screenH - navBar),
      reason: 'последний шаг остаётся под панелью навигации',
    );
  });

  testWidgets('в базе рецептов показываются названия ингредиентов', (
    tester,
  ) async {
    await openSheet(
      tester,
      RecipeDetailSheet(
        recipe: longRecipe(),
        toolNames: const {},
        typeNames: const {},
        ingredientNames: {
          for (var i = 1; i <= 12; i++)
            i: Ingredient(
              id: i,
              name: 'Продукт $i',
              unit: 'g',
              affordability: 3,
            ),
        },
      ),
    );
    expect(find.text('• Продукт 1 — 100 г'), findsOneWidget);
  });
}
