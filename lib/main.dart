import 'package:flutter/material.dart';

import 'notifier.dart';
import 'pages_goal.dart';
import 'pages_habit.dart';
import 'pages_setup.dart';
import 'pages_todo.dart';
import 'pin.dart';
import 'stores.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Notifier.init();
  runApp(const ReminderApp());
}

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

class _HomePageState extends State<HomePage> with WidgetsBindingObserver {
  final TaskStore tasks = TaskStore();
  final HabitStore habits = HabitStore();
  final GoalStore goals = GoalStore();
  int tab = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    tasks.addListener(_refresh);
    habits.addListener(_refresh);
    goals.addListener(_refresh);
    PinService.changed.addListener(_reloadFromDisk);
    _startUp();
    // Ask once the first screen is visible, so Android can show the prompt.
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await Future<void>.delayed(const Duration(milliseconds: 800));
      await Notifier.requestPermissions();
    });
  }

  Future<void> _startUp() async {
    await tasks.load();
    await habits.load();
    await goals.load();
    await PinService.refresh();
  }

  /// A button on the pinned card changed data while the app was closed or
  /// in the background, so read everything again.
  Future<void> _reloadFromDisk() async {
    await tasks.load(quiet: true);
    await habits.load(quiet: true);
    await goals.load(quiet: true);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _resume();
    }
  }

  Future<void> _resume() async {
    await _reloadFromDisk();
    await tasks.rescheduleAll();
    habits.rollover();
    await PinService.refresh();
    if (mounted) setState(() {});
  }

  void _refresh() => setState(() {});

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    tasks.removeListener(_refresh);
    habits.removeListener(_refresh);
    goals.removeListener(_refresh);
    PinService.changed.removeListener(_reloadFromDisk);
    super.dispose();
  }

  void _openAdd() {
    // The plus button adds what the current tab holds. Settings adds a task.
    final addingHabit = tab == 1;
    final addingGoal = tab == 2;
    if (tab == 3) setState(() => tab = 0);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        if (addingGoal) {
          return AddGoalSheet(
            onSave: (title, groups, perGroup, end) {
              goals.add(title, groups, perGroup, end);
              Navigator.of(ctx).pop();
            },
          );
        }
        if (addingHabit) {
          return AddHabitSheet(
            onSave: (title, type, target) {
              habits.add(title, type, target);
              Navigator.of(ctx).pop();
            },
          );
        }
        return AddTaskSheet(
          onSave: (title, note, due, nag, minutes) {
            tasks.add(title, note, due, nag, minutes);
            Navigator.of(ctx).pop();
          },
        );
      },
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
                fontSize: 12,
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
            TodoPage(store: tasks),
            HabitPage(store: habits),
            GoalPage(store: goals),
            const SetupPage(),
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
