import 'package:bridge_client/bridge_client.dart' as client;

import '/bridge/bridge_cubit.dart';
import '/common/common.dart';

part 'bootstrap_state.dart';

/// Starts the app: waits for root, then starts the bridge and connects to it.
class BootstrapCubit extends Cubit<BootstrapState> {
  BootstrapCubit(this._bridge, {this._hasRoot = client.hasRoot})
    : super(const BootstrapNeedsRoot());

  final BridgeCubit _bridge;
  final Future<bool> Function() _hasRoot;

  /// Starts the bridge if the app has root by now. Checks may overlap, as
  /// `su` can hang until the root manager answers: the first to pass counts.
  Future<void> checkRoot() async {
    if (state is! BootstrapNeedsRoot) return;
    final bool hasRoot = await _hasRoot();
    if (!hasRoot || isClosed || state is! BootstrapNeedsRoot) return;

    emit(const BootstrapLoading());
    await _bridge.setup();
    await _bridge.connect();
    emit(switch (_bridge.state) {
      BridgeError(:final error, :final stackTrace) => BootstrapError(
        error,
        stackTrace,
      ),
      _ => const BootstrapLoaded(),
    });
  }
}
