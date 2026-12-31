import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'models.dart';
import 'notifier.dart';
import 'pin.dart';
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

  Future<void> load({bool quiet = false}) async {
    final prefs = await SharedPreferences.getInstance();
    if (quiet) await prefs.reload();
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
    if (!quiet) await rescheduleAll();
  }

  Future<void> save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
        'tasks', jsonEncode(tasks.map((t) => t.toJson()).toList()));
    await prefs.setInt('nextSlot', _nextSlot);
    await prefs.setString('lastWin', _lastWin?.toIso8601String() ?? '');
    await PinService.refresh();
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
    save();
    notifyListeners();
    Notifier.scheduleFor(t);
  }

  /// Marks a task done and returns a praise line.
  String complete(Task t) {
    t.done = true;
    _lastWin = DateTime.now();
    save();
    notifyListeners();
    Notifier.cancelFor(t);
    return Praise.next();
  }

  void undo(Task t) {
    t.done = false;
    save();
    notifyListeners();
    Notifier.scheduleFor(t);
  }

  /// Moves the deadline (used by Tomorrow and Weekend).
  void move(Task t, DateTime newDue) {
    t.due = newDue;
    save();
    notifyListeners();
    Notifier.scheduleFor(t);
  }

  /// Drop keeps the task in the log as skipped.
  void drop(Task t) {
    t.skipped = true;
    save();
    notifyListeners();
    Notifier.cancelFor(t);
  }

  void restore(Task t) {
    t.skipped = false;
    save();
    notifyListeners();
    Notifier.scheduleFor(t);
  }

  /// "Start fresh": every overdue task is kept as skipped, nothing is erased.
  void startFresh() {
    for (final t in overdue) {
      t.skipped = true;
      Notifier.cancelFor(t);
    }
    save();
    notifyListeners();
  }

  void remove(Task t) {
    tasks.removeWhere((x) => x.id == t.id);
    save();
    notifyListeners();
    Notifier.cancelFor(t);
  }
}

class HabitStore extends ChangeNotifier {
  final List<Habit> habits = [];

  String get _today => dayKey(DateTime.now());
  String get _yesterday =>
      dayKey(DateTime.now().subtract(const Duration(days: 1)));

  Future<void> load({bool quiet = false}) async {
    final prefs = await SharedPreferences.getInstance();
    if (quiet) await prefs.reload();
    final raw = prefs.getString('habits');
    if (raw != null) {
      final list = jsonDecode(raw) as List<dynamic>;
      habits
        ..clear()
        ..addAll(list.map((e) => Habit.fromJson(e as Map<String, dynamic>)));
    }
    rollover(persist: !quiet);
  }

  Future<void> save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
        'habits', jsonEncode(habits.map((h) => h.toJson()).toList()));
    await PinService.refresh();
  }

  /// Each new day starts fresh: progress goes back to zero.
  void rollover({bool persist = true}) {
    final today = _today;
    var changed = false;
    for (final h in habits) {
      if (h.day != today) {
        h.day = today;
        h.progress = 0;
        h.timerEnd = null;
        changed = true;
      }
    }
    if (changed && persist) save();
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
    save();
    notifyListeners();
  }

  void remove(Habit h) {
    habits.removeWhere((x) => x.id == h.id);
    save();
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
    save();
    notifyListeners();
    return praise;
  }

  void undoOne(Habit h) {
    if (h.progress <= 0) return;
    final wasDone = h.done;
    h.progress -= 1;
    if (wasDone && !h.done) _markIncomplete(h);
    save();
    notifyListeners();
  }

  void startTimer(Habit h) {
    h.timerEnd = DateTime.now().add(Duration(minutes: h.target));
    save();
    notifyListeners();
  }

  void stopTimer(Habit h) {
    h.timerEnd = null;
    save();
    notifyListeners();
  }

  /// Called when a running timer reaches zero.
  String completeTimer(Habit h) {
    h.timerEnd = null;
    h.progress = h.target;
    _markComplete(h);
    save();
    notifyListeners();
    return Praise.next();
  }

  void resetTimed(Habit h) {
    h.progress = 0;
    h.timerEnd = null;
    _markIncomplete(h);
    save();
    notifyListeners();
  }
}

class GoalStore extends ChangeNotifier {
  final List<Goal> goals = [];

  List<Goal> get open => goals.where((g) => !g.complete).toList();

  Future<void> load({bool quiet = false}) async {
    final prefs = await SharedPreferences.getInstance();
    if (quiet) await prefs.reload();
    final raw = prefs.getString('goals');
    if (raw != null) {
      final list = jsonDecode(raw) as List<dynamic>;
      goals
        ..clear()
        ..addAll(list.map((e) => Goal.fromJson(e as Map<String, dynamic>)));
    }
    notifyListeners();
  }

  Future<void> save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
        'goals', jsonEncode(goals.map((g) => g.toJson()).toList()));
    await PinService.refresh();
  }

  void add(String title, int groups, int perGroup, DateTime end) {
    goals.insert(
      0,
      Goal(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        title: title,
        groups: groups,
        perGroup: perGroup,
        end: end,
      ),
    );
    save();
    notifyListeners();
  }

  void remove(Goal g) {
    goals.removeWhere((x) => x.id == g.id);
    save();
    notifyListeners();
  }

  /// Ticks off one step or module. Returns a praise line.
  String addStep(Goal g) {
    if (g.complete) return Praise.next();
    g.done += 1;
    save();
    notifyListeners();
    if (g.complete) return 'Goal complete! ${Praise.next()}';
    if (g.groups > 1 && g.done % g.perGroup == 0) {
      return 'Course ${g.done ~/ g.perGroup} complete! ${Praise.next()}';
    }
    return Praise.next();
  }

  void undoStep(Goal g) {
    if (g.done <= 0) return;
    g.done -= 1;
    save();
    notifyListeners();
  }
}
