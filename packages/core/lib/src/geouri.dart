/// Geo-URI nach RFC 5870, wie Mangrove sie als Subjekt benutzt:
/// `geo:52.370000,9.730000?q=B%C3%A4ckerei&u=25`.
///
/// Mangrove parst die Zusätze als Query-String, nicht als Matrix-Parameter –
/// mit `;u=25` antwortet der Server mit 400.
class GeoUri {
  const GeoUri({
    required this.lat,
    required this.lon,
    this.radius = 25,
    this.query,
  });

  final double lat;
  final double lon;
  final int radius;
  final String? query;

  String build() {
    final buffer = StringBuffer('geo:')
      ..write(_coord(lat))
      ..write(',')
      ..write(_coord(lon));
    final params = <String>[];
    final q = query?.trim();
    if (q != null && q.isNotEmpty) {
      params.add('q=${Uri.encodeComponent(q)}');
    }
    if (radius > 0) params.add('u=$radius');
    if (params.isNotEmpty) buffer.write('?${params.join('&')}');
    return buffer.toString();
  }

  /// Nimmt `geo:...` oder den Teil nach dem Schema. Versteht `?q=&u=` und
  /// die ältere `;u=`-Schreibweise.
  static GeoUri? tryParse(String value) {
    final raw = value.startsWith('geo:') ? value.substring(4) : value;
    final split = raw.split(RegExp(r'[?]'));
    final head = split.first;
    final tail = split.length > 1 ? split.sublist(1).join('?') : '';
    final coords = head.split(';').first.split(',');
    if (coords.length != 2) return null;
    final lat = double.tryParse(coords[0]);
    final lon = double.tryParse(coords[1]);
    if (lat == null || lon == null) return null;

    var radius = 25;
    String? query;
    final params = <String>[
      if (head.contains(';')) ...head.split(';').skip(1),
      ...tail.split('&').where((p) => p.isNotEmpty),
    ];
    for (final part in params) {
      final idx = part.indexOf('=');
      if (idx <= 0) continue;
      final key = part.substring(0, idx);
      final val = part.substring(idx + 1);
      if (key == 'u') {
        radius = int.tryParse(val) ?? radius;
      } else if (key == 'q') {
        try {
          query = Uri.decodeComponent(val);
        } catch (_) {
          // Ein kaputtes Prozent-Escape kommt aus fremden Daten; es darf die
          // Liste nicht mitreißen. Der Rohwert bleibt lesbar.
          query = val;
        }
      }
    }
    return GeoUri(lat: lat, lon: lon, radius: radius, query: query);
  }

  static String _coord(double v) {
    final s = v.toStringAsFixed(6);
    return s.replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '');
  }

  @override
  String toString() => build();
}
