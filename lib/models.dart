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
      );
}

/// A goal with a target date, made of steps such as course modules.
/// 4 courses x 6 modules each = groups 4, perGroup 6, total 24.
class Goal {
  Goal({
    required this.id,
    required this.title,
    this.groups = 1,
    this.perGroup = 1,
    this.done = 0,
    DateTime? start,
    required this.end,
  }) : start = start ?? DateTime.now();

  final String id;
  String title;
  int groups;
  int perGroup;
  int done;
  final DateTime start;
  DateTime end;

  int get total => groups * perGroup;
  bool get complete => done >= total;
  int get coursesDone => groups > 1 ? done ~/ perGroup : 0;
  String get unit => groups > 1 ? 'module' : 'step';

  /// Steps needed per week to finish by the end date.
  int get perWeek {
    final days = end.difference(start).inDays;
    final weeks = days <= 7 ? 1.0 : days / 7;
    return (total / weeks).ceil();
  }

  String get nextLabel {
    if (complete) return 'All done';
    if (groups > 1) {
      return 'Next: Course ${done ~/ perGroup + 1} · Module ${done % perGroup + 1}';
    }
    return 'Next: step ${done + 1}';
  }

  /// Plain-words pace against a straight line from start to end.
  String get paceText {
    if (complete) return 'Complete';
    final now = DateTime.now();
    if (now.isAfter(end)) return '${total - done} left, past the date';
    final span = end.difference(start).inMinutes;
    final spent = now.difference(start).inMinutes;
    final frac = span <= 0 ? 1.0 : (spent / span).clamp(0.0, 1.0);
    final diff = done - total * frac;
    if (diff >= 1) return 'Ahead of pace';
    if (diff > -1) return 'On track';
    return 'Behind by ${(-diff).ceil()}';
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'groups': groups,
        'perGroup': perGroup,
        'done': done,
        'start': start.toIso8601String(),
        'end': end.toIso8601String(),
      };

  factory Goal.fromJson(Map<String, dynamic> j) => Goal(
        id: j['id'] as String,
        title: j['title'] as String,
        groups: (j['groups'] as int?) ?? 1,
        perGroup: (j['perGroup'] as int?) ?? 1,
        done: (j['done'] as int?) ?? 0,
        start: DateTime.tryParse((j['start'] as String?) ?? ''),
        end: DateTime.tryParse((j['end'] as String?) ?? '') ??
            DateTime.now().add(const Duration(days: 30)),
      );
}
