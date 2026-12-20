import 'package:auto_route/auto_route.dart';

import '/app/app_shell.dart';
import '/common/common.dart';
import 'gamepad_settings.dart';
import 'gamepad_profiles_cubit.dart';
import 'gamepad_state.dart';
import 'gamepads_cubit.dart';
import 'widgets/remap_inputs.dart';
import 'widgets/stick_preview.dart';
import 'widgets/trigger_preview.dart';

enum _Tab { remap, leftStick, rightStick, triggers }

@RoutePage()
class GamepadSettingsPage extends HookWidget {
  const GamepadSettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final gamepads = context.watch<GamepadsCubit>().state;
    final gamepad = gamepads.selected;

    final tab = useState(_Tab.remap);

    // The tabs keep their own values: restoring makes new ones.
    final restored = useState(0);

    usePostFrameEffect(() {
      if (gamepads.selected == null) context.back();
    }, keys: [gamepads]);

    return ShadSheetInheritedWidget(
      side: ShadSheetSide.bottom,
      child: ShadSheet(
        scrollable: true,
        title: const Text('Gamepad Settings'),
        description: const Text('Saved for each gamepad model.'),
        actions: [
          ShadButton.outline(
            onPressed: () {
              if (tab.value == .remap) {
                gamepad?.restoreMap();
              } else {
                gamepad?.restoreSettings();
              }
              restored.value++;
            },
            child: const Text('Restore'),
          ),
        ],
        child: gamepad == null
            ? const SizedBox.shrink()
            : Padding(
                padding: const .symmetric(vertical: 8),
                child: AnimatedSize(
                  duration: 250.ms,
                  curve: Curves.easeOutCubic,
                  alignment: .topCenter,
                  child: ShadTabs<_Tab>(
                    key: ValueKey(gamepad.id),
                    value: tab.value,
                    onChanged: (value) => tab.value = value,
                    maintainState: false,
                    tabs: [
                      ShadTab(
                        value: .remap,
                        content: RemapInputs(
                          key: ValueKey(restored.value),
                          gamepad: gamepad,
                        ),
                        child: const Text('Remap'),
                      ),
                      ShadTab(
                        value: .leftStick,
                        content: _StickSettings(
                          key: ValueKey(restored.value),
                          gamepad: gamepad,
                          stick: .left,
                        ),
                        child: const Text('L stick'),
                      ),
                      ShadTab(
                        value: .rightStick,
                        content: _StickSettings(
                          key: ValueKey(restored.value),
                          gamepad: gamepad,
                          stick: .right,
                        ),
                        child: const Text('R stick'),
                      ),
                      ShadTab(
                        value: .triggers,
                        content: _TriggerSettings(
                          key: ValueKey(restored.value),
                          gamepad: gamepad,
                        ),
                        child: const Text('Triggers'),
                      ),
                    ],
                  ),
                ),
              ),
      ),
    );
  }
}

class _StickSettings extends StatelessWidget {
  const _StickSettings({super.key, required this.gamepad, required this.stick});

  final GamepadState gamepad;
  final GamepadStick stick;

  @override
  Widget build(BuildContext context) {
    final settings = context.select(
      (GamepadProfilesCubit _) => gamepad.settingsOf(stick),
    );
    void set(StickSettings settings) => gamepad.setStick(stick, settings);

    final preview = StickPreview(
      gamepad: gamepad,
      stick: stick,
      settings: settings,
    );
    final switches = [
      ShadSwitch(
        value: settings.invertX,
        onChanged: (v) => set(settings.copyWith(invertX: v)),
        label: const Text('Invert X'),
      ),
      ShadSwitch(
        value: settings.invertY,
        onChanged: (v) => set(settings.copyWith(invertY: v)),
        label: const Text('Invert Y'),
      ),
    ];
    final sliders = Column(
      spacing: 4,
      children: [
        _Slider(
          label: 'Dead zone',
          value: settings.deadZone,
          max: StickSettings.maxDeadZone,
          format: _percent,
          onChanged: (v) => set(settings.copyWith(deadZone: v)),
        ),
        _Slider(
          label: 'Outer dead zone',
          value: settings.outerDeadZone,
          max: StickSettings.maxDeadZone,
          format: _percent,
          onChanged: (v) => set(settings.copyWith(outerDeadZone: v)),
        ),
        _Slider(
          label: 'Curve',
          value: settings.curve,
          min: StickSettings.minCurve,
          max: StickSettings.maxCurve,
          step: .1,
          format: _curve,
          onChanged: (v) => set(settings.copyWith(curve: v)),
        ),
      ],
    );

    if (context.watch<AppSize>().width >= 600) {
      return Row(
        spacing: 32,
        children: [
          Column(
            crossAxisAlignment: .start,
            spacing: 16,
            children: [preview, ...switches],
          ),
          Expanded(child: sliders),
        ],
      );
    }
    return Column(
      spacing: 16,
      children: [
        Row(
          spacing: 32,
          children: [
            preview,
            Column(crossAxisAlignment: .start, spacing: 16, children: switches),
          ],
        ),
        sliders,
      ],
    );
  }

  static String _curve(double value) => switch (value) {
    < 1 => '${value.toStringAsFixed(1)} · faster',
    > 1 => '${value.toStringAsFixed(1)} · finer',
    _ => 'Linear',
  };
}

class _TriggerSettings extends StatelessWidget {
  const _TriggerSettings({super.key, required this.gamepad});

  final GamepadState gamepad;

  @override
  Widget build(BuildContext context) {
    final settings = context.select(
      (GamepadProfilesCubit _) => gamepad.profile.triggers,
    );
    void set(TriggerSettings settings) =>
        gamepad.profile = gamepad.profile.copyWith(triggers: settings);

    return Column(
      crossAxisAlignment: .stretch,
      spacing: 4,
      children: [
        Padding(
          padding: const .only(bottom: 12),
          child: TriggerPreview(gamepad: gamepad, settings: settings),
        ),
        _Slider(
          label: 'Dead zone',
          value: settings.deadZone,
          max: TriggerSettings.maxDeadZone,
          format: _percent,
          onChanged: (v) => set(settings.copyWith(deadZone: v)),
        ),
        _Slider(
          label: 'Outer dead zone',
          value: settings.outerDeadZone,
          max: TriggerSettings.maxDeadZone,
          format: _percent,
          onChanged: (v) => set(settings.copyWith(outerDeadZone: v)),
        ),
        Text(
          'For gamepads with analog triggers.',
          style: context.textTheme.muted,
        ),
      ],
    );
  }
}

String _percent(double value) => '${(value * 100).round()}%';

class _Slider extends HookWidget {
  const _Slider({
    required this.label,
    required this.value,
    this.min = 0,
    required this.max,
    this.step = .01,
    required this.format,
    required this.onChanged,
  });

  final String label;
  final double value;
  final double min;
  final double max;
  final double step;
  final String Function(double value) format;
  final ValueChanged<double> onChanged;

  static const _margin = 12.0;

  @override
  Widget build(BuildContext context) {
    final controller = useMemoized(
      () => ShadSliderController(initialValue: value),
    );
    useEffect(() => controller.dispose, const []);

    void set(double value) {
      final rounded = (value / step).round() / (1 / step).round();
      controller.value = rounded;
      onChanged(rounded);
    }

    void moveTo(Offset position) {
      final width = context.size!.width - 2 * _margin;
      final ratio = ((position.dx - _margin) / width).clamp(0.0, 1.0);
      set(min + ratio * (max - min));
    }

    return RepaintBoundary(
      child: Column(
        children: [
          Row(
            mainAxisAlignment: .spaceBetween,
            children: [
              Flexible(child: Text(label, style: context.textTheme.small)),
              Text(format(value), style: context.textTheme.muted),
            ],
          ),
          // Easier to grab than the slider, which only reacts on its track.
          GestureDetector(
            behavior: .opaque,
            onTapUp: (details) => moveTo(details.localPosition),
            onHorizontalDragStart: (details) => moveTo(details.localPosition),
            onHorizontalDragUpdate: (details) => moveTo(details.localPosition),
            child: Container(
              height: 44,
              alignment: .center,
              padding: const .symmetric(horizontal: _margin),
              child: IgnorePointer(
                child: ShadSlider(
                  controller: controller,
                  min: min,
                  max: max,
                  divisions: ((max - min) / step).round(),
                  label: label,
                  semanticFormatterCallback: format,
                  onChanged: set,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
