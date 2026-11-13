import 'package:flutter/material.dart';

/// Нарисованные иконки доступности: морковь и кусок мяса.
///
/// Рисуются путями, а не эмодзи: цветные эмодзи зависят от системного
/// шрифта, а на урезанных сборках Android их просто нет — вместо картинки
/// пользователь увидит пустой квадрат. Векторные пути выглядят одинаково
/// везде и масштабируются без потерь.

/// Морковь — дешёвый продукт, левый край шкалы доступности.
class CarrotIcon extends StatelessWidget {
  final double size;

  const CarrotIcon({super.key, this.size = 20});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _CarrotPainter()),
    );
  }
}

/// Кусок мяса — дорогой продукт, правый край шкалы доступности.
class SteakIcon extends StatelessWidget {
  final double size;

  const SteakIcon({super.key, this.size = 20});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _SteakPainter()),
    );
  }
}

class _CarrotPainter extends CustomPainter {
  static const _orange = Color(0xFFE8752B);
  static const _orangeDark = Color(0xFFC85C1A);
  static const _green = Color(0xFF4C9A3F);
  static const _greenDark = Color(0xFF3A7A30);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // Ботва: три листа, расходящихся веером от основания.
    final leaf = Paint()..style = PaintingStyle.fill;
    leaf.color = _green;
    canvas.drawPath(
      Path()
        ..moveTo(w * 0.50, h * 0.34)
        ..quadraticBezierTo(w * 0.30, h * 0.20, w * 0.24, h * 0.06)
        ..quadraticBezierTo(w * 0.44, h * 0.14, w * 0.50, h * 0.32)
        ..close(),
      leaf,
    );
    leaf.color = _greenDark;
    canvas.drawPath(
      Path()
        ..moveTo(w * 0.50, h * 0.34)
        ..quadraticBezierTo(w * 0.52, h * 0.16, w * 0.56, h * 0.04)
        ..quadraticBezierTo(w * 0.70, h * 0.16, w * 0.56, h * 0.34)
        ..close(),
      leaf,
    );
    leaf.color = _green;
    canvas.drawPath(
      Path()
        ..moveTo(w * 0.50, h * 0.34)
        ..quadraticBezierTo(w * 0.68, h * 0.20, w * 0.78, h * 0.08)
        ..quadraticBezierTo(w * 0.74, h * 0.28, w * 0.54, h * 0.36)
        ..close(),
      leaf,
    );

    // Корнеплод: сужается книзу, верх скруглён.
    final body = Path()
      ..moveTo(w * 0.30, h * 0.34)
      ..quadraticBezierTo(w * 0.50, h * 0.28, w * 0.70, h * 0.34)
      ..quadraticBezierTo(w * 0.66, h * 0.66, w * 0.50, h * 0.96)
      ..quadraticBezierTo(w * 0.34, h * 0.66, w * 0.30, h * 0.34)
      ..close();
    canvas.drawPath(body, Paint()..color = _orange);

    // Бороздки — две короткие дуги, чтобы читалось как морковь.
    final groove = Paint()
      ..color = _orangeDark
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.055
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(w * 0.40, h * 0.48),
      Offset(w * 0.46, h * 0.50),
      groove,
    );
    canvas.drawLine(
      Offset(w * 0.56, h * 0.58),
      Offset(w * 0.62, h * 0.60),
      groove,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _SteakPainter extends CustomPainter {
  static const _meat = Color(0xFFB04A3A);
  static const _meatDark = Color(0xFF8C3529);
  static const _fat = Color(0xFFF0E2D0);
  static const _bone = Color(0xFFFBF6EE);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // Кость слева — небольшой кружок с перемычкой.
    final bone = Paint()..color = _bone;
    canvas.drawCircle(Offset(w * 0.20, h * 0.42), w * 0.11, bone);
    canvas.drawCircle(Offset(w * 0.20, h * 0.62), w * 0.11, bone);
    canvas.drawRect(
      Rect.fromLTWH(w * 0.16, h * 0.40, w * 0.10, h * 0.24),
      bone,
    );

    // Мясо — овальная масса справа от кости.
    final body = Path()
      ..moveTo(w * 0.34, h * 0.28)
      ..quadraticBezierTo(w * 0.62, h * 0.14, w * 0.84, h * 0.30)
      ..quadraticBezierTo(w * 0.98, h * 0.48, w * 0.86, h * 0.68)
      ..quadraticBezierTo(w * 0.66, h * 0.88, w * 0.42, h * 0.76)
      ..quadraticBezierTo(w * 0.26, h * 0.62, w * 0.34, h * 0.28)
      ..close();
    canvas.drawPath(body, Paint()..color = _meat);

    // Жировая кромка по верхнему краю.
    final fat = Paint()
      ..color = _fat
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.075
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(
      Path()
        ..moveTo(w * 0.38, h * 0.34)
        ..quadraticBezierTo(w * 0.62, h * 0.22, w * 0.82, h * 0.36),
      fat,
    );

    // Прожилка внутри мяса.
    final vein = Paint()
      ..color = _meatDark
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.05
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(
      Path()
        ..moveTo(w * 0.48, h * 0.52)
        ..quadraticBezierTo(w * 0.62, h * 0.46, w * 0.76, h * 0.54),
      vein,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
