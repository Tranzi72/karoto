import 'dart:io';

import 'package:karoto/db/database.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:karoto/models.dart';
import 'package:karoto/notifications.dart';

class _FakePaths extends PathProviderPlatform {
  _FakePaths(this.dir);
  final String dir;
  @override
  Future<String?> getApplicationDocumentsPath() async => dir;
}

void main() {
  late Directory dir;
  late PathProviderPlatform previousPaths;
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('dexterous.com/flutter/local_notifications');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final pending = <int, Map<dynamic, dynamic>>{};
  final scheduled = <int>[];

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    dir = await Directory.systemTemp.createTemp('karoto_notifications');
    previousPaths = PathProviderPlatform.instance;
    PathProviderPlatform.instance = _FakePaths(dir.path);
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    AndroidFlutterLocalNotificationsPlugin.registerWith();
    messenger.setMockMethodCallHandler(channel, (call) async {
      switch (call.method) {
        case 'initialize':
        case 'requestNotificationsPermission':
        case 'areNotificationsEnabled':
          return true;
        case 'pendingNotificationRequests':
          return pending.values.toList();
        case 'cancelAll':
          pending.clear();
        case 'cancel':
          pending.remove((call.arguments as Map)['id']);
        case 'zonedSchedule':
          final args = call.arguments as Map;
          final id = args['id'] as int;
          pending[id] = args;
          scheduled.add(id);
        default:
          throw UnsupportedError(call.method);
      }
      return null;
    });
    await Notifications.init();
  });
  tearDownAll(() async {
    await AppDatabase.instance.closeForTest();
    PathProviderPlatform.instance = previousPaths;
    await dir.delete(recursive: true);
    messenger.setMockMethodCallHandler(channel, null);
    debugDefaultTargetPlatformOverride = null;
  });

  test(
    'refresh preserves an unchanged overdue pending alert, but not stale ones',
    () async {
      final today = DateTime.now();
      final day = DateTime(today.year, today.month, today.day + 1);
      final cutoff = DateTime(day.year, day.month, day.day, 10);
      final before = cutoff.subtract(const Duration(hours: 1));
      final after = cutoff.add(const Duration(minutes: 15));
      FridgeItem item(int id, DateTime expiry) => FridgeItem(
        id: id,
        ingredientId: 1,
        qty: 1,
        unit: 'шт',
        addedOn: day.subtract(const Duration(days: 2)),
        expiresOn: expiry,
      );
      final yesterday = DateTime(day.year, day.month, day.day - 1);
      final items = [
        item(1, yesterday),
        item(2, yesterday),
        item(3, yesterday),
      ];
      await Notifications.reschedule(items, {}, now: before);
      expect(pending, hasLength(3));
      final delayed = pending.values.first;
      await Notifications.reschedule(
        [items.first, item(2, day)],
        {},
        now: after,
      );
      expect(pending[delayed['id']], same(delayed));
      expect(pending.values.where((n) => n['body'] == delayed['body']), [
        delayed,
      ]);
      expect(scheduled.where((id) => id == delayed['id']), hasLength(1));

      pending.remove(
        delayed['id'],
      ); // Android has now delivered the one-shot alarm.
      await Notifications.reschedule([items.first], {}, now: after);
      expect(pending, isEmpty); // No replay of the delivered alert.
    },
  );

  test('diagnostic survives a refresh and can be cancelled without touching real alerts', () async {
    pending.clear();
    scheduled.clear();
    await Notifications.startExpiryDiagnostic();
    expect(await Notifications.expiryDiagnosticPending(), isTrue);
    final diagnostic = pending.values.single;
    await Notifications.reschedule([], {});
    expect(pending.values.single, same(diagnostic));
    final item = FridgeItem(
      id: 12,
      ingredientId: 1,
      qty: 1,
      unit: 'шт',
      addedOn: DateTime.now(),
      expiresOn: DateTime.now().add(const Duration(days: 3)),
    );
    await Notifications.reschedule([item], {});
    final real = pending.values.where((n) => n != diagnostic).toList();
    expect(real, hasLength(2));
    await Notifications.cancelExpiryDiagnostic();
    expect(await Notifications.expiryDiagnosticPending(), isFalse);
    expect(pending.values, unorderedEquals(real));
  }, skip: !Notifications.diagnosticsEnabled);
  test('normal build cannot schedule a diagnostic alarm', () async {
    pending.clear();
    await expectLater(Notifications.startExpiryDiagnostic(), throwsStateError);
    expect(await Notifications.expiryDiagnosticPending(), isFalse);
    expect(pending, isEmpty);
  }, skip: Notifications.diagnosticsEnabled);

  test(
    'adding an expired item does not replay two delivered soon alerts',
    () async {
      pending.clear();
      scheduled.clear();
      final now = DateTime(2026, 12, 22, 17);
      FridgeItem item(int id, int day) => FridgeItem(
        id: id,
        ingredientId: id,
        qty: 1,
        unit: 'шт',
        addedOn: now,
        expiresOn: DateTime(2026, 12, day),
      );
      final items = [item(20, 23), item(21, 23)];
      final byId = {
        20: const Ingredient(name: 'Ананас', unit: 'шт', affordability: 7),
        21: const Ingredient(name: 'Апельсин', unit: 'шт', affordability: 7),
        23: const Ingredient(name: 'Груша', unit: 'шт', affordability: 7),
      };
      bool soon(Map n) => n['title'] == 'У продукта истекает срок годности';
      await Notifications.reschedule(items, byId, now: now);
      expect(pending.values.where(soon), hasLength(2));
      pending.removeWhere((_, n) => soon(n)); // Delivered and dismissed.
      await AppDatabase.instance
          .closeForTest(); // Read history from disk on refresh.
      await Notifications.reschedule([...items, item(22, 21)], byId, now: now);
      expect(pending.values.where(soon), isEmpty);
      expect(pending, hasLength(2)); // Future expired alerts remain pending.
      await Notifications.reschedule(
        [...items, item(22, 21), item(23, 22)],
        byId,
        now: now,
      );
      expect(pending.values.where(soon).single['body'], contains('Груша'));
    },
  );
}
