import 'package:flutter/material.dart';

import 'package:shared_preferences/shared_preferences.dart';

import 'notifier.dart';
import 'pin.dart';
import 'theme.dart';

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


class SetupPage extends StatefulWidget {
  const SetupPage({super.key});

  @override
  State<SetupPage> createState() => _SetupPageState();
}

class _SetupPageState extends State<SetupPage> with WidgetsBindingObserver {
  Map<String, String> _status = {};
  bool _pinOn = true;
  String _pinLog = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _load();
  }

  Future<void> _load() async {
    final s = await Notifier.status();
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _status = s;
      _pinOn = prefs.getBool('pinOn') ?? true;
      _pinLog = prefs.getString('pinLog') ?? '';
    });
  }

  void _toast(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), behavior: SnackBarBehavior.floating),
    );
  }

  Widget _card(String label, List<Widget> children) => Container(
        width: double.infinity,
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.slate,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label,
                style: const TextStyle(fontSize: 13, color: AppColors.muted)),
            const SizedBox(height: 8),
            ...children,
          ],
        ),
      );

  Widget _button(String text, VoidCallback onTap, {bool primary = true}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: SizedBox(
          width: double.infinity,
          child: FilledButton(
            onPressed: onTap,
            style: FilledButton.styleFrom(
              backgroundColor: primary ? AppColors.accent : AppColors.surface,
              foregroundColor: primary ? AppColors.bg : AppColors.text,
              padding: const EdgeInsets.symmetric(vertical: 12),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
            ),
            child:
                Text(text, style: const TextStyle(fontWeight: FontWeight.w600)),
          ),
        ),
      );

  Widget _line(String text, {Color color = AppColors.text}) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Text(text, style: TextStyle(fontSize: 15, color: color)),
      );

  String _pinLogText() {
    if (_pinLog.isEmpty) return 'none yet';
    final parts = _pinLog.split('|');
    final when = DateTime.tryParse(parts.first);
    final what = parts.length > 1 ? parts.sublist(1).join('|') : '';
    if (when == null) return what;
    return '${fmtTime(when)} · $what';
  }

  Widget _statusLine(String key, String value) {
    final bad = value == 'BLOCKED' ||
        value == 'FAILED' ||
        value == 'not allowed' ||
        value.startsWith('failed') ||
        value.contains('failed:');
    return _line('$key: $value', color: bad ? AppColors.red : AppColors.text);
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 16, 14, 90),
      children: [
        const PageHeader(
          icon: Icons.settings,
          title: 'Settings',
          subtitle: 'Reminder setup',
          color: Color(0xFFB8BDC9),
        ),
        const SizedBox(height: 12),
        _card('WHAT THE APP SEES RIGHT NOW', [
          if (_status.isEmpty) _line('Checking...'),
          for (final e in _status.entries) _statusLine(e.key, e.value),
          _statusLine('Last pinned button', _pinLogText()),
          const SizedBox(height: 4),
          _button('Refresh', _load, primary: false),
        ]),
        _card('FIX PERMISSIONS (OPENS ANDROID SETTINGS)', [
          _button('1. Allow notifications', () async {
            await Notifier.requestPermissions();
            _load();
          }),
          _button('2. Open notification settings', () async {
            await Notifier.openNotificationSettings();
          }),
          _button('3. Open alarms & reminders setting', () async {
            await Notifier.openAlarmSettings();
          }),
          _button('4. Open app info (battery)', () async {
            await Notifier.openAppDetails();
          }),
        ]),
        _card('PINNED CARD IN YOUR NOTIFICATION SHADE', [
          Row(
            children: [
              const Expanded(
                child: Text('Show the pinned card',
                    style: TextStyle(fontSize: 15, color: AppColors.text)),
              ),
              Switch(
                value: _pinOn,
                activeColor: AppColors.accent,
                onChanged: (v) async {
                  setState(() => _pinOn = v);
                  await PinService.setOn(v);
                },
              ),
            ],
          ),
          _line('Buttons: Done, Next and a third that changes with the item.'),
          _line('Android lets you swipe it away. Tap the button below, or '
              'open the app, to bring it back.'),
          _button('Show the pinned card now', () async {
            await PinService.refresh();
            _toast('Pull down your notification shade.');
          }),
        ]),
        _card('TESTS', [
          _button('Show a notification now', () async {
            await Notifier.showNow();
            _toast('Sent. Pull down your notification shade.');
            _load();
          }),
          _button('Send a test reminder in 10 seconds', () async {
            await Notifier.scheduleTest();
            _toast('Coming in 10 seconds. Lock your phone and wait.');
            _load();
          }),
        ]),
        _card('SAMSUNG BATTERY STEPS (DO ONCE)', [
          _line('Settings > Battery > Background usage limits > '
              'Never sleeping apps > add Reminders.'),
          _line('Settings > Apps > Reminders > Battery > Unrestricted.'),
        ]),
      ],
    );
  }
}

