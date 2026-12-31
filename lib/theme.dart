import 'dart:math';

import 'package:flutter/material.dart';

// Design language: dark base, filled medium-strength cards, one color per type.
class AppColors {
  static const bg = Color(0xFF0F1115);
  static const surface = Color(0xFF181B22);
  static const slate = Color(0xFF23272F);
  static const text = Color(0xFFECEEF2);
  static const muted = Color(0xFF8A909C);
  static const accent = Color(0xFF3ECF8E);
  static const winsGreen = Color(0xFF2F8F68);
  static const taskGreen = Color(0xFF247A58);
  static const blue = Color(0xFF3A6FB8);
  static const purple = Color(0xFF6A5AD0);
  static const amber = Color(0xFFB07A22);
  static const cream = Color(0xFFFBF6EC);
  static const red = Color(0xFFB5403F);
  static const white = Color(0xFFF4F4F6);
  static const shade = Color.fromRGBO(15, 17, 21, 0.25);

  /// Light red for a task one day late, darker the longer it has waited.
  static Color overdue(int days) {
    if (days <= 1) return const Color(0xFFC4605C);
    if (days <= 3) return const Color(0xFFB5403F);
    if (days <= 6) return const Color(0xFF9A2F2F);
    return const Color(0xFF7A1F22);
  }
}

const List<String> weekdays = [
  'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'
];
const List<String> monthsFull = [
  'January', 'February', 'March', 'April', 'May', 'June',
  'July', 'August', 'September', 'October', 'November', 'December'
];
const List<String> monthsShort = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
];

String fmtDate(DateTime d) => '${d.day} ${monthsShort[d.month - 1]}';

String fmtTime(DateTime d) {
  final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
  final m = d.minute.toString().padLeft(2, '0');
  return '$h:$m ${d.hour >= 12 ? 'PM' : 'AM'}';
}

/// A calendar-day key such as "2026-12-31", used to reset habits each day.
String dayKey(DateTime d) => '${d.year}-${d.month}-${d.day}';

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

/// Picks a praise line that was not used in the last few wins.
class Praise {
  static final Random _rng = Random();
  static final List<int> _recent = [];

  static String next() {
    int pick;
    do {
      pick = _rng.nextInt(kPraise.length);
    } while (_recent.contains(pick));
    _recent.add(pick);
    if (_recent.length > 5) _recent.removeAt(0);
    return kPraise[pick];
  }
}

void showPraise(BuildContext context, String msg) {
  final m = ScaffoldMessenger.of(context);
  m.hideCurrentSnackBar();
  m.showSnackBar(
    SnackBar(
      content: Text(
        msg,
        style:
            const TextStyle(color: AppColors.bg, fontWeight: FontWeight.w600),
      ),
      backgroundColor: AppColors.accent,
      behavior: SnackBarBehavior.floating,
      duration: const Duration(seconds: 2),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
  );
}


// ---------------------------------------------------------------------------
// Shared pieces
// ---------------------------------------------------------------------------

/// Pale green to deep green: each step you fill is a darker shade.
Color shadeGreen(int index, int count) {
  const light = Color(0xFFB8F0D4);
  const dark = Color(0xFF2FA06E);
  if (count <= 1) return dark;
  return Color.lerp(light, dark, index / (count - 1))!;
}

/// Small icon + title + subtitle used at the top of each tab.
class PageHeader extends StatelessWidget {
  const PageHeader({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.color = AppColors.accent,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: const Color.fromRGBO(255, 255, 255, 0.08),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, color: color, size: 24),
          ),
          const SizedBox(height: 8),
          Text(title,
              style: const TextStyle(
                  fontSize: 30,
                  fontWeight: FontWeight.w500,
                  color: AppColors.text)),
          const SizedBox(height: 2),
          Text(subtitle,
              style: const TextStyle(fontSize: 14, color: AppColors.muted)),
        ],
      ),
    );
  }
}

/// All / Daily / Weekly / Monthly / Yearly filter row.
class HorizonChips extends StatelessWidget {
  const HorizonChips({super.key, required this.selected, required this.onChanged});

  final int? selected; // null means All
  final void Function(int?) onChanged;

  Widget _chip(String text, bool on, VoidCallback tap) {
    return GestureDetector(
      onTap: tap,
      child: Container(
        margin: const EdgeInsets.only(right: 6),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: on ? AppColors.text : AppColors.slate,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Text(text,
            style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: on ? AppColors.bg : AppColors.text)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    const names = ['Daily', 'Weekly', 'Monthly', 'Yearly'];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          _chip('All', selected == null, () => onChanged(null)),
          for (var i = 0; i < names.length; i++)
            _chip(names[i], selected == i, () => onChanged(i)),
        ],
      ),
    );
  }
}


/// Asks before deleting, so a tap or long-press never removes something by
/// accident. Used by tasks, habits and goals.
Future<void> confirmDelete(
    BuildContext context, String what, VoidCallback onDelete) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: AppColors.surface,
      title: Text('Delete "$what"?',
          style: const TextStyle(color: AppColors.text, fontSize: 17)),
      content: const Text('This removes it from your board for good.',
          style: TextStyle(color: AppColors.muted, fontSize: 14)),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: const Text('Keep it'),
        ),
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(true),
          child: const Text('Delete',
              style: TextStyle(color: Color(0xFFF08A8A))),
        ),
      ],
    ),
  );
  if (ok == true) onDelete();
}
