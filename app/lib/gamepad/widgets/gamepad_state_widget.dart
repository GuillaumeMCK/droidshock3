import 'package:droidshock3/app/app_router.dart';

import '/common/common.dart';

import '../gamepads_cubit.dart';

final class GamepadStateWidget extends HookWidget {
  const GamepadStateWidget({super.key = const .new('gamepad-state-widget')});

  @override
  Widget build(BuildContext context) {
    final gamepads = context.watch<GamepadsCubit>().state;

    usePostFrameEffect(() {
      if (gamepads.length > 1) {
        context.navToGamepadSelector();
      }
    }, keys: [gamepads.length]);

    return gamepads.isEmpty ? _NoGamepadsWidget() : const _SelectedGamepad();
  }
}

final class _SelectedGamepad extends HookWidget {
  const _SelectedGamepad();

  @override
  Widget build(BuildContext context) {
    final ShadThemeData(:colorScheme, :textTheme) = context.theme;
    final gamepad = context.select(
      (GamepadsCubit cubit) => cubit.state.selected,
    );

    final (color1, color2) = useMemoized(
      () => (colorScheme.primary.shiftLightness(), colorScheme.primary),
      [colorScheme],
    );

    return Column(
      spacing: 8,
      mainAxisAlignment: .center,
      children: [
        Row(
          spacing: 8,
          children: [
            Expanded(
              child: Text(
                '${gamepad?.name}',
                style: textTheme.lead,
                overflow: .ellipsis,
              ),
            ),
            ShadBadge.outline(child: Text('${gamepad?.id}')),
            RepeatingAnimationBuilder(
              animatable: Tween<double>(begin: 0, end: 1),
              duration: 500.ms,
              repeatMode: .reverse,
              builder: (context, value, _) => Icon(
                LucideIcons.bluetoothConnected,
                color: Color.lerp(color1, color2, value),
                size: 21,
              ),
            ),
          ],
        ),
        Text(
          'Your gamepad is connected! '
          'You may need to remap your inputs before use.',
          style: textTheme.muted,
        ),
        Padding(
          padding: .only(top: 8),
          child: Row(
            spacing: 8,
            children: [
              ShadButton.outline(
                size: .sm,
                child: Icon(LucideIcons.leaf),
                onPressed: () => context.navToBatterySaver(),
              ),
              Expanded(
                child: ShadButton.outline(
                  size: .sm,
                  expands: true,
                  child: Text('Gamepad Settings', textAlign: .center),
                  onPressed: () => context.navToGamepadSettings(),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

final class _NoGamepadsWidget extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final ShadThemeData(:textTheme, :colorScheme) = context.theme;
    return Column(
      spacing: 8,
      mainAxisAlignment: .center,
      children: [
        Row(
          spacing: 4,
          mainAxisAlignment: .spaceBetween,
          children: [
            Text('No gamepads found', style: textTheme.list),
            Icon(
                  LucideIcons.bluetoothSearching,
                  color: colorScheme.background,
                  size: 21,
                )
                .animate(autoPlay: true, onComplete: (c) => c.repeat())
                .shimmer(color: colorScheme.primary, duration: 2.seconds),
          ],
        ),
        Text(
          'Pair a Bluetooth controller to your phone and this app will '
          'relay its inputs as a DualShock3 over USB.',
          style: textTheme.muted,
        ),
      ],
    );
  }
}
