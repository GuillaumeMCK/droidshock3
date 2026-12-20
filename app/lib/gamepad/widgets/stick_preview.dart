import '/common/common.dart';
import '/home/conversion.dart';
import '../gamepad_settings.dart';
import '../gamepad_state.dart';

/// The ring is where [stick] is, the dot where the PS3 sees it.
class StickPreview extends HookWidget {
  const StickPreview({
    super.key,
    required this.gamepad,
    required this.stick,
    required this.settings,
  });

  final GamepadState gamepad;
  final GamepadStick stick;
  final StickSettings settings;

  @override
  Widget build(BuildContext context) {
    final events = useMemoized(() => gamepad.onEvent, [gamepad]);
    return StreamBuilder(
      stream: events,
      builder: (context, _) {
        final (x, y) = gamepad.positionOf(stick);
        return RepaintBoundary(
          child: CustomPaint(
            size: const .square(96),
            painter: _StickPainter(
              position: .new(x, y),
              settings: settings,
              colors: context.colorScheme,
            ),
          ),
        );
      },
    );
  }
}

class _StickPainter extends CustomPainter {
  _StickPainter({
    required this.position,
    required this.settings,
    required this.colors,
  });

  final Offset position;
  final StickSettings settings;
  final ShadColorScheme colors;

  @override
  void paint(Canvas canvas, Size size) {
    const dot = 5.0;
    final center = size.center(.zero);
    final radius = size.shortestSide / 2 - dot;
    final fill = Paint();
    final line = Paint()
      ..style = .stroke
      ..strokeWidth = 1.5;

    Offset at(double x, double y) {
      final offset = Offset(x, -y);
      final tilt = offset.distance;
      return center + offset * (tilt > 1 ? radius / tilt : radius);
    }

    canvas
      ..drawCircle(center, radius, fill..color = colors.secondary)
      ..drawCircle(
        center,
        radius * (1 - settings.outerDeadZone),
        fill..color = colors.card,
      )
      ..drawCircle(
        center,
        radius * settings.deadZone,
        fill..color = colors.secondary,
      )
      ..drawCircle(center, radius, line..color = colors.border);

    final (x, y) = settings.apply(position.dx, position.dy).toDs3Range;
    canvas
      ..drawCircle(at(x, y), dot, fill..color = colors.primary)
      ..drawCircle(
        at(position.dx, position.dy),
        dot,
        line..color = colors.mutedForeground,
      );
  }

  @override
  bool shouldRepaint(_StickPainter old) =>
      position != old.position ||
      settings != old.settings ||
      colors != old.colors;
}
