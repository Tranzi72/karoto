import '../models.dart';

/// Что именно сообщает напоминание.
enum ReminderKind {
  /// Срок годности скоро истечёт.
  expiringSoon,

  /// Срок годности уже истёк.
  expired,
}

/// Одно запланированное напоминание: тип и момент показа.
class Reminder {
  final ReminderKind kind;
  final DateTime when;

  const Reminder(this.kind, this.when);
}

/// Формат даты в уведомлениях: `дд.мм.гг`.
String formatReminderDate(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}.'
    '${d.month.toString().padLeft(2, '0')}.'
    '${d.year % 100}';

/// Заголовок уведомления.
String reminderTitle(ReminderKind kind) => switch (kind) {
      ReminderKind.expiringSoon => 'У продукта истекает срок годности',
      ReminderKind.expired => 'Истёк срок годности',
    };

/// Текст уведомления.
String reminderBody(ReminderKind kind, DateTime expiry, String name) =>
    switch (kind) {
      ReminderKind.expiringSoon =>
        'В ${formatReminderDate(expiry)} истечёт срок годности '
            'следующего продукта: $name.',
      ReminderKind.expired =>
        'В ${formatReminderDate(expiry)} истёк срок годности '
            'следующего продукта: $name.',
    };

/// Момент напоминания «срок скоро истечёт», или `null`, если оно не нужно.
///
/// Правило: напомнить в 10:00 того дня, когда до истечения остаётся порог
/// продукта (10% срока хранения, но не меньше суток). Если этот момент уже
/// прошёл, а продукт ещё не истёк (срок истекает сегодня или порог наступил
/// раньше), напоминаем сразу.
///
/// `now` передаётся явно, чтобы логику можно было проверить тестом.
DateTime? reminderTimeFor(FridgeItem item, DateTime now) {
  final expiry = item.expiresOn;
  if (expiry == null) return null;

  final today = DateTime(now.year, now.month, now.day);
  final expDay = DateTime(expiry.year, expiry.month, expiry.day);

  // Срок уже прошёл — об этом сообщает отдельное напоминание.
  if (expDay.isBefore(today)) return null;

  final notifyDay = expDay.subtract(Duration(days: item.notifyThresholdDays));
  final when = DateTime(notifyDay.year, notifyDay.month, notifyDay.day, 10);
  if (when.isBefore(now)) {
    return now.add(const Duration(seconds: 5));
  }
  return when;
}

/// Момент напоминания «срок истёк», или `null`, если оно не нужно.
///
/// Сообщаем на следующее утро после истечения, в 10:00. Если этот момент
/// уже в прошлом (продукт истёк давно, например до установки этой версии),
/// напоминание не планируется: иначе каждый пересчёт расписания при
/// открытии холодильника показывал бы его заново.
DateTime? expiredTimeFor(FridgeItem item, DateTime now) {
  final expiry = item.expiresOn;
  if (expiry == null) return null;

  final expDay = DateTime(expiry.year, expiry.month, expiry.day);
  final when = DateTime(expDay.year, expDay.month, expDay.day + 1, 10);

  if (!when.isAfter(now)) return null;
  return when;
}

/// Все напоминания по одному продукту на момент `now`.
List<Reminder> remindersFor(FridgeItem item, DateTime now) {
  final result = <Reminder>[];
  final soon = reminderTimeFor(item, now);
  if (soon != null) result.add(Reminder(ReminderKind.expiringSoon, soon));
  final expired = expiredTimeFor(item, now);
  if (expired != null) result.add(Reminder(ReminderKind.expired, expired));
  return result;
}
