import 'package:flutter/material.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:http/http.dart' as http;
import 'package:open_maps_core/open_maps_core.dart';

import 'src/app.dart';
import 'src/app_state.dart';
import 'src/config/services.dart';
import 'src/osm/osm_auth.dart';
import 'src/osm/osm_redirect_stub.dart'
    if (dart.library.js_interop) 'src/osm/osm_redirect_web.dart';
import 'src/poi/nominatim_poi_details.dart';
import 'src/reports/osm_notes.dart';
import 'src/reports/poi_report_store.dart';
import 'src/reviews/mangrove_reviews.dart';
import 'src/reviews/mangrove_summaries.dart';
import 'src/reviews/published_review_store.dart';
import 'src/reviews/review_identity_store.dart';
import 'src/sync/sync_controller.dart';
import 'src/sync/webdav_client.dart';
import 'src/wiki/wikipedia_source.dart';
import 'src/search/photon_category_search.dart';
import 'src/search/photon_search.dart';
import 'src/search/overpass_category_search.dart';
import 'src/search/poi_archive.dart';
import 'src/storage/profile_loader.dart';
import 'src/storage/sembast_store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting();

  final store = await SembastPlaceStore.open();
  final profile = await loadProviderProfile('assets/providers/openfreemap.json');

  // Alle fremden Dienste auf einmal; `--dart-define` schaltet um (README).
  final services = Services.fromEnvironment();

  // Ohne `--dart-define=OSM_CLIENT_ID` und `OSM_REDIRECT_URI` bleibt die
  // Anmeldung aus; Meldungen gehen dann anonym raus (siehe README).
  late final OsmAuth osm;
  osm = OsmAuth(
    settings: store,
    services: services,
    config: OsmAuthConfig.fromEnvironment(),
  );

  final state = AppState(
    store: store,
    profile: profile,
    services: services,
    search: PhotonSearch(services: services),
    // Vorberechnete Datei, dann Overpass (nur mit eigenem Endpunkt), sonst
    // Photons Kategoriefilter – der weltweit funktioniert.
    categorySearch: PoiFileCategorySearch(
      fallback: OverpassCategorySearch(
        services: services,
        fallback: PhotonCategorySearch(services: services),
      ),
    ),
    reviews: MangroveReviewSource(services: services),
    details: NominatimPoiDetailsSource(services: services),
    summaries: MangroveReviewSummarySource(services: services),
    wiki: WikipediaSource(services: services),
    settings: store,
    identity: ReviewIdentityStore(store, useIsolate: true),
    published: PublishedReviewStore(store),
    reports: PoiReportStore(
      store,
      sink: OsmNotes(services: services, token: () => osm.token),
    ),
    osm: osm,
  );
  await state.init();

  // Der Abgleich läuft neben der App: der Schalter in den Einstellungen
  // entscheidet, ob er nach Änderungen von selbst anspringt. Im Browser gibt
  // es ihn nicht – dort blockt CORS den WebDAV-Zugriff; Export/Import bleibt.
  SyncController? sync;
  if (syncSupported) {
    sync = SyncController(
      state: state,
      settings: store,
      client: WebDavClient(http.Client()),
    );
    await sync.load();
    state.addListener(sync.onAppChanged);
  }

  // Rücksprung aus der OSM-Anmeldung: `?code=…&state=…` noch vor dem ersten
  // Frame einlösen, damit die Oberfläche den angemeldeten Zustand zeigt.
  if (osm.isConfigured) {
    final signedIn = await osm.handleRedirect();
    if (signedIn) cleanOsmRedirect();
  }

  // Vorübergehender Prüfpunkt: ?demo=1 legt einen Ort an, damit sich die
  // eigene Ebene ohne Klick prüfen lässt.
  if (Uri.base.queryParameters['demo'] == '1' &&
      (await store.all()).isEmpty) {
    await store.save(
      Place.create(
        lat: 52.3759,
        lon: 9.732,
        name: 'Testort',
        categoryId: 'cafe',
      ).copyWith(myRating: 4),
    );
  }

  runApp(OpenMapsApp(state: state, sync: sync));
}
