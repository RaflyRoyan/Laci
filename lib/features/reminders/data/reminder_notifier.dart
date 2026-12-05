import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// Pembungkus notifikasi terjadwal, supaya logika bisa diuji tanpa platform.
abstract class ReminderNotifier {
  /// true bila izin notifikasi ada (meminta bila belum).
  Future<bool> ensurePermission();
  Future<void> cancelAll();
  Future<void> schedule({
    required int id,
    required DateTime when,
    required String title,
    required String body,
  });
}

class LocalReminderNotifier implements ReminderNotifier {
  final _plugin = FlutterLocalNotificationsPlugin();
  Future<void>? _ready;

  Future<void> _init() => _ready ??= () async {
    tzdata.initializeTimeZones();
    final zone = await FlutterTimezone.getLocalTimezone();
    tz.setLocalLocation(tz.getLocation(zone.identifier));
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      ),
    );
  }();

  @override
  Future<bool> ensurePermission() async {
    await _init();
    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    if (android == null) return false;
    if (await android.areNotificationsEnabled() ?? false) return true;
    return await android.requestNotificationsPermission() ?? false;
  }

  @override
  Future<void> cancelAll() async {
    await _init();
    await _plugin.cancelAll();
  }

  @override
  Future<void> schedule({
    required int id,
    required DateTime when,
    required String title,
    required String body,
  }) async {
    await _init();
    await _plugin.zonedSchedule(
      id: id,
      title: title,
      body: body,
      scheduledDate: tz.TZDateTime.from(when, tz.local),
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          'laci_expiry',
          'Pengingat masa berlaku',
          channelDescription: 'Pengingat dokumen yang segera berakhir',
          importance: Importance.high,
          priority: Priority.high,
          visibility: NotificationVisibility.private,
        ),
      ),
      // Tidak perlu tepat waktu, jadi tanpa izin alarm tepat.
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
    );
  }
}

class ScheduledCall {
  const ScheduledCall(this.id, this.when, this.title, this.body);
  final int id;
  final DateTime when;
  final String title;
  final String body;
}

/// Untuk tes dan widget test.
class FakeReminderNotifier implements ReminderNotifier {
  FakeReminderNotifier({this.permission = true});
  bool permission;
  int permissionAsks = 0;
  int cancelAllCalls = 0;
  final List<ScheduledCall> scheduled = [];

  @override
  Future<bool> ensurePermission() async {
    permissionAsks++;
    return permission;
  }

  @override
  Future<void> cancelAll() async {
    cancelAllCalls++;
    scheduled.clear();
  }

  @override
  Future<void> schedule({
    required int id,
    required DateTime when,
    required String title,
    required String body,
  }) async {
    scheduled.add(ScheduledCall(id, when, title, body));
  }
}
