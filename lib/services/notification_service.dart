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
  static const _channelName = 'Pengingat Jadwal Kebun UbiTrack';
  static const _channelDesc =
      'Notifikasi pengingat pemupukan, penyiangan, cek hama, dan panen singkong.';

  bool get _isAndroid =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  Future<void> init({String timezoneName = 'Asia/Makassar'}) async {
    if (!_isAndroid) return;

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
    if (!_isAndroid) return;
    try {
      tz.setLocalLocation(tz.getLocation(timezoneName));
    } catch (_) {
      tz.setLocalLocation(tz.getLocation('Asia/Makassar'));
    }
  }

  Future<bool> requestPermission() async {
    if (!_isAndroid) return false;
    final androidImpl = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    if (androidImpl == null) return false;
    final granted = await androidImpl.requestNotificationsPermission();
    return granted ?? false;
  }

  static int _hMinus1NotificationId(int baseId) =>
      ((baseId ^ 0x40000000) & 0x7fffffff);

  Future<void> scheduleTaskReminder({
    required ScheduleTask task,
    required String plotLabel,
    bool globalEnabled = true,
  }) async {
    if (!_isAndroid || !_initialized) return;
    if (!globalEnabled || task.isDone || task.isCancelled || !task.notifyEnabled) {
      await cancelTaskReminder(task.notificationId);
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

    final nowLocal = tz.TZDateTime.now(tz.local);

    // 1. Notifikasi H-1 (jam 17:00 sore sehari sebelum jadwal)
    final prevDay = task.dueDate.subtract(const Duration(days: 1));
    final scheduledHMinus1 = tz.TZDateTime(
      tz.local,
      prevDay.year,
      prevDay.month,
      prevDay.day,
      17,
      0,
    );
    if (!scheduledHMinus1.isBefore(nowLocal)) {
      await _plugin.zonedSchedule(
        _hMinus1NotificationId(task.notificationId),
        'Besok di Kebun • $plotLabel',
        'Pengingat H-1: ${task.title}',
        scheduledHMinus1,
        details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );
    }

    // 2. Notifikasi Hari H (jam 07:00 pagi di hari kegiatan)
    final scheduledLocal = tz.TZDateTime(
      tz.local,
      task.dueDate.year,
      task.dueDate.month,
      task.dueDate.day,
      7,
      0,
    );

    if (!scheduledLocal.isBefore(nowLocal)) {
      await _plugin.zonedSchedule(
        task.notificationId,
        'Jadwal Hari Ini • $plotLabel',
        task.title,
        scheduledLocal,
        details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );
    }
  }

  Future<void> cancelTaskReminder(int notificationId) async {
    if (!_isAndroid || !_initialized) return;
    await _plugin.cancel(notificationId);
    await _plugin.cancel(_hMinus1NotificationId(notificationId));
  }

  Future<void> syncAllTasks({
    required List<ScheduleTask> tasks,
    required Map<String, String> cycleToPlotName,
    bool globalEnabled = true,
  }) async {
    if (!_isAndroid || !_initialized) return;
    for (final task in tasks) {
      if (!globalEnabled || task.isDone || task.isCancelled || !task.notifyEnabled) {
        await cancelTaskReminder(task.notificationId);
      } else {
        await scheduleTaskReminder(
          task: task,
          plotLabel: cycleToPlotName[task.cycleId] ?? 'Kebun Singkong',
          globalEnabled: globalEnabled,
        );
      }
    }
  }
}
