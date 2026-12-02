import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'package:open_maps_core/open_maps_core.dart';

import '../config/services.dart';
import 'mangrove_reviews.dart';

/// Lädt Bilder zu Mangroves Dateidienst hoch und gibt ihre öffentlichen
/// Adressen zurück.
///
/// Der Dienst nimmt bis zu fünf Dateien im Multipart-Feld `files` an und
/// antwortet mit den base64url-kodierten SHA-256-Hashes; die Adresse eines
/// Bildes ist `<Dateibasis>/<Hash>`. Bilder, die schon eine öffentliche
/// Adresse haben (etwa aus einer Mangrove-Bewertung übernommene), bleiben
/// unangetastet.
///
/// Die lokalen Bilder sind bereits beim Auswählen über ein Canvas neu
/// geschrieben worden; dabei sind alle Metadaten (EXIF, GPS, Kamera und
/// Aufnahmezeit) verloren gegangen. Was hier hochgeht, trägt nur Pixel.
class MangroveImageUploader {
  MangroveImageUploader({
    http.Client? client,
    Services? services,
    this.timeout = const Duration(seconds: 30),
  })  : _client = client ?? http.Client(),
        services = services ?? Services();

  final http.Client _client;
  final Services services;
  final Duration timeout;

  /// Lädt alle lokalen Bilder in einem Zug hoch. [images] behält seine
  /// Reihenfolge; nur `data:`-Einträge werden ersetzt.
  Future<List<ReviewImage>> uploadAll(List<ReviewImage> images) async {
    final local = <int, ReviewImage>{};
    for (var i = 0; i < images.length; i++) {
      if (images[i].isLocal) local[i] = images[i];
    }
    if (local.isEmpty) return images;

    final request = http.MultipartRequest('PUT', services.mangroveUpload());
    for (final image in local.values) {
      final bytes = _decodeDataUrl(image.src);
      if (bytes == null) {
        throw MangroveException('Ein Bild konnte nicht gelesen werden.');
      }
      request.files.add(
        http.MultipartFile.fromBytes(
          'files',
          bytes,
          filename: 'review-${request.files.length + 1}.jpg',
          contentType: MediaType('image', 'jpeg'),
        ),
      );
    }

    final streamed = await _client.send(request).timeout(timeout);
    final response = await http.Response.fromStream(streamed);
    if (response.statusCode != 200) {
      throw MangroveException(
        'Mangrove nimmt das Bild nicht an (${response.statusCode}).',
      );
    }

    final data = jsonDecode(utf8.decode(response.bodyBytes));
    final hashes = data is List ? data.whereType<String>().toList() : const [];
    if (hashes.length != local.length) {
      throw MangroveException('Mangrove hat die Bilder nicht bestätigt.');
    }

    final result = List<ReviewImage>.from(images);
    var index = 0;
    for (final entry in local.entries) {
      final hash = hashes[index++];
      if (!RegExp(r'^[A-Za-z0-9_-]+$').hasMatch(hash)) {
        throw MangroveException(
          'Mangrove hat eine ungültige Adresse geliefert.',
        );
      }
      result[entry.key] = ReviewImage(
        src: services.mangroveImage(hash),
        label: entry.value.label,
      );
    }
    return result;
  }

  static Uint8List? _decodeDataUrl(String src) {
    final comma = src.indexOf(',');
    if (comma < 0) return null;
    final header = src.substring(0, comma);
    if (!header.endsWith(';base64')) return null;
    try {
      return base64.decode(src.substring(comma + 1));
    } on FormatException {
      return null;
    }
  }
}
