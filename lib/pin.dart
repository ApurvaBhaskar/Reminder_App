import 'dart:ui' show DartPluginRegistrant;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' show Color;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:home_widget/home_widget.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'card_view.dart';
import 'models.dart';
import 'notifier.dart';
import 'stores.dart';
import 'theme.dart';

/// Runs when a button on the card is tapped while the app is closed.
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

/// The pinned card in the notification shade and the home-screen widget.
/// Both show the same card picture, and their buttons open the app, which
/// does the action and then steps out of the way.
class PinService {
  /// Bumped when an action changed data, so the open app can reload.
  static final ValueNotifier<int> changed = ValueNotifier<int>(0);

  /// Set after every handled button, so the app can step back out.
  static final ValueNotifier<String> actionDone = ValueNotifier<String>('');

  static bool _busy = false;
  static bool _again = false;
  static String? _lastAction;
  static DateTime? _lastAt;

  /// To do first, then habits still open, then goals in progress.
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

  /// Remembers what happened, so the Settings tab can show it.
  static Future<void> log(String msg) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
          'pinLog', '${DateTime.now().toIso8601String()}|$msg');
    } catch (_) {}
  }

  /// Rebuilds the pinned card and the widget from what is saved on the phone.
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
    } catch (e) {
      await log('refresh failed: $e');
    } finally {
      _busy = false;
    }
  }

  static Future<String?> _draw(PinCardData d) async {
    try {
      final path = await CardImage.render(d);
      await HomeWidget.updateWidget(androidName: 'ReminderWidgetProvider');
      return path;
    } catch (e) {
      await log('card picture failed: $e');
      return null;
    }
  }

  static Future<void> _refreshOnce() async {
    final on = await _isOn();
    final tasks = TaskStore();
    final habits = HabitStore();
    final goals = GoalStore();
    await tasks.load(quiet: true);
    await habits.load(quiet: true);
    await goals.load(quiet: true);

    final items = _build(tasks, habits, goals);
    if (items.isEmpty) {
      await _draw(const PinCardData(
        label: 'ALL CLEAR',
        counter: '',
        title: 'Nothing left to do',
        meta: 'Nice work. Enjoy the quiet.',
        color: AppColors.winsGreen,
        typeIndex: 0,
        fraction: 1,
      ));
      await Notifier.cancelPinned();
      return;
    }

    final prefs = await SharedPreferences.getInstance();
    final idx = (prefs.getInt('pinIndex') ?? 0) % items.length;
    final item = items[idx];
    final counter = '${idx + 1} of ${items.length}';

    String title;
    String meta;
    String typeLabel;
    Color accent;
    late PinCardData data;
    final actions = <AndroidNotificationAction>[];

    // Only Open brings the app forward. Everything else acts in place.
    AndroidNotificationAction act(String id, String text) =>
        AndroidNotificationAction(id, text,
            showsUserInterface: id == 'open', cancelNotification: false);

    switch (item.type) {
      case PinType.task:
        final t = item.ref as Task;
        typeLabel = 'To do';
        accent = AppColors.accent;
        title = t.title;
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
          ..add(act('done', 'Done'))
          ..add(act('next', 'Next ›'))
          ..add(act('tomorrow', 'Tomorrow'));
        data = PinCardData(
          label: '${t.horizon.label.toUpperCase()} · TASK',
          counter: counter,
          title: title,
          meta: meta,
          color: moved > 0 ? AppColors.overdue(moved) : AppColors.taskGreen,
          typeIndex: 0,
          fraction: tasks.total == 0 ? 0 : tasks.doneCount / tasks.total,
        );
        break;
      case PinType.habit:
        final h = item.ref as Habit;
        typeLabel = 'Habit';
        accent = AppColors.blue;
        title = h.title;
        var segTotal = 0;
        var segFilled = 0;
        if (h.type == HabitType.count) {
          final daily = h.period == Horizon.daily;
          meta = daily
              ? '${h.progress} of ${h.target} today'
              : '${h.progress} of ${h.target} this ${h.period.unitWord}';
          if (h.target <= 20) {
            segTotal = h.target;
            segFilled = h.progress;
          }
          actions
            ..add(act('done', daily ? '+1' : 'Did it'))
            ..add(act('next', 'Next ›'))
            ..add(act('open', 'Open'));
        } else if (h.type == HabitType.yesNo) {
          meta = 'Tap Done when it is finished';
          actions
            ..add(act('done', 'Done'))
            ..add(act('next', 'Next ›'))
            ..add(act('open', 'Open'));
        } else {
          meta = '${h.target} min timer';
          actions
            ..add(act('open', 'Start timer'))
            ..add(act('next', 'Next ›'));
        }
        data = PinCardData(
          label: '${h.period.label.toUpperCase()} · HABIT',
          counter: counter,
          title: title,
          meta: meta,
          color: AppColors.blue,
          typeIndex: 1,
          segmentsTotal: segTotal,
          segmentsFilled: segFilled,
          fraction: h.target == 0 ? 0 : h.progress / h.target,
        );
        break;
      case PinType.goal:
        final g = item.ref as Goal;
        typeLabel = 'Goal';
        accent = const Color(0xFFB07A22);
        title = g.title;
        var segTotal = 0;
        var segFilled = 0;
        if (g.isNumber) {
          meta = '${g.valueText} · ${g.paceText}';
          actions
            ..add(act('next', 'Next ›'))
            ..add(act('open', 'Open'));
        } else {
          meta = '${g.done} of ${g.total} · ${g.paceText}\n${g.nextLabel}';
          if (g.total > 0 && g.total <= 30) {
            segTotal = g.total;
            segFilled = g.done;
          }
          actions
            ..add(act('done', '+1 step'))
            ..add(act('next', 'Next ›'))
            ..add(act('open', 'Open'));
        }
        final od = g.overdueDays;
        data = PinCardData(
          label: '${g.horizon.label.toUpperCase()} · GOAL',
          counter: counter,
          title: title,
          meta: meta,
          color: od > 0
              ? AppColors.overdue(od)
              : (g.isNumber ? AppColors.purple : AppColors.amber),
          typeIndex: 2,
          segmentsTotal: segTotal,
          segmentsFilled: segFilled,
          fraction: g.fraction,
        );
        break;
    }

    final path = await _draw(data);
    if (!on) {
      await Notifier.cancelPinned();
      return;
    }
    await Notifier.showPinned(
      title: title,
      body: meta,
      subText: '$typeLabel $counter',
      color: accent,
      actions: actions,
      imagePath: path,
    );
  }

  static DateTime _tomorrow(Task t) {
    final d = DateTime.now().add(const Duration(days: 1));
    final due = t.due;
    return DateTime(d.year, d.month, d.day, due?.hour ?? 9, due?.minute ?? 0);
  }

  /// A button on the pinned card or the widget was tapped.
  static Future<void> handleAction(String? action) async {
    if (action == null || action.isEmpty) return;
    final now = DateTime.now();
    // The same tap can arrive twice (launch details and callback): ignore it.
    if (_lastAction == action &&
        _lastAt != null &&
        now.difference(_lastAt!) < const Duration(milliseconds: 1500)) {
      return;
    }
    _lastAction = action;
    _lastAt = now;

    if (action != 'open') {
      try {
        await _handle(action);
        await log("'$action' worked");
      } catch (e) {
        await log("'$action' failed: $e");
      }
    } else {
      await log("'open' tapped");
    }
    actionDone.value = '$action@${now.microsecondsSinceEpoch}';
  }

  static Future<void> _handle(String action) async {
    await log("'$action' tapped");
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
