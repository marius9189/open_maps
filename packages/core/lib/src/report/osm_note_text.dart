import '../model/category.dart';
import '../model/poi_report.dart';

/// Baut den Text, der als OSM-Notiz rausgeht.
///
/// Flutter-frei und ohne Netz, damit die Formulierungen prüfbar sind: eine
/// Notiz ist öffentlich, nicht zurücknehmbar und für Mapper gedacht. Sie nennt
/// deshalb immer, worum es geht, welches Objekt gemeint ist (falls bekannt) und
/// wo es liegt – nie Namen, Kennungen oder Gerätedaten des Meldenden.
class OsmNoteText {
  OsmNoteText._();

  /// Obergrenze, damit eine Meldung eine Notiz bleibt und kein Aufsatz wird.
  static const maxLength = 1200;

  static String build(PoiReport report, {required String locale}) {
    final de = locale != 'en';
    final lines = <String>[];

    if (report.kind == PoiReportKind.newPlace) {
      lines.add(de
          ? 'Neuer Ort, gemeldet über eine Karten-App:'
          : 'New place, reported from a map app:');
    } else {
      lines.add(de
          ? 'Korrektur an einem Ort, gemeldet über eine Karten-App:'
          : 'Correction to a place, reported from a map app:');
    }

    lines.add('${de ? 'Ort' : 'Place'}: ${_clean(report.title, 120)}');
    // Nur eine vollständige Kennung nennt das Objekt eindeutig. Der Kachel-Layer
    // liefert teils nur eine Zahl ohne Node/Way/Relation – die bleibt weg,
    // statt einen Mapper in die Irre zu schicken.
    final ref = report.osmRef;
    if (ref != null &&
        RegExp(r'^osm:(node|way|relation)/\d+$').hasMatch(ref)) {
      lines.add('OSM: ${ref.replaceFirst('osm:', '')}');
    }
    lines.add('${de ? 'Position' : 'Position'}: '
        '${report.point.lat.toStringAsFixed(5)}, '
        '${report.point.lon.toStringAsFixed(5)}');

    if (report.kind == PoiReportKind.newPlace) {
      final tag = osmTagsForCategory(report.categoryId ?? '');
      if (tag.isNotEmpty) {
        lines.add('${de ? 'Kategorie' : 'Category'}: ${tag.first}');
      } else if (report.categoryId != null && report.categoryId!.isNotEmpty) {
        lines.add(de
            ? 'Kategorie: ${report.categoryId}'
            : 'Category: ${report.categoryId}');
      }
      final attributes = report.attributes ?? const {};
      for (final key in _attributeOrder) {
        final value = attributes[key];
        if (value == null || value.trim().isEmpty) continue;
        lines.add('${_attributeLabel(key, de)}: ${_clean(value, 300)}');
      }
    } else {
      final reason = _reason(report.kind, de);
      if (reason != null) lines.add('${de ? 'Grund' : 'Reason'}: $reason');
    }

    if (report.newValue != null && report.newValue!.trim().isNotEmpty) {
      lines.add('${_valueLabel(report.kind, de)}: '
          '${_clean(report.newValue!, 300)}');
    }
    if (report.message != null && report.message!.trim().isNotEmpty) {
      lines.add('${de ? 'Hinweis' : 'Note'}: '
          '${_clean(report.message!, 600)}');
    }

    final text = lines.join('\n');
    return text.length <= maxLength ? text : text.substring(0, maxLength);
  }

  /// Reihenfolge der Zeilen für eine Neuanlage; nur ausgefüllte erscheinen.
  static const _attributeOrder = [
    'addr',
    'website',
    'phone',
    'opening_hours',
  ];

  static String _attributeLabel(String key, bool de) => switch (key) {
        'addr' => de ? 'Adresse' : 'Address',
        'website' => de ? 'Website' : 'Website',
        'phone' => de ? 'Telefon' : 'Phone',
        'opening_hours' => de ? 'Öffnungszeiten' : 'Opening hours',
        _ => key,
      };

  static String? _reason(PoiReportKind kind, bool de) => switch (kind) {
        PoiReportKind.closed =>
          de ? 'geschlossen oder nicht mehr vorhanden' : 'closed or gone',
        PoiReportKind.moved => de ? 'umgezogen' : 'moved',
        PoiReportKind.hours =>
          de ? 'Öffnungszeiten stimmen nicht' : 'opening hours are wrong',
        PoiReportKind.name => de ? 'Name stimmt nicht' : 'name is wrong',
        PoiReportKind.address =>
          de ? 'Adresse stimmt nicht' : 'address is wrong',
        PoiReportKind.duplicate =>
          de ? 'doppelt vorhanden' : 'duplicate',
        PoiReportKind.other => de ? 'Angaben stimmen nicht' : 'details wrong',
        PoiReportKind.newPlace => null,
      };

  static String _valueLabel(PoiReportKind kind, bool de) => switch (kind) {
        PoiReportKind.moved =>
          de ? 'Neue Adresse oder Position' : 'New address or position',
        PoiReportKind.hours =>
          de ? 'Neue Öffnungszeiten' : 'New opening hours',
        PoiReportKind.name => de ? 'Neuer Name' : 'New name',
        PoiReportKind.address => de ? 'Neue Adresse' : 'New address',
        _ => de ? 'Angabe' : 'Value',
      };

  /// Zeilenumbrüche, Steuer- und Richtungszeichen raus: der Text geht in eine
  /// fremde Oberfläche. Zero-Width- und Bidi-Zeichen könnten den sichtbaren
  /// Text verdrehen; in einer öffentlichen Notiz haben sie nichts zu suchen.
  static String _clean(String value, int maxLength) {
    final single = value
        .replaceAll(
          RegExp(
            r'[\u0000-\u001f\u007f\u200b-\u200f\u202a-\u202e\u2066-\u2069\ufeff]+',
          ),
          ' ',
        )
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    return single.length <= maxLength
        ? single
        : '${single.substring(0, maxLength - 1)}…';
  }
}
