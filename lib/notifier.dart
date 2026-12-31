import 'package:android_intent_plus/android_intent.dart';
import 'package:flutter/material.dart' show Color;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'models.dart';
import 'pin.dart';

/// How many nags are scheduled ahead per task. The list is refilled every time
/// the app opens, and after a phone restart.
const int kMaxNags = 48;
const int kTestId = 2000000000;
const int kTestNowId = 2000000001;
const int kPinId = 2000000002;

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
  static const String _pinChannelId = 'pinned';
  static const String _pkg = 'com.reminder.reminder_app';

  /// Last problem seen, shown on the Settings tab so nothing fails silently.
  static String lastError = '';

  static AndroidFlutterLocalNotificationsPlugin? get _android =>
      _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();

  static Future<void> init() => ensureInit();

  /// Safe to call more than once. Also used inside the background handler,
  /// which runs in its own isolate when a pinned-card button is tapped.
  static Future<void> ensureInit() async {
    if (_ready) return;
    try {
      tzdata.initializeTimeZones();
      const settings = InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      );
      await _plugin.initialize(
        settings,
        onDidReceiveNotificationResponse: (NotificationResponse r) {
          PinService.handleAction(r.actionId);
        },
        onDidReceiveBackgroundNotificationResponse: pinBackgroundHandler,
      );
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
      await _android?.createNotificationChannel(
        const AndroidNotificationChannel(
          _pinChannelId,
          'Pinned reminder',
          description: 'One pinned card with your current task',
          importance: Importance.defaultImportance,
          playSound: false,
          enableVibration: false,
        ),
      );
      _ready = true;
    } catch (e) {
      lastError = 'Setup failed: $e';
    }
  }

  /// The pinned card: stays in the shade, with buttons that change per item.
  static Future<void> showPinned({
    required String title,
    required String body,
    required String subText,
    required Color color,
    required List<AndroidNotificationAction> actions,
    String? imagePath,
  }) async {
    await ensureInit();
    try {
      await _plugin.show(
        kPinId,
        title,
        body,
        NotificationDetails(
          android: AndroidNotificationDetails(
            _pinChannelId,
            'Pinned reminder',
            channelDescription: 'One pinned card with your current task',
            importance: Importance.defaultImportance,
            priority: Priority.defaultPriority,
            ongoing: true,
            autoCancel: false,
            onlyAlertOnce: true,
            playSound: false,
            enableVibration: false,
            showWhen: false,
            subText: subText,
            color: color,
            actions: actions,
            styleInformation: imagePath != null
                ? BigPictureStyleInformation(
                    FilePathAndroidBitmap(imagePath),
                    hideExpandedLargeIcon: true,
                    contentTitle: title,
                    summaryText: body.split('\n').first,
                  )
                : BigTextStyleInformation(body),
          ),
        ),
      );
    } catch (e) {
      lastError = 'Pinned card failed: $e';
    }
  }

  /// If a pinned-card button started the app, which button it was.
  static Future<String?> launchAction() async {
    await ensureInit();
    try {
      final d = await _plugin.getNotificationAppLaunchDetails();
      if (d != null && d.didNotificationLaunchApp) {
        return d.notificationResponse?.actionId;
      }
    } catch (e) {
      lastError = 'Launch check failed: $e';
    }
    return null;
  }

  static Future<void> cancelPinned() async {
    await ensureInit();
    await _plugin.cancel(kPinId);
  }

  /// Asks for the notification permission and, if needed, exact alarms.
  static Future<bool> requestPermissions() async {
    try {
      final a = _android;
      if (a == null) return false;
      final granted = await a.requestNotificationsPermission();
      final canExact = await a.canScheduleExactNotifications() ?? false;
      if (!canExact) {
        await a.requestExactAlarmsPermission();
      }
      return granted ?? false;
    } catch (e) {
      lastError = 'Permission request failed: $e';
      return false;
    }
  }

  /// Plain-words report for the Settings tab.
  static Future<Map<String, String>> status() async {
    final out = <String, String>{};
    try {
      final a = _android;
      final enabled = await a?.areNotificationsEnabled();
      final exact = await a?.canScheduleExactNotifications();
      final pending = await _plugin.pendingNotificationRequests();
      out['Notifications'] = enabled == true ? 'allowed' : 'BLOCKED';
      out['Exact alarms'] = exact == true ? 'allowed' : 'not allowed';
      out['Reminders waiting'] = '${pending.length}';
      out['Setup'] = _ready ? 'ok' : 'FAILED';
    } catch (e) {
      out['Status check'] = 'failed: $e';
    }
    out['Last error'] = lastError.isEmpty ? 'none' : lastError;
    return out;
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
    } catch (e) {
      lastError = 'Exact alarm failed: $e';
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
      } catch (e2) {
        lastError = 'Scheduling failed: $e2';
      }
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

  /// Shows a notification right now. If this works, permissions are fine.
  static Future<void> showNow() async {
    try {
      await _plugin.show(
        kTestNowId,
        'Test now',
        'This one was sent instantly. If you see it, notifications are allowed.',
        _details,
      );
    } catch (e) {
      lastError = 'Instant notification failed: $e';
    }
  }

  /// Fires a test reminder in ten seconds so you can check scheduling.
  static Future<void> scheduleTest() async {
    if (!_ready) {
      lastError = 'Setup failed earlier, so nothing can be scheduled.';
      return;
    }
    await _schedule(
      kTestId,
      'Test reminder',
      'If you can hear and feel this, scheduled reminders are working.',
      DateTime.now().add(const Duration(seconds: 10)),
    );
  }

  // -------------------------------------------------- shortcuts to settings
  static Future<void> _launch(AndroidIntent intent) async {
    try {
      await intent.launch();
    } catch (e) {
      lastError = 'Could not open settings: $e';
    }
  }

  static Future<void> openNotificationSettings() => _launch(
        const AndroidIntent(
          action: 'android.settings.APP_NOTIFICATION_SETTINGS',
          arguments: <String, dynamic>{
            'android.provider.extra.APP_PACKAGE': _pkg,
          },
        ),
      );

  static Future<void> openAppDetails() => _launch(
        const AndroidIntent(
          action: 'android.settings.APPLICATION_DETAILS_SETTINGS',
          data: 'package:$_pkg',
        ),
      );

  static Future<void> openAlarmSettings() => _launch(
        const AndroidIntent(
          action: 'android.settings.REQUEST_SCHEDULE_EXACT_ALARM',
          data: 'package:$_pkg',
        ),
      );
}
