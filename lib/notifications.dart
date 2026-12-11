import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'logic/reminders.dart';
import 'models.dart';

/// Локальные уведомления о скором истечении срока годности.
///
/// Правило: напоминание приходит, когда до конца срока остаётся 10% времени
/// хранения (считая от даты добавления продукта) или один день — что больше.
class Notifications {
  static final _plugin = FlutterLocalNotificationsPlugin();
  static bool _ready = false;

  static const _channelId = 'karoto_expiry';

  static Future<void> init() async {
    if (_ready) return;
    tzdata.initializeTimeZones();
    try {
      final name = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(name));
    } catch (_) {
      tz.setLocalLocation(tz.getLocation('UTC'));
    }

    // Инициализация не должна ронять запуск: при ошибке плагина (например,
    // вырезанной иконке) приложение обязано открыться без напоминаний.
    try {
      const android = AndroidInitializationSettings('ic_notification');
      const ios = DarwinInitializationSettings();
      await _plugin
          .initialize(const InitializationSettings(android: android, iOS: ios))
          .timeout(const Duration(seconds: 5));

      final androidImpl = _plugin
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>();
      await androidImpl?.requestNotificationsPermission();
      _ready = true;
    } catch (_) {
      _ready = false;
    }
  }

  /// Включены ли уведомления на уровне системы (разрешение выдано).
  static Future<bool> areEnabled() async {
    final impl = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    if (impl == null) return false;
    return await impl.areNotificationsEnabled() ?? false;
  }

  /// Повторно запрашивает разрешение (показывается системный диалог).
  static Future<void> requestPermission() async {
    final impl = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    await impl?.requestNotificationsPermission();
  }

  /// Пересоздаёт расписание для всех продуктов холодильника.
  static Future<void> reschedule(List<FridgeItem> items,
      Map<int, Ingredient> byId) async {
    if (!_ready) return;
    await _plugin.cancelAll();

    final now = DateTime.now();
    var id = 0;
    for (final item in items) {
      final when = reminderTimeFor(item, now);
      if (when == null) continue;

      final name = byId[item.ingredientId]?.name ?? 'Продукт';
      await _plugin.zonedSchedule(
        id++,
        'Скоро истекает срок',
        '$name — срок годности истекает ${_fmt(item.expiresOn!)}.',
        tz.TZDateTime.from(when, tz.local),
        const NotificationDetails(
          android: AndroidNotificationDetails(
            _channelId,
            'Сроки годности',
            channelDescription: 'Напоминания о продуктах, которые скоро испортятся',
            icon: 'ic_notification',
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
