import 'package:flutter/material.dart';

import 'models.dart';
import 'stores.dart';
import 'theme.dart';

class GoalPage extends StatefulWidget {
  const GoalPage({super.key, required this.store});

  final GoalStore store;

  @override
  State<GoalPage> createState() => _GoalPageState();
}

class _GoalPageState extends State<GoalPage> {
  int? filter; // null means All

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final all = store.active;
    final open = all.where((g) => !g.complete).toList();
    final completedList = all.where((g) => g.complete).toList();
    final shown = (filter == null
            ? open
            : open.where((g) => g.horizonIndex == filter).toList());
    final finished = all.where((g) => g.complete).length;
    final due = store.checkInsDue;
    final archived = store.archivedGoals;

    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 16, 14, 90),
      children: [
        PageHeader(
          icon: Icons.flag,
          title: 'Goals',
          subtitle: all.isEmpty
              ? 'Big things, one step at a time'
              : '$finished of ${all.length} complete',
          color: const Color(0xFFF0A33B),
        ),
        const SizedBox(height: 12),
        HorizonChips(selected: filter, onChanged: (v) => setState(() => filter = v)),
        const SizedBox(height: 12),
        if (due.isNotEmpty) ...[
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFF1E1A33),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFF352C5C), width: 0.5),
            ),
            child: Text(
              due.length == 1
                  ? 'Weekly check-in: 1 goal needs a fresh value.'
                  : 'Weekly check-in: ${due.length} goals need a fresh value.',
              style: const TextStyle(fontSize: 14, color: Color(0xFFAFA9EC)),
            ),
          ),
          const SizedBox(height: 10),
        ],
        if (shown.isEmpty)
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: AppColors.slate,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Text(
              all.isEmpty
                  ? 'No goals yet. Tap the + button to add one. A goal can be anything: an exam, a checklist, a number you want to grow.'
                  : 'No goals under this filter.',
              style: const TextStyle(color: AppColors.muted, fontSize: 14),
            ),
          )
        else
          for (final g in shown)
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
              child: GestureDetector(
                onLongPress: () =>
                    confirmDelete(context, g.title, () => store.remove(g)),
                child: GoalCard(goal: g, store: store),
              ),
            ),
        if (completedList.isNotEmpty) ...[
          const Padding(
            padding: EdgeInsets.fromLTRB(2, 12, 0, 6),
            child: Text('COMPLETED',
                style: TextStyle(
                    fontSize: 12, letterSpacing: 0.6, color: AppColors.muted)),
          ),
          for (final g in completedList)
            GestureDetector(
              onLongPress: () =>
                  confirmDelete(context, g.title, () => store.remove(g)),
              child: Container(
                margin: const EdgeInsets.only(bottom: 6),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.taskGreen,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.check_circle, color: AppColors.white, size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(g.title,
                          style: const TextStyle(
                              fontSize: 15, color: AppColors.white)),
                    ),
                    GestureDetector(
                      onTap: () => store.undoStep(g),
                      child: const Text('Undo',
                          style: TextStyle(fontSize: 14, color: AppColors.white)),
                    ),
                  ],
                ),
              ),
            ),
        ],
        if (archived.isNotEmpty) ...[
          const Padding(
            padding: EdgeInsets.fromLTRB(2, 12, 0, 6),
            child: Text('ARCHIVED (KEPT IN YOUR LOG)',
                style: TextStyle(
                    fontSize: 12, letterSpacing: 0.6, color: AppColors.muted)),
          ),
          for (final g in archived)
            Container(
              margin: const EdgeInsets.only(bottom: 6),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.slate,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(g.title,
                        style: const TextStyle(
                            fontSize: 14, color: AppColors.muted)),
                  ),
                  GestureDetector(
                    onTap: () => store.restore(g),
                    child: const Text('Restore',
                        style:
                            TextStyle(fontSize: 14, color: AppColors.accent)),
                  ),
                ],
              ),
            ),
        ],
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
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: AppColors.text)),
        ),
      ),
    );
  }

  Future<void> _updateValue(BuildContext context) async {
    final g = goal;
    final ctrl = TextEditingController(text: g.valueText.split(' ').first);
    final value = await showDialog<double>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('Update value',
            style: TextStyle(color: AppColors.text, fontSize: 16)),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          keyboardType:
              const TextInputType.numberWithOptions(decimal: true, signed: true),
          style: const TextStyle(color: AppColors.text),
          decoration: InputDecoration(
            hintText: 'New value${g.numUnit.isEmpty ? '' : ' (${g.numUnit})'}',
            hintStyle: const TextStyle(color: AppColors.muted),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () =>
                Navigator.of(ctx).pop(double.tryParse(ctrl.text.trim())),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (value == null || !context.mounted) return;
    showPraise(context, store.updateNumber(g, value));
  }

  Future<void> _logTime(BuildContext context) async {
    final minutes = await showModalBottomSheet<int>(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('How long did you work on it?',
                style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                    color: AppColors.text)),
            const SizedBox(height: 12),
            Row(
              children: [
                for (final m in const [15, 25, 45, 60])
                  Expanded(
                    child: GestureDetector(
                      onTap: () => Navigator.of(ctx).pop(m),
                      child: Container(
                        margin: const EdgeInsets.only(right: 6),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: AppColors.slate,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text('$m min',
                            style: const TextStyle(
                                fontSize: 14, color: AppColors.text)),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
    if (minutes == null || !context.mounted) return;
    store.logStudy(goal, minutes);
    showPraise(context, 'Logged $minutes min. Time well spent.');
  }

  @override
  Widget build(BuildContext context) {
    final g = goal;
    final overdue = g.overdueDays;
    final Color bg = overdue > 0
        ? AppColors.overdue(overdue)
        : g.isNumber
            ? AppColors.purple
            : AppColors.amber;
    final Color fg = (overdue > 0 || g.isNumber) ? AppColors.white : AppColors.cream;

    final label = StringBuffer(g.horizon.label.toUpperCase());
    if (overdue > 0) {
      label.write(' · OVERDUE ${overdue == 1 ? '1 DAY' : '$overdue DAYS'}');
    } else if (g.end != null) {
      label.write(' · ENDS ${fmtDate(g.end!).toUpperCase()}');
    }
    label.write(' · ${g.paceText.toUpperCase()}');

    final segments = !g.isNumber && g.total > 0 && g.total <= 30;
    final need = g.needText;
    final warn = g.warningText;
    final study = g.studyText;

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label.toString(),
              style: TextStyle(
                  fontSize: 12, fontWeight: FontWeight.w500, color: fg)),
          const SizedBox(height: 4),
          Text(g.title,
              style: TextStyle(
                  fontSize: 17, fontWeight: FontWeight.w500, color: fg)),
          const SizedBox(height: 2),
          Text(
            g.isNumber ? g.valueText : '${g.done} of ${g.total}',
            style: TextStyle(
                fontSize: 26, fontWeight: FontWeight.w500, color: fg),
          ),
          const SizedBox(height: 8),
          if (segments)
            Row(
              children: [
                for (var i = 0; i < g.total; i++)
                  Expanded(
                    child: Container(
                      height: 9,
                      margin: EdgeInsets.only(right: i == g.total - 1 ? 0 : 2),
                      decoration: BoxDecoration(
                        color: i < g.done
                            ? shadeGreen(i, g.total)
                            : const Color.fromRGBO(15, 17, 21, 0.3),
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  ),
              ],
            )
          else
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: g.fraction,
                minHeight: 9,
                backgroundColor: const Color.fromRGBO(15, 17, 21, 0.3),
                valueColor: AlwaysStoppedAnimation(fg),
              ),
            ),
          const SizedBox(height: 8),
          Text(g.nextLabel, style: TextStyle(fontSize: 14, color: fg)),
          if (need.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(need, style: TextStyle(fontSize: 13, color: fg)),
          ],
          if (warn.isNotEmpty) ...[
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppColors.shade,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(warn, style: TextStyle(fontSize: 13, color: fg)),
            ),
          ],
          if (g.isNumber && g.checkInDue) ...[
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppColors.shade,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text('Weekly check-in: tap Update value.',
                  style: TextStyle(fontSize: 13, color: fg)),
            ),
          ],
          if (!g.isNumber && g.groups.length > 1) ...[
            const SizedBox(height: 8),
            for (var i = 0; i < g.groups.length; i++)
              GestureDetector(
                onTap: g.groups[i].complete
                    ? null
                    : () => showPraise(context, store.addStep(g, groupIndex: i)),
                child: Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(bottom: 5),
                  padding: const EdgeInsets.symmetric(
                      horizontal: 10, vertical: 9),
                  decoration: BoxDecoration(
                    color: const Color.fromRGBO(15, 17, 21, 0.2),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${g.groups[i].title} · ${g.groups[i].done} of ${g.groups[i].total}${g.groups[i].complete ? ' 🏅' : ''}',
                          style: TextStyle(fontSize: 14, color: fg),
                        ),
                      ),
                      if (!g.groups[i].complete)
                        Icon(Icons.add_circle_outline, size: 20, color: fg),
                    ],
                  ),
                ),
              ),
          ],
          if (g.milestones > 0) ...[
            const SizedBox(height: 4),
            Text(
              [
                for (var m = 1; m <= g.milestones && m <= 4; m++)
                  m == 4 ? '🏆 Done' : '🏅 ${m * 25}%'
              ].join('   '),
              style: TextStyle(fontSize: 14, color: fg),
            ),
          ],
          if (study.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text('⏱ $study', style: TextStyle(fontSize: 13, color: fg)),
          ],
          const SizedBox(height: 10),
          Row(
            children: [
              if (g.isNumber)
                _pill('Update value', () => _updateValue(context))
              else
                _pill(g.complete ? 'Complete' : '+1 step', () {
                  if (g.complete) return;
                  showPraise(context, store.addStep(g));
                }),
              const SizedBox(width: 6),
              if (!g.isNumber) ...[
                _pill('Undo', () => store.undoStep(g), dark: false),
                const SizedBox(width: 6),
              ],
              _pill('⏱ Time', () => _logTime(context), dark: false),
            ],
          ),
          if (overdue > 0) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                _pill('Extend 30 days', () => store.extend(g, 30), dark: false),
                const SizedBox(width: 6),
                _pill('Archive', () => store.archive(g), dark: false),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Add goal sheet
// ---------------------------------------------------------------------------
class _PartEdit {
  _PartEdit(String title, this.total)
      : title = TextEditingController(text: title);

  final TextEditingController title;
  int total;
}

class AddGoalSheet extends StatefulWidget {
  const AddGoalSheet({
    super.key,
    required this.templates,
    required this.onSave,
  });

  final List<GoalTemplate> templates;
  final void Function(Goal goal, bool saveAsTemplate) onSave;

  @override
  State<AddGoalSheet> createState() => _AddGoalSheetState();
}

class _AddGoalSheetState extends State<AddGoalSheet> {
  final _title = TextEditingController();
  final _start = TextEditingController();
  final _target = TextEditingController();
  final _unit = TextEditingController();
  final List<_PartEdit> _parts = [_PartEdit('Steps', 5)];
  int _horizon = 2;
  GoalMode _mode = GoalMode.steps;
  DateTime? _end;
  bool _saveTemplate = false;

  @override
  void dispose() {
    _title.dispose();
    _start.dispose();
    _target.dispose();
    _unit.dispose();
    for (final p in _parts) {
      p.title.dispose();
    }
    super.dispose();
  }

  void _applyTemplate(GoalTemplate t) {
    for (final p in _parts) {
      p.title.dispose();
    }
    setState(() {
      _parts
        ..clear()
        ..addAll(t.parts.map((g) => _PartEdit(g.title, g.total)));
    });
  }

  Future<void> _pickEnd() async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: _end ?? now.add(const Duration(days: 30)),
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: now.add(const Duration(days: 365 * 3)),
    );
    if (d == null || !mounted) return;
    setState(() => _end = DateTime(d.year, d.month, d.day, 23, 59));
  }

  void _save() {
    final title = _title.text.trim();
    if (title.isEmpty) return;
    final id = DateTime.now().microsecondsSinceEpoch.toString();

    if (_mode == GoalMode.number) {
      final start = double.tryParse(_start.text.trim()) ?? 0;
      final target = double.tryParse(_target.text.trim());
      if (target == null) return;
      widget.onSave(
        Goal(
          id: id,
          title: title,
          horizonIndex: _horizon,
          mode: GoalMode.number,
          numStart: start,
          numCurrent: start,
          numTarget: target,
          numUnit: _unit.text.trim(),
          numUpdated: DateTime.now(),
          end: _end,
        ),
        false,
      );
      return;
    }

    final groups = <GoalGroup>[];
    for (var i = 0; i < _parts.length; i++) {
      var name = _parts[i].title.text.trim();
      if (name.isEmpty) name = _parts.length == 1 ? 'Steps' : 'Part ${i + 1}';
      groups.add(GoalGroup(title: name, total: _parts[i].total));
    }
    widget.onSave(
      Goal(
        id: id,
        title: title,
        horizonIndex: _horizon,
        groups: groups,
        end: _end,
      ),
      _saveTemplate,
    );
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

  Widget _chip(String text, bool on, VoidCallback tap) {
    return Expanded(
      child: GestureDetector(
        onTap: tap,
        child: Container(
          margin: const EdgeInsets.only(right: 6),
          padding: const EdgeInsets.symmetric(vertical: 10),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: on ? AppColors.accent : AppColors.slate,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(text,
              style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: on ? AppColors.bg : AppColors.text)),
        ),
      ),
    );
  }

  Widget _label(String text) => Padding(
        padding: const EdgeInsets.only(top: 12, bottom: 6),
        child: Text(text,
            style: const TextStyle(fontSize: 13, color: AppColors.muted)),
      );

  Widget _partRow(int i) {
    final p = _parts[i];
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.fromLTRB(10, 4, 4, 4),
      decoration: BoxDecoration(
        color: AppColors.slate,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: p.title,
              style: const TextStyle(color: AppColors.text, fontSize: 14),
              decoration: InputDecoration(
                hintText: _parts.length == 1 ? 'Steps' : 'Part ${i + 1} name',
                hintStyle: const TextStyle(color: AppColors.muted),
                border: InputBorder.none,
                isDense: true,
              ),
            ),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            onPressed:
                p.total > 1 ? () => setState(() => p.total -= 1) : null,
            icon: const Icon(Icons.remove_circle_outline, size: 22),
          ),
          Text('${p.total}',
              style: const TextStyle(color: AppColors.text, fontSize: 15)),
          IconButton(
            visualDensity: VisualDensity.compact,
            onPressed:
                p.total < 200 ? () => setState(() => p.total += 1) : null,
            icon: const Icon(Icons.add_circle_outline, size: 22),
          ),
          if (_parts.length > 1)
            IconButton(
              visualDensity: VisualDensity.compact,
              onPressed: () => setState(() {
                _parts.removeAt(i).title.dispose();
              }),
              icon: const Icon(Icons.close, size: 20, color: AppColors.muted),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final total = _parts.fold<int>(0, (a, p) => a + p.total);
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
                  fontSize: 17,
                  fontWeight: FontWeight.w500,
                  color: AppColors.text)),
          const SizedBox(height: 10),
          TextField(
            controller: _title,
            autofocus: true,
            textCapitalization: TextCapitalization.sentences,
            style: const TextStyle(color: AppColors.text),
            decoration: _field('Goal, for example: Pass the NISM exam'),
          ),
          _label('How far ahead is it?'),
          Row(children: [
            for (var i = 0; i < 4; i++)
              _chip(Horizon.values[i].label, _horizon == i,
                  () => setState(() => _horizon = i)),
          ]),
          _label('How will you track it?'),
          Row(children: [
            _chip('Steps', _mode == GoalMode.steps,
                () => setState(() => _mode = GoalMode.steps)),
            _chip('A number', _mode == GoalMode.number,
                () => setState(() => _mode = GoalMode.number)),
          ]),
          if (_mode == GoalMode.steps) ...[
            _label('Start from a template (optional)'),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final t in widget.templates)
                  GestureDetector(
                    onTap: () => _applyTemplate(t),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: AppColors.slate,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Text(t.builtIn ? t.name : '⭐ ${t.name}',
                          style: const TextStyle(
                              fontSize: 13, color: AppColors.text)),
                    ),
                  ),
              ],
            ),
            _label('Parts and how many steps each has'),
            for (var i = 0; i < _parts.length; i++) _partRow(i),
            GestureDetector(
              onTap: () => setState(() => _parts.add(_PartEdit('', 1))),
              child: const Padding(
                padding: EdgeInsets.symmetric(vertical: 6),
                child: Text('+ Add a part',
                    style: TextStyle(fontSize: 14, color: AppColors.accent)),
              ),
            ),
            Text('$total steps in total',
                style: const TextStyle(fontSize: 13, color: AppColors.muted)),
          ] else ...[
            _label('Where it is now'),
            TextField(
              controller: _start,
              keyboardType: const TextInputType.numberWithOptions(
                  decimal: true, signed: true),
              style: const TextStyle(color: AppColors.text),
              decoration: _field('For example: 0'),
            ),
            _label('Where you want it to get'),
            TextField(
              controller: _target,
              keyboardType: const TextInputType.numberWithOptions(
                  decimal: true, signed: true),
              style: const TextStyle(color: AppColors.text),
              decoration: _field('For example: 20'),
            ),
            _label('Unit (optional)'),
            TextField(
              controller: _unit,
              style: const TextStyle(color: AppColors.text),
              decoration: _field('For example: % or ₹'),
            ),
            const Padding(
              padding: EdgeInsets.only(top: 6),
              child: Text('The app asks for a fresh value once a week.',
                  style: TextStyle(fontSize: 13, color: AppColors.muted)),
            ),
          ],
          _label('Finish by (optional)'),
          GestureDetector(
            onTap: _pickEnd,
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
                      _end == null ? '📅 No deadline' : '📅 ${fmtDate(_end!)}',
                      style: TextStyle(
                          fontSize: 14,
                          color:
                              _end == null ? AppColors.muted : AppColors.text),
                    ),
                  ),
                  if (_end != null)
                    GestureDetector(
                      onTap: () => setState(() => _end = null),
                      child: const Text('Clear',
                          style:
                              TextStyle(fontSize: 13, color: AppColors.muted)),
                    ),
                ],
              ),
            ),
          ),
          if (_mode == GoalMode.steps) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                const Expanded(
                  child: Text('Save this shape as a template',
                      style: TextStyle(fontSize: 14, color: AppColors.text)),
                ),
                Switch(
                  value: _saveTemplate,
                  activeColor: AppColors.accent,
                  onChanged: (v) => setState(() => _saveTemplate = v),
                ),
              ],
            ),
          ],
          const SizedBox(height: 8),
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
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
            ),
          ),
        ],
      ),
    );
  }
}
