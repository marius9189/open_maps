import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_de.dart';
import 'app_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'generated/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('de'),
    Locale('en'),
  ];

  /// No description provided for @appTitle.
  ///
  /// In de, this message translates to:
  /// **'Karte'**
  String get appTitle;

  /// No description provided for @languageToggle.
  ///
  /// In de, this message translates to:
  /// **'Sprache wechseln'**
  String get languageToggle;

  /// No description provided for @cancel.
  ///
  /// In de, this message translates to:
  /// **'Abbrechen'**
  String get cancel;

  /// No description provided for @save.
  ///
  /// In de, this message translates to:
  /// **'Speichern'**
  String get save;

  /// No description provided for @delete.
  ///
  /// In de, this message translates to:
  /// **'Entfernen'**
  String get delete;

  /// No description provided for @back.
  ///
  /// In de, this message translates to:
  /// **'Zurück'**
  String get back;

  /// No description provided for @nameLabel.
  ///
  /// In de, this message translates to:
  /// **'Name'**
  String get nameLabel;

  /// No description provided for @noteLabel.
  ///
  /// In de, this message translates to:
  /// **'Notiz'**
  String get noteLabel;

  /// No description provided for @searchHint.
  ///
  /// In de, this message translates to:
  /// **'Ort, Adresse oder POI suchen'**
  String get searchHint;

  /// No description provided for @clearSearch.
  ///
  /// In de, this message translates to:
  /// **'Suche leeren'**
  String get clearSearch;

  /// No description provided for @locationUnavailable.
  ///
  /// In de, this message translates to:
  /// **'Standort nicht verfügbar – im Browser erlauben?'**
  String get locationUnavailable;

  /// No description provided for @searchUnavailable.
  ///
  /// In de, this message translates to:
  /// **'Suche gerade nicht erreichbar.'**
  String get searchUnavailable;

  /// No description provided for @filterDropped.
  ///
  /// In de, this message translates to:
  /// **'Im Kartenbereich nichts gefunden – Filter aufgehoben.'**
  String get filterDropped;

  /// No description provided for @viewportOnly.
  ///
  /// In de, this message translates to:
  /// **'Nur im Kartenbereich'**
  String get viewportOnly;

  /// No description provided for @searchInViewport.
  ///
  /// In de, this message translates to:
  /// **'Im Kartenbereich suchen'**
  String get searchInViewport;

  /// No description provided for @viewportScope.
  ///
  /// In de, this message translates to:
  /// **'Kartenausschnitt'**
  String get viewportScope;

  /// No description provided for @resultsCount.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, =1{1 Treffer} other{{count} Treffer}}'**
  String resultsCount(int count);

  /// No description provided for @hideResults.
  ///
  /// In de, this message translates to:
  /// **'Trefferliste ausblenden'**
  String get hideResults;

  /// No description provided for @expandResults.
  ///
  /// In de, this message translates to:
  /// **'Trefferliste einblenden'**
  String get expandResults;

  /// No description provided for @collapseResults.
  ///
  /// In de, this message translates to:
  /// **'Trefferliste verkleinern'**
  String get collapseResults;

  /// No description provided for @savePlace.
  ///
  /// In de, this message translates to:
  /// **'Ort merken'**
  String get savePlace;

  /// No description provided for @myPlaces.
  ///
  /// In de, this message translates to:
  /// **'Meine Orte'**
  String get myPlaces;

  /// No description provided for @locationDenied.
  ///
  /// In de, this message translates to:
  /// **'Standort nicht erlaubt'**
  String get locationDenied;

  /// No description provided for @myLocation.
  ///
  /// In de, this message translates to:
  /// **'Mein Standort'**
  String get myLocation;

  /// No description provided for @addPlaceTooltip.
  ///
  /// In de, this message translates to:
  /// **'Ort merken (oder Rechtsklick/Langdruck auf der Karte)'**
  String get addPlaceTooltip;

  /// No description provided for @loadMore.
  ///
  /// In de, this message translates to:
  /// **'Weitere Treffer laden'**
  String get loadMore;

  /// No description provided for @loading.
  ///
  /// In de, this message translates to:
  /// **'Lädt …'**
  String get loading;

  /// No description provided for @ownPlace.
  ///
  /// In de, this message translates to:
  /// **'Eigener Ort'**
  String get ownPlace;

  /// No description provided for @noResultsFor.
  ///
  /// In de, this message translates to:
  /// **'Kein Treffer für „{query}“.'**
  String noResultsFor(String query);

  /// No description provided for @placeGone.
  ///
  /// In de, this message translates to:
  /// **'Dieser Ort ist nicht mehr gespeichert.'**
  String get placeGone;

  /// No description provided for @visited.
  ///
  /// In de, this message translates to:
  /// **'Besucht'**
  String get visited;

  /// No description provided for @edit.
  ///
  /// In de, this message translates to:
  /// **'Bearbeiten'**
  String get edit;

  /// No description provided for @reviews.
  ///
  /// In de, this message translates to:
  /// **'Bewertungen'**
  String get reviews;

  /// No description provided for @remember.
  ///
  /// In de, this message translates to:
  /// **'Merken'**
  String get remember;

  /// No description provided for @savedReviewPrivate.
  ///
  /// In de, this message translates to:
  /// **'Als Ort gemerkt. Deine Bewertung bleibt privat.'**
  String get savedReviewPrivate;

  /// No description provided for @savedNamed.
  ///
  /// In de, this message translates to:
  /// **'„{name}“ gemerkt.'**
  String savedNamed(String name);

  /// No description provided for @poiFooter.
  ///
  /// In de, this message translates to:
  /// **'POI aus OpenStreetMap · ODbL · Kontextmenü für Details'**
  String get poiFooter;

  /// No description provided for @sourceOsm.
  ///
  /// In de, this message translates to:
  /// **'Aus OpenStreetMap'**
  String get sourceOsm;

  /// No description provided for @sourcePhoton.
  ///
  /// In de, this message translates to:
  /// **'Über Photon gefunden'**
  String get sourcePhoton;

  /// No description provided for @sourceImport.
  ///
  /// In de, this message translates to:
  /// **'Importiert'**
  String get sourceImport;

  /// No description provided for @sourceSelf.
  ///
  /// In de, this message translates to:
  /// **'Selbst angelegt'**
  String get sourceSelf;

  /// No description provided for @addPlaceTitle.
  ///
  /// In de, this message translates to:
  /// **'Ort merken'**
  String get addPlaceTitle;

  /// No description provided for @editPlaceTitle.
  ///
  /// In de, this message translates to:
  /// **'Ort bearbeiten'**
  String get editPlaceTitle;

  /// No description provided for @nameRequired.
  ///
  /// In de, this message translates to:
  /// **'Bitte einen Namen eintragen'**
  String get nameRequired;

  /// No description provided for @categoryLabel.
  ///
  /// In de, this message translates to:
  /// **'Kategorie'**
  String get categoryLabel;

  /// No description provided for @yourStarsPrivate.
  ///
  /// In de, this message translates to:
  /// **'Deine Sterne (privat)'**
  String get yourStarsPrivate;

  /// No description provided for @noteHintEditor.
  ///
  /// In de, this message translates to:
  /// **'Was willst du dir merken?'**
  String get noteHintEditor;

  /// No description provided for @coordsPrivate.
  ///
  /// In de, this message translates to:
  /// **'{lat}, {lon} · privat, nur auf diesem Gerät'**
  String coordsPrivate(String lat, String lon);

  /// No description provided for @savedDuplicate.
  ///
  /// In de, this message translates to:
  /// **'„{name}“ gab es hier schon – ergänzt.'**
  String savedDuplicate(String name);

  /// No description provided for @savedToast.
  ///
  /// In de, this message translates to:
  /// **'Gespeichert.'**
  String get savedToast;

  /// No description provided for @deletePlaceTitle.
  ///
  /// In de, this message translates to:
  /// **'Ort entfernen?'**
  String get deletePlaceTitle;

  /// No description provided for @deletePlaceBody.
  ///
  /// In de, this message translates to:
  /// **'„{name}“ wird von deiner Karte genommen.'**
  String deletePlaceBody(String name);

  /// No description provided for @savedFolder.
  ///
  /// In de, this message translates to:
  /// **'Gespeichert'**
  String get savedFolder;

  /// No description provided for @ratedFolder.
  ///
  /// In de, this message translates to:
  /// **'Meine Bewertungen'**
  String get ratedFolder;

  /// No description provided for @folderFallback.
  ///
  /// In de, this message translates to:
  /// **'Ordner'**
  String get folderFallback;

  /// No description provided for @newFolder.
  ///
  /// In de, this message translates to:
  /// **'Neuer Ordner'**
  String get newFolder;

  /// No description provided for @create.
  ///
  /// In de, this message translates to:
  /// **'Anlegen'**
  String get create;

  /// No description provided for @movePlace.
  ///
  /// In de, this message translates to:
  /// **'„{name}“ verschieben'**
  String movePlace(String name);

  /// No description provided for @filterHint.
  ///
  /// In de, this message translates to:
  /// **'Name, Notiz, Tag oder Kategorie'**
  String get filterHint;

  /// No description provided for @move.
  ///
  /// In de, this message translates to:
  /// **'Verschieben'**
  String get move;

  /// No description provided for @placeCount.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, =1{1 Ort} other{{count} Orte}}'**
  String placeCount(int count);

  /// No description provided for @emptySaved.
  ///
  /// In de, this message translates to:
  /// **'Noch nichts gespeichert.'**
  String get emptySaved;

  /// No description provided for @emptyVisited.
  ///
  /// In de, this message translates to:
  /// **'Noch kein Ort als besucht markiert.'**
  String get emptyVisited;

  /// No description provided for @emptyRated.
  ///
  /// In de, this message translates to:
  /// **'Noch keine eigene Bewertung abgegeben.'**
  String get emptyRated;

  /// No description provided for @emptyList.
  ///
  /// In de, this message translates to:
  /// **'Dieser Ordner ist noch leer.'**
  String get emptyList;

  /// No description provided for @emptyRoot.
  ///
  /// In de, this message translates to:
  /// **'Noch nichts gemerkt. Tippe auf der Karte einen Ort an.'**
  String get emptyRoot;

  /// No description provided for @yourReview.
  ///
  /// In de, this message translates to:
  /// **'Deine Bewertung'**
  String get yourReview;

  /// No description provided for @private.
  ///
  /// In de, this message translates to:
  /// **'privat'**
  String get private;

  /// No description provided for @noStars.
  ///
  /// In de, this message translates to:
  /// **'Noch keine Sterne'**
  String get noStars;

  /// No description provided for @ratingOfFive.
  ///
  /// In de, this message translates to:
  /// **'{rating} von 5'**
  String ratingOfFive(int rating);

  /// No description provided for @noteHintReview.
  ///
  /// In de, this message translates to:
  /// **'Was ist dir aufgefallen?'**
  String get noteHintReview;

  /// No description provided for @saveReview.
  ///
  /// In de, this message translates to:
  /// **'Bewertung speichern'**
  String get saveReview;

  /// No description provided for @notSavedYet.
  ///
  /// In de, this message translates to:
  /// **'Noch nicht gespeichert'**
  String get notSavedYet;

  /// No description provided for @savedStatus.
  ///
  /// In de, this message translates to:
  /// **'Gespeichert'**
  String get savedStatus;

  /// No description provided for @tapStarsHint.
  ///
  /// In de, this message translates to:
  /// **'Sterne antippen und Notiz schreiben'**
  String get tapStarsHint;

  /// No description provided for @description.
  ///
  /// In de, this message translates to:
  /// **'Beschreibung'**
  String get description;

  /// No description provided for @address.
  ///
  /// In de, this message translates to:
  /// **'Adresse'**
  String get address;

  /// No description provided for @openingHours.
  ///
  /// In de, this message translates to:
  /// **'Öffnungszeiten'**
  String get openingHours;

  /// No description provided for @website.
  ///
  /// In de, this message translates to:
  /// **'Website'**
  String get website;

  /// No description provided for @phone.
  ///
  /// In de, this message translates to:
  /// **'Telefon'**
  String get phone;

  /// No description provided for @cuisine.
  ///
  /// In de, this message translates to:
  /// **'Küche'**
  String get cuisine;

  /// No description provided for @wheelchair.
  ///
  /// In de, this message translates to:
  /// **'Barrierefrei'**
  String get wheelchair;

  /// No description provided for @operator.
  ///
  /// In de, this message translates to:
  /// **'Betreiber'**
  String get operator;

  /// No description provided for @copied.
  ///
  /// In de, this message translates to:
  /// **'{label} kopiert'**
  String copied(String label);

  /// No description provided for @copyLabel.
  ///
  /// In de, this message translates to:
  /// **'{label} kopieren'**
  String copyLabel(String label);

  /// No description provided for @osmContributors.
  ///
  /// In de, this message translates to:
  /// **'Angaben von OpenStreetMap-Mitwirkenden · ODbL'**
  String get osmContributors;

  /// No description provided for @wheelchairYes.
  ///
  /// In de, this message translates to:
  /// **'ja'**
  String get wheelchairYes;

  /// No description provided for @wheelchairLimited.
  ///
  /// In de, this message translates to:
  /// **'eingeschränkt'**
  String get wheelchairLimited;

  /// No description provided for @wheelchairNo.
  ///
  /// In de, this message translates to:
  /// **'nein'**
  String get wheelchairNo;

  /// No description provided for @wikipedia.
  ///
  /// In de, this message translates to:
  /// **'Wikipedia'**
  String get wikipedia;

  /// No description provided for @wikiAttribution.
  ///
  /// In de, this message translates to:
  /// **'Inhalte von Wikipedia · CC BY-SA 4.0'**
  String get wikiAttribution;

  /// No description provided for @less.
  ///
  /// In de, this message translates to:
  /// **'weniger'**
  String get less;

  /// No description provided for @more.
  ///
  /// In de, this message translates to:
  /// **'mehr'**
  String get more;

  /// No description provided for @article.
  ///
  /// In de, this message translates to:
  /// **'Artikel'**
  String get article;

  /// No description provided for @mangroveUnavailable.
  ///
  /// In de, this message translates to:
  /// **'Mangrove ist gerade nicht erreichbar.'**
  String get mangroveUnavailable;

  /// No description provided for @noReviews.
  ///
  /// In de, this message translates to:
  /// **'Noch keine Bewertung bei Mangrove.'**
  String get noReviews;

  /// No description provided for @mangroveSource.
  ///
  /// In de, this message translates to:
  /// **'Quelle: Mangrove Reviews, CC BY 4.0'**
  String get mangroveSource;

  /// No description provided for @reviewsSummary.
  ///
  /// In de, this message translates to:
  /// **'{average} · {count, plural, =1{1 Bewertung} other{{count} Bewertungen}}'**
  String reviewsSummary(String average, int count);

  /// No description provided for @reviewsLicense.
  ///
  /// In de, this message translates to:
  /// **'Bewertungen von Mangrove Reviews · Lizenz je Eintrag'**
  String get reviewsLicense;

  /// No description provided for @starsTooltip.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, =1{1 Stern} other{{count} Sterne}}'**
  String starsTooltip(int count);

  /// No description provided for @categoryBakery.
  ///
  /// In de, this message translates to:
  /// **'Bäckerei'**
  String get categoryBakery;

  /// No description provided for @categoryCafe.
  ///
  /// In de, this message translates to:
  /// **'Café'**
  String get categoryCafe;

  /// No description provided for @categoryRestaurant.
  ///
  /// In de, this message translates to:
  /// **'Restaurant'**
  String get categoryRestaurant;

  /// No description provided for @categoryBar.
  ///
  /// In de, this message translates to:
  /// **'Bar'**
  String get categoryBar;

  /// No description provided for @categoryPub.
  ///
  /// In de, this message translates to:
  /// **'Kneipe'**
  String get categoryPub;

  /// No description provided for @categoryFastFood.
  ///
  /// In de, this message translates to:
  /// **'Imbiss'**
  String get categoryFastFood;

  /// No description provided for @categoryIceCream.
  ///
  /// In de, this message translates to:
  /// **'Eis'**
  String get categoryIceCream;

  /// No description provided for @categoryBiergarten.
  ///
  /// In de, this message translates to:
  /// **'Biergarten'**
  String get categoryBiergarten;

  /// No description provided for @categorySupermarket.
  ///
  /// In de, this message translates to:
  /// **'Supermarkt'**
  String get categorySupermarket;

  /// No description provided for @categoryConvenience.
  ///
  /// In de, this message translates to:
  /// **'Kiosk'**
  String get categoryConvenience;

  /// No description provided for @categoryGreengrocer.
  ///
  /// In de, this message translates to:
  /// **'Obst und Gemüse'**
  String get categoryGreengrocer;

  /// No description provided for @categoryButcher.
  ///
  /// In de, this message translates to:
  /// **'Metzgerei'**
  String get categoryButcher;

  /// No description provided for @categoryMarketplace.
  ///
  /// In de, this message translates to:
  /// **'Wochenmarkt'**
  String get categoryMarketplace;

  /// No description provided for @categoryPharmacy.
  ///
  /// In de, this message translates to:
  /// **'Apotheke'**
  String get categoryPharmacy;

  /// No description provided for @categoryDoctors.
  ///
  /// In de, this message translates to:
  /// **'Arzt'**
  String get categoryDoctors;

  /// No description provided for @categoryDentist.
  ///
  /// In de, this message translates to:
  /// **'Zahnarzt'**
  String get categoryDentist;

  /// No description provided for @categoryHospital.
  ///
  /// In de, this message translates to:
  /// **'Krankenhaus'**
  String get categoryHospital;

  /// No description provided for @categoryVeterinary.
  ///
  /// In de, this message translates to:
  /// **'Tierarzt'**
  String get categoryVeterinary;

  /// No description provided for @categorySchool.
  ///
  /// In de, this message translates to:
  /// **'Schule'**
  String get categorySchool;

  /// No description provided for @categoryKindergarten.
  ///
  /// In de, this message translates to:
  /// **'Kita'**
  String get categoryKindergarten;

  /// No description provided for @categoryLibrary.
  ///
  /// In de, this message translates to:
  /// **'Bibliothek'**
  String get categoryLibrary;

  /// No description provided for @categoryUniversity.
  ///
  /// In de, this message translates to:
  /// **'Hochschule'**
  String get categoryUniversity;

  /// No description provided for @categoryBank.
  ///
  /// In de, this message translates to:
  /// **'Bank'**
  String get categoryBank;

  /// No description provided for @categoryAtm.
  ///
  /// In de, this message translates to:
  /// **'Geldautomat'**
  String get categoryAtm;

  /// No description provided for @categoryPost.
  ///
  /// In de, this message translates to:
  /// **'Post'**
  String get categoryPost;

  /// No description provided for @categoryLaundry.
  ///
  /// In de, this message translates to:
  /// **'Wäscherei'**
  String get categoryLaundry;

  /// No description provided for @categoryRepair.
  ///
  /// In de, this message translates to:
  /// **'Reparatur'**
  String get categoryRepair;

  /// No description provided for @categoryHairdresser.
  ///
  /// In de, this message translates to:
  /// **'Friseur'**
  String get categoryHairdresser;

  /// No description provided for @categoryHotel.
  ///
  /// In de, this message translates to:
  /// **'Hotel'**
  String get categoryHotel;

  /// No description provided for @categoryGuestHouse.
  ///
  /// In de, this message translates to:
  /// **'Pension'**
  String get categoryGuestHouse;

  /// No description provided for @categoryCampSite.
  ///
  /// In de, this message translates to:
  /// **'Campingplatz'**
  String get categoryCampSite;

  /// No description provided for @categoryPark.
  ///
  /// In de, this message translates to:
  /// **'Park'**
  String get categoryPark;

  /// No description provided for @categoryPlayground.
  ///
  /// In de, this message translates to:
  /// **'Spielplatz'**
  String get categoryPlayground;

  /// No description provided for @categorySportsCentre.
  ///
  /// In de, this message translates to:
  /// **'Sportanlage'**
  String get categorySportsCentre;

  /// No description provided for @categorySwimmingPool.
  ///
  /// In de, this message translates to:
  /// **'Schwimmbad'**
  String get categorySwimmingPool;

  /// No description provided for @categoryCinema.
  ///
  /// In de, this message translates to:
  /// **'Kino'**
  String get categoryCinema;

  /// No description provided for @categoryTheatre.
  ///
  /// In de, this message translates to:
  /// **'Theater'**
  String get categoryTheatre;

  /// No description provided for @categoryMuseum.
  ///
  /// In de, this message translates to:
  /// **'Museum'**
  String get categoryMuseum;

  /// No description provided for @categoryViewpoint.
  ///
  /// In de, this message translates to:
  /// **'Aussichtspunkt'**
  String get categoryViewpoint;

  /// No description provided for @categoryBusStop.
  ///
  /// In de, this message translates to:
  /// **'Haltestelle'**
  String get categoryBusStop;

  /// No description provided for @categoryParking.
  ///
  /// In de, this message translates to:
  /// **'Parkplatz'**
  String get categoryParking;

  /// No description provided for @categoryFuel.
  ///
  /// In de, this message translates to:
  /// **'Tankstelle'**
  String get categoryFuel;

  /// No description provided for @categoryBicycleRepair.
  ///
  /// In de, this message translates to:
  /// **'Fahrradwerkstatt'**
  String get categoryBicycleRepair;

  /// No description provided for @categoryToilets.
  ///
  /// In de, this message translates to:
  /// **'Toilette'**
  String get categoryToilets;

  /// No description provided for @categoryDrinkingWater.
  ///
  /// In de, this message translates to:
  /// **'Trinkwasser'**
  String get categoryDrinkingWater;

  /// No description provided for @categoryBench.
  ///
  /// In de, this message translates to:
  /// **'Sitzbank'**
  String get categoryBench;

  /// No description provided for @categoryOther.
  ///
  /// In de, this message translates to:
  /// **'Sonstiges'**
  String get categoryOther;

  /// No description provided for @categoryClothes.
  ///
  /// In de, this message translates to:
  /// **'Kleidung'**
  String get categoryClothes;

  /// No description provided for @categoryShoes.
  ///
  /// In de, this message translates to:
  /// **'Schuhe'**
  String get categoryShoes;

  /// No description provided for @categoryBooks.
  ///
  /// In de, this message translates to:
  /// **'Bücher'**
  String get categoryBooks;

  /// No description provided for @categoryStationery.
  ///
  /// In de, this message translates to:
  /// **'Schreibwaren'**
  String get categoryStationery;

  /// No description provided for @categoryElectronics.
  ///
  /// In de, this message translates to:
  /// **'Elektronik'**
  String get categoryElectronics;

  /// No description provided for @categoryFlorist.
  ///
  /// In de, this message translates to:
  /// **'Blumen'**
  String get categoryFlorist;

  /// No description provided for @categoryOptician.
  ///
  /// In de, this message translates to:
  /// **'Optik'**
  String get categoryOptician;

  /// No description provided for @categoryJewelry.
  ///
  /// In de, this message translates to:
  /// **'Schmuck'**
  String get categoryJewelry;

  /// No description provided for @categoryFurniture.
  ///
  /// In de, this message translates to:
  /// **'Möbel'**
  String get categoryFurniture;

  /// No description provided for @categoryHardware.
  ///
  /// In de, this message translates to:
  /// **'Baumarkt'**
  String get categoryHardware;

  /// No description provided for @categorySports.
  ///
  /// In de, this message translates to:
  /// **'Sportgeschäft'**
  String get categorySports;

  /// No description provided for @categoryToys.
  ///
  /// In de, this message translates to:
  /// **'Spielwaren'**
  String get categoryToys;

  /// No description provided for @categoryGift.
  ///
  /// In de, this message translates to:
  /// **'Geschenke'**
  String get categoryGift;

  /// No description provided for @categoryBicycle.
  ///
  /// In de, this message translates to:
  /// **'Fahrradladen'**
  String get categoryBicycle;

  /// No description provided for @categoryBeauty.
  ///
  /// In de, this message translates to:
  /// **'Kosmetik'**
  String get categoryBeauty;

  /// No description provided for @categoryTravelAgency.
  ///
  /// In de, this message translates to:
  /// **'Reisebüro'**
  String get categoryTravelAgency;

  /// No description provided for @categoryCarRental.
  ///
  /// In de, this message translates to:
  /// **'Mietwagen'**
  String get categoryCarRental;

  /// No description provided for @categoryCaravanSite.
  ///
  /// In de, this message translates to:
  /// **'Wohnmobilstellplatz'**
  String get categoryCaravanSite;

  /// No description provided for @categoryMotel.
  ///
  /// In de, this message translates to:
  /// **'Motel'**
  String get categoryMotel;

  /// No description provided for @categoryApartment.
  ///
  /// In de, this message translates to:
  /// **'Ferienwohnung'**
  String get categoryApartment;

  /// No description provided for @categoryAttraction.
  ///
  /// In de, this message translates to:
  /// **'Sehenswürdigkeit'**
  String get categoryAttraction;

  /// No description provided for @categoryInformation.
  ///
  /// In de, this message translates to:
  /// **'Touristeninfo'**
  String get categoryInformation;

  /// No description provided for @categoryGallery.
  ///
  /// In de, this message translates to:
  /// **'Galerie'**
  String get categoryGallery;

  /// No description provided for @categoryFitnessCentre.
  ///
  /// In de, this message translates to:
  /// **'Fitnessstudio'**
  String get categoryFitnessCentre;

  /// No description provided for @categoryStadium.
  ///
  /// In de, this message translates to:
  /// **'Stadion'**
  String get categoryStadium;

  /// No description provided for @categoryRailwayStation.
  ///
  /// In de, this message translates to:
  /// **'Bahnhof'**
  String get categoryRailwayStation;

  /// No description provided for @categoryTaxi.
  ///
  /// In de, this message translates to:
  /// **'Taxi'**
  String get categoryTaxi;

  /// No description provided for @categoryCarRepair.
  ///
  /// In de, this message translates to:
  /// **'Werkstatt'**
  String get categoryCarRepair;

  /// No description provided for @categoryPlaceOfWorship.
  ///
  /// In de, this message translates to:
  /// **'Religiöser Ort'**
  String get categoryPlaceOfWorship;

  /// No description provided for @categoryCommunityCentre.
  ///
  /// In de, this message translates to:
  /// **'Gemeindezentrum'**
  String get categoryCommunityCentre;

  /// No description provided for @categoryTownhall.
  ///
  /// In de, this message translates to:
  /// **'Rathaus'**
  String get categoryTownhall;

  /// No description provided for @categoryPolice.
  ///
  /// In de, this message translates to:
  /// **'Polizei'**
  String get categoryPolice;

  /// No description provided for @groupEssen.
  ///
  /// In de, this message translates to:
  /// **'Essen & Trinken'**
  String get groupEssen;

  /// No description provided for @groupEinkaufen.
  ///
  /// In de, this message translates to:
  /// **'Einkaufen'**
  String get groupEinkaufen;

  /// No description provided for @groupGesundheit.
  ///
  /// In de, this message translates to:
  /// **'Gesundheit'**
  String get groupGesundheit;

  /// No description provided for @groupBildung.
  ///
  /// In de, this message translates to:
  /// **'Bildung'**
  String get groupBildung;

  /// No description provided for @groupDienstleistung.
  ///
  /// In de, this message translates to:
  /// **'Dienstleistungen'**
  String get groupDienstleistung;

  /// No description provided for @groupUnterkunft.
  ///
  /// In de, this message translates to:
  /// **'Unterkunft'**
  String get groupUnterkunft;

  /// No description provided for @groupFreizeit.
  ///
  /// In de, this message translates to:
  /// **'Freizeit & Kultur'**
  String get groupFreizeit;

  /// No description provided for @groupVerkehr.
  ///
  /// In de, this message translates to:
  /// **'Verkehr'**
  String get groupVerkehr;

  /// No description provided for @groupSonstiges.
  ///
  /// In de, this message translates to:
  /// **'Sonstiges'**
  String get groupSonstiges;

  /// No description provided for @placeFallback.
  ///
  /// In de, this message translates to:
  /// **'Ort'**
  String get placeFallback;

  /// No description provided for @expandDetails.
  ///
  /// In de, this message translates to:
  /// **'Details einblenden'**
  String get expandDetails;

  /// No description provided for @collapseDetails.
  ///
  /// In de, this message translates to:
  /// **'Verkleinern'**
  String get collapseDetails;

  /// No description provided for @close.
  ///
  /// In de, this message translates to:
  /// **'Schließen'**
  String get close;

  /// No description provided for @categorySearchFallback.
  ///
  /// In de, this message translates to:
  /// **'Kategoriensuche nicht erreichbar - nach Namen gesucht.'**
  String get categorySearchFallback;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['de', 'en'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'de':
      return AppLocalizationsDe();
    case 'en':
      return AppLocalizationsEn();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
