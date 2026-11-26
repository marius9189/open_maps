// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for German (`de`).
class AppLocalizationsDe extends AppLocalizations {
  AppLocalizationsDe([String locale = 'de']) : super(locale);

  @override
  String get appTitle => 'Karte';

  @override
  String get languageToggle => 'Sprache wechseln';

  @override
  String get cancel => 'Abbrechen';

  @override
  String get save => 'Speichern';

  @override
  String get delete => 'Entfernen';

  @override
  String get back => 'Zurück';

  @override
  String get nameLabel => 'Name';

  @override
  String get noteLabel => 'Notiz';

  @override
  String get searchHint => 'Ort, Adresse oder POI suchen';

  @override
  String get clearSearch => 'Suche leeren';

  @override
  String get locationUnavailable =>
      'Standort nicht verfügbar – im Browser erlauben?';

  @override
  String get searchUnavailable => 'Suche gerade nicht erreichbar.';

  @override
  String get filterDropped =>
      'Im Kartenbereich nichts gefunden – Filter aufgehoben.';

  @override
  String get viewportOnly => 'Nur im Kartenbereich';

  @override
  String get searchInViewport => 'Im Kartenbereich suchen';

  @override
  String get viewportScope => 'Kartenausschnitt';

  @override
  String resultsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Treffer',
      one: '1 Treffer',
    );
    return '$_temp0';
  }

  @override
  String get hideResults => 'Trefferliste ausblenden';

  @override
  String get expandResults => 'Trefferliste einblenden';

  @override
  String get collapseResults => 'Trefferliste verkleinern';

  @override
  String get savePlace => 'Ort merken';

  @override
  String get myPlaces => 'Meine Orte';

  @override
  String get locationDenied => 'Standort nicht erlaubt';

  @override
  String get myLocation => 'Mein Standort';

  @override
  String get addPlaceTooltip =>
      'Ort merken (oder Rechtsklick/Langdruck auf der Karte)';

  @override
  String get loadMore => 'Weitere Treffer laden';

  @override
  String get loading => 'Lädt …';

  @override
  String get ownPlace => 'Eigener Ort';

  @override
  String noResultsFor(String query) {
    return 'Kein Treffer für „$query“.';
  }

  @override
  String get placeGone => 'Dieser Ort ist nicht mehr gespeichert.';

  @override
  String get visited => 'Besucht';

  @override
  String get edit => 'Bearbeiten';

  @override
  String get reviews => 'Bewertungen';

  @override
  String get remember => 'Merken';

  @override
  String get savedReviewPrivate =>
      'Als Ort gemerkt. Deine Bewertung bleibt privat.';

  @override
  String savedNamed(String name) {
    return '„$name“ gemerkt.';
  }

  @override
  String get poiFooter =>
      'POI aus OpenStreetMap · ODbL · Kontextmenü für Details';

  @override
  String get sourceOsm => 'Aus OpenStreetMap';

  @override
  String get sourcePhoton => 'Über Photon gefunden';

  @override
  String get sourceImport => 'Importiert';

  @override
  String get sourceSelf => 'Selbst angelegt';

  @override
  String get addPlaceTitle => 'Ort merken';

  @override
  String get editPlaceTitle => 'Ort bearbeiten';

  @override
  String get nameRequired => 'Bitte einen Namen eintragen';

  @override
  String get categoryLabel => 'Kategorie';

  @override
  String get yourStarsPrivate => 'Deine Sterne (privat)';

  @override
  String get noteHintEditor => 'Was willst du dir merken?';

  @override
  String coordsPrivate(String lat, String lon) {
    return '$lat, $lon · privat, nur auf diesem Gerät';
  }

  @override
  String savedDuplicate(String name) {
    return '„$name“ gab es hier schon – ergänzt.';
  }

  @override
  String get savedToast => 'Gespeichert.';

  @override
  String get deletePlaceTitle => 'Ort entfernen?';

  @override
  String deletePlaceBody(String name) {
    return '„$name“ wird von deiner Karte genommen.';
  }

  @override
  String get savedFolder => 'Gespeichert';

  @override
  String get ratedFolder => 'Meine Bewertungen';

  @override
  String get folderFallback => 'Ordner';

  @override
  String get newFolder => 'Neuer Ordner';

  @override
  String get create => 'Anlegen';

  @override
  String movePlace(String name) {
    return '„$name“ verschieben';
  }

  @override
  String get filterHint => 'Name, Notiz, Tag oder Kategorie';

  @override
  String get move => 'Verschieben';

  @override
  String placeCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Orte',
      one: '1 Ort',
    );
    return '$_temp0';
  }

  @override
  String get emptySaved => 'Noch nichts gespeichert.';

  @override
  String get emptyVisited => 'Noch kein Ort als besucht markiert.';

  @override
  String get emptyRated => 'Noch keine eigene Bewertung abgegeben.';

  @override
  String get emptyList => 'Dieser Ordner ist noch leer.';

  @override
  String get emptyRoot =>
      'Noch nichts gemerkt. Tippe auf der Karte einen Ort an.';

  @override
  String get yourReview => 'Deine Bewertung';

  @override
  String get private => 'privat';

  @override
  String get noStars => 'Noch keine Sterne';

  @override
  String ratingOfFive(int rating) {
    return '$rating von 5';
  }

  @override
  String get noteHintReview => 'Was ist dir aufgefallen?';

  @override
  String get saveReview => 'Bewertung speichern';

  @override
  String get notSavedYet => 'Noch nicht gespeichert';

  @override
  String get savedStatus => 'Gespeichert';

  @override
  String get tapStarsHint => 'Sterne antippen und Notiz schreiben';

  @override
  String get description => 'Beschreibung';

  @override
  String get address => 'Adresse';

  @override
  String get openingHours => 'Öffnungszeiten';

  @override
  String get website => 'Website';

  @override
  String get phone => 'Telefon';

  @override
  String get cuisine => 'Küche';

  @override
  String get wheelchair => 'Barrierefrei';

  @override
  String get operator => 'Betreiber';

  @override
  String copied(String label) {
    return '$label kopiert';
  }

  @override
  String copyLabel(String label) {
    return '$label kopieren';
  }

  @override
  String get osmContributors => 'Angaben von OpenStreetMap-Mitwirkenden · ODbL';

  @override
  String get wheelchairYes => 'ja';

  @override
  String get wheelchairLimited => 'eingeschränkt';

  @override
  String get wheelchairNo => 'nein';

  @override
  String get wikipedia => 'Wikipedia';

  @override
  String get wikiAttribution => 'Inhalte von Wikipedia · CC BY-SA 4.0';

  @override
  String get less => 'weniger';

  @override
  String get more => 'mehr';

  @override
  String get article => 'Artikel';

  @override
  String get mangroveUnavailable => 'Mangrove ist gerade nicht erreichbar.';

  @override
  String get noReviews => 'Noch keine Bewertung bei Mangrove.';

  @override
  String get mangroveSource => 'Quelle: Mangrove Reviews, CC BY 4.0';

  @override
  String reviewsSummary(String average, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Bewertungen',
      one: '1 Bewertung',
    );
    return '$average · $_temp0';
  }

  @override
  String get reviewsLicense =>
      'Bewertungen von Mangrove Reviews · Lizenz je Eintrag';

  @override
  String starsTooltip(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Sterne',
      one: '1 Stern',
    );
    return '$_temp0';
  }

  @override
  String get categoryBakery => 'Bäckerei';

  @override
  String get categoryCafe => 'Café';

  @override
  String get categoryRestaurant => 'Restaurant';

  @override
  String get categoryBar => 'Bar';

  @override
  String get categoryPub => 'Kneipe';

  @override
  String get categoryFastFood => 'Imbiss';

  @override
  String get categoryIceCream => 'Eis';

  @override
  String get categoryBiergarten => 'Biergarten';

  @override
  String get categorySupermarket => 'Supermarkt';

  @override
  String get categoryConvenience => 'Kiosk';

  @override
  String get categoryGreengrocer => 'Obst und Gemüse';

  @override
  String get categoryButcher => 'Metzgerei';

  @override
  String get categoryMarketplace => 'Wochenmarkt';

  @override
  String get categoryPharmacy => 'Apotheke';

  @override
  String get categoryDoctors => 'Arzt';

  @override
  String get categoryDentist => 'Zahnarzt';

  @override
  String get categoryHospital => 'Krankenhaus';

  @override
  String get categoryVeterinary => 'Tierarzt';

  @override
  String get categorySchool => 'Schule';

  @override
  String get categoryKindergarten => 'Kita';

  @override
  String get categoryLibrary => 'Bibliothek';

  @override
  String get categoryUniversity => 'Hochschule';

  @override
  String get categoryBank => 'Bank';

  @override
  String get categoryAtm => 'Geldautomat';

  @override
  String get categoryPost => 'Post';

  @override
  String get categoryLaundry => 'Wäscherei';

  @override
  String get categoryRepair => 'Reparatur';

  @override
  String get categoryHairdresser => 'Friseur';

  @override
  String get categoryHotel => 'Hotel';

  @override
  String get categoryGuestHouse => 'Pension';

  @override
  String get categoryCampSite => 'Campingplatz';

  @override
  String get categoryPark => 'Park';

  @override
  String get categoryPlayground => 'Spielplatz';

  @override
  String get categorySportsCentre => 'Sportanlage';

  @override
  String get categorySwimmingPool => 'Schwimmbad';

  @override
  String get categoryCinema => 'Kino';

  @override
  String get categoryTheatre => 'Theater';

  @override
  String get categoryMuseum => 'Museum';

  @override
  String get categoryViewpoint => 'Aussichtspunkt';

  @override
  String get categoryBusStop => 'Haltestelle';

  @override
  String get categoryParking => 'Parkplatz';

  @override
  String get categoryFuel => 'Tankstelle';

  @override
  String get categoryBicycleRepair => 'Fahrradwerkstatt';

  @override
  String get categoryToilets => 'Toilette';

  @override
  String get categoryDrinkingWater => 'Trinkwasser';

  @override
  String get categoryBench => 'Sitzbank';

  @override
  String get categoryOther => 'Sonstiges';

  @override
  String get categoryClothes => 'Kleidung';

  @override
  String get categoryShoes => 'Schuhe';

  @override
  String get categoryBooks => 'Bücher';

  @override
  String get categoryStationery => 'Schreibwaren';

  @override
  String get categoryElectronics => 'Elektronik';

  @override
  String get categoryFlorist => 'Blumen';

  @override
  String get categoryOptician => 'Optik';

  @override
  String get categoryJewelry => 'Schmuck';

  @override
  String get categoryFurniture => 'Möbel';

  @override
  String get categoryHardware => 'Baumarkt';

  @override
  String get categorySports => 'Sportgeschäft';

  @override
  String get categoryToys => 'Spielwaren';

  @override
  String get categoryGift => 'Geschenke';

  @override
  String get categoryBicycle => 'Fahrradladen';

  @override
  String get categoryBeauty => 'Kosmetik';

  @override
  String get categoryTravelAgency => 'Reisebüro';

  @override
  String get categoryCarRental => 'Mietwagen';

  @override
  String get categoryCaravanSite => 'Wohnmobilstellplatz';

  @override
  String get categoryMotel => 'Motel';

  @override
  String get categoryApartment => 'Ferienwohnung';

  @override
  String get categoryAttraction => 'Sehenswürdigkeit';

  @override
  String get categoryInformation => 'Touristeninfo';

  @override
  String get categoryGallery => 'Galerie';

  @override
  String get categoryFitnessCentre => 'Fitnessstudio';

  @override
  String get categoryStadium => 'Stadion';

  @override
  String get categoryRailwayStation => 'Bahnhof';

  @override
  String get categoryTaxi => 'Taxi';

  @override
  String get categoryCarRepair => 'Werkstatt';

  @override
  String get categoryPlaceOfWorship => 'Religiöser Ort';

  @override
  String get categoryCommunityCentre => 'Gemeindezentrum';

  @override
  String get categoryTownhall => 'Rathaus';

  @override
  String get categoryPolice => 'Polizei';

  @override
  String get groupEssen => 'Essen & Trinken';

  @override
  String get groupEinkaufen => 'Einkaufen';

  @override
  String get groupGesundheit => 'Gesundheit';

  @override
  String get groupBildung => 'Bildung';

  @override
  String get groupDienstleistung => 'Dienstleistungen';

  @override
  String get groupUnterkunft => 'Unterkunft';

  @override
  String get groupFreizeit => 'Freizeit & Kultur';

  @override
  String get groupVerkehr => 'Verkehr';

  @override
  String get groupSonstiges => 'Sonstiges';

  @override
  String get placeFallback => 'Ort';

  @override
  String get expandDetails => 'Details einblenden';

  @override
  String get collapseDetails => 'Verkleinern';

  @override
  String get close => 'Schließen';

  @override
  String get categorySearchFallback =>
      'Kategoriensuche nicht erreichbar - nach Namen gesucht.';
}
