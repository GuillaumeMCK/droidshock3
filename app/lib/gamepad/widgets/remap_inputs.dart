import 'dart:math';

import 'package:ds3_reports/ds3_reports.dart';
import 'package:lucide_icons_flutter/lucide_icons_300.dart';

import '/app/app_shell.dart';
import '/common/common.dart';
import '../gamepad_state.dart';

class RemapInputs extends HookWidget {
  const RemapInputs({super.key, required this.gamepad});

  final GamepadState gamepad;

  @override
  Widget build(BuildContext context) {
    final ShadThemeData(:textTheme) = context.theme;
    final first = useState<DS3Input?>(null);
    final second = useState<DS3Input?>(null);

    useStreamListener(gamepad.onPressed, (data) {
      final (input, _) = data;
      if (first.value != null && second.value != null) {
        first.value = null;
        second.value = null;
      }

      if (first.value == null) {
        first.value = input;
      } else if (first.value != input) {
        second.value = input;
      }
    }, keys: [gamepad.id]);

    void onSwap() {
      final (f, s) = (first.value, second.value);
      if (f != null && s != null) gamepad.remap(f, s);
      first.value = null;
      second.value = null;
    }

    return Column(
      crossAxisAlignment: .stretch,
      children: [
        Text(
          'Press a button to select it, then press another to swap.',
          style: textTheme.muted,
          textAlign: .center,
        ),
        _SwapDisplay(first: first.value, second: second.value),
        ShadButton(
          enabled: first.value != null && second.value != null,
          onPressed: onSwap,
          child: const Text('Swap'),
        ),
      ],
    );
  }
}

class _SwapDisplay extends StatelessWidget {
  const _SwapDisplay({required this.first, required this.second});

  final DS3Input? first;
  final DS3Input? second;

  @override
  Widget build(BuildContext context) {
    final ShadThemeData(:textTheme, :colorScheme) = context.theme;
    final Size(:height, :width) = context.watch<AppSize>();

    Widget name(DS3Input? input) => Expanded(
      child: Text(
        input?.name.toUpperCase() ?? '?',
        style: textTheme.h3,
        textAlign: .center,
      ),
    );

    return SizedBox(
      height: height * .25,
      child: Row(
        children: [
          name(first),
          Icon(
            LucideIcons300.arrowLeftRight,
            size: min(width / 6, 80),
            color: colorScheme.mutedForeground,
          ),
          name(second),
        ],
      ),
    );
  }
}
