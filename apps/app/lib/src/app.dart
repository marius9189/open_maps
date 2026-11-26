import 'package:flutter/material.dart';

import '../l10n/generated/app_localizations.dart';
import 'app_state.dart';
import 'map/map_page.dart';
import 'web/page_language_stub.dart'
    if (dart.library.js_interop) 'web/page_language_web.dart';

class OpenMapsApp extends StatelessWidget {
  const OpenMapsApp({super.key, required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: state,
      builder: (context, _) {
        return MaterialApp(
          onGenerateTitle: (context) {
            setPageLanguage(Localizations.localeOf(context).languageCode);
            return AppLocalizations.of(context).appTitle;
          },
          debugShowCheckedModeBanner: false,
          locale: state.locale,
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          theme: ThemeData(
            useMaterial3: true,
            colorScheme: ColorScheme.fromSeed(
              seedColor: const Color(0xFF0F766E),
            ),
          ),
          home: MapPage(state: state),
        );
      },
    );
  }
}
