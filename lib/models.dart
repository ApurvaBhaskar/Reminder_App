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

  /// Days the task has slipped past its deadline. A task due on the 16th that
  /// is not done becomes a priority task due on the 17th, then the 18th, etc.
  int get movedDays {
    final d = due;
    if (done || d == null) return 0;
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
      );
}
