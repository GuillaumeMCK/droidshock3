import 'package:gamepads/gamepads.dart';

import '/common/common.dart';
import '../gamepad_settings.dart';
import '../gamepad_state.dart';

/// The ring is how far a trigger is pressed, the dot what the PS3 gets.
class TriggerPreview extends HookWidget {
  const TriggerPreview({
    super.key,
    required this.gamepad,
    required this.settings,
  });

  final GamepadState gamepad;
  final TriggerSettings settings;

  @override
  Widget build(BuildContext context) {
    final events = useMemoized(() => gamepad.onEvent, [gamepad]);
    return StreamBuilder(
      stream: events,
      builder: (context, _) => Column(
        spacing: 12,
        children: [
          for (final (label, axis) in const [
            ('Left', GamepadAxis.leftTrigger),
            ('Right', GamepadAxis.rightTrigger),
          ])
            Row(
              children: [
                SizedBox(
                  width: 56,
                  child: Text(label, style: context.textTheme.small),
                ),
                Expanded(
                  child: RepaintBoundary(
                    child: CustomPaint(
                      size: const .fromHeight(20),
                      painter: _TriggerPainter(
                        pressure: gamepad.pressureOf(axis),
                        settings: settings,
                        colors: context.colorScheme,
                      ),
                    ),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class _TriggerPainter extends CustomPainter {
  _TriggerPainter({
    required this.pressure,
    required this.settings,
    required this.colors,
  });

  final double pressure;
  final TriggerSettings settings;
  final ShadColorScheme colors;

  @override
  void paint(Canvas canvas, Size size) {
    const dot = 5.0;
    final fill = Paint();
    final line = Paint()
      ..style = .stroke
      ..strokeWidth = 1.5;
    final bar = RRect.fromRectAndRadius(
      Offset.zero & size,
      .circular(size.height / 2),
    );

    final margin = size.height / 2;
    double at(double value) => margin + value * (size.width - 2 * margin);

    canvas
      ..save()
      ..clipRRect(bar)
      ..drawRRect(bar, fill..color = colors.card);
    fill.color = colors.secondary;
    if (settings.deadZone > 0) {
      canvas.drawRect(
        .fromLTRB(0, 0, at(settings.deadZone), size.height),
        fill,
      );
    }
    if (settings.outerDeadZone > 0) {
      canvas.drawRect(
        .fromLTRB(at(1 - settings.outerDeadZone), 0, size.width, size.height),
        fill,
      );
    }
    canvas
      ..restore()
      ..drawRRect(bar, line..color = colors.border)
      ..drawCircle(
        Offset(at(settings.apply(pressure)), margin),
        dot,
        fill..color = colors.primary,
      )
      ..drawCircle(
        Offset(at(pressure), margin),
        dot,
        line..color = colors.mutedForeground,
      );
  }

  @override
  bool shouldRepaint(_TriggerPainter old) =>
      pressure != old.pressure ||
      settings != old.settings ||
      colors != old.colors;
}
