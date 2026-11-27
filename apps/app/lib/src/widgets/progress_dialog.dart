import 'dart:async';

import 'package:flutter/material.dart';

/// Zeigt einen nicht abbrechbaren Fortschrittsdialog, lässt ihn zeichnen und
/// führt dann [action] aus.
///
/// Die Schlüsselableitung (PBKDF2) rechnet auf dem Hauptstrang. Ohne diesen
/// Dialog sähe es sekundenlang so aus, als sei die App hängen geblieben. Der
/// Ring animiert währenddessen nicht weiter – sichtbar ist er trotzdem, und
/// der Text sagt, was gerade passiert.
Future<T> runWithProgress<T>(
  BuildContext context, {
  required String message,
  required FutureOr<T> Function() action,
}) async {
  final navigator = Navigator.of(context, rootNavigator: true);
  unawaited(
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => PopScope(
        canPop: false,
        child: AlertDialog(
          constraints: const BoxConstraints(maxWidth: 380),
          content: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(strokeWidth: 3),
              ),
              const SizedBox(width: 16),
              Flexible(child: Text(message)),
            ],
          ),
        ),
      ),
    ),
  );
  // Erst den Frame mit dem Dialog zeichnen, dann die blockierende Arbeit.
  await WidgetsBinding.instance.endOfFrame;
  try {
    return await action();
  } finally {
    if (navigator.mounted) navigator.pop();
  }
}
