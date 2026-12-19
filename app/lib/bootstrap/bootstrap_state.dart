part of 'bootstrap_cubit.dart';

sealed class BootstrapState {
  const BootstrapState();
}

/// Waiting for the user to allow root.
final class BootstrapNeedsRoot extends BootstrapState {
  const BootstrapNeedsRoot();
}

/// Starting the bridge.
final class BootstrapLoading extends BootstrapState {
  const BootstrapLoading();
}

final class BootstrapLoaded extends BootstrapState {
  const BootstrapLoaded();
}

final class BootstrapError extends BootstrapState {
  const BootstrapError(this.error, [this.stackTrace]);

  final Object error;
  final StackTrace? stackTrace;
}
