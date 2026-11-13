import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';

/// Генерирует иконки лаунчера всех плотностей из одного исходника.
///
/// Запуск:
///   flutter test test/generate_icons_test.dart --update-goldens
///
/// Исходник: assets/brand/app_icon.png
/// Результат: android/app/src/main/res/mipmap-*/ic_launcher.png
///            и foreground для adaptive icon.

const _densities = <String, int>{
  'mdpi': 48,
  'hdpi': 72,
  'xhdpi': 96,
  'xxhdpi': 144,
  'xxxhdpi': 192,
};

/// Adaptive icon: foreground рисуется в 108dp, безопасная зона — центральные 66dp.
const _adaptiveForeground = <String, int>{
  'mdpi': 108,
  'hdpi': 162,
  'xhdpi': 216,
  'xxhdpi': 324,
  'xxxhdpi': 432,
};

Future<Uint8List> _resizePng(Uint8List src, int size, {double inset = 0}) async {
  final codec = await ui.instantiateImageCodec(src);
  final frame = await codec.getNextFrame();
  final image = frame.image;

  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);
  final target = size.toDouble();
  final inner = target * (1 - inset * 2);
  final offset = (target - inner) / 2;

  final paint = ui.Paint()..filterQuality = ui.FilterQuality.high;
  canvas.drawImageRect(
    image,
    ui.Rect.fromLTWH(
      0,
      0,
      image.width.toDouble(),
      image.height.toDouble(),
    ),
    ui.Rect.fromLTWH(offset, offset, inner, inner),
    paint,
  );
  final picture = recorder.endRecording();
  final scaled = await picture.toImage(size, size);
  final data = await scaled.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  scaled.dispose();
  return data!.buffer.asUint8List();
}

void main() {
  // Генератор, а не проверка: пишет файлы в res/. Пропускаем в обычном прогоне.
  final generate = Platform.environment['GENERATE_ICONS'] == '1';

  test('генерирует иконки лаунчера', skip: !generate, () async {
    final src = File('assets/brand/app_icon.png').readAsBytesSync();

    for (final entry in _densities.entries) {
      final dir = Directory('android/app/src/main/res/mipmap-${entry.key}');
      if (!dir.existsSync()) dir.createSync(recursive: true);
      final png = await _resizePng(src, entry.value);
      File('${dir.path}/ic_launcher.png').writeAsBytesSync(png);
      stdout.writeln('${entry.key}: ${entry.value}px');
    }

    // Adaptive icon foreground: арт занимает центральные ~66% площади,
    // остальное — прозрачный запас под обрезку лаунчером.
    for (final entry in _adaptiveForeground.entries) {
      final dir = Directory('android/app/src/main/res/mipmap-${entry.key}');
      final png = await _resizePng(src, entry.value, inset: 0.17);
      File('${dir.path}/ic_launcher_foreground.png').writeAsBytesSync(png);
      stdout.writeln('${entry.key} foreground: ${entry.value}px');
    }
  });
}
