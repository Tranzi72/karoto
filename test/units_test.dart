import 'package:flutter_test/flutter_test.dart';
import 'package:karoto/logic/units.dart';

void main() {
  group('единицы измерения', () {
    test('кг и л переводятся в базовые единицы', () {
      expect(toBase(1, 'kg'), 1000);
      expect(toBase(2.5, 'kg'), 2500);
      expect(toBase(1, 'l'), 1000);
      expect(baseUnit('kg'), 'g');
      expect(baseUnit('l'), 'ml');
    });

    test('граммы и миллилитры не меняются', () {
      expect(toBase(500, 'g'), 500);
      expect(toBase(250, 'ml'), 250);
      expect(baseUnit('g'), 'g');
      expect(baseUnit('piece'), 'piece');
    });

    test('крупные значения печатаются как кг и л', () {
      expect(formatQty(1000, 'g'), '1 кг');
      expect(formatQty(2000, 'g'), '2 кг');
      expect(formatQty(1000, 'ml'), '1 л');
      expect(formatQty(500, 'g'), '500 г');
      expect(formatQty(1500, 'g'), '1500 г');
      expect(formatQty(3, 'piece'), '3 шт');
    });

    test('все единицы имеют подпись', () {
      for (final key in unitOptions.keys) {
        expect(unitLabel(key), isNotEmpty);
      }
      expect(unitOptions.containsKey('kg'), isTrue);
      expect(unitOptions.containsKey('l'), isTrue);
    });
  });
}
