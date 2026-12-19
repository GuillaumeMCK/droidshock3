part of 'bridge_cubit.dart';

enum BridgeStateEnum { none, setup, ready, connected, error }

final class BridgeState {
  const BridgeState._(this.type);

  const factory BridgeState.error(Object error, [StackTrace? stackTrace]) =
      BridgeError;

  final BridgeStateEnum type;

  static const none = BridgeState._(.none);
  static const setup = BridgeState._(.setup);
  static const ready = BridgeState._(.ready);
  static const connected = BridgeState._(.connected);
}

final class BridgeError extends BridgeState {
  const BridgeError(this.error, [this.stackTrace]) : super._(.error);

  final Object error;
  final StackTrace? stackTrace;
}
