import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:home_widget/home_widget.dart';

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

  /// When the app last came back from the background. A card button handled
  /// soon after that brought it forward, so it steps back out afterwards.
  DateTime? _cameBackAt;
  AppLifecycleState? _lastState;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    tasks.addListener(_refresh);
    habits.addListener(_refresh);
    goals.addListener(_refresh);
    PinService.changed.addListener(_reloadFromDisk);
    PinService.actionDone.addListener(_onAction);
    HomeWidget.widgetClicked.listen((uri) {
      PinService.handleAction(uri?.host);
    });
    _startUp();
    // Ask once the first screen is visible, so Android can show the prompt.
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await Future<void>.delayed(const Duration(milliseconds: 800));
      await Notifier.requestPermissions();
    });
  }

  Future<void> _startUp() async {
    await PinService.log('app started');
    await tasks.load();
    await habits.load();
    await goals.load();

    // Did a card button (notification or widget) start the app?
    String? launch = await Notifier.launchAction();
    if (launch == null) {
      final uri = await HomeWidget.initiallyLaunchedFromHomeWidget();
      launch = uri?.host;
    }
    if (launch != null && launch.isNotEmpty) {
      _cameBackAt = DateTime.now();
      await PinService.handleAction(launch);
      // _onAction decides whether to step back out.
      return;
    }
    await PinService.refresh();
  }

  /// A card button was handled: reload, and step back out if it came from
  /// outside the app.
  Future<void> _onAction() async {
    await _reloadFromDisk();
    final action = PinService.actionDone.value.split('@').first;
    final came = _cameBackAt;
    _cameBackAt = null;
    final recent =
        came != null && DateTime.now().difference(came).inSeconds < 10;
    if (recent && action != 'open') {
      await Future<void>.delayed(const Duration(milliseconds: 500));
      SystemNavigator.pop();
    }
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
      if (_lastState == AppLifecycleState.paused ||
          _lastState == AppLifecycleState.hidden) {
        _cameBackAt = DateTime.now();
      }
      _resume();
    }
    _lastState = state;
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
    PinService.actionDone.removeListener(_onAction);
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
            templates: goals.templates,
            onSave: (goal, saveAsTemplate) {
              goals.add(goal);
              if (saveAsTemplate) {
                goals.saveTemplate(goal.title, goal.groups);
              }
              Navigator.of(ctx).pop();
            },
          );
        }
        if (addingHabit) {
          return AddHabitSheet(
            onSave: (title, type, target, period) {
              habits.add(title, type, target, period);
              Navigator.of(ctx).pop();
            },
          );
        }
        return AddTaskSheet(
          onSave: (title, note, due, nag, minutes, horizon) {
            tasks.add(title, note, due, nag, minutes, horizon);
            Navigator.of(ctx).pop();
          },
        );
      },
    );
  }

  Widget _nav(int i, IconData filled, IconData outlined, String label) {
    final selected = tab == i;
    return Expanded(
      child: InkWell(
        onTap: () => setState(() => tab = i),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 3),
              decoration: BoxDecoration(
                color: selected
                    ? const Color.fromRGBO(62, 207, 142, 0.18)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(
                selected ? filled : outlined,
                size: 24,
                color: selected ? AppColors.accent : AppColors.muted,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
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
            TodoPage(
              store: tasks,
              goals: goals,
              onOpenGoals: () => setState(() => tab = 2),
            ),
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
        height: 70,
        padding: EdgeInsets.zero,
        child: Row(
          children: [
            _nav(0, Icons.check_circle, Icons.check_circle_outline, 'To do'),
            _nav(1, Icons.repeat_on, Icons.repeat, 'Habit'),
            const SizedBox(width: 64),
            _nav(2, Icons.flag, Icons.flag_outlined, 'Goal'),
            _nav(3, Icons.settings, Icons.settings_outlined, 'Settings'),
          ],
        ),
      ),
    );
  }
}
