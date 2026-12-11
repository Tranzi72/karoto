import '../models.dart';

/// Момент, когда нужно показать напоминание о сроке годности, или `null`,
/// если напоминание не требуется.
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

  // Срок уже прошёл — напоминать не о чем.
  if (expDay.isBefore(today)) return null;

  final notifyDay = expDay.subtract(Duration(days: item.notifyThresholdDays));
  final when = DateTime(notifyDay.year, notifyDay.month, notifyDay.day, 10);
  if (when.isBefore(now)) {
    return now.add(const Duration(seconds: 5));
  }
  return when;
}
