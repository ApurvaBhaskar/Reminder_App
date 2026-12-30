import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'models.dart';
import 'notifier.dart';
import 'theme.dart';

class TaskStore extends ChangeNotifier {
  final List<Task> tasks = [];
  int _nextSlot = 1;
  DateTime? _lastWin;

  /// Open tasks: slipped ones first (longest overdue on top), then by deadline.
  List<Task> get active {
    final list = tasks.where((t) => t.isOpen).toList();
    list.sort((a, b) {
      final m = b.movedDays.compareTo(a.movedDays);
      if (m != 0) return m;
      final ad = a.due;
      final bd = b.due;
      if (ad != null && bd != null) return ad.compareTo(bd);
      if (ad != null) return -1;
      if (bd != null) return 1;
      return b.created.compareTo(a.created);
    });
    return list;
  }

  List<Task> get finished => tasks.where((t) => t.done).toList();
  List<Task> get skipped =>
      tasks.where((t) => t.skipped && !t.done).toList();
  int get doneCount => finished.length;
  int get total => tasks.where((t) => !t.skipped).length;

  List<Task> get overdue => active.where((t) => t.movedDays > 0).toList();
  List<Task> get quick => active.where((t) => t.isQuick).take(3).toList();

  int get daysSinceLastWin {
    final lw = _lastWin;
    if (lw != null) return DateTime.now().difference(lw).inDays;
    // No win yet: count from the oldest overdue task instead.
    var oldest = 0;
    for (final t in overdue) {
      if (t.movedDays > oldest) oldest = t.movedDays;
    }
    return oldest;
  }

  /// The gentle "welcome back" card: shown when tasks are overdue and the
  /// last win was two or more days ago.
  bool get showWelcomeBack => overdue.isNotEmpty && daysSinceLastWin >= 2;

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('tasks');
    if (raw != null) {
      final list = jsonDecode(raw) as List<dynamic>;
      tasks
        ..clear()
        ..addAll(list.map((e) => Task.fromJson(e as Map<String, dynamic>)));
    }
    _nextSlot = prefs.getInt('nextSlot') ?? 1;
    _lastWin = DateTime.tryParse(prefs.getString('lastWin') ?? '');
    notifyListeners();
    await rescheduleAll();
  }

  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
        'tasks', jsonEncode(tasks.map((t) => t.toJson()).toList()));
    await prefs.setInt('nextSlot', _nextSlot);
    await prefs.setString('lastWin', _lastWin?.toIso8601String() ?? '');
  }

  /// Refills the nag schedule for every open task with a deadline.
  Future<void> rescheduleAll() async {
    for (final t in tasks) {
      if (t.isOpen && t.due != null) {
        await Notifier.scheduleFor(t);
      }
    }
  }

  void add(String title, String note, DateTime? due, int nagMinutes,
      int minutes) {
    final t = Task(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      title: title,
      note: note,
      due: due,
      nagMinutes: nagMinutes,
      minutes: minutes,
      slot: _nextSlot++,
    );
    tasks.insert(0, t);
    _save();
    notifyListeners();
    Notifier.scheduleFor(t);
  }

  /// Marks a task done and returns a praise line.
  String complete(Task t) {
    t.done = true;
    _lastWin = DateTime.now();
    _save();
    notifyListeners();
    Notifier.cancelFor(t);
    return Praise.next();
  }

  void undo(Task t) {
    t.done = false;
    _save();
    notifyListeners();
    Notifier.scheduleFor(t);
  }

  /// Moves the deadline (used by Tomorrow and Weekend).
  void move(Task t, DateTime newDue) {
    t.due = newDue;
    _save();
    notifyListeners();
    Notifier.scheduleFor(t);
  }

  /// Drop keeps the task in the log as skipped.
  void drop(Task t) {
    t.skipped = true;
    _save();
    notifyListeners();
    Notifier.cancelFor(t);
  }

  void restore(Task t) {
    t.skipped = false;
    _save();
    notifyListeners();
    Notifier.scheduleFor(t);
  }

  /// "Start fresh": every overdue task is kept as skipped, nothing is erased.
  void startFresh() {
    for (final t in overdue) {
      t.skipped = true;
      Notifier.cancelFor(t);
    }
    _save();
    notifyListeners();
  }

  void remove(Task t) {
    tasks.removeWhere((x) => x.id == t.id);
    _save();
    notifyListeners();
    Notifier.cancelFor(t);
  }
}

class HabitStore extends ChangeNotifier {
  final List<Habit> habits = [];

  String get _today => dayKey(DateTime.now());
  String get _yesterday =>
      dayKey(DateTime.now().subtract(const Duration(days: 1)));

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('habits');
    if (raw != null) {
      final list = jsonDecode(raw) as List<dynamic>;
      habits
        ..clear()
        ..addAll(list.map((e) => Habit.fromJson(e as Map<String, dynamic>)));
    }
    rollover();
  }

  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
        'habits', jsonEncode(habits.map((h) => h.toJson()).toList()));
  }

  /// Each new day starts fresh: progress goes back to zero.
  void rollover() {
    final today = _today;
    for (final h in habits) {
      if (h.day != today) {
        h.day = today;
        h.progress = 0;
        h.timerEnd = null;
      }
    }
    _save();
    notifyListeners();
  }

  /// A streak only shows while it is still alive (done today or yesterday).
  int streakOf(Habit h) {
    if (h.lastDoneDay == _today || h.lastDoneDay == _yesterday) {
      return h.streak;
    }
    return 0;
  }

  void add(String title, HabitType type, int target) {
    habits.insert(
      0,
      Habit(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        title: title,
        type: type,
        target: type == HabitType.yesNo ? 1 : target,
        day: _today,
      ),
    );
    _save();
    notifyListeners();
  }

  void remove(Habit h) {
    habits.removeWhere((x) => x.id == h.id);
    _save();
    notifyListeners();
  }

  void _markComplete(Habit h) {
    if (h.lastDoneDay == _today) return;
    h.streak = h.lastDoneDay == _yesterday ? h.streak + 1 : 1;
    h.lastDoneDay = _today;
  }

  void _markIncomplete(Habit h) {
    if (h.lastDoneDay != _today) return;
    h.streak = h.streak > 0 ? h.streak - 1 : 0;
    h.lastDoneDay = h.streak > 0 ? _yesterday : '';
  }

  /// +1 for count habits, toggle for yes/no. Returns praise when it completes.
  String? tap(Habit h) {
    String? praise;
    if (h.type == HabitType.count) {
      if (h.done) return null;
      h.progress += 1;
      if (h.done) {
        _markComplete(h);
        praise = Praise.next();
      }
    } else if (h.type == HabitType.yesNo) {
      if (h.done) {
        h.progress = 0;
        _markIncomplete(h);
      } else {
        h.progress = 1;
        _markComplete(h);
        praise = Praise.next();
      }
    }
    _save();
    notifyListeners();
    return praise;
  }

  void undoOne(Habit h) {
    if (h.progress <= 0) return;
    final wasDone = h.done;
    h.progress -= 1;
    if (wasDone && !h.done) _markIncomplete(h);
    _save();
    notifyListeners();
  }

  void startTimer(Habit h) {
    h.timerEnd = DateTime.now().add(Duration(minutes: h.target));
    _save();
    notifyListeners();
  }

  void stopTimer(Habit h) {
    h.timerEnd = null;
    _save();
    notifyListeners();
  }

  /// Called when a running timer reaches zero.
  String completeTimer(Habit h) {
    h.timerEnd = null;
    h.progress = h.target;
    _markComplete(h);
    _save();
    notifyListeners();
    return Praise.next();
  }

  void resetTimed(Habit h) {
    h.progress = 0;
    h.timerEnd = null;
    _markIncomplete(h);
    _save();
    notifyListeners();
  }
}
