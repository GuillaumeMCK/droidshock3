import 'package:bridge_client/bridge_client.dart';
import 'package:hydrated_bloc/hydrated_bloc.dart';
import 'package:path_provider/path_provider.dart';

import '/app/app_widget.dart';
import '/bootstrap/bootstrap_cubit.dart';
import '/bridge/bridge_cubit.dart';
import '/common/common.dart';
import '/gamepad/gamepad_profiles_cubit.dart';
import '/gamepad/gamepads_cubit.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final bridge = BridgeProcess((await getTemporaryDirectory()).path);

  HydratedBloc.storage = await HydratedStorage.build(
    storageDirectory: HydratedStorageDirectory(
      (await getApplicationSupportDirectory()).path,
    ),
  );

  runApp(
    MultiBlocProvider(
      providers: [
        BlocProvider(create: (context) => BridgeCubit(bridge)),
        BlocProvider(
          create: (context) =>
              BootstrapCubit(context.read<BridgeCubit>())..checkRoot(),
        ),
        BlocProvider(create: (context) => GamepadProfilesCubit()),
        BlocProvider(
          create: (context) =>
              GamepadsCubit(context.read<GamepadProfilesCubit>()),
        ),
      ],
      child: const AppWidget(),
    ),
  );
}
