import 'package:flutter/material.dart';
import 'package:open_maps_core/open_maps_core.dart';

import '../storage/backup_files.dart';
import '../storage/user_data_crypto.dart';
import '../widgets/progress_dialog.dart';
import 'passphrase_dialog.dart';
import 'review_identity_store.dart';

/// Schreibt alle IDs in eine gemeinsame Datei: dieselbe Hülle wie der
/// Datenexport, aber ohne Orte und Listen. So kann das Wiederherstellen keine
/// Ortsdaten überschreiben.
///
/// Gibt `true` zurück, wenn die Datei geschrieben und der Sicherungsstand
/// gesetzt wurde. Der Aufrufer behandelt Fehler und zeigt sie an.
Future<bool> writeIdentitiesBackup(
  BuildContext context, {
  required ReviewIdentityStore identity,
  required BackupFiles files,
  required String title,
  required String body,
  required String confirmLabel,
  required String progressMessage,
  required String rejectedMessage,
}) async {
  if (!identity.hasIdentity) return false;
  final passphrase = await askPassphrase(
    context,
    title: title,
    body: body,
    create: true,
    confirmLabel: confirmLabel,
  );
  if (passphrase == null) return false;

  final document = UserDataDocument(
    exportedAt: DateTime.now().toUtc(),
    includeSettings: false,
    identities: identity.exportVaults(),
  );
  final text = await runWithProgress(
    context,
    message: progressMessage,
    action: () => encodeUserData(
      document,
      passphrase: passphrase,
      useIsolate: identity.useIsolate,
    ),
  );
  final day = DateTime.now().toUtc().toIso8601String().split('T').first;
  final name = 'mangrove-ids-$day.json';
  if (!files.save(name, text)) {
    throw UserDataException(rejectedMessage);
  }
  await identity.markAllBackedUp();
  return true;
}
