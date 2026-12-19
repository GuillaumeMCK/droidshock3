import 'dart:io';

import 'package:auto_route/auto_route.dart';
import 'package:flutter/services.dart' show Clipboard, ClipboardData;

import '/common/common.dart';
import 'bridge_cubit.dart';

@RoutePage()
class BridgePage extends StatelessWidget {
  const BridgePage({super.key});

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: context.theme.colorScheme.background,
      child: Column(
        children: [
          Expanded(child: _BridgeLogView()),
          Padding(padding: .all(16), child: _BridgeControls()),
        ],
      ),
    );
  }
}

class _BridgeControls extends HookWidget {
  const _BridgeControls();

  static bool _pending = true;

  @override
  Widget build(BuildContext context) {
    final ShadThemeData(:colorScheme, :textTheme) = context.theme;
    final cubit = context.watch<BridgeCubit>();
    final state = cubit.state;

    final pending = useState(_pending);

    useEffect(() {
      _pending = pending.value;
      return null;
    }, [pending.value]);

    return ShadCard(
      radius: .circular(50),
      child: Column(
        mainAxisSize: .min,
        spacing: 16,
        children: [
          ?switch (state) {
            BridgeError(:final error, :final stackTrace) => Text(
              '$error\n$stackTrace',
              style: textTheme.muted.xs,
            ),
            BridgeClosed(previousState: final BridgeError status) => Text(
              '${status.error}\n${status.stackTrace}',
              style: textTheme.muted.xs,
            ),
            BridgeClosed() => Text(
              'Bridge is ${state.previousState.type.name.toUpperCase()} and closed.',
              style: textTheme.muted.sm,
            ),
            _ => null,
          },
          Row(
            spacing: 8,
            children: [
              ShadButton.destructive(
                onPressed: () async {
                  try {
                    pending.value = false;
                    await cubit.shutdown();
                  } finally {
                    pending.value = true;
                  }
                },
                leading: Icon(
                  LucideIcons.powerOff,
                  color: colorScheme.destructiveForeground,
                  size: 14,
                ),
              ),
              ShadButton.secondary(
                enabled: pending.value,
                onPressed: () async {
                  try {
                    pending.value = false;
                    await cubit.shutdown();
                    await cubit.setup();
                    await cubit.connect();
                  } finally {
                    pending.value = true;
                  }
                },
                leading: Icon(LucideIcons.rotateCcw, size: 14),
                child: Text(
                  state.type.name.toUpperCase(),
                  style: textTheme.xxs.semibold,
                ),
              ),
              // For bug reports.
              ShadButton.secondary(
                onPressed: () async {
                  final File logFile = File(
                    context.read<BridgeCubit>().process.logPath,
                  );
                  if (!logFile.existsSync()) return;
                  await Clipboard.setData(
                    ClipboardData(text: await logFile.readAsString()),
                  );
                },
                leading: Icon(LucideIcons.copy, size: 14),
              ),

              Expanded(
                child: ShadButton.ghost(
                  onPressed: context.router.pop,
                  leading: Icon(LucideIcons.chevronLeft),
                  child: const Text('Back'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _BridgeLogView extends HookWidget {
  const _BridgeLogView();

  @override
  Widget build(BuildContext context) {
    final ShadThemeData(:textTheme) = context.theme;
    final controller = useScrollController();
    final file = useMemoized(
      () => File(context.read<BridgeCubit>().process.logPath),
    );
    final logs = useStream(
      file.watch().asyncMap((event) async {
        switch (event.type) {
          case FileSystemEvent.create || FileSystemEvent.modify:
            return file.readAsString();
        }
      }),
      initialData: file.existsSync() ? file.readAsStringSync() : null,
    );

    useEffect(() {
      if (logs.hasData && controller.hasClients) {
        controller.animateTo(
          controller.position.maxScrollExtent,
          duration: 200.ms,
          curve: Curves.easeInOutCubicEmphasized,
        );
      }
      return null;
    }, [logs.data]);

    return SingleChildScrollView(
      padding: .symmetric(horizontal: 4, vertical: 8),
      controller: controller,
      clipBehavior: .none,
      child: switch (logs) {
        AsyncSnapshot(error: null, hasData: false) => SizedBox.shrink(),
        AsyncSnapshot(hasData: true, data: final log) => Text(
          log ?? '',
          style: textTheme.muted.mono.sm,
        ),
        AsyncSnapshot(error: final Object e) => switch (e) {
          PathNotFoundException(:final path) => Text(
            'Log file not found at $path',
            style: textTheme.muted.xs,
          ),
          _ => Text('Error reading log file: $e', style: textTheme.muted.xs),
        },
      },
    );
  }
}
