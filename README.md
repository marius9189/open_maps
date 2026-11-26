# Karte – private Karten-App

Vorstufe zur großen Karten-App (`docs/plan-full.md`): Orte antippen, merken,
Notizen und eigene Sterne vergeben, Bewertungen aus Mangrove lesen.
Kein Server, kein Konto, keine Veröffentlichung.

## Starten

```bash
flutter pub get
flutter run -d chrome          # Entwicklung
flutter build web --release    # Auslieferung nach build/web
node ../../tools/serve.js build/web 8099
```

Flutter SDK ≥ 3.44 (getestet mit 3.50.1) und Chrome oder Edge.

## Aufbau

```
apps/app                     Flutter-Client (Web)
  lib/src/map                Karte, Ebenen, POI-Tap
  lib/src/places             Editor und Detail-Sheets
  lib/src/search             Photon-Adapter (SearchProvider)
  lib/src/reviews            Mangrove-Adapter (ReviewSource)
  lib/src/storage            lokale Ablage (PlaceStore), Profil-Laden
packages/core                Modelle und Schnittstellen, Flutter-frei
  lib/src/model              Place, PlaceList, Review, ProviderProfile, Kategorien
  lib/src/repo               PlaceStore, ReviewSource, ReviewPublisher, SearchProvider
tools/serve.js               statischer Testserver
tools/pois                   Export der vorberechneten Kategorie-Dateien
docs                         Pläne
```

Regel: `packages/core` kennt keine URL, keinen Widget-Baum, keine Datenbank.
Jede Außenwelt steckt hinter einer Schnittstelle und wird in `apps/app`
implementiert.

## Stand

| Stufe | Inhalt | Stand |
|---|---|---|
| P0 | Karte, Profil, POIs aus dem Basemap-Style, Standort, Kartenmitte | fertig |
| P1 | Orte anlegen/bearbeiten/löschen, Kategorien, Notizen, eigene Sterne, lokale Suche, Ordner | fertig |
| P2 | POI-Tap mit Detail, Photon-Suche mit Pins und bleibender Trefferliste, Mangrove lesen | fertig |
| P3 | Export/Import, PWA-Offline-Shell | offen |
| P4 | Android-Target, signierte Entwürfe | offen |

## Entscheidungen und Abweichungen vom Plan

- **Speicher: sembast (Dokumente) statt drift/SQLite-WASM.** Ein API auf Web
  und nativ, kein WASM-Setup; gefiltert wird ohnehin im Speicher. Die
  Schnittstelle `PlaceStore` bleibt, ein SQL-Adapter ist später möglich.
- **POIs kommen aus dem Kartenstyle**, nicht aus einer eigenen Datenbank.
  `PoiSource`-Naht existiert als Konzept; eingebaut ist der Weg über
  `queryRenderedFeatures` der Basemap. In Plan 1 ersetzt der kanonische Index
  nur den Adapter.
- **Eigene Bewertungen sind `myRating` + `note` am Ort**, direkt im
  Detail-Sheet über den Mangrove-Bewertungen erfasst (Sterne, Notizfeld,
  „Bewertung speichern"), kein signierter Entwurf. `ReviewDraft` und
  `ReviewPublisher` liegen bereit; Signatur ist ein späterer Adapter.
- **Ordner unter „Meine Orte":** neue Orte landen in „Gespeichert"
  (`listId == null`) und lassen sich in eigene Ordner verschieben. „Besucht"
  und „Meine Bewertungen" sind automatische, unabhängige Ansichten über
  `visited` bzw. `myRating` – ohne eigene Zuordnung und ohne manuelles
  Verschieben. Ordner sind `PlaceList`-Dokumente im lokalen Speicher.
- **Quellen-Identität:** ULID pro Ort, `sourceRef` nur als Herkunft
  (`osm:node/123`). Duplikatprüfung: 25 m + gleicher Name.
- **Standort ist eine eigene Ebene** (`my-position`), nicht der Puck des
  Karten-Plugins. Er bleibt sichtbar, wenn die Karte zu einem Suchtreffer
  fliegt oder das Tracking endet. Berechtigung wird erst beim Tippen auf den
  Standort-Knopf abgefragt, danach läuft der Positionsstrom weiter.
- **Orte anlegen geht auch ohne POI:** Rechtsklick (Desktop) oder langes
  Drücken (Touch) auf der Karte öffnet den Editor genau an dieser Stelle;
  der Plus-Knopf nimmt die Kartenmitte. Die Ereignisse hängen am Dokument,
  weil das Karten-Canvas Flutter-Gesten schluckt (`context_gestures_web.dart`).
- **Eigene Orte sind Teil der Suche.** Sie erscheinen vor den Netztreffern,
  mit Amber-Pin und dem Vermerk „Eigener Ort"; ein Klick führt in ihre
  Details statt in einen neuen Entwurf. Ein gleichnamiger Netztreffer an
  derselben Stelle wird verdrängt, damit nichts doppelt in der Liste steht.
  Fällt das Netz aus, bleiben die eigenen Treffer sichtbar.
- **Trefferliste:** zeigt Bewertung (Sterne + Anzahl) je Eintrag, sobald
  Mangrove eine hat; die Kurzfassung kommt aus `/subject/...` und wird pro
  Geo-URI gecacht. Am Ende der Liste lädt „Weitere Treffer laden" jeweils
  zehn mehr (Photon bis 50); die Kamera bleibt dabei stehen.
- **Wikipedia je Ort:** Geosuche im Umkreis (600 m), eine Vorschau mit
  Einleitung als reinem Text und Vorschaubild, „mehr" klappt den ganzen
  Abschnitt auf, „Artikel" öffnet die Seite. Angezeigt wird nur, was zum
  Ortsnamen passt (Titel enthält den Namen oder beide teilen ein
  aussagekräftiges Wort) – sonst gewinnt das Nachbargebäude. Inhalte
  CC BY-SA 4.0, Quelle wird angezeigt.
- **POI-Details aus OSM:** Adresse, Öffnungszeiten, Website, Telefon,
  Barrierefreiheit und Betreiber kommen über Nominatim (`lookup` bei bekannter
  OSM-ID, sonst `reverse`, sonst Namenssuche im Umkreis). Dazu der Freitext aus
  dem Tag `description`, sofern gesetzt: die einzige Kurzbeschreibung, die OSM
  selbst mitliefert, und damit auch für POIs ohne Wikipedia-Artikel ein Satz
  zum Ort. Meta-Descriptions der verlinkten Website bleiben außen vor – die
  stehen nur im HTML der Seite, das der Browser wegen CORS nicht lesen kann.
  Kopiert wird ohne Knopf je Zeile: langes Drücken oder Rechtsklick auf das
  Feld bietet „Adresse kopieren", „Website kopieren" usw. Website und Telefon
  sind antippbar. Ein Aufruf pro Sekunde,
  Ergebnis im Speicher gecacht. Eigene Orte zeigen den Block, wenn sie eine
  OSM-Herkunft haben.
- **Detail-Blätter schweben über der Karte** statt als modales Sheet: kein
  dunkler Schleier, die Karte bleibt bedienbar, ein Tipp auf die Karte schließt
  nichts. Ein neu geöffnetes Blatt – auch nach einem Klick auf einen Suchtreffer
  – ist immer groß. Bewegt der Nutzer die Karte, klappt es animiert auf seine
  Kopfzeile zusammen und bleibt klein; erst ein Tipp auf das minimierte Blatt
  oder den Pfeil klappt es wieder auf. Programmatische Kamerafahrten (Treffer,
  Standort) klappen nichts zu. Die Kopfzeile zeigt dann Name und Adresse, ein
  Pin statt einer Lupe unterscheidet sie von der Suche. Das X schließt es. Der
  Ort des offenen Blattes liegt als roter Punkt mit weißem Ring auf der Karte.
  Über dem Blatt scrollt das Mausrad das Blatt, nicht die Karte. Der Editor
  und „Meine Orte" bleiben bewusst modal.
- **Suche:** Kategorie-Chips (Apotheke, Café, Restaurant, Bäckerei,
  Supermarkt, Tankstelle) setzen ein Photon-`osm_tag`; „Im Kartenbereich
  suchen" begrenzt auf den sichtbaren Ausschnitt, also auf die Kartenmitte.
  Ranking: in der Region (25 km) zählt die Namensgüte – exakt, dann
  Wortanfang, dann Teilname –, außerhalb nur noch „exakt oder nicht"; ein
  Ortsname steht auch weit weg oben, damit eine Straße nicht die gesuchte
  Stadt verdrängt. Ein Teilname vor der Haustür schlägt also einen
  Namensgleichen am anderen Ende der Republik („hochschulsport" findet das
  Zentrum für Hochschulsport in Hannover). Dafür holt der Adapter dreimal so
  viele Kandidaten wie angezeigt, weil Photon globale Namensgleiche zuerst
  liefert. Gleicher Name an derselben Stelle (unter 150 m) erscheint nur
  einmal. Findet Photon nichts, wird
  ohne Umlaute und mit einem kürzeren Wortanfang plus Ähnlichkeitsprüfung
  nachgesucht (Tippfehler).
- **Suche:** Enthält der Text einen Ortsnamen („Apotheke Linden"), löst der
  Adapter ihn zuerst auf (Stadt, Stadtteil, Quartier, Platz) und sucht den
  Rest in dessen Umkreis – Stadt 10 km, Stadtteil 3 km, Quartier 1,5 km.
  Die Karte fährt automatisch auf die Treffer, der Kopf zeigt den Bezug.
  Sortiert wird nach Namensgleichheit (exakt zuerst), dann nach Distanz.
- **Kategoriensuche aus vorberechneten Dateien:** `tools/pois` filtert aus
  einem OSM-Extrakt je Kategorie eine Datei mit Name und Punkt
  (`apps/app/web/pois/<region>/<kategorie>.json`, Niedersachsen 2,2 MB gzip).
  Die App lädt beim ersten Antippen nur die eine Kategorie, hält sie im
  Speicher und filtert im 6-km-Umkreis bzw. im Ausschnitt – ohne Netz pro
  Suche, ohne Rate-Limit. Liegt ein Punkt außerhalb der gebauten Region, geht
  die Suche wie bisher über Overpass; neue Regionen sind ein Eintrag in
  `regions.json` plus ein Lauf des Skripts, die kleinste passende Box gewinnt.
- **Kategoriensuche über Overpass:** Umkreis 6 km oder sichtbarer Ausschnitt,
  ein Endpunkt je Versuch. Ein ausgefallener Spiegel wird eine Minute nicht
  mehr gefragt, der zuletzt erfolgreiche kommt zuerst – vorher galt eine
  einzige Störung fünf Minuten lang für alle Endpunkte. Das Zeitlimit von 20 s
  liegt über dem serverseitigen von 15 s, sonst gilt ein langsamer, aber
  gesunder Spiegel als tot. Scheitert alles, sucht Photon weiter, jetzt mit dem
  `osm_tag` der erkannten Kategorie statt nur nach Namen.
- **Suche: Synonyme.** `searchSynonyms` in `packages/core` listet Wörter, die
  dasselbe meinen (heute Hochschulsport, Unisport, Universitätssport). Der
  Adapter fragt je Fassung einmal an (höchstens vier, parallel) und rankt alle
  Treffer gemeinsam gegen alle Fassungen – „hochschulsport göttingen" findet so
  das „Uni-Sportzentrum" in Göttingen, das bei Photon unter diesem Namen gar
  nicht auftaucht. Ersetzt wird nur ein ganzes Wort; ohne Treffer in der
  Tabelle bleibt es bei einer Anfrage.
- **Im Kartenbereich suchen:** Ein Chip unter dem Suchfeld setzt den
  sichtbaren Ausschnitt als harte Grenze (kein Ortsname, keine Kamera­fahrt,
  eigene Orte außerhalb fallen weg). Nochmal tippen hebt die Grenze auf.
- **Treffer-Pins sind violett**, damit sie nicht mit dem blauen Standortpunkt
  verwechselt werden; der ausgewählte ist dunkel. Ein Klick auf einen Pin
  markiert den Listeneintrag und öffnet Details samt Mangrove-Bewertungen.
  Die Liste bleibt stehen; Tippen auf eine Zeile zentriert die Karte und
  öffnet dieselben Details. Das Merken ist der Lesezeichen-Knopf.

## Datenquellen und Lizenzen

| Quelle | Verwendung | Lizenz |
|---|---|---|
| OpenFreeMap / OpenMapTiles / OpenStreetMap | Karte und POIs | ODbL |
| Photon | Adress- und POI-Suche | OSM-Daten, ODbL |
| Overpass API | Kategoriensuche im Umkreis | OSM-Daten, ODbL |
| Mangrove Reviews | Bewertungen lesen | CC BY 4.0, je Eintrag auch CC BY-SA |

Attribution wird aus dem Provider-Profil bzw. je Bewertung angezeigt.

## Prüfen

```bash
cd packages/core && dart test
cd apps/app && dart analyze && flutter test
```

`?demo=1` legt beim Start einen Beispielort an, damit sich die eigene Ebene
ohne Klick prüfen lässt. `?demo=1` bei leerer Datenbank, sonst passiert nichts.
`?at=52.37,9.73` setzt den Kartenausschnitt, `?q=Apotheke%20Linden` startet
eine Suche. `?places=1` öffnet „Meine Orte" direkt – praktisch zum Prüfen der
Ordner.
