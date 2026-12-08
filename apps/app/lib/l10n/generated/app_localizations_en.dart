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
  String get languageSection => 'Language';

  @override
  String get languageSystem => 'System language';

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
      'Location unavailable - allow it in the browser?';

  @override
  String get mapLoadingSlow =>
      'The map is still loading. The connection may be missing.';

  @override
  String get mapReload => 'Reload';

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
  String get orientNorth => 'Orient to north';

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
  String get moreActions => 'More actions';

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
  String get placeSection => 'Place';

  @override
  String get privateReviewSection => 'Your review (private)';

  @override
  String get discardDraftTitle => 'Discard draft?';

  @override
  String get discardDraftBody =>
      'The details for this place have not been saved yet.';

  @override
  String get discardDraftKeep => 'Keep editing';

  @override
  String get discardDraftDiscard => 'Discard';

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
  String get removePlace => 'Remove place';

  @override
  String get deletePlaceTitle => 'Remove place?';

  @override
  String deletePlaceBody(String name) {
    return '“$name” will be removed from your map.';
  }

  @override
  String get savedFolder => 'Saved';

  @override
  String get privateFolder => 'Private reviews';

  @override
  String get publishedFolder => 'Published reviews';

  @override
  String get emptyPublished => 'No review published to Mangrove yet.';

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
  String ratingOfFive(int rating) {
    return '$rating of 5';
  }

  @override
  String get noteHintReview => 'What did you notice?';

  @override
  String get saveReview => 'Save privately';

  @override
  String get addImages => 'Add photos';

  @override
  String get addImagesOwn => 'Choose a photo';

  @override
  String get addImagesLimit => 'At most five photos per review.';

  @override
  String addImagesFromPrivate(int count) {
    return 'Take from private review ($count)';
  }

  @override
  String addImagesFromPublished(int count) {
    return 'Take from published review ($count)';
  }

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
  String get sectionOsmInfo => 'OSM info';

  @override
  String get privateLabel => 'Private';

  @override
  String get mangroveSection => 'At Mangrove';

  @override
  String get reviewsOthers => 'Reviews from others';

  @override
  String get sources => 'Sources';

  @override
  String wikiMoreArticles(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count more articles',
      one: 'One more article',
    );
    return '$_temp0';
  }

  @override
  String get wikiFewerArticles => 'Show fewer';

  @override
  String get wikipedia => 'Wikipedia nearby';

  @override
  String get wikiAttribution => 'Content from Wikipedia · CC BY-SA 4.0';

  @override
  String get wikiLoadMore => 'Load more';

  @override
  String get wikiNearbyExplain => 'Shows nearby articles on places.';

  @override
  String get wikiNameSearch => 'Name search';

  @override
  String get wikiNameSearchExplain =>
      'Also show articles for chains and shops with their own Wikipedia article.';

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
  String get reviewAnonymous => 'Anonymous';

  @override
  String get mangroveSource => 'Source: Mangrove Reviews, CC BY-SA 4.0';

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
  String houseNumberFallback(String number) {
    return 'House number $number';
  }

  @override
  String get expandDetails => 'Show details';

  @override
  String get collapseDetails => 'Collapse';

  @override
  String get close => 'Close';

  @override
  String get categorySearchFallback =>
      'Category search unavailable - searched by name.';

  @override
  String get publishReview => 'Publish review to Mangrove';

  @override
  String get publishReviewAction => 'Publish';

  @override
  String get publishReviewHint =>
      'Stars and note go public to Mangrove. Your key stays on this device.';

  @override
  String get publishSeparate =>
      'Your public review. It sits separately from the private one above and can be changed or deleted here.';

  @override
  String get publishNotOsmHint =>
      'This place is not in OpenStreetMap. The review appears as a Mangrove review point, not as an OSM POI.';

  @override
  String get publishOsmChecking =>
      'Checking whether this place is in OpenStreetMap …';

  @override
  String publishOsmLinked(String name) {
    return 'Will be assigned to the OSM POI “$name”.';
  }

  @override
  String get publishNewPoint => 'New point';

  @override
  String get publishAdoptOsm => 'Publish at the POI';

  @override
  String get publishAdoptReview => 'Publish there';

  @override
  String get publishPlaceNameLabel => 'Place name';

  @override
  String get publishPlaceNameHelp =>
      'The name is sent with the review to Mangrove; that is how it is found again.';

  @override
  String get publishDuplicateOsmTitle => 'Place already in OpenStreetMap?';

  @override
  String publishDuplicateOsmBody(String name) {
    return '“$name” already exists here as an OSM POI. Should the review go there instead of creating a second point?';
  }

  @override
  String get publishDuplicateReviewTitle => 'Review already exists?';

  @override
  String publishDuplicateReviewBody(String name) {
    return 'There is already a Mangrove review for “$name” here. Should your review go there instead of creating a second point?';
  }

  @override
  String get publishDuplicateContinue => 'Publish anyway';

  @override
  String get publishSuggestOsmTitle => 'Also suggest to OpenStreetMap?';

  @override
  String get publishSuggestOsmBody =>
      'The place is missing from OpenStreetMap. Should a note with name, category and position be sent there? OSM contributors will check it.';

  @override
  String get publishSuggestOsmAction => 'Suggest';

  @override
  String get publishSuggestOsmLater => 'Not now';

  @override
  String get publishOpinionHint => 'What should others read?';

  @override
  String get publishPreview => 'Preview';

  @override
  String get publishNoText => 'No text';

  @override
  String get publishChanges => 'Publish changes';

  @override
  String get publishEdited => 'Change published.';

  @override
  String get publishDelete => 'Delete';

  @override
  String get publishDeleteTitle => 'Delete the review at Mangrove?';

  @override
  String get publishDeleteBody =>
      'It disappears from the open dataset. Mangrove keeps the note that it was deleted; this cannot be undone. A new review is possible later.';

  @override
  String get publishDeleteConfirm => 'Delete';

  @override
  String get publishDeleteDone => 'Deleted at Mangrove.';

  @override
  String publishPublishedAt(String date) {
    return 'Published on $date';
  }

  @override
  String publishEditedAt(String date) {
    return 'Last changed on $date';
  }

  @override
  String publishDeletedAt(String date) {
    return 'Deleted at Mangrove on $date';
  }

  @override
  String publishChanged(String date) {
    return 'Published on $date – unpublished changes are waiting here.';
  }

  @override
  String get publishNeedStars => 'Add stars first.';

  @override
  String get publishWorking => 'Publishing …';

  @override
  String get publishDone => 'Published to Mangrove.';

  @override
  String publishFailed(String reason) {
    return 'Not published: $reason';
  }

  @override
  String publishNotRemembered(String reason) {
    return 'Published, but not remembered locally ($reason). Do not send again, or the review will be listed twice at Mangrove.';
  }

  @override
  String publishDeleteNotRemembered(String reason) {
    return 'Deleted at Mangrove, but not remembered locally ($reason). Do not delete again.';
  }

  @override
  String get publishKeyTitleUnlock => 'Unlock key';

  @override
  String keyBodyCreate(int count) {
    return 'The passphrase protects your key and must be at least $count characters long. Without it the key is unusable – there is no recovery, so back it up right away.';
  }

  @override
  String get keyBodyUnlock => 'Enter your passphrase to sign the review.';

  @override
  String get passphrase => 'Passphrase';

  @override
  String get passphraseMangrove => 'Mangrove ID passphrase';

  @override
  String get passphraseWrongMangrove =>
      'The Mangrove ID passphrase is not correct.';

  @override
  String get passphraseRepeat => 'Repeat passphrase';

  @override
  String get passphraseMismatch => 'The passphrases do not match.';

  @override
  String get passphraseEmpty => 'Please enter a passphrase.';

  @override
  String passphraseTooShort(int count) {
    return 'At least $count characters.';
  }

  @override
  String get pasteFromClipboard => 'Paste';

  @override
  String get pasteUnavailable => 'Clipboard is empty or unreadable.';

  @override
  String get pasteBlocked =>
      'The browser will not hand over the clipboard. Paste the passphrase straight into the field (Ctrl+V, on iPhone press and hold in the field). To make the button work again, allow access in the site settings.';

  @override
  String get unlock => 'Unlock';

  @override
  String get publishLock => 'Lock key';

  @override
  String get backupSaved => 'Backup saved as a file.';

  @override
  String get settingsTitle => 'Settings';

  @override
  String get settingsMangroveTitle => 'Mangrove reviews';

  @override
  String get settingsMangroveHint => 'Nickname, signing key and your reviews';

  @override
  String get mapReviewPoints => 'Review points on the map';

  @override
  String get mapReviewPointsExplain =>
      'Shows places with Mangrove reviews even when OSM no longer knows a POI there. These points stay separate from OSM POIs.';

  @override
  String get reviewPointResult => 'Review point · Mangrove';

  @override
  String reviewPointClosed(String date) {
    return 'Permanently closed · no longer in OSM since $date';
  }

  @override
  String get settingsDataTitle => 'Export/import data';

  @override
  String get settingsDataHint =>
      'Places, lists, settings and signing key as one file';

  @override
  String get settingsWikipediaHint =>
      'Section in place details and name search';

  @override
  String get settingsWikipediaTitle => 'Wikipedia';

  @override
  String get settingsLegalTitle => 'Legal';

  @override
  String get settingsLegalHint => 'Licences and notices';

  @override
  String get settingsBack => 'Back';

  @override
  String get keyNone => 'No signing key stored.';

  @override
  String get keyCreate => 'Create key';

  @override
  String get keyCreated => 'Key created.';

  @override
  String get keyRestore => 'Restore from backup';

  @override
  String get keyRestored => 'Key restored.';

  @override
  String get keyBackupNow => 'Back up now';

  @override
  String get keyLocked => 'Key locked.';

  @override
  String get progressCreatingKey => 'Creating key …';

  @override
  String get progressRestoringKey => 'Checking backup …';

  @override
  String get progressUnlocking => 'Unlocking key …';

  @override
  String get progressEncryptingExport => 'Encrypting export …';

  @override
  String get progressDecryptingImport => 'Decrypting import …';

  @override
  String get backupPicking => 'Choose a file …';

  @override
  String get syncReviews => 'Fetch my reviews';

  @override
  String get syncReviewsEmpty => 'No reviews of yours found at Mangrove.';

  @override
  String syncReviewsDone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count reviews fetched.',
      one: '1 review fetched.',
    );
    return '$_temp0';
  }

  @override
  String syncReviewsFailed(String reason) {
    return 'Fetch failed: $reason';
  }

  @override
  String get backupImpossibleTitle => 'Backup not possible here';

  @override
  String get backupImpossibleBody =>
      'This platform has no file dialog, so the key cannot be backed up here. Strongly recommended: back it up in the browser version of the app. Without a backup file the identity is gone as soon as the browser data is cleared – and your reviews can then no longer be edited or deleted.';

  @override
  String get dataSection => 'My data';

  @override
  String get dataExplain =>
      'Places, lists, reports to OpenStreetMap, settings and the signing key as one file. Open as JSON for other tools, or encrypted with its own passphrase. The signing key stays additionally protected by its Mangrove passphrase; the OSM token is never included.';

  @override
  String get dataExport => 'Export data';

  @override
  String get dataImport => 'Import data';

  @override
  String get dataExportTitle => 'Export data';

  @override
  String get dataExportExplain =>
      'The export contains your places, lists and settings. You can include the signing key. Unencrypted, everything except the key can be read with any text editor; even then the key is present only as an encrypted envelope. Encrypted, a separate passphrase protects the whole file. This export passphrase is new and independent of your Mangrove ID passphrase.';

  @override
  String get dataExportPlain => 'Unencrypted';

  @override
  String get dataExportEncrypted => 'Encrypted';

  @override
  String get dataExportIncludeIdentity => 'Include Mangrove ID';

  @override
  String get dataExportIdentityNeedsPassphrase =>
      'The key stays protected by the Mangrove ID passphrase. That passphrase is still needed to unlock and sign after an import.';

  @override
  String get dataExportWithoutIdentity =>
      'Without the tick, the Mangrove ID stays on this device; the export then contains only places, lists and settings.';

  @override
  String get dataExportPassphraseTitle => 'Passphrase for the export';

  @override
  String dataExportPassphraseBody(int min) {
    return 'This passphrase protects only this export file. It is not the passphrase of your Mangrove ID, is not stored anywhere, and without it the file cannot be opened again. At least $min characters.';
  }

  @override
  String dataExportSaved(String name) {
    return 'Data saved as $name.';
  }

  @override
  String get dataExportRejected =>
      'The browser did not accept the download. No export file exists.';

  @override
  String dataExportFailed(String reason) {
    return 'Export failed: $reason';
  }

  @override
  String get dataPicking => 'Choose an export file …';

  @override
  String get dataImportPassphraseTitle => 'Open encrypted export';

  @override
  String get dataImportPassphraseBody =>
      'The file is encrypted with the export passphrase. That is a different passphrase from the one for your Mangrove ID.';

  @override
  String get dataImportConfirmTitle => 'Import data?';

  @override
  String dataImportConfirmBody(int saved, int kept) {
    return 'The import takes over $saved entries and keeps $kept.';
  }

  @override
  String dataImportOverwriteWarning(int overwritten) {
    return '$overwritten entries from the file are newer and replace the version on this device. If you want to keep the current state, export it first.';
  }

  @override
  String get dataImportSettingsChange =>
      'The settings from the file are taken over as well.';

  @override
  String get dataImportIncludeIdentity =>
      'Take over the Mangrove IDs from the file';

  @override
  String get dataImportIdentityNeedsPassphrase =>
      'Their passphrases are only requested when they are used.';

  @override
  String get dataImportWithoutIdentity =>
      'The IDs from the file are not taken over; existing ones on this device stay unchanged.';

  @override
  String get dataImportIdentityIncluded =>
      'New IDs are added. Existing ones stay unchanged.';

  @override
  String get progressFetchingReviews => 'Fetching your reviews …';

  @override
  String get dataImportExportFirstHint =>
      'Before importing, you can back up the current state to a file.';

  @override
  String get dataImportExportFirst => 'Export first';

  @override
  String get dataImportConfirm => 'Import';

  @override
  String get dataImportKeyInstalled => 'Mangrove IDs from the file added.';

  @override
  String dataImportDone(int saved, int kept) {
    return 'Data imported: $saved taken over, $kept kept.';
  }

  @override
  String get dataImportNothing =>
      'Nothing to take over – the existing state is the same age or newer everywhere.';

  @override
  String dataImportFailed(String reason) {
    return 'Import failed: $reason';
  }

  @override
  String get licensesTitle => 'Licences of bundled packages';

  @override
  String get publishNoKeyTitle => 'No signing key yet';

  @override
  String get publishNoKeyBody =>
      'Nothing can be published without a signing key – it is what signs the review. You can create one in the settings and back it up right there. If you would rather not, save the review privately above.';

  @override
  String get publishNoKeySettings => 'Create or import key';

  @override
  String get publishNoKeyShort =>
      'Without a signing key the app cannot sign the review – Mangrove only accepts signed entries.';

  @override
  String get nicknameSection => 'Nickname';

  @override
  String get nicknameExplain =>
      'The nickname appears publicly as the name next to your stars at Mangrove. It belongs to this ID; without a nickname its reviews appear as anonymous.';

  @override
  String get nicknameLabel => 'Nickname';

  @override
  String get nicknameHint => 'leave empty for anonymous';

  @override
  String get nicknameSaved => 'Nickname saved.';

  @override
  String publishConsentNamed(String nickname) {
    return 'Will appear as: $nickname';
  }

  @override
  String get publishConsentUnnamed =>
      'Without a nickname the review appears as anonymous.';

  @override
  String backupFailed(String reason) {
    return 'Backup failed: $reason';
  }

  @override
  String get publishOpinionTooLong =>
      'The note is longer than 1000 characters – Mangrove accepts at most 1000.';

  @override
  String get publishConsentTitle => 'Publish to Mangrove?';

  @override
  String get publishConsentBody =>
      'What this card holds is signed with your key and submitted publicly. Your private review above stays untouched.\n\nPhotos in this card go to Mangrove\'s file service and are public afterwards. They are re-encoded before upload, which removes all metadata (EXIF, GPS, camera and capture time).\n\nLicence: CC BY-SA 4.0. Others may reuse the review, including commercially, as long as they credit the source and share adaptations under the same licence.\n\nUnder the same key your further reviews appear as one person. Deleting later removes the review from Mangrove, but not from copies others have already fetched.';

  @override
  String get publishConsentAccept => 'Agree and publish';

  @override
  String get publishLicense => 'View licence';

  @override
  String get backupRequiredTitle => 'Back up your signing key';

  @override
  String get backupRequiredBody =>
      'The key lives only in this browser profile. Once it is gone you can no longer edit or delete your reviews – Mangrove requires the same key for that.\n\nDownload the file now and keep it safe.';

  @override
  String get backupRequiredDownload => 'Download backup';

  @override
  String get backupRequiredDone => 'Backup downloaded.';

  @override
  String get continueLabel => 'Continue';

  @override
  String get settingsOsmTitle => 'OpenStreetMap account';

  @override
  String get settingsOsmHint =>
      'Optional: reports under your name, replies by email';

  @override
  String get settingsOsmNotConnected => 'Not linked';

  @override
  String settingsOsmConnected(String name) {
    return 'Linked as $name';
  }

  @override
  String get settingsOsmConnect => 'Link account';

  @override
  String get settingsOsmDisconnect => 'Sign out';

  @override
  String get settingsOsmUnconfigured =>
      'This build has no OAuth application configured. How to enable it is described in the README under “OpenStreetMap account”.';

  @override
  String get settingsOsmTokenNote =>
      'The access token stays on this device and is not exported. Please sign in again after an import.';

  @override
  String get settingsOsmAsk => 'Ask before anonymous reports';

  @override
  String get settingsOsmAskHint =>
      'Asks whether you want to sign in first. This switch undoes “Never ask again”.';

  @override
  String get settingsAppTitle => 'App';

  @override
  String get settingsAppHint => 'Language, data, services and legal';

  @override
  String get settingsOsmGroupTitle => 'OpenStreetMap';

  @override
  String get settingsOsmGroupHint => 'Account and reports';

  @override
  String get settingsReportsTitle => 'My OSM reports';

  @override
  String get settingsReportsHint =>
      'What was reported to OpenStreetMap and how it is doing';

  @override
  String get settingsServicesTitle => 'External services';

  @override
  String get settingsServicesHint => 'Where the app sends requests';

  @override
  String get servicesExplain =>
      'The app has no server of its own. Every request goes straight from the browser to one of these services; this is the address currently in use.';

  @override
  String get servicesDevNotice =>
      'OpenStreetMap runs on the test server: reports, comments and all links concern the test database, not the real map.';

  @override
  String get servicesProduction => 'Production';

  @override
  String get servicesDev => 'Test server';

  @override
  String get serviceMap => 'Map';

  @override
  String get serviceMapPurpose => 'Map style, roads and POIs';

  @override
  String get serviceSearch => 'Search';

  @override
  String get serviceSearchPurpose => 'Address and POI search';

  @override
  String get serviceDetails => 'Place details';

  @override
  String get serviceDetailsPurpose => 'Address, opening hours, website, phone';

  @override
  String get serviceWikipedia => 'Wikipedia';

  @override
  String get serviceWikipediaPurpose => 'Articles nearby';

  @override
  String get serviceReviews => 'Mangrove Reviews';

  @override
  String get serviceReviewsPurpose => 'Read and publish reviews';

  @override
  String get serviceOsm => 'OpenStreetMap';

  @override
  String get serviceOsmPurpose => 'Reports to the map, sign-in';

  @override
  String get serviceOverpass => 'Overpass';

  @override
  String get serviceOverpassPurpose => 'Category search fallback';

  @override
  String get serviceNoEndpoint => 'no endpoint configured';

  @override
  String get serviceCustom => 'custom address';

  @override
  String get serviceEdit => 'Change address';

  @override
  String get serviceReset => 'Restore default';

  @override
  String serviceEditTitle(String name) {
    return 'Address for $name';
  }

  @override
  String get serviceSaved => 'Address saved.';

  @override
  String get serviceResetDone => 'Default restored.';

  @override
  String get serviceTestAndSave => 'Test and save';

  @override
  String get serviceTesting => 'Checking address …';

  @override
  String get serviceFieldUrl => 'Address';

  @override
  String get serviceFieldWikipedia => 'Wikipedia host';

  @override
  String serviceFieldWikipediaHint(String lang) {
    return 'The host only, without https:// and without a path; $lang stands for the language.';
  }

  @override
  String get serviceFieldOverpass => 'Endpoints';

  @override
  String get serviceFieldOverpassHint => 'One address per line.';

  @override
  String get serviceFieldMangroveApi => 'API';

  @override
  String get serviceFieldMangroveUpload => 'Upload images';

  @override
  String get serviceFieldMangroveFiles => 'Fetch images';

  @override
  String get serviceFieldOsmWeb => 'Website and sign-in';

  @override
  String get serviceFieldOsmApi => 'Data API';

  @override
  String get serviceFieldOsmHistory => 'History';

  @override
  String get serviceFieldStyle => 'Style address';

  @override
  String get serviceFieldStyleHint =>
      'Address of a MapLibre style file (JSON).';

  @override
  String get serviceFieldAttribution => 'Attribution';

  @override
  String get serviceFieldAttributionHint =>
      'Only needed if the style carries none; it appears at the bottom left of the map.';

  @override
  String get serviceStyleCustom => 'Custom address …';

  @override
  String serviceProbeUnreachable(String url) {
    return '$url is not reachable. Check the address; in the browser the server must also allow CORS.';
  }

  @override
  String serviceProbeStatus(String url, int status) {
    return '$url answers with $status.';
  }

  @override
  String serviceProbeContent(String url, String expected) {
    return '$url: unexpected response. Expected: $expected.';
  }

  @override
  String serviceProbeAttribution(String url) {
    return '$url names no attribution. Enter who supplies the data in the “Attribution” field – or add sources.<name>.attribution to the style.';
  }

  @override
  String get serviceExpectPhoton => 'Photon hits (JSON with features)';

  @override
  String get serviceExpectNominatim => 'JSON list from the Nominatim search';

  @override
  String get serviceExpectWikipedia => 'Wikipedia API (JSON with query)';

  @override
  String get serviceExpectMangrove => 'Mangrove response with reviews';

  @override
  String get serviceExpectOsm => 'OSM capabilities (version 0.6, JSON or XML)';

  @override
  String get serviceExpectOverpass => 'Overpass response with elements';

  @override
  String get serviceExpectMapStyle => 'MapLibre style, version 8 with sources';

  @override
  String get serviceProbeInsecureAssets =>
      'Saved. But the style loads parts over http; the browser may block that.';

  @override
  String get serviceInputEmpty => 'Please enter an address.';

  @override
  String get serviceInputInvalid => 'That is not a valid address.';

  @override
  String get serviceInputInsecure =>
      'Only https:// is allowed – http:// only for localhost.';

  @override
  String get serviceInputCredentials =>
      'Addresses with a username or password are not accepted.';

  @override
  String get serviceInputQuery =>
      'Addresses ending in ? or # are not accepted.';

  @override
  String serviceInputWikipediaHost(String lang) {
    return 'Only the host here, without https:// and without a path; $lang is allowed.';
  }

  @override
  String get serviceSignOutTitle => 'Switch the OSM server?';

  @override
  String get serviceSignOutBody =>
      'Your sign-in belongs to the previous server. Switching discards it; you will have to sign in again.';

  @override
  String get serviceSignOutConfirm => 'Switch and sign out';

  @override
  String get serviceSignOutCancel => 'Do not apply';

  @override
  String get serviceSignOutKept => 'Nothing changed – the sign-in stays.';

  @override
  String get dataImportOsmSignOut =>
      'The OSM sign-in will be discarded: the file names a different OSM server.';

  @override
  String get reportsEmpty => 'Nothing reported yet.';

  @override
  String get reportsStatusDraft => 'Draft';

  @override
  String get reportsStatusSent => 'Open at OSM';

  @override
  String get reportsStatusResolved => 'Closed at OSM';

  @override
  String get reportsStatusFailed => 'Not sent';

  @override
  String get reportsSend => 'Send';

  @override
  String get reportsOpen => 'Open note';

  @override
  String get reportsShowOnMap => 'Show on map';

  @override
  String reportsLastComment(String text) {
    return 'Last comment: $text';
  }

  @override
  String get reportsRefresh => 'Check status';

  @override
  String reportsRefreshDone(int count) {
    return 'Status checked, $count changed.';
  }

  @override
  String reportsReportedOn(String date) {
    return 'Reported on $date';
  }

  @override
  String get reportTitle => 'Report to OpenStreetMap';

  @override
  String get reportIntro => 'What is wrong?';

  @override
  String get reportKindClosed => 'Closed';

  @override
  String get reportKindMoved => 'Moved';

  @override
  String get reportKindHours => 'Opening hours';

  @override
  String get reportKindName => 'Name';

  @override
  String get reportKindAddress => 'Address';

  @override
  String get reportKindDuplicate => 'Duplicate';

  @override
  String get reportKindOther => 'Other';

  @override
  String get reportKindNewPlace => 'New place';

  @override
  String get reportValueHours => 'New opening hours';

  @override
  String get reportValueName => 'New name';

  @override
  String get reportValueAddress => 'New address';

  @override
  String get reportValuePosition => 'New address or position';

  @override
  String get reportHintLabel => 'Note (optional)';

  @override
  String get reportNewPlaceDetails => 'More details (optional)';

  @override
  String get reportNameLabel => 'Name';

  @override
  String get reportNameRequired => 'Please enter a name.';

  @override
  String get reportAddressLabel => 'Address';

  @override
  String get reportWebsiteLabel => 'Website';

  @override
  String get reportPhoneLabel => 'Phone';

  @override
  String get reportHoursLabel => 'Opening hours';

  @override
  String get reportPreviewTitle => 'This is what will be sent';

  @override
  String get reportPublicWarning =>
      'The report is public and cannot be withdrawn, not even by you. It will be visible on openstreetmap.org.';

  @override
  String get reportSend => 'Send to OpenStreetMap';

  @override
  String reportSent(int id) {
    return 'Report sent. Note $id.';
  }

  @override
  String get reportSendFailed =>
      'Not sent. The report is kept and can be sent again.';

  @override
  String get reportRateLimited =>
      'OpenStreetMap is not accepting notes from this address right now. Please try again later.';

  @override
  String get reportAuthExpired =>
      'The sign-in is no longer valid. Please sign in again – the report is kept.';

  @override
  String get reportLoginTitle => 'Report anonymously?';

  @override
  String get reportLoginBody =>
      'With an OpenStreetMap account you get replies by email, and no IP address is stored.';

  @override
  String get reportLoginAction => 'Sign in with OSM';

  @override
  String get reportAnonymousAction => 'Send anonymously';

  @override
  String get reportNeverAsk => 'Never ask again';

  @override
  String get reportLoginThenSend =>
      'The report is saved as a draft. Send it under Settings → OpenStreetMap → My OSM reports.';

  @override
  String get poiReportAction => 'Suggest a correction';

  @override
  String get poiReportNewPlace => 'Suggest a place';

  @override
  String get osmEditAction => 'Edit in OSM';

  @override
  String get proposalLabel => 'Proposal';

  @override
  String get placeHideOnMap => 'Hide on map';

  @override
  String get placeShowOnMap => 'Show on map';

  @override
  String placeHiddenOnMapToast(String name) {
    return '$name is hidden on your map.';
  }

  @override
  String placeShownOnMapToast(String name) {
    return '$name is shown on your map.';
  }

  @override
  String get editorSaveAndReport => 'Propose to OSM…';

  @override
  String get settingsSyncTitle => 'Synchronisation';

  @override
  String get settingsSyncHint => 'Sync places, lists and settings over WebDAV';

  @override
  String get syncExplain =>
      'The sync writes one encrypted file to your WebDAV target. Places, lists, reports and settings are merged; the newer version wins per entry. Changes made on both sides are asked about. The sync passphrase stays in memory for this session only; the credentials stay on this device and are never part of export or import.';

  @override
  String get syncUrlLabel => 'Sync file address';

  @override
  String get syncUrlHint =>
      'https://cloud.example/remote.php/dav/files/me/open_maps/sync.enc';

  @override
  String get syncFolderTitle => 'Create the file in the folder?';

  @override
  String syncFolderBody(String name, String url) {
    return 'The address points to a folder. Should the sync file be created there as $name?\n\n$url';
  }

  @override
  String get syncFolderConfirm => 'Create file';

  @override
  String get syncUsernameLabel => 'User';

  @override
  String get syncUsernameHint =>
      'Nextcloud: the login name (often the email address), not the user name from the path.';

  @override
  String get syncPasswordLabel => 'App password';

  @override
  String get syncPasswordHint =>
      'Create an app password in Nextcloud under Settings → Security; not your login password.';

  @override
  String get syncCredentialsMissing => 'Please enter user and app password.';

  @override
  String get syncIncludeIdentity => 'Sync the Mangrove ID too';

  @override
  String get syncIncludeIdentityHint =>
      'The wrapped signing key travels along, so a new device needs no backup file. The Mangrove passphrase is still required to sign; two different IDs ask first.';

  @override
  String get syncAuto => 'Sync after every change';

  @override
  String get syncAutoHint =>
      'Shortly after the last write. If conflicts appear, the run stops without overwriting anything; the button below asks then.';

  @override
  String get syncSave => 'Save credentials';

  @override
  String get syncCheck => 'Test connection';

  @override
  String get syncNow => 'Sync now';

  @override
  String get syncForget => 'Delete credentials';

  @override
  String get syncSaved => 'Credentials saved.';

  @override
  String get syncCheckFound => 'Reachable. The sync file is already there.';

  @override
  String get syncCheckEmpty =>
      'Reachable. The sync file will be created on the first run.';

  @override
  String get syncNever => 'Never synced yet.';

  @override
  String syncLast(String at) {
    return 'Last synced: $at';
  }

  @override
  String get syncBusy => 'Syncing …';

  @override
  String get syncCanceled => 'Cancelled; nothing was written.';

  @override
  String syncFailed(String reason) {
    return 'Sync failed: $reason';
  }

  @override
  String syncPending(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count open conflicts',
      one: 'one open conflict',
    );
    return 'Sync paused: $_temp0. Tap “Sync now”.';
  }

  @override
  String syncResultPlaces(int added, int updated) {
    return 'Places: $added new, $updated taken over.';
  }

  @override
  String syncResultLists(int added, int updated) {
    return 'Lists: $added new, $updated taken over.';
  }

  @override
  String syncResultReports(int added, int updated) {
    return 'Reports: $added new, $updated taken over.';
  }

  @override
  String syncResultFields(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count fields merged.',
      one: 'One field merged.',
    );
    return '$_temp0';
  }

  @override
  String syncResultCopies(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count conflict copies created.',
      one: 'One conflict copy created.',
    );
    return '$_temp0';
  }

  @override
  String syncResultSettings(String keys) {
    return 'Settings changed on both sides, local value kept: $keys';
  }

  @override
  String get syncResultIdentityFrom => 'Mangrove ID taken from sync.';

  @override
  String get syncResultIdentityTo => 'Mangrove ID uploaded.';

  @override
  String get syncResultIdentityOff => 'Mangrove ID is not synced.';

  @override
  String get syncPassphraseTitle => 'Sync passphrase';

  @override
  String syncPassphraseBody(int min) {
    return 'It encrypts the sync file. On the first run you set it here; enter the same one on every other device. At least $min characters. It is not the Mangrove passphrase – that one is still needed to unlock the signing key.';
  }

  @override
  String get syncPassphraseLabel => 'Sync passphrase';

  @override
  String get syncCopySuffix => ' (conflict)';

  @override
  String get syncConflictTitle => 'Resolve conflict';

  @override
  String syncConflictIntro(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count entries were changed on both devices. Choose per entry which version applies.',
      one: 'One entry was changed on both devices. Choose which version applies.',
    );
    return '$_temp0';
  }

  @override
  String get syncConflictNewest => 'Newer version everywhere';

  @override
  String get syncConflictApply => 'Apply and sync';

  @override
  String get syncConflictNoBase =>
      'Present on both devices, but without a common state. Which version should apply?';

  @override
  String get syncConflictLocal => 'This device';

  @override
  String get syncConflictServer => 'Sync';

  @override
  String get syncConflictKeepBoth => 'Keep both';

  @override
  String get syncConflictKeepBothHint =>
      'The other version stays as a copy “(conflict)”.';

  @override
  String get syncConflictNothing => '—';

  @override
  String get syncForgetTitle => 'Delete credentials?';

  @override
  String get syncForgetBody =>
      'Address, user and app password are removed from this device. The sync file on the server is left as it is.';

  @override
  String get syncFieldName => 'Name';

  @override
  String get syncFieldNote => 'Note';

  @override
  String get syncFieldRating => 'Stars';

  @override
  String get syncFieldVisited => 'Visited';

  @override
  String get syncFieldList => 'Folder';

  @override
  String get syncFieldCategory => 'Category';

  @override
  String get syncFieldAddress => 'Address';

  @override
  String get syncFieldWebsite => 'Website';

  @override
  String get syncFieldPhone => 'Phone';

  @override
  String get syncFieldHours => 'Opening hours';

  @override
  String get syncFieldImages => 'Images';

  @override
  String get syncFieldTags => 'Tags';

  @override
  String get syncFieldHidden => 'Hidden on map';

  @override
  String get syncFieldSort => 'Order';

  @override
  String get preventProfiling => 'Prevent profiling';

  @override
  String get preventProfilingExplain =>
      'Asks after the configured number of reviews per ID whether a new ID should be created.';

  @override
  String get preventProfilingInfoTooltip => 'What does this do?';

  @override
  String get preventProfilingInfoTitle => 'Prevent profiling';

  @override
  String get preventProfilingInfoBody =>
      'After the configured number of published reviews, the app asks before the next review whether a new ID should be created. The default is 7 reviews per ID, so it asks before the 8th.\n\nThis makes it harder for Mangrove to attribute all reviews to a single profile. It is not a guarantee: the same nickname, the same images, exact timestamps, places and network addresses can still link IDs. Each ID should therefore have its own nickname.\n\nEvery ID needs a backup. If an ID is removed, its reviews can no longer be edited or deleted here.';

  @override
  String get reviewsPerIdentity => 'Reviews per ID';

  @override
  String get reviewsPerIdentityExplain =>
      'After this many published reviews, the app asks before the next one whether a new ID should be created.';

  @override
  String get reviewsPerIdentityInvalid =>
      'Please enter a number between 2 and 100.';

  @override
  String reviewsPerIdentitySaved(int count) {
    return 'Saved: $count reviews per ID.';
  }

  @override
  String get identitiesSection => 'Identities';

  @override
  String get identitiesExplain =>
      'The main ID signs new reviews; older reviews stay editable through their own ID. Signing happens on this device – Mangrove only receives the public part.';

  @override
  String get identityNew => 'New ID';

  @override
  String get identityNewExplain =>
      'The new ID becomes the main ID and signs the next reviews.';

  @override
  String get identityOwnPassphrase => 'Own passphrase for this ID';

  @override
  String get identityOwnPassphraseExplain =>
      'Otherwise the master passphrase applies. An own passphrase protects this ID separately but has to be remembered.';

  @override
  String get identityCreate => 'Create';

  @override
  String get identityCreated => 'New ID created.';

  @override
  String get identityOwnPassphraseShort => 'own passphrase';

  @override
  String get identityMasterPassphraseShort => 'master passphrase';

  @override
  String get identityNeedsBackup => 'not backed up yet';

  @override
  String get identityBackupStale => 'backup with old passphrase';

  @override
  String get identityUnnamed => 'No nickname';

  @override
  String identityReviewCount(int count) {
    return '$count reviews';
  }

  @override
  String get identityActions => 'Actions';

  @override
  String get identityShowReviews => 'Show reviews';

  @override
  String get identityNickname => 'Change nickname';

  @override
  String identityReviewsTitle(String name) {
    return 'Reviews by $name';
  }

  @override
  String get identityReviewsEmpty => 'This ID has no published reviews yet.';

  @override
  String get identityMakeActive => 'Use as main ID';

  @override
  String identityActivated(String name) {
    return '$name is now the main ID.';
  }

  @override
  String get identityPassphrase => 'Passphrase';

  @override
  String get identityChangeOwn => 'Change own passphrase';

  @override
  String get identitySetOwn => 'Set own passphrase';

  @override
  String get identityUseMaster => 'Use master passphrase';

  @override
  String get identityRemove => 'Remove ID';

  @override
  String get identityRemoveTitle => 'Remove ID?';

  @override
  String get identityRemoveBody =>
      'The ID is removed from this device. A backup remains valid.';

  @override
  String identityRemoveWithReviews(int count) {
    return 'This ID has $count published reviews. After removal they can no longer be edited or deleted here.';
  }

  @override
  String get identityRemoved => 'ID removed.';

  @override
  String identityNewPassphraseBody(int min) {
    return 'The new ID needs a passphrase of at least $min characters.';
  }

  @override
  String get identitiesBackupTitle => 'Back up all IDs';

  @override
  String identitiesBackupBody(int min) {
    return 'The file contains all IDs but no places. It is encrypted with a passphrase of at least $min characters.';
  }

  @override
  String get identitiesBackupAll => 'Back up all IDs';

  @override
  String get identitiesRestoreBody =>
      'This is the “Back up all IDs” file. It is encrypted with its own passphrase – not with the passphrase of your Mangrove ID.';

  @override
  String identitiesRestored(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count IDs restored.',
      one: '1 ID restored.',
    );
    return '$_temp0';
  }

  @override
  String get passphraseChangeTitle => 'Change passphrase';

  @override
  String get passphraseChangeCurrentBody =>
      'Enter the current passphrase first.';

  @override
  String passphraseChangeNewBody(int min) {
    return 'The new passphrase must be at least $min characters long.';
  }

  @override
  String get passphraseNew => 'New passphrase';

  @override
  String get passphraseChangeMaster => 'Change master passphrase';

  @override
  String get passphraseChangedTitle => 'Passphrase changed';

  @override
  String get passphraseChangedBody =>
      'The ID is the same. Old backups remain valid but only open with the old passphrase. If the old passphrase was compromised, only a new ID helps. Download a new backup now.';

  @override
  String get passphraseChangedLater => 'Later';

  @override
  String get passphraseChangedBackup => 'New backup';

  @override
  String get progressReencrypting => 'Re-sealing envelopes …';

  @override
  String get passphraseOwnBody => 'This ID has its own passphrase.';

  @override
  String get passphraseOwn => 'Own passphrase';

  @override
  String get passphraseWrongOwn => 'The own passphrase is not correct.';

  @override
  String get profilingPromptTitle => 'Create a new ID?';

  @override
  String profilingPromptBody(int count, int limit) {
    return 'This ID has $count published reviews (configured: $limit per ID). A new ID prevents Mangrove from attributing all reviews to one profile.';
  }

  @override
  String get profilingKeep => 'Continue with this ID';

  @override
  String get profilingNewIdentity => 'Create new ID';

  @override
  String dataImportIdentitiesSkipped(int count) {
    return '$count IDs in the file were damaged or over the limit and were skipped.';
  }

  @override
  String get keyUnreadable =>
      'The stored key file is unreadable. Restore it from a backup.';

  @override
  String get showPointsOnMap => 'Show this folder\'s points on the map';

  @override
  String get hidePointsOnMap => 'Hide this folder\'s points on the map';
}
