# Vorstufe: Private Karten-App – Projektplan 2

Stand: 2026-11-25 · Status: Planung; Vorstufe umgesetzt, siehe „Stand" im README · Verhältnis: Vorstufe zu `plan-full.md`

## 1. Zweck

Eine kleine, sofort nutzbare Karten-App für den **privaten Gebrauch**: POIs auf der Karte antippen und durchsuchen, Orte merken, Notizen und eigene Sterne vergeben, Bewertungen aus Mangrove lesen. Kein Server, kein Konto, keine Veröffentlichung, 0 € Betrieb.

Zwei Ziele gleichzeitig:

1. **Eigennutzung** – die App muss allein schon nützlich sein, sonst wird sie nicht benutzt und nicht weiterentwickelt.
2. **Rückgrat für Plan 1** – dieselben Pakete, dieselben Modelle, dieselben Adapter. Das große Projekt entsteht durch **Hinzufügen von Adaptern und Diensten**, nicht durch einen Neubau.

Was die Vorstufe bewusst **nicht** ist: ein abgespeckter Prototyp, der weggeworfen wird. Jede Zeile ist später im großen Projekt gültig.

## 2. Entscheidungen

| Thema | Entscheidung | Begründung |
|---|---|---|
| Technik | **Flutter**, Web zuerst | identisch zu Plan 1, Code wandert unverändert weiter |
| Geräte | **Web/PWA**, installierbar; Android ohne Umbau nachziehbar | ein Ziel, kein Gerätepark am Anfang |
| Umfang | POIs antippen und suchen, Orte merken, Listen, Notizen, eigene Sterne, Mangrove **lesen** | kleinster Kern mit echtem Nutzen |
| Eigene Bewertungen | lokal als **Entwurf** im MaReSt-kompatiblen Modell, keine Signatur (überholt: seit P4 wird signiert veröffentlicht) | Signatur ist später ein Adapter, kein Umbau |
| Karte | OpenFreeMap (Streaming), Provider-Profil wie Plan 1 | kostenlos, kein Key, stabile Style-URLs |
| POIs | Basemap-Layer (OpenMapTiles `poi`) zeigt sie, Tap öffnet das Detail | eigener Bestand erst in Plan 1, hier sofort flächendeckend |
| Suche | Photon öffentlich (Adresse + POI), Treffer als Overlay; eigene Orte lokal | kein eigener Index nötig |
| Speicher | lokal, sembast über IndexedDB (umgesetzt; der Plan nannte drift/SQLite-WASM) | gleiche Schicht später auf Android/iOS, dort mit `databaseFactoryIo` |
| Sync | keiner; Export/Import als Datei | Sync ist M4 von Plan 1, kein Blocker |
| Server | **keiner** | Vorstufe muss ohne Betrieb funktionieren |
| Lizenz | AGPL-3.0 wie Plan 1 | keine Lizenzwechsel später |
| Betriebskosten | 0 € (statisches Hosting, öffentliche Endpunkte) | Plan 1 bleibt unbelastet |

**Nicht in der Vorstufe:** Routing, Navigation, eigene POI-Datenbank, eigener Suchindex, Offline-Regionspakete, Fotos, Konten, Moderation, Teilen, Veröffentlichen, eigener Mangrove-Node.

> **Abweichung (Stand 2026-11-27):** Veröffentlichen ist über diesen Plan hinaus
> umgesetzt (P4): eigener ES256-Schlüssel, Signieren, Einreichen, Ändern,
> Löschen und Sicherungsdatei. Der private Entwurf bleibt davon getrennt. Stand
> und Grenzen stehen im README unter „Stand"; Android fehlt weiterhin.

## 3. Architektur

Monorepo wie Plan 1, nur mit dem Teil, der jetzt gebraucht wird:

```
apps/app                  Flutter-Client (Web zuerst), enthält die Adapter
packages/core             Modelle, Repositories, Brand, Provider-Profile
apps/app/lib/src          Photon, Mangrove, sembast, Export (Adapter außerhalb des Kerns)
assets/styles/<schema>/   Style-JSON mit Platzhaltern
docs                      Architektur, Datenschutz, Betrieb
```

Jede Außenwelt steckt hinter einer Schnittstelle. Das ist der ganze Trick der Modularität:

| Baustein | Schnittstelle | jetzt | später (Plan 1) |
|---|---|---|---|
| Kartenkacheln | `TileSource` | OpenFreeMap-Profil | VersaTiles/PMTiles-Profil, gleiche Schnittstelle |
| POIs anzeigen/treffen | `PoiSource` | `BasemapPoiSource` (Style-Layer + `queryRenderedFeatures`) | `CanonicalPoiSource` (eigener Index) |
| Suche | `SearchProvider` | Photon | Meilisearch-Adapter |
| Bewertungen lesen | `ReviewSource` | Mangrove REST | Mangrove + Aggregator-Cache, eigener Node |
| Bewertungen schreiben | `ReviewPublisher` | `MangrovePublisher` (ES256-Signatur, umgesetzt) | Aggregator, eigener Node |
| Ortspeicher | `PlaceStore` | `SembastPlaceStore` (`sembast_web`) | zusätzlich `RemotePlaceStore` |
| Export | `ExportService` | JSON/GeoJSON/GPX, Datei | unverändert |
| Sync | `SyncBackend` | nicht implementiert | WebDAV-Adapter aus Plan 1 |

Regel: `packages/core` kennt **keine** HTTP-URL und keinen Flutter-Widget. Adapter liegen in `adapters/`, Konfiguration in JSON.

## 4. Datenmodell

Klein, aber mit den Feldern, die Plan 1 braucht.

**`places`** – eigener Ort oder gemerkter POI

| Feld | Typ | Anmerkung |
|---|---|---|
| `id` | ULID | stabil, nie wiederverwendet; GERS später als `source_ref` |
| `lat`, `lon` | real | |
| `name`, `category` | text | Kategorie aus fester Liste (~80 statt 120) |
| `note` | text | private Notiz |
| `my_rating` | int 1–5, nullable | eigener Stern, **privat** |
| `tags` | text[] | |
| `list_id` | ULID, nullable | |
| `visited` | bool | |
| `source` | text | `self` \| `osm` \| `photon` |
| `source_ref` | text | z. B. `osm:node/123`, später GERS |
| `geouri` | text | `geo:lat,lon;u=25;q=Name` für Mangrove |
| `visibility` | text | immer `private` in der Vorstufe, Spalte existiert schon |
| `created_at`, `updated_at`, `deleted_at` | timestamp | Tombstones für späteren Sync |

**`lists`** – benannte Sammlungen (id, name, sort, created_at).
**`review_drafts`** – eigene Bewertung im MaReSt-Formmodell: `subject_geouri`, `rating`, `opinion`, `images[]`, `created_at`, `state` (`draft`). Signaturfelder kommen später dazu, ohne Migration der Inhalte.
**`review_cache`** – `subject_geouri`, `payload` (JSON), `fetched_at`. Nur Lesecache.
**`settings`** – Key/Value, Brand, Provider-Profil.

Kein zweites Modell für „gemerkter POI" vs. „eigener Ort": ein Datensatz, `source` und `source_ref` unterscheiden die Herkunft.

POIs werden **nicht vorab importiert**. Die Tabelle `places` enthält ausschließlich, was jemand bewusst gemerkt oder angelegt hat – in der Vorstufe typisch Dutzende bis Hunderte Zeilen. Flächendeckung kommt aus der Basemap, nicht aus der Datenbank. Damit entfällt der komplette Importer, das Matching und die Override-Logik aus Plan 1.

## 5. Bewertungen

**Lesen (jetzt, wichtigster Netzanteil):**

- Zwei Abfragen: sichtbarer Kartenausschnitt (bbox) für die Kartenebene, `geo:`-URI mit Radius für das POI-Detail.
- Anzeige mit Attribution „Bewertungen von Mangrove Reviews, CC BY-SA 4.0" plus Link, pro Review Quelle.
- Cache: 24 h im Speicher, 7 Tage persistent; offline den letzten Stand mit Zeitstempel zeigen.
- Leerer Zustand ist normal, nicht peinlich: „Noch keine Bewertung bei Mangrove."
- Endpunkte und Rate-Limits vor P2 gegen die echte API verifizieren, nicht aus dem Gedächtnis bauen.

**Eigene Bewertung (jetzt nur lokal):**

- Sterne + Text, sofort gespeichert, als Entwurf markiert.
- Klar getrennt dargestellt: „Deine Bewertung (privat)" neben „Mangrove".
- Nie als öffentliche Bewertung gezählt oder in Aggregaten gemischt.
- `ReviewPublisher` ist die Naht: jetzt schreibt der lokale Adapter, später signiert der Mangrove-Adapter dasselbe Objekt. Keine Datenmigration, nur ein neuer Adapter plus Schlüsselverwaltung.

## 6. Karte

- Provider-Profil als JSON (`id`, `tiles`, `schema`, `attribution`, `minzoom`/`maxzoom`), Style pro Schema, Platzhalter für URL und Attribution – wortgleich zum Konzept in Plan 1.
- Glyphs und Sprites gebündelt, nicht vom Anbieter geladen.
- Standort-Button, Kartenmitte als Anker für „Ort hier hinzufügen".
- Eigene Layer (Orte, Sterne, Auswahl) liegen als getrennte Sources über der Basemap und überleben jeden Providerwechsel.
- Attribution automatisch aus dem Profil, nicht wegklickbar.

## 7. POIs und Suche

Drei getrennte Aufgaben – und keine eigene POI-Datenbank in der Vorstufe.

**Anzeige: die Basemap liefert die POIs.** OpenFreeMap-Styles enthalten die OpenMapTiles-Layer `poi` (Klassen wie Bäckerei, Apotheke, Restaurant) mit Namen, `class`, `subclass` und `osm_id`. Damit sind POIs ab dem ersten Start flächendeckend sichtbar, ohne Import, ohne Build, ohne Serveranteil. Dichte und Auswahl bestimmt die Kartografie des Styles – das ist gewollt, kein Mangel.

**Tap: `queryRenderedFeatures` am Klickpunkt.** Das Feature trägt Name, Klasse, Koordinate und meist `osm_id`. Daraus entsteht ein Detail-Sheet: Name, Kategorie, Distanz, Mangrove-Bewertungen (`geo:`-URI aus der Trefferkoordinate), Aktionen „merken", „Notiz", „Route in externer App". Kein Vorab-Laden, keine Kachel-Datenbank im Client.

**Duplikatregel statt globaler POI-ID:** „merken" prüft 25 m Umkreis auf gleichen Namen; existiert der Ort schon, wird der vorhandene Datensatz geöffnet statt ein zweiter angelegt. `osm_id` landet als `source_ref`, ist aber nur Herkunft, nie Identität – die ULID bleibt maßgeblich.

**Suche: Photon.** Adressen und POIs, Autocomplete mit 300 ms Debounce und Standort-Bias; Treffer als eigenes GeoJSON-Overlay (Marker + Label) über der Basemap, damit man sieht, wo das Ergebnis liegt. Treffer → Detail-Sheet → „merken" legt `source=photon` an. Lokale Suche über eigene Orte: Name, Notiz, Tag, Kategorie.

**Kategoriefilter:** nur, wenn der Style stabile Layer-IDs und `class`-Filter zulässt; dann per `setFilter` auf den POI-Layer, ohne eigene Daten. Fällt das je Style unterschiedlich aus, bleibt der Filter weg, statt eine zweite POI-Quelle zu bauen.

**Ehrliche Einschränkungen:**

- Ohne Netz keine POIs – nur eigene Orte. Bewusst: Offline-POI-Pakete sind Plan 1 (PMTiles-Extrakt), nicht Vorstufe.
- Die POI-Auswahl ist die des Styles, nicht unsere Taxonomie. Die eigenen Kategorien gelten nur für gemerkte Orte.
- `osm_id` im Kachel-Layer sagt nicht, ob Node oder Way – für Herkunft genügt das, für OSM-Edits nicht.
- Die Suche filtert im Speicher (Namensmatch + Ähnlichkeit); ein Volltextindex fehlt. Der Plan sah FTS5 im SQLite-WASM vor – mit sembast entfällt das, bis die Menge es verlangt.

## 8. Speicherung, Export, Installation

- sembast (Dokumente) über `sembast_web` und IndexedDB; der Plan nannte drift + `sqlite3.wasm`. Eine versionierte Schema-Migration fehlt noch – unlesbare Zeilen werden übersprungen statt umgeschrieben.
- **Export:** ein Dokument pro Export (`UserDataDocument` in `packages/core`) mit `places` (inklusive Grabsteinen), `lists`, `settings` und auf Wunsch dem umhüllten Signaturschlüssel, wahlweise offen oder mit einer eigenen Export-Passphrase verschlüsselt (PBKDF2 + AES-256-GCM, `UserDataFile`). Der spätere WebDAV-Sync nutzt dasselbe Dokument und denselben Umschlag mit einem Schlüssel aus der Identität (`encodeWithKey`).
- **Import:** Merge über `id` + `updated_at`, Tombstones respektieren; nie stillschweigend überschreiben, Konflikte anzeigen.
- **Erinnerung:** nach 10 Änderungen oder 14 Tagen ein dezenter Hinweis auf Export – Browser-Speicher kann geräumt werden. Das ist der ehrliche Ersatz für Sync.
- PWA: installierbar, App-Shell im Service Worker gecacht, Kacheln nicht (Cache-Wildwuchs vermeiden).
- Hosting: statische Dateien (Codeberg Pages o. ä.), kein Backend, keine Domain nötig.

## 9. Wachstumspfad zu Plan 1

| Ausbaustufe | Änderung | Bestehender Code |
|---|---|---|
| Android/iOS | neues Flutter-Target, gleiche `packages/core` | unverändert |
| Veröffentlichen von Bewertungen | `MangrovePublisher` + Schlüsselverwaltung + Backup | Modelle unverändert |
| Eigener POI-Bestand + Suche | Server, Meilisearch-Adapter, `RemotePlaceStore` | Schnittstellen unverändert |
| Routing/Navigation | neues Feature-Modul + Valhalla-Client | unberührt |
| Sync | `SyncBackend`-Implementierung (WebDAV) | `places` hat die Felder schon |
| Offline-Regionen | PMTiles-Profil, Download-Verwaltung | `TileSource` unverändert |
| Öffentliche POIs anlegen | `PUT`-Pfad + Moderation | `visibility`-Spalte existiert |

Faustregel: **jede Stufe fügt einen Adapter oder ein Modul hinzu, keine Stufe schreibt Kerncode um.**

## 10. Meilensteine

| # | Deliverable | Akzeptanz | Dauer |
|---|---|---|---|
| P0 | Monorepo, Flutter-Web-Build, Provider-Profil, Karte streamt mit POI-Layern, Standort, Kartenmitte | Karte läuft im Handy-Browser, POIs sichtbar, Attribution da, Build reproduzierbar | 3–4 T |
| P1 | Orte anlegen/bearbeiten/löschen, Listen, Notizen, eigene Sterne, lokale Suche, Detailansicht | 20 Orte auf dem Handy angelegt und nach Neustart vorhanden | 1 Wo |
| P2 | **POI-Tap** mit Detail-Sheet, Photon-Suche mit Treffer-Overlay, Mangrove lesen (bbox + geo-URI), Cache, Attribution, leerer Zustand | POI in Hannover antippen → Name, Kategorie und Mangrove-Bewertungen; Suche „Apotheke" findet Orte in der Nähe; Verbindungsabbruch bricht nichts | 5–6 T |
| P3 | Export/Import, GeoJSON/GPX, PWA-Installation, Offline-Shell, Export-Erinnerung | Export auf Gerät A, Import auf Gerät B, gleicher Stand; Export/Import fertig | 3-4 T |
| P4 (optional) | Android-Target, Review-Entwürfe mit Signatur vorbereiten | gleiche App auf Android, Entwürfe exportierbar | 1 Wo |

Summe: **3–4 Wochen** bis P3, solo.

## 11. Risiken

| Risiko | Wirkung | Gegenmittel |
|---|---|---|
| CORS bei Mangrove/Photon | Lesen unmöglich im Browser | früh testen; falls blockiert, kleiner stateless Proxy als einziger Serveranteil – oder P4/Android vorziehen |
| Öffentliche Endpunkte ohne SLA | Ausfall, Drosselung | Profil-Wechsel ist Konfiguration; Cache; eigener User-Agent mit Kontakt |
| Browser-Speicher wird geräumt | Datenverlust | Export-Erinnerung, Datei-Import; IndexedDB-`persist()` anfragen |
| Mangrove-Bestand dünn (Hannover: 93 Reviews) | App wirkt leer | eigene Orte plus Notizen tragen den Nutzen; Reviews sind Zusatz, nicht Fundament |
| Flutter-Web-Bundle (~2–3 MB) | langsamer Erststart mobil | PWA-Cache, Code-Splitting erst bei Bedarf |
| FTS5 im WASM fehlt | Suche skaliert schlecht | In-Memory-Filter bis ~5.000 Orte, dokumentiert |
| Photon instabil oder gedrosselt | Suche fällt aus | Cache letzter Treffer, POI-Tap funktioniert weiter; eigener Index ist Plan 1 |
| POI-Layer des Styles ändert sich | Tap liefert andere Felder | `PoiSource` isoliert das; Style-Version im Profil gepinnt |
| Ohne Netz keine POIs | App wirkt beim Pendeln leer | bewusst; eigene Orte tragen, Offline-Pakete sind Plan 1 |
| Zwei Geräte ohne Sync | parallele Stände | bewusst: Export/Import; Sync ist M4 |

## 12. Übernahme in Plan 1

Die Vorstufe erledigt vorab, was Plan 1 in M0/M1 ohnehin braucht:

- Monorepo, Brand-Konfiguration, DE/EN-Gerüst, Provider-Profil, gebündelte Styles/Sprites.
- Ortsmodell mit stabiler ID, Provenance und `visibility` – Grundlage für M1/M2.
- Lokale Speicherschicht mit Migrationen – Grundlage für Offline und Sync.
- POI-Tap und Suche hinter `PoiSource`/`SearchProvider` – in Plan 1 wird nur der Adapter gegen den kanonischen Index getauscht, die Detailansicht bleibt.
- Mangrove-**Lesepfad** inklusive Attribution und Cache – spart den halben Review-Aufwand aus M1.
- Export/Import – Grundlage für Backup und Datenportabilität.

Nicht übernommen: Routing, Navigation, eigener POI-Bestand, Moderation, Konten, Öffentlichkeit.

## 13. Offene Punkte

| Punkt | Warum jetzt |
|---|---|
| `osm_id` im POI-Layer | prüfen, ob OpenFreeMap-Liberty ihn mitliefert; sonst nur Name/Klasse als Herkunft |
| Kategoriefilter im Style | Layer-IDs und `class`-Werte je Style dokumentieren, sonst Filter erst mit eigenem POI-Layer |
| CORS-Verhalten von Mangrove-API und Photon | entscheidet, ob P2 ohne Proxy geht |
| Anzeigename der App | Bundle-/Domain-neutral wählen, Brand bleibt Konfiguration |
| Mangrove-Endpunkte und Rate-Limits | vor P2 gegen die echte API prüfen |
| Kategorie-Liste (~80 Einträge) | Vorstufe der 120er-Taxonomie aus Plan 1 |
| Lokaler Suchindex für Kategorien | Live-Suche über Photon/Overpass ist langsam und unzuverlässig. CoMaps-Niveau braucht einen vorab gebauten Index: regionaler Cache (10–50 MB je Region) vs. Deutschland-Paket (150–400 MB kompakt) vs. eigener Generator/Offline-Extrakt. |
| Regionale Cache-Pakete | Bundesland oder ~100-km-Umkreis, binär in IndexedDB, alte Pakete verwerfen – Abdeckung, Updatepfad und Eviction-Regeln festlegen. |
| Overpass als Laufzeitquelle | Öffentliche Instanzen sind überlastet und werden nicht als Standard eingetragen. **To do:** vertrauenswürdigen Overpass-Server/API festlegen und in `OverpassCategorySearch` eintragen; bis dahin nutzt die Suche nur vorberechnete Regionen bzw. Photon. |
| Öffentliche POIs anlegen | **Entschieden (P5):** Ein neuer Ort wird lokal als eigener Ort gespeichert und als **OSM-Notiz** vorgeschlagen (Editor: „Speichern und vorschlagen"). Ein kanonischer Bestand mit `source = app` bleibt Plan 1, M2. Siehe README „POI-Meldungen". |
| Änderungen melden | **Entschieden (P5):** append-only als `PoiReport` in der App, Versand als OSM-Notiz mit Vorschau, Statusabruf und manuellem Wiederholen; anonym oder mit OSM-Konto. Die Server-Fassung (`place_edits` mit Bestätigungsstufen) übernimmt später dieselben Felder. Siehe README und `docs/entscheidungen.md`. |
| OSM-Anmeldung | **Gebaut, abgeschaltet.** OAuth 2.0 mit PKCE (S256), öffentlicher Client, Scope `write_notes read_prefs`. **To do:** Anwendung bei OSM registrieren und `OSM_CLIENT_ID`/`OSM_REDIRECT_URI` in den Bau geben – erst dann gibt es eine Redirect-URI. |
| Android-Zeitpunkt | hängt davon ab, ob Web im Alltag reicht |
