import 'package:flutter/material.dart';

import 'models.dart';
import 'stores.dart';
import 'theme.dart';

class GoalPage extends StatelessWidget {
  const GoalPage({super.key, required this.store});

  final GoalStore store;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final total = store.goals.length;
    final finished = store.goals.where((g) => g.complete).length;

    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 16, 14, 90),
      children: [
        Center(
          child: Column(
            children: [
              Text(weekdays[now.weekday - 1],
                  style:
                      const TextStyle(fontSize: 14, color: AppColors.muted)),
              const Text('Goals',
                  style: TextStyle(
                      fontSize: 30,
                      fontWeight: FontWeight.w500,
                      color: AppColors.text)),
              const SizedBox(height: 2),
              Text(
                total == 0
                    ? 'Big things, one step at a time'
                    : '$finished of $total complete',
                style: const TextStyle(fontSize: 13, color: AppColors.muted),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        if (store.goals.isEmpty)
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: AppColors.slate,
              borderRadius: BorderRadius.circular(18),
            ),
            child: const Text(
              'No goals yet. Tap the + button to add one, like finishing a course in two months.',
              style: TextStyle(color: AppColors.muted),
            ),
          )
        else
          for (final g in store.goals)
            Dismissible(
              key: ValueKey('goal-${g.id}'),
              direction: DismissDirection.endToStart,
              onDismissed: (_) => store.remove(g),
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
              child: GoalCard(goal: g, store: store),
            ),
      ],
    );
  }
}

class GoalCard extends StatelessWidget {
  const GoalCard({super.key, required this.goal, required this.store});

  final Goal goal;
  final GoalStore store;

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
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: AppColors.text)),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final g = goal;
    final fraction = g.total == 0 ? 0.0 : (g.done / g.total).clamp(0.0, 1.0);
    final badges = g.coursesDone;

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.amber,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'GOAL · ENDS ${fmtDate(g.end).toUpperCase()} · ${g.paceText.toUpperCase()}',
            style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: AppColors.cream),
          ),
          const SizedBox(height: 4),
          Text(g.title,
              style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                  color: AppColors.cream)),
          const SizedBox(height: 2),
          Text('${g.done} of ${g.total}',
              style: const TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w500,
                  color: AppColors.cream)),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: fraction,
              minHeight: 9,
              backgroundColor: const Color.fromRGBO(15, 17, 21, 0.3),
              valueColor: const AlwaysStoppedAnimation(AppColors.cream),
            ),
          ),
          const SizedBox(height: 8),
          Text(g.nextLabel,
              style: const TextStyle(fontSize: 13, color: AppColors.cream)),
          const SizedBox(height: 2),
          Text(
            g.complete
                ? 'Finished. Well done.'
                : 'About ${g.perWeek} a week keeps you on track',
            style: const TextStyle(fontSize: 12, color: AppColors.cream),
          ),
          if (badges > 0) ...[
            const SizedBox(height: 6),
            Text(
              '${List.filled(badges, '🏅').join(' ')}  $badges of ${g.groups} courses',
              style: const TextStyle(fontSize: 13, color: AppColors.cream),
            ),
          ],
          const SizedBox(height: 10),
          Row(
            children: [
              _pill(g.complete ? 'Complete' : '+1 ${g.unit}', () {
                if (g.complete) return;
                showPraise(context, store.addStep(g));
              }),
              const SizedBox(width: 6),
              _pill('Undo', () => store.undoStep(g), dark: false),
            ],
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Add goal sheet
// ---------------------------------------------------------------------------
class AddGoalSheet extends StatefulWidget {
  const AddGoalSheet({super.key, required this.onSave});

  final void Function(String title, int groups, int perGroup, DateTime end)
      onSave;

  @override
  State<AddGoalSheet> createState() => _AddGoalSheetState();
}

class _AddGoalSheetState extends State<AddGoalSheet> {
  final _title = TextEditingController();
  int _groups = 4;
  int _perGroup = 6;
  DateTime _end = DateTime.now().add(const Duration(days: 60));

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  Future<void> _pickEnd() async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: _end,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: now.add(const Duration(days: 365 * 3)),
    );
    if (d == null || !mounted) return;
    setState(() => _end = DateTime(d.year, d.month, d.day, 23, 59));
  }

  void _save() {
    final title = _title.text.trim();
    if (title.isEmpty) return;
    widget.onSave(title, _groups, _perGroup, _end);
  }

  Widget _stepper(String label, int value, int min, int max,
      void Function(int) onChange) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.slate,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text('$label: $value',
                style: const TextStyle(color: AppColors.text, fontSize: 14)),
          ),
          IconButton(
            onPressed: value > min ? () => onChange(value - 1) : null,
            icon: const Icon(Icons.remove_circle_outline),
          ),
          IconButton(
            onPressed: value < max ? () => onChange(value + 1) : null,
            icon: const Icon(Icons.add_circle_outline),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final total = _groups * _perGroup;
    final days = _end.difference(DateTime.now()).inDays;
    final weeks = days <= 7 ? 1.0 : days / 7;
    final perWeek = (total / weeks).ceil();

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
          const Text('New goal',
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
              hintText: 'Goal, for example: Finish specialization',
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
          _stepper('Courses (1 if just steps)', _groups, 1, 20,
              (v) => setState(() => _groups = v)),
          _stepper('Modules or steps in each', _perGroup, 1, 100,
              (v) => setState(() => _perGroup = v)),
          GestureDetector(
            onTap: _pickEnd,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.slate,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text('📅 Finish by ${fmtDate(_end)}',
                  style:
                      const TextStyle(color: AppColors.text, fontSize: 14)),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '$total in total · about $perWeek a week',
            style: const TextStyle(fontSize: 13, color: AppColors.muted),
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
              child: const Text('Save goal',
                  style: TextStyle(fontWeight: FontWeight.w600)),
            ),
          ),
        ],
      ),
    );
  }
}
