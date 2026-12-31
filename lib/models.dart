/// How often something repeats or how far ahead it looks.
enum Horizon { daily, weekly, monthly, yearly }

extension HorizonX on Horizon {
  String get label => const ['Daily', 'Weekly', 'Monthly', 'Yearly'][index];
  String get unitWord => const ['day', 'week', 'month', 'year'][index];
  String get perWord => const ['a day', 'a week', 'a month', 'a year'][index];
}

/// A key naming the period a date falls in. Used to reset habits.
String periodKey(Horizon h, DateTime d) {
  switch (h) {
    case Horizon.daily:
      return '${d.year}-${d.month}-${d.day}';
    case Horizon.weekly:
      final mon = d.subtract(Duration(days: d.weekday - 1));
      return 'w${mon.year}-${mon.month}-${mon.day}';
    case Horizon.monthly:
      return 'm${d.year}-${d.month}';
    case Horizon.yearly:
      return 'y${d.year}';
  }
}

/// The key of the period just before the one `d` falls in.
String previousPeriodKey(Horizon h, DateTime d) {
  switch (h) {
    case Horizon.daily:
      return periodKey(h, d.subtract(const Duration(days: 1)));
    case Horizon.weekly:
      return periodKey(h, d.subtract(const Duration(days: 7)));
    case Horizon.monthly:
      return periodKey(h, DateTime(d.year, d.month - 1, 1));
    case Horizon.yearly:
      return periodKey(h, DateTime(d.year - 1, 6, 1));
  }
}

class Task {
  Task({
    required this.id,
    required this.title,
    this.note = '',
    this.done = false,
    DateTime? created,
    this.due,
    this.nagMinutes = 30,
    this.slot = 0,
    this.minutes = 0,
    this.skipped = false,
    this.horizonIndex = 0,
  }) : created = created ?? DateTime.now();

  final String id;
  String title;
  String note;
  bool done;
  final DateTime created;

  /// Deadline (optional). Without one there are no reminders.
  DateTime? due;

  /// Minutes between nags once the deadline arrives.
  int nagMinutes;

  /// Number used to build notification ids for this task.
  int slot;

  /// Rough time the task takes (0 = not set). Up to 10 counts as a quick one.
  int minutes;

  /// Dropped or cleared with "Start fresh". Kept as a record, never erased.
  bool skipped;

  /// Daily, weekly, monthly or yearly (index into Horizon).
  int horizonIndex;

  Horizon get horizon => Horizon.values[horizonIndex];

  bool get isQuick => minutes > 0 && minutes <= 10;
  bool get isOpen => !done && !skipped;

  /// Days the task has slipped past its deadline. A task due on the 16th that
  /// is not done becomes a priority task due on the 17th, then the 18th, etc.
  int get movedDays {
    final d = due;
    if (!isOpen || d == null) return 0;
    final now = DateTime.now();
    if (!now.isAfter(d)) return 0;
    return now.difference(d).inDays + 1;
  }

  DateTime? get effectiveDue {
    final d = due;
    if (d == null) return null;
    return d.add(Duration(days: movedDays));
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'note': note,
        'done': done,
        'created': created.toIso8601String(),
        'due': due?.toIso8601String(),
        'nag': nagMinutes,
        'slot': slot,
        'minutes': minutes,
        'skipped': skipped,
        'horizon': horizonIndex,
      };

  factory Task.fromJson(Map<String, dynamic> j) => Task(
        id: j['id'] as String,
        title: j['title'] as String,
        note: (j['note'] as String?) ?? '',
        done: (j['done'] as bool?) ?? false,
        created: DateTime.tryParse((j['created'] as String?) ?? ''),
        due: DateTime.tryParse((j['due'] as String?) ?? ''),
        nagMinutes: (j['nag'] as int?) ?? 30,
        slot: (j['slot'] as int?) ?? 0,
        minutes: (j['minutes'] as int?) ?? 0,
        skipped: (j['skipped'] as bool?) ?? false,
        horizonIndex: ((j['horizon'] as int?) ?? 0).clamp(0, 3),
      );
}

enum HabitType { count, yesNo, timed }

class Habit {
  Habit({
    required this.id,
    required this.title,
    this.type = HabitType.yesNo,
    this.target = 1,
    this.progress = 0,
    this.day = '',
    this.streak = 0,
    this.lastDoneDay = '',
    this.timerEnd,
    this.periodIndex = 0,
  });

  final String id;
  String title;
  HabitType type;

  /// Count habits: times per day. Timed habits: minutes. Yes/no: 1.
  int target;

  /// Today's progress, reset every day.
  int progress;

  /// The day (see dayKey) that `progress` belongs to.
  String day;

  int streak;
  String lastDoneDay;

  /// For timed habits: when the running timer finishes.
  DateTime? timerEnd;

  /// Repeat period: daily, weekly, monthly or yearly (index into Horizon).
  int periodIndex;

  Horizon get period => Horizon.values[periodIndex];

  bool get done => progress >= target;

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'type': type.index,
        'target': target,
        'progress': progress,
        'day': day,
        'streak': streak,
        'lastDoneDay': lastDoneDay,
        'timerEnd': timerEnd?.toIso8601String(),
        'period': periodIndex,
      };

  factory Habit.fromJson(Map<String, dynamic> j) => Habit(
        id: j['id'] as String,
        title: j['title'] as String,
        type: HabitType.values[(j['type'] as int?) ?? 1],
        target: (j['target'] as int?) ?? 1,
        progress: (j['progress'] as int?) ?? 0,
        day: (j['day'] as String?) ?? '',
        streak: (j['streak'] as int?) ?? 0,
        lastDoneDay: (j['lastDoneDay'] as String?) ?? '',
        timerEnd: DateTime.tryParse((j['timerEnd'] as String?) ?? ''),
        periodIndex: ((j['period'] as int?) ?? 0).clamp(0, 3),
      );
}

/// One part of a goal: a course, a chapter set, a bank to check. A part with
/// total 1 is simply a single named step.
class GoalGroup {
  GoalGroup({required this.title, required this.total, this.done = 0});

  String title;
  int total;
  int done;

  bool get complete => done >= total;

  Map<String, dynamic> toJson() =>
      {'title': title, 'total': total, 'done': done};

  factory GoalGroup.fromJson(Map<String, dynamic> j) => GoalGroup(
        title: (j['title'] as String?) ?? 'Steps',
        total: (j['total'] as int?) ?? 1,
        done: (j['done'] as int?) ?? 0,
      );
}

enum GoalMode { steps, number }

/// Any kind of goal. Tracked by steps (in parts of different sizes) or by a
/// number (like growing an amount by 20%).
class Goal {
  Goal({
    required this.id,
    required this.title,
    this.horizonIndex = 2,
    this.mode = GoalMode.steps,
    List<GoalGroup>? groups,
    this.numStart = 0,
    this.numCurrent = 0,
    this.numTarget = 100,
    this.numUnit = '',
    this.numUpdated,
    DateTime? start,
    this.end,
    this.studyMinutes = 0,
    this.milestones = 0,
    this.archived = false,
    this.lastGroup = -1,
  })  : groups = groups ?? [],
        start = start ?? DateTime.now();

  final String id;
  String title;
  int horizonIndex;
  GoalMode mode;
  final List<GoalGroup> groups;

  // Number goals.
  double numStart;
  double numCurrent;
  double numTarget;
  String numUnit;
  DateTime? numUpdated;

  final DateTime start;

  /// Optional finish-by date.
  DateTime? end;

  /// Minutes of study or work logged against this goal.
  int studyMinutes;

  /// Highest milestone reached: 0 none, 1 = 25%, 2 = 50%, 3 = 75%, 4 = done.
  int milestones;

  bool archived;

  /// The part most recently ticked, so Undo takes back the right one.
  int lastGroup;

  Horizon get horizon => Horizon.values[horizonIndex];
  bool get isNumber => mode == GoalMode.number;

  int get total => groups.fold(0, (a, g) => a + g.total);
  int get done => groups.fold(0, (a, g) => a + g.done);

  double get fraction {
    if (isNumber) {
      final span = numTarget - numStart;
      if (span == 0) return numCurrent >= numTarget ? 1.0 : 0.0;
      return ((numCurrent - numStart) / span).clamp(0.0, 1.0);
    }
    final t = total;
    return t == 0 ? 0.0 : (done / t).clamp(0.0, 1.0);
  }

  bool get complete => fraction >= 1;

  int get coursesDone => groups.where((g) => g.complete).length;

  GoalGroup? get nextGroup {
    for (final g in groups) {
      if (!g.complete) return g;
    }
    return null;
  }

  String get nextLabel {
    if (complete) return 'All done';
    if (isNumber) {
      return 'Target ${_fmtNum(numTarget)}${numUnit.isEmpty ? '' : ' $numUnit'}';
    }
    final g = nextGroup;
    if (g == null) return 'All done';
    if (g.total == 1) return 'Next: ${g.title}';
    return 'Next: ${g.title} · ${g.done + 1} of ${g.total}';
  }

  static String _fmtNum(double v) =>
      v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(1);

  String get valueText =>
      '${_fmtNum(numCurrent)}${numUnit.isEmpty ? '' : ' $numUnit'}';

  /// Days past the finish-by date (0 when on time or no date).
  int get overdueDays {
    final e = end;
    if (e == null || complete || archived) return 0;
    final now = DateTime.now();
    if (!now.isAfter(e)) return 0;
    return now.difference(e).inDays + 1;
  }

  int get daysLeft {
    final e = end;
    if (e == null) return 0;
    return e.difference(DateTime.now()).inDays;
  }

  /// How far ahead (positive) or behind (negative) of a straight line.
  double get paceGap {
    final e = end;
    if (e == null || complete) return 0;
    final span = e.difference(start).inMinutes;
    final spent = DateTime.now().difference(start).inMinutes;
    final frac = span <= 0 ? 1.0 : (spent / span).clamp(0.0, 1.0);
    final gap = fraction - frac;
    return isNumber ? gap : gap * total;
  }

  /// Plain-words pace against a straight line from start to finish-by.
  String get paceText {
    if (complete) return 'Complete';
    if (end == null) return 'No deadline';
    if (overdueDays > 0) return 'Past the date';
    final gap = paceGap;
    if (isNumber) {
      if (gap >= 0.05) return 'Ahead of pace';
      if (gap > -0.05) return 'On track';
      return 'Behind pace';
    }
    if (gap >= 1) return 'Ahead of pace';
    if (gap > -1) return 'On track';
    return 'Behind by ${(-gap).ceil()}';
  }

  bool get behind {
    if (complete || end == null || overdueDays > 0) return false;
    return isNumber ? paceGap <= -0.05 : paceGap <= -1;
  }

  /// What finishing by the date needs from here, updated as you go.
  String get needText {
    if (complete || end == null || overdueDays > 0) return '';
    final left = daysLeft;
    if (isNumber) {
      final togo = numTarget - numCurrent;
      return '${_fmtNum(togo)}${numUnit.isEmpty ? '' : ' $numUnit'} to go';
    }
    final remaining = total - done;
    if (left <= 7) {
      return remaining == 1 ? '1 left this week' : '$remaining left this week';
    }
    final perWeek = (remaining / (left / 7)).ceil();
    return 'Needs about $perWeek a week now';
  }

  /// A nudge with a next step, only when behind.
  String get warningText {
    if (!behind) return '';
    if (isNumber) return 'Slipping behind. A small update this week helps.';
    final left = daysLeft <= 0 ? 1 : daysLeft;
    final remaining = total - done;
    final perDay = (remaining / left).ceil();
    final gap = (-paceGap).ceil();
    return '$gap behind. Try $perDay today to catch up.';
  }

  /// Number goals ask for a fresh value once a week.
  bool get checkInDue {
    if (!isNumber || complete || archived) return false;
    final last = numUpdated ?? start;
    return DateTime.now().difference(last).inDays >= 7;
  }

  String get studyText {
    if (studyMinutes <= 0) return '';
    final h = studyMinutes ~/ 60;
    final m = studyMinutes % 60;
    if (h == 0) return '${m}m studied';
    return m == 0 ? '${h}h studied' : '${h}h ${m}m studied';
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'horizon': horizonIndex,
        'mode': mode.index,
        'groups': groups.map((g) => g.toJson()).toList(),
        'numStart': numStart,
        'numCurrent': numCurrent,
        'numTarget': numTarget,
        'numUnit': numUnit,
        'numUpdated': numUpdated?.toIso8601String(),
        'start': start.toIso8601String(),
        'end': end?.toIso8601String(),
        'study': studyMinutes,
        'milestones': milestones,
        'archived': archived,
        'lastGroup': lastGroup,
      };

  factory Goal.fromJson(Map<String, dynamic> j) {
    // Goals saved by the previous version: groups and perGroup were numbers.
    if (j['perGroup'] != null) {
      final count = (j['groups'] as int?) ?? 1;
      final per = (j['perGroup'] as int?) ?? 1;
      final doneAll = (j['done'] as int?) ?? 0;
      final groups = List.generate(count, (i) {
        final d = (doneAll - i * per).clamp(0, per);
        return GoalGroup(
          title: count == 1 ? 'Steps' : 'Course ${i + 1}',
          total: per,
          done: d,
        );
      });
      return Goal(
        id: j['id'] as String,
        title: j['title'] as String,
        groups: groups,
        start: DateTime.tryParse((j['start'] as String?) ?? ''),
        end: DateTime.tryParse((j['end'] as String?) ?? ''),
      );
    }
    final rawGroups = (j['groups'] as List<dynamic>?) ?? const [];
    return Goal(
      id: j['id'] as String,
      title: j['title'] as String,
      horizonIndex: ((j['horizon'] as int?) ?? 2).clamp(0, 3),
      mode: GoalMode.values[((j['mode'] as int?) ?? 0).clamp(0, 1)],
      groups: rawGroups
          .map((e) => GoalGroup.fromJson(e as Map<String, dynamic>))
          .toList(),
      numStart: (j['numStart'] as num?)?.toDouble() ?? 0,
      numCurrent: (j['numCurrent'] as num?)?.toDouble() ?? 0,
      numTarget: (j['numTarget'] as num?)?.toDouble() ?? 100,
      numUnit: (j['numUnit'] as String?) ?? '',
      numUpdated: DateTime.tryParse((j['numUpdated'] as String?) ?? ''),
      start: DateTime.tryParse((j['start'] as String?) ?? ''),
      end: DateTime.tryParse((j['end'] as String?) ?? ''),
      studyMinutes: (j['study'] as int?) ?? 0,
      milestones: (j['milestones'] as int?) ?? 0,
      archived: (j['archived'] as bool?) ?? false,
      lastGroup: (j['lastGroup'] as int?) ?? -1,
    );
  }
}

/// A saved shape for a goal, so the next one starts filled in.
class GoalTemplate {
  GoalTemplate({required this.name, required this.parts, this.builtIn = false});

  final String name;
  final List<GoalGroup> parts;
  final bool builtIn;

  Map<String, dynamic> toJson() => {
        'name': name,
        'parts': parts.map((g) => GoalGroup(title: g.title, total: g.total).toJson()).toList(),
      };

  factory GoalTemplate.fromJson(Map<String, dynamic> j) => GoalTemplate(
        name: (j['name'] as String?) ?? 'Template',
        parts: ((j['parts'] as List<dynamic>?) ?? const [])
            .map((e) => GoalGroup.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}
