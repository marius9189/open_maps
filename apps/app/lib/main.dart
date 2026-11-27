import 'package:flutter/material.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:open_maps_core/open_maps_core.dart';

import 'src/app.dart';
import 'src/app_state.dart';
import 'src/poi/nominatim_poi_details.dart';
import 'src/reviews/mangrove_reviews.dart';
import 'src/reviews/mangrove_summaries.dart';
import 'src/reviews/published_review_store.dart';
import 'src/reviews/review_identity_store.dart';
import 'src/wiki/wikipedia_source.dart';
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

  final state = AppState(
    store: store,
    profile: profile,
    search: PhotonSearch(),
    // Ohne Endpunkt fragt der Rückfall keinen Server; die Suche fällt dann
    // auf Photon zurück. Einen geprüften Overpass-Endpunkt hier eintragen,
    // sobald einer feststeht (siehe docs/plan-private.md).
    categorySearch: PoiFileCategorySearch(fallback: OverpassCategorySearch()),
    reviews: MangroveReviewSource(),
    details: NominatimPoiDetailsSource(),
    summaries: MangroveReviewSummarySource(),
    wiki: WikipediaSource(),
    settings: store,
    identity: ReviewIdentityStore(store),
    published: PublishedReviewStore(store),
  );
  await state.init();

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

  runApp(OpenMapsApp(state: state));
}
