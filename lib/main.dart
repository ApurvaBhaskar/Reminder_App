import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() => runApp(const ReminderApp());

// ---------------------------------------------------------------------------
// Design language: dark base, filled medium-strength cards, one color per type.
// ---------------------------------------------------------------------------
class AppColors {
  static const bg = Color(0xFF0F1115);
  static const surface = Color(0xFF181B22);
  static const slate = Color(0xFF23272F);
  static const text = Color(0xFFECEEF2);
  static const muted = Color(0xFF8A909C);
  static const accent = Color(0xFF3ECF8E);
  static const winsGreen = Color(0xFF2F8F68);
  static const taskGreen = Color(0xFF247A58);
  static const red = Color(0xFFB5403F);
  static const white = Color(0xFFF4F4F6);
  static const shade = Color.fromRGBO(15, 17, 21, 0.25);
}

// ---------------------------------------------------------------------------
// Data
// ---------------------------------------------------------------------------
class Task {
  Task({
    required this.id,
    required this.title,
    this.note = '',
    this.done = false,
    DateTime? created,
  }) : created = created ?? DateTime.now();

  final String id;
  String title;
  String note;
  bool done;
  final DateTime created;

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'note': note,
        'done': done,
        'created': created.toIso8601String(),
      };

  factory Task.fromJson(Map<String, dynamic> j) => Task(
        id: j['id'] as String,
        title: j['title'] as String,
        note: (j['note'] as String?) ?? '',
        done: (j['done'] as bool?) ?? false,
        created: DateTime.tryParse((j['created'] as String?) ?? ''),
      );
}

const List<String> kPraise = [
  "Yeah, I knew you could do this.",
  "Look at you go.",
  "That's one. Keep rolling.",
  "Small win, real win.",
  "Proud of you.",
  "Done. Easy for you.",
  "Boom. Next?",
  "You said you would, and you did.",
  "Well done.",
  "That counts. Always.",
  "Nice. Momentum is building.",
  "Told you that you had it.",
];

class TaskStore extends ChangeNotifier {
  final List<Task> tasks = [];
  final List<int> _recentPraise = [];
  final Random _rng = Random();

  List<Task> get active => tasks.where((t) => !t.done).toList();
  List<Task> get finished => tasks.where((t) => t.done).toList();
  int get doneCount => finished.length;
  int get total => tasks.length;

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('tasks');
    if (raw != null) {
      final list = jsonDecode(raw) as List<dynamic>;
      tasks
        ..clear()
        ..addAll(list.map((e) => Task.fromJson(e as Map<String, dynamic>)));
    }
    notifyListeners();
  }

  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
        'tasks', jsonEncode(tasks.map((t) => t.toJson()).toList()));
  }

  void add(String title, String note) {
    tasks.insert(
      0,
      Task(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        title: title,
        note: note,
      ),
    );
    _save();
    notifyListeners();
  }

  /// Marks a task done and returns a praise line that was not used recently.
  String complete(Task t) {
    t.done = true;
    _save();
    notifyListeners();
    return _nextPraise();
  }

  void undo(Task t) {
    t.done = false;
    _save();
    notifyListeners();
  }

  void remove(Task t) {
    tasks.removeWhere((x) => x.id == t.id);
    _save();
    notifyListeners();
  }

  String _nextPraise() {
    int pick;
    do {
      pick = _rng.nextInt(kPraise.length);
    } while (_recentPraise.contains(pick));
    _recentPraise.add(pick);
    if (_recentPraise.length > 5) _recentPraise.removeAt(0);
    return kPraise[pick];
  }
}

// ---------------------------------------------------------------------------
// App shell
// ---------------------------------------------------------------------------
class ReminderApp extends StatelessWidget {
  const ReminderApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Reminders',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: AppColors.bg,
        colorScheme: const ColorScheme.dark(
          primary: AppColors.accent,
          surface: AppColors.surface,
        ),
        useMaterial3: true,
      ),
      home: const HomePage(),
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final TaskStore store = TaskStore();
  int tab = 0;

  @override
  void initState() {
    super.initState();
    store.addListener(_refresh);
    store.load();
  }

  void _refresh() => setState(() {});

  @override
  void dispose() {
    store.removeListener(_refresh);
    super.dispose();
  }

  void _openAdd() {
    setState(() => tab = 0);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => AddTaskSheet(
        onSave: (title, note) {
          store.add(title, note);
          Navigator.of(ctx).pop();
        },
      ),
    );
  }

  Widget _nav(int i, String emoji, String label) {
    final selected = tab == i;
    return Expanded(
      child: InkWell(
        onTap: () => setState(() => tab = i),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(emoji, style: const TextStyle(fontSize: 18)),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(
                fontSize: 10,
                color: selected ? AppColors.accent : AppColors.muted,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: IndexedStack(
          index: tab,
          children: [
            TodoPage(store: store),
            const ComingSoon(emoji: '🔁', title: 'Habits', line: 'Coming in a later stage.'),
            const ComingSoon(emoji: '🎯', title: 'Goals', line: 'Coming in a later stage.'),
            const ComingSoon(emoji: '⚙️', title: 'Settings', line: 'Coming in a later stage.'),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _openAdd,
        backgroundColor: AppColors.accent,
        foregroundColor: AppColors.bg,
        shape: const CircleBorder(),
        child: const Icon(Icons.add, size: 28),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
      bottomNavigationBar: BottomAppBar(
        color: AppColors.surface,
        shape: const CircularNotchedRectangle(),
        notchMargin: 6,
        height: 64,
        padding: EdgeInsets.zero,
        child: Row(
          children: [
            _nav(0, '✅', 'To do'),
            _nav(1, '🔁', 'Habit'),
            const SizedBox(width: 64),
            _nav(2, '🎯', 'Goal'),
            _nav(3, '⚙️', 'Settings'),
          ],
        ),
      ),
    );
  }
}

class ComingSoon extends StatelessWidget {
  const ComingSoon({
    super.key,
    required this.emoji,
    required this.title,
    required this.line,
  });

  final String emoji;
  final String title;
  final String line;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(emoji, style: const TextStyle(fontSize: 40)),
          const SizedBox(height: 8),
          Text(title,
              style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w500,
                  color: AppColors.text)),
          const SizedBox(height: 4),
          Text(line, style: const TextStyle(color: AppColors.muted)),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// To do screen
// ---------------------------------------------------------------------------
const _weekdays = [
  'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'
];
const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
];

class TodoPage extends StatelessWidget {
  const TodoPage({super.key, required this.store});

  final TaskStore store;

  void _praise(BuildContext context, String msg) {
    final m = ScaffoldMessenger.of(context);
    m.hideCurrentSnackBar();
    m.showSnackBar(
      SnackBar(
        content: Text(
          msg,
          style: const TextStyle(
              color: AppColors.bg, fontWeight: FontWeight.w600),
        ),
        backgroundColor: AppColors.accent,
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final dateLine =
        '${_weekdays[now.weekday - 1]}, ${now.day} ${_months[now.month - 1]}';
    final active = store.active;
    final finished = store.finished;

    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 16, 14, 90),
      children: [
        Text(dateLine,
            style: const TextStyle(fontSize: 12, color: AppColors.muted)),
        const SizedBox(height: 2),
        const Text('To do',
            style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w500,
                color: AppColors.text)),
        const SizedBox(height: 12),
        WinsCard(done: store.doneCount, total: store.total),
        const SizedBox(height: 10),
        if (store.total == 0)
          const EmptyCard()
        else ...[
          for (final t in active)
            TaskCard(
              key: ValueKey(t.id),
              task: t,
              onDone: () => _praise(context, store.complete(t)),
              onUndo: () => store.undo(t),
              onDelete: () => store.remove(t),
            ),
          if (finished.isNotEmpty) ...[
            const Padding(
              padding: EdgeInsets.fromLTRB(2, 10, 0, 6),
              child: Text('DONE',
                  style: TextStyle(
                      fontSize: 11,
                      letterSpacing: 0.6,
                      color: AppColors.muted)),
            ),
            for (final t in finished)
              TaskCard(
                key: ValueKey(t.id),
                task: t,
                onDone: () {},
                onUndo: () => store.undo(t),
                onDelete: () => store.remove(t),
              ),
          ],
        ],
      ],
    );
  }
}

class WinsCard extends StatelessWidget {
  const WinsCard({super.key, required this.done, required this.total});

  final int done;
  final int total;

  @override
  Widget build(BuildContext context) {
    final fraction = total == 0 ? 0.0 : done / total;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.winsGreen,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text("Today's wins",
              style: TextStyle(fontSize: 12, color: AppColors.white)),
          const SizedBox(height: 2),
          Text(
            '$done of $total',
            style: const TextStyle(
                fontSize: 30,
                fontWeight: FontWeight.w500,
                color: AppColors.white),
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: fraction,
              minHeight: 8,
              backgroundColor: const Color.fromRGBO(15, 17, 21, 0.3),
              valueColor: const AlwaysStoppedAnimation(AppColors.white),
            ),
          ),
          const SizedBox(height: 8),
          const Text('Small wins count. Every one.',
              style: TextStyle(fontSize: 12, color: AppColors.white)),
        ],
      ),
    );
  }
}

class EmptyCard extends StatelessWidget {
  const EmptyCard({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.slate,
        borderRadius: BorderRadius.circular(18),
      ),
      child: const Text(
        'Nothing here yet. Tap the + button to add your first task.',
        style: TextStyle(color: AppColors.muted),
      ),
    );
  }
}

class TaskCard extends StatelessWidget {
  const TaskCard({
    super.key,
    required this.task,
    required this.onDone,
    required this.onUndo,
    required this.onDelete,
  });

  final Task task;
  final VoidCallback onDone;
  final VoidCallback onUndo;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final done = task.done;
    return Dismissible(
      key: ValueKey('dismiss-${task.id}'),
      direction: DismissDirection.endToStart,
      onDismissed: (_) => onDelete(),
      background: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.only(right: 20),
        alignment: Alignment.centerRight,
        decoration: BoxDecoration(
          color: AppColors.red,
          borderRadius: BorderRadius.circular(18),
        ),
        child: const Icon(Icons.delete_outline, color: AppColors.white),
      ),
      child: Opacity(
        opacity: done ? 0.55 : 1,
        child: Container(
          width: double.infinity,
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppColors.taskGreen,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                done ? 'DONE' : 'TASK',
                style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w500,
                    color: AppColors.white),
              ),
              const SizedBox(height: 4),
              Text(
                task.title,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                  color: AppColors.white,
                  decoration: done ? TextDecoration.lineThrough : null,
                ),
              ),
              if (task.note.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(task.note,
                    style: const TextStyle(
                        fontSize: 12, color: AppColors.white)),
              ],
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: GestureDetector(
                      onTap: done ? onUndo : onDone,
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 9),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: done ? AppColors.shade : AppColors.bg,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          done ? 'Undo' : 'Done',
                          style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              color: AppColors.text),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Add sheet
// ---------------------------------------------------------------------------
class AddTaskSheet extends StatefulWidget {
  const AddTaskSheet({super.key, required this.onSave});

  final void Function(String title, String note) onSave;

  @override
  State<AddTaskSheet> createState() => _AddTaskSheetState();
}

class _AddTaskSheetState extends State<AddTaskSheet> {
  final _title = TextEditingController();
  final _note = TextEditingController();

  @override
  void dispose() {
    _title.dispose();
    _note.dispose();
    super.dispose();
  }

  void _save() {
    final title = _title.text.trim();
    if (title.isEmpty) return;
    widget.onSave(title, _note.text.trim());
  }

  InputDecoration _field(String hint) => InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(color: AppColors.muted),
        filled: true,
        fillColor: AppColors.slate,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      );

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
          16, 12, 16, 16 + MediaQuery.of(context).viewInsets.bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: const Color(0xFF3A3F4B),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 12),
          const Text("What's new?",
              style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                  color: AppColors.text)),
          const SizedBox(height: 10),
          TextField(
            controller: _title,
            autofocus: true,
            textCapitalization: TextCapitalization.sentences,
            style: const TextStyle(color: AppColors.text),
            decoration: _field('Task, for example: Pay electricity bill'),
            onSubmitted: (_) => _save(),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _note,
            textCapitalization: TextCapitalization.sentences,
            style: const TextStyle(color: AppColors.text),
            decoration: _field('Note (optional)'),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: _save,
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.accent,
                foregroundColor: AppColors.bg,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
              ),
              child: const Text('Save task',
                  style: TextStyle(fontWeight: FontWeight.w600)),
            ),
          ),
        ],
      ),
    );
  }
}
