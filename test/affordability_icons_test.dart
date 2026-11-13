import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:karoto/widgets/affordability_icons.dart';

/// Проверяет, что нарисованные иконки действительно рисуют фигуры,
/// а не остаются пустыми. Считает долю пикселей нужного цвета.

Future<Map<String, int>> _countColours(
  WidgetTester tester,
  Widget icon,
) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        backgroundColor: Colors.white,
        body: Center(
          child: RepaintBoundary(
            child: SizedBox(width: 64, height: 64, child: icon),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();

  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byType(RepaintBoundary).first,
  );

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

  // Иконка занимает 64x64 в центре кадра 200x200. Считаем только внутри
  // её области, иначе доля цвета размывается пустым фоном.
  final left = (width - 64) ~/ 2;
  final top = (height - 64) ~/ 2;

  var orange = 0;
  var green = 0;
  var meat = 0;
  var total = 0;
  for (var y = top; y < top + 64; y++) {
    for (var x = left; x < left + 64; x++) {
      final i = (y * width + x) * 4;
      final r = bytes[i];
      final g = bytes[i + 1];
      final b = bytes[i + 2];
      total++;
      // Морковь: оранжевый корнеплод.
      if (r > 180 && g > 80 && g < 160 && b < 90) orange++;
      // Ботва: зелёный.
      if (g > 110 && r < 120 && b < 110) green++;
      // Мясо: тёмно-красный.
      if (r > 120 && r < 210 && g < 110 && b < 100) meat++;
    }
  }
  return {
    'orange': orange,
    'green': green,
    'meat': meat,
    'total': total,
  };
}

void main() {
  setUpAll(() async {
    final font = File('assets/fonts/OpenSans.ttf').readAsBytesSync();
    final loader = FontLoader('OpenSans')
      ..addFont(Future.value(ByteData.view(font.buffer)));
    await loader.load();
  });

  testWidgets('морковь рисуется оранжевым и зелёным', (tester) async {
    tester.view.physicalSize = const Size(200, 200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final counts = await _countColours(tester, const CarrotIcon(size: 64));
    final orangeRatio = counts['orange']! / counts['total']!;
    final greenRatio = counts['green']! / counts['total']!;

    expect(orangeRatio, greaterThan(0.05),
        reason: 'оранжевого корнеплода почти нет: $counts');
    expect(greenRatio, greaterThan(0.01),
        reason: 'зелёной ботвы почти нет: $counts');
  });

  testWidgets('мясо рисуется тёмно-красным', (tester) async {
    tester.view.physicalSize = const Size(200, 200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final counts = await _countColours(tester, const SteakIcon(size: 64));
    final meatRatio = counts['meat']! / counts['total']!;

    expect(meatRatio, greaterThan(0.05),
        reason: 'красного мяса почти нет: $counts');
  });
}
