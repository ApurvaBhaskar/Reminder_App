import 'dart:async';

import 'package:flutter/material.dart';

import 'models.dart';
import 'stores.dart';
import 'theme.dart';

class HabitPage extends StatefulWidget {
  const HabitPage({super.key, required this.store});

  final HabitStore store;

  @override
  State<HabitPage> createState() => _HabitPageState();
}

class _HabitPageState extends State<HabitPage> {
  int? filter; // null means All

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final shownHabits = filter == null
        ? store.habits
        : store.habits.where((h) => h.periodIndex == filter).toList();
    final doneCount = store.habits.where((h) => h.done).length;
    final total = store.habits.length;

    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 16, 14, 90),
      children: [
        PageHeader(
          icon: Icons.repeat,
          title: 'Habits',
          subtitle: total == 0
              ? 'Build your routine'
              : '$doneCount of $total met this period',
          color: const Color(0xFF6FA8F0),
        ),
        const SizedBox(height: 12),
        HorizonChips(
            selected: filter, onChanged: (v) => setState(() => filter = v)),
        const SizedBox(height: 12),
        if (shownHabits.isEmpty)
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: AppColors.slate,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Text(
              store.habits.isEmpty
                  ? 'No habits yet. Tap the + button to add one, like calling your parents every day or posting twice a week.'
                  : 'No habits under this filter.',
              style: const TextStyle(color: AppColors.muted, fontSize: 14),
            ),
          )
        else
          for (final h in shownHabits)
            Dismissible(
              key: ValueKey('habit-${h.id}'),
              direction: DismissDirection.endToStart,
              onDismissed: (_) => store.remove(h),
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
              child: GestureDetector(
                onLongPress: () =>
                    confirmDelete(context, h.title, () => store.remove(h)),
                child: switch (h.type) {
                  HabitType.count => CountCard(habit: h, store: store),
                  HabitType.yesNo => YesNoCard(habit: h, store: store),
                  HabitType.timed => TimedCard(habit: h, store: store),
                },
              ),
            ),
      ],
    );
  }
}

Widget _shell({required Color color, required Widget child, bool dim = false}) {
  return Opacity(
    opacity: dim ? 0.85 : 1,
    child: Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(18),
      ),
      child: child,
    ),
  );
}

String _streakText(int streak, [String unit = 'day']) {
  if (streak <= 0) return 'Start your streak';
  return streak == 1 ? 'Streak: 1 $unit' : 'Streak: $streak ${unit}s';
}

Widget _pill(String text, VoidCallback onTap, {bool dark = true}) {
  return Expanded(
    child: GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: dark ? AppColors.bg : AppColors.shade,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(text,
            style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: AppColors.text)),
      ),
    ),
  );
}

// ---------------------------------------------------------------------------
// Count habit: one segment per time, tap +1 to fill the next
// ---------------------------------------------------------------------------
class CountCard extends StatelessWidget {
  const CountCard({super.key, required this.habit, required this.store});

  final Habit habit;
  final HabitStore store;

  @override
  Widget build(BuildContext context) {
    final h = habit;
    final segments = h.target <= 20;
    return _shell(
      color: AppColors.blue,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('${h.period.label.toUpperCase()} · ${h.target} ${h.period.perWord.toUpperCase()}',
              style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: AppColors.white)),
          const SizedBox(height: 4),
          Text(h.title,
              style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                  color: AppColors.white)),
          const SizedBox(height: 2),
          Text('${h.progress} of ${h.target}',
              style: const TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w500,
                  color: AppColors.white)),
          const SizedBox(height: 8),
          if (segments)
            Row(
              children: [
                for (var i = 0; i < h.target; i++)
                  Expanded(
                    child: Container(
                      height: 9,
                      margin: EdgeInsets.only(right: i == h.target - 1 ? 0 : 3),
                      decoration: BoxDecoration(
                        color: i < h.progress
                            ? shadeGreen(i, h.target)
                            : const Color.fromRGBO(244, 244, 246, 0.3),
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
              ],
            )
          else
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: (h.progress / h.target).clamp(0.0, 1.0),
                minHeight: 9,
                backgroundColor: const Color.fromRGBO(244, 244, 246, 0.3),
                valueColor: const AlwaysStoppedAnimation(AppColors.white),
              ),
            ),
          const SizedBox(height: 6),
          Text(_streakText(store.streakOf(h), h.period.unitWord),
              style: const TextStyle(fontSize: 14, color: AppColors.white)),
          const SizedBox(height: 10),
          Row(
            children: [
              _pill(
                  h.done
                      ? 'Done for this ${h.period.unitWord}'
                      : (h.period == Horizon.daily ? '+1' : 'Did it'), () {
                final p = store.tap(h);
                if (p != null) showPraise(context, p);
              }),
              const SizedBox(width: 6),
              _pill('Undo', () => store.undoOne(h), dark: false),
            ],
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Yes or no habit: one tap
// ---------------------------------------------------------------------------
class YesNoCard extends StatelessWidget {
  const YesNoCard({super.key, required this.habit, required this.store});

  final Habit habit;
  final HabitStore store;

  @override
  Widget build(BuildContext context) {
    final h = habit;
    return GestureDetector(
      onTap: () {
        final p = store.tap(h);
        if (p != null) showPraise(context, p);
      },
      child: _shell(
        color: AppColors.taskGreen,
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('YES OR NO',
                      style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          color: AppColors.white)),
                  const SizedBox(height: 4),
                  Text(
                    h.title,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                      color: AppColors.white,
                      decoration: h.done ? TextDecoration.lineThrough : null,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(_streakText(store.streakOf(h)),
                      style: const TextStyle(
                          fontSize: 13, color: AppColors.white)),
                ],
              ),
            ),
            Container(
              width: 36,
              height: 36,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: h.done ? AppColors.accent : AppColors.shade,
                border: Border.all(
                    color: h.done ? AppColors.accent : AppColors.white,
                    width: 2),
              ),
              child: h.done
                  ? const Icon(Icons.check, color: AppColors.bg, size: 20)
                  : null,
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Timed habit: start a countdown, it completes when the time is up
// ---------------------------------------------------------------------------
class TimedCard extends StatefulWidget {
  const TimedCard({super.key, required this.habit, required this.store});

  final Habit habit;
  final HabitStore store;

  @override
  State<TimedCard> createState() => _TimedCardState();
}

class _TimedCardState extends State<TimedCard> {
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  void _tick() {
    final h = widget.habit;
    final end = h.timerEnd;
    if (end != null && !DateTime.now().isBefore(end)) {
      final praise = widget.store.completeTimer(h);
      if (mounted) showPraise(context, praise);
    }
    if (mounted) setState(() {});
  }

  String _remaining(DateTime end) {
    final diff = end.difference(DateTime.now());
    final secs = diff.inSeconds < 0 ? 0 : diff.inSeconds;
    final m = (secs ~/ 60).toString();
    final s = (secs % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final h = widget.habit;
    final end = h.timerEnd;
    final running = end != null;

    double fraction;
    if (h.done) {
      fraction = 1;
    } else if (running) {
      final total = h.target * 60;
      final left = end.difference(DateTime.now()).inSeconds;
      fraction = ((total - left) / total).clamp(0.0, 1.0);
    } else {
      fraction = 0;
    }

    return _shell(
      color: AppColors.purple,
      child: Row(
        children: [
          SizedBox(
            width: 56,
            height: 56,
            child: Stack(
              alignment: Alignment.center,
              children: [
                SizedBox(
                  width: 56,
                  height: 56,
                  child: CircularProgressIndicator(
                    value: fraction,
                    strokeWidth: 5,
                    backgroundColor: const Color.fromRGBO(244, 244, 246, 0.3),
                    valueColor: const AlwaysStoppedAnimation(AppColors.white),
                  ),
                ),
                Text(
                  h.done
                      ? '✓'
                      : running
                          ? _remaining(end)
                          : '${h.target}m',
                  style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: AppColors.white),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('TIMED · ${h.target} MIN',
                    style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: AppColors.white)),
                const SizedBox(height: 4),
                Text(h.title,
                    style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w500,
                        color: AppColors.white)),
                const SizedBox(height: 2),
                Text(_streakText(widget.store.streakOf(h)),
                    style: const TextStyle(
                        fontSize: 13, color: AppColors.white)),
                const SizedBox(height: 8),
                Row(
                  children: [
                    if (h.done)
                      _pill('Reset', () => widget.store.resetTimed(h),
                          dark: false)
                    else if (running)
                      _pill('Stop', () => widget.store.stopTimer(h),
                          dark: false)
                    else
                      _pill('Start', () => widget.store.startTimer(h)),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Add habit sheet
// ---------------------------------------------------------------------------
class AddHabitSheet extends StatefulWidget {
  const AddHabitSheet({super.key, required this.onSave});

  final void Function(String title, HabitType type, int target, int period)
      onSave;

  @override
  State<AddHabitSheet> createState() => _AddHabitSheetState();
}

class _AddHabitSheetState extends State<AddHabitSheet> {
  final _title = TextEditingController();
  HabitType _type = HabitType.count;
  int _period = 0; // 0 daily, 1 weekly, 2 monthly, 3 yearly
  int _count = 8;
  int _times = 2;
  int _minutes = 20;

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  void _save() {
    final title = _title.text.trim();
    if (title.isEmpty) return;
    int target;
    if (_period != 0) {
      target = _times;
    } else if (_type == HabitType.count) {
      target = _count;
    } else if (_type == HabitType.timed) {
      target = _minutes;
    } else {
      target = 1;
    }
    widget.onSave(title, _type, target, _period);
  }

  Widget _chip(String text, HabitType type) {
    final selected = _type == type;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _type = type),
        child: Container(
          margin: const EdgeInsets.only(right: 6),
          padding: const EdgeInsets.symmetric(vertical: 10),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? AppColors.accent : AppColors.slate,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(
            text,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w500,
              color: selected ? AppColors.bg : AppColors.text,
            ),
          ),
        ),
      ),
    );
  }

  Widget _stepper(String label, int value, int step, int min, int max,
      void Function(int) onChange) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.slate,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text('$label: $value',
                style: const TextStyle(color: AppColors.text)),
          ),
          IconButton(
            onPressed:
                value - step >= min ? () => onChange(value - step) : null,
            icon: const Icon(Icons.remove_circle_outline),
          ),
          IconButton(
            onPressed:
                value + step <= max ? () => onChange(value + step) : null,
            icon: const Icon(Icons.add_circle_outline),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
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
          const Text('New habit',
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
            decoration: InputDecoration(
              hintText: 'Habit, for example: Drink water',
              hintStyle: const TextStyle(color: AppColors.muted),
              filled: true,
              fillColor: AppColors.slate,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none,
              ),
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            ),
          ),
          const SizedBox(height: 10),
          const Text('How often?',
              style: TextStyle(fontSize: 14, color: AppColors.muted)),
          const SizedBox(height: 6),
          Row(children: [
            for (var i = 0; i < 4; i++)
              Expanded(
                child: GestureDetector(
                  onTap: () => setState(() => _period = i),
                  child: Container(
                    margin: const EdgeInsets.only(right: 6),
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: _period == i ? AppColors.accent : AppColors.slate,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(Horizon.values[i].label,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          color: _period == i ? AppColors.bg : AppColors.text,
                        )),
                  ),
                ),
              ),
          ]),
          const SizedBox(height: 10),
          if (_period == 0) ...[
            const Text('Type',
                style: TextStyle(fontSize: 14, color: AppColors.muted)),
            const SizedBox(height: 6),
            Row(children: [
              _chip('Count', HabitType.count),
              _chip('Yes or no', HabitType.yesNo),
              _chip('Timed', HabitType.timed),
            ]),
            const SizedBox(height: 10),
            if (_type == HabitType.count)
              _stepper('Times a day', _count, 1, 1, 50,
                  (v) => setState(() => _count = v)),
            if (_type == HabitType.timed)
              _stepper('Minutes', _minutes, 5, 5, 240,
                  (v) => setState(() => _minutes = v)),
            if (_type == HabitType.yesNo)
              const Text('One tap a day, like calling your parents.',
                  style: TextStyle(fontSize: 14, color: AppColors.muted)),
          ] else ...[
            _stepper('Times ${Horizon.values[_period].perWord}', _times, 1, 1,
                31, (v) => setState(() => _times = v)),
            const Text('Each time you do it, tap once. Resets every period.',
                style: TextStyle(fontSize: 14, color: AppColors.muted)),
          ],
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
              child: const Text('Save habit',
                  style: TextStyle(fontWeight: FontWeight.w600)),
            ),
          ),
        ],
      ),
    );
  }
}
