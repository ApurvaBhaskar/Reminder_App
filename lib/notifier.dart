import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'models.dart';

/// How many nags are scheduled ahead per task. The list is refilled every time
/// the app opens, and after a phone restart.
const int kMaxNags = 48;
const int kTestId = 2000000000;

const List<String> kNudges = [
  "You can do this. Start with the smallest bit.",
  "Two minutes is enough to begin.",
  "Future you will be glad this is done.",
  "One small step counts as a win.",
  "Still here, still believing in you.",
  "Pick it up, even for a minute.",
  "You've done harder things than this.",
  "Just open it. That's the hard part.",
  "Tiny win waiting for you.",
  "Quick one. Get it off your plate.",
  "I knew you could do this. Go on.",
  "Momentum starts with one tap.",
  "Done is better than perfect.",
  "You're closer than you think.",
  "Make it small. Then make it done.",
  "A win is one step away.",
];

class Notifier {
  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  static bool _ready = false;
  static const String _channelId = 'nags';

  static AndroidFlutterLocalNotificationsPlugin? get _android =>
      _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();

  static Future<void> init() async {
    tzdata.initializeTimeZones();
    const settings = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
    );
    await _plugin.initialize(settings);
    await _android?.createNotificationChannel(
      const AndroidNotificationChannel(
        _channelId,
        'Reminders',
        description: 'Task reminders that repeat until you mark them done',
        importance: Importance.max,
        playSound: true,
        enableVibration: true,
      ),
    );
    _ready = true;
  }

  /// Asks for the notification permission and, if needed, exact alarms.
  static Future<bool> requestPermissions() async {
    final a = _android;
    if (a == null) return false;
    final granted = await a.requestNotificationsPermission();
    final canExact = await a.canScheduleExactNotifications() ?? false;
    if (!canExact) {
      await a.requestExactAlarmsPermission();
    }
    return granted ?? false;
  }

  static const NotificationDetails _details = NotificationDetails(
    android: AndroidNotificationDetails(
      _channelId,
      'Reminders',
      channelDescription: 'Task reminders that repeat until you mark them done',
      importance: Importance.max,
      priority: Priority.high,
      playSound: true,
      enableVibration: true,
      category: AndroidNotificationCategory.reminder,
    ),
  );

  static tz.TZDateTime _at(DateTime when) =>
      tz.TZDateTime.from(when, tz.UTC); // same instant, no zone maths needed

  static Future<void> _schedule(
      int id, String title, String body, DateTime when) async {
    try {
      await _plugin.zonedSchedule(
        id,
        title,
        body,
        _at(when),
        _details,
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
      );
    } catch (_) {
      // Exact alarms not allowed: fall back to a slightly less precise alarm.
      try {
        await _plugin.zonedSchedule(
          id,
          title,
          body,
          _at(when),
          _details,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          uiLocalNotificationDateInterpretation:
              UILocalNotificationDateInterpretation.absoluteTime,
        );
      } catch (_) {}
    }
  }

  /// Schedules the repeating nags for one task, starting at its deadline.
  static Future<void> scheduleFor(Task t) async {
    if (!_ready) return;
    await cancelFor(t);
    final due = t.due;
    if (t.done || due == null || t.slot <= 0) return;

    final now = DateTime.now();
    final step = Duration(minutes: t.nagMinutes);
    var when = due;
    final earliest = now.add(const Duration(seconds: 10));
    if (when.isBefore(earliest)) {
      final behind = earliest.difference(when).inMinutes;
      when = when.add(step * (behind ~/ t.nagMinutes + 1));
    }

    for (var k = 0; k < kMaxNags; k++) {
      final body = kNudges[(t.slot + k) % kNudges.length];
      await _schedule(t.slot * 100 + k, t.title, body, when);
      when = when.add(step);
    }
  }

  static Future<void> cancelFor(Task t) async {
    if (!_ready || t.slot <= 0) return;
    for (var k = 0; k < kMaxNags; k++) {
      await _plugin.cancel(t.slot * 100 + k);
    }
  }

  /// Fires a test reminder in ten seconds so you can check sound and vibration.
  static Future<void> scheduleTest() async {
    if (!_ready) return;
    await _schedule(
      kTestId,
      'Test reminder',
      'If you can hear and feel this, reminders are working.',
      DateTime.now().add(const Duration(seconds: 10)),
    );
  }
}
