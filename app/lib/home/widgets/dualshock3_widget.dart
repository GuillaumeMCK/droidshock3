import 'dart:math';

import 'package:lucide_icons_flutter/lucide_icons_200.dart';

import '/bridge/bridge_cubit.dart';
import '/common/common.dart';
import '/home/conversion.dart';
import '/home/home_cubit.dart';

import 'display/pad.dart';
import 'inputs/inputs.dart';

/// A pad's side, in buttons.
const _padRatio = 3.25;

/// A trigger's width, in buttons.
const _triggerRatio = 2.3;

class RightPad extends StatelessWidget {
  const RightPad({super.key, required this.btnSize});

  final double btnSize;

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: .center,
      clipBehavior: .none,
      children: [
        Pad(dimension: btnSize * _padRatio),
        Positioned.fill(
          child: Joystick(
            size: btnSize * 5.33,
            knobSize: btnSize * 1.14,
            onPressed: (value) => context.read<BridgeCubit>().emitReport(
              .r3,
              value.toDs3Pressure,
            ),
            onPositionChanged: (value) {
              final (x, y) = (value.dx, value.dy).toDs3Range;
              context.read<BridgeCubit>()
                ..setRightStick((x: x.toDs3Stick, y: y.toDs3Stick))
                ..emitReport();
            },
          ),
        ),
        SizedBox.square(
          dimension: btnSize * 3,
          child: Stack(
            children: [
              Align(
                alignment: .topCenter,
                child: TriangleButton(
                  size: btnSize,
                  onPressed: (value) => context.read<BridgeCubit>().emitReport(
                    .triangle,
                    value.toDs3Pressure,
                  ),
                ),
              ),
              Align(
                alignment: .centerLeft,
                child: SquareButton(
                  size: btnSize,
                  onPressed: (value) => context.read<BridgeCubit>().emitReport(
                    .square,
                    value.toDs3Pressure,
                  ),
                ),
              ),
              Align(
                alignment: .centerRight,
                child: CircleButton(
                  size: btnSize,
                  onPressed: (value) => context.read<BridgeCubit>().emitReport(
                    .circle,
                    value.toDs3Pressure,
                  ),
                ),
              ),
              Align(
                alignment: .bottomCenter,
                child: CrossButton(
                  size: btnSize,
                  onPressed: (value) => context.read<BridgeCubit>().emitReport(
                    .cross,
                    value.toDs3Pressure,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class LeftPad extends StatelessWidget {
  const LeftPad({super.key, required this.btnSize});

  final double btnSize;

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: .center,
      clipBehavior: .none,
      children: [
        Pad(dimension: btnSize * _padRatio),
        Positioned.fill(
          child: Joystick(
            size: btnSize * 5.33,
            knobSize: btnSize * 1.14,
            onPressed: (value) => context.read<BridgeCubit>().emitReport(
              .l3,
              value.toDs3Pressure,
            ),
            onPositionChanged: (value) {
              final (x, y) = (value.dx, value.dy).toDs3Range;
              context.read<BridgeCubit>()
                ..setLeftStick((x: x.toDs3Stick, y: y.toDs3Stick))
                ..emitReport();
            },
          ),
        ),
        SizedBox.square(
          dimension: btnSize * 3,
          child: Stack(
            children: [
              Align(
                alignment: .topCenter,
                child: DirectionButton.down(
                  size: btnSize,
                  onPressed: (value) => context.read<BridgeCubit>().emitReport(
                    .up,
                    value.toDs3Pressure,
                  ),
                ),
              ),
              Align(
                alignment: .centerLeft,
                child: DirectionButton.right(
                  size: btnSize,
                  onPressed: (value) => context.read<BridgeCubit>().emitReport(
                    .left,
                    value.toDs3Pressure,
                  ),
                ),
              ),
              Align(
                alignment: .centerRight,
                child: DirectionButton.left(
                  size: btnSize,
                  onPressed: (value) => context.read<BridgeCubit>().emitReport(
                    .right,
                    value.toDs3Pressure,
                  ),
                ),
              ),
              Align(
                alignment: .bottomCenter,
                child: DirectionButton.up(
                  size: btnSize,
                  onPressed: (value) => context.read<BridgeCubit>().emitReport(
                    .down,
                    value.toDs3Pressure,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class LeftTriggers extends StatelessWidget {
  const LeftTriggers({super.key, required this.width});

  final double width;

  @override
  Widget build(BuildContext context) {
    return _Triggers(
      children: [
        LButton(
          2,
          width: width,
          onPressed: (value) =>
              context.read<BridgeCubit>().emitReport(.l2, value.toDs3Pressure),
        ),
        LButton(
          1,
          width: width,
          onPressed: (value) =>
              context.read<BridgeCubit>().emitReport(.l1, value.toDs3Pressure),
        ),
      ],
    );
  }
}

class RightTriggers extends StatelessWidget {
  const RightTriggers({super.key, required this.width});

  final double width;

  @override
  Widget build(BuildContext context) {
    return _Triggers(
      children: [
        RButton(
          2,
          width: width,
          onPressed: (value) =>
              context.read<BridgeCubit>().emitReport(.r2, value.toDs3Pressure),
        ),
        RButton(
          1,
          width: width,
          onPressed: (value) =>
              context.read<BridgeCubit>().emitReport(.r1, value.toDs3Pressure),
        ),
      ],
    );
  }
}

class _Triggers extends StatelessWidget {
  const _Triggers({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: .all(6),
      decoration: BoxDecoration(
        color: context.colorScheme.ds3Pad,
        borderRadius: .circular(8),
      ),
      child: Column(mainAxisSize: .min, spacing: 4, children: children),
    );
  }
}

class CenterControls extends StatelessWidget {
  const CenterControls({super.key, required this.btnSize});

  final double btnSize;

  @override
  Widget build(BuildContext context) {
    return Row(
      spacing: 16,
      mainAxisAlignment: .center,
      children: [
        SelectButton(
          onPressed: (value) => context.read<BridgeCubit>().emitReport(
            .select,
            value.toDs3Pressure,
          ),
        ),
        PSButton(
          size: btnSize / 1.5,
          onPressed: (value) =>
              context.read<BridgeCubit>().emitReport(.ps, value.toDs3Pressure),
        ),
        StartButton(
          onPressed: (value) => context.read<BridgeCubit>().emitReport(
            .start,
            value.toDs3Pressure,
          ),
        ),
      ],
    );
  }
}

class MotionButton extends StatelessWidget {
  const MotionButton({super.key});

  @override
  Widget build(BuildContext context) {
    final ShadThemeData(:colorScheme, :textTheme) = context.theme;
    final cubit = context.watch<HomeCubit>();
    final isActive = cubit.state.motionEnabled;

    return ShadIconButton.ghost(
      iconSize: 21,
      onPressed: () => cubit.toggleMotion(),
      icon: Icon(
        LucideIcons200.rotate3d,
        color: isActive ? colorScheme.primary : colorScheme.muted,
      ),
    );
  }
}

/// The on-screen controller, with [status] where the DualShock 3 has nothing:
/// above it, or in its middle when there's more width than height.
class Dualshock3Widget extends StatelessWidget {
  const Dualshock3Widget({super.key, required this.status});

  final Widget status;

  /// On a tablet, thumbs don't get bigger.
  static const _maxBtnSize = 80.0;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final BoxConstraints(maxWidth: width, maxHeight: height) = constraints;
        if (width > height * 1.25) {
          return _Landscape(
            btnSize: min(width / 10, _maxBtnSize),
            status: status,
          );
        }
        return _Portrait(
          btnSize: min(width / 8, _maxBtnSize),
          statusHeight: height / 3.5,
          status: status,
        );
      },
    );
  }
}

class _Portrait extends StatelessWidget {
  const _Portrait({
    required this.btnSize,
    required this.statusHeight,
    required this.status,
  });

  final double btnSize;
  final double statusHeight;
  final Widget status;

  @override
  Widget build(BuildContext context) {
    final triggerWidth = btnSize * _triggerRatio;
    return Padding(
      padding: const .symmetric(horizontal: 8),
      child: Column(
        children: [
          Container(
            constraints: .new(minHeight: statusHeight, maxWidth: 480),
            padding: const .symmetric(horizontal: 32, vertical: 8),
            child: status,
          ),
          SizedBox(height: statusHeight / 3),
          const MotionButton(),
          Row(
            mainAxisAlignment: .spaceBetween,
            children: [
              LeftTriggers(width: triggerWidth),
              RightTriggers(width: triggerWidth),
            ],
          ),
          Expanded(
            child: Row(
              mainAxisAlignment: .spaceBetween,
              crossAxisAlignment: .stretch,
              children: [
                _FitHeight(
                  btnSize: btnSize,
                  builder: (btnSize) => LeftPad(btnSize: btnSize),
                ),
                _FitHeight(
                  btnSize: btnSize,
                  builder: (btnSize) => RightPad(btnSize: btnSize),
                ),
              ],
            ),
          ),
          CenterControls(btnSize: btnSize),
        ],
      ),
    );
  }
}

class _Landscape extends StatelessWidget {
  const _Landscape({required this.btnSize, required this.status});

  final double btnSize;
  final Widget status;

  @override
  Widget build(BuildContext context) {
    final triggerWidth = btnSize * _triggerRatio;
    return Padding(
      padding: const .fromLTRB(8, 8, 8, 0),
      child: Row(
        crossAxisAlignment: .stretch,
        children: [
          Column(
            crossAxisAlignment: .start,
            children: [
              LeftTriggers(width: triggerWidth),
              Expanded(
                child: _FitHeight(
                  btnSize: btnSize,
                  builder: (btnSize) => LeftPad(btnSize: btnSize),
                ),
              ),
            ],
          ),
          Expanded(
            child: Padding(
              padding: const .symmetric(horizontal: 16),
              child: Column(
                children: [
                  Expanded(
                    child: Center(
                      child: SingleChildScrollView(
                        child: ConstrainedBox(
                          constraints: const .new(maxWidth: 416),
                          child: status,
                        ),
                      ),
                    ),
                  ),
                  const MotionButton(),
                  FittedBox(
                    fit: .scaleDown,
                    child: CenterControls(btnSize: btnSize),
                  ),
                ],
              ),
            ),
          ),
          Column(
            crossAxisAlignment: .end,
            children: [
              RightTriggers(width: triggerWidth),
              Expanded(
                child: _FitHeight(
                  btnSize: btnSize,
                  builder: (btnSize) => RightPad(btnSize: btnSize),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Builds a pad with buttons of [btnSize], or smaller if it would be too tall:
/// they would overlap.
class _FitHeight extends StatelessWidget {
  const _FitHeight({required this.btnSize, required this.builder});

  final double btnSize;
  final Widget Function(double btnSize) builder;

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: LayoutBuilder(
        builder: (context, constraints) =>
            builder(min(btnSize, constraints.maxHeight / _padRatio)),
      ),
    );
  }
}
