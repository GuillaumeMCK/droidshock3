import 'package:auto_route/auto_route.dart';

import '/bootstrap/bootstrap_cubit.dart';
import '/common/common.dart';

@RoutePage()
class BootstrapPage extends StatelessWidget {
  const BootstrapPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      alignment: .center,
      color: context.colorScheme.background,
      padding: const .symmetric(horizontal: 24),
      child: switch (context.watch<BootstrapCubit>().state) {
        BootstrapNeedsRoot() => const _RootScreen(),
        final BootstrapError state => _ErrorScreen(state),
        _ => const _Title('Starting the bridge'),
      },
    );
  }
}

final class _Title extends StatelessWidget {
  const _Title(this.task);

  final String task;

  @override
  Widget build(BuildContext context) {
    final ShadThemeData(:colorScheme, :textTheme) = context.theme;
    return Column(
      spacing: 16,
      mainAxisSize: .min,
      children: [
        Text(
          'DROIDSHOCK 3',
          style: textTheme.p.extraBold.noHeight.withColor(colorScheme.primary),
        ),
        Text(task, style: textTheme.xxs.withAlpha(127)),
      ],
    );
  }
}

/// How to allow root: some root managers don't ask. Checks again when the
/// user comes back from theirs.
final class _RootScreen extends HookWidget {
  const _RootScreen();

  @override
  Widget build(BuildContext context) {
    final checking = useState(false);

    Future<void> check() async {
      checking.value = true;
      await context.read<BootstrapCubit>().checkRoot();
      if (context.mounted) checking.value = false;
    }

    useOnAppLifecycleStateChange((_, state) {
      if (state == .resumed) check();
    });

    return Column(
      spacing: 24,
      mainAxisSize: .min,
      children: [
        const _Title('Root access'),
        Column(
              spacing: 24,
              children: [
                Text(
                  'Allow DroidShock 3 in your root manager, then come back.',
                  style: context.textTheme.muted,
                  textAlign: .center,
                ),
                ShadButton.outline(
                  enabled: !checking.value,
                  onPressed: check,
                  child: Text(checking.value ? 'Checking…' : 'Check again'),
                ),
              ],
            )
            // Not shown when root is already allowed, which takes less.
            .animate()
            .fadeIn(delay: 1.seconds, duration: 250.ms),
      ],
    );
  }
}

final class _ErrorScreen extends StatelessWidget {
  const _ErrorScreen(this.state);

  final BootstrapError state;

  @override
  Widget build(BuildContext context) {
    final ShadThemeData(:colorScheme, :textTheme) = context.theme;
    final BootstrapError(:error, :stackTrace) = state;
    return Column(
      spacing: 16,
      mainAxisSize: .min,
      children: [
        Row(
          mainAxisSize: .min,
          spacing: 8,
          children: [
            Icon(LucideIcons.octagonAlert, color: colorScheme.error, size: 16),
            Text('The bridge failed to start', style: textTheme.small.medium),
          ],
        ),
        // The bridge's log can be long.
        Flexible(
          child: SingleChildScrollView(
            child: Text('$error\n\n$stackTrace', style: textTheme.muted.xs),
          ),
        ),
      ],
    );
  }
}
