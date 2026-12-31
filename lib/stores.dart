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
      int minutes, int horizonIndex) {
    final t = Task(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      title: title,
      note: note,
      due: due,
      nagMinutes: nagMinutes,
      minutes: minutes,
      horizonIndex: horizonIndex,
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

  String _cur(Habit h) => periodKey(h.period, DateTime.now());
  String _prev(Habit h) => previousPeriodKey(h.period, DateTime.now());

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

  /// A new day, week, month or year starts fresh: progress goes back to zero.
  void rollover({bool persist = true}) {
    var changed = false;
    for (final h in habits) {
      final cur = _cur(h);
      if (h.day != cur) {
        h.day = cur;
        h.progress = 0;
        h.timerEnd = null;
        changed = true;
      }
    }
    if (changed && persist) save();
    notifyListeners();
  }

  /// A streak only shows while it is still alive (met this period or last).
  int streakOf(Habit h) {
    if (h.lastDoneDay == _cur(h) || h.lastDoneDay == _prev(h)) {
      return h.streak;
    }
    return 0;
  }

  void add(String title, HabitType type, int target, int periodIndex) {
    final daily = periodIndex == 0;
    habits.insert(
      0,
      Habit(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        title: title,
        // Weekly, monthly and yearly habits count completions (taps).
        type: daily ? type : HabitType.count,
        target: (daily && type == HabitType.yesNo) ? 1 : target,
        periodIndex: periodIndex,
        day: periodKey(Horizon.values[periodIndex], DateTime.now()),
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
    final cur = _cur(h);
    if (h.lastDoneDay == cur) return;
    h.streak = h.lastDoneDay == _prev(h) ? h.streak + 1 : 1;
    h.lastDoneDay = cur;
  }

  void _markIncomplete(Habit h) {
    if (h.lastDoneDay != _cur(h)) return;
    h.streak = h.streak > 0 ? h.streak - 1 : 0;
    h.lastDoneDay = h.streak > 0 ? _prev(h) : '';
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

/// Built-in starting shapes for goals. Saved templates are added to these.
List<GoalTemplate> builtInTemplates() => [
      GoalTemplate(
        name: 'Course: 4 parts of 6',
        builtIn: true,
        parts: [for (var i = 1; i <= 4; i++) GoalGroup(title: 'Course $i', total: 6)],
      ),
      GoalTemplate(
        name: 'Exam: chapters + mocks',
        builtIn: true,
        parts: [
          GoalGroup(title: 'Chapters', total: 10),
          GoalGroup(title: 'Mock tests', total: 3),
        ],
      ),
      GoalTemplate(
        name: 'Checklist of 3',
        builtIn: true,
        parts: [for (var i = 1; i <= 3; i++) GoalGroup(title: 'Item $i', total: 1)],
      ),
    ];

class GoalStore extends ChangeNotifier {
  final List<Goal> goals = [];
  final List<GoalTemplate> savedTemplates = [];

  List<GoalTemplate> get templates => [...builtInTemplates(), ...savedTemplates];

  List<Goal> get active => goals.where((g) => !g.archived).toList();
  List<Goal> get open => active.where((g) => !g.complete).toList();
  List<Goal> get archivedGoals => goals.where((g) => g.archived).toList();
  List<Goal> get checkInsDue => active.where((g) => g.checkInDue).toList();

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
    final rawT = prefs.getString('goalTemplates');
    if (rawT != null) {
      final list = jsonDecode(rawT) as List<dynamic>;
      savedTemplates
        ..clear()
        ..addAll(list.map((e) => GoalTemplate.fromJson(e as Map<String, dynamic>)));
    }
    notifyListeners();
  }

  Future<void> save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
        'goals', jsonEncode(goals.map((g) => g.toJson()).toList()));
    await prefs.setString('goalTemplates',
        jsonEncode(savedTemplates.map((t) => t.toJson()).toList()));
    await PinService.refresh();
  }

  void add(Goal g) {
    goals.insert(0, g);
    save();
    notifyListeners();
  }

  void saveTemplate(String name, List<GoalGroup> parts) {
    savedTemplates.add(GoalTemplate(
      name: name,
      parts: [for (final p in parts) GoalGroup(title: p.title, total: p.total)],
    ));
    save();
    notifyListeners();
  }

  void remove(Goal g) {
    goals.removeWhere((x) => x.id == g.id);
    save();
    notifyListeners();
  }

  void archive(Goal g) {
    g.archived = true;
    save();
    notifyListeners();
  }

  void restore(Goal g) {
    g.archived = false;
    save();
    notifyListeners();
  }

  /// Gives a goal that slipped more time instead of leaving it red forever.
  void extend(Goal g, int days) {
    final base = g.end ?? DateTime.now();
    final from = base.isBefore(DateTime.now()) ? DateTime.now() : base;
    g.end = DateTime(from.year, from.month, from.day, 23, 59)
        .add(Duration(days: days));
    save();
    notifyListeners();
  }

  /// Checks for 25, 50, 75 and 100 percent. Returns a message when a new one
  /// is reached.
  String? _milestone(Goal g) {
    final f = g.fraction;
    var level = 0;
    if (f >= 1) {
      level = 4;
    } else if (f >= 0.75) {
      level = 3;
    } else if (f >= 0.5) {
      level = 2;
    } else if (f >= 0.25) {
      level = 1;
    }
    if (level > g.milestones) {
      g.milestones = level;
      return level == 4
          ? 'Goal complete! 🎉'
          : '${level * 25}% milestone reached! 🏅';
    }
    return null;
  }

  /// Ticks off one step (in the given part, or the next open one).
  String addStep(Goal g, {int? groupIndex}) {
    if (g.isNumber || g.complete) return Praise.next();
    GoalGroup? target;
    var index = -1;
    if (groupIndex != null && groupIndex >= 0 && groupIndex < g.groups.length) {
      target = g.groups[groupIndex];
      index = groupIndex;
    } else {
      for (var i = 0; i < g.groups.length; i++) {
        if (!g.groups[i].complete) {
          target = g.groups[i];
          index = i;
          break;
        }
      }
    }
    if (target == null || target.complete) return Praise.next();
    target.done += 1;
    g.lastGroup = index;
    final milestone = _milestone(g);
    final partDone = target.complete && g.groups.length > 1;
    save();
    notifyListeners();
    if (milestone != null) return milestone;
    if (partDone) return '${target.title} complete! ${Praise.next()}';
    return Praise.next();
  }

  void undoStep(Goal g) {
    if (g.isNumber) return;
    var index = g.lastGroup;
    if (index < 0 || index >= g.groups.length || g.groups[index].done <= 0) {
      index = -1;
      for (var i = g.groups.length - 1; i >= 0; i--) {
        if (g.groups[i].done > 0) {
          index = i;
          break;
        }
      }
    }
    if (index < 0) return;
    g.groups[index].done -= 1;
    g.lastGroup = index;
    save();
    notifyListeners();
  }

  /// Number goals: a fresh value. Counts as this week's check-in.
  String updateNumber(Goal g, double value) {
    g.numCurrent = value;
    g.numUpdated = DateTime.now();
    final milestone = _milestone(g);
    save();
    notifyListeners();
    return milestone ?? 'Updated. ${Praise.next()}';
  }

  void logStudy(Goal g, int minutes) {
    g.studyMinutes += minutes;
    save();
    notifyListeners();
  }
}
