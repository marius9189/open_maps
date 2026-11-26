import 'package:open_maps_core/open_maps_core.dart';

import '../l10n/generated/app_localizations.dart';

/// Sichtbarer Name einer gespeicherten Kategorie. Die ID bleibt der Wert in
/// der Datenbank; nur diese ?bersetzung ?ndert sich mit der Sprache.
String categoryName(AppLocalizations l10n, String? id) {
  return switch (id) {
    'bakery' => l10n.categoryBakery,
    'cafe' => l10n.categoryCafe,
    'restaurant' => l10n.categoryRestaurant,
    'bar' => l10n.categoryBar,
    'pub' => l10n.categoryPub,
    'fast_food' => l10n.categoryFastFood,
    'ice_cream' => l10n.categoryIceCream,
    'biergarten' => l10n.categoryBiergarten,
    'supermarket' => l10n.categorySupermarket,
    'convenience' => l10n.categoryConvenience,
    'greengrocer' => l10n.categoryGreengrocer,
    'butcher' => l10n.categoryButcher,
    'marketplace' => l10n.categoryMarketplace,
    'clothes' => l10n.categoryClothes,
    'shoes' => l10n.categoryShoes,
    'books' => l10n.categoryBooks,
    'stationery' => l10n.categoryStationery,
    'electronics' => l10n.categoryElectronics,
    'florist' => l10n.categoryFlorist,
    'optician' => l10n.categoryOptician,
    'jewelry' => l10n.categoryJewelry,
    'furniture' => l10n.categoryFurniture,
    'hardware' => l10n.categoryHardware,
    'sports' => l10n.categorySports,
    'toys' => l10n.categoryToys,
    'gift' => l10n.categoryGift,
    'bicycle' => l10n.categoryBicycle,
    'pharmacy' => l10n.categoryPharmacy,
    'doctors' => l10n.categoryDoctors,
    'dentist' => l10n.categoryDentist,
    'hospital' => l10n.categoryHospital,
    'veterinary' => l10n.categoryVeterinary,
    'school' => l10n.categorySchool,
    'kindergarten' => l10n.categoryKindergarten,
    'library' => l10n.categoryLibrary,
    'university' => l10n.categoryUniversity,
    'bank' => l10n.categoryBank,
    'atm' => l10n.categoryAtm,
    'post' => l10n.categoryPost,
    'laundry' => l10n.categoryLaundry,
    'repair' => l10n.categoryRepair,
    'hairdresser' => l10n.categoryHairdresser,
    'beauty' => l10n.categoryBeauty,
    'travel_agency' => l10n.categoryTravelAgency,
    'car_rental' => l10n.categoryCarRental,
    'hotel' => l10n.categoryHotel,
    'guest_house' => l10n.categoryGuestHouse,
    'camp_site' => l10n.categoryCampSite,
    'caravan_site' => l10n.categoryCaravanSite,
    'motel' => l10n.categoryMotel,
    'apartment' => l10n.categoryApartment,
    'park' => l10n.categoryPark,
    'playground' => l10n.categoryPlayground,
    'sports_centre' => l10n.categorySportsCentre,
    'swimming_pool' => l10n.categorySwimmingPool,
    'cinema' => l10n.categoryCinema,
    'theatre' => l10n.categoryTheatre,
    'museum' => l10n.categoryMuseum,
    'viewpoint' => l10n.categoryViewpoint,
    'attraction' => l10n.categoryAttraction,
    'information' => l10n.categoryInformation,
    'gallery' => l10n.categoryGallery,
    'fitness_centre' => l10n.categoryFitnessCentre,
    'stadium' => l10n.categoryStadium,
    'bus_stop' => l10n.categoryBusStop,
    'parking' => l10n.categoryParking,
    'fuel' => l10n.categoryFuel,
    'bicycle_repair' => l10n.categoryBicycleRepair,
    'railway_station' => l10n.categoryRailwayStation,
    'taxi' => l10n.categoryTaxi,
    'car_repair' => l10n.categoryCarRepair,
    'toilets' => l10n.categoryToilets,
    'drinking_water' => l10n.categoryDrinkingWater,
    'place_of_worship' => l10n.categoryPlaceOfWorship,
    'community_centre' => l10n.categoryCommunityCentre,
    'townhall' => l10n.categoryTownhall,
    'police' => l10n.categoryPolice,
    'bench' => l10n.categoryBench,
    'other' => l10n.categoryOther,
    _ => l10n.categoryOther,
  };
}

/// Sichtbarer Name einer Kategoriegruppe.
String groupName(AppLocalizations l10n, String id) {
  return switch (id) {
    'essen' => l10n.groupEssen,
    'einkaufen' => l10n.groupEinkaufen,
    'gesundheit' => l10n.groupGesundheit,
    'bildung' => l10n.groupBildung,
    'dienstleistung' => l10n.groupDienstleistung,
    'unterkunft' => l10n.groupUnterkunft,
    'freizeit' => l10n.groupFreizeit,
    'verkehr' => l10n.groupVerkehr,
    'sonstiges' => l10n.groupSonstiges,
    _ => l10n.groupSonstiges,
  };
}

/// Gruppen in fester Reihenfolge, jeweils mit ihren Kategorien.
List<({CategoryGroup group, List<PlaceCategory> categories})> groupedCategories(
  AppLocalizations l10n,
) {
  final grouped = <String, List<PlaceCategory>>{};
  for (final category in placeCategories) {
    grouped.putIfAbsent(category.group, () => []).add(category);
  }
  for (final list in grouped.values) {
    list.sort((a, b) => categoryName(l10n, a.id)
        .toLowerCase()
        .compareTo(categoryName(l10n, b.id).toLowerCase()));
  }
  return [
    for (final group in categoryGroups)
      if (grouped[group.id]?.isNotEmpty ?? false)
        (group: group, categories: grouped[group.id]!),
  ];
}
