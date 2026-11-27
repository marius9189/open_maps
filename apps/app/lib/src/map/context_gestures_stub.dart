/// Plattformneutraler Einstiegspunkt. Auf Web ersetzt durch
/// `context_gestures_web.dart`.
void Function() installContextGestures({
  required bool Function() isActive,
  required void Function(double x, double y) onPoint,
  bool Function(double x, double y)? isOverPanel,
}) =>
    () {};
