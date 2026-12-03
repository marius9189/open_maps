import '../repo/search_provider.dart' show normalizeSearchText;

/// Ob zwei Namen wahrscheinlich dieselbe Stelle meinen: gleich, oder der eine
/// ist eine Wort-Teilmenge des anderen („REWE" / „REWE City", „dm" /
/// „dm-drogerie markt").
///
/// Nur für die Frage gedacht, ob eine vorhandene Bewertung zu demselben Ort
/// gehört. **Nicht** für die Kartenebene: dort trennt ein anderer Name bewusst
/// den alten vom neuen Betrieb (`reviewPointsOf`).
bool namesLikelySamePlace(String a, String b) {
  final left = normalizeSearchText(a);
  final right = normalizeSearchText(b);
  if (left.isEmpty || right.isEmpty) return false;
  if (left == right) return true;
  final leftWords = left.split(' ');
  final rightWords = right.split(' ');
  return leftWords.every(rightWords.contains) ||
      rightWords.every(leftWords.contains);
}
