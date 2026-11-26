// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'Map';

  @override
  String get languageToggle => 'Switch language';

  @override
  String get cancel => 'Cancel';

  @override
  String get save => 'Save';

  @override
  String get delete => 'Remove';

  @override
  String get back => 'Back';

  @override
  String get nameLabel => 'Name';

  @override
  String get noteLabel => 'Note';

  @override
  String get searchHint => 'Search for a place, address or POI';

  @override
  String get clearSearch => 'Clear search';

  @override
  String get locationUnavailable =>
      'Location unavailable – allow it in the browser?';

  @override
  String get searchUnavailable => 'Search is currently unavailable.';

  @override
  String get filterDropped => 'Nothing found in the map area – filter removed.';

  @override
  String get viewportOnly => 'Only in map area';

  @override
  String get searchInViewport => 'Search in map area';

  @override
  String get viewportScope => 'Map area';

  @override
  String resultsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count results',
      one: '1 result',
    );
    return '$_temp0';
  }

  @override
  String get hideResults => 'Hide results';

  @override
  String get expandResults => 'Show results';

  @override
  String get collapseResults => 'Minimise results';

  @override
  String get savePlace => 'Save place';

  @override
  String get myPlaces => 'My places';

  @override
  String get locationDenied => 'Location not allowed';

  @override
  String get myLocation => 'My location';

  @override
  String get addPlaceTooltip =>
      'Save a place (or right-click/long-press the map)';

  @override
  String get loadMore => 'Load more results';

  @override
  String get loading => 'Loading…';

  @override
  String get ownPlace => 'Saved place';

  @override
  String noResultsFor(String query) {
    return 'No results for “$query”.';
  }

  @override
  String get placeGone => 'This place is no longer saved.';

  @override
  String get visited => 'Visited';

  @override
  String get edit => 'Edit';

  @override
  String get reviews => 'Reviews';

  @override
  String get remember => 'Save';

  @override
  String get savedReviewPrivate =>
      'Saved as a place. Your review stays private.';

  @override
  String savedNamed(String name) {
    return '“$name” saved.';
  }

  @override
  String get poiFooter =>
      'POI from OpenStreetMap · ODbL · context menu for details';

  @override
  String get sourceOsm => 'From OpenStreetMap';

  @override
  String get sourcePhoton => 'Found via Photon';

  @override
  String get sourceImport => 'Imported';

  @override
  String get sourceSelf => 'Added by you';

  @override
  String get addPlaceTitle => 'Save place';

  @override
  String get editPlaceTitle => 'Edit place';

  @override
  String get nameRequired => 'Please enter a name';

  @override
  String get categoryLabel => 'Category';

  @override
  String get yourStarsPrivate => 'Your stars (private)';

  @override
  String get noteHintEditor => 'What do you want to remember?';

  @override
  String coordsPrivate(String lat, String lon) {
    return '$lat, $lon · private, this device only';
  }

  @override
  String savedDuplicate(String name) {
    return '“$name” already existed here – updated.';
  }

  @override
  String get savedToast => 'Saved.';

  @override
  String get deletePlaceTitle => 'Remove place?';

  @override
  String deletePlaceBody(String name) {
    return '“$name” will be removed from your map.';
  }

  @override
  String get savedFolder => 'Saved';

  @override
  String get ratedFolder => 'My reviews';

  @override
  String get folderFallback => 'Folder';

  @override
  String get newFolder => 'New folder';

  @override
  String get create => 'Create';

  @override
  String movePlace(String name) {
    return 'Move “$name”';
  }

  @override
  String get filterHint => 'Name, note, tag or category';

  @override
  String get move => 'Move';

  @override
  String placeCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count places',
      one: '1 place',
    );
    return '$_temp0';
  }

  @override
  String get emptySaved => 'Nothing saved yet.';

  @override
  String get emptyVisited => 'No place marked as visited yet.';

  @override
  String get emptyRated => 'No review of your own yet.';

  @override
  String get emptyList => 'This folder is still empty.';

  @override
  String get emptyRoot => 'Nothing saved yet. Tap a place on the map.';

  @override
  String get yourReview => 'Your review';

  @override
  String get private => 'private';

  @override
  String get noStars => 'No stars yet';

  @override
  String ratingOfFive(int rating) {
    return '$rating of 5';
  }

  @override
  String get noteHintReview => 'What did you notice?';

  @override
  String get saveReview => 'Save review';

  @override
  String get notSavedYet => 'Not saved yet';

  @override
  String get savedStatus => 'Saved';

  @override
  String get tapStarsHint => 'Tap stars and write a note';

  @override
  String get description => 'Description';

  @override
  String get address => 'Address';

  @override
  String get openingHours => 'Opening hours';

  @override
  String get website => 'Website';

  @override
  String get phone => 'Phone';

  @override
  String get cuisine => 'Cuisine';

  @override
  String get wheelchair => 'Accessibility';

  @override
  String get operator => 'Operator';

  @override
  String copied(String label) {
    return '$label copied';
  }

  @override
  String copyLabel(String label) {
    return 'Copy $label';
  }

  @override
  String get osmContributors => 'Data from OpenStreetMap contributors · ODbL';

  @override
  String get wheelchairYes => 'yes';

  @override
  String get wheelchairLimited => 'limited';

  @override
  String get wheelchairNo => 'no';

  @override
  String get wikipedia => 'Wikipedia';

  @override
  String get wikiAttribution => 'Content from Wikipedia · CC BY-SA 4.0';

  @override
  String get less => 'less';

  @override
  String get more => 'more';

  @override
  String get article => 'Article';

  @override
  String get mangroveUnavailable => 'Mangrove is currently unavailable.';

  @override
  String get noReviews => 'No reviews on Mangrove yet.';

  @override
  String get mangroveSource => 'Source: Mangrove Reviews, CC BY 4.0';

  @override
  String reviewsSummary(String average, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count reviews',
      one: '1 review',
    );
    return '$average · $_temp0';
  }

  @override
  String get reviewsLicense =>
      'Reviews from Mangrove Reviews · license per entry';

  @override
  String starsTooltip(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count stars',
      one: '1 star',
    );
    return '$_temp0';
  }

  @override
  String get categoryBakery => 'Bakery';

  @override
  String get categoryCafe => 'Café';

  @override
  String get categoryRestaurant => 'Restaurant';

  @override
  String get categoryBar => 'Bar';

  @override
  String get categoryPub => 'Pub';

  @override
  String get categoryFastFood => 'Fast food';

  @override
  String get categoryIceCream => 'Ice cream';

  @override
  String get categoryBiergarten => 'Beer garden';

  @override
  String get categorySupermarket => 'Supermarket';

  @override
  String get categoryConvenience => 'Convenience';

  @override
  String get categoryGreengrocer => 'Greengrocer';

  @override
  String get categoryButcher => 'Butcher';

  @override
  String get categoryMarketplace => 'Market';

  @override
  String get categoryPharmacy => 'Pharmacy';

  @override
  String get categoryDoctors => 'Doctor';

  @override
  String get categoryDentist => 'Dentist';

  @override
  String get categoryHospital => 'Hospital';

  @override
  String get categoryVeterinary => 'Veterinary';

  @override
  String get categorySchool => 'School';

  @override
  String get categoryKindergarten => 'Kindergarten';

  @override
  String get categoryLibrary => 'Library';

  @override
  String get categoryUniversity => 'University';

  @override
  String get categoryBank => 'Bank';

  @override
  String get categoryAtm => 'ATM';

  @override
  String get categoryPost => 'Post office';

  @override
  String get categoryLaundry => 'Laundry';

  @override
  String get categoryRepair => 'Repair';

  @override
  String get categoryHairdresser => 'Hairdresser';

  @override
  String get categoryHotel => 'Hotel';

  @override
  String get categoryGuestHouse => 'Guest house';

  @override
  String get categoryCampSite => 'Campsite';

  @override
  String get categoryPark => 'Park';

  @override
  String get categoryPlayground => 'Playground';

  @override
  String get categorySportsCentre => 'Sports centre';

  @override
  String get categorySwimmingPool => 'Swimming pool';

  @override
  String get categoryCinema => 'Cinema';

  @override
  String get categoryTheatre => 'Theatre';

  @override
  String get categoryMuseum => 'Museum';

  @override
  String get categoryViewpoint => 'Viewpoint';

  @override
  String get categoryBusStop => 'Bus stop';

  @override
  String get categoryParking => 'Parking';

  @override
  String get categoryFuel => 'Fuel';

  @override
  String get categoryBicycleRepair => 'Bike repair';

  @override
  String get categoryToilets => 'Toilets';

  @override
  String get categoryDrinkingWater => 'Drinking water';

  @override
  String get categoryBench => 'Bench';

  @override
  String get categoryOther => 'Other';

  @override
  String get categoryClothes => 'Clothing';

  @override
  String get categoryShoes => 'Shoes';

  @override
  String get categoryBooks => 'Books';

  @override
  String get categoryStationery => 'Stationery';

  @override
  String get categoryElectronics => 'Electronics';

  @override
  String get categoryFlorist => 'Florist';

  @override
  String get categoryOptician => 'Optician';

  @override
  String get categoryJewelry => 'Jewellery';

  @override
  String get categoryFurniture => 'Furniture';

  @override
  String get categoryHardware => 'Hardware store';

  @override
  String get categorySports => 'Sports shop';

  @override
  String get categoryToys => 'Toys';

  @override
  String get categoryGift => 'Gifts';

  @override
  String get categoryBicycle => 'Bicycle shop';

  @override
  String get categoryBeauty => 'Beauty';

  @override
  String get categoryTravelAgency => 'Travel agency';

  @override
  String get categoryCarRental => 'Car rental';

  @override
  String get categoryCaravanSite => 'Caravan site';

  @override
  String get categoryMotel => 'Motel';

  @override
  String get categoryApartment => 'Holiday flat';

  @override
  String get categoryAttraction => 'Attraction';

  @override
  String get categoryInformation => 'Tourist information';

  @override
  String get categoryGallery => 'Gallery';

  @override
  String get categoryFitnessCentre => 'Gym';

  @override
  String get categoryStadium => 'Stadium';

  @override
  String get categoryRailwayStation => 'Railway station';

  @override
  String get categoryTaxi => 'Taxi';

  @override
  String get categoryCarRepair => 'Repair garage';

  @override
  String get categoryPlaceOfWorship => 'Place of worship';

  @override
  String get categoryCommunityCentre => 'Community centre';

  @override
  String get categoryTownhall => 'Town hall';

  @override
  String get categoryPolice => 'Police';

  @override
  String get groupEssen => 'Food & drink';

  @override
  String get groupEinkaufen => 'Shopping';

  @override
  String get groupGesundheit => 'Health';

  @override
  String get groupBildung => 'Education';

  @override
  String get groupDienstleistung => 'Services';

  @override
  String get groupUnterkunft => 'Accommodation';

  @override
  String get groupFreizeit => 'Leisure & culture';

  @override
  String get groupVerkehr => 'Transport';

  @override
  String get groupSonstiges => 'Other';

  @override
  String get placeFallback => 'Place';

  @override
  String get expandDetails => 'Show details';

  @override
  String get collapseDetails => 'Collapse';

  @override
  String get close => 'Close';

  @override
  String get categorySearchFallback =>
      'Category search unavailable - searched by name.';
}
