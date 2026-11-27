import 'package:flutter/material.dart';

/// Lädt einen Wert und zeigt währenddessen einen dünnen Fortschrittsbalken.
///
/// Leer heißt nichts anzeigen: `null` immer, sonst was [isEmpty] sagt. Fehler
/// der Quelle führen zu `null` und damit zu keinem Abschnitt – so verhalten
/// sich Info- und Wikipedia-Block gleich.
class AsyncSection<T extends Object> extends StatefulWidget {
  const AsyncSection({
    super.key,
    required this.request,
    required this.load,
    required this.builder,
    this.isEmpty,
  });

  /// Vergleichswert: ändert er sich, wird neu geladen (Records vergleichen
  /// ihre Felder).
  final Object? request;

  final Future<T?> Function() load;
  final Widget Function(BuildContext context, T value) builder;

  /// Ob der geladene Wert nichts zu zeigen hat.
  final bool Function(T value)? isEmpty;

  @override
  State<AsyncSection<T>> createState() => _AsyncSectionState<T>();
}

class _AsyncSectionState<T extends Object> extends State<AsyncSection<T>> {
  late Future<T?> _future;

  @override
  void initState() {
    super.initState();
    _future = widget.load();
  }

  @override
  void didUpdateWidget(covariant AsyncSection<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.request != widget.request) _future = widget.load();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<T?>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: LinearProgressIndicator(minHeight: 2),
          );
        }
        final value = snapshot.data;
        if (value == null) return const SizedBox.shrink();
        if (widget.isEmpty?.call(value) ?? false) {
          return const SizedBox.shrink();
        }
        return widget.builder(context, value);
      },
    );
  }
}
