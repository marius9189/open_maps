import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

const backupFilesSupported = true;

/// Reicht [text] als Datei [name] zum Herunterladen heraus.
///
/// Gibt `true` zurück, wenn der Browser den Download angenommen hat. Mehr lässt
/// sich von hier aus nicht zusagen: ob die Datei wirklich im Download-Ordner
/// landet, entscheidet der Browser allein, und er sagt es nicht. Erkannt wird
/// nur, was sofort auffällt – ein fehlgeschlagener Blob oder ein Fehler beim
/// Klick.
bool saveBackupFile(String name, String text) {
  try {
    final bytes = Uint8List.fromList(utf8.encode(text));
    final blob = web.Blob(
      [bytes.toJS].toJS,
      web.BlobPropertyBag(type: 'application/json'),
    );
    final url = web.URL.createObjectURL(blob);
    if (url.isEmpty) return false;

    final anchor = web.document.createElement('a') as web.HTMLAnchorElement;
    anchor
      ..href = url
      ..download = name;
    // Der Anker muss im Dokument hängen: Safari ignoriert den Klick auf ein
    // Element außerhalb des DOM.
    final body = web.document.body;
    if (body == null) {
      web.URL.revokeObjectURL(url);
      return false;
    }
    body.append(anchor);
    anchor.click();
    anchor.remove();
    // Erst freigeben, wenn der Download wirklich angestoßen ist.
    Future<void>.delayed(
      const Duration(minutes: 1),
      () => web.URL.revokeObjectURL(url),
    );
    return true;
  } catch (_) {
    return false;
  }
}

/// Öffnet den Dateidialog und gibt den Inhalt zurück; `null`, wenn nichts
/// gewählt wurde. Der Dialog meldet sein Schließen (`cancel`), wo der Browser
/// das kann; sonst bleibt das Future offen, bis etwas gewählt wird – die
/// Oberfläche bietet deshalb daneben ein Abbrechen an.
Future<String?> pickBackupFile({Future<void>? abort}) {
  final completer = Completer<String?>();
  final input = web.document.createElement('input') as web.HTMLInputElement
    ..type = 'file';
  // Bewusst ohne `accept`: `.mangrove-id` ist kein bekannter Dateityp. Windows
  // blendet die Datei deshalb in den Typfiltern aus, und iOS macht sie im
  // Dateidialog nicht einmal antippbar, sobald `accept` gesetzt ist. Was keine
  // Sicherung ist, weist `ReviewIdentityStore.importBackup` ohnehin ab.

  void finish(String? value) {
    input.remove();
    if (!completer.isCompleted) completer.complete(value);
  }

  input.onchange = ((web.Event _) {
    final files = input.files;
    final file = (files == null || files.length == 0) ? null : files.item(0);
    if (file == null) {
      finish(null);
      return;
    }
    final reader = web.FileReader();
    reader.onload = ((web.Event _) {
      final result = reader.result;
      finish(result == null ? null : result.dartify() as String);
    }).toJS;
    reader.onerror = ((web.Event _) => finish(null)).toJS;
    reader.readAsText(file);
  }).toJS;

  // Schließen des Dialogs ohne Auswahl.
  input.oncancel = ((web.Event _) => finish(null)).toJS;

  final body = web.document.body;
  if (body == null) return Future<String?>.value();
  body.append(input);
  input.click();
  // Das Abbrechen der Oberfläche nimmt den `<input>` mit: sonst bleibt ein
  // `change`-Handler im Dokument, der später gegen ein geschlossenes Blatt
  // auflöst.
  abort?.then((_) => finish(null));
  return completer.future;
}
