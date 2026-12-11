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

    test('срок уже прошёл — «скоро истекает» не планируется', () {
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

  group('expiredTimeFor', () {
    test('срок истекает сегодня — сообщаем завтра в 10:00', () {
      final item = _item(
        addedOn: now.subtract(const Duration(days: 3)),
        expiresOn: DateTime(2026, 12, 11),
      );
      expect(expiredTimeFor(item, now), DateTime(2026, 12, 12, 10));
    });

    test('срок истёк вчера, сейчас до 10:00 — сообщаем сегодня в 10:00', () {
      final morning = DateTime(2026, 12, 11, 8, 0);
      final item = _item(
        addedOn: morning.subtract(const Duration(days: 3)),
        expiresOn: DateTime(2026, 12, 10),
      );
      expect(expiredTimeFor(item, morning), DateTime(2026, 12, 11, 10));
    });

    test('срок истёк давно — не планируем, чтобы не повторять', () {
      final item = _item(
        addedOn: now.subtract(const Duration(days: 30)),
        expiresOn: DateTime(2026, 11, 1),
      );
      expect(expiredTimeFor(item, now), isNull);
    });

    test('продукт без срока не планируется', () {
      final item = FridgeItem(
        id: 1,
        ingredientId: 1,
        qty: 1,
        unit: 'шт',
        expiresOn: null,
        addedOn: now,
      );
      expect(expiredTimeFor(item, now), isNull);
    });
  });

  group('remindersFor', () {
    test('продукт со сроком в будущем — «скоро истекает» и затем «истёк»', () {
      final item = _item(
        addedOn: now,
        expiresOn: DateTime(2026, 12, 21),
      );
      final list = remindersFor(item, now);
      // Оба напоминания уместны: одно до истечения, второе — после.
      expect(list, hasLength(2));
      expect(list[0].kind, ReminderKind.expiringSoon);
      expect(list[1].kind, ReminderKind.expired);
      expect(list[0].when.isBefore(DateTime(2026, 12, 21)), isTrue);
      expect(list[1].when, DateTime(2026, 12, 22, 10));
    });

    test('срок истекает сегодня — два напоминания', () {
      final item = _item(
        addedOn: now.subtract(const Duration(days: 3)),
        expiresOn: DateTime(2026, 12, 11),
      );
      final list = remindersFor(item, now);
      expect(list.map((r) => r.kind),
          containsAll([ReminderKind.expiringSoon, ReminderKind.expired]));
    });

    test('срок истёк давно — напоминаний нет', () {
      final item = _item(
        addedOn: now.subtract(const Duration(days: 30)),
        expiresOn: DateTime(2026, 11, 1),
      );
      expect(remindersFor(item, now), isEmpty);
    });
  });

  group('тексты уведомлений', () {
    final expiry = DateTime(2026, 12, 12);

    test('заголовок «скоро истекает»', () {
      expect(reminderTitle(ReminderKind.expiringSoon),
          'У продукта истекает срок годности');
    });

    test('текст «скоро истекает»', () {
      expect(
        reminderBody(ReminderKind.expiringSoon, expiry, 'Авокадо'),
        'В 12.12.26 истечёт срок годности следующего продукта: Авокадо.',
      );
    });

    test('заголовок «истёк»', () {
      expect(reminderTitle(ReminderKind.expired), 'Истёк срок годности');
    });

    test('текст «истёк»', () {
      expect(
        reminderBody(ReminderKind.expired, expiry, 'Авокадо'),
        'В 12.12.26 истёк срок годности следующего продукта: Авокадо.',
      );
    });

    test('дата дополняется нулями', () {
      expect(formatReminderDate(DateTime(2027, 1, 5)), '05.01.27');
    });
  });
}
