import 'package:flutter/foundation.dart';

import '/bridge/bridge_cubit.dart';
import '/common/common.dart';

class PlayerId extends HookWidget {
  const PlayerId({super.key = const Key('player_id')});

  static const _active = ColoredBox(
    color: Color(0xFFFF0000),
    child: SizedBox.square(dimension: 8),
  );

  static const _inactive = ColoredBox(
    color: Color(0x1DFF0000),
    child: SizedBox.square(dimension: 8),
  );

  @override
  Widget build(BuildContext context) {
    final ShadThemeData(:textTheme) = context.theme;
    final BridgeCubit bridge = context.watch<BridgeCubit>();
    // The PS3 repeats its reports, changed or not.
    final AsyncSnapshot<List<bool>> states = useStream(
      useMemoized(
        () => bridge.outputReports
            .map((report) => report.ledStates)
            .distinct(listEquals),
      ),
    );
    // Until a report arrives, the one the connection already has.
    final List<bool> leds = states.data ?? bridge.ledStates;
    return DefaultTextStyle(
      style: textTheme.muted.mono.xxs,
      child: Row(
        mainAxisSize: .min,
        spacing: 16,
        children: [
          for (var i = 0; i < 4; i++)
            Column(
              spacing: 4,
              mainAxisSize: .min,
              children: [
                Text('${i + 1}'),
                AnimatedSwitcher(
                  duration: 150.ms,
                  child: leds[i] ? _active : _inactive,
                ),
              ],
            ),
        ],
      ),
    );
  }
}
