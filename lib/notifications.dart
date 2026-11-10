import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'models.dart';

/// Локальные уведомления о скором истечении срока годности.
///
/// Правило: напоминание приходит, когда до конца срока остаётся 10% времени
/// хранения (считая от даты добавления продукта) или один день — что больше.
class Notifications {
  static final _plugin = FlutterLocalNotificationsPlugin();
  static bool _ready = false;

  static Future<void> init() async {
    if (_ready) return;
    tzdata.initializeTimeZones();
    try {
      final name = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(name));
    } catch (_) {
      tz.setLocalLocation(tz.getLocation('UTC'));
    }

    const android = AndroidInitializationSettings('@mipmap/ic_launcher');
    const ios = DarwinInitializationSettings();
    await _plugin.initialize(
      const InitializationSettings(android: android, iOS: ios),
    );

    final androidImpl = _plugin
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
    await androidImpl?.requestNotificationsPermission();
    _ready = true;
  }

  /// Пересоздаёт расписание для всех продуктов холодильника.
  static Future<void> reschedule(List<FridgeItem> items,
      Map<int, Ingredient> byId) async {
    if (!_ready) return;
    await _plugin.cancelAll();

    var id = 0;
    for (final item in items) {
      final expiry = item.expiresOn;
      if (expiry == null) continue;

      // День, когда нужно напомнить: срок минус порог.
      final notifyDay = expiry.subtract(Duration(days: item.notifyThresholdDays));
      final now = DateTime.now();
      var when = DateTime(notifyDay.year, notifyDay.month, notifyDay.day, 10);
      if (when.isBefore(now)) {
        // Если порог уже прошёл, но срок ещё не истёк — напомнить сейчас.
        if (expiry.isAfter(now)) {
          when = now.add(const Duration(seconds: 5));
        } else {
          continue;
        }
      }

      final name = byId[item.ingredientId]?.name ?? 'Продукт';
      await _plugin.zonedSchedule(
        id++,
        'Скоро истекает срок',
        '$name — срок годности истекает ${_fmt(expiry)}.',
        tz.TZDateTime.from(when, tz.local),
        const NotificationDetails(
          android: AndroidNotificationDetails(
            'karoto_expiry',
            'Сроки годности',
            channelDescription: 'Напоминания о продуктах, которые скоро испортятся',
            importance: Importance.defaultImportance,
            priority: Priority.defaultPriority,
          ),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );
    }
  }

  static String _fmt(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.${d.year % 100}';
}
