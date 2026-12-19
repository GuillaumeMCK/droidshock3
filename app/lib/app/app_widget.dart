import 'package:flutter_localizations/flutter_localizations.dart';

import '/bootstrap/bootstrap_cubit.dart';
import '/common/common.dart';
import '/common/widgets/utils/no_scroll_behavior.dart';
import 'app_router.dart';
import 'app_system_ui.dart';
import 'app_router.gr.dart';

class AppWidget extends HookWidget {
  const AppWidget({super.key});

  @override
  Widget build(BuildContext context) {
    final router = useMemoized(AppRouter.new);
    final bootstrap = context.watch<BootstrapCubit>().state;

    usePostFrameEffect(
      () => switch (bootstrap) {
        BootstrapLoaded() => router.replace(const AppShellRoute()),
        _ => null,
      },
      keys: [bootstrap],
    );

    return ShadApp.router(
      title: 'DroidShock 3',
      themeMode: .system,
      theme: lightTheme,
      darkTheme: darkTheme,
      scrollBehavior: NoScrollBehavior(),
      routerConfig: router.config(),
      locale: const Locale('en', 'US'),
      localizationsDelegates: const [GlobalWidgetsLocalizations.delegate],
      shortcuts: {...WidgetsApp.defaultShortcuts},
      actions: {...WidgetsApp.defaultActions},
      builder: (context, child) => AppSystemUI(child: child!),
    );
  }
}
