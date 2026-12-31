import 'package:flutter/material.dart';
import 'package:home_widget/home_widget.dart';

import 'theme.dart';

/// Everything the card image needs. The card is drawn at 720 x 360 and shown
/// smaller, so it stays sharp.
class PinCardData {
  const PinCardData({
    required this.label,
    required this.counter,
    required this.title,
    required this.meta,
    required this.color,
    required this.typeIndex,
    this.segmentsTotal = 0,
    this.segmentsFilled = 0,
    this.fraction,
  });

  final String label; // for example "MONTHLY · TASK"
  final String counter; // for example "2 of 6"
  final String title;
  final String meta;
  final Color color;
  final int typeIndex; // 0 to do, 1 habit, 2 goal
  final int segmentsTotal;
  final int segmentsFilled;
  final double? fraction; // plain progress bar when there are no segments
}

class CardView extends StatelessWidget {
  const CardView({super.key, required this.data});

  final PinCardData data;

  static const _white = Color(0xFFF4F4F6);

  Widget _bar() {
    final d = data;
    if (d.segmentsTotal > 0) {
      return Row(
        children: [
          for (var i = 0; i < d.segmentsTotal; i++)
            Expanded(
              child: Container(
                height: 22,
                margin: EdgeInsets.only(right: i == d.segmentsTotal - 1 ? 0 : 6),
                decoration: BoxDecoration(
                  color: i < d.segmentsFilled
                      ? shadeGreen(i, d.segmentsTotal)
                      : const Color.fromRGBO(15, 17, 21, 0.3),
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),
        ],
      );
    }
    final f = (d.fraction ?? 0).clamp(0.0, 1.0);
    return Container(
      height: 22,
      decoration: BoxDecoration(
        color: const Color.fromRGBO(15, 17, 21, 0.3),
        borderRadius: BorderRadius.circular(8),
      ),
      child: FractionallySizedBox(
        alignment: Alignment.centerLeft,
        widthFactor: f == 0 ? 0.001 : f,
        child: Container(
          decoration: BoxDecoration(
            color: _white,
            borderRadius: BorderRadius.circular(8),
          ),
        ),
      ),
    );
  }

  TextStyle _t(double size, {FontWeight weight = FontWeight.w500, double opacity = 1}) {
    return TextStyle(
      fontSize: size,
      fontWeight: weight,
      color: _white.withOpacity(opacity),
      decoration: TextDecoration.none,
    );
  }

  @override
  Widget build(BuildContext context) {
    final d = data;
    return Directionality(
      textDirection: TextDirection.ltr,
      child: MediaQuery(
        data: const MediaQueryData(),
        child: SizedBox(
          width: 720,
          height: 360,
          child: Container(
            padding: const EdgeInsets.all(36),
            decoration: BoxDecoration(
              color: d.color,
              borderRadius: BorderRadius.circular(56),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(d.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: _t(26, weight: FontWeight.w600, opacity: 0.9)),
                    ),
                    Text(d.counter, style: _t(26, opacity: 0.9)),
                  ],
                ),
                const SizedBox(height: 14),
                Text(d.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: _t(46, weight: FontWeight.w600)),
                const SizedBox(height: 10),
                Text(d.meta,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: _t(28, opacity: 0.92)),
                const Spacer(),
                _bar(),
                const SizedBox(height: 22),
                Row(
                  children: [
                    for (var i = 0; i < 3; i++)
                      Container(
                        width: 18,
                        height: 18,
                        margin: const EdgeInsets.only(right: 10),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: i == d.typeIndex
                              ? _white
                              : const Color.fromRGBO(244, 244, 246, 0.35),
                        ),
                      ),
                    const SizedBox(width: 4),
                    Text(
                      const ['To do', 'Habit', 'Goal'][d.typeIndex],
                      style: _t(24, opacity: 0.9),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Draws the card to a picture file and hands back its path.
class CardImage {
  static const String key = 'widget_card';

  static Future<String?> render(PinCardData data) async {
    await HomeWidget.renderFlutterWidget(
      CardView(data: data),
      key: key,
      logicalSize: const Size(720, 360),
    );
    return HomeWidget.getWidgetData<String>(key);
  }
}
