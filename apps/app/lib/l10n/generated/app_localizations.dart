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

  /// No description provided for @languageSection.
  ///
  /// In de, this message translates to:
  /// **'Sprache'**
  String get languageSection;

  /// No description provided for @languageSystem.
  ///
  /// In de, this message translates to:
  /// **'Systemsprache'**
  String get languageSystem;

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
  /// **'Standort nicht verfügbar - im Browser erlauben?'**
  String get locationUnavailable;

  /// No description provided for @mapLoadingSlow.
  ///
  /// In de, this message translates to:
  /// **'Die Karte lädt noch. Vielleicht fehlt die Verbindung.'**
  String get mapLoadingSlow;

  /// No description provided for @mapReload.
  ///
  /// In de, this message translates to:
  /// **'Erneut laden'**
  String get mapReload;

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

  /// No description provided for @orientNorth.
  ///
  /// In de, this message translates to:
  /// **'Nach Norden ausrichten'**
  String get orientNorth;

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

  /// No description provided for @moreActions.
  ///
  /// In de, this message translates to:
  /// **'Weitere Aktionen'**
  String get moreActions;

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

  /// No description provided for @placeSection.
  ///
  /// In de, this message translates to:
  /// **'Ort'**
  String get placeSection;

  /// No description provided for @privateReviewSection.
  ///
  /// In de, this message translates to:
  /// **'Deine Bewertung (privat)'**
  String get privateReviewSection;

  /// No description provided for @discardDraftTitle.
  ///
  /// In de, this message translates to:
  /// **'Entwurf verwerfen?'**
  String get discardDraftTitle;

  /// No description provided for @discardDraftBody.
  ///
  /// In de, this message translates to:
  /// **'Die Eingaben zu diesem Ort sind noch nicht gespeichert.'**
  String get discardDraftBody;

  /// No description provided for @discardDraftKeep.
  ///
  /// In de, this message translates to:
  /// **'Weiter bearbeiten'**
  String get discardDraftKeep;

  /// No description provided for @discardDraftDiscard.
  ///
  /// In de, this message translates to:
  /// **'Verwerfen'**
  String get discardDraftDiscard;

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

  /// No description provided for @removePlace.
  ///
  /// In de, this message translates to:
  /// **'Ort entfernen'**
  String get removePlace;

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

  /// No description provided for @privateFolder.
  ///
  /// In de, this message translates to:
  /// **'Private Bewertungen'**
  String get privateFolder;

  /// No description provided for @publishedFolder.
  ///
  /// In de, this message translates to:
  /// **'Veröffentlichte Bewertungen'**
  String get publishedFolder;

  /// No description provided for @emptyPublished.
  ///
  /// In de, this message translates to:
  /// **'Noch keine Bewertung bei Mangrove veröffentlicht.'**
  String get emptyPublished;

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
  /// **'Privat speichern'**
  String get saveReview;

  /// No description provided for @addImages.
  ///
  /// In de, this message translates to:
  /// **'Bilder hinzufügen'**
  String get addImages;

  /// No description provided for @addImagesOwn.
  ///
  /// In de, this message translates to:
  /// **'Eigenes Bild auswählen'**
  String get addImagesOwn;

  /// No description provided for @addImagesLimit.
  ///
  /// In de, this message translates to:
  /// **'Höchstens fünf Bilder je Bewertung.'**
  String get addImagesLimit;

  /// No description provided for @addImagesFromPrivate.
  ///
  /// In de, this message translates to:
  /// **'Aus privater Bewertung übernehmen ({count})'**
  String addImagesFromPrivate(int count);

  /// No description provided for @addImagesFromPublished.
  ///
  /// In de, this message translates to:
  /// **'Aus veröffentlichter Bewertung übernehmen ({count})'**
  String addImagesFromPublished(int count);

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

  /// No description provided for @sectionOsmInfo.
  ///
  /// In de, this message translates to:
  /// **'OSM-Infos'**
  String get sectionOsmInfo;

  /// No description provided for @privateLabel.
  ///
  /// In de, this message translates to:
  /// **'Privat'**
  String get privateLabel;

  /// No description provided for @mangroveSection.
  ///
  /// In de, this message translates to:
  /// **'Bei Mangrove'**
  String get mangroveSection;

  /// No description provided for @reviewsOthers.
  ///
  /// In de, this message translates to:
  /// **'Bewertungen anderer'**
  String get reviewsOthers;

  /// No description provided for @sources.
  ///
  /// In de, this message translates to:
  /// **'Quellen'**
  String get sources;

  /// No description provided for @wikiMoreArticles.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, =1{Ein weiterer Artikel} other{{count} weitere Artikel}}'**
  String wikiMoreArticles(int count);

  /// No description provided for @wikiFewerArticles.
  ///
  /// In de, this message translates to:
  /// **'Weniger anzeigen'**
  String get wikiFewerArticles;

  /// No description provided for @wikipedia.
  ///
  /// In de, this message translates to:
  /// **'Wikipedia in der Nähe'**
  String get wikipedia;

  /// No description provided for @wikiAttribution.
  ///
  /// In de, this message translates to:
  /// **'Inhalte von Wikipedia · CC BY-SA 4.0'**
  String get wikiAttribution;

  /// No description provided for @wikiLoadMore.
  ///
  /// In de, this message translates to:
  /// **'Weitere laden'**
  String get wikiLoadMore;

  /// No description provided for @wikiNearbyExplain.
  ///
  /// In de, this message translates to:
  /// **'Zeigt Artikel aus der Umgebung bei Orten an.'**
  String get wikiNearbyExplain;

  /// No description provided for @wikiNameSearch.
  ///
  /// In de, this message translates to:
  /// **'Namenssuche'**
  String get wikiNameSearch;

  /// No description provided for @wikiNameSearchExplain.
  ///
  /// In de, this message translates to:
  /// **'Auch Artikel zu Ketten und Läden mit eigenem Wikipedia-Artikel zeigen.'**
  String get wikiNameSearchExplain;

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

  /// No description provided for @reviewAnonymous.
  ///
  /// In de, this message translates to:
  /// **'Anonym'**
  String get reviewAnonymous;

  /// No description provided for @mangroveSource.
  ///
  /// In de, this message translates to:
  /// **'Quelle: Mangrove Reviews, CC BY-SA 4.0'**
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

  /// No description provided for @houseNumberFallback.
  ///
  /// In de, this message translates to:
  /// **'Hausnummer {number}'**
  String houseNumberFallback(String number);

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

  /// No description provided for @publishReview.
  ///
  /// In de, this message translates to:
  /// **'Bewertung bei Mangrove veröffentlichen'**
  String get publishReview;

  /// No description provided for @publishReviewAction.
  ///
  /// In de, this message translates to:
  /// **'Veröffentlichen'**
  String get publishReviewAction;

  /// No description provided for @publishReviewHint.
  ///
  /// In de, this message translates to:
  /// **'Sterne und Notiz gehen öffentlich an Mangrove. Dein Schlüssel bleibt auf diesem Gerät.'**
  String get publishReviewHint;

  /// No description provided for @publishSeparate.
  ///
  /// In de, this message translates to:
  /// **'Deine öffentliche Bewertung. Sie steht getrennt neben der privaten oben und lässt sich hier ändern oder löschen.'**
  String get publishSeparate;

  /// No description provided for @publishNotOsmHint.
  ///
  /// In de, this message translates to:
  /// **'Dieser Ort ist nicht in OpenStreetMap. Die Bewertung erscheint als Mangrove-Bewertungspunkt, nicht als OSM-POI.'**
  String get publishNotOsmHint;

  /// No description provided for @publishOsmChecking.
  ///
  /// In de, this message translates to:
  /// **'Prüfe, ob es den Ort in OpenStreetMap gibt …'**
  String get publishOsmChecking;

  /// No description provided for @publishOsmLinked.
  ///
  /// In de, this message translates to:
  /// **'Wird dem OSM-POI „{name}“ zugeordnet.'**
  String publishOsmLinked(String name);

  /// No description provided for @publishNewPoint.
  ///
  /// In de, this message translates to:
  /// **'Neuer Punkt'**
  String get publishNewPoint;

  /// No description provided for @publishAdoptOsm.
  ///
  /// In de, this message translates to:
  /// **'Beim POI veröffentlichen'**
  String get publishAdoptOsm;

  /// No description provided for @publishAdoptReview.
  ///
  /// In de, this message translates to:
  /// **'Dort veröffentlichen'**
  String get publishAdoptReview;

  /// No description provided for @publishPlaceNameLabel.
  ///
  /// In de, this message translates to:
  /// **'Name des Ortes'**
  String get publishPlaceNameLabel;

  /// No description provided for @publishPlaceNameHelp.
  ///
  /// In de, this message translates to:
  /// **'Der Name geht mit der Bewertung an Mangrove; darüber wird sie wiedergefunden.'**
  String get publishPlaceNameHelp;

  /// No description provided for @publishDuplicateOsmTitle.
  ///
  /// In de, this message translates to:
  /// **'Ort schon in OpenStreetMap?'**
  String get publishDuplicateOsmTitle;

  /// No description provided for @publishDuplicateOsmBody.
  ///
  /// In de, this message translates to:
  /// **'„{name}“ gibt es hier schon als OSM-POI. Soll die Bewertung dort erscheinen, statt einen zweiten Punkt anzulegen?'**
  String publishDuplicateOsmBody(String name);

  /// No description provided for @publishDuplicateReviewTitle.
  ///
  /// In de, this message translates to:
  /// **'Bewertung schon vorhanden?'**
  String get publishDuplicateReviewTitle;

  /// No description provided for @publishDuplicateReviewBody.
  ///
  /// In de, this message translates to:
  /// **'Zu „{name}“ gibt es hier bereits eine Mangrove-Bewertung. Soll deine Bewertung dort erscheinen, statt einen zweiten Punkt anzulegen?'**
  String publishDuplicateReviewBody(String name);

  /// No description provided for @publishDuplicateContinue.
  ///
  /// In de, this message translates to:
  /// **'Trotzdem veröffentlichen'**
  String get publishDuplicateContinue;

  /// No description provided for @publishSuggestOsmTitle.
  ///
  /// In de, this message translates to:
  /// **'Auch bei OpenStreetMap vorschlagen?'**
  String get publishSuggestOsmTitle;

  /// No description provided for @publishSuggestOsmBody.
  ///
  /// In de, this message translates to:
  /// **'Der Ort fehlt in OpenStreetMap. Soll eine Notiz mit Name, Kategorie und Position dorthin gehen? OSM-Mitwirkende prüfen den Vorschlag.'**
  String get publishSuggestOsmBody;

  /// No description provided for @publishSuggestOsmAction.
  ///
  /// In de, this message translates to:
  /// **'Vorschlagen'**
  String get publishSuggestOsmAction;

  /// No description provided for @publishSuggestOsmLater.
  ///
  /// In de, this message translates to:
  /// **'Nicht jetzt'**
  String get publishSuggestOsmLater;

  /// No description provided for @publishOpinionHint.
  ///
  /// In de, this message translates to:
  /// **'Was sollen andere lesen?'**
  String get publishOpinionHint;

  /// No description provided for @publishPreview.
  ///
  /// In de, this message translates to:
  /// **'Vorschau'**
  String get publishPreview;

  /// No description provided for @publishNoText.
  ///
  /// In de, this message translates to:
  /// **'Kein Text'**
  String get publishNoText;

  /// No description provided for @publishChanges.
  ///
  /// In de, this message translates to:
  /// **'Änderungen veröffentlichen'**
  String get publishChanges;

  /// No description provided for @publishEdited.
  ///
  /// In de, this message translates to:
  /// **'Änderung veröffentlicht.'**
  String get publishEdited;

  /// No description provided for @publishDelete.
  ///
  /// In de, this message translates to:
  /// **'Löschen'**
  String get publishDelete;

  /// No description provided for @publishDeleteTitle.
  ///
  /// In de, this message translates to:
  /// **'Bewertung bei Mangrove löschen?'**
  String get publishDeleteTitle;

  /// No description provided for @publishDeleteBody.
  ///
  /// In de, this message translates to:
  /// **'Sie verschwindet aus dem offenen Datensatz. Mangrove behält den Vermerk, dass sie gelöscht wurde; rückgängig machen lässt sich das nicht. Eine neue Bewertung ist später möglich.'**
  String get publishDeleteBody;

  /// No description provided for @publishDeleteConfirm.
  ///
  /// In de, this message translates to:
  /// **'Löschen'**
  String get publishDeleteConfirm;

  /// No description provided for @publishDeleteDone.
  ///
  /// In de, this message translates to:
  /// **'Bei Mangrove gelöscht.'**
  String get publishDeleteDone;

  /// No description provided for @publishPublishedAt.
  ///
  /// In de, this message translates to:
  /// **'Veröffentlicht am {date}'**
  String publishPublishedAt(String date);

  /// No description provided for @publishEditedAt.
  ///
  /// In de, this message translates to:
  /// **'Zuletzt geändert am {date}'**
  String publishEditedAt(String date);

  /// No description provided for @publishDeletedAt.
  ///
  /// In de, this message translates to:
  /// **'Bei Mangrove gelöscht am {date}'**
  String publishDeletedAt(String date);

  /// No description provided for @publishChanged.
  ///
  /// In de, this message translates to:
  /// **'Veröffentlicht am {date} – hier stehen noch nicht veröffentlichte Änderungen.'**
  String publishChanged(String date);

  /// No description provided for @publishNeedStars.
  ///
  /// In de, this message translates to:
  /// **'Erst Sterne vergeben.'**
  String get publishNeedStars;

  /// No description provided for @publishWorking.
  ///
  /// In de, this message translates to:
  /// **'Wird veröffentlicht …'**
  String get publishWorking;

  /// No description provided for @publishDone.
  ///
  /// In de, this message translates to:
  /// **'Bei Mangrove veröffentlicht.'**
  String get publishDone;

  /// No description provided for @publishFailed.
  ///
  /// In de, this message translates to:
  /// **'Nicht veröffentlicht: {reason}'**
  String publishFailed(String reason);

  /// No description provided for @publishNotRemembered.
  ///
  /// In de, this message translates to:
  /// **'Veröffentlicht, aber nicht lokal gemerkt ({reason}). Nicht noch einmal senden, sonst steht die Bewertung doppelt bei Mangrove.'**
  String publishNotRemembered(String reason);

  /// No description provided for @publishDeleteNotRemembered.
  ///
  /// In de, this message translates to:
  /// **'Bei Mangrove gelöscht, aber nicht lokal gemerkt ({reason}). Nicht noch einmal löschen.'**
  String publishDeleteNotRemembered(String reason);

  /// No description provided for @publishKeyTitleUnlock.
  ///
  /// In de, this message translates to:
  /// **'Schlüssel entsperren'**
  String get publishKeyTitleUnlock;

  /// No description provided for @keyBodyCreate.
  ///
  /// In de, this message translates to:
  /// **'Die Passphrase schützt deinen Schlüssel und muss mindestens {count} Zeichen haben. Ohne sie ist er nicht mehr zu benutzen – es gibt keine Wiederherstellung, also sichere ihn gleich.'**
  String keyBodyCreate(int count);

  /// No description provided for @keyBodyUnlock.
  ///
  /// In de, this message translates to:
  /// **'Passphrase eingeben, um die Bewertung zu signieren.'**
  String get keyBodyUnlock;

  /// No description provided for @passphrase.
  ///
  /// In de, this message translates to:
  /// **'Passphrase'**
  String get passphrase;

  /// No description provided for @passphraseMangrove.
  ///
  /// In de, this message translates to:
  /// **'Passphrase der Mangrove-ID'**
  String get passphraseMangrove;

  /// No description provided for @passphraseWrongMangrove.
  ///
  /// In de, this message translates to:
  /// **'Die Passphrase der Mangrove-ID stimmt nicht.'**
  String get passphraseWrongMangrove;

  /// No description provided for @passphraseRepeat.
  ///
  /// In de, this message translates to:
  /// **'Passphrase wiederholen'**
  String get passphraseRepeat;

  /// No description provided for @passphraseMismatch.
  ///
  /// In de, this message translates to:
  /// **'Die Passphrasen stimmen nicht überein.'**
  String get passphraseMismatch;

  /// No description provided for @passphraseEmpty.
  ///
  /// In de, this message translates to:
  /// **'Bitte eine Passphrase eingeben.'**
  String get passphraseEmpty;

  /// No description provided for @passphraseTooShort.
  ///
  /// In de, this message translates to:
  /// **'Mindestens {count} Zeichen.'**
  String passphraseTooShort(int count);

  /// No description provided for @pasteFromClipboard.
  ///
  /// In de, this message translates to:
  /// **'Einfügen'**
  String get pasteFromClipboard;

  /// No description provided for @pasteUnavailable.
  ///
  /// In de, this message translates to:
  /// **'Zwischenablage leer oder nicht lesbar.'**
  String get pasteUnavailable;

  /// No description provided for @pasteBlocked.
  ///
  /// In de, this message translates to:
  /// **'Der Browser gibt die Zwischenablage nicht heraus. Füge die Passphrase direkt im Feld ein (Strg+V, am iPhone im Feld lange drücken). Damit der Knopf wieder geht, erlaube den Zugriff in den Seiteneinstellungen.'**
  String get pasteBlocked;

  /// No description provided for @unlock.
  ///
  /// In de, this message translates to:
  /// **'Entsperren'**
  String get unlock;

  /// No description provided for @publishLock.
  ///
  /// In de, this message translates to:
  /// **'Schlüssel sperren'**
  String get publishLock;

  /// No description provided for @backupSaved.
  ///
  /// In de, this message translates to:
  /// **'Sicherung als Datei gespeichert.'**
  String get backupSaved;

  /// No description provided for @settingsTitle.
  ///
  /// In de, this message translates to:
  /// **'Einstellungen'**
  String get settingsTitle;

  /// No description provided for @settingsMangroveTitle.
  ///
  /// In de, this message translates to:
  /// **'Mangrove-Bewertungen'**
  String get settingsMangroveTitle;

  /// No description provided for @settingsMangroveHint.
  ///
  /// In de, this message translates to:
  /// **'Nickname, Signaturschlüssel und eigene Bewertungen'**
  String get settingsMangroveHint;

  /// No description provided for @mapReviewPoints.
  ///
  /// In de, this message translates to:
  /// **'Bewertungspunkte auf der Karte'**
  String get mapReviewPoints;

  /// No description provided for @mapReviewPointsExplain.
  ///
  /// In de, this message translates to:
  /// **'Zeigt Orte mit Mangrove-Bewertungen auch dann, wenn OSM dort keinen POI mehr kennt. Diese Punkte bleiben von OSM-POIs getrennt.'**
  String get mapReviewPointsExplain;

  /// No description provided for @reviewPointResult.
  ///
  /// In de, this message translates to:
  /// **'Bewertungspunkt · Mangrove'**
  String get reviewPointResult;

  /// No description provided for @reviewPointClosed.
  ///
  /// In de, this message translates to:
  /// **'Dauerhaft geschlossen · seit {date} nicht mehr in OSM'**
  String reviewPointClosed(String date);

  /// No description provided for @settingsDataTitle.
  ///
  /// In de, this message translates to:
  /// **'Daten exportieren/importieren'**
  String get settingsDataTitle;

  /// No description provided for @settingsDataHint.
  ///
  /// In de, this message translates to:
  /// **'Orte, Listen, Einstellungen und Signaturschlüssel als Datei'**
  String get settingsDataHint;

  /// No description provided for @settingsWikipediaHint.
  ///
  /// In de, this message translates to:
  /// **'Abschnitt in den Ortsdetails und Namenssuche'**
  String get settingsWikipediaHint;

  /// No description provided for @settingsWikipediaTitle.
  ///
  /// In de, this message translates to:
  /// **'Wikipedia'**
  String get settingsWikipediaTitle;

  /// No description provided for @settingsLegalTitle.
  ///
  /// In de, this message translates to:
  /// **'Rechtliches'**
  String get settingsLegalTitle;

  /// No description provided for @settingsLegalHint.
  ///
  /// In de, this message translates to:
  /// **'Lizenzen und Hinweise'**
  String get settingsLegalHint;

  /// No description provided for @settingsBack.
  ///
  /// In de, this message translates to:
  /// **'Zurück'**
  String get settingsBack;

  /// No description provided for @keyNone.
  ///
  /// In de, this message translates to:
  /// **'Kein Signaturschlüssel hinterlegt.'**
  String get keyNone;

  /// No description provided for @keyCreate.
  ///
  /// In de, this message translates to:
  /// **'Schlüssel anlegen'**
  String get keyCreate;

  /// No description provided for @keyCreated.
  ///
  /// In de, this message translates to:
  /// **'Schlüssel angelegt.'**
  String get keyCreated;

  /// No description provided for @keyRestore.
  ///
  /// In de, this message translates to:
  /// **'Aus Sicherung wiederherstellen'**
  String get keyRestore;

  /// No description provided for @keyRestored.
  ///
  /// In de, this message translates to:
  /// **'Schlüssel wiederhergestellt.'**
  String get keyRestored;

  /// No description provided for @keyBackupNow.
  ///
  /// In de, this message translates to:
  /// **'Jetzt sichern'**
  String get keyBackupNow;

  /// No description provided for @keyLocked.
  ///
  /// In de, this message translates to:
  /// **'Schlüssel gesperrt.'**
  String get keyLocked;

  /// No description provided for @progressCreatingKey.
  ///
  /// In de, this message translates to:
  /// **'Schlüssel wird angelegt …'**
  String get progressCreatingKey;

  /// No description provided for @progressRestoringKey.
  ///
  /// In de, this message translates to:
  /// **'Sicherung wird geprüft …'**
  String get progressRestoringKey;

  /// No description provided for @progressUnlocking.
  ///
  /// In de, this message translates to:
  /// **'Schlüssel wird entsperrt …'**
  String get progressUnlocking;

  /// No description provided for @progressEncryptingExport.
  ///
  /// In de, this message translates to:
  /// **'Export wird verschlüsselt …'**
  String get progressEncryptingExport;

  /// No description provided for @progressDecryptingImport.
  ///
  /// In de, this message translates to:
  /// **'Import wird entschlüsselt …'**
  String get progressDecryptingImport;

  /// No description provided for @backupPicking.
  ///
  /// In de, this message translates to:
  /// **'Datei auswählen …'**
  String get backupPicking;

  /// No description provided for @syncReviews.
  ///
  /// In de, this message translates to:
  /// **'Eigene Bewertungen abrufen'**
  String get syncReviews;

  /// No description provided for @syncReviewsEmpty.
  ///
  /// In de, this message translates to:
  /// **'Keine eigenen Bewertungen bei Mangrove gefunden.'**
  String get syncReviewsEmpty;

  /// No description provided for @syncReviewsDone.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, =1{1 Bewertung abgerufen.} other{{count} Bewertungen abgerufen.}}'**
  String syncReviewsDone(int count);

  /// No description provided for @syncReviewsFailed.
  ///
  /// In de, this message translates to:
  /// **'Abruf fehlgeschlagen: {reason}'**
  String syncReviewsFailed(String reason);

  /// No description provided for @backupImpossibleTitle.
  ///
  /// In de, this message translates to:
  /// **'Sicherung hier nicht möglich'**
  String get backupImpossibleTitle;

  /// No description provided for @backupImpossibleBody.
  ///
  /// In de, this message translates to:
  /// **'Diese Plattform hat keinen Dateidialog, deshalb lässt sich der Schlüssel hier nicht sichern. Dringend empfohlen: sichere ihn in der Browser-Fassung der App. Ohne Sicherungsdatei ist die Identität weg, sobald die Browserdaten geräumt werden – und deine Bewertungen lassen sich dann nicht mehr ändern oder löschen.'**
  String get backupImpossibleBody;

  /// No description provided for @dataSection.
  ///
  /// In de, this message translates to:
  /// **'Meine Daten'**
  String get dataSection;

  /// No description provided for @dataExplain.
  ///
  /// In de, this message translates to:
  /// **'Orte, Listen, Meldungen an OpenStreetMap, Einstellungen und der Signaturschlüssel als eine Datei. Offen als JSON für andere Werkzeuge oder verschlüsselt mit einer eigenen Passphrase. Der Signaturschlüssel bleibt dabei zusätzlich durch seine Mangrove-Passphrase geschützt; das OSM-Token ist nie dabei.'**
  String get dataExplain;

  /// No description provided for @dataExport.
  ///
  /// In de, this message translates to:
  /// **'Daten exportieren'**
  String get dataExport;

  /// No description provided for @dataImport.
  ///
  /// In de, this message translates to:
  /// **'Daten importieren'**
  String get dataImport;

  /// No description provided for @dataExportTitle.
  ///
  /// In de, this message translates to:
  /// **'Daten exportieren'**
  String get dataExportTitle;

  /// No description provided for @dataExportExplain.
  ///
  /// In de, this message translates to:
  /// **'Der Export enthält deine Orte, Listen und Einstellungen. Auf Wunsch kommt der Signaturschlüssel mit. Unverschlüsselt ist alles außer dem Schlüssel mit jedem Texteditor lesbar; der Schlüssel liegt auch dann nur als verschlüsselter Umschlag darin. Verschlüsselt schützt eine eigene Passphrase die ganze Datei. Diese Export-Passphrase ist neu und unabhängig von der Passphrase deiner Mangrove-ID.'**
  String get dataExportExplain;

  /// No description provided for @dataExportPlain.
  ///
  /// In de, this message translates to:
  /// **'Unverschlüsselt'**
  String get dataExportPlain;

  /// No description provided for @dataExportEncrypted.
  ///
  /// In de, this message translates to:
  /// **'Verschlüsselt'**
  String get dataExportEncrypted;

  /// No description provided for @dataExportIncludeIdentity.
  ///
  /// In de, this message translates to:
  /// **'Mangrove-ID einschließen'**
  String get dataExportIncludeIdentity;

  /// No description provided for @dataExportIdentityNeedsPassphrase.
  ///
  /// In de, this message translates to:
  /// **'Der Schlüssel bleibt durch die Passphrase der Mangrove-ID geschützt. Diese Passphrase wird auch nach einem Import zum Entsperren und Signieren gebraucht.'**
  String get dataExportIdentityNeedsPassphrase;

  /// No description provided for @dataExportWithoutIdentity.
  ///
  /// In de, this message translates to:
  /// **'Ohne Häkchen bleibt die Mangrove-ID auf diesem Gerät; der Export enthält dann nur Orte, Listen und Einstellungen.'**
  String get dataExportWithoutIdentity;

  /// No description provided for @dataExportPassphraseTitle.
  ///
  /// In de, this message translates to:
  /// **'Passphrase für den Export'**
  String get dataExportPassphraseTitle;

  /// No description provided for @dataExportPassphraseBody.
  ///
  /// In de, this message translates to:
  /// **'Diese Passphrase schützt nur diese Exportdatei. Sie ist nicht die Passphrase deiner Mangrove-ID, wird nirgends gespeichert und ist ohne sie nicht wieder zu öffnen. Mindestens {min} Zeichen.'**
  String dataExportPassphraseBody(int min);

  /// No description provided for @dataExportSaved.
  ///
  /// In de, this message translates to:
  /// **'Daten als {name} gespeichert.'**
  String dataExportSaved(String name);

  /// No description provided for @dataExportRejected.
  ///
  /// In de, this message translates to:
  /// **'Der Browser hat den Download nicht angenommen. Es liegt keine Exportdatei vor.'**
  String get dataExportRejected;

  /// No description provided for @dataExportFailed.
  ///
  /// In de, this message translates to:
  /// **'Export fehlgeschlagen: {reason}'**
  String dataExportFailed(String reason);

  /// No description provided for @dataPicking.
  ///
  /// In de, this message translates to:
  /// **'Exportdatei auswählen …'**
  String get dataPicking;

  /// No description provided for @dataImportPassphraseTitle.
  ///
  /// In de, this message translates to:
  /// **'Verschlüsselten Export öffnen'**
  String get dataImportPassphraseTitle;

  /// No description provided for @dataImportPassphraseBody.
  ///
  /// In de, this message translates to:
  /// **'Die Datei ist mit der Export-Passphrase verschlüsselt. Das ist eine andere Passphrase als die deiner Mangrove-ID.'**
  String get dataImportPassphraseBody;

  /// No description provided for @dataImportConfirmTitle.
  ///
  /// In de, this message translates to:
  /// **'Daten importieren?'**
  String get dataImportConfirmTitle;

  /// No description provided for @dataImportConfirmBody.
  ///
  /// In de, this message translates to:
  /// **'Der Import übernimmt {saved} Einträge und behält {kept} bei.'**
  String dataImportConfirmBody(int saved, int kept);

  /// No description provided for @dataImportOverwriteWarning.
  ///
  /// In de, this message translates to:
  /// **'{overwritten} Einträge aus der Datei sind neuer und ersetzen die Fassung auf diesem Gerät. Wenn du den jetzigen Stand behalten willst, exportiere ihn vorher.'**
  String dataImportOverwriteWarning(int overwritten);

  /// No description provided for @dataImportSettingsChange.
  ///
  /// In de, this message translates to:
  /// **'Die Einstellungen aus der Datei werden ebenfalls übernommen.'**
  String get dataImportSettingsChange;

  /// No description provided for @dataImportIncludeIdentity.
  ///
  /// In de, this message translates to:
  /// **'Mangrove-IDs aus der Datei übernehmen'**
  String get dataImportIncludeIdentity;

  /// No description provided for @dataImportIdentityNeedsPassphrase.
  ///
  /// In de, this message translates to:
  /// **'Ihre Passphrasen werden erst beim Benutzen abgefragt.'**
  String get dataImportIdentityNeedsPassphrase;

  /// No description provided for @dataImportWithoutIdentity.
  ///
  /// In de, this message translates to:
  /// **'Die IDs aus der Datei werden nicht übernommen; vorhandene auf diesem Gerät bleiben unverändert.'**
  String get dataImportWithoutIdentity;

  /// No description provided for @dataImportIdentityIncluded.
  ///
  /// In de, this message translates to:
  /// **'Neue IDs kommen hinzu. Vorhandene bleiben unverändert.'**
  String get dataImportIdentityIncluded;

  /// No description provided for @progressFetchingReviews.
  ///
  /// In de, this message translates to:
  /// **'Eigene Bewertungen werden abgerufen …'**
  String get progressFetchingReviews;

  /// No description provided for @dataImportExportFirstHint.
  ///
  /// In de, this message translates to:
  /// **'Vor dem Import kannst du den aktuellen Stand als Datei sichern.'**
  String get dataImportExportFirstHint;

  /// No description provided for @dataImportExportFirst.
  ///
  /// In de, this message translates to:
  /// **'Erst exportieren'**
  String get dataImportExportFirst;

  /// No description provided for @dataImportConfirm.
  ///
  /// In de, this message translates to:
  /// **'Importieren'**
  String get dataImportConfirm;

  /// No description provided for @dataImportKeyInstalled.
  ///
  /// In de, this message translates to:
  /// **'Mangrove-IDs aus der Datei übernommen.'**
  String get dataImportKeyInstalled;

  /// No description provided for @dataImportDone.
  ///
  /// In de, this message translates to:
  /// **'Daten importiert: {saved} übernommen, {kept} beibehalten.'**
  String dataImportDone(int saved, int kept);

  /// No description provided for @dataImportNothing.
  ///
  /// In de, this message translates to:
  /// **'Nichts zu übernehmen – der vorhandene Stand ist überall gleich alt oder neuer.'**
  String get dataImportNothing;

  /// No description provided for @dataImportFailed.
  ///
  /// In de, this message translates to:
  /// **'Import fehlgeschlagen: {reason}'**
  String dataImportFailed(String reason);

  /// No description provided for @licensesTitle.
  ///
  /// In de, this message translates to:
  /// **'Lizenzen der verwendeten Pakete'**
  String get licensesTitle;

  /// No description provided for @publishNoKeyTitle.
  ///
  /// In de, this message translates to:
  /// **'Noch kein Signaturschlüssel'**
  String get publishNoKeyTitle;

  /// No description provided for @publishNoKeyBody.
  ///
  /// In de, this message translates to:
  /// **'Ohne Schlüssel kann keine Bewertung veröffentlicht werden – er unterschreibt sie. Du kannst ihn in den Einstellungen anlegen und dort gleich sichern. Wenn du das nicht möchtest, speichere die Bewertung oben privat.'**
  String get publishNoKeyBody;

  /// No description provided for @publishNoKeySettings.
  ///
  /// In de, this message translates to:
  /// **'Schlüssel anlegen oder importieren'**
  String get publishNoKeySettings;

  /// No description provided for @publishNoKeyShort.
  ///
  /// In de, this message translates to:
  /// **'Ohne Signaturschlüssel kann die App die Bewertung nicht signieren – Mangrove nimmt nur signierte Einträge an.'**
  String get publishNoKeyShort;

  /// No description provided for @nicknameSection.
  ///
  /// In de, this message translates to:
  /// **'Nickname'**
  String get nicknameSection;

  /// No description provided for @nicknameExplain.
  ///
  /// In de, this message translates to:
  /// **'Der Nickname erscheint beim Veröffentlichen öffentlich als Name neben deinen Sternen auf Mangrove. Er gehört zu dieser ID; ohne Nickname erscheint ihre Bewertung anonym.'**
  String get nicknameExplain;

  /// No description provided for @nicknameLabel.
  ///
  /// In de, this message translates to:
  /// **'Nickname'**
  String get nicknameLabel;

  /// No description provided for @nicknameHint.
  ///
  /// In de, this message translates to:
  /// **'leer lassen für anonym'**
  String get nicknameHint;

  /// No description provided for @nicknameSaved.
  ///
  /// In de, this message translates to:
  /// **'Nickname gespeichert.'**
  String get nicknameSaved;

  /// No description provided for @publishConsentNamed.
  ///
  /// In de, this message translates to:
  /// **'Als Name erscheint: {nickname}'**
  String publishConsentNamed(String nickname);

  /// No description provided for @publishConsentUnnamed.
  ///
  /// In de, this message translates to:
  /// **'Ohne Nickname erscheint die Bewertung als anonym.'**
  String get publishConsentUnnamed;

  /// No description provided for @backupFailed.
  ///
  /// In de, this message translates to:
  /// **'Sicherung fehlgeschlagen: {reason}'**
  String backupFailed(String reason);

  /// No description provided for @publishOpinionTooLong.
  ///
  /// In de, this message translates to:
  /// **'Die Notiz ist länger als 1000 Zeichen – Mangrove nimmt höchstens 1000.'**
  String get publishOpinionTooLong;

  /// No description provided for @publishConsentTitle.
  ///
  /// In de, this message translates to:
  /// **'Bei Mangrove veröffentlichen?'**
  String get publishConsentTitle;

  /// No description provided for @publishConsentBody.
  ///
  /// In de, this message translates to:
  /// **'Was in dieser Karte steht, wird mit deinem Schlüssel signiert und öffentlich eingereicht. Deine private Bewertung oben bleibt unberührt.\n\nBilder in dieser Karte gehen an Mangroves Dateidienst und sind danach öffentlich. Vor dem Hochladen werden sie neu geschrieben; dabei fallen alle Metadaten weg (EXIF, GPS, Kamera, Aufnahmezeit).\n\nLizenz: CC BY-SA 4.0. Andere dürfen die Bewertung weiterverwenden, auch kommerziell, wenn sie die Quelle nennen und Bearbeitungen unter derselben Lizenz teilen.\n\nUnter demselben Schlüssel erscheinen deine weiteren Bewertungen als eine Person. Löschen entfernt sie später bei Mangrove, nicht aber aus Kopien, die andere schon geladen haben.'**
  String get publishConsentBody;

  /// No description provided for @publishConsentAccept.
  ///
  /// In de, this message translates to:
  /// **'Einverstanden, veröffentlichen'**
  String get publishConsentAccept;

  /// No description provided for @publishLicense.
  ///
  /// In de, this message translates to:
  /// **'Lizenz ansehen'**
  String get publishLicense;

  /// No description provided for @backupRequiredTitle.
  ///
  /// In de, this message translates to:
  /// **'Signaturschlüssel sichern'**
  String get backupRequiredTitle;

  /// No description provided for @backupRequiredBody.
  ///
  /// In de, this message translates to:
  /// **'Der Schlüssel liegt nur in diesem Browserprofil. Ist er weg, kannst du deine Bewertungen später nicht mehr ändern oder löschen – Mangrove verlangt dafür denselben Schlüssel.\n\nLade die Datei jetzt herunter und bewahre sie auf.'**
  String get backupRequiredBody;

  /// No description provided for @backupRequiredDownload.
  ///
  /// In de, this message translates to:
  /// **'Sicherung herunterladen'**
  String get backupRequiredDownload;

  /// No description provided for @backupRequiredDone.
  ///
  /// In de, this message translates to:
  /// **'Sicherung heruntergeladen.'**
  String get backupRequiredDone;

  /// No description provided for @continueLabel.
  ///
  /// In de, this message translates to:
  /// **'Weiter'**
  String get continueLabel;

  /// No description provided for @settingsOsmTitle.
  ///
  /// In de, this message translates to:
  /// **'OpenStreetMap-Konto'**
  String get settingsOsmTitle;

  /// No description provided for @settingsOsmHint.
  ///
  /// In de, this message translates to:
  /// **'Optional: Meldungen mit Namen, Antworten per E-Mail'**
  String get settingsOsmHint;

  /// No description provided for @settingsOsmNotConnected.
  ///
  /// In de, this message translates to:
  /// **'Nicht verknüpft'**
  String get settingsOsmNotConnected;

  /// No description provided for @settingsOsmConnected.
  ///
  /// In de, this message translates to:
  /// **'Verknüpft als {name}'**
  String settingsOsmConnected(String name);

  /// No description provided for @settingsOsmConnect.
  ///
  /// In de, this message translates to:
  /// **'Konto verknüpfen'**
  String get settingsOsmConnect;

  /// No description provided for @settingsOsmDisconnect.
  ///
  /// In de, this message translates to:
  /// **'Abmelden'**
  String get settingsOsmDisconnect;

  /// No description provided for @settingsOsmUnconfigured.
  ///
  /// In de, this message translates to:
  /// **'In diesem Bau ist keine OAuth-Anwendung hinterlegt. Wie man sie einschaltet, steht im README unter „OpenStreetMap-Konto“.'**
  String get settingsOsmUnconfigured;

  /// No description provided for @settingsOsmTokenNote.
  ///
  /// In de, this message translates to:
  /// **'Das Zugangstoken bleibt auf diesem Gerät und wird nicht exportiert. Nach einem Import bitte erneut anmelden.'**
  String get settingsOsmTokenNote;

  /// No description provided for @settingsOsmAsk.
  ///
  /// In de, this message translates to:
  /// **'Vor anonymen Meldungen fragen'**
  String get settingsOsmAsk;

  /// No description provided for @settingsOsmAskHint.
  ///
  /// In de, this message translates to:
  /// **'Fragt, ob du dich vorher anmelden möchtest. Dieser Schalter hebt „Nie mehr fragen“ wieder auf.'**
  String get settingsOsmAskHint;

  /// No description provided for @settingsAppTitle.
  ///
  /// In de, this message translates to:
  /// **'App'**
  String get settingsAppTitle;

  /// No description provided for @settingsAppHint.
  ///
  /// In de, this message translates to:
  /// **'Sprache, Daten, Dienste und Rechtliches'**
  String get settingsAppHint;

  /// No description provided for @settingsOsmGroupTitle.
  ///
  /// In de, this message translates to:
  /// **'OpenStreetMap'**
  String get settingsOsmGroupTitle;

  /// No description provided for @settingsOsmGroupHint.
  ///
  /// In de, this message translates to:
  /// **'Konto und Meldungen'**
  String get settingsOsmGroupHint;

  /// No description provided for @settingsReportsTitle.
  ///
  /// In de, this message translates to:
  /// **'Meine OSM-Meldungen'**
  String get settingsReportsTitle;

  /// No description provided for @settingsReportsHint.
  ///
  /// In de, this message translates to:
  /// **'Was an OpenStreetMap gemeldet wurde und wie es dort steht'**
  String get settingsReportsHint;

  /// No description provided for @settingsServicesTitle.
  ///
  /// In de, this message translates to:
  /// **'Externe Dienste'**
  String get settingsServicesTitle;

  /// No description provided for @settingsServicesHint.
  ///
  /// In de, this message translates to:
  /// **'Wohin die App Anfragen schickt'**
  String get settingsServicesHint;

  /// No description provided for @servicesExplain.
  ///
  /// In de, this message translates to:
  /// **'Die App hat keinen eigenen Server. Jede Anfrage geht direkt aus dem Browser an einen dieser Dienste; hier steht, welche Adresse gerade gilt.'**
  String get servicesExplain;

  /// No description provided for @servicesDevNotice.
  ///
  /// In de, this message translates to:
  /// **'OpenStreetMap läuft auf dem Testserver: Meldungen, Kommentare und alle Links betreffen die Testdatenbank, nicht die echte Karte.'**
  String get servicesDevNotice;

  /// No description provided for @servicesProduction.
  ///
  /// In de, this message translates to:
  /// **'Produktion'**
  String get servicesProduction;

  /// No description provided for @servicesDev.
  ///
  /// In de, this message translates to:
  /// **'Testserver'**
  String get servicesDev;

  /// No description provided for @serviceMap.
  ///
  /// In de, this message translates to:
  /// **'Karte'**
  String get serviceMap;

  /// No description provided for @serviceMapPurpose.
  ///
  /// In de, this message translates to:
  /// **'Kartenstil, Straßen und POIs'**
  String get serviceMapPurpose;

  /// No description provided for @serviceSearch.
  ///
  /// In de, this message translates to:
  /// **'Suche'**
  String get serviceSearch;

  /// No description provided for @serviceSearchPurpose.
  ///
  /// In de, this message translates to:
  /// **'Adress- und POI-Suche'**
  String get serviceSearchPurpose;

  /// No description provided for @serviceDetails.
  ///
  /// In de, this message translates to:
  /// **'Ortsdetails'**
  String get serviceDetails;

  /// No description provided for @serviceDetailsPurpose.
  ///
  /// In de, this message translates to:
  /// **'Adresse, Öffnungszeiten, Website, Telefon'**
  String get serviceDetailsPurpose;

  /// No description provided for @serviceWikipedia.
  ///
  /// In de, this message translates to:
  /// **'Wikipedia'**
  String get serviceWikipedia;

  /// No description provided for @serviceWikipediaPurpose.
  ///
  /// In de, this message translates to:
  /// **'Artikel in der Nähe'**
  String get serviceWikipediaPurpose;

  /// No description provided for @serviceReviews.
  ///
  /// In de, this message translates to:
  /// **'Mangrove Reviews'**
  String get serviceReviews;

  /// No description provided for @serviceReviewsPurpose.
  ///
  /// In de, this message translates to:
  /// **'Bewertungen lesen und veröffentlichen'**
  String get serviceReviewsPurpose;

  /// No description provided for @serviceOsm.
  ///
  /// In de, this message translates to:
  /// **'OpenStreetMap'**
  String get serviceOsm;

  /// No description provided for @serviceOsmPurpose.
  ///
  /// In de, this message translates to:
  /// **'Meldungen an die Karte, Anmeldung'**
  String get serviceOsmPurpose;

  /// No description provided for @serviceOverpass.
  ///
  /// In de, this message translates to:
  /// **'Overpass'**
  String get serviceOverpass;

  /// No description provided for @serviceOverpassPurpose.
  ///
  /// In de, this message translates to:
  /// **'Kategoriensuche als Rückfall'**
  String get serviceOverpassPurpose;

  /// No description provided for @serviceNoEndpoint.
  ///
  /// In de, this message translates to:
  /// **'kein Endpunkt eingetragen'**
  String get serviceNoEndpoint;

  /// No description provided for @serviceCustom.
  ///
  /// In de, this message translates to:
  /// **'eigene Adresse'**
  String get serviceCustom;

  /// No description provided for @serviceEdit.
  ///
  /// In de, this message translates to:
  /// **'Adresse ändern'**
  String get serviceEdit;

  /// No description provided for @serviceReset.
  ///
  /// In de, this message translates to:
  /// **'Voreinstellung laden'**
  String get serviceReset;

  /// No description provided for @serviceEditTitle.
  ///
  /// In de, this message translates to:
  /// **'Adresse für {name}'**
  String serviceEditTitle(String name);

  /// No description provided for @serviceSaved.
  ///
  /// In de, this message translates to:
  /// **'Adresse gespeichert.'**
  String get serviceSaved;

  /// No description provided for @serviceResetDone.
  ///
  /// In de, this message translates to:
  /// **'Voreinstellung wiederhergestellt.'**
  String get serviceResetDone;

  /// No description provided for @serviceTestAndSave.
  ///
  /// In de, this message translates to:
  /// **'Testen & speichern'**
  String get serviceTestAndSave;

  /// No description provided for @serviceTesting.
  ///
  /// In de, this message translates to:
  /// **'Adresse wird geprüft …'**
  String get serviceTesting;

  /// No description provided for @serviceFieldUrl.
  ///
  /// In de, this message translates to:
  /// **'Adresse'**
  String get serviceFieldUrl;

  /// No description provided for @serviceFieldWikipedia.
  ///
  /// In de, this message translates to:
  /// **'Host der Wikipedia'**
  String get serviceFieldWikipedia;

  /// No description provided for @serviceFieldWikipediaHint.
  ///
  /// In de, this message translates to:
  /// **'Nur der Host, ohne https:// und ohne Pfad; {lang} steht für die Sprache.'**
  String serviceFieldWikipediaHint(String lang);

  /// No description provided for @serviceFieldOverpass.
  ///
  /// In de, this message translates to:
  /// **'Endpunkte'**
  String get serviceFieldOverpass;

  /// No description provided for @serviceFieldOverpassHint.
  ///
  /// In de, this message translates to:
  /// **'Eine Adresse je Zeile.'**
  String get serviceFieldOverpassHint;

  /// No description provided for @serviceFieldMangroveApi.
  ///
  /// In de, this message translates to:
  /// **'API'**
  String get serviceFieldMangroveApi;

  /// No description provided for @serviceFieldMangroveUpload.
  ///
  /// In de, this message translates to:
  /// **'Bilder hochladen'**
  String get serviceFieldMangroveUpload;

  /// No description provided for @serviceFieldMangroveFiles.
  ///
  /// In de, this message translates to:
  /// **'Bilder abrufen'**
  String get serviceFieldMangroveFiles;

  /// No description provided for @serviceFieldOsmWeb.
  ///
  /// In de, this message translates to:
  /// **'Website und Anmeldung'**
  String get serviceFieldOsmWeb;

  /// No description provided for @serviceFieldOsmApi.
  ///
  /// In de, this message translates to:
  /// **'Daten-API'**
  String get serviceFieldOsmApi;

  /// No description provided for @serviceFieldOsmHistory.
  ///
  /// In de, this message translates to:
  /// **'Historie'**
  String get serviceFieldOsmHistory;

  /// No description provided for @serviceFieldStyle.
  ///
  /// In de, this message translates to:
  /// **'Stil-Adresse'**
  String get serviceFieldStyle;

  /// No description provided for @serviceFieldStyleHint.
  ///
  /// In de, this message translates to:
  /// **'Adresse einer MapLibre-Stil-Datei (JSON).'**
  String get serviceFieldStyleHint;

  /// No description provided for @serviceFieldAttribution.
  ///
  /// In de, this message translates to:
  /// **'Quellenangabe'**
  String get serviceFieldAttribution;

  /// No description provided for @serviceFieldAttributionHint.
  ///
  /// In de, this message translates to:
  /// **'Nur nötig, wenn der Stil keine eigene enthält; sie erscheint unten links auf der Karte.'**
  String get serviceFieldAttributionHint;

  /// No description provided for @serviceStyleCustom.
  ///
  /// In de, this message translates to:
  /// **'Eigene Adresse …'**
  String get serviceStyleCustom;

  /// No description provided for @serviceProbeUnreachable.
  ///
  /// In de, this message translates to:
  /// **'{url} ist nicht erreichbar. Prüfe die Adresse; im Browser muss der Server außerdem CORS erlauben.'**
  String serviceProbeUnreachable(String url);

  /// No description provided for @serviceProbeStatus.
  ///
  /// In de, this message translates to:
  /// **'{url} antwortet mit {status}.'**
  String serviceProbeStatus(String url, int status);

  /// No description provided for @serviceProbeContent.
  ///
  /// In de, this message translates to:
  /// **'{url}: unerwartete Antwort. Erwartet: {expected}.'**
  String serviceProbeContent(String url, String expected);

  /// No description provided for @serviceProbeAttribution.
  ///
  /// In de, this message translates to:
  /// **'{url} nennt keine Quellenangabe. Trage im Feld „Quellenangabe“ ein, wer die Daten liefert – oder ergänze sources.<Name>.attribution im Stil.'**
  String serviceProbeAttribution(String url);

  /// No description provided for @serviceExpectPhoton.
  ///
  /// In de, this message translates to:
  /// **'Photon-Treffer (JSON mit features)'**
  String get serviceExpectPhoton;

  /// No description provided for @serviceExpectNominatim.
  ///
  /// In de, this message translates to:
  /// **'JSON-Liste der Nominatim-Suche'**
  String get serviceExpectNominatim;

  /// No description provided for @serviceExpectWikipedia.
  ///
  /// In de, this message translates to:
  /// **'Wikipedia-API (JSON mit query)'**
  String get serviceExpectWikipedia;

  /// No description provided for @serviceExpectMangrove.
  ///
  /// In de, this message translates to:
  /// **'Mangrove-Antwort mit reviews'**
  String get serviceExpectMangrove;

  /// No description provided for @serviceExpectOsm.
  ///
  /// In de, this message translates to:
  /// **'OSM-Kapazitäten (version 0.6, JSON oder XML)'**
  String get serviceExpectOsm;

  /// No description provided for @serviceExpectOverpass.
  ///
  /// In de, this message translates to:
  /// **'Overpass-Antwort mit elements'**
  String get serviceExpectOverpass;

  /// No description provided for @serviceExpectMapStyle.
  ///
  /// In de, this message translates to:
  /// **'MapLibre-Stil, Version 8 mit sources'**
  String get serviceExpectMapStyle;

  /// No description provided for @serviceProbeInsecureAssets.
  ///
  /// In de, this message translates to:
  /// **'Gespeichert. Der Stil lädt aber Teile über http; der Browser blockt das womöglich.'**
  String get serviceProbeInsecureAssets;

  /// No description provided for @serviceInputEmpty.
  ///
  /// In de, this message translates to:
  /// **'Bitte eine Adresse eingeben.'**
  String get serviceInputEmpty;

  /// No description provided for @serviceInputInvalid.
  ///
  /// In de, this message translates to:
  /// **'Das ist keine gültige Adresse.'**
  String get serviceInputInvalid;

  /// No description provided for @serviceInputInsecure.
  ///
  /// In de, this message translates to:
  /// **'Nur https:// ist erlaubt – http:// nur für localhost.'**
  String get serviceInputInsecure;

  /// No description provided for @serviceInputCredentials.
  ///
  /// In de, this message translates to:
  /// **'Adressen mit Benutzername oder Passwort werden nicht übernommen.'**
  String get serviceInputCredentials;

  /// No description provided for @serviceInputQuery.
  ///
  /// In de, this message translates to:
  /// **'Adressen mit ? oder # am Ende werden nicht übernommen.'**
  String get serviceInputQuery;

  /// No description provided for @serviceInputWikipediaHost.
  ///
  /// In de, this message translates to:
  /// **'Hier steht nur der Host, ohne https:// und ohne Pfad; {lang} ist erlaubt.'**
  String serviceInputWikipediaHost(String lang);

  /// No description provided for @serviceSignOutTitle.
  ///
  /// In de, this message translates to:
  /// **'OSM-Server wechseln?'**
  String get serviceSignOutTitle;

  /// No description provided for @serviceSignOutBody.
  ///
  /// In de, this message translates to:
  /// **'Deine Anmeldung gehört zum bisherigen Server. Beim Wechsel wird sie verworfen; danach ist eine neue Anmeldung nötig.'**
  String get serviceSignOutBody;

  /// No description provided for @serviceSignOutConfirm.
  ///
  /// In de, this message translates to:
  /// **'Wechseln und abmelden'**
  String get serviceSignOutConfirm;

  /// No description provided for @serviceSignOutCancel.
  ///
  /// In de, this message translates to:
  /// **'Nicht übernehmen'**
  String get serviceSignOutCancel;

  /// No description provided for @serviceSignOutKept.
  ///
  /// In de, this message translates to:
  /// **'Nichts geändert – die Anmeldung bleibt.'**
  String get serviceSignOutKept;

  /// No description provided for @dataImportOsmSignOut.
  ///
  /// In de, this message translates to:
  /// **'Die OSM-Anmeldung wird verworfen: die Datei nennt einen anderen OSM-Server.'**
  String get dataImportOsmSignOut;

  /// No description provided for @reportsEmpty.
  ///
  /// In de, this message translates to:
  /// **'Noch nichts gemeldet.'**
  String get reportsEmpty;

  /// No description provided for @reportsStatusDraft.
  ///
  /// In de, this message translates to:
  /// **'Entwurf'**
  String get reportsStatusDraft;

  /// No description provided for @reportsStatusSent.
  ///
  /// In de, this message translates to:
  /// **'Offen bei OSM'**
  String get reportsStatusSent;

  /// No description provided for @reportsStatusResolved.
  ///
  /// In de, this message translates to:
  /// **'Bei OSM geschlossen'**
  String get reportsStatusResolved;

  /// No description provided for @reportsStatusFailed.
  ///
  /// In de, this message translates to:
  /// **'Nicht gesendet'**
  String get reportsStatusFailed;

  /// No description provided for @reportsSend.
  ///
  /// In de, this message translates to:
  /// **'Senden'**
  String get reportsSend;

  /// No description provided for @reportsOpen.
  ///
  /// In de, this message translates to:
  /// **'Notiz öffnen'**
  String get reportsOpen;

  /// No description provided for @reportsShowOnMap.
  ///
  /// In de, this message translates to:
  /// **'Auf Karte zeigen'**
  String get reportsShowOnMap;

  /// No description provided for @reportsLastComment.
  ///
  /// In de, this message translates to:
  /// **'Letzter Kommentar: {text}'**
  String reportsLastComment(String text);

  /// No description provided for @reportsRefresh.
  ///
  /// In de, this message translates to:
  /// **'Status prüfen'**
  String get reportsRefresh;

  /// No description provided for @reportsRefreshDone.
  ///
  /// In de, this message translates to:
  /// **'Status geprüft, {count} geändert.'**
  String reportsRefreshDone(int count);

  /// No description provided for @reportsReportedOn.
  ///
  /// In de, this message translates to:
  /// **'Gemeldet am {date}'**
  String reportsReportedOn(String date);

  /// No description provided for @reportTitle.
  ///
  /// In de, this message translates to:
  /// **'Meldung an OpenStreetMap'**
  String get reportTitle;

  /// No description provided for @reportIntro.
  ///
  /// In de, this message translates to:
  /// **'Was stimmt nicht?'**
  String get reportIntro;

  /// No description provided for @reportKindClosed.
  ///
  /// In de, this message translates to:
  /// **'Geschlossen'**
  String get reportKindClosed;

  /// No description provided for @reportKindMoved.
  ///
  /// In de, this message translates to:
  /// **'Umgezogen'**
  String get reportKindMoved;

  /// No description provided for @reportKindHours.
  ///
  /// In de, this message translates to:
  /// **'Öffnungszeiten'**
  String get reportKindHours;

  /// No description provided for @reportKindName.
  ///
  /// In de, this message translates to:
  /// **'Name'**
  String get reportKindName;

  /// No description provided for @reportKindAddress.
  ///
  /// In de, this message translates to:
  /// **'Adresse'**
  String get reportKindAddress;

  /// No description provided for @reportKindDuplicate.
  ///
  /// In de, this message translates to:
  /// **'Doppelt'**
  String get reportKindDuplicate;

  /// No description provided for @reportKindOther.
  ///
  /// In de, this message translates to:
  /// **'Sonstiges'**
  String get reportKindOther;

  /// No description provided for @reportKindNewPlace.
  ///
  /// In de, this message translates to:
  /// **'Neuer Ort'**
  String get reportKindNewPlace;

  /// No description provided for @reportValueHours.
  ///
  /// In de, this message translates to:
  /// **'Neue Öffnungszeiten'**
  String get reportValueHours;

  /// No description provided for @reportValueName.
  ///
  /// In de, this message translates to:
  /// **'Neuer Name'**
  String get reportValueName;

  /// No description provided for @reportValueAddress.
  ///
  /// In de, this message translates to:
  /// **'Neue Adresse'**
  String get reportValueAddress;

  /// No description provided for @reportValuePosition.
  ///
  /// In de, this message translates to:
  /// **'Neue Adresse oder Position'**
  String get reportValuePosition;

  /// No description provided for @reportHintLabel.
  ///
  /// In de, this message translates to:
  /// **'Hinweis (optional)'**
  String get reportHintLabel;

  /// No description provided for @reportNewPlaceDetails.
  ///
  /// In de, this message translates to:
  /// **'Weitere Angaben (optional)'**
  String get reportNewPlaceDetails;

  /// No description provided for @reportNameLabel.
  ///
  /// In de, this message translates to:
  /// **'Name'**
  String get reportNameLabel;

  /// No description provided for @reportNameRequired.
  ///
  /// In de, this message translates to:
  /// **'Bitte einen Namen angeben.'**
  String get reportNameRequired;

  /// No description provided for @reportAddressLabel.
  ///
  /// In de, this message translates to:
  /// **'Adresse'**
  String get reportAddressLabel;

  /// No description provided for @reportWebsiteLabel.
  ///
  /// In de, this message translates to:
  /// **'Website'**
  String get reportWebsiteLabel;

  /// No description provided for @reportPhoneLabel.
  ///
  /// In de, this message translates to:
  /// **'Telefon'**
  String get reportPhoneLabel;

  /// No description provided for @reportHoursLabel.
  ///
  /// In de, this message translates to:
  /// **'Öffnungszeiten'**
  String get reportHoursLabel;

  /// No description provided for @reportPreviewTitle.
  ///
  /// In de, this message translates to:
  /// **'So geht die Meldung raus'**
  String get reportPreviewTitle;

  /// No description provided for @reportPublicWarning.
  ///
  /// In de, this message translates to:
  /// **'Die Meldung ist öffentlich und lässt sich nicht zurücknehmen – auch nicht durch dich. Sie steht danach auf openstreetmap.org.'**
  String get reportPublicWarning;

  /// No description provided for @reportSend.
  ///
  /// In de, this message translates to:
  /// **'An OpenStreetMap senden'**
  String get reportSend;

  /// No description provided for @reportSent.
  ///
  /// In de, this message translates to:
  /// **'Meldung gesendet. Notiz {id}.'**
  String reportSent(int id);

  /// No description provided for @reportSendFailed.
  ///
  /// In de, this message translates to:
  /// **'Nicht gesendet. Die Meldung bleibt gespeichert und lässt sich erneut senden.'**
  String get reportSendFailed;

  /// No description provided for @reportRateLimited.
  ///
  /// In de, this message translates to:
  /// **'OpenStreetMap nimmt gerade keine Notizen von dieser Adresse an. Bitte später erneut versuchen.'**
  String get reportRateLimited;

  /// No description provided for @reportAuthExpired.
  ///
  /// In de, this message translates to:
  /// **'Die Anmeldung gilt nicht mehr. Bitte erneut anmelden – die Meldung bleibt gespeichert.'**
  String get reportAuthExpired;

  /// No description provided for @reportLoginTitle.
  ///
  /// In de, this message translates to:
  /// **'Anonym melden?'**
  String get reportLoginTitle;

  /// No description provided for @reportLoginBody.
  ///
  /// In de, this message translates to:
  /// **'Mit einem OpenStreetMap-Konto bekommst du Antworten per E-Mail, und es wird keine IP-Adresse gespeichert.'**
  String get reportLoginBody;

  /// No description provided for @reportLoginAction.
  ///
  /// In de, this message translates to:
  /// **'Mit OSM anmelden'**
  String get reportLoginAction;

  /// No description provided for @reportAnonymousAction.
  ///
  /// In de, this message translates to:
  /// **'Anonym senden'**
  String get reportAnonymousAction;

  /// No description provided for @reportNeverAsk.
  ///
  /// In de, this message translates to:
  /// **'Nie mehr fragen'**
  String get reportNeverAsk;

  /// No description provided for @reportLoginThenSend.
  ///
  /// In de, this message translates to:
  /// **'Die Meldung liegt als Entwurf bereit. Unter Einstellungen → OpenStreetMap → Meine OSM-Meldungen kannst du sie senden.'**
  String get reportLoginThenSend;

  /// No description provided for @poiReportAction.
  ///
  /// In de, this message translates to:
  /// **'Korrektur vorschlagen'**
  String get poiReportAction;

  /// No description provided for @poiReportNewPlace.
  ///
  /// In de, this message translates to:
  /// **'Ort vorschlagen'**
  String get poiReportNewPlace;

  /// No description provided for @osmEditAction.
  ///
  /// In de, this message translates to:
  /// **'In OSM bearbeiten'**
  String get osmEditAction;

  /// No description provided for @proposalLabel.
  ///
  /// In de, this message translates to:
  /// **'Vorschlag'**
  String get proposalLabel;

  /// No description provided for @placeHideOnMap.
  ///
  /// In de, this message translates to:
  /// **'Auf Karte ausblenden'**
  String get placeHideOnMap;

  /// No description provided for @placeShowOnMap.
  ///
  /// In de, this message translates to:
  /// **'Auf Karte einblenden'**
  String get placeShowOnMap;

  /// No description provided for @placeHiddenOnMapToast.
  ///
  /// In de, this message translates to:
  /// **'{name} ist auf deiner Karte ausgeblendet.'**
  String placeHiddenOnMapToast(String name);

  /// No description provided for @placeShownOnMapToast.
  ///
  /// In de, this message translates to:
  /// **'{name} ist auf deiner Karte eingeblendet.'**
  String placeShownOnMapToast(String name);

  /// No description provided for @editorSaveAndReport.
  ///
  /// In de, this message translates to:
  /// **'An OSM vorschlagen …'**
  String get editorSaveAndReport;

  /// No description provided for @settingsSyncTitle.
  ///
  /// In de, this message translates to:
  /// **'Synchronisation'**
  String get settingsSyncTitle;

  /// No description provided for @settingsSyncHint.
  ///
  /// In de, this message translates to:
  /// **'Orte, Listen und Einstellungen über WebDAV abgleichen'**
  String get settingsSyncHint;

  /// No description provided for @syncExplain.
  ///
  /// In de, this message translates to:
  /// **'Der Abgleich legt eine verschlüsselte Sync-Datei in deinem WebDAV-Ziel ab. Orte, Listen, Meldungen und Einstellungen werden zusammengeführt; je Eintrag gilt die neuere Fassung. Was auf beiden Seiten geändert wurde, wird gefragt. Die Sync-Passphrase bleibt nur für diese Sitzung im Speicher, die Zugangsdaten liegen nur auf diesem Gerät und wandern nicht in Export oder Import.'**
  String get syncExplain;

  /// No description provided for @syncUrlLabel.
  ///
  /// In de, this message translates to:
  /// **'Adresse der Sync-Datei'**
  String get syncUrlLabel;

  /// No description provided for @syncUrlHint.
  ///
  /// In de, this message translates to:
  /// **'https://cloud.example/remote.php/dav/files/ich/open_maps/sync.enc'**
  String get syncUrlHint;

  /// No description provided for @syncFolderTitle.
  ///
  /// In de, this message translates to:
  /// **'Datei im Ordner anlegen?'**
  String get syncFolderTitle;

  /// No description provided for @syncFolderBody.
  ///
  /// In de, this message translates to:
  /// **'Die Adresse zeigt auf einen Ordner. Soll die Sync-Datei dort als {name} angelegt werden?\n\n{url}'**
  String syncFolderBody(String name, String url);

  /// No description provided for @syncFolderConfirm.
  ///
  /// In de, this message translates to:
  /// **'Datei anlegen'**
  String get syncFolderConfirm;

  /// No description provided for @syncUsernameLabel.
  ///
  /// In de, this message translates to:
  /// **'Benutzer'**
  String get syncUsernameLabel;

  /// No description provided for @syncUsernameHint.
  ///
  /// In de, this message translates to:
  /// **'Nextcloud: der Anmeldename (oft die E-Mail-Adresse), nicht der Benutzername aus dem Pfad.'**
  String get syncUsernameHint;

  /// No description provided for @syncPasswordLabel.
  ///
  /// In de, this message translates to:
  /// **'App-Passwort'**
  String get syncPasswordLabel;

  /// No description provided for @syncPasswordHint.
  ///
  /// In de, this message translates to:
  /// **'In Nextcloud unter Einstellungen → Sicherheit ein App-Passwort erzeugen; nicht das Anmeldepasswort.'**
  String get syncPasswordHint;

  /// No description provided for @syncCredentialsMissing.
  ///
  /// In de, this message translates to:
  /// **'Bitte Benutzer und App-Passwort eintragen.'**
  String get syncCredentialsMissing;

  /// No description provided for @syncIncludeIdentity.
  ///
  /// In de, this message translates to:
  /// **'Mangrove-ID mitsynchronisieren'**
  String get syncIncludeIdentity;

  /// No description provided for @syncIncludeIdentityHint.
  ///
  /// In de, this message translates to:
  /// **'Dann reist der umhüllte Signaturschlüssel mit und ein neues Gerät braucht keine Sicherungsdatei. Die Mangrove-Passphrase bleibt zum Signieren nötig; zwei verschiedene IDs fragen nach.'**
  String get syncIncludeIdentityHint;

  /// No description provided for @syncAuto.
  ///
  /// In de, this message translates to:
  /// **'Nach jeder Änderung synchronisieren'**
  String get syncAuto;

  /// No description provided for @syncAutoHint.
  ///
  /// In de, this message translates to:
  /// **'Kurz nach dem letzten Schreiben. Treten Konflikte auf, hält der Lauf an, ohne etwas zu überschreiben; der Knopf unten fragt dann.'**
  String get syncAutoHint;

  /// No description provided for @syncSave.
  ///
  /// In de, this message translates to:
  /// **'Zugangsdaten speichern'**
  String get syncSave;

  /// No description provided for @syncCheck.
  ///
  /// In de, this message translates to:
  /// **'Verbindung prüfen'**
  String get syncCheck;

  /// No description provided for @syncNow.
  ///
  /// In de, this message translates to:
  /// **'Jetzt synchronisieren'**
  String get syncNow;

  /// No description provided for @syncForget.
  ///
  /// In de, this message translates to:
  /// **'Zugangsdaten löschen'**
  String get syncForget;

  /// No description provided for @syncSaved.
  ///
  /// In de, this message translates to:
  /// **'Zugangsdaten gespeichert.'**
  String get syncSaved;

  /// No description provided for @syncCheckFound.
  ///
  /// In de, this message translates to:
  /// **'Erreichbar. Die Sync-Datei liegt dort schon.'**
  String get syncCheckFound;

  /// No description provided for @syncCheckEmpty.
  ///
  /// In de, this message translates to:
  /// **'Erreichbar. Die Sync-Datei entsteht beim ersten Abgleich.'**
  String get syncCheckEmpty;

  /// No description provided for @syncNever.
  ///
  /// In de, this message translates to:
  /// **'Noch nie synchronisiert.'**
  String get syncNever;

  /// No description provided for @syncLast.
  ///
  /// In de, this message translates to:
  /// **'Zuletzt synchronisiert: {at}'**
  String syncLast(String at);

  /// No description provided for @syncBusy.
  ///
  /// In de, this message translates to:
  /// **'Synchronisiere …'**
  String get syncBusy;

  /// No description provided for @syncCanceled.
  ///
  /// In de, this message translates to:
  /// **'Abgebrochen; es wurde nichts geschrieben.'**
  String get syncCanceled;

  /// No description provided for @syncFailed.
  ///
  /// In de, this message translates to:
  /// **'Abgleich fehlgeschlagen: {reason}'**
  String syncFailed(String reason);

  /// No description provided for @syncPending.
  ///
  /// In de, this message translates to:
  /// **'Sync angehalten: {count, plural, =1{ein offener Konflikt} other{{count} offene Konflikte}}. Bitte „Jetzt synchronisieren“ tippen.'**
  String syncPending(int count);

  /// No description provided for @syncResultPlaces.
  ///
  /// In de, this message translates to:
  /// **'Orte: {added} neu, {updated} übernommen.'**
  String syncResultPlaces(int added, int updated);

  /// No description provided for @syncResultLists.
  ///
  /// In de, this message translates to:
  /// **'Listen: {added} neu, {updated} übernommen.'**
  String syncResultLists(int added, int updated);

  /// No description provided for @syncResultReports.
  ///
  /// In de, this message translates to:
  /// **'Meldungen: {added} neu, {updated} übernommen.'**
  String syncResultReports(int added, int updated);

  /// No description provided for @syncResultFields.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, =1{Ein Feld zusammengeführt.} other{{count} Felder zusammengeführt.}}'**
  String syncResultFields(int count);

  /// No description provided for @syncResultCopies.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, =1{Eine Konfliktkopie angelegt.} other{{count} Konfliktkopien angelegt.}}'**
  String syncResultCopies(int count);

  /// No description provided for @syncResultSettings.
  ///
  /// In de, this message translates to:
  /// **'Einstellungen auf beiden Seiten geändert, lokal gilt: {keys}'**
  String syncResultSettings(String keys);

  /// No description provided for @syncResultIdentityFrom.
  ///
  /// In de, this message translates to:
  /// **'Mangrove-ID aus dem Sync übernommen.'**
  String get syncResultIdentityFrom;

  /// No description provided for @syncResultIdentityTo.
  ///
  /// In de, this message translates to:
  /// **'Mangrove-ID hochgeladen.'**
  String get syncResultIdentityTo;

  /// No description provided for @syncResultIdentityOff.
  ///
  /// In de, this message translates to:
  /// **'Mangrove-ID wird nicht mit synchronisiert.'**
  String get syncResultIdentityOff;

  /// No description provided for @syncPassphraseTitle.
  ///
  /// In de, this message translates to:
  /// **'Sync-Passphrase'**
  String get syncPassphraseTitle;

  /// No description provided for @syncPassphraseBody.
  ///
  /// In de, this message translates to:
  /// **'Sie verschlüsselt die Sync-Datei. Beim ersten Abgleich legst du sie hier fest; auf jedem weiteren Gerät dieselbe eingeben. Mindestens {min} Zeichen. Sie ist nicht die Mangrove-Passphrase – die bleibt zusätzlich nötig, um den Signaturschlüssel zu entsperren.'**
  String syncPassphraseBody(int min);

  /// No description provided for @syncPassphraseLabel.
  ///
  /// In de, this message translates to:
  /// **'Sync-Passphrase'**
  String get syncPassphraseLabel;

  /// No description provided for @syncCopySuffix.
  ///
  /// In de, this message translates to:
  /// **' (Konflikt)'**
  String get syncCopySuffix;

  /// No description provided for @syncConflictTitle.
  ///
  /// In de, this message translates to:
  /// **'Konflikt lösen'**
  String get syncConflictTitle;

  /// No description provided for @syncConflictIntro.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, =1{Ein Eintrag wurde auf beiden Geräten geändert. Wähle, welche Fassung gilt.} other{{count} Einträge wurden auf beiden Geräten geändert. Wähle je Eintrag, welche Fassung gilt.}}'**
  String syncConflictIntro(int count);

  /// No description provided for @syncConflictNewest.
  ///
  /// In de, this message translates to:
  /// **'Überall die neuere Fassung'**
  String get syncConflictNewest;

  /// No description provided for @syncConflictApply.
  ///
  /// In de, this message translates to:
  /// **'Übernehmen und synchronisieren'**
  String get syncConflictApply;

  /// No description provided for @syncConflictNoBase.
  ///
  /// In de, this message translates to:
  /// **'Auf beiden Geräten vorhanden, aber ohne gemeinsamen Stand. Welche Fassung soll gelten?'**
  String get syncConflictNoBase;

  /// No description provided for @syncConflictLocal.
  ///
  /// In de, this message translates to:
  /// **'Dieses Gerät'**
  String get syncConflictLocal;

  /// No description provided for @syncConflictServer.
  ///
  /// In de, this message translates to:
  /// **'Sync'**
  String get syncConflictServer;

  /// No description provided for @syncConflictKeepBoth.
  ///
  /// In de, this message translates to:
  /// **'Beide behalten'**
  String get syncConflictKeepBoth;

  /// No description provided for @syncConflictKeepBothHint.
  ///
  /// In de, this message translates to:
  /// **'Die andere Fassung bleibt als Kopie „(Konflikt)“ erhalten.'**
  String get syncConflictKeepBothHint;

  /// No description provided for @syncConflictNothing.
  ///
  /// In de, this message translates to:
  /// **'—'**
  String get syncConflictNothing;

  /// No description provided for @syncForgetTitle.
  ///
  /// In de, this message translates to:
  /// **'Zugangsdaten löschen?'**
  String get syncForgetTitle;

  /// No description provided for @syncForgetBody.
  ///
  /// In de, this message translates to:
  /// **'Adresse, Benutzer und App-Passwort werden von diesem Gerät entfernt. Die Sync-Datei auf dem Server bleibt, wie sie ist.'**
  String get syncForgetBody;

  /// No description provided for @syncFieldName.
  ///
  /// In de, this message translates to:
  /// **'Name'**
  String get syncFieldName;

  /// No description provided for @syncFieldNote.
  ///
  /// In de, this message translates to:
  /// **'Notiz'**
  String get syncFieldNote;

  /// No description provided for @syncFieldRating.
  ///
  /// In de, this message translates to:
  /// **'Sterne'**
  String get syncFieldRating;

  /// No description provided for @syncFieldVisited.
  ///
  /// In de, this message translates to:
  /// **'Besucht'**
  String get syncFieldVisited;

  /// No description provided for @syncFieldList.
  ///
  /// In de, this message translates to:
  /// **'Ordner'**
  String get syncFieldList;

  /// No description provided for @syncFieldCategory.
  ///
  /// In de, this message translates to:
  /// **'Kategorie'**
  String get syncFieldCategory;

  /// No description provided for @syncFieldAddress.
  ///
  /// In de, this message translates to:
  /// **'Adresse'**
  String get syncFieldAddress;

  /// No description provided for @syncFieldWebsite.
  ///
  /// In de, this message translates to:
  /// **'Website'**
  String get syncFieldWebsite;

  /// No description provided for @syncFieldPhone.
  ///
  /// In de, this message translates to:
  /// **'Telefon'**
  String get syncFieldPhone;

  /// No description provided for @syncFieldHours.
  ///
  /// In de, this message translates to:
  /// **'Öffnungszeiten'**
  String get syncFieldHours;

  /// No description provided for @syncFieldImages.
  ///
  /// In de, this message translates to:
  /// **'Bilder'**
  String get syncFieldImages;

  /// No description provided for @syncFieldTags.
  ///
  /// In de, this message translates to:
  /// **'Etiketten'**
  String get syncFieldTags;

  /// No description provided for @syncFieldHidden.
  ///
  /// In de, this message translates to:
  /// **'Auf Karte ausgeblendet'**
  String get syncFieldHidden;

  /// No description provided for @syncFieldSort.
  ///
  /// In de, this message translates to:
  /// **'Reihenfolge'**
  String get syncFieldSort;

  /// No description provided for @preventProfiling.
  ///
  /// In de, this message translates to:
  /// **'Profilbildung verhindern'**
  String get preventProfiling;

  /// No description provided for @preventProfilingExplain.
  ///
  /// In de, this message translates to:
  /// **'Fragt nach der eingestellten Zahl Bewertungen je ID, ob eine neue ID angelegt werden soll.'**
  String get preventProfilingExplain;

  /// No description provided for @preventProfilingInfoTooltip.
  ///
  /// In de, this message translates to:
  /// **'Was bewirkt das?'**
  String get preventProfilingInfoTooltip;

  /// No description provided for @preventProfilingInfoTitle.
  ///
  /// In de, this message translates to:
  /// **'Profilbildung verhindern'**
  String get preventProfilingInfoTitle;

  /// No description provided for @preventProfilingInfoBody.
  ///
  /// In de, this message translates to:
  /// **'Nach der eingestellten Zahl veröffentlichter Bewertungen fragt die App vor der nächsten Bewertung, ob eine neue ID angelegt werden soll. Standard sind 7 Bewertungen je ID, gefragt wird also vor der 8.\n\nSo kann Mangrove die Bewertungen nicht ohne Weiteres einem einzigen Profil zuordnen. Eine Garantie ist das nicht: Gleicher Nickname, gleiche Bilder, exakte Zeitpunkte, Orte und Netzwerkadressen können IDs weiterhin verknüpfen. Deshalb bekommt jede ID am besten einen eigenen Nickname.\n\nJede ID braucht eine Sicherung. Wird eine ID entfernt, lassen sich ihre Bewertungen hier nicht mehr ändern oder löschen.'**
  String get preventProfilingInfoBody;

  /// No description provided for @reviewsPerIdentity.
  ///
  /// In de, this message translates to:
  /// **'Bewertungen pro ID'**
  String get reviewsPerIdentity;

  /// No description provided for @reviewsPerIdentityExplain.
  ///
  /// In de, this message translates to:
  /// **'Nach so vielen veröffentlichten Bewertungen fragt die App vor der nächsten, ob eine neue ID angelegt werden soll.'**
  String get reviewsPerIdentityExplain;

  /// No description provided for @reviewsPerIdentityInvalid.
  ///
  /// In de, this message translates to:
  /// **'Bitte eine Zahl zwischen 2 und 100 eingeben.'**
  String get reviewsPerIdentityInvalid;

  /// No description provided for @reviewsPerIdentitySaved.
  ///
  /// In de, this message translates to:
  /// **'Gespeichert: {count} Bewertungen je ID.'**
  String reviewsPerIdentitySaved(int count);

  /// No description provided for @identitiesSection.
  ///
  /// In de, this message translates to:
  /// **'Identitäten'**
  String get identitiesSection;

  /// No description provided for @identitiesExplain.
  ///
  /// In de, this message translates to:
  /// **'Die Haupt-ID signiert neue Bewertungen; ältere Bewertungen bleiben über ihre eigene ID änderbar. Signiert wird auf diesem Gerät – Mangrove bekommt nur den öffentlichen Teil.'**
  String get identitiesExplain;

  /// No description provided for @identityNew.
  ///
  /// In de, this message translates to:
  /// **'Neue ID'**
  String get identityNew;

  /// No description provided for @identityNewExplain.
  ///
  /// In de, this message translates to:
  /// **'Die neue ID wird zur Haupt-ID und signiert die nächsten Bewertungen.'**
  String get identityNewExplain;

  /// No description provided for @identityOwnPassphrase.
  ///
  /// In de, this message translates to:
  /// **'Eigene Passphrase für diese ID'**
  String get identityOwnPassphrase;

  /// No description provided for @identityOwnPassphraseExplain.
  ///
  /// In de, this message translates to:
  /// **'Sonst gilt die Master-Passphrase. Eine eigene Passphrase schützt diese ID zusätzlich, muss aber gemerkt werden.'**
  String get identityOwnPassphraseExplain;

  /// No description provided for @identityCreate.
  ///
  /// In de, this message translates to:
  /// **'Anlegen'**
  String get identityCreate;

  /// No description provided for @identityCreated.
  ///
  /// In de, this message translates to:
  /// **'Neue ID angelegt.'**
  String get identityCreated;

  /// No description provided for @identityOwnPassphraseShort.
  ///
  /// In de, this message translates to:
  /// **'eigene Passphrase'**
  String get identityOwnPassphraseShort;

  /// No description provided for @identityMasterPassphraseShort.
  ///
  /// In de, this message translates to:
  /// **'Master-Passphrase'**
  String get identityMasterPassphraseShort;

  /// No description provided for @identityNeedsBackup.
  ///
  /// In de, this message translates to:
  /// **'noch nicht gesichert'**
  String get identityNeedsBackup;

  /// No description provided for @identityBackupStale.
  ///
  /// In de, this message translates to:
  /// **'Sicherung mit alter Passphrase'**
  String get identityBackupStale;

  /// No description provided for @identityUnnamed.
  ///
  /// In de, this message translates to:
  /// **'Ohne Nickname'**
  String get identityUnnamed;

  /// No description provided for @identityReviewCount.
  ///
  /// In de, this message translates to:
  /// **'{count} Bewertungen'**
  String identityReviewCount(int count);

  /// No description provided for @identityActions.
  ///
  /// In de, this message translates to:
  /// **'Aktionen'**
  String get identityActions;

  /// No description provided for @identityShowReviews.
  ///
  /// In de, this message translates to:
  /// **'Bewertungen anzeigen'**
  String get identityShowReviews;

  /// No description provided for @identityNickname.
  ///
  /// In de, this message translates to:
  /// **'Nickname ändern'**
  String get identityNickname;

  /// No description provided for @identityReviewsTitle.
  ///
  /// In de, this message translates to:
  /// **'Bewertungen von {name}'**
  String identityReviewsTitle(String name);

  /// No description provided for @identityReviewsEmpty.
  ///
  /// In de, this message translates to:
  /// **'Diese ID hat noch keine veröffentlichte Bewertung.'**
  String get identityReviewsEmpty;

  /// No description provided for @identityMakeActive.
  ///
  /// In de, this message translates to:
  /// **'Als Haupt-ID verwenden'**
  String get identityMakeActive;

  /// No description provided for @identityActivated.
  ///
  /// In de, this message translates to:
  /// **'{name} ist jetzt die Haupt-ID.'**
  String identityActivated(String name);

  /// No description provided for @identityPassphrase.
  ///
  /// In de, this message translates to:
  /// **'Passphrase'**
  String get identityPassphrase;

  /// No description provided for @identityChangeOwn.
  ///
  /// In de, this message translates to:
  /// **'Eigene Passphrase ändern'**
  String get identityChangeOwn;

  /// No description provided for @identitySetOwn.
  ///
  /// In de, this message translates to:
  /// **'Eigene Passphrase setzen'**
  String get identitySetOwn;

  /// No description provided for @identityUseMaster.
  ///
  /// In de, this message translates to:
  /// **'Master-Passphrase verwenden'**
  String get identityUseMaster;

  /// No description provided for @identityRemove.
  ///
  /// In de, this message translates to:
  /// **'ID entfernen'**
  String get identityRemove;

  /// No description provided for @identityRemoveTitle.
  ///
  /// In de, this message translates to:
  /// **'ID entfernen?'**
  String get identityRemoveTitle;

  /// No description provided for @identityRemoveBody.
  ///
  /// In de, this message translates to:
  /// **'Die ID wird von diesem Gerät entfernt. Eine Sicherung bleibt gültig.'**
  String get identityRemoveBody;

  /// No description provided for @identityRemoveWithReviews.
  ///
  /// In de, this message translates to:
  /// **'Die ID hat {count} veröffentlichte Bewertungen. Nach dem Entfernen lassen sie sich hier nicht mehr ändern oder löschen.'**
  String identityRemoveWithReviews(int count);

  /// No description provided for @identityRemoved.
  ///
  /// In de, this message translates to:
  /// **'ID entfernt.'**
  String get identityRemoved;

  /// No description provided for @identityNewPassphraseBody.
  ///
  /// In de, this message translates to:
  /// **'Die neue ID braucht eine Passphrase mit mindestens {min} Zeichen.'**
  String identityNewPassphraseBody(int min);

  /// No description provided for @identitiesBackupTitle.
  ///
  /// In de, this message translates to:
  /// **'Alle IDs sichern'**
  String get identitiesBackupTitle;

  /// No description provided for @identitiesBackupBody.
  ///
  /// In de, this message translates to:
  /// **'Die Datei enthält alle IDs, aber keine Orte. Sie wird mit einer Passphrase von mindestens {min} Zeichen verschlüsselt.'**
  String identitiesBackupBody(int min);

  /// No description provided for @identitiesBackupAll.
  ///
  /// In de, this message translates to:
  /// **'Alle IDs sichern'**
  String get identitiesBackupAll;

  /// No description provided for @identitiesRestoreBody.
  ///
  /// In de, this message translates to:
  /// **'Diese Datei ist die Sammelsicherung „Alle IDs sichern“. Sie ist mit ihrer eigenen Passphrase verschlüsselt – nicht mit der Passphrase deiner Mangrove-ID.'**
  String get identitiesRestoreBody;

  /// No description provided for @identitiesRestored.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, =1{1 ID wiederhergestellt.} other{{count} IDs wiederhergestellt.}}'**
  String identitiesRestored(int count);

  /// No description provided for @passphraseChangeTitle.
  ///
  /// In de, this message translates to:
  /// **'Passphrase ändern'**
  String get passphraseChangeTitle;

  /// No description provided for @passphraseChangeCurrentBody.
  ///
  /// In de, this message translates to:
  /// **'Gib zuerst die bisherige Passphrase ein.'**
  String get passphraseChangeCurrentBody;

  /// No description provided for @passphraseChangeNewBody.
  ///
  /// In de, this message translates to:
  /// **'Die neue Passphrase muss mindestens {min} Zeichen haben.'**
  String passphraseChangeNewBody(int min);

  /// No description provided for @passphraseNew.
  ///
  /// In de, this message translates to:
  /// **'Neue Passphrase'**
  String get passphraseNew;

  /// No description provided for @passphraseChangeMaster.
  ///
  /// In de, this message translates to:
  /// **'Master-Passphrase ändern'**
  String get passphraseChangeMaster;

  /// No description provided for @passphraseChangedTitle.
  ///
  /// In de, this message translates to:
  /// **'Passphrase geändert'**
  String get passphraseChangedTitle;

  /// No description provided for @passphraseChangedBody.
  ///
  /// In de, this message translates to:
  /// **'Die ID ist dieselbe. Alte Sicherungen bleiben gültig, öffnen aber nur mit der alten Passphrase. Wenn die alte Passphrase abhandengekommen ist, hilft nur eine neue ID. Lade jetzt eine neue Sicherung herunter.'**
  String get passphraseChangedBody;

  /// No description provided for @passphraseChangedLater.
  ///
  /// In de, this message translates to:
  /// **'Später'**
  String get passphraseChangedLater;

  /// No description provided for @passphraseChangedBackup.
  ///
  /// In de, this message translates to:
  /// **'Neues Backup'**
  String get passphraseChangedBackup;

  /// No description provided for @progressReencrypting.
  ///
  /// In de, this message translates to:
  /// **'Umschläge werden neu versiegelt …'**
  String get progressReencrypting;

  /// No description provided for @passphraseOwnBody.
  ///
  /// In de, this message translates to:
  /// **'Diese ID hat eine eigene Passphrase.'**
  String get passphraseOwnBody;

  /// No description provided for @passphraseOwn.
  ///
  /// In de, this message translates to:
  /// **'Eigene Passphrase'**
  String get passphraseOwn;

  /// No description provided for @passphraseWrongOwn.
  ///
  /// In de, this message translates to:
  /// **'Die eigene Passphrase stimmt nicht.'**
  String get passphraseWrongOwn;

  /// No description provided for @profilingPromptTitle.
  ///
  /// In de, this message translates to:
  /// **'Neue ID anlegen?'**
  String get profilingPromptTitle;

  /// No description provided for @profilingPromptBody.
  ///
  /// In de, this message translates to:
  /// **'Diese ID hat {count} veröffentlichte Bewertungen (eingestellt: {limit} je ID). Eine neue ID verhindert, dass Mangrove alle Bewertungen einem Profil zuordnet.'**
  String profilingPromptBody(int count, int limit);

  /// No description provided for @profilingKeep.
  ///
  /// In de, this message translates to:
  /// **'Weiter mit dieser ID'**
  String get profilingKeep;

  /// No description provided for @profilingNewIdentity.
  ///
  /// In de, this message translates to:
  /// **'Neue ID anlegen'**
  String get profilingNewIdentity;

  /// No description provided for @dataImportIdentitiesSkipped.
  ///
  /// In de, this message translates to:
  /// **'{count} IDs in der Datei waren beschädigt oder über der Grenze und wurden übersprungen.'**
  String dataImportIdentitiesSkipped(int count);

  /// No description provided for @keyUnreadable.
  ///
  /// In de, this message translates to:
  /// **'Die gespeicherte Schlüsseldatei ist unlesbar. Stelle sie aus einer Sicherung wieder her.'**
  String get keyUnreadable;

  /// No description provided for @showPointsOnMap.
  ///
  /// In de, this message translates to:
  /// **'Punkte dieses Ordners auf der Karte anzeigen'**
  String get showPointsOnMap;

  /// No description provided for @hidePointsOnMap.
  ///
  /// In de, this message translates to:
  /// **'Punkte dieses Ordners auf der Karte ausblenden'**
  String get hidePointsOnMap;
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
