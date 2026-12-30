import 'package:material_ui/material_ui.dart';

/// Runs [action]. If it fails, reports the error, shows [failureMessage],
/// calls [onError] and returns null.
Future<T?> tryOrTell<T>(
  BuildContext context,
  Future<T> Function() action,
  String failureMessage, {
  VoidCallback? onError,
}) async {
  final messenger = ScaffoldMessenger.of(context);
  try {
    return await action();
  } catch (error, stackTrace) {
    reportError(error, stackTrace);
    messenger.showSnackBar(SnackBar(content: Text(failureMessage)));
    onError?.call();
    return null;
  }
}

void reportError(Object error, StackTrace stackTrace) =>
    FlutterError.reportError(
      FlutterErrorDetails(exception: error, stack: stackTrace),
    );
