import 'package:flutter_test/flutter_test.dart';
import 'package:karoto/logic/reminders.dart';
import 'package:karoto/models.dart';

FridgeItem _item({
  required DateTime addedOn,
  required DateTime expiresOn,
}) =>
    FridgeItem(
      id: 1,
      ingredientId: 1,
      qty: 1,
      unit: 'шт',
      expiresOn: expiresOn,
      addedOn: addedOn,
    );

void main() {
  final now = DateTime(2026, 12, 11, 14, 38);

  group('reminderTimeFor', () {
    test('продукт без срока не планируется', () {
      final item = FridgeItem(
        id: 1,
        ingredientId: 1,
        qty: 1,
        unit: 'шт',
        expiresOn: null,
        addedOn: now,
      );
      expect(reminderTimeFor(item, now), isNull);
    });

    test('срок истекает сегодня — напоминаем сразу', () {
      // Регрессия: раньше такой продукт молча пропускался.
      final item = _item(
        addedOn: now.subtract(const Duration(days: 3)),
        expiresOn: DateTime(2026, 12, 11),
      );
      final when = reminderTimeFor(item, now);
      expect(when, isNotNull);
      expect(when!.isAfter(now), isTrue);
      expect(when.difference(now).inSeconds, lessThanOrEqualTo(10));
    });

    test('срок истекает завтра — напоминаем сразу', () {
      final item = _item(
        addedOn: now.subtract(const Duration(days: 3)),
        expiresOn: DateTime(2026, 12, 12),
      );
      final when = reminderTimeFor(item, now);
      expect(when, isNotNull);
      expect(when!.difference(now).inSeconds, lessThanOrEqualTo(10));
    });

    test('долгий срок — напоминание в 10:00 дня порога', () {
      // 30 дней хранения -> порог 3 дня -> за 3 дня до срока, в 10:00.
      final item = _item(
        addedOn: DateTime(2026, 12, 1),
        expiresOn: DateTime(2026, 12, 31),
      );
      final when = reminderTimeFor(item, now);
      expect(when, DateTime(2026, 12, 28, 10));
    });

    test('срок уже прошёл — не планируется', () {
      final item = _item(
        addedOn: now.subtract(const Duration(days: 10)),
        expiresOn: DateTime(2026, 12, 9),
      );
      expect(reminderTimeFor(item, now), isNull);
    });

    test('порог ещё впереди — время в будущем', () {
      final item = _item(
        addedOn: now,
        expiresOn: DateTime(2026, 12, 21),
      );
      final when = reminderTimeFor(item, now);
      expect(when, isNotNull);
      expect(when!.isAfter(now), isTrue);
    });
  });
}
