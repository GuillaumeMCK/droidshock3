import 'package:flutter/services.dart';

import '/common/common.dart';

/// Full screen; in portrait, but on tablets, where Android may ignore it.
class AppSystemUI extends HookWidget {
  const AppSystemUI({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final lifecycle = useAppLifecycleState();
    MediaQuery.sizeOf(context); // Builds again when the display changes.
    final display = View.of(context).display;
    final isTablet =
        display.size.shortestSide / display.devicePixelRatio >= 600;
    useEffect(() {
      SystemChrome.setEnabledSystemUIMode(.immersiveSticky);
      SystemChrome.setPreferredOrientations(isTablet ? [] : [.portraitUp]);
      return null;
    }, [lifecycle, isTablet]);

    final ShadThemeData(:colorScheme, :brightness) = context.theme;
    final Brightness fgBrightness = brightness == .dark ? .light : .dark;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: WidgetStateColor.transparent,
        systemNavigationBarColor: WidgetStateColor.transparent,
        systemNavigationBarDividerColor: WidgetStateColor.transparent,
        statusBarBrightness: fgBrightness,
        statusBarIconBrightness: fgBrightness,
        systemNavigationBarIconBrightness: fgBrightness,
        systemNavigationBarContrastEnforced: false,
        systemStatusBarContrastEnforced: false,
      ),
      child: child,
    );
  }
}
