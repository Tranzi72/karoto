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
  static Future<void> _rescheduling = Future.value();

  static const diagnosticsEnabled = bool.fromEnvironment(
    'KAROTO_NOTIFICATION_DIAGNOSTICS',
  );
  static const _diagnosticKey = 'karoto:diagnostic:expired:v1';
  // Reserved for diagnostics; fridge alarm IDs are allocated from zero.
  static const _diagnosticId = 0x7fffffff;

  static Future<void> startExpiryDiagnostic() => _serialize(() async {
    if (!diagnosticsEnabled || !_ready || !await areEnabled()) {
      throw StateError('Notification diagnostics unavailable');
    }
    final now = DateTime.now();
    final expiry = DateTime(now.year, now.month, now.day - 2);
    const kind = ReminderKind.expired;
    await _plugin.cancel(_diagnosticId);
    await _schedule(
      _diagnosticId,
      kind,
      expiry,
      'Тестовый продукт',
      now.add(const Duration(seconds: 30)),
      _diagnosticKey,
    );
  });

  static Future<void> cancelExpiryDiagnostic() => _serialize(() async {
    if (diagnosticsEnabled && _ready) await _plugin.cancel(_diagnosticId);
  });

  static Future<bool> expiryDiagnosticPending() async {
    if (!diagnosticsEnabled || !_ready) return false;
    await _rescheduling;
    return (await _plugin.pendingNotificationRequests()).any(
      (request) =>
          request.id == _diagnosticId && request.payload == _diagnosticKey,
    );
  }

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
            AndroidFlutterLocalNotificationsPlugin
          >();
      await androidImpl?.requestNotificationsPermission();
      _ready = true;
    } catch (_) {
      _ready = false;
    }
  }

  /// Включены ли уведомления на уровне системы (разрешение выдано).
  static Future<bool> areEnabled() async {
    final impl = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (impl == null) return false;
    return await impl.areNotificationsEnabled() ?? false;
  }

  /// Повторно запрашивает разрешение (показывается системный диалог).
  static Future<void> requestPermission() async {
    final impl = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    await impl?.requestNotificationsPermission();
  }

  // Stable identity for a one-shot expired alert, including the expiry date
  // so edits or replacement fridge rows do not keep stale alarms.
  static String? _expiredKey(FridgeItem item) {
    final expiry = item.expiresOn;
    if (item.id == null || expiry == null) return null;
    return 'karoto:expired:v1:${item.id}:${item.ingredientId}:'
        '${item.addedOn.millisecondsSinceEpoch}:${expiry.millisecondsSinceEpoch}';
  }

  /// Обновляет расписание, сохраняя ещё не доставленные оповещения об истечении.
  static Future<void> reschedule(
    List<FridgeItem> items,
    Map<int, Ingredient> byId, {
    DateTime? now,
  }) {
    if (!_ready) return Future.value();
    return _serialize(() => _reconcile(items, byId, now));
  }

  static Future<void> _serialize(Future<void> Function() action) {
    final next = _rescheduling.then((_) => action());
    // A failed refresh must not prevent the next refresh from running.
    _rescheduling = next.then<void>(
      (_) {},
      onError: (Object _, StackTrace _) {},
    );
    return next;
  }

  static Future<void> _reconcile(
    List<FridgeItem> items,
    Map<int, Ingredient> byId,
    DateTime? now,
  ) async {
    final pending = await _plugin.pendingNotificationRequests();
    final keys = items.map(_expiredKey).nonNulls.toSet();
    if (diagnosticsEnabled) keys.add(_diagnosticKey);
    final kept = <String>{};
    final reservedIds = {for (final request in pending) request.id};
    for (final request in pending) {
      final key = request.payload;
      // Even after 10:00 an inexact alarm may still be waiting for Android.
      if (key != null && keys.contains(key) && kept.add(key)) continue;
      await _plugin.cancel(request.id);
    }

    final currentTime = now ?? DateTime.now();
    var id = 0;
    for (final item in items) {
      final expiry = item.expiresOn;
      if (expiry == null) continue;

      final name = byId[item.ingredientId]?.name ?? 'Продукт';
      for (final reminder in remindersFor(item, currentTime)) {
        final key = reminder.kind == ReminderKind.expired
            ? _expiredKey(item)
            : null;
        if (key != null && !kept.add(key)) continue;
        // Do not overwrite an alarm that was pending when refresh began.
        while (reservedIds.contains(id)) {
          id++;
        }
        await _schedule(id++, reminder.kind, expiry, name, reminder.when, key);
      }
    }
  }

  static Future<void> _schedule(
    int id,
    ReminderKind kind,
    DateTime expiry,
    String name,
    DateTime when,
    String? payload,
  ) => _plugin.zonedSchedule(
    id,
    reminderTitle(kind),
    reminderBody(kind, expiry, name),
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
    payload: payload,
  );
}
