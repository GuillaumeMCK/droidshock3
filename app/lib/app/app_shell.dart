import 'package:auto_route/auto_route.dart';
import 'package:provider/provider.dart';

import '/common/common.dart';

typedef AppSize = Size;

@RoutePage()
class AppShellPage extends StatelessWidget {
  const AppShellPage({super.key});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) => Provider<AppSize>.value(
        value: Size(constraints.maxWidth, constraints.maxHeight),
        child: FocusScope(
          child: ColoredBox(
            color: context.colorScheme.background,
            child: AutoRouter(clipBehavior: .none),
          ),
        ),
      ),
    );
  }
}
