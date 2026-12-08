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
  String get languageSection => 'Sprache';

  @override
  String get languageSystem => 'Systemsprache';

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
      'Standort nicht verfügbar - im Browser erlauben?';

  @override
  String get mapLoadingSlow =>
      'Die Karte lädt noch. Vielleicht fehlt die Verbindung.';

  @override
  String get mapReload => 'Erneut laden';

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
  String get orientNorth => 'Nach Norden ausrichten';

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
  String get moreActions => 'Weitere Aktionen';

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
  String get placeSection => 'Ort';

  @override
  String get privateReviewSection => 'Deine Bewertung (privat)';

  @override
  String get discardDraftTitle => 'Entwurf verwerfen?';

  @override
  String get discardDraftBody =>
      'Die Eingaben zu diesem Ort sind noch nicht gespeichert.';

  @override
  String get discardDraftKeep => 'Weiter bearbeiten';

  @override
  String get discardDraftDiscard => 'Verwerfen';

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
  String get removePlace => 'Ort entfernen';

  @override
  String get deletePlaceTitle => 'Ort entfernen?';

  @override
  String deletePlaceBody(String name) {
    return '„$name“ wird von deiner Karte genommen.';
  }

  @override
  String get savedFolder => 'Gespeichert';

  @override
  String get privateFolder => 'Private Bewertungen';

  @override
  String get publishedFolder => 'Veröffentlichte Bewertungen';

  @override
  String get emptyPublished =>
      'Noch keine Bewertung bei Mangrove veröffentlicht.';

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
  String ratingOfFive(int rating) {
    return '$rating von 5';
  }

  @override
  String get noteHintReview => 'Was ist dir aufgefallen?';

  @override
  String get saveReview => 'Privat speichern';

  @override
  String get addImages => 'Bilder hinzufügen';

  @override
  String get addImagesOwn => 'Eigenes Bild auswählen';

  @override
  String get addImagesLimit => 'Höchstens fünf Bilder je Bewertung.';

  @override
  String addImagesFromPrivate(int count) {
    return 'Aus privater Bewertung übernehmen ($count)';
  }

  @override
  String addImagesFromPublished(int count) {
    return 'Aus veröffentlichter Bewertung übernehmen ($count)';
  }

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
  String get sectionOsmInfo => 'OSM-Infos';

  @override
  String get privateLabel => 'Privat';

  @override
  String get mangroveSection => 'Bei Mangrove';

  @override
  String get reviewsOthers => 'Bewertungen anderer';

  @override
  String get sources => 'Quellen';

  @override
  String wikiMoreArticles(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count weitere Artikel',
      one: 'Ein weiterer Artikel',
    );
    return '$_temp0';
  }

  @override
  String get wikiFewerArticles => 'Weniger anzeigen';

  @override
  String get wikipedia => 'Wikipedia in der Nähe';

  @override
  String get wikiAttribution => 'Inhalte von Wikipedia · CC BY-SA 4.0';

  @override
  String get wikiLoadMore => 'Weitere laden';

  @override
  String get wikiNearbyExplain =>
      'Zeigt Artikel aus der Umgebung bei Orten an.';

  @override
  String get wikiNameSearch => 'Namenssuche';

  @override
  String get wikiNameSearchExplain =>
      'Auch Artikel zu Ketten und Läden mit eigenem Wikipedia-Artikel zeigen.';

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
  String get reviewAnonymous => 'Anonym';

  @override
  String get mangroveSource => 'Quelle: Mangrove Reviews, CC BY-SA 4.0';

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
  String houseNumberFallback(String number) {
    return 'Hausnummer $number';
  }

  @override
  String get expandDetails => 'Details einblenden';

  @override
  String get collapseDetails => 'Verkleinern';

  @override
  String get close => 'Schließen';

  @override
  String get categorySearchFallback =>
      'Kategoriensuche nicht erreichbar - nach Namen gesucht.';

  @override
  String get publishReview => 'Bewertung bei Mangrove veröffentlichen';

  @override
  String get publishReviewAction => 'Veröffentlichen';

  @override
  String get publishReviewHint =>
      'Sterne und Notiz gehen öffentlich an Mangrove. Dein Schlüssel bleibt auf diesem Gerät.';

  @override
  String get publishSeparate =>
      'Deine öffentliche Bewertung. Sie steht getrennt neben der privaten oben und lässt sich hier ändern oder löschen.';

  @override
  String get publishNotOsmHint =>
      'Dieser Ort ist nicht in OpenStreetMap. Die Bewertung erscheint als Mangrove-Bewertungspunkt, nicht als OSM-POI.';

  @override
  String get publishOsmChecking =>
      'Prüfe, ob es den Ort in OpenStreetMap gibt …';

  @override
  String publishOsmLinked(String name) {
    return 'Wird dem OSM-POI „$name“ zugeordnet.';
  }

  @override
  String get publishNewPoint => 'Neuer Punkt';

  @override
  String get publishAdoptOsm => 'Beim POI veröffentlichen';

  @override
  String get publishAdoptReview => 'Dort veröffentlichen';

  @override
  String get publishPlaceNameLabel => 'Name des Ortes';

  @override
  String get publishPlaceNameHelp =>
      'Der Name geht mit der Bewertung an Mangrove; darüber wird sie wiedergefunden.';

  @override
  String get publishDuplicateOsmTitle => 'Ort schon in OpenStreetMap?';

  @override
  String publishDuplicateOsmBody(String name) {
    return '„$name“ gibt es hier schon als OSM-POI. Soll die Bewertung dort erscheinen, statt einen zweiten Punkt anzulegen?';
  }

  @override
  String get publishDuplicateReviewTitle => 'Bewertung schon vorhanden?';

  @override
  String publishDuplicateReviewBody(String name) {
    return 'Zu „$name“ gibt es hier bereits eine Mangrove-Bewertung. Soll deine Bewertung dort erscheinen, statt einen zweiten Punkt anzulegen?';
  }

  @override
  String get publishDuplicateContinue => 'Trotzdem veröffentlichen';

  @override
  String get publishSuggestOsmTitle => 'Auch bei OpenStreetMap vorschlagen?';

  @override
  String get publishSuggestOsmBody =>
      'Der Ort fehlt in OpenStreetMap. Soll eine Notiz mit Name, Kategorie und Position dorthin gehen? OSM-Mitwirkende prüfen den Vorschlag.';

  @override
  String get publishSuggestOsmAction => 'Vorschlagen';

  @override
  String get publishSuggestOsmLater => 'Nicht jetzt';

  @override
  String get publishOpinionHint => 'Was sollen andere lesen?';

  @override
  String get publishPreview => 'Vorschau';

  @override
  String get publishNoText => 'Kein Text';

  @override
  String get publishChanges => 'Änderungen veröffentlichen';

  @override
  String get publishEdited => 'Änderung veröffentlicht.';

  @override
  String get publishDelete => 'Löschen';

  @override
  String get publishDeleteTitle => 'Bewertung bei Mangrove löschen?';

  @override
  String get publishDeleteBody =>
      'Sie verschwindet aus dem offenen Datensatz. Mangrove behält den Vermerk, dass sie gelöscht wurde; rückgängig machen lässt sich das nicht. Eine neue Bewertung ist später möglich.';

  @override
  String get publishDeleteConfirm => 'Löschen';

  @override
  String get publishDeleteDone => 'Bei Mangrove gelöscht.';

  @override
  String publishPublishedAt(String date) {
    return 'Veröffentlicht am $date';
  }

  @override
  String publishEditedAt(String date) {
    return 'Zuletzt geändert am $date';
  }

  @override
  String publishDeletedAt(String date) {
    return 'Bei Mangrove gelöscht am $date';
  }

  @override
  String publishChanged(String date) {
    return 'Veröffentlicht am $date – hier stehen noch nicht veröffentlichte Änderungen.';
  }

  @override
  String get publishNeedStars => 'Erst Sterne vergeben.';

  @override
  String get publishWorking => 'Wird veröffentlicht …';

  @override
  String get publishDone => 'Bei Mangrove veröffentlicht.';

  @override
  String publishFailed(String reason) {
    return 'Nicht veröffentlicht: $reason';
  }

  @override
  String publishNotRemembered(String reason) {
    return 'Veröffentlicht, aber nicht lokal gemerkt ($reason). Nicht noch einmal senden, sonst steht die Bewertung doppelt bei Mangrove.';
  }

  @override
  String publishDeleteNotRemembered(String reason) {
    return 'Bei Mangrove gelöscht, aber nicht lokal gemerkt ($reason). Nicht noch einmal löschen.';
  }

  @override
  String get publishKeyTitleUnlock => 'Schlüssel entsperren';

  @override
  String keyBodyCreate(int count) {
    return 'Die Passphrase schützt deinen Schlüssel und muss mindestens $count Zeichen haben. Ohne sie ist er nicht mehr zu benutzen – es gibt keine Wiederherstellung, also sichere ihn gleich.';
  }

  @override
  String get keyBodyUnlock =>
      'Passphrase eingeben, um die Bewertung zu signieren.';

  @override
  String get passphrase => 'Passphrase';

  @override
  String get passphraseMangrove => 'Passphrase der Mangrove-ID';

  @override
  String get passphraseWrongMangrove =>
      'Die Passphrase der Mangrove-ID stimmt nicht.';

  @override
  String get passphraseRepeat => 'Passphrase wiederholen';

  @override
  String get passphraseMismatch => 'Die Passphrasen stimmen nicht überein.';

  @override
  String get passphraseEmpty => 'Bitte eine Passphrase eingeben.';

  @override
  String passphraseTooShort(int count) {
    return 'Mindestens $count Zeichen.';
  }

  @override
  String get pasteFromClipboard => 'Einfügen';

  @override
  String get pasteUnavailable => 'Zwischenablage leer oder nicht lesbar.';

  @override
  String get pasteBlocked =>
      'Der Browser gibt die Zwischenablage nicht heraus. Füge die Passphrase direkt im Feld ein (Strg+V, am iPhone im Feld lange drücken). Damit der Knopf wieder geht, erlaube den Zugriff in den Seiteneinstellungen.';

  @override
  String get unlock => 'Entsperren';

  @override
  String get publishLock => 'Schlüssel sperren';

  @override
  String get backupSaved => 'Sicherung als Datei gespeichert.';

  @override
  String get settingsTitle => 'Einstellungen';

  @override
  String get settingsMangroveTitle => 'Mangrove-Bewertungen';

  @override
  String get settingsMangroveHint =>
      'Nickname, Signaturschlüssel und eigene Bewertungen';

  @override
  String get mapReviewPoints => 'Bewertungspunkte auf der Karte';

  @override
  String get mapReviewPointsExplain =>
      'Zeigt Orte mit Mangrove-Bewertungen auch dann, wenn OSM dort keinen POI mehr kennt. Diese Punkte bleiben von OSM-POIs getrennt.';

  @override
  String get reviewPointResult => 'Bewertungspunkt · Mangrove';

  @override
  String reviewPointClosed(String date) {
    return 'Dauerhaft geschlossen · seit $date nicht mehr in OSM';
  }

  @override
  String get settingsDataTitle => 'Daten exportieren/importieren';

  @override
  String get settingsDataHint =>
      'Orte, Listen, Einstellungen und Signaturschlüssel als Datei';

  @override
  String get settingsWikipediaHint =>
      'Abschnitt in den Ortsdetails und Namenssuche';

  @override
  String get settingsWikipediaTitle => 'Wikipedia';

  @override
  String get settingsLegalTitle => 'Rechtliches';

  @override
  String get settingsLegalHint => 'Lizenzen und Hinweise';

  @override
  String get settingsBack => 'Zurück';

  @override
  String get keyNone => 'Kein Signaturschlüssel hinterlegt.';

  @override
  String get keyCreate => 'Schlüssel anlegen';

  @override
  String get keyCreated => 'Schlüssel angelegt.';

  @override
  String get keyRestore => 'Aus Sicherung wiederherstellen';

  @override
  String get keyRestored => 'Schlüssel wiederhergestellt.';

  @override
  String get keyBackupNow => 'Jetzt sichern';

  @override
  String get keyLocked => 'Schlüssel gesperrt.';

  @override
  String get progressCreatingKey => 'Schlüssel wird angelegt …';

  @override
  String get progressRestoringKey => 'Sicherung wird geprüft …';

  @override
  String get progressUnlocking => 'Schlüssel wird entsperrt …';

  @override
  String get progressEncryptingExport => 'Export wird verschlüsselt …';

  @override
  String get progressDecryptingImport => 'Import wird entschlüsselt …';

  @override
  String get backupPicking => 'Datei auswählen …';

  @override
  String get syncReviews => 'Eigene Bewertungen abrufen';

  @override
  String get syncReviewsEmpty =>
      'Keine eigenen Bewertungen bei Mangrove gefunden.';

  @override
  String syncReviewsDone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Bewertungen abgerufen.',
      one: '1 Bewertung abgerufen.',
    );
    return '$_temp0';
  }

  @override
  String syncReviewsFailed(String reason) {
    return 'Abruf fehlgeschlagen: $reason';
  }

  @override
  String get backupImpossibleTitle => 'Sicherung hier nicht möglich';

  @override
  String get backupImpossibleBody =>
      'Diese Plattform hat keinen Dateidialog, deshalb lässt sich der Schlüssel hier nicht sichern. Dringend empfohlen: sichere ihn in der Browser-Fassung der App. Ohne Sicherungsdatei ist die Identität weg, sobald die Browserdaten geräumt werden – und deine Bewertungen lassen sich dann nicht mehr ändern oder löschen.';

  @override
  String get dataSection => 'Meine Daten';

  @override
  String get dataExplain =>
      'Orte, Listen, Meldungen an OpenStreetMap, Einstellungen und der Signaturschlüssel als eine Datei. Offen als JSON für andere Werkzeuge oder verschlüsselt mit einer eigenen Passphrase. Der Signaturschlüssel bleibt dabei zusätzlich durch seine Mangrove-Passphrase geschützt; das OSM-Token ist nie dabei.';

  @override
  String get dataExport => 'Daten exportieren';

  @override
  String get dataImport => 'Daten importieren';

  @override
  String get dataExportTitle => 'Daten exportieren';

  @override
  String get dataExportExplain =>
      'Der Export enthält deine Orte, Listen und Einstellungen. Auf Wunsch kommt der Signaturschlüssel mit. Unverschlüsselt ist alles außer dem Schlüssel mit jedem Texteditor lesbar; der Schlüssel liegt auch dann nur als verschlüsselter Umschlag darin. Verschlüsselt schützt eine eigene Passphrase die ganze Datei. Diese Export-Passphrase ist neu und unabhängig von der Passphrase deiner Mangrove-ID.';

  @override
  String get dataExportPlain => 'Unverschlüsselt';

  @override
  String get dataExportEncrypted => 'Verschlüsselt';

  @override
  String get dataExportIncludeIdentity => 'Mangrove-ID einschließen';

  @override
  String get dataExportIdentityNeedsPassphrase =>
      'Der Schlüssel bleibt durch die Passphrase der Mangrove-ID geschützt. Diese Passphrase wird auch nach einem Import zum Entsperren und Signieren gebraucht.';

  @override
  String get dataExportWithoutIdentity =>
      'Ohne Häkchen bleibt die Mangrove-ID auf diesem Gerät; der Export enthält dann nur Orte, Listen und Einstellungen.';

  @override
  String get dataExportPassphraseTitle => 'Passphrase für den Export';

  @override
  String dataExportPassphraseBody(int min) {
    return 'Diese Passphrase schützt nur diese Exportdatei. Sie ist nicht die Passphrase deiner Mangrove-ID, wird nirgends gespeichert und ist ohne sie nicht wieder zu öffnen. Mindestens $min Zeichen.';
  }

  @override
  String dataExportSaved(String name) {
    return 'Daten als $name gespeichert.';
  }

  @override
  String get dataExportRejected =>
      'Der Browser hat den Download nicht angenommen. Es liegt keine Exportdatei vor.';

  @override
  String dataExportFailed(String reason) {
    return 'Export fehlgeschlagen: $reason';
  }

  @override
  String get dataPicking => 'Exportdatei auswählen …';

  @override
  String get dataImportPassphraseTitle => 'Verschlüsselten Export öffnen';

  @override
  String get dataImportPassphraseBody =>
      'Die Datei ist mit der Export-Passphrase verschlüsselt. Das ist eine andere Passphrase als die deiner Mangrove-ID.';

  @override
  String get dataImportConfirmTitle => 'Daten importieren?';

  @override
  String dataImportConfirmBody(int saved, int kept) {
    return 'Der Import übernimmt $saved Einträge und behält $kept bei.';
  }

  @override
  String dataImportOverwriteWarning(int overwritten) {
    return '$overwritten Einträge aus der Datei sind neuer und ersetzen die Fassung auf diesem Gerät. Wenn du den jetzigen Stand behalten willst, exportiere ihn vorher.';
  }

  @override
  String get dataImportSettingsChange =>
      'Die Einstellungen aus der Datei werden ebenfalls übernommen.';

  @override
  String get dataImportIncludeIdentity =>
      'Mangrove-IDs aus der Datei übernehmen';

  @override
  String get dataImportIdentityNeedsPassphrase =>
      'Ihre Passphrasen werden erst beim Benutzen abgefragt.';

  @override
  String get dataImportWithoutIdentity =>
      'Die IDs aus der Datei werden nicht übernommen; vorhandene auf diesem Gerät bleiben unverändert.';

  @override
  String get dataImportIdentityIncluded =>
      'Neue IDs kommen hinzu. Vorhandene bleiben unverändert.';

  @override
  String get progressFetchingReviews => 'Eigene Bewertungen werden abgerufen …';

  @override
  String get dataImportExportFirstHint =>
      'Vor dem Import kannst du den aktuellen Stand als Datei sichern.';

  @override
  String get dataImportExportFirst => 'Erst exportieren';

  @override
  String get dataImportConfirm => 'Importieren';

  @override
  String get dataImportKeyInstalled => 'Mangrove-IDs aus der Datei übernommen.';

  @override
  String dataImportDone(int saved, int kept) {
    return 'Daten importiert: $saved übernommen, $kept beibehalten.';
  }

  @override
  String get dataImportNothing =>
      'Nichts zu übernehmen – der vorhandene Stand ist überall gleich alt oder neuer.';

  @override
  String dataImportFailed(String reason) {
    return 'Import fehlgeschlagen: $reason';
  }

  @override
  String get licensesTitle => 'Lizenzen der verwendeten Pakete';

  @override
  String get publishNoKeyTitle => 'Noch kein Signaturschlüssel';

  @override
  String get publishNoKeyBody =>
      'Ohne Schlüssel kann keine Bewertung veröffentlicht werden – er unterschreibt sie. Du kannst ihn in den Einstellungen anlegen und dort gleich sichern. Wenn du das nicht möchtest, speichere die Bewertung oben privat.';

  @override
  String get publishNoKeySettings => 'Schlüssel anlegen oder importieren';

  @override
  String get publishNoKeyShort =>
      'Ohne Signaturschlüssel kann die App die Bewertung nicht signieren – Mangrove nimmt nur signierte Einträge an.';

  @override
  String get nicknameSection => 'Nickname';

  @override
  String get nicknameExplain =>
      'Der Nickname erscheint beim Veröffentlichen öffentlich als Name neben deinen Sternen auf Mangrove. Er gehört zu dieser ID; ohne Nickname erscheint ihre Bewertung anonym.';

  @override
  String get nicknameLabel => 'Nickname';

  @override
  String get nicknameHint => 'leer lassen für anonym';

  @override
  String get nicknameSaved => 'Nickname gespeichert.';

  @override
  String publishConsentNamed(String nickname) {
    return 'Als Name erscheint: $nickname';
  }

  @override
  String get publishConsentUnnamed =>
      'Ohne Nickname erscheint die Bewertung als anonym.';

  @override
  String backupFailed(String reason) {
    return 'Sicherung fehlgeschlagen: $reason';
  }

  @override
  String get publishOpinionTooLong =>
      'Die Notiz ist länger als 1000 Zeichen – Mangrove nimmt höchstens 1000.';

  @override
  String get publishConsentTitle => 'Bei Mangrove veröffentlichen?';

  @override
  String get publishConsentBody =>
      'Was in dieser Karte steht, wird mit deinem Schlüssel signiert und öffentlich eingereicht. Deine private Bewertung oben bleibt unberührt.\n\nBilder in dieser Karte gehen an Mangroves Dateidienst und sind danach öffentlich. Vor dem Hochladen werden sie neu geschrieben; dabei fallen alle Metadaten weg (EXIF, GPS, Kamera, Aufnahmezeit).\n\nLizenz: CC BY-SA 4.0. Andere dürfen die Bewertung weiterverwenden, auch kommerziell, wenn sie die Quelle nennen und Bearbeitungen unter derselben Lizenz teilen.\n\nUnter demselben Schlüssel erscheinen deine weiteren Bewertungen als eine Person. Löschen entfernt sie später bei Mangrove, nicht aber aus Kopien, die andere schon geladen haben.';

  @override
  String get publishConsentAccept => 'Einverstanden, veröffentlichen';

  @override
  String get publishLicense => 'Lizenz ansehen';

  @override
  String get backupRequiredTitle => 'Signaturschlüssel sichern';

  @override
  String get backupRequiredBody =>
      'Der Schlüssel liegt nur in diesem Browserprofil. Ist er weg, kannst du deine Bewertungen später nicht mehr ändern oder löschen – Mangrove verlangt dafür denselben Schlüssel.\n\nLade die Datei jetzt herunter und bewahre sie auf.';

  @override
  String get backupRequiredDownload => 'Sicherung herunterladen';

  @override
  String get backupRequiredDone => 'Sicherung heruntergeladen.';

  @override
  String get continueLabel => 'Weiter';

  @override
  String get settingsOsmTitle => 'OpenStreetMap-Konto';

  @override
  String get settingsOsmHint =>
      'Optional: Meldungen mit Namen, Antworten per E-Mail';

  @override
  String get settingsOsmNotConnected => 'Nicht verknüpft';

  @override
  String settingsOsmConnected(String name) {
    return 'Verknüpft als $name';
  }

  @override
  String get settingsOsmConnect => 'Konto verknüpfen';

  @override
  String get settingsOsmDisconnect => 'Abmelden';

  @override
  String get settingsOsmUnconfigured =>
      'In diesem Bau ist keine OAuth-Anwendung hinterlegt. Wie man sie einschaltet, steht im README unter „OpenStreetMap-Konto“.';

  @override
  String get settingsOsmTokenNote =>
      'Das Zugangstoken bleibt auf diesem Gerät und wird nicht exportiert. Nach einem Import bitte erneut anmelden.';

  @override
  String get settingsOsmAsk => 'Vor anonymen Meldungen fragen';

  @override
  String get settingsOsmAskHint =>
      'Fragt, ob du dich vorher anmelden möchtest. Dieser Schalter hebt „Nie mehr fragen“ wieder auf.';

  @override
  String get settingsAppTitle => 'App';

  @override
  String get settingsAppHint => 'Sprache, Daten, Dienste und Rechtliches';

  @override
  String get settingsOsmGroupTitle => 'OpenStreetMap';

  @override
  String get settingsOsmGroupHint => 'Konto und Meldungen';

  @override
  String get settingsReportsTitle => 'Meine OSM-Meldungen';

  @override
  String get settingsReportsHint =>
      'Was an OpenStreetMap gemeldet wurde und wie es dort steht';

  @override
  String get settingsServicesTitle => 'Externe Dienste';

  @override
  String get settingsServicesHint => 'Wohin die App Anfragen schickt';

  @override
  String get servicesExplain =>
      'Die App hat keinen eigenen Server. Jede Anfrage geht direkt aus dem Browser an einen dieser Dienste; hier steht, welche Adresse gerade gilt.';

  @override
  String get servicesDevNotice =>
      'OpenStreetMap läuft auf dem Testserver: Meldungen, Kommentare und alle Links betreffen die Testdatenbank, nicht die echte Karte.';

  @override
  String get servicesProduction => 'Produktion';

  @override
  String get servicesDev => 'Testserver';

  @override
  String get serviceMap => 'Karte';

  @override
  String get serviceMapPurpose => 'Kartenstil, Straßen und POIs';

  @override
  String get serviceSearch => 'Suche';

  @override
  String get serviceSearchPurpose => 'Adress- und POI-Suche';

  @override
  String get serviceDetails => 'Ortsdetails';

  @override
  String get serviceDetailsPurpose =>
      'Adresse, Öffnungszeiten, Website, Telefon';

  @override
  String get serviceWikipedia => 'Wikipedia';

  @override
  String get serviceWikipediaPurpose => 'Artikel in der Nähe';

  @override
  String get serviceReviews => 'Mangrove Reviews';

  @override
  String get serviceReviewsPurpose => 'Bewertungen lesen und veröffentlichen';

  @override
  String get serviceOsm => 'OpenStreetMap';

  @override
  String get serviceOsmPurpose => 'Meldungen an die Karte, Anmeldung';

  @override
  String get serviceOverpass => 'Overpass';

  @override
  String get serviceOverpassPurpose => 'Kategoriensuche als Rückfall';

  @override
  String get serviceNoEndpoint => 'kein Endpunkt eingetragen';

  @override
  String get serviceCustom => 'eigene Adresse';

  @override
  String get serviceEdit => 'Adresse ändern';

  @override
  String get serviceReset => 'Voreinstellung laden';

  @override
  String serviceEditTitle(String name) {
    return 'Adresse für $name';
  }

  @override
  String get serviceSaved => 'Adresse gespeichert.';

  @override
  String get serviceResetDone => 'Voreinstellung wiederhergestellt.';

  @override
  String get serviceTestAndSave => 'Testen & speichern';

  @override
  String get serviceTesting => 'Adresse wird geprüft …';

  @override
  String get serviceFieldUrl => 'Adresse';

  @override
  String get serviceFieldWikipedia => 'Host der Wikipedia';

  @override
  String serviceFieldWikipediaHint(String lang) {
    return 'Nur der Host, ohne https:// und ohne Pfad; $lang steht für die Sprache.';
  }

  @override
  String get serviceFieldOverpass => 'Endpunkte';

  @override
  String get serviceFieldOverpassHint => 'Eine Adresse je Zeile.';

  @override
  String get serviceFieldMangroveApi => 'API';

  @override
  String get serviceFieldMangroveUpload => 'Bilder hochladen';

  @override
  String get serviceFieldMangroveFiles => 'Bilder abrufen';

  @override
  String get serviceFieldOsmWeb => 'Website und Anmeldung';

  @override
  String get serviceFieldOsmApi => 'Daten-API';

  @override
  String get serviceFieldOsmHistory => 'Historie';

  @override
  String get serviceFieldStyle => 'Stil-Adresse';

  @override
  String get serviceFieldStyleHint =>
      'Adresse einer MapLibre-Stil-Datei (JSON).';

  @override
  String get serviceFieldAttribution => 'Quellenangabe';

  @override
  String get serviceFieldAttributionHint =>
      'Nur nötig, wenn der Stil keine eigene enthält; sie erscheint unten links auf der Karte.';

  @override
  String get serviceStyleCustom => 'Eigene Adresse …';

  @override
  String serviceProbeUnreachable(String url) {
    return '$url ist nicht erreichbar. Prüfe die Adresse; im Browser muss der Server außerdem CORS erlauben.';
  }

  @override
  String serviceProbeStatus(String url, int status) {
    return '$url antwortet mit $status.';
  }

  @override
  String serviceProbeContent(String url, String expected) {
    return '$url: unerwartete Antwort. Erwartet: $expected.';
  }

  @override
  String serviceProbeAttribution(String url) {
    return '$url nennt keine Quellenangabe. Trage im Feld „Quellenangabe“ ein, wer die Daten liefert – oder ergänze sources.<Name>.attribution im Stil.';
  }

  @override
  String get serviceExpectPhoton => 'Photon-Treffer (JSON mit features)';

  @override
  String get serviceExpectNominatim => 'JSON-Liste der Nominatim-Suche';

  @override
  String get serviceExpectWikipedia => 'Wikipedia-API (JSON mit query)';

  @override
  String get serviceExpectMangrove => 'Mangrove-Antwort mit reviews';

  @override
  String get serviceExpectOsm => 'OSM-Kapazitäten (version 0.6, JSON oder XML)';

  @override
  String get serviceExpectOverpass => 'Overpass-Antwort mit elements';

  @override
  String get serviceExpectMapStyle => 'MapLibre-Stil, Version 8 mit sources';

  @override
  String get serviceProbeInsecureAssets =>
      'Gespeichert. Der Stil lädt aber Teile über http; der Browser blockt das womöglich.';

  @override
  String get serviceInputEmpty => 'Bitte eine Adresse eingeben.';

  @override
  String get serviceInputInvalid => 'Das ist keine gültige Adresse.';

  @override
  String get serviceInputInsecure =>
      'Nur https:// ist erlaubt – http:// nur für localhost.';

  @override
  String get serviceInputCredentials =>
      'Adressen mit Benutzername oder Passwort werden nicht übernommen.';

  @override
  String get serviceInputQuery =>
      'Adressen mit ? oder # am Ende werden nicht übernommen.';

  @override
  String serviceInputWikipediaHost(String lang) {
    return 'Hier steht nur der Host, ohne https:// und ohne Pfad; $lang ist erlaubt.';
  }

  @override
  String get serviceSignOutTitle => 'OSM-Server wechseln?';

  @override
  String get serviceSignOutBody =>
      'Deine Anmeldung gehört zum bisherigen Server. Beim Wechsel wird sie verworfen; danach ist eine neue Anmeldung nötig.';

  @override
  String get serviceSignOutConfirm => 'Wechseln und abmelden';

  @override
  String get serviceSignOutCancel => 'Nicht übernehmen';

  @override
  String get serviceSignOutKept => 'Nichts geändert – die Anmeldung bleibt.';

  @override
  String get dataImportOsmSignOut =>
      'Die OSM-Anmeldung wird verworfen: die Datei nennt einen anderen OSM-Server.';

  @override
  String get reportsEmpty => 'Noch nichts gemeldet.';

  @override
  String get reportsStatusDraft => 'Entwurf';

  @override
  String get reportsStatusSent => 'Offen bei OSM';

  @override
  String get reportsStatusResolved => 'Bei OSM geschlossen';

  @override
  String get reportsStatusFailed => 'Nicht gesendet';

  @override
  String get reportsSend => 'Senden';

  @override
  String get reportsOpen => 'Notiz öffnen';

  @override
  String get reportsShowOnMap => 'Auf Karte zeigen';

  @override
  String reportsLastComment(String text) {
    return 'Letzter Kommentar: $text';
  }

  @override
  String get reportsRefresh => 'Status prüfen';

  @override
  String reportsRefreshDone(int count) {
    return 'Status geprüft, $count geändert.';
  }

  @override
  String reportsReportedOn(String date) {
    return 'Gemeldet am $date';
  }

  @override
  String get reportTitle => 'Meldung an OpenStreetMap';

  @override
  String get reportIntro => 'Was stimmt nicht?';

  @override
  String get reportKindClosed => 'Geschlossen';

  @override
  String get reportKindMoved => 'Umgezogen';

  @override
  String get reportKindHours => 'Öffnungszeiten';

  @override
  String get reportKindName => 'Name';

  @override
  String get reportKindAddress => 'Adresse';

  @override
  String get reportKindDuplicate => 'Doppelt';

  @override
  String get reportKindOther => 'Sonstiges';

  @override
  String get reportKindNewPlace => 'Neuer Ort';

  @override
  String get reportValueHours => 'Neue Öffnungszeiten';

  @override
  String get reportValueName => 'Neuer Name';

  @override
  String get reportValueAddress => 'Neue Adresse';

  @override
  String get reportValuePosition => 'Neue Adresse oder Position';

  @override
  String get reportHintLabel => 'Hinweis (optional)';

  @override
  String get reportNewPlaceDetails => 'Weitere Angaben (optional)';

  @override
  String get reportNameLabel => 'Name';

  @override
  String get reportNameRequired => 'Bitte einen Namen angeben.';

  @override
  String get reportAddressLabel => 'Adresse';

  @override
  String get reportWebsiteLabel => 'Website';

  @override
  String get reportPhoneLabel => 'Telefon';

  @override
  String get reportHoursLabel => 'Öffnungszeiten';

  @override
  String get reportPreviewTitle => 'So geht die Meldung raus';

  @override
  String get reportPublicWarning =>
      'Die Meldung ist öffentlich und lässt sich nicht zurücknehmen – auch nicht durch dich. Sie steht danach auf openstreetmap.org.';

  @override
  String get reportSend => 'An OpenStreetMap senden';

  @override
  String reportSent(int id) {
    return 'Meldung gesendet. Notiz $id.';
  }

  @override
  String get reportSendFailed =>
      'Nicht gesendet. Die Meldung bleibt gespeichert und lässt sich erneut senden.';

  @override
  String get reportRateLimited =>
      'OpenStreetMap nimmt gerade keine Notizen von dieser Adresse an. Bitte später erneut versuchen.';

  @override
  String get reportAuthExpired =>
      'Die Anmeldung gilt nicht mehr. Bitte erneut anmelden – die Meldung bleibt gespeichert.';

  @override
  String get reportLoginTitle => 'Anonym melden?';

  @override
  String get reportLoginBody =>
      'Mit einem OpenStreetMap-Konto bekommst du Antworten per E-Mail, und es wird keine IP-Adresse gespeichert.';

  @override
  String get reportLoginAction => 'Mit OSM anmelden';

  @override
  String get reportAnonymousAction => 'Anonym senden';

  @override
  String get reportNeverAsk => 'Nie mehr fragen';

  @override
  String get reportLoginThenSend =>
      'Die Meldung liegt als Entwurf bereit. Unter Einstellungen → OpenStreetMap → Meine OSM-Meldungen kannst du sie senden.';

  @override
  String get poiReportAction => 'Korrektur vorschlagen';

  @override
  String get poiReportNewPlace => 'Ort vorschlagen';

  @override
  String get osmEditAction => 'In OSM bearbeiten';

  @override
  String get proposalLabel => 'Vorschlag';

  @override
  String get placeHideOnMap => 'Auf Karte ausblenden';

  @override
  String get placeShowOnMap => 'Auf Karte einblenden';

  @override
  String placeHiddenOnMapToast(String name) {
    return '$name ist auf deiner Karte ausgeblendet.';
  }

  @override
  String placeShownOnMapToast(String name) {
    return '$name ist auf deiner Karte eingeblendet.';
  }

  @override
  String get editorSaveAndReport => 'An OSM vorschlagen …';

  @override
  String get settingsSyncTitle => 'Synchronisation';

  @override
  String get settingsSyncHint =>
      'Orte, Listen und Einstellungen über WebDAV abgleichen';

  @override
  String get syncExplain =>
      'Der Abgleich legt eine verschlüsselte Sync-Datei in deinem WebDAV-Ziel ab. Orte, Listen, Meldungen und Einstellungen werden zusammengeführt; je Eintrag gilt die neuere Fassung. Was auf beiden Seiten geändert wurde, wird gefragt. Die Sync-Passphrase bleibt nur für diese Sitzung im Speicher, die Zugangsdaten liegen nur auf diesem Gerät und wandern nicht in Export oder Import.';

  @override
  String get syncUrlLabel => 'Adresse der Sync-Datei';

  @override
  String get syncUrlHint =>
      'https://cloud.example/remote.php/dav/files/ich/open_maps/sync.enc';

  @override
  String get syncFolderTitle => 'Datei im Ordner anlegen?';

  @override
  String syncFolderBody(String name, String url) {
    return 'Die Adresse zeigt auf einen Ordner. Soll die Sync-Datei dort als $name angelegt werden?\n\n$url';
  }

  @override
  String get syncFolderConfirm => 'Datei anlegen';

  @override
  String get syncUsernameLabel => 'Benutzer';

  @override
  String get syncUsernameHint =>
      'Nextcloud: der Anmeldename (oft die E-Mail-Adresse), nicht der Benutzername aus dem Pfad.';

  @override
  String get syncPasswordLabel => 'App-Passwort';

  @override
  String get syncPasswordHint =>
      'In Nextcloud unter Einstellungen → Sicherheit ein App-Passwort erzeugen; nicht das Anmeldepasswort.';

  @override
  String get syncCredentialsMissing =>
      'Bitte Benutzer und App-Passwort eintragen.';

  @override
  String get syncIncludeIdentity => 'Mangrove-ID mitsynchronisieren';

  @override
  String get syncIncludeIdentityHint =>
      'Dann reist der umhüllte Signaturschlüssel mit und ein neues Gerät braucht keine Sicherungsdatei. Die Mangrove-Passphrase bleibt zum Signieren nötig; zwei verschiedene IDs fragen nach.';

  @override
  String get syncAuto => 'Nach jeder Änderung synchronisieren';

  @override
  String get syncAutoHint =>
      'Kurz nach dem letzten Schreiben. Treten Konflikte auf, hält der Lauf an, ohne etwas zu überschreiben; der Knopf unten fragt dann.';

  @override
  String get syncSave => 'Zugangsdaten speichern';

  @override
  String get syncCheck => 'Verbindung prüfen';

  @override
  String get syncNow => 'Jetzt synchronisieren';

  @override
  String get syncForget => 'Zugangsdaten löschen';

  @override
  String get syncSaved => 'Zugangsdaten gespeichert.';

  @override
  String get syncCheckFound => 'Erreichbar. Die Sync-Datei liegt dort schon.';

  @override
  String get syncCheckEmpty =>
      'Erreichbar. Die Sync-Datei entsteht beim ersten Abgleich.';

  @override
  String get syncNever => 'Noch nie synchronisiert.';

  @override
  String syncLast(String at) {
    return 'Zuletzt synchronisiert: $at';
  }

  @override
  String get syncBusy => 'Synchronisiere …';

  @override
  String get syncCanceled => 'Abgebrochen; es wurde nichts geschrieben.';

  @override
  String syncFailed(String reason) {
    return 'Abgleich fehlgeschlagen: $reason';
  }

  @override
  String syncPending(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count offene Konflikte',
      one: 'ein offener Konflikt',
    );
    return 'Sync angehalten: $_temp0. Bitte „Jetzt synchronisieren“ tippen.';
  }

  @override
  String syncResultPlaces(int added, int updated) {
    return 'Orte: $added neu, $updated übernommen.';
  }

  @override
  String syncResultLists(int added, int updated) {
    return 'Listen: $added neu, $updated übernommen.';
  }

  @override
  String syncResultReports(int added, int updated) {
    return 'Meldungen: $added neu, $updated übernommen.';
  }

  @override
  String syncResultFields(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Felder zusammengeführt.',
      one: 'Ein Feld zusammengeführt.',
    );
    return '$_temp0';
  }

  @override
  String syncResultCopies(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Konfliktkopien angelegt.',
      one: 'Eine Konfliktkopie angelegt.',
    );
    return '$_temp0';
  }

  @override
  String syncResultSettings(String keys) {
    return 'Einstellungen auf beiden Seiten geändert, lokal gilt: $keys';
  }

  @override
  String get syncResultIdentityFrom => 'Mangrove-ID aus dem Sync übernommen.';

  @override
  String get syncResultIdentityTo => 'Mangrove-ID hochgeladen.';

  @override
  String get syncResultIdentityOff =>
      'Mangrove-ID wird nicht mit synchronisiert.';

  @override
  String get syncPassphraseTitle => 'Sync-Passphrase';

  @override
  String syncPassphraseBody(int min) {
    return 'Sie verschlüsselt die Sync-Datei. Beim ersten Abgleich legst du sie hier fest; auf jedem weiteren Gerät dieselbe eingeben. Mindestens $min Zeichen. Sie ist nicht die Mangrove-Passphrase – die bleibt zusätzlich nötig, um den Signaturschlüssel zu entsperren.';
  }

  @override
  String get syncPassphraseLabel => 'Sync-Passphrase';

  @override
  String get syncCopySuffix => ' (Konflikt)';

  @override
  String get syncConflictTitle => 'Konflikt lösen';

  @override
  String syncConflictIntro(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count Einträge wurden auf beiden Geräten geändert. Wähle je Eintrag, welche Fassung gilt.',
      one: 'Ein Eintrag wurde auf beiden Geräten geändert. Wähle, welche Fassung gilt.',
    );
    return '$_temp0';
  }

  @override
  String get syncConflictNewest => 'Überall die neuere Fassung';

  @override
  String get syncConflictApply => 'Übernehmen und synchronisieren';

  @override
  String get syncConflictNoBase =>
      'Auf beiden Geräten vorhanden, aber ohne gemeinsamen Stand. Welche Fassung soll gelten?';

  @override
  String get syncConflictLocal => 'Dieses Gerät';

  @override
  String get syncConflictServer => 'Sync';

  @override
  String get syncConflictKeepBoth => 'Beide behalten';

  @override
  String get syncConflictKeepBothHint =>
      'Die andere Fassung bleibt als Kopie „(Konflikt)“ erhalten.';

  @override
  String get syncConflictNothing => '—';

  @override
  String get syncForgetTitle => 'Zugangsdaten löschen?';

  @override
  String get syncForgetBody =>
      'Adresse, Benutzer und App-Passwort werden von diesem Gerät entfernt. Die Sync-Datei auf dem Server bleibt, wie sie ist.';

  @override
  String get syncFieldName => 'Name';

  @override
  String get syncFieldNote => 'Notiz';

  @override
  String get syncFieldRating => 'Sterne';

  @override
  String get syncFieldVisited => 'Besucht';

  @override
  String get syncFieldList => 'Ordner';

  @override
  String get syncFieldCategory => 'Kategorie';

  @override
  String get syncFieldAddress => 'Adresse';

  @override
  String get syncFieldWebsite => 'Website';

  @override
  String get syncFieldPhone => 'Telefon';

  @override
  String get syncFieldHours => 'Öffnungszeiten';

  @override
  String get syncFieldImages => 'Bilder';

  @override
  String get syncFieldTags => 'Etiketten';

  @override
  String get syncFieldHidden => 'Auf Karte ausgeblendet';

  @override
  String get syncFieldSort => 'Reihenfolge';

  @override
  String get preventProfiling => 'Profilbildung verhindern';

  @override
  String get preventProfilingExplain =>
      'Fragt nach der eingestellten Zahl Bewertungen je ID, ob eine neue ID angelegt werden soll.';

  @override
  String get preventProfilingInfoTooltip => 'Was bewirkt das?';

  @override
  String get preventProfilingInfoTitle => 'Profilbildung verhindern';

  @override
  String get preventProfilingInfoBody =>
      'Nach der eingestellten Zahl veröffentlichter Bewertungen fragt die App vor der nächsten Bewertung, ob eine neue ID angelegt werden soll. Standard sind 7 Bewertungen je ID, gefragt wird also vor der 8.\n\nSo kann Mangrove die Bewertungen nicht ohne Weiteres einem einzigen Profil zuordnen. Eine Garantie ist das nicht: Gleicher Nickname, gleiche Bilder, exakte Zeitpunkte, Orte und Netzwerkadressen können IDs weiterhin verknüpfen. Deshalb bekommt jede ID am besten einen eigenen Nickname.\n\nJede ID braucht eine Sicherung. Wird eine ID entfernt, lassen sich ihre Bewertungen hier nicht mehr ändern oder löschen.';

  @override
  String get reviewsPerIdentity => 'Bewertungen pro ID';

  @override
  String get reviewsPerIdentityExplain =>
      'Nach so vielen veröffentlichten Bewertungen fragt die App vor der nächsten, ob eine neue ID angelegt werden soll.';

  @override
  String get reviewsPerIdentityInvalid =>
      'Bitte eine Zahl zwischen 2 und 100 eingeben.';

  @override
  String reviewsPerIdentitySaved(int count) {
    return 'Gespeichert: $count Bewertungen je ID.';
  }

  @override
  String get identitiesSection => 'Identitäten';

  @override
  String get identitiesExplain =>
      'Die Haupt-ID signiert neue Bewertungen; ältere Bewertungen bleiben über ihre eigene ID änderbar. Signiert wird auf diesem Gerät – Mangrove bekommt nur den öffentlichen Teil.';

  @override
  String get identityNew => 'Neue ID';

  @override
  String get identityNewExplain =>
      'Die neue ID wird zur Haupt-ID und signiert die nächsten Bewertungen.';

  @override
  String get identityOwnPassphrase => 'Eigene Passphrase für diese ID';

  @override
  String get identityOwnPassphraseExplain =>
      'Sonst gilt die Master-Passphrase. Eine eigene Passphrase schützt diese ID zusätzlich, muss aber gemerkt werden.';

  @override
  String get identityCreate => 'Anlegen';

  @override
  String get identityCreated => 'Neue ID angelegt.';

  @override
  String get identityOwnPassphraseShort => 'eigene Passphrase';

  @override
  String get identityMasterPassphraseShort => 'Master-Passphrase';

  @override
  String get identityNeedsBackup => 'noch nicht gesichert';

  @override
  String get identityBackupStale => 'Sicherung mit alter Passphrase';

  @override
  String get identityUnnamed => 'Ohne Nickname';

  @override
  String identityReviewCount(int count) {
    return '$count Bewertungen';
  }

  @override
  String get identityActions => 'Aktionen';

  @override
  String get identityShowReviews => 'Bewertungen anzeigen';

  @override
  String get identityNickname => 'Nickname ändern';

  @override
  String identityReviewsTitle(String name) {
    return 'Bewertungen von $name';
  }

  @override
  String get identityReviewsEmpty =>
      'Diese ID hat noch keine veröffentlichte Bewertung.';

  @override
  String get identityMakeActive => 'Als Haupt-ID verwenden';

  @override
  String identityActivated(String name) {
    return '$name ist jetzt die Haupt-ID.';
  }

  @override
  String get identityPassphrase => 'Passphrase';

  @override
  String get identityChangeOwn => 'Eigene Passphrase ändern';

  @override
  String get identitySetOwn => 'Eigene Passphrase setzen';

  @override
  String get identityUseMaster => 'Master-Passphrase verwenden';

  @override
  String get identityRemove => 'ID entfernen';

  @override
  String get identityRemoveTitle => 'ID entfernen?';

  @override
  String get identityRemoveBody =>
      'Die ID wird von diesem Gerät entfernt. Eine Sicherung bleibt gültig.';

  @override
  String identityRemoveWithReviews(int count) {
    return 'Die ID hat $count veröffentlichte Bewertungen. Nach dem Entfernen lassen sie sich hier nicht mehr ändern oder löschen.';
  }

  @override
  String get identityRemoved => 'ID entfernt.';

  @override
  String identityNewPassphraseBody(int min) {
    return 'Die neue ID braucht eine Passphrase mit mindestens $min Zeichen.';
  }

  @override
  String get identitiesBackupTitle => 'Alle IDs sichern';

  @override
  String identitiesBackupBody(int min) {
    return 'Die Datei enthält alle IDs, aber keine Orte. Sie wird mit einer Passphrase von mindestens $min Zeichen verschlüsselt.';
  }

  @override
  String get identitiesBackupAll => 'Alle IDs sichern';

  @override
  String get identitiesRestoreBody =>
      'Diese Datei ist die Sammelsicherung „Alle IDs sichern“. Sie ist mit ihrer eigenen Passphrase verschlüsselt – nicht mit der Passphrase deiner Mangrove-ID.';

  @override
  String identitiesRestored(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count IDs wiederhergestellt.',
      one: '1 ID wiederhergestellt.',
    );
    return '$_temp0';
  }

  @override
  String get passphraseChangeTitle => 'Passphrase ändern';

  @override
  String get passphraseChangeCurrentBody =>
      'Gib zuerst die bisherige Passphrase ein.';

  @override
  String passphraseChangeNewBody(int min) {
    return 'Die neue Passphrase muss mindestens $min Zeichen haben.';
  }

  @override
  String get passphraseNew => 'Neue Passphrase';

  @override
  String get passphraseChangeMaster => 'Master-Passphrase ändern';

  @override
  String get passphraseChangedTitle => 'Passphrase geändert';

  @override
  String get passphraseChangedBody =>
      'Die ID ist dieselbe. Alte Sicherungen bleiben gültig, öffnen aber nur mit der alten Passphrase. Wenn die alte Passphrase abhandengekommen ist, hilft nur eine neue ID. Lade jetzt eine neue Sicherung herunter.';

  @override
  String get passphraseChangedLater => 'Später';

  @override
  String get passphraseChangedBackup => 'Neues Backup';

  @override
  String get progressReencrypting => 'Umschläge werden neu versiegelt …';

  @override
  String get passphraseOwnBody => 'Diese ID hat eine eigene Passphrase.';

  @override
  String get passphraseOwn => 'Eigene Passphrase';

  @override
  String get passphraseWrongOwn => 'Die eigene Passphrase stimmt nicht.';

  @override
  String get profilingPromptTitle => 'Neue ID anlegen?';

  @override
  String profilingPromptBody(int count, int limit) {
    return 'Diese ID hat $count veröffentlichte Bewertungen (eingestellt: $limit je ID). Eine neue ID verhindert, dass Mangrove alle Bewertungen einem Profil zuordnet.';
  }

  @override
  String get profilingKeep => 'Weiter mit dieser ID';

  @override
  String get profilingNewIdentity => 'Neue ID anlegen';

  @override
  String dataImportIdentitiesSkipped(int count) {
    return '$count IDs in der Datei waren beschädigt oder über der Grenze und wurden übersprungen.';
  }

  @override
  String get keyUnreadable =>
      'Die gespeicherte Schlüsseldatei ist unlesbar. Stelle sie aus einer Sicherung wieder her.';

  @override
  String get showPointsOnMap => 'Punkte dieses Ordners auf der Karte anzeigen';

  @override
  String get hidePointsOnMap =>
      'Punkte dieses Ordners auf der Karte ausblenden';
}
