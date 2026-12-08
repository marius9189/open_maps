import 'package:flutter/foundation.dart';
import 'package:open_maps_core/open_maps_core.dart';

/// Datenexport und -import mit Passphrase.
///
/// Die teure Schlüsselableitung (PBKDF2) läuft auf nativen Apps in einem
/// Isolate; der UI-Thread bleibt frei. Im Browser gibt es keine echten
/// Isolates, dort bleibt es beim Hauptstrang. Übertragen wird das Dokument als
/// JSON – nur einfache Werte, keine Flutter- oder Datenbankobjekte.
Future<String> encodeUserData(
  UserDataDocument document, {
  String? passphrase,
  required bool useIsolate,
}) async {
  if (passphrase == null) return UserDataFile.encode(document);
  if (!useIsolate || kIsWeb) {
    return UserDataFile.encode(document, passphrase: passphrase);
  }
  final result = await compute(
    _encodeInIsolate,
    <String, Object?>{
      'document': document.toJson(),
      'passphrase': passphrase,
    },
  );
  if (result['ok'] == true) return result['text']! as String;
  throw UserDataException(
    result['message'] as String? ?? 'Der Export konnte nicht verschlüsselt werden.',
  );
}

Future<UserDataDocument> decodeUserData(
  String text, {
  String? passphrase,
  required bool useIsolate,
}) async {
  if (passphrase == null || !useIsolate || kIsWeb) {
    return UserDataFile.decode(text, passphrase: passphrase);
  }
  final result = await compute(
    _decodeInIsolate,
    <String, Object?>{
      'text': text,
      'passphrase': passphrase,
    },
  );
  if (result['ok'] == true) {
    final document = UserDataDocument.tryFromJson(result['document']);
    if (document != null) {
      final rejected = result['rejected'];
      if (rejected is int && rejected > 0) {
        return UserDataDocument(
          exportedAt: document.exportedAt,
          places: document.places,
          lists: document.lists,
          reports: document.reports,
          settings: document.settings,
          includeSettings: document.includeSettings,
          identities: document.identities,
          rejectedIdentities: rejected,
        );
      }
      return document;
    }
  }
  throw UserDataException(
    result['message'] as String? ?? 'Der Import konnte nicht entschlüsselt werden.',
  );
}

Map<String, Object?> _encodeInIsolate(Map<String, Object?> request) {
  try {
    final document = UserDataDocument.tryFromJson(request['document']);
    if (document == null) {
      return <String, Object?>{
        'ok': false,
        'message': 'Der Datenbestand ist unbrauchbar.',
      };
    }
    final text = UserDataFile.encode(
      document,
      passphrase: request['passphrase']! as String,
    );
    return <String, Object?>{'ok': true, 'text': text};
  } on UserDataException catch (error) {
    return <String, Object?>{'ok': false, 'message': error.message};
  } catch (error) {
    return <String, Object?>{'ok': false, 'message': '$error'};
  }
}

Map<String, Object?> _decodeInIsolate(Map<String, Object?> request) {
  try {
    final document = UserDataFile.decode(
      request['text']! as String,
      passphrase: request['passphrase']! as String,
    );
    return <String, Object?>{
      'ok': true,
      'document': document.toJson(),
      'rejected': document.rejectedIdentities,
    };
  } on UserDataException catch (error) {
    return <String, Object?>{'ok': false, 'message': error.message};
  } catch (error) {
    return <String, Object?>{'ok': false, 'message': '$error'};
  }
}
