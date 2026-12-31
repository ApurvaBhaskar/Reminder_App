import 'dart:ui' show DartPluginRegistrant;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' show Color;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'models.dart';
import 'notifier.dart';
import 'stores.dart';
import 'theme.dart';

/// Runs in its own isolate when a button on the pinned card is tapped while
/// the app is closed. It must be a top-level function.
@pragma('vm:entry-point')
void pinBackgroundHandler(NotificationResponse response) {
  DartPluginRegistrant.ensureInitialized();
  PinService.handleAction(response.actionId);
}

enum PinType { task, habit, goal }

class PinItem {
  PinItem(this.type, this.ref);

  final PinType type;
  final Object ref;
}

class PinService {
  /// Bumped when a button changed data, so the open app can reload.
  static final ValueNotifier<int> changed = ValueNotifier<int>(0);

  static bool _busy = false;
  static bool _again = false;

  /// To do first, then habits still open today, then goals in progress.
  static List<PinItem> _build(
      TaskStore tasks, HabitStore habits, GoalStore goals) {
    return [
      for (final t in tasks.active) PinItem(PinType.task, t),
      for (final h in habits.habits.where((h) => !h.done))
        PinItem(PinType.habit, h),
      for (final g in goals.open) PinItem(PinType.goal, g),
    ];
  }

  static Future<bool> _isOn() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    return prefs.getBool('pinOn') ?? true;
  }

  static Future<void> setOn(bool on) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('pinOn', on);
    await refresh();
  }

  /// Rebuilds the pinned card from what is saved on the phone.
  static Future<void> refresh() async {
    if (_busy) {
      _again = true;
      return;
    }
    _busy = true;
    try {
      do {
        _again = false;
        await _refreshOnce();
      } while (_again);
    } finally {
      _busy = false;
    }
  }

  static Future<void> _refreshOnce() async {
    if (!await _isOn()) {
      await Notifier.cancelPinned();
      return;
    }
    final tasks = TaskStore();
    final habits = HabitStore();
    final goals = GoalStore();
    await tasks.load(quiet: true);
    await habits.load(quiet: true);
    await goals.load(quiet: true);

    final items = _build(tasks, habits, goals);
    if (items.isEmpty) {
      await Notifier.cancelPinned();
      return;
    }

    final prefs = await SharedPreferences.getInstance();
    final idx = (prefs.getInt('pinIndex') ?? 0) % items.length;
    final item = items[idx];

    String title;
    String meta;
    String typeLabel;
    Color color;
    final actions = <AndroidNotificationAction>[];

    const next = AndroidNotificationAction('next', 'Next ›',
        cancelNotification: false);
    const open = AndroidNotificationAction('open', 'Open',
        showsUserInterface: true, cancelNotification: false);

    switch (item.type) {
      case PinType.task:
        final t = item.ref as Task;
        typeLabel = 'To do';
        color = const Color(0xFF3ECF8E);
        title = '✅ ${t.title}';
        final moved = t.movedDays;
        final parts = <String>[];
        if (moved > 0) {
          parts.add(moved == 1
              ? 'Moved to ${fmtDate(t.effectiveDue!)}'
              : 'Slipped $moved days');
        } else if (t.due != null) {
          parts.add('Due ${fmtDate(t.due!)} · ${fmtTime(t.due!)}');
        }
        if (t.minutes > 0) parts.add('${t.minutes} min');
        meta = parts.isEmpty ? 'No deadline' : parts.join(' · ');
        actions
          ..add(const AndroidNotificationAction('done', 'Done',
              cancelNotification: false))
          ..add(next)
          ..add(const AndroidNotificationAction('tomorrow', 'Tomorrow',
              cancelNotification: false));
        break;
      case PinType.habit:
        final h = item.ref as Habit;
        typeLabel = 'Habit';
        color = const Color(0xFF3A6FB8);
        title = '🔁 ${h.title}';
        if (h.type == HabitType.count) {
          final daily = h.period == Horizon.daily;
          meta = daily
              ? '${h.progress} of ${h.target} today'
              : '${h.progress} of ${h.target} this ${h.period.unitWord}';
          actions
            ..add(AndroidNotificationAction('done', daily ? '+1' : 'Did it',
                cancelNotification: false))
            ..add(next)
            ..add(open);
        } else if (h.type == HabitType.yesNo) {
          meta = 'Tap Done when it is finished';
          actions
            ..add(const AndroidNotificationAction('done', 'Done',
                cancelNotification: false))
            ..add(next)
            ..add(open);
        } else {
          meta = '${h.target} min timer';
          actions
            ..add(const AndroidNotificationAction('open', 'Start timer',
                showsUserInterface: true, cancelNotification: false))
            ..add(next);
        }
        break;
      case PinType.goal:
        final g = item.ref as Goal;
        typeLabel = 'Goal';
        color = const Color(0xFFB07A22);
        title = '🎯 ${g.title}';
        if (g.isNumber) {
          meta = '${g.valueText} · ${g.paceText}\n${g.nextLabel}';
          actions
            ..add(next)
            ..add(open);
        } else {
          meta = '${g.done} of ${g.total} · ${g.paceText}\n${g.nextLabel}';
          actions
            ..add(const AndroidNotificationAction('done', '+1 step',
                cancelNotification: false))
            ..add(next)
            ..add(open);
        }
        break;
    }

    // Three dots show which type is on screen: To do, Habit, Goal.
    final dots = [PinType.task, PinType.habit, PinType.goal]
        .map((t) => t == item.type ? '●' : '○')
        .join(' ');
    final body = '$meta\n$dots  $typeLabel · ${idx + 1} of ${items.length}';

    await Notifier.showPinned(
      title: title,
      body: body,
      subText: '$typeLabel ${idx + 1}/${items.length}',
      color: color,
      actions: actions,
    );
  }

  static DateTime _tomorrow(Task t) {
    final d = DateTime.now().add(const Duration(days: 1));
    final due = t.due;
    return DateTime(d.year, d.month, d.day, due?.hour ?? 9, due?.minute ?? 0);
  }

  /// Remembers what the last button tap did, so Settings can show it.
  static Future<void> _log(String msg) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
          'pinLog', '${DateTime.now().toIso8601String()}|$msg');
    } catch (_) {}
  }

  /// A button on the pinned card was tapped.
  static Future<void> handleAction(String? action) async {
    if (action == null || action.isEmpty || action == 'open') return;
    try {
      await _handle(action);
      await _log("'$action' worked");
    } catch (e) {
      await _log("'$action' failed: $e");
    }
  }

  static Future<void> _handle(String action) async {
    await _log("'$action' tapped");
    await Notifier.ensureInit();

    final prefs = await SharedPreferences.getInstance();
    await prefs.reload();

    final tasks = TaskStore();
    final habits = HabitStore();
    final goals = GoalStore();
    await tasks.load(quiet: true);
    await habits.load(quiet: true);
    await goals.load(quiet: true);

    final items = _build(tasks, habits, goals);
    if (items.isEmpty) {
      await refresh();
      return;
    }
    final idx = (prefs.getInt('pinIndex') ?? 0) % items.length;
    final item = items[idx];

    if (action == 'next') {
      await prefs.setInt('pinIndex', idx + 1);
      await refresh();
    } else if (action == 'done') {
      switch (item.type) {
        case PinType.task:
          tasks.complete(item.ref as Task);
          await tasks.save();
          break;
        case PinType.habit:
          habits.tap(item.ref as Habit);
          await habits.save();
          break;
        case PinType.goal:
          goals.addStep(item.ref as Goal);
          await goals.save();
          break;
      }
    } else if (action == 'tomorrow' && item.type == PinType.task) {
      final t = item.ref as Task;
      tasks.move(t, _tomorrow(t));
      await tasks.save();
    }
    changed.value += 1;
  }
}
