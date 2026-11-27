# Karte – private Karten-App

Vorstufe zur großen Karten-App (`docs/plan-full.md`): Orte antippen, merken,
Notizen und eigene Sterne vergeben, Bewertungen aus Mangrove lesen und – auf
Knopfdruck – selbst welche veröffentlichen.
Kein eigener Server, kein Konto; veröffentlicht wird nur ausdrücklich und
signiert.

Entscheidungen und Abweichungen vom Plan: [`docs/entscheidungen.md`](docs/entscheidungen.md).

## Starten

```bash
cd apps/app
flutter pub get
flutter run -d chrome          # Entwicklung, ohne Start-Cache

cd ../..
node tools/web/build.js        # Auslieferung nach apps/app/build/web
node tools/serve.js apps/app/build/web 8099
```

Flutter SDK ≥ 3.44 (getestet mit 3.50.1) und Chrome oder Edge.

## Aufbau

```
apps/app                     Flutter-Client (Web)
  lib/src/map                Karte, Ebenen, POI-Tap
  lib/src/places             Editor und Detail-Sheets
  lib/src/search             Photon-Adapter (SearchProvider)
  lib/src/poi                Nominatim-Adapter (PoiDetailsSource)
  lib/src/wiki               Wikipedia-Adapter (WikiSource)
  lib/src/reviews            Mangrove lesen, veröffentlichen, Schlüsselablage
  lib/src/storage            lokale Ablage (PlaceStore), Profil, Sicherungsdatei
packages/core                Modelle und Schnittstellen, Flutter-frei
  lib/src/model              Place, PlaceList, Review, ProviderProfile, Kategorien
  lib/src/repo               PlaceStore, ReviewSource, ReviewPublisher, SearchProvider
tools/serve.js               statischer Testserver
tools/web                    Bau für die Auslieferung, Start-Cache, Prüfung
tools/pois                   Export der vorberechneten Kategorie-Dateien
docs                         Pläne und Entscheidungen
```

Regel: `packages/core` ist Flutter-frei und macht keine HTTP-Aufrufe; URLs
stehen dort nur als Daten (Geo-URI, `osmUrl`, Artikel-Link). Jede Außenwelt
steckt hinter einer Schnittstelle und wird in `apps/app` implementiert.

## Offline und Installation

Der Start läuft aus dem Cache (`apps/app/web/sw.js`): ohne Netz öffnet die App,
Karte, Kacheln, Suche und Bewertungen brauchen weiterhin eine Verbindung.
Registriert wird in `web/index.html`; die Dateiliste kommt aus
`precache_manifest.json`, das Flutter beim Bauen schreibt.

- **Im Start-Cache** (≈ 4,8 MB): `index.html`, Bootstrap, das kompilierte Dart,
  Schriften, Icons, Manifest, Provider-Profil.
- **Nicht im Start-Cache:** CanvasKit (6–18 MB, je nach Browser; holt der erste
  Start selbst), die vorberechneten POI-Kategorien und Lizenztexte. Sie werden
  beim ersten Zugriff abgelegt und dann aus dem Cache bedient.
- **Fassung:** Der Hash der Start-Cache-Einträge ergibt den Cache-Namen – ein
  neuer POI-Stand benennt die Shell nicht um. Ändert sie sich, wird im
  Hintergrund neu gefüllt; die laufende und die vorige Fassung bleiben liegen
  (eine offene Seite lädt daraus nach), ältere werden gelöscht.
- **Entwicklung:** `flutter run` liefert kein `precache_manifest.json`; der
  Worker meldet sich dann selbst ab, damit kein alter Cache die frische Fassung
  überdeckt. Die Meldung im Log ist erwartet.

Der Bau dafür ist `node tools/web/build.js` (Repo-Wurzel): `--web-content-hash`
für die Dateiliste und `--no-web-resources-cdn`, damit CanvasKit im Bau liegt
statt von gstatic zu kommen. Ein direktes `flutter build web` baut ohne
Start-Cache.

**Ausliefern.** Der Server muss den Start begünstigen, nicht verhindern:

| Datei | `Cache-Control` |
|---|---|
| `index.html`, `flutter_bootstrap.js`, `sw.js`, `precache_manifest.json`, `version.json` | `no-cache` (Revalidierung) |
| `main.dart.*.js`, `assets/**` mit Hash | `max-age=31536000, immutable` |
| `canvaskit/**`, `pois/**`, Icons, `manifest.json` | nicht `immutable`, z. B. `max-age=3600` |

`no-store` (wie in `tools/serve.js`) geht auch, kostet aber bei jedem Start die
erneute Übertragung.

**Prüfen.** DevTools → Application → Service Workers (aktiv), dann Network →
Offline und neu laden. Auf dem iPhone: „Zum Home-Bildschirm", Flugmodus, App
vom Home-Bildschirm starten. Erwartet: die App öffnet, die Karte bleibt ohne
Kacheln, gespeicherte Orte und Notizen sind da.

**Grenzen.** Kacheln sind bewusst nicht im Cache (siehe Plan). Safari räumt
Speicher unter Druck; eine installierte Web-App ist von der 7-Tage-Regel
ausgenommen, nicht aber von Eviction. Deshalb bleibt Export/Import nötig (P3).

## Stand

| Stufe | Inhalt | Stand |
|---|---|---|
| P0 | Karte, Profil, POIs aus dem Basemap-Style, Standort, Kartenmitte | fertig |
| P1 | Orte anlegen/bearbeiten/löschen, Kategorien, Notizen, eigene Sterne, lokale Suche, Ordner | fertig |
| P2 | POI-Tap mit Detail, Photon-Suche mit Pins und bleibender Trefferliste, Mangrove lesen | fertig |
| P3 | Export/Import, PWA-Offline-Shell | Offline-Shell fertig, Export/Import offen |
| P4 | Veröffentlichen: eigener ES256-Schlüssel, Signieren, Einreichen, Ändern, Löschen, Sicherungsdatei; Android-Target | Veröffentlichen fertig, Android offen |

## Abhängigkeiten von anderen Servern

Die App hat kein eigenes Backend. Alles, was sie von außen holt, geht direkt
aus dem Browser an öffentliche Dienste: kein Konto, keine Kennung, keine
Analyse. Sichtbar ist für die Dienste die IP des Geräts, bei Mangrove zusätzlich
die signierte Bewertung.

| Dienst | Adresse | Zweck in der App | Ohne Netz oder bei Ausfall | Lizenz/Bedingung |
|---|---|---|---|---|
| OpenFreeMap (Style und Vektorkacheln) | `https://tiles.openfreemap.org/styles/liberty` | Basiskarte, Straßen, Gebäude, POI-Ebene, Beschriftung | keine Karte; gespeicherte Orte und der eigene Standort bleiben als Flutter-Ebene sichtbar | frei, ohne Key; Daten ODbL |
| MapLibre GL JS | `https://unpkg.com/maplibre-gl@6.16.0/…` | Kartenbibliothek für das Web-Plugin (wird beim Start nachgeladen) | keine Karte | BSD-3; CDN von unpkg |
| Photon | `https://photon.komoot.io/api/` | Adress- und POI-Suche, Ortsauflösung („Apotheke Linden"), Tippfehler-Varianten | Suche nicht verfügbar; lokale Orte und Kategorien bleiben | OSM-Daten, ODbL; öffentlich, ohne Key |
| Nominatim | `https://nominatim.openstreetmap.org` | Details zum POI: Adresse, Website, Telefon, Öffnungszeiten, Betreiber, Barrierefreiheit | Info-Block bleibt leer | OSM-Daten, ODbL; eine Anfrage pro Sekunde |
| Overpass API | `https://overpass-api.de/api/interpreter`, `https://overpass.kumi.systems/api/interpreter`, `https://overpass.private.coffee/api/interpreter`, `https://maps.mail.ru/osm/tools/overpass/api/interpreter` | Kategoriensuche als Rückfall, wenn keine vorberechnete Region passt oder noch keine geladen ist | Kategoriensuche entfällt | OSM-Daten, ODbL |
| Wikipedia | `https://<sprache>.wikipedia.org/w/api.php`, Bilder von `upload.wikimedia.org` | Slideshow der drei besten Artikel (Einleitung, Bild), per „Weitere laden" bis zehn; Geosuche mit wachsendem Umkreis (bis 10 km) plus Namenssuche für Ketten (beide in den Einstellungen schaltbar); Sprache folgt der Oberfläche (de/en) | Abschnitt entfällt | CC BY-SA |
| Mangrove Reviews | `https://api.mangrove.reviews` | Bewertungen lesen, Kurzfassung für Pins, eigene Bewertung signiert veröffentlichen, ändern, löschen | Bewertungen fehlen; Veröffentlichen nicht möglich | CC BY 4.0, je Eintrag auch CC BY-SA 4.0 oder 3.0 |
| OpenStreetMap | `https://www.openstreetmap.org` | nur der Link im Info-Block, keine Anfrage | – | ODbL |

Nicht extern: App-Shell und Kategoriedateien liegen auf demselben Host
(`pois/<region>/<kategorie>.json`, Service Worker). Der Signaturschlüssel
bleibt auf dem Gerät; Mangrove bekommt nur die signierte Bewertung.

Attribution wird aus dem Provider-Profil bzw. je Bewertung angezeigt.

## Prüfen

```bash
cd packages/core && dart pub get && dart analyze && dart test
cd apps/app && flutter pub get && dart analyze && flutter test

# Start-Cache: Worker-Logik ohne Browser, Bau prüfen
node --test tools/web/sw.test.js
node tools/web/build.js
```

`?demo=1` legt beim Start einen Beispielort an, damit sich die eigene Ebene
ohne Klick prüfen lässt. `?demo=1` bei leerer Datenbank, sonst passiert nichts.
`?at=52.37,9.73` setzt den Kartenausschnitt, `?q=Apotheke%20Linden` startet
eine Suche. `?places=1` öffnet „Meine Orte" direkt – praktisch zum Prüfen der
Ordner.
