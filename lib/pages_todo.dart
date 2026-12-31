import 'package:flutter/material.dart';

import 'models.dart';
import 'stores.dart';
import 'theme.dart';

// ---------------------------------------------------------------------------
// To do screen
// ---------------------------------------------------------------------------
class TodoPage extends StatefulWidget {
  const TodoPage({
    super.key,
    required this.store,
    required this.goals,
    required this.onOpenGoals,
  });

  final TaskStore store;
  final GoalStore goals;
  final VoidCallback onOpenGoals;

  @override
  State<TodoPage> createState() => _TodoPageState();
}

class _TodoPageState extends State<TodoPage> {
  bool quickOnly = false;
  int? filter; // null means All

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final active = store.active
        .where((t) => filter == null || t.horizonIndex == filter)
        .toList();
    final shown = quickOnly ? active.where((t) => t.isQuick).toList() : active;
    final checkIns = widget.goals.checkInsDue;
    final finished = store.finished;
    final skipped = store.skipped;

    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 16, 14, 90),
      children: [
        const DateHeader(),
        const SizedBox(height: 14),
        WinsCard(done: store.doneCount, total: store.total),
        const SizedBox(height: 10),
        if (checkIns.isNotEmpty) ...[
          GestureDetector(
            onTap: widget.onOpenGoals,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFF1E1A33),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFF352C5C), width: 0.5),
              ),
              child: Row(
                children: [
                  const Icon(Icons.event_repeat,
                      color: Color(0xFFAFA9EC), size: 22),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      checkIns.length == 1
                          ? 'Weekly check-in: update "${checkIns.first.title}"'
                          : 'Weekly check-in: ${checkIns.length} goals need a fresh value',
                      style: const TextStyle(
                          fontSize: 14, color: Color(0xFFAFA9EC)),
                    ),
                  ),
                  const Icon(Icons.chevron_right, color: Color(0xFFAFA9EC)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
        ],
        HorizonChips(
            selected: filter, onChanged: (v) => setState(() => filter = v)),
        const SizedBox(height: 10),
        if (store.showWelcomeBack && !quickOnly) ...[
          WelcomeBackCard(
            days: store.daysSinceLastWin,
            quick: store.quick,
            onShowQuick: () => setState(() => quickOnly = true),
            onFresh: () {
              store.startFresh();
              showPraise(context, 'Fresh start. Old tasks are kept as skipped.');
            },
          ),
          const SizedBox(height: 10),
        ],
        if (quickOnly) ...[
          Row(
            children: [
              const Expanded(
                child: Text('Showing quick ones (up to 10 min)',
                    style: TextStyle(fontSize: 14, color: AppColors.muted)),
              ),
              GestureDetector(
                onTap: () => setState(() => quickOnly = false),
                child: const Text('Show all',
                    style: TextStyle(fontSize: 14, color: AppColors.accent)),
              ),
            ],
          ),
          const SizedBox(height: 8),
        ],
        if (store.tasks.isEmpty)
          const EmptyCard()
        else ...[
          if (quickOnly && shown.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Text('No quick tasks right now. Nice and clear.',
                  style: TextStyle(color: AppColors.muted)),
            ),
          for (final t in shown)
            TaskCard(
              key: ValueKey(t.id),
              task: t,
              store: store,
            ),
          if (!quickOnly && finished.isNotEmpty) ...[
            const _SectionLabel('DONE'),
            for (final t in finished)
              TaskCard(key: ValueKey(t.id), task: t, store: store),
          ],
          if (!quickOnly && skipped.isNotEmpty) ...[
            const _SectionLabel('SKIPPED (KEPT IN YOUR LOG)'),
            for (final t in skipped)
              TaskCard(key: ValueKey(t.id), task: t, store: store),
          ],
        ],
      ],
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 10, 0, 6),
      child: Text(text,
          style: const TextStyle(
              fontSize: 13, letterSpacing: 0.6, color: AppColors.muted)),
    );
  }
}

// ---------------------------------------------------------------------------
// Centered date header with how far through the week and month we are
// ---------------------------------------------------------------------------
class DateHeader extends StatelessWidget {
  const DateHeader({super.key});

  Widget _bar(String label, double fraction) {
    final pct = (fraction * 100).round();
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label,
                style: const TextStyle(
                    fontSize: 13, letterSpacing: 0.5, color: AppColors.muted)),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: LinearProgressIndicator(
                value: fraction,
                minHeight: 6,
                backgroundColor: AppColors.slate,
                valueColor: const AlwaysStoppedAnimation(AppColors.accent),
              ),
            ),
            const SizedBox(height: 4),
            Text('$pct% done',
                style: const TextStyle(fontSize: 13, color: AppColors.text)),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final daysInMonth = DateTime(now.year, now.month + 1, 0).day;
    final weekFraction = now.weekday / 7;
    final monthFraction = now.day / daysInMonth;

    return Column(
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: const Color.fromRGBO(255, 255, 255, 0.08),
            borderRadius: BorderRadius.circular(14),
          ),
          child: const Icon(Icons.check_circle,
              color: AppColors.accent, size: 24),
        ),
        const SizedBox(height: 8),
        Text(weekdays[now.weekday - 1],
            style: const TextStyle(fontSize: 15, color: AppColors.muted)),
        const SizedBox(height: 2),
        Text('${now.day} ${monthsFull[now.month - 1]}',
            style: const TextStyle(
                fontSize: 30,
                fontWeight: FontWeight.w500,
                color: AppColors.text)),
        const SizedBox(height: 2),
        Text(
          'Day ${now.weekday} of 7 · Day ${now.day} of $daysInMonth',
          style: const TextStyle(fontSize: 13, color: AppColors.muted),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            _bar('THIS WEEK', weekFraction),
            const SizedBox(width: 8),
            _bar('THIS MONTH', monthFraction),
          ],
        ),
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
              style: TextStyle(fontSize: 14, color: AppColors.white)),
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
              style: TextStyle(fontSize: 14, color: AppColors.white)),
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

// ---------------------------------------------------------------------------
// Gentle "welcome back" card
// ---------------------------------------------------------------------------
class WelcomeBackCard extends StatelessWidget {
  const WelcomeBackCard({
    super.key,
    required this.days,
    required this.quick,
    required this.onShowQuick,
    required this.onFresh,
  });

  final int days;
  final List<Task> quick;
  final VoidCallback onShowQuick;
  final VoidCallback onFresh;

  Widget _button(String text, VoidCallback onTap, {bool primary = false}) =>
      Expanded(
        child: GestureDetector(
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 10),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: primary ? AppColors.accent : AppColors.slate,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              text,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: primary ? AppColors.bg : AppColors.text,
              ),
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final sinceText = days <= 0
        ? "Some tasks have been waiting."
        : "It's been $days days since your last win.";
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFF2A2F3A), width: 0.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Welcome back.',
              style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                  color: AppColors.text)),
          const SizedBox(height: 2),
          Text(sinceText,
              style: const TextStyle(fontSize: 14, color: AppColors.muted)),
          if (quick.isNotEmpty) ...[
            const SizedBox(height: 8),
            const Text('Some of these take 5 to 10 minutes. A quick way back in:',
                style: TextStyle(fontSize: 14, color: AppColors.muted)),
            const SizedBox(height: 8),
            for (final t in quick)
              Container(
                width: double.infinity,
                margin: const EdgeInsets.only(bottom: 6),
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: BoxDecoration(
                  color: AppColors.slate,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text('💡 ${t.title} · ${t.minutes} min',
                    style: const TextStyle(
                        fontSize: 14, color: AppColors.text)),
              ),
          ],
          const SizedBox(height: 8),
          Row(
            children: [
              if (quick.isNotEmpty) ...[
                _button('Show quick ones', onShowQuick, primary: true),
                const SizedBox(width: 6),
              ],
              _button('Start fresh', onFresh),
            ],
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Task card with Done / Move, and the Move menu as one continuous card
// ---------------------------------------------------------------------------
class TaskCard extends StatefulWidget {
  const TaskCard({super.key, required this.task, required this.store});

  final Task task;
  final TaskStore store;

  @override
  State<TaskCard> createState() => _TaskCardState();
}

class _TaskCardState extends State<TaskCard> {
  bool _open = false;

  Task get t => widget.task;
  TaskStore get store => widget.store;

  String _label() {
    if (t.done) return 'DONE';
    if (t.skipped) return 'SKIPPED';
    final moved = t.movedDays;
    if (moved > 0) {
      final eff = fmtDate(t.effectiveDue!).toUpperCase();
      if (moved == 1) return 'MOVED · $eff';
      if (moved >= 7) return 'OVERDUE FOR A WEEK+ · $eff';
      return 'SLIPPED $moved DAYS · $eff';
    }
    return '${t.horizon.label.toUpperCase()} · TASK';
  }

  String? _timeChip() {
    if (t.minutes <= 0) return null;
    return t.isQuick ? 'Quick · ${t.minutes} min' : '${t.minutes} min';
  }

  String? _dueLine() {
    final d = t.due;
    if (d == null) return null;
    return 'Due ${fmtDate(d)} · ${fmtTime(d)} · nags every ${t.nagMinutes} min';
  }

  DateTime _tomorrow() {
    final now = DateTime.now();
    final d = now.add(const Duration(days: 1));
    final due = t.due;
    return DateTime(d.year, d.month, d.day, due?.hour ?? 9, due?.minute ?? 0);
  }

  DateTime _weekend() {
    final now = DateTime.now();
    int add;
    if (now.weekday < 6) {
      add = 6 - now.weekday; // up to Saturday
    } else if (now.weekday == 6) {
      add = 1; // Saturday -> Sunday
    } else {
      add = 6; // Sunday -> next Saturday
    }
    final d = now.add(Duration(days: add));
    final due = t.due;
    return DateTime(d.year, d.month, d.day, due?.hour ?? 9, due?.minute ?? 0);
  }

  Future<void> _confirmDrop() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('Drop this task?',
            style: TextStyle(color: AppColors.text, fontSize: 16)),
        content: const Text('It stays in your log as skipped.',
            style: TextStyle(color: AppColors.muted)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Keep it'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Drop',
                style: TextStyle(color: Color(0xFFF08A8A))),
          ),
        ],
      ),
    );
    if (ok == true) store.drop(t);
  }

  Widget _action(String text, VoidCallback onTap, {bool dark = true}) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 9),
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

  Widget _menuRow(String text, String sub, VoidCallback onTap,
      {Color color = AppColors.text}) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        child: Row(
          children: [
            Text(text, style: TextStyle(fontSize: 15, color: color)),
            const SizedBox(width: 6),
            Text(sub,
                style: const TextStyle(fontSize: 13, color: AppColors.muted)),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final moved = t.movedDays > 0;
    final Color cardColor;
    if (t.done || t.skipped) {
      cardColor = AppColors.taskGreen;
    } else if (moved) {
      cardColor = AppColors.overdue(t.movedDays);
    } else {
      cardColor = AppColors.taskGreen;
    }
    final dueLine = _dueLine();
    final chip = _timeChip();
    final muted = t.done || t.skipped;

    final tomorrow = _tomorrow();
    final weekend = _weekend();

    final card = ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            color: cardColor,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        _label(),
                        style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                            color: AppColors.white),
                      ),
                    ),
                    if (chip != null)
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: AppColors.shade,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(chip,
                            style: const TextStyle(
                                fontSize: 13, color: AppColors.white)),
                      ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  t.title,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                    color: AppColors.white,
                    decoration: muted ? TextDecoration.lineThrough : null,
                  ),
                ),
                if (dueLine != null) ...[
                  const SizedBox(height: 4),
                  Text(dueLine,
                      style: const TextStyle(
                          fontSize: 13, color: AppColors.white)),
                ],
                if (t.note.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(t.note,
                      style: const TextStyle(
                          fontSize: 14, color: AppColors.white)),
                ],
                const SizedBox(height: 10),
                if (t.done)
                  Row(children: [
                    _action('Undo', () => store.undo(t), dark: false),
                  ])
                else if (t.skipped)
                  Row(children: [
                    _action('Restore', () => store.restore(t), dark: false),
                  ])
                else
                  Row(
                    children: [
                      _action('Done', () {
                        showPraise(context, store.complete(t));
                      }),
                      const SizedBox(width: 6),
                      _action(_open ? 'Move ▴' : 'Move ▾',
                          () => setState(() => _open = !_open),
                          dark: false),
                    ],
                  ),
              ],
            ),
          ),
          if (_open && t.isOpen)
            Container(
              width: double.infinity,
              color: AppColors.slate,
              padding: const EdgeInsets.fromLTRB(8, 4, 8, 6),
              child: Column(
                children: [
                  _menuRow('📅 Tomorrow', '· ${fmtDate(tomorrow)}', () {
                    setState(() => _open = false);
                    store.move(t, tomorrow);
                  }),
                  _menuRow('🛋️ Weekend', '· ${fmtDate(weekend)}', () {
                    setState(() => _open = false);
                    store.move(t, weekend);
                  }),
                  _menuRow('🗑️ Drop', '· asks first', () {
                    setState(() => _open = false);
                    _confirmDrop();
                  }, color: const Color(0xFFF08A8A)),
                ],
              ),
            ),
        ],
      ),
    );

    return Dismissible(
      key: ValueKey('dismiss-${t.id}'),
      direction: DismissDirection.endToStart,
      onDismissed: (_) => store.remove(t),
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
        onLongPress: () => confirmDelete(context, t.title, () => store.remove(t)),
        child: Opacity(
          opacity: muted ? 0.55 : 1,
          child: Container(
            margin: const EdgeInsets.only(bottom: 8),
            child: card,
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

  final void Function(String title, String note, DateTime? due, int nag,
      int minutes, int horizon) onSave;

  @override
  State<AddTaskSheet> createState() => _AddTaskSheetState();
}

class _AddTaskSheetState extends State<AddTaskSheet> {
  final _title = TextEditingController();
  final _note = TextEditingController();
  DateTime? _due;
  int _nag = 30;
  int _minutes = 0;
  int _horizon = 0;

  @override
  void dispose() {
    _title.dispose();
    _note.dispose();
    super.dispose();
  }

  void _save() {
    final title = _title.text.trim();
    if (title.isEmpty) return;
    widget.onSave(title, _note.text.trim(), _due, _nag, _minutes, _horizon);
  }

  Future<void> _pickDue() async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: _due ?? now,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: now.add(const Duration(days: 365 * 3)),
    );
    if (d == null || !mounted) return;
    final t = await showTimePicker(
      context: context,
      initialTime:
          TimeOfDay.fromDateTime(_due ?? now.add(const Duration(hours: 1))),
    );
    if (t == null || !mounted) return;
    setState(() => _due = DateTime(d.year, d.month, d.day, t.hour, t.minute));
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

  Widget _chip(String text, bool selected, VoidCallback onTap) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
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

  @override
  Widget build(BuildContext context) {
    final due = _due;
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
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _note,
            textCapitalization: TextCapitalization.sentences,
            style: const TextStyle(color: AppColors.text),
            decoration: _field('Note (optional)'),
          ),
          const SizedBox(height: 10),
          const Text('How far ahead is it?',
              style: TextStyle(fontSize: 14, color: AppColors.muted)),
          const SizedBox(height: 6),
          Row(children: [
            for (var i = 0; i < 4; i++)
              _chip(Horizon.values[i].label, _horizon == i,
                  () => setState(() => _horizon = i)),
          ]),
          const SizedBox(height: 10),
          const Text('How long will it take?',
              style: TextStyle(fontSize: 14, color: AppColors.muted)),
          const SizedBox(height: 6),
          Row(children: [
            _chip('5-10 min', _minutes == 10,
                () => setState(() => _minutes = _minutes == 10 ? 0 : 10)),
            _chip('30 min', _minutes == 30,
                () => setState(() => _minutes = _minutes == 30 ? 0 : 30)),
            _chip('1 hr+', _minutes == 60,
                () => setState(() => _minutes = _minutes == 60 ? 0 : 60)),
          ]),
          const SizedBox(height: 10),
          GestureDetector(
            onTap: _pickDue,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.slate,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      due == null
                          ? '⏰ Set a deadline (optional)'
                          : '⏰ ${fmtDate(due)} · ${fmtTime(due)}',
                      style: TextStyle(
                        color: due == null ? AppColors.muted : AppColors.text,
                      ),
                    ),
                  ),
                  if (due != null)
                    GestureDetector(
                      onTap: () => setState(() => _due = null),
                      child: const Text('Clear',
                          style:
                              TextStyle(fontSize: 14, color: AppColors.muted)),
                    ),
                ],
              ),
            ),
          ),
          if (due != null) ...[
            const SizedBox(height: 10),
            const Text('Nag me every',
                style: TextStyle(fontSize: 14, color: AppColors.muted)),
            const SizedBox(height: 6),
            Row(children: [
              _chip('15 min', _nag == 15, () => setState(() => _nag = 15)),
              _chip('30 min', _nag == 30, () => setState(() => _nag = 30)),
              _chip('60 min', _nag == 60, () => setState(() => _nag = 60)),
            ]),
            const SizedBox(height: 4),
            const Text(
              'Reminders start at the deadline and repeat until you tap Done.',
              style: TextStyle(fontSize: 13, color: AppColors.muted),
            ),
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
              child: const Text('Save task',
                  style: TextStyle(fontWeight: FontWeight.w600)),
            ),
          ),
        ],
      ),
    );
  }
}
