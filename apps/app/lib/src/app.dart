import 'package:flutter/material.dart';

import '../l10n/generated/app_localizations.dart';
import 'app_state.dart';
import 'language.dart';
import 'map/map_page.dart';
import 'map/map_pointer.dart';
import 'sync/sync_controller.dart';
import 'web/page_language_stub.dart'
    if (dart.library.js_interop) 'web/page_language_web.dart';

class OpenMapsApp extends StatelessWidget {
  const OpenMapsApp({super.key, required this.state, this.sync});

  final AppState state;
  final SyncController? sync;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: state,
      builder: (context, _) {
        return MaterialApp(
          onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
          debugShowCheckedModeBanner: false,
          // Die Karte ist ein HTML-Element unter der Flutter-Ebene: solange ein
          // Blatt oder Dialog darüber liegt, bekommt sie keine Zeigerereignisse.
          navigatorObservers: [mapPointerObserver],
          locale: state.locale,
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          builder: (context, child) {
            // Hier steht die aufgelöste Sprache fest – auch wenn die
            // Einstellung der Systemsprache folgt. Erst damit sie auch für die
            // Quellen (Suche, Wikipedia, Adressen) und das HTML-Dokument.
            final locale = Localizations.localeOf(context);
            Language.setFrom(locale);
            setPageLanguage(locale.languageCode);
            return child ?? const SizedBox.shrink();
          },
          theme: ThemeData(
            useMaterial3: true,
            colorScheme: ColorScheme.fromSeed(
              seedColor: const Color(0xFF0F766E),
            ),
          ),
          home: MapPage(state: state, sync: sync),
        );
      },
    );
  }
}
