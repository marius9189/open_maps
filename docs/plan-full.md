# Open-Source-Karten-App (Arbeitstitel) – Projektplan

Stand: 2026-11-25 · Status: Planung abgeschlossen, Vorstufe P0–P4 umgesetzt (Stand 2026-11-27) · Startstadt: Hannover

## 1. Ziel

Eine plattformübergreifende, quelloffene Alternative zu Google Maps als **Community-Projekt** – nicht gewinnorientiert, ohne Vermarktung, ohne Tracking.

1. **Kartenstreaming** wie Google Maps, Offline-Download optional (nicht Voraussetzung).
2. **Bewertungen** für Shops und Locations – der eigentliche Differenzierer, inklusive einfacher Erfassung direkt in der App.
3. **Routing und Turn-by-Turn-Navigation** ab v1.

Plattformen: Android, iOS, Web/PWA, Windows, macOS, Linux.
Start: Hannover, danach DACH.

Nicht-Ziele v1: Live-Traffic aus eigener Erhebung, Offline-Routing, Offline-Regionspakete, Street-View-Rundgang, CarPlay/Android Auto, Kommerzialisierung.

## 2. Recherche-Ergebnis (Kurzfassung)

### Existierende Apps

| Projekt | Plattformen | Offline | Streaming | Reviews | Bewertung |
|---|---|---|---|---|---|
| CoMaps (Fork Organic Maps, seit 05/2025) | Android, iOS, macOS, Linux | ja, Regionspakete | nein | Mangrove lesend (seit 2026.10.04), Schreiben via MapComplete-Link | produktiv, beste Referenz |
| Organic Maps | Android, iOS | ja | nein | nein | produktiv |
| OsmAnd | Android, iOS | ja | nein | OpenPlaceReviews 2023 eingestellt | mächtig, komplex |
| MapLibre + Eigenbau | alle | ja (PMTiles) | ja (Range-Requests) | selbst | SDK, kein Produkt |

Fazit: Streaming + eigene Review-Erfassung existiert nirgends als fertiges Open-Source-Produkt. CoMaps ist die Referenz für Offline-UX und Review-Anzeige, aber C++/Qt, ohne Streaming und ohne Schreib-UI.

### Bewertungsquellen

| Quelle | Inhalt | Lizenz/Zugang | Größe | Nutzbar |
|---|---|---|---|---|
| **Mangrove Reviews** (Open Reviews Association, Zug) | Reviews, Fotos, signierte Identitäten | je Eintrag CC BY 4.0, CC BY-SA 4.0 oder 3.0; eigene Reviews CC BY-SA 4.0, offene REST-API, föderierbar | Messung 2026-11-25: Berlin 292, München 182, Hannover 93 | ja, sofort |
| lib.reviews | Reviews zu allem mit URL, OSM-Label-Sync | Reviews CC BY-SA 4.0, Metadaten CC0, täglicher Dump, API | Dump 5 MB (11/2026), wenig aktiv | ergänzend, SA-Lizenz beachten |
| Google Takeout → Mangrove | eigene Google-Reviews | Nutzer-Einwilligung | pro Nutzer | ja, M4 |
| Foursquare OS Places | 100 Mio. POIs | Apache 2.0 | riesig | POIs, keine Ratings |
| Overture Places | ~90 Mio. POIs + Konfidenz | CDLA-Permissive 2.0 | riesig | POIs, keine Ratings |
| OpenStreetMap | POIs, Öffnungszeiten, Attribute | ODbL | riesig | Details, keine Ratings |
| Yelp Places API | Sterne, 3 Excerpts | kommerziell: 24 h Cache, Branding, nicht mischbar | mittel | eingeschränkt |
| TripAdvisor Content API | Ratings, Reviews | Partnervertrag | groß | nur mit Deal |
| Google Places | Ratings, Reviews | bezahlt, nur auf Google-Karte erlaubt | riesig | nein |
| Wikipedia/Wikivoyage | Beschreibungen | CC BY-SA | groß | ergänzend |

**Kernbefund:** Es gibt keine offene Bewertungsdatenbank in Google-Größenordnung. Mangrove ist die einzige mit POI-Bezug (Geo-URI), offener API und aktivem App-Ökosystem; lib.reviews ist die zweite offene Quelle, aber klein, URL-basiert und CC BY-SA. Scraping von Google/Yelp/TripAdvisor ist ausgeschlossen (ToS, EU-Datenbankrecht).

## 3. Entscheidungen

| Thema | Entscheidung |
|---|---|
| Weg | Neuer Client auf MapLibre-Basis, kein Fork von CoMaps |
| MVP-Umfang | Karte, Suche, POIs, Reviews, Offline + Routing/Turn-by-Turn |
| Startregion | Hannover, danach DACH |
| Charakter | Community-Projekt, nicht gewinnorientiert; geringe Beiträge zur Kostendeckung vorbehalten |
| Reviews | Mangrove lesen **und schreiben in der App**; Attribution sichtbar |
| Eigene Reviews | im offenen Mangrove-Standard (MaReSt), kein proprietärer Lock-in |
| Takeout-Import | M4, nicht v1 |
| Verkehr | öffentliche Quellen (Autobahn GmbH, DATEX II); eigene Probes später |
| Sync | WebDAV auf dem Server der Nutzenden, clientseitig verschlüsselt |
| Datenbank-Lizenz | kanonischer POI-Bestand unter ODbL, Beiträge CC0, Reviews CC BY-SA 4.0 |
| Offline | Kartenstreaming zuerst; Regionspakete erst nach v1 |
| Sprachen | Deutsch und Englisch ab v1, weitere über Übersetzungsdateien |
| Fehlerberichte | opt-in, selbst gehostet, als „Hilf mit, die App zu verbessern" |
| Marke | eine Marke, aber Name/Farben als Konfiguration austauschbar |

## 4. Architektur

| Schicht | Wahl | Anmerkung |
|---|---|---|
| Client | Flutter + `maplibre` (FFI-Paket, 6 Plattformen) | MapLibre Native (mobil), GL JS (Web/Desktop) |
| Kartenkacheln | Start: OpenFreeMap public; Ziel: VersaTiles self-hosted, PMTiles-Export für Offline | Streaming per HTTP-Range-Request |
| Offline | Stream-Cache; Regionspakete (`pmtiles extract`) erst nach v1 | Streaming zuerst, Download optional |
| Suche | Photon + Meilisearch über Overture ∪ OSM | POI-Suche, Autocomplete |
| Routing | Valhalla, DACH-Extrakt (~5 GB PBF), Docker | Traffic-Overlay via `traffic.tar` |
| Navigation | Ferrostar (Rust, BSD) | Android, iOS, Web |
| Reviews | Mangrove-API + Aggregator-Cache, eigener Node geplant | Schreiben in der App, signierte JWTs auf dem Gerät |
| Fotos | Panoramax / eigener Objektspeicher | CC-Lizenzhinweis beim Upload |

### Kartenkacheln: öffentliche Server vs. eigener Betrieb

| Anbieter | Zugang | Grenzen | Rolle |
|---|---|---|---|
| **OpenFreeMap** | öffentlich, kein Key, MIT, Self-Hosting + wöchentliche Planet-Downloads (PMTiles/MBTiles) | kein SLA, darf jederzeit eingestellt werden; Offline-Download max. 3.000 Tiles/50 MB, ≤ 4 parallele Requests, eigener User-Agent | Streaming für M0/M1 |
| **VersaTiles** | öffentlich, kein Key, Unlicense | kein SLA, Breaking Changes ohne Vorankündigung, Spendenerwartung bei Last; dafür auch Satellit, Hillshade, 3D-Terrain | Prototyp, später Satellit/Terrain |
| **Protomaps** | eigenes PMTiles | selbst hosten; Tile-Server kostenlos bis 1 Mio. Anfragen/Monat (non-commercial) | Zielarchitektur |
| OpenStreetMap-Standardkacheln | `tile.openstreetmap.org` | Tile Usage Policy verbietet App-Nutzung | nein |
| MapTiler / Stadia | Key, Freitier | Limits, Bindung an Anbieter | nur Notfall |

Empfehlung: M0/M1 gegen OpenFreeMap entwickeln (kostenlos, sofort, keine Registrierung, stabile Style-URLs, PMTiles-Downloads, ausdrückliche Offline-Erlaubnis). Vor der öffentlichen Beta auf eigenes PMTiles wechseln, weil (a) die Offline-Pakete größer sind als 50 MB, (b) kein SLA besteht und (c) eigene POI-Layer und Versionierung nötig sind. Eigenes Hosting kostet im R2-Bereich wenige Euro pro Monat.

**Entscheidung Zielbetrieb: VersaTiles, selbst gehostet.** Langfristig ist es die bessere Basis, weil Vektor, Satellit/Orthofotos (1,7 TB), Höhendaten (407 GB), Bathymetrie und Landcover aus einem Ökosystem und einem Containerformat kommen. Dazu: Shortbread statt OpenMapTiles (lizenzisch sauber), ein Binary mit Range-Requests, Bbox-Extrakte für Regionen. OpenFreeMap taugt nur für Vektor und nur als fremde Instanz. Code steht unter Unlicense (Public Domain), vollständig selbst hostbar: `versatiles serve` als Rust-Binary, Docker-Setup, Node-Implementierung; Datenlizenzen je Quelle (OSM ODbL, Orthofotos CC BY 4.0, Mapterhorn CC BY 4.0).

**Risiken und Gegenmittel:**

- Satellit ist Alpha, Höhendaten Beta → Raster-Layer optional halten, Vektor-Basemap bleibt Pflichtpfad.
- Ein Maintainer, unterfinanziert → selbst hosten, nicht auf `tiles.versatiles.org` bauen.
- `.versatiles` ist weniger verbreitet als PMTiles → für Offline-Pakete und die mobile Auslieferung nach PMTiles konvertieren, damit die App nicht am Format hängt.

**Prototyp ohne Self-Hosting** (getestet 2026-11-25, Hannover z14): `https://tiles.versatiles.org/tiles/osm-vector/{z}/{x}/{y}` (200, MVT), `satellite-raster` (200, WebP), `elevation-raster` (z0–12), dazu `hillshade-vector`, `landcover-vector`, `bathymetry-vector`. TileJSON unter `.../tiles/<id>/tiles.json`, CORS `*`, Cache 6 h. Kurzfristig nutzbar, aber Demo-Bedingungen: Rate-Limit pro IP, keine SLA, Änderungen ohne Vorankündigung.

**Wer hostet was:** Kacheln, Suche, Routing und die Referenz-Instanz betreibt das Projekt – nicht die Nutzenden. Self-Hosting ist eine Option für Power-User und andere Communities, keine Voraussetzung. Nutzende hosten höchstens ihren Sync-Speicher (WebDAV), und auch das ist optional.

**Entwicklung bleibt auf OpenFreeMap**, weil es ohne Setup, ohne Schlüssel und mit stabilen Style-URLs startet. Der Wechsel zu VersaTiles ist ein Profilwechsel plus Shortbread-Style.

### Austauschbare Kartenquelle

Die Kartenquelle ist eine Konfiguration, kein Code. Bausteine:

1. **Provider-Profil** (JSON): `id`, `tiles`/`pmtiles`-URL, `schema` (`openmaptiles` | `shortbread` | `protomaps`), `minzoom`/`maxzoom`, `attribution`, `capabilities` (offline, satellit, terrain, auth-Header).
2. **Ein Style je Schema, nicht je Anbieter.** OpenFreeMap nutzt OpenMapTiles, VersaTiles Shortbread, Protomaps sein eigenes Schema. Die Layer-Definitionen unterscheiden sich, die URL nicht. Styles liegen unter `assets/styles/<schema>/<thema>.json` mit Platzhaltern für URL und Attribution.
3. **Eigene Overlays mit stabilen Layernamen**: POIs, Cluster, Route, Verkehr liegen als eigene Sources über der Basemap. Ein Providerwechsel darf sie nicht berühren.
4. **Capability-Gating in der UI**: Offline-Pakete, Satellit, Terrain und 3D werden nur angeboten, wenn das Profil sie kann.
5. **Fallback-Kette**: primär → sekundär → lokaler Cache. Schlägt der Primärprovider fehl, lädt die App das Sekundärprofil, ohne den Nutzer zu blockieren.
6. **Remote-Config**: Standardprofil kommt vom eigenen Endpunkt, nicht aus dem App-Build. Damit lässt sich ein Anbieterwechsel ohne Store-Update vollziehen – wichtig, weil öffentliche Instanzen jederzeit abgeschaltet werden können.
7. **Attribution kommt aus dem Profil** und wird automatisch gerendert. Nutzerdefinierte Profile dürfen sie nicht entfernen.
8. **Eigene Glyphs und Sprites bündeln**, nicht vom Anbieter laden – sonst bricht der Style bei einem Wechsel.

Nicht bauen: fünf Provider-Adapter. M0 unterstützt zwei Profile (OpenFreeMap, eigener PMTiles-Server); die Architektur ist offen für mehr. Jedes weitere Schema kostet einen Tag Style-Arbeit.

### Satellit, Orthofotos, Gelände

OpenFreeMap selbst liefert **nur Vektor** – kein Satellit, kein Raster, kein Terrain. Ergänzen lässt es sich trotzdem, weil ein MapLibre-Style mehrere Sources mischen kann: Vektor-Basemap + Raster-Overlay + DEM. Das ist keine Provider-Frage, sondern eine Style-Frage.

| Quelle | Inhalt | Lizenz | Nutzung |
|---|---|---|---|
| VersaTiles `satellite-raster` | Sentinel-2 global bis ca. z12; darüber Orthofotos europäischer Vermessungen | CC BY 4.0 / Quellenliste | Übersicht, später |
| LGLN DOP20 Niedersachsen | TrueDOP, 20 cm, 2 × 2 km Kacheln, COG + STAC + WMS | CC BY 4.0 | Hannover im Detail |
| VersaTiles Elevation (Mapterhorn) | globales DEM, Terrarium, z0–12 | CC BY 4.0 | Hillshade, 3D |
| BKG DOP20 | bundesweites Mosaik | kostenpflichtig (WMS ab 125 €), Lizenzvertrag | nein |
| BKG Sentinel-2 | 10 m, bundesweit | kostenfrei | Notfall |

Regeln:

- **Labels über dem Raster**: eigener Label-Style aus der Vektorquelle, sonst verschwinden Straßennamen unter dem Bild.
- **Attribution pro Quelle**, automatisch aus dem Profil.
- **Kein Satellit als Standard** – Raster kostet das 10- bis 20-Fache an Volumen. Offline-Pakete für Raster separat und optional.
- **Profil erweitern** um `overlays[]` (Raster, DEM) und eine `labels`-Quelle; der Basemap-Provider bleibt austauschbar.

Für Hannover reicht damit eine rein offene Kette: OSM-Vektor von OpenFreeMap, DOP20 vom LGLN, Hillshade aus Mapterhorn.

### Bewusst nicht in v1

- Offline-Routing (Valhalla hat kein mobiles SDK; später GraphHopper/BRouter)
- Offline-Regionspakete (Streaming hat Vorrang; Download folgt nach v1)
- CarPlay und Android Auto (Backlog, eigene Freigabeprozesse)
- Eigene Traffic-Erhebung (erst ab Nutzerdichte sinnvoll)
- ÖPNV (GTFS pro Region wäre eigener Strang)

### Suche

Vier Ebenen, klar getrennt:

| Ebene | Aufgabe | Technik |
|---|---|---|
| Kanonischer POI-Bestand | ein Datensatz pro Ort, quellenübergreifend | Postgres + PostGIS |
| Suchindex | Tippfehler, Kategorien, Facetten, Geo-Ranking | Meilisearch |
| Geocoding | Adressen, Straßen, Stadtteile | Photon (DACH) |
| Offline | Suche ohne Netz | SQLite FTS5 + R*Tree im Regionspaket |

Meilisearch ist nur Index, nie Quelle der Wahrheit.

**Zusammenführung OSM + Overture:** normalisieren (Name, `name:de`/`name:en`, Kategorie, Brand, Adresse, Punkt, Öffnungszeiten, Website, Telefon) → Blocking per Geohash → Matching über Namensähnlichkeit, Distanz < 50 m, Website/Telefon → kanonische Entität mit `sources[]`. Nicht-Treffer in eine Prüftabelle. Kategorie-Taxonomie einmal definieren (OSM-Tags → Overture → ~120 eigene Kategorien).

**Warum das Review-relevant ist:** Mangrove verknüpft Bewertungen über Geo-URIs mit Name und Radius (`geo:52.37,9.73;u=25;q=Bäckerei`). Dubletten bedeuten geteilte Bewertungssammlungen.

**Ranking:** Namensmatch inkl. Tippfehler + Kategorie + Nähe + kleine Vertrauenskomponente. Kein Tracking, keine Personalisierung, keine bezahlten Treffer. Filter: Kategorie, „jetzt offen", Distanz, „hat Bewertungen".

**Abnahme M1:** „baeckerei" findet Bäckereien; „Bäckerei Meier Linden" findet den Ort; Kategorie + „jetzt offen" + 500 m plausibel; dieselbe Suche offline; < 50 ms lokal, < 200 ms serverseitig.

### POIs anlegen (M2)

Nutzer müssen Orte ergänzen können, sonst ist die App in Neubaugebieten und bei Läden, die OSM noch nicht kennt, blind.

**Wohin die Daten gehen:** in unseren kanonischen Bestand, nicht direkt in OSM. Jeder POI hat `sources[]`; ein selbst angelegter trägt `source: app`, `created_by` (DID/Key), `created_at`, `confirmed_by[]`. Damit ist er sofort sichtbar, bewertbar und durchsuchbar.

**Ablauf:**

1. „Ort hinzufügen" an der Kartenmitte oder am aktuellen Standort.
2. **Dublettenprüfung zuerst:** Umkreis 50 m, Kandidaten mit Name und Kategorie anzeigen, „Das ist er" statt „neu anlegen".
3. Pflichtfelder: Name, Kategorie, Position. Optional: Adresse, Website, Telefon, Öffnungszeiten, Foto.
4. Speichern, offline in die Queue, sonst sofort.
5. Status „unbestätigt", bis eine zweite Person bestätigt oder 24 h ohne Meldung vergehen.

**Missbrauch:** Rate Limit pro Identität, Distanzprüfung (POI muss in der Nähe des Aufenthaltsorts liegen), Meldung und Sperre, keine Massenanlage. Angelegte Orte mit fremden Bewertungen kann der Autor nicht löschen – nur melden.

**Brücke zu OSM:** „An OSM spenden" erzeugt einen **OSM-Note** mit Tags, Position und Hinweis auf die Quelle (kein Account nötig, keine Edit-Wars). Direkte OSM-Edits per OAuth erst später und nur für verifizierte Aliasse.

**Lizenz:** POI-Beiträge werden beim Anlegen unter **CC0** gestellt. Das ist ODbL-kompatibel und damit unproblematisch – aber es macht die Datenbank nicht lizenzfrei: Der abgeleitete Bestand als Ganzes bleibt ODbL, weil OSM-Daten enthalten sind. CC0 betrifft nur den einzelnen Beitrag und erlaubt die spätere Überführung nach OSM.

Im Formular steht deshalb eine ehrliche Wahl, kein verstecktes Häkchen:

- „**Veröffentlichen** – dieser Ort wird Teil der offenen Datenbank (CC0), andere und OSM können ihn nutzen."
- „**Nur für mich speichern** – bleibt privat, synchronisiert nur über mein Gerät, keine Veröffentlichung."

Reviews bleiben davon getrennt (Mangrove, CC BY-SA 4.0).

**Darstellung:** eigene POIs als Overlay mit Herkunftskennzeichnung; sobald OSM den Ort ebenfalls führt, greift das Matching und die Quelle wird ergänzt, nicht dupliziert.

### Änderungen melden (M2)

Korrekturen sind kein Schreiben in den POI, sondern ein **append-only Änderungsvorschlag**. Tabelle `place_edits` mit Feld-Patch, Autor, Zeit, Beleg, Status; `places` ist die materialisierte Sicht. Damit ist jede Änderung nachvollziehbar und rückholbar.

**Risikostufen statt einer Regel für alles:**

| Änderung | Anwendung |
|---|---|
| Öffnungszeiten, Telefon, Website | sofort übernehmen, als „unbestätigt" markiert |
| Name, Kategorie, Adresse | 1 Bestätigung oder 24 h |
| geschlossen, umgezogen, existiert nicht mehr, Dublette | 2 Bestätigungen oder Moderation; solange offen, Banner am POI |

**Belege:** Foto (Aufnahmezeit und aktueller Standort beim Melden) oder „vor Ort bestätigen" per GPS < 100 m. Bestätigungen werden nach Identitätsgewicht gezählt, eine Stimme pro Identität und Feld – kein Hochvoten per Neuanlage.

**UI:** POI-Detail → „Etwas stimmt nicht?" → Auswahl (geschlossen / umgezogen / Öffnungszeiten / Name / Adresse / Dublette) → optional Foto → fertig. Kein Pflicht-Freitext, zwei bis drei Schritte.

**OSM-Brücke:** Bei OSM-bekannten POIs erzeugt die Korrektur zusätzlich einen Note mit dem Diff. Damit profitiert OSM, ohne dass wir direkt editieren.

**Trennung:** Bewertungen sind Meinungen, Korrekturen sind Fakten. Eine 1-Sterne-Bewertung ändert nie die Daten.

### Lokale Korrekturen vs. OSM-Updates

OSM wird wöchentlich neu importiert. Ohne eigene Overrides verschwinden vor Ort geprüfte Angaben beim nächsten Lauf.

- **Feldgenaue Overrides** in `place_field_overrides`: Feld, Wert, Autor, Bestätigungsstand, `valid_until`, Herkunft `app`.
- **Vorrangregel:** Override gilt, bis er abläuft (Standard 12 Monate), durch zwei Bestätigungen widerrufen wird oder OSM denselben Wert liefert – dann wird er aufgeräumt.
- **Konfliktfall:** Ändert OSM ein Feld, das einen aktiven Override hat, bleibt der Override und der Konflikt landet in der Prüfqueue mit Banner.
- **Tombstones** für Schließungen und Löschungen, damit der nächste Import keinen erledigten POI wiederbelebt.
- Alles im Provenance-Modell sichtbar: „Öffnungszeiten: vor Ort bestätigt am …, Quelle OSM vom …".

### Merges und Bewertungen

- Beim Zusammenführen von Dubletten bleibt eine kanonische ID, alle anderen bekommen **301**.
- **Bewertungen wandern mit:** Mangrove-`equivalence`-Claim zwischen den Geo-URIs, danach Aggregat neu berechnen. Nur bei ausreichender Credibility, sonst Moderation.
- **Im Zweifel nicht mergen.** Zwei Dubletten sind ein Schönheitsfehler, eine falsche Zusammenführung ist ein Datenverlust.
- Merge-Log mit Rückgängig-Funktion; private Notizen und Fotos der Nutzenden werden mitgezogen.

### Stabile URLs pro Ort

Ja, umsetzbar – die URL ist der leichte Teil, die Identität ist die Arbeit.

- **ID statt Name/Koordinate:** `/place/<id>` mit optionalem Slug (`/place/01J…-baeckerei-meier`). Der Slug ist Kosmetik, die ID ist maßgeblich. Namen ändern sich, Koordinaten verschieben sich, IDs nicht.
- **ID-Herkunft:** Overture **GERS** als globaler Anker (stabil über Releases und Quellen hinweg) plus eigene ULID; OSM-IDs bleiben Quellen-Referenz in `sources[]`.
- **Merge und Schließung:** Dubletten werden zusammengeführt, alte IDs per **301** auf die kanonische ID umgeleitet. Geschlossene Orte behalten ihre Seite mit Status statt 404. IDs werden nie wiederverwendet.
- **Beliebige Punkte:** zusätzlich `/at/<lat>,<lon>` als Koordinaten-URL, kompatibel zur Mangrove-Geo-URI – für „hier bin ich" ohne POI.
- **Seite:** serverseitig gerendert und gecacht, mit Name, Kategorie, Adresse, Karte, Bewertungen, Quellenangabe und „In App öffnen" (Universal Link). `schema.org/Place` für Suchmaschinen.
- **Skalierung:** keine 90 Mio. Seiten vorab generieren; on-demand rendern und cachen. Sitemaps nur für Orte mit Inhalt oder Bewertungen, pro Region.
- **Getrennt halten:** private Orte haben keine öffentliche URL; geteilte Sammlungen laufen über `share.<domain>`.

**Warum nicht Koordinaten als ID** (`/place/<lat>,<lon>#<id>`):

- Das **Fragment wird nie an den Server gesendet**. Routing, Canonical, 301 nach Merge und serverseitiges Rendern müssten auf die Koordinate zurückfallen; die POI-ID wäre nur Dekoration. Auch Link-Vorschauen und Crawler sehen sie nicht.
- Koordinaten sind Ort, nicht Identität: Laden in einem Gebäude, mehrere Eingänge, 20-m-Korrekturen, Rundungsvarianten (`52.3721` vs `52.37210`) und Umzüge erzeugen wechselnde oder kollidierende URLs.
- Eine neue Nutzung im selben Gebäude erbt die alte URL samt Historie und Bewertungen.

**Kompromiss statt Fragment:**

- `/place/<lat>,<lon>` ist eine **Alias-URL**, die serverseitig auf die nächste kanonische Entität auflöst – bei mehreren Kandidaten mit Auswahlliste.
- `/at/<lat>,<lon>` bleibt der reine Ortslink ohne Entität.
- Fällt eine Entität weg, zeigt die Seite weiterhin die Umgebung mit Hinweis („existiert nicht mehr") – die Koordinate steht dafür in der ID-Tabelle, nicht in der URL.
- Wer Lesbarkeit will, bekommt sie über den Slug, nicht über Koordinaten.


### Routing-Profile (M2)

Ein Valhalla-Graph, drei Kostenmodelle zur Laufzeit – kein zusätzlicher Build pro Modus.

| Modus | Wichtige Regeln | UX |
|---|---|---|
| **Auto** | Abbiegeverbote, Einbahnstraßen, Autobahn/Bundesstraße, Lane Guidance, Fähren | Spurhinweise, Ansage „rechts abbiegen" |
| **Rad** | Radwege und Radfahrstreifen bevorzugen, Nebenstraßen, Steigung, Treppen und Fußwege mit Fahrverbot ausschließen | Ansage „Radweg", Abbiegehinweise früher |
| **Fuß** | Fußwege, Treppen, Querungen, Durchgangsverbote; Autobahn ausgeschlossen | kürzere Distanzen, Ansage „Treppe", „Zebrastreifen" |

- **Ferrostar** bringt einen Valhalla-Adapter mit; Routing-Antwort wird in sein Modell übersetzt. Moduswechsel in der Route-Ansicht, ohne neue Route zu berechnen (Valhalla neu abfragen, ~100 ms).
- **Umstiegspunkte**: Auto → Parken → Fuß als spätere Option (Park & Ride), nicht in M2.
- **Testrouten Hannover**: Mitte → Maschsee (Fuß), Leine-Radweg (Rad), A2/A7 (Auto). Jede Route wird gegen bekannte gute Strecken geprüft.
- **Aufwand**: Grundintegration in M2, Feintuning der Profile je ~1 Woche.

### Navigation im Betrieb (M2)

Die Routenberechnung ist der kleinere Teil; der Betrieb entscheidet, ob die Navigation brauchbar ist.

| Thema | Anforderung |
|---|---|
| Android | Foreground Service mit Notification, Wake-Lock, Hinweis auf Akku-Optimierung |
| iOS | Background Location, Begründung für „Immer", Audio-Session, Umgang mit Unterbrechungen |
| Sprache | Plattform-TTS, Sprachpakete, Ansagen-Queue, Audio-Fokus, Telefonanruf pausiert Ansagen |
| Rerouting | Schwelle gegen GPS-Rauschen, Neuberechnung ohne Flackern, Off-Route- und Ankunftserkennung |
| Bildschirm aus | Ansagen laufen weiter, Karte wird beim Aufwecken sofort korrekt gezeichnet |
| Tests | Fußweg-Test, simulierte Fahrt, Tunnel/Abbruch, Akku-Budget pro Stunde |


### ÖPNV (M4)

Zwei Wege, beide offen – und für den Prototyp braucht es keinen eigenen Server.

| Weg | Was | Aufwand |
|---|---|---|
| **Transitous** (`api.transitous.org/api/`) | MOTIS-2-API, öffentlich, kein Key, CORS `*`, europaweit inkl. DELFI-Daten, Echtzeit | 1 Woche Integration |
| **MOTIS selbst hosten** | gleiche API, DELFI-GTFS + GTFS-RT aus eigener Hand | 2–4 Wochen + Betrieb |

Daten für den Eigenbetrieb: **GTFS.DE** (bundesweit, ~270 MB gezippt, 21.000 Linien, CC BY 4.0, täglich) oder **DELFI** direkt (Registrierung, CC BY). Realtime über DELFI/Mobilithek (CC BY-SA 4.0).

Architektur: Valhalla bleibt für Auto/Rad/Fuß und Turn-by-Turn, MOTIS übernimmt ÖPNV-Verbindungen inklusive Fußwegen zu Haltestellen. Die Fußwege aus der Verbindung werden angezeigt, nicht navigiert.

Bedingungen bei Transitous: nicht-kommerziell, User-Agent mit Kontakt, Attribution, mehr als ~720 `/plan`-Anfragen pro 24 h vorher absprechen. Für ein Community-Projekt passend, für die Beta aber besser selbst hosten – dann entfällt die Abhängigkeit, und die Echtzeitdaten kommen direkt.

### Herkunft und Quellenangaben

Jede Information trägt ihre Herkunft mit, unabhängig davon, ob eine Lizenz es verlangt.

- **Datenmodell:** `ProvenanceRef` pro Datensatz und, wo sinnvoll, pro Feld: `source_id`, `record_id`, `url`, `retrieved_at`, `license`. Ableitungen werden als solche markiert („zusammengeführt aus OSM und Overture"), nicht als eigene Quelle ausgegeben.
- **Registry:** eine `sources.json` mit Name, URL, Lizenz, Lizenz-URL, Pflicht-Attributionstext, Share-Alike-Flag. UI-Texte werden daraus generiert, nie im Code verstreut.
- **UI:** eine dezente Quellen-Zeile pro Datenblock im POI-Detail (Öffnungszeiten, Bewertungen, Fotos, Verkehr), ein „Woher kommen diese Daten?"-Sheet und eine zentrale Seite „Datenquellen & Lizenzen". Karten-Attribution bleibt zusätzlich sichtbar.
- **CI-Prüfung:** Build schlägt fehl, wenn eine Quelle ohne Lizenz und Attributionstext registriert ist.
- **Reihenfolge:** Erfassung ab M1 (kostet fast nichts, Nachrüsten ist teuer), Anzeige ab M2, Vollständigkeit in M3.

### Lizenzen

- App und Services: AGPL-3.0 (Copyleft passt zum Community-Anspruch und verhindert Closed-Forks im Netzbetrieb).
- Doku, Style, Brand-Assets: CC BY-SA 4.0.
- Keine Analytics, kein Crash-Reporting ohne Opt-in, keine Werbe-SDKs.

## 5. Repo-Struktur

Zielbild. Gebaut sind bisher `apps/app`, `packages/core` und `tools`; die
`services/*` und `infra` folgen mit Plan 1.

```
apps/app                  Flutter-Client (Android, iOS, Web, Desktop)
packages/core             Modelle, API-Clients, Offline-Region-Logik, Brand, Review-Signierung
services/tiles            Planetiler-Config, PMTiles-Build, Upload
services/routing          Valhalla-Docker, DACH-Build, Traffic-Import
services/search           Overture+OSM-Importer, Meilisearch
services/reviews          Mangrove-Aggregator, Moderation, Cache
infra                     R2, Hetzner, CI/CD
docs                      Architektur, Lizenzen, Betrieb, Moderation
```

## 6. Datenpipeline

1. OSM-Extrakt (Geofabrik: Deutschland, Österreich, Schweiz) einlesen.
2. Planetiler → Basemap-PMTiles (Straßen, Gebäude, Landnutzung, Labels), Style nach OSM-Liberty-Vorbild.
3. `pmtiles extract` für Regionspakete (Bundesland, Stadt, Stadtbezirk).
4. Overture-Places + OSM-POIs zusammenführen, OSM-ID als bevorzugter Schlüssel, Overture als Coverage-Fallback. Getrennte Collections, damit ODbL nicht auf Overture-Daten „ansteckt".
5. Meilisearch-Index (Name, Kategorie, Adresse, Koordinaten).
6. Valhalla-Tiles aus OSM, Traffic-Overlay separat.
7. Upload nach R2, versioniertes Manifest für Client-Updates.

## 7. Bewertungen

### Modell

- Review = signiertes JWT nach Mangrove-Standard (MaReSt), Subjekt = Geo-URI oder OSM-Objekt.
- Identität = Mangrove-Keypair (ES256/P-256) im Secure Storage des Geräts. Kein eigenes Konto nötig; optionale Bindung an eine DID (z. B. Bluesky) später.
- Aggregat (Mittelwert, Anzahl, Verteilung) serverseitig gecacht, Rohdaten von Mangrove.
- Attribution: „Bewertungen von Mangrove Reviews, CC BY-SA 4.0" mit Link, pro Review Quelle und Lizenz.

### Identität ohne Konto

| Problem | Lösung | Zeitpunkt |
|---|---|---|
| Gerätewechsel | Identität exportieren: `.mangrove-id` (PKCS#8, AES-GCM, Argon2id-Passphrase) + QR-Direktübertragung. Prompt bei der ersten Bewertung, nicht versteckt | M1 |
| Mehrere Geräte | DID-Bindung (`did:plc` via Bluesky): neues Gerät erzeugt eigenen Schlüssel, bindet ihn an dieselbe DID; Alt-Reviews bleiben zugeordnet und editierbar | M4 |
| ID export/import (Datei) | `.mangrove-id`: JSON mit PKCS#8-Schlüssel, `kid`, `created_at`; AES-GCM, Argon2id-Passphrase. Import über Dateiauswahl oder QR, validiert `kid`, **unbegrenzt oft** erlaubt | M1 |
| Neue ID erzeugen | Rotation höchstens 1× pro 30 Tage (lokal durchgesetzt), davor automatisches Backup der alten ID; Zurückschalten per Import jederzeit | M1 |
| Ohne DID | zwei Geräte = zwei Identitäten. Bewusster Preis der Kontofreiheit | – |

Die 30-Tage-Sperre ist eine UX-Bremse, keine Sicherheitsgrenze: Neuinstallation oder direktes Einreichen bei Mangrove umgeht sie. Der wirksame Schutz bleibt Credibility-Gewichtung plus Rate Limits am Proxy. Deshalb keine harte Blockade, sondern: Rotation selten, Backup erzwungen, neue Schlüssel in der Anzeige als neu markiert. Ein hartes Limit würde eine Schlüsselregistrierung bei uns voraussetzen und damit ein geschlossenes Ökosystem schaffen – das widerspricht dem offenen Standard.

### Backup und Datenportabilität

- **Ein Archiv** `backup-<datum>.mangrove` (ZIP), verschlüsselt mit AES-256-GCM, Schlüsselableitung Argon2id aus einer Passphrase.
- **Inhalt:** `identity.json` (PKCS#8), `reviews.json` (vollständige JWTs), `places.json`, `lists.json`, `settings.json`, `manifest.json` (Version, Datum, SHA-256 je Datei), optional `media/`.
- **Warum das ein echtes Backup ist:** Mangrove-JWTs sind selbsttragend und offline verifizierbar. Auch wenn ein Server verschwindet, bleiben die eigenen Reviews prüfbar und wieder einreichbar.
- **Restore:** entschlüsseln → Schlüssel importieren → Reviews per Signatur deduplizieren → Orte/Settings mergen (neuester Zeitstempel gewinnt).
- **Automatik:** lokale Rolling-Backups (3 Generationen), Erinnerung nach 5 Reviews bzw. 30 Tagen.
- **Kein Cloud-Zwang:** optionaler Upload zu einem selbst gewählten WebDAV/Nextcloud-Ziel, keine Hersteller-Cloud.
- **Portabilität:** zusätzlich Klartext-Export als JSON, CSV und GPX (DSGVO Art. 20).
- **Fotos:** Originale lokal bzw. im eigenen Speicher; in Reviews referenzierte URLs werden mitgesichert.

### Synchronisation über Geräte (M4)

Ziel: gleiche Daten auf Handy, Tablet, Desktop und Web – ohne Konto, ohne Hersteller-Cloud, mit Speicherort nach Wahl.

**Trennung nach Datenart**

| Daten | Weg |
|---|---|
| Reviews | kanonisch bei Mangrove; Abgleich über `kid`/DID, nicht über unseren Sync |
| Gespeicherte Orte, Listen, Einstellungen | Sync-Dokument, verschlüsselt |
| Abzeichen, Verlauf | im Sync-Dokument |
| Offline-Regionen | gerätespezifisch, werden neu geladen |
| Fotos | nicht im Sync; Referenzen auf Panoramax/eigenen Speicher |

**Speicher-Adapter hinter einer Schnittstelle** (`SyncBackend`: `pull`, `push`, `capabilities`):

**Gewählt: WebDAV.** Ein Adapter, alle Fälle:

- Nextcloud, ownCloud, Synology (WebDAV Server), Hetzner Storage Box, Strato HiDrive, MagentaCLOUD, pCloud, Koofr.
- Auth per App-Passwort (nie das Hauptpasswort), nur TLS; `http://` außer `localhost` wird abgelehnt.
- Client: minimales WebDAV (PROPFIND, MKCOL, GET, PUT) über `http`, kein SDK; `If-Match` mit ETag für optimistisches Sperren, bei 412 Pull-Merge-Push.
- Ablage: `/<app>/<identity-id>/sync.enc` (ein Dokument) plus optional `backup-<datum>.enc`.
- CI-Test gegen einen Nextcloud-Container, inklusive Quota- und Konfliktfällen.

**Bekannte Einschränkung:** Browser-WebDAV scheitert oft an CORS (Nextcloud sendet standardmäßig keine `Access-Control-Allow-Origin`-Header für WebDAV). Deshalb im Web: direkter Versuch, sonst manueller Export/Import der Sync-Datei. Kein Proxy – der würde Nutzer-Zugangsdaten bei uns sehen.

**Optional später:** S3-kompatibel (MinIO/R2), ein eigener Referenzserver (Docker + SQLite, Anmeldung per ES256-Challenge) sowie iCloud Drive und Google Drive. Alle über dieselbe Schnittstelle, in M4 aber nicht gebaut.

**Verschlüsselung:** Clientseitig, Schlüssel per HKDF aus dem Identity-Key abgeleitet, AES-256-GCM pro Datei. Der Speicher sieht nur Chiffrat, Dateigröße und Zeitstempel. Versionierung mit monotonem Zähler und Hash-Kette gegen Rollback.

**Konflikte:** Datensätze klein halten, pro Eintrag `updated_at` + Tombstones (Last-Write-Wins). CRDT (Automerge) erst, wenn geteilte Listen kommen – für Favoriten und Einstellungen ist der Aufwand nicht gerechtfertigt, und LWW verliert dort keine sinnvollen Änderungen.

**Gerätebindung:** Der Sync-Schlüssel steckt im Identitäts-Backup. Neues Gerät importiert die ID, leitet denselben Schlüssel ab, zieht das Dokument. Mit DID-Bindung funktioniert das auch, wenn jedes Gerät einen eigenen Signaturschlüssel hat.

**Nicht synchronisieren:** Standortverlauf (existiert nicht), Absturzlogs, Kacheln.


### Eigene Orte und Teilen

Private Orte sind ein eigener Datenraum, nicht der öffentliche POI-Bestand.

**Modell**

| Typ | Inhalt | Sichtbarkeit |
|---|---|---|
| Notiz an POI | eigener Text, Tags, „besucht", private Sterne | nur ich |
| Eigener Ort | Koordinaten + eigene Angaben (Name, Notiz, Foto) | nur ich, bis ich ihn veröffentliche |
| Liste | geordnete Sammlung von POIs und eigenen Orten | nur ich, teilbar |

Alles lokal-first, im Sync-Dokument (WebDAV), verschlüsselt. Eigene Orte landen **nie** im Suchindex, solange sie nicht über den POI-Anlage-Flow veröffentlicht werden – getrennte Tabellen und Namespaces.

**Teilen per Link (M4)**

- `https://share.<domain>/p/<id>#<key>`: der Server speichert nur Chiffrat, der Schlüssel steht im URL-Fragment und wird nie übertragen. Damit kann der Server den Inhalt nicht lesen.
- Statische Web-Seite (Open Source) entschlüsselt im Browser, zeigt Karte und Liste; funktioniert ohne Konto und ohne App.
- Optionen: Ablaufdatum (Standard 30 Tage), Passphrase, jederzeit widerrufen, „nach dem ersten Öffnen löschen".
- `noindex`, keine öffentliche Auffindbarkeit, keine Zählung von Aufrufen über das Nötige hinaus.
- Deep Link in die App über Universal Links, damit „In App öffnen" funktioniert.
- Klartext-Export bleibt zusätzlich möglich (JSON, GPX, CSV).

**Später:** gemeinsam bearbeitbare Listen (braucht CRDT), Kommentare, Fotos in geteilten Listen.

### Erfassung in der App (Kernfunktion, M1)

Ziel: Bewertung in unter 30 Sekunden, ohne Konto.

1. POI öffnen → „Bewerten".
2. Sterne (1–5) + Text, Foto optional.
3. Beim ersten Mal Keypair erzeugen, im Secure Storage ablegen, Hinweis auf Gerätebindung.
4. JWT lokal signieren, `PUT /submit/{jwt}` an Mangrove.
5. Offline: Queue im lokalen Speicher, Versand beim nächsten Netz.
6. Eigene Reviews bearbeiten/löschen über Maresi-URI und denselben Schlüssel.

### Transparenz der Gewichtung (M1)

Credibility ist kein verstecktes Scoring, sondern muss erklärbar sein. Drei Orte:

1. **Identitätsseite:** „Deine ID" mit Erstelldatum, Anzahl Reviews, Credibility-Wert (0–1) und eigener Stufe (siehe Anerkennungssystem) plus Info-Button.
2. **Editor:** Hinweis unter dem Absenden-Button: „Neue IDs zählen beim Gesamtdurchschnitt weniger. Warum?"
3. **Review-Liste:** Autor-Badge „neu" mit Tooltip, Gesamtsterne als „gewichteter Durchschnitt" gekennzeichnet.

Der Info-Dialog erklärt in drei Abschnitten: was das Gewicht beeinflusst (Alter, Anzahl, bestätigte Reviews, Meldungen, verifizierter Alias), was Nutzende tun können (regelmäßig ehrlich bewerten, Alias verbinden), was wir nicht tun (kein Ranking, keine Push-Anreize, kein Zwang). Die genaue Formel legt der Mangrove-Aggregator fest und wird verlinkt; unsere Stufen sind als eigene Einordnung gekennzeichnet, nicht als Mangrove-Wert.

Datenquelle: `GET /issuer/{pem}` (count, credibility, did), 24 h gecacht, offline mit Zeitstempel aus dem letzten Stand. Barrierefreiheit: Info-Button mit Textlabel, nicht nur Icon; Tooltip zusätzlich per Long-Press.


### Anerkennung statt Gamification (M2)

Leichte Gamification ist sinnvoll, solange sie das Verhalten nicht verzerrt.

**Regeln**

- **Abzeichen beeinflussen nie die Sichtbarkeit oder Gewichtung.** Reine Anerkennung, keine Währung, keine Vorteile.
- **Keine Push-Anreize, keine Streaks, keine täglichen Aufgaben, kein Leaderboard.**
- **Peer-basiert statt Mengen-basiert:** „hilfreich"-Bewertungen anderer (Mangrove-Ratings auf Reviews), Fotos, erste Bewertung eines Ortes.
- **Nur lokal gespeichert und im Backup enthalten**, keine zusätzliche Datensammlung beim Server.
- **Eigene Stufen, klar getrennt vom Gewicht:** Stufen (z. B. Entdecker:in, Kundschafter:in, Ortskenner:in) fassen Alter, Anzahl und verifizierten Alias zusammen. Der Mangrove-Credibility-Wert bleibt in den Details sichtbar, wird aber nicht prominent gezeigt – die Stufe ist die verständliche Übersetzung, kein zweiter Score mit eigener Bedeutung.

**Nicht:** Punkte für reine Anzahl, Belohnungen für 5-Sterne-Bewertungen, öffentliche Ranglisten.

### Fotos

- **Auf dem Gerät vorbereiten:** Bild dekodieren, EXIF-Orientierung anwenden, auf max. 2048 px lange Kante skalieren, als JPEG/WebP neu kodieren (Qualität ~85) – dadurch fallen **alle Metadaten** weg, bevor etwas das Gerät verlässt, inklusive Standort, Kamera-Seriennummer und Gerätemodell. HEIC wird auf iOS direkt nach JPEG gewandelt.
- **Serverseitige Neukodierung bleibt** als Sicherheitsnetz (nie dem Client vertrauen), ist dann aber nur Validierung eines bereits kleinen Bildes.
- **Nutzen:** Upload schrumpft von ~8 MB auf ~300–500 KB, spart Mobilfunkvolumen und Speicherkosten.
- **Upload optional**, max. 10 MB Eingangsgröße, SHA-256 des Bildes für Dubletten­erkennung.
- **Standort:** wird immer entfernt, ohne Option. Für die Verifikation zählt der aktuelle Aufenthaltsort beim Melden, nicht die Position des Fotos.
- **Rechte:** Nutzende bestätigen, dass sie das Foto erstellt haben; Lizenz CC BY-SA 4.0, sichtbar im Upload-Dialog.
- **Moderation:** Melden, Löschen, optionale automatische Prüfung auf unzulässige Inhalte; Löschung mit dem Review.
- **Ablage:** eigener Bucket mit CDN und Thumbnails; Panoramax optional als zusätzliche Quelle.

### Moderation

- `report_abuse` aus der App, Blockieren von Autor:innen, lokale Blocklist.
- Anzeige filtert nach `min_credibility`, Aggregat gewichtet nach Mangrove-Credibility.
- Community-Richtlinien in `docs/moderation.md` (noch nicht angelegt), Meldungen landen bei den Maintainer:innen.
- Pflicht ab dem ersten Tag: Melden + Blockieren (App-Store-Vorgabe für UGC).

### Moderationsportal

Die Moderierbarkeit ist Teil des Produkts, nicht nur eine Policy.

- **Web-Oberfläche** getrennt von der App: Meldungen zu Reviews, Fotos, POIs und Korrekturen.
- **Queue** mit Priorität, Filtern, Verlauf, Sperren und Rücknahme; Audit-Log für jede Aktion.
- **Rollen** Moderator:in und Admin; Löschungen im Vier-Augen-Prinzip, wo es geht.
- **Transparenz:** öffentliche Richtlinien, Einspruchsweg, Statistik über Meldungen und Bearbeitungszeit.
- **Vor dem Livegang zu klären:** personelle Abdeckung, Reaktionszeiten, Vertretung, Eskalation. Ohne diese Antwort gibt es keinen Livegang – das ist eine Betriebsentscheidung, keine Softwarefrage.

### lib.reviews als Zweitquelle

- Subjekt ist eine URL, keine Geo-URI → POI-Matching nur über URL/OSM-Label.
- Reviews CC BY-SA 4.0: Anzeige mit Attribution und SA-Hinweis; da die eigenen Reviews ebenfalls unter CC BY-SA 4.0 stehen, ist die Übernahme SA-konform.
- Zugang: täglicher Dump (`/static/downloads/dumps/latest.tgz`) und API; Mangrove hat einen Bootstrap-Importer dafür.
- Entscheidung: optionale Ergänzung, kein Fundament. Erst messen, wie viele DACH-POIs dadurch ≥ 3 Reviews bekommen.

### Kaltstart Hannover

Messung 2026-11-25 (Mangrove `bbox`):

| Gebiet | Reviews | bewertete Orte |
|---|---|---|
| Hannover (9.60,52.30 – 9.90,52.45) | 93 | 93 |
| Hannover Umland | 94 | 94 |

Bei geschätzt 20.000–30.000 POIs in der Stadt ist das weit unter 1 %. Der Review-Bestand ist praktisch null. Deshalb:

- Review-Schreiben ist Kernfunktion ab M1, nicht „später".
- Kein leerer Sterne-Screen: POI ohne Reviews zeigt „Noch keine Bewertung – sei die erste Person".
- Kaltstart bezirksweise (Mitte, Linden, List), nicht stadtweit.
- OSM-Stammtisch Hannover, Stadt Hannover (Open Data), Tourismus Region Hannover als erste Community-Partner.
- Takeout-Import in M4, weil er der einzige skalierbare Startbestand ist.

## 8. Verkehr

| Stufe | Quelle | Inhalt | Aufwand |
|---|---|---|---|
| 1 | Autobahn GmbH API (`verkehr.autobahn.de/o/autobahn`) | Staus, Baustellen, Sperrungen, Webcams, Ladesäulen; frei, ohne Key | klein |
| 2 | Mobilithek / DATEX II (Bund + Länder) | Bundes- und Stadtstraßen, Registrierung nötig | mittel |
| 3 | eigene GPS-Probes, opt-in | Fließgeschwindigkeiten | groß, später |

Stufe 1+2 liefern Stauwarnung und Sperrungen im Routing. Stufe 3 bleibt Backlog.

## 9. Marke und Konfiguration

Da keine Vermarktung geplant ist, reicht eine Marke – aber weiterhin als Konfiguration, damit Umbenennung ohne Codeänderung möglich bleibt.

| Austauschbar (vorbereiten) | Nicht austauschbar (jetzt neutral wählen) |
|---|---|
| Anzeigename, Logo, Farben, Icons | `applicationId` / Bundle ID |
| Texte, Onboarding, Tonalität | Signing Keys / Keystore |
| Landingpage-Domain | API-Host (`api.<domain>`) |
| Deep-Link-Schema | Store-Paketname, Review-Links |

Umsetzung:

- `brand.json` + Build-Flavors (`--dart-define=BRAND=...`), Zugriff über `Brand.of(context)`.
- Assets unter `assets/brands/<name>/`, Theme als `ThemeExtension`, keine Farb-Literale.
- Neutraler Vendor-Präfix jetzt festlegen (`de.<org>.*`); Bundle ID und Signing Key sind nach dem ersten Release faktisch fix.
- Backend markenneutral: `api.<domain>/v1/...`.

### Sprachen

- v1: **Deutsch und Englisch**. Alle Texte in ARB-Dateien, keine Literale im Code.
- Kartenlabels über `name:de`/`name:en`; Zahlen, Datum und Einheiten über `Intl`.
- Weitere Sprachen über Weblate ergänzbar, ohne Codeänderung.
- Tonalität: „du", knapp, keine Werbesprache.

### Kartografie und Icons

- Style als Token-Datei: Farben, Schrift, Label-Dichte, Icon-Set; Light und Dark getrennt.
- Kategorie → Icon über eine Registry; Icons als SVG, zur Build-Zeit zu Sprites gebündelt. Ein anderes Set ist ein Konfigurationswechsel, kein Umbau.
- Freie Sets prüfen (Maki/Temaki, CC0); keine Icons aus proprietären Quellen.
- Kartografie ist Wochen Arbeit: Hierarchie, Kontrast, POI-Dichte, Nachtmodus. Das entscheidet über den Eindruck mehr als jede Funktion.

### Plattform- und Vertriebsvorgaben (vor M0)

- **Mindeststände:** Android 8 (API 26), iOS 15, Windows 10 1809+, macOS 12, Ubuntu 22.04; 2 GB RAM, ~200 MB Basisinstallation.
- **F-Droid:** keine Play Services, kein Firebase, keine proprietären Crash-SDKs, keine Werbe-ID, reproduzierbare Builds, freie Fonts und Icons.
- **Signierung:** Android-Keystore, Apple-Notarisierung plus Privacy Manifest, Windows MSIX, Linux AppImage/Flatpak.
- **Store-Pflichten:** Data-Safety-Formular, Altersfreigabe, UGC-Regeln (Melden/Blockieren).
- **CarPlay/Android Auto:** Backlog mit eigenem Freigabeprozess.

## 10. Meilensteine

| # | Deliverable | Akzeptanz | Dauer |
|---|---|---|---|
| M0 | Monorepo, Plattform-Mindeststände und F-Droid-Regeln festgelegt, DE/EN-Gerüst, Karte + POI-Tap aus Overture auf Android & Web; Overture/OSM-Stichprobe; Mobilithek-Antrag | Karte streamt, Build läuft ohne Play Services, beide Sprachen schaltbar | 2–3 Wo |
| M1 | Suche, POI-Details, **In-App-Review-Editor**, Mangrove-Anzeige, **Streaming-Politur** (Cache, Fehlerzustände, Provider-Fallback), **Identitätsexport und Backup/Restore**, Melden/Blockieren | Review aus der App erscheint in Mangrove; Restore funktioniert; 100 km Fahrt ohne Kartenabbruch | 6–8 Wo |
| M2 | Valhalla DACH, Ferrostar-Navigation Android/iOS, **Profile Auto/Rad/Fuß**, POIs anlegen, **Navigation im Betrieb** (Hintergrund, TTS, Rerouting) | Route + Ansagen für alle drei Modi; Fahrt mit Bildschirm aus über 10 km | 5–7 Wo |
| M3 | Verkehrs-Overlay (Autobahn API, DATEX II), Sperrungen im Routing, Moderationsportal | Stau wird angezeigt und umfahren; Meldungen im Portal bearbeitbar | 4–5 Wo |
| M4 | iOS/Desktop-Release, Takeout-Import, eigener Mangrove-Node, **ÖPNV über MOTIS**, Offline-Regionspakete | Import läuft, Node föderiert, Verbindung Hbf → Flughafen stimmt, Region offline nutzbar | 5–7 Wo |

Gesamt: 5–7 Monate solo Vollzeit, mit zwei Entwickler:innen etwa die Hälfte.

## 11. Betrieb und Kosten

| Posten | Größe | Kosten/Monat |
|---|---|---|
| R2 Storage (PMTiles, Fotos) | ~10–50 GB | < 5 €, Egress frei |
| Valhalla-Server (DACH) | dediziert, 32–64 GB RAM | 40–80 € |
| Suchserver + Aggregator | klein | 10–30 € |
| CI/Build | sporadisch | 10–20 € |

Summe: ca. 60–120 €/Monat. Für ein Community-Projekt über Spenden, Fördermitgliedschaften und Förderung tragbar.

### Sicherung, Überwachung, Störfälle

- **Backups:** Postgres täglich, Objektspeicher mit Versionierung, Restore-Test einmal im Monat – ein Backup ohne getestete Wiederherstellung ist keins.
- **Monitoring:** Uptime, Latenz, Fehlerrate der Dienste; Alarme in den Projekt-Chat, nicht ins Nichts.
- **Störfall-Ablauf:** wer reagiert, wie wird kommuniziert, wo steht der Status. Für ein Kleinstprojekt reicht eine Seite und eine Person mit Vertretung.
- **Wartungsfenster** für Tile-Rebuilds und Index-Neuaufbau, angekündigt.

### Fehlerberichte

- Beim ersten Start **opt-in**: „Hilf mit, die App zu verbessern" – anonymisierte Abstürze und Fehler, selbst gehostet (z. B. Sentry).
- Keine Standortdaten, keine Nutzungsprofile, keine Geräte-Fingerprints; jederzeit abschaltbar, Status einsehbar.
- F-Droid-Build ohne proprietäre SDKs – der Bericht muss auch ohne Play Services funktionieren.
- Ohne diese Daten ist Debuggen auf fremden Geräten blind; mit falscher Formulierung verliert man das Vertrauen. Deshalb freiwillig und ehrlich benannt.

## 12. Trägerschaft, Recht, Finanzierung

- **Trägerschaft:** loses Maintainer-Team, später Verein oder Anbindung an einen bestehenden Träger. Codeberg als Heimstatt für Repo und Pages bietet sich an.
- **Impressum/Datenschutz:** § 5 DDG verlangt eine verantwortliche Person, auch für Community-Projekte.
- **DSA:** Notice-and-Action und Meldewege für UGC; für kleine Plattformen gelten Erleichterungen, Melden/Blockieren ist trotzdem Pflicht.
- **App-Stores:** F-Droid zuerst (kostenlos, passt zur Zielgruppe), Google Play 25 $ einmalig, Apple 99 $/Jahr.
- **Beiträge:** Die App und alle Kernfunktionen bleiben kostenlos – Karte, Suche, Reviews lesen und schreiben, Offline-Pakete. Vorbehalten ist ein geringer Jahresbeitrag (Größenordnung 10–20 €) als Fördermitgliedschaft zur Kostendeckung, später optional für serverintensive Zusatzfunktionen (z. B. Sync). Kein Gate auf Inhalte oder Review-Schreiben, sonst bricht der offene Standard.
- **Rechnung:** 60–120 €/Monat entsprechen 72–144 Mitgliedern bei 10 €/Jahr. Das ist mit einer Hannover-Community erreichbar, aber nicht garantiert – deshalb Förderung als zweite Säule.
- **Steuerlich:** Beiträge sind Einnahmen. Vor dem ersten Euro Trägerform klären (Verein, GbR oder Anbindung an einen bestehenden Träger); Spendenquittungen setzen Gemeinnützigkeit voraus.
- **Förderung:** Prototype Fund (BMFTR, ~6 Monate, bis ~47.500 €, zwei Runden/Jahr) und NLnet NGI Zero passen inhaltlich genau; Konditionen vor Antrag prüfen.
- **Spenden:** Open Collective oder GitHub Sponsors, transparente Monatsabrechnung der Serverkosten.

## 13. Risiken

| Risiko | Wirkung | Gegenmaßnahme |
|---|---|---|
| Review-Kaltstart | App wirkt leer (Hannover: 93 Reviews) | Bezirksfokus, Community-Partner, Takeout M4 |
| Abhängigkeit von Mangrove-Servern | Ausfall oder Policy-Änderung | eigener Node ab M4, Standard ist offen |
| Valhalla-RAM | Hosting-Kosten | DACH statt Planet, dedizierter Server |
| App-Store-UGC-Regeln | Ablehnung | Reporting/Blocking ab M1 |
| Flutter/MapLibre Desktop | Feature-Lücken (Native vs. GL JS) | Web-Fallback, Tests pro Plattform |
| Lizenz-Attribution | Abmahnrisiko | Attribution-Screen, Lizenzprüfung im CI |
| Tile-Missbrauch | Kosten | Signed URLs, Rate Limits, Client-Cache |

## 14. Backlog (nach v1)

- Google-Takeout-Import (M4): ZIP → `Reviews.json` → POI-Matching über Name + Koordinaten → Mangrove-JWT. Nur eigene Reviews.
- Sync-Adapter: WebDAV (gewählt), S3-kompatibel und Referenzserver optional später.
- Sync-Adapter iCloud Drive (nur Apple-Plattformen, File Provider) und Google Drive (`drive.file`-Scope, OAuth-Consent) – prüfen, ob der Nutzen den Aufwand rechtfertigt.
- Eigener Sync-Dienst als Docker-Image für alle ohne WebDAV.
- Eigener Mangrove-Node / Föderation.
- lib.reviews-Dump auswerten und ggf. anzeigen (SA-konform getrennt).
- Offline-Routing (GraphHopper/BRouter).
- Eigene Traffic-Probes mit k-Anonymität.
- ÖPNV über GTFS.
- Panoramax-Integration für Straßenfotos.
- Optionale Identität über DID (Bluesky) für Wiederherstellbarkeit.
- Verifizierte Aliasse (Mastodon-rel="me", OSM-Account, Domain) als Credibility-Signal.
- Mobilizon-Events als Layer (ActivityPub, echte Geo-Koordinaten).
- Review per Fediverse-Post: Bot nimmt Post mit Ort + Hashtag an, antwortet mit Lizenzhinweis, Nutzer bestätigt → Eintrag. Nur mit ausdrücklicher CC-Freigabe.
- CarPlay und Android Auto (eigene Freigabeprozesse, Apple/Google).
- Weitere Sprachen nach Deutsch und Englisch (Weblate).
- Inhaber-Antworten auf Bewertungen und „Das ist mein Laden"-Claim.

## 15. Lückenliste (Stand 2026-11-25, eingearbeitet)

Die folgenden Punkte sind inzwischen im Plan umgesetzt; die Liste bleibt als Prüfliste erhalten.

- Datenbanklizenz → Abschnitt „POIs anlegen" (ODbL für den Bestand, CC0 für Beiträge) und Abschnitt 3.
- Feldgenaue Overrides gegen OSM-Updates → Abschnitt „Lokale Korrekturen vs. OSM-Updates".
- Mangrove-Equivalence bei Merges → Abschnitt „Merges und Bewertungen".
- F-Droid und Mindestplattformen → Abschnitt „Plattform- und Vertriebsvorgaben".
- Navigation im Betrieb → eigener Abschnitt in der Architektur.
- Fotos (Metadaten immer entfernt) → Abschnitt „Fotos".
- Moderationsportal und Betriebsfrage → Abschnitt „Moderationsportal".
- Backups, Monitoring, Störfälle, Fehlerberichte → Abschnitt 11.
- Kartografie, Icons, Sprachen → Abschnitt 9.
- Offline-Pakete → nach v1 verschoben, nicht gestrichen.


### Checkliste A (war vor M1 zu entscheiden)

| Lücke | Warum jetzt |
|---|---|
| **Lizenz der eigenen POI-Datenbank** | Der kanonische Bestand leitet sich aus OSM ab → ODbL-Share-Alike greift. Die DB muss unter ODbL veröffentlicht werden (Overture CDLA ist kompatibel, eigene Beiträge CC0). Ohne diese Entscheidung ist jede Beitragsfunktion rechtlich unklar. |
| **Feldgenaue Overrides vs. OSM-Updates** | Wöchentliche OSM-Updates dürfen bestätigte lokale Korrekturen nicht überschreiben. Braucht Overrides mit Herkunft, Bestätigung und Ablauf. |
| **Mangrove-Equivalence bei Merges** | Werden Dubletten zusammengeführt, müssen die Reviews per `equivalence`-Claim mitwandern – sonst bleiben Bewertungen gesplittet. |
| **F-Droid-Vorgaben** | Keine Play Services, keine Firebase, reproduzierbare Builds, freie Fonts. Gilt ab dem ersten Commit, nicht ab dem Release. |
| **Mindestplattformen** | Android-Version, iOS-Version, Speicher, Zielgeräte. Bestimmt Bibliotheken und Testmatrix. |

### Checkliste B (war vor der Beta zu klären)

| Lücke | Warum |
|---|---|
| **Navigation im Hintergrund** | Foreground Service (Android), Background Location + Begründung (iOS), TTS pro Plattform, Audio-Fokus, Bildschirm aus, Rerouting, Off-Route- und Ankunftserkennung. |
| **CarPlay / Android Auto** | Eigene Freigabeprozesse, spätestens jetzt einplanen – Erwartungshaltung bei Navi-Apps. |
| **Offline-Paketverwaltung** | Auswahl, Größe, Speicherverwaltung, Delta-Updates, Paketversion vs. App-Version, Löschen. |
| **Kartografie und Icon-Set** | Ein guter Style plus ~120 Kategorie-Icons ist Wochen Arbeit und prägt den Eindruck. Icon-Lizenz (Temaki/Maki) klären. |
| **Fotos: Upload, EXIF-Strip, Moderation** | Standortdaten in Fotos entfernen, Größenlimits, Meldewege, Löschung. |
| **Rechtstexte und UGC-Pflichten** | AGB, Datenschutz, Impressum, DSA-Meldewege, Apple-1.2-Regeln (Melden/Blockieren/Moderation), Persönlichkeitsrecht bei Bewertungen. |
| **Moderationsbetrieb** | Wer reagiert, in welcher Zeit, mit welcher Vertretung? Das ist Dauerbetrieb, kein Feature. |
| **Backups und Monitoring** | Eigene DB (POIs, Edits, Index) braucht Sicherung, Wiederherstellungstest, Uptime-Überwachung, Incident-Ablauf. |
| **Crash-Reports ohne Tracking** | Opt-in, selbst gehostet (z. B. Sentry). Ohne das ist Debuggen auf Nutzergeräten blind. |

### Checkliste C (später)

- Import aus Google-Maps-gespeicherten Orten, GPX/KML.
- Inhaber-Antworten auf Bewertungen, „Das ist mein Laden"-Claim.
- Gemeinsam bearbeitbare Listen (CRDT).
- Suche entlang der Route, Kategoriesuche mit Filtern.
- Übersetzungen (Weblate), Doku-Seite, Code of Conduct, Beitragslizenz (DCO).
- Barrierefreiheit vollständig (Screenreader auf der Karte, Tastatur, BFSG-Prüfung).
- Gebühren über Stores: IAP-Cut 15–30 %, externe Zahlung nur nach Apple-Regeln.

## 16. Offene Punkte

| Punkt | Warum |
|---|---|
| Team und Zeitbudget | solo nebenberuflich oder Vollzeit? Bestimmt, ob die Meilensteine realistisch sind. |
| Trägerform | loses Team, Verein oder Anbindung (z. B. Codeberg e.V.) – Voraussetzung für Beiträge und Förderung. |
| Moderationsbesetzung | Wer reagiert, wie schnell, mit welcher Vertretung? Muss **vor dem Livegang** beantwortet sein. |
| Domain, Vendor-Präfix, Markenprüfung | Bundle ID und Signing Key sind nach dem ersten Release faktisch fix. |
| Icon-Set und Kartenstil | Auswahl und Lizenzprüfung, bevor der Style gebaut wird. |
| Testgeräte-Matrix | ein günstiges Android-Gerät, ein aktuelles iPhone, ein Desktop – sonst testet man am Zielpublikum vorbei. |
| Barrierefreiheit | Prüfung nach BFSG/WCAG, Screenreader-Test der Karte. |
| Übersetzungs-Workflow | Weblate-Anbindung und wer die deutschen Texte pflegt. |
| Store-Konten und Fördertermine | F-Droid, Play, Apple; nächste Runde Prototype Fund/NLnet im Kalender. |
| Vertretung im Betrieb | Bus-Faktor 1 ist das größte Risiko des Projekts. |
| iPhone vertraut dem Dev-Zertifikat nicht | Trotz installiertem Stammzertifikat (KeyUsage `keyCertSign` nachgezogen, Kette mit OpenSSL geprüft) meldet Safari auf dem iPhone weiter „Verbindung ist nicht privat“. Ungeklärt, ob Profilvertrauen, Safari-Zertifikatsspeicher oder eine iOS-Policy. Solange ungelöst: Test über einen Tunnel mit echtem Zertifikat oder am Desktop; die iPhone-Eigenheiten (u. a. `crypto.subtle`, Zwischenablage) brauchen ohnehin eine sichere Herkunft. |

**Bewusst später:** CarPlay/Android Auto, Offline-Regionspakete, iCloud/Drive-Sync, gemeinsam bearbeitbare Listen, Inhaber-Antworten.
