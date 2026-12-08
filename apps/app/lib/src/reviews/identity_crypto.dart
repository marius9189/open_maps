import 'package:flutter/foundation.dart';
import 'package:open_maps_core/open_maps_core.dart';

/// KDF-Arbeit aus dem UI-Thread auslagern.
///
/// Auf nativen Apps läuft `IdentityVault.open`/`sealV2` in einem Isolate; im
/// Browser gibt es keine echten Isolates, dort bleibt es beim Hauptstrang.
/// `compute` überträgt die Daten als Kopie, deshalb reisen nur PKCS#8-Bytes
/// und einfache Werte – kein `ReviewIdentity`-Objekt.
Future<ReviewIdentity> openVault(
  Map<String, dynamic> vault,
  String passphrase, {
  required bool useIsolate,
}) async {
  if (!useIsolate || kIsWeb) {
    return IdentityVault.open(vault, passphrase);
  }
  final result = await compute(
    _openVaultInIsolate,
    <String, Object?>{
      'vault': vault,
      'passphrase': passphrase,
    },
  );
  if (result['ok'] == true) {
    return ReviewIdentity.fromPkcs8(result['pkcs8']! as List<int>);
  }
  throw VaultException(
    result['message'] as String? ?? 'Der Umschlag konnte nicht geöffnet werden.',
    wrongPassphrase: result['wrong'] == true,
  );
}

Future<Map<String, dynamic>> sealVaultV2({
  required ReviewIdentity identity,
  required String passphrase,
  required int memoryKiB,
  required int iterations,
  required int lanes,
  required bool useIsolate,
  DateTime? createdAt,
  String? nickname,
}) async {
  if (!useIsolate || kIsWeb) {
    return IdentityVault.sealV2(
      identity: identity,
      passphrase: passphrase,
      memoryKiB: memoryKiB,
      iterations: iterations,
      lanes: lanes,
      createdAt: createdAt,
      nickname: nickname,
    );
  }
  final result = await compute(
    _sealV2InIsolate,
    <String, Object?>{
      'pkcs8': identity.toPkcs8(),
      'passphrase': passphrase,
      'memoryKiB': memoryKiB,
      'iterations': iterations,
      'lanes': lanes,
      'createdAt': createdAt?.toUtc().toIso8601String(),
      'nickname': nickname,
    },
  );
  if (result['ok'] == true) {
    return (result['vault']! as Map).cast<String, dynamic>();
  }
  throw VaultException(
    result['message'] as String? ?? 'Der Umschlag konnte nicht gebaut werden.',
  );
}

Map<String, Object?> _openVaultInIsolate(Map<String, Object?> request) {
  try {
    final vault = (request['vault']! as Map).cast<String, dynamic>();
    final identity = IdentityVault.open(vault, request['passphrase']! as String);
    return <String, Object?>{
      'ok': true,
      'pkcs8': identity.toPkcs8(),
    };
  } on VaultException catch (error) {
    return <String, Object?>{
      'ok': false,
      'message': error.message,
      'wrong': error.wrongPassphrase,
    };
  } catch (error) {
    return <String, Object?>{
      'ok': false,
      'message': '$error',
      'wrong': false,
    };
  }
}

Map<String, Object?> _sealV2InIsolate(Map<String, Object?> request) {
  try {
    final identity = ReviewIdentity.fromPkcs8(request['pkcs8']! as List<int>);
    final rawCreatedAt = request['createdAt'] as String?;
    final vault = IdentityVault.sealV2(
      identity: identity,
      passphrase: request['passphrase']! as String,
      memoryKiB: request['memoryKiB']! as int,
      iterations: request['iterations']! as int,
      lanes: request['lanes']! as int,
      createdAt:
          rawCreatedAt == null ? null : DateTime.tryParse(rawCreatedAt),
      nickname: request['nickname'] as String?,
    );
    return <String, Object?>{
      'ok': true,
      'vault': vault,
    };
  } on VaultException catch (error) {
    return <String, Object?>{
      'ok': false,
      'message': error.message,
    };
  } catch (error) {
    return <String, Object?>{
      'ok': false,
      'message': '$error',
    };
  }
}
