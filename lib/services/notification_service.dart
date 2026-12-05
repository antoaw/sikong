import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;
import '../models/models.dart';

class NotificationService {
  NotificationService._();
  static final NotificationService instance = NotificationService._();

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  static const _channelId = 'sikong_schedule_channel';
  static const _channelName = 'Pengingat Jadwal Kebun SiKong';
  static const _channelDesc =
      'Notifikasi pengingat pemupukan, penyiangan, cek hama, dan panen singkong.';

  Future<void> init({String timezoneName = 'Asia/Makassar'}) async {
    if (kIsWeb) return;

    tz_data.initializeTimeZones();
    setTimezone(timezoneName);

    if (_initialized) return;

    const androidSettings =
        AndroidInitializationSettings('@mipmap/ic_launcher');
    const settings = InitializationSettings(android: androidSettings);
    await _plugin.initialize(settings);
    _initialized = true;
  }

  void setTimezone(String timezoneName) {
    if (kIsWeb) return;
    try {
      tz.setLocalLocation(tz.getLocation(timezoneName));
    } catch (_) {
      tz.setLocalLocation(tz.getLocation('Asia/Makassar'));
    }
  }

  Future<bool> requestPermission() async {
    if (kIsWeb) return false;
    final androidImpl = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    if (androidImpl == null) return false;
    final granted = await androidImpl.requestNotificationsPermission();
    return granted ?? false;
  }

  Future<void> scheduleTaskReminder({
    required ScheduleTask task,
    required String plotLabel,
  }) async {
    if (kIsWeb || !_initialized) return;
    if (task.isDone || !task.notifyEnabled) {
      await cancelTaskReminder(task.notificationId);
      return;
    }

    // Jadwalkan jam 07:00 pagi di hari tugas
    final scheduledLocal = tz.TZDateTime(
      tz.local,
      task.dueDate.year,
      task.dueDate.month,
      task.dueDate.day,
      7,
      0,
    );

    if (scheduledLocal.isBefore(tz.TZDateTime.now(tz.local))) {
      return;
    }

    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        _channelId,
        _channelName,
        channelDescription: _channelDesc,
        importance: Importance.high,
        priority: Priority.high,
      ),
    );

    await _plugin.zonedSchedule(
      task.notificationId,
      'SiKong • $plotLabel',
      task.title,
      scheduledLocal,
      details,
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
    );
  }

  Future<void> cancelTaskReminder(int notificationId) async {
    if (kIsWeb || !_initialized) return;
    await _plugin.cancel(notificationId);
  }

  Future<void> syncAllTasks({
    required List<ScheduleTask> tasks,
    required Map<String, String> cycleToPlotName,
  }) async {
    if (kIsWeb || !_initialized) return;
    for (final task in tasks) {
      if (task.isDone || !task.notifyEnabled) {
        await cancelTaskReminder(task.notificationId);
      } else {
        await scheduleTaskReminder(
          task: task,
          plotLabel: cycleToPlotName[task.cycleId] ?? 'Kebun Singkong',
        );
      }
    }
  }
}
