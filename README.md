# Karte – private Karten-App

**Produktion:** <https://marius9189.github.io/open_maps/>  
**Vorschau:** <https://marius9189.github.io/open_maps/preview/>

Orte antippen, merken, Notizen und eigene Sterne vergeben, Bewertungen aus
Mangrove lesen und – auf Knopfdruck – selbst welche veröffentlichen.
Korrekturen und neue Orte gehen als Notiz an OpenStreetMap; die App führt dazu
ihr eigenes Journal.
Kein eigener Server, kein Konto bei uns; wer will, verknüpft sein
OpenStreetMap-Konto, anonym melden geht immer.

Entscheidungen und Begründungen: [`docs/entscheidungen.md`](docs/entscheidungen.md).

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
  lib/src/config             Adressen der Dienste (Services)
  lib/src/reports            OSM-Notizen, Meldungsjournal, Melde-Blatt
  lib/src/osm                OAuth-Anmeldung (abgeschaltet, siehe unten)
  lib/src/wiki               Wikipedia-Adapter (WikiSource)
  lib/src/reviews            Mangrove lesen, veröffentlichen, Schlüsselablage
  lib/src/sync               WebDAV-Abgleich (nur native Bauten)
  lib/src/storage            lokale Ablage (PlaceStore), Profil, Sicherungsdatei
packages/core                Modelle und Schnittstellen, Flutter-frei
  lib/src/model              Place, PlaceList, PoiReport, Review, ProviderProfile, Kategorien
  lib/src/report             Notiztext für OSM-Meldungen (reine Funktion)
  lib/src/oauth              PKCE für OAuth 2.0
  lib/src/repo               PlaceStore, ReviewSource, ReviewPublisher, SearchProvider
tools/serve.js               statischer Testserver
tools/web                    Bau für die Auslieferung, Start-Cache, Prüfung
tools/pois                   Export der vorberechneten Kategorie-Dateien
docs                         Entscheidungen und Begründungen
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

**Auf GitHub Pages.** `.github/workflows/web.yml` baut bei jedem Push auf
`master` die Produktion nach <https://marius9189.github.io/open_maps/> und bei
jedem Push auf `preview` zusätzlich die Vorschau nach
<https://marius9189.github.io/open_maps/preview/>. Beide Stände landen in einer
Auslieferung: ein Preview-Push nimmt `master` mit, ein `master`-Push lässt die
Vorschau stehen. Ein manueller Lauf („Run workflow") auf einem beliebigen
Branch baut genau diesen Branch als Vorschau und `master` daneben – so lässt
sich eine Funktion testen, bevor sie nach `preview` oder `master` wandert.
Der Workflow ruft `tools/web/build.js --base-href …` auf – ohne den Schalter
sucht die App ihre Dateien in der Wurzel.

**Branch-Ablauf.** Feature-Branch → PR nach `preview`, dort auf der
Vorschau-Adresse testen; danach `preview` → `master`. Den Branch einmal
anlegen und pushen:

```bash
git switch -c preview
git push -u origin preview
```

**Vorschau und Produktion teilen sich die Herkunft, nicht die Daten.** Der
Preview-Bau setzt `--dart-define=OPEN_MAPS_DB=open_maps_preview.db`; die
IndexedDB-Ablage heißt dort anders. Die Service-Worker-Caches tragen den Pfad
im Namen (`open-maps` bzw. `open-maps-preview`). Ein Wechsel der URL bringt
trotzdem keine Daten mit: vor einem Umzug exportieren und dort importieren.

Pages für ein privates Repo gäbe es nur mit Pro, deshalb ist das Repo
öffentlich. Einmalig von Hand einschalten: Settings → Pages → Source
„GitHub Actions" – der Workflow kann das nicht selbst, weil `GITHUB_TOKEN`
keine Berechtigung zum Anlegen einer Pages-Site hat (`Resource not accessible
by integration`). Für die Vorschau zusätzlich Settings → Environments →
`github-pages` → Deployment branches: `preview` neben `master` erlauben.
Sonst baut der Workflow die Vorschau, der Deploy-Schritt wird aber von der
Umgebungsregel abgelehnt.

**Prüfen.** DevTools → Application → Service Workers (aktiv), dann Network →
Offline und neu laden. Auf dem iPhone: „Zum Home-Bildschirm", Flugmodus, App
vom Home-Bildschirm starten. Erwartet: die App öffnet, die Karte bleibt ohne
Kacheln, gespeicherte Orte und Notizen sind da.

**Grenzen.** Kacheln sind bewusst nicht im Cache. Safari räumt Speicher unter
Druck; eine installierte Web-App ist von der 7-Tage-Regel ausgenommen, nicht
aber von Eviction. Deshalb bleibt Export/Import nötig.

## Umfang

- **Karte:** OpenFreeMap-Style mit POI-Ebene, Standort, Norden-Knopf, eigener
  Kartenstil; Hausnummern ab Zoom 17, Bewertungspunkte ab Zoom 12/17.
- **Orte:** anlegen, bearbeiten, löschen (Grabstein), Kategorien, Notizen,
  eigene Sterne, Ordner, „Besucht", „Meine Bewertungen", ausblenden.
- **Suche:** Photon mit Pins und bleibender Trefferliste, Bewertungszahlen,
  Adressen über `/structured`; Kategoriensuche aus vorberechneten Kacheln
  (Deutschland), sonst Photon, optional Overpass; Suche im sichtbaren
  Kartenausschnitt.
- **Bewertungen:** Mangrove lesen; eigene Bewertung privat speichern und
  signiert veröffentlichen, ändern, löschen; Bilder; eigene Bewertungen vom
  Server abrufen.
- **Daten:** Export und Import als JSON, wahlweise verschlüsselt, mit oder ohne
  Mangrove-ID.
- **OSM-Meldungen:** Notiz, Journal, Statusabruf; OSM-Konto optional und im
  Web-Bau abgeschaltet.
- **Offline:** PWA-Start-Cache; Kacheln, Suche und Bewertungen brauchen Netz.
- **Abgleich:** WebDAV in nativen Bauten; der Web-Bau liefert Export/Import.

## Abgleich über WebDAV

In nativen Bauten (`syncSupported = !kIsWeb`) gleicht die App Orte, Listen,
Meldungen und Einstellungen über ein eigenes WebDAV-Ziel ab: eine
verschlüsselte Datei `sync.enc`, je Eintrag feldweise zusammengeführt,
Konflikte per Dialog. Zugangsdaten bleiben auf dem Gerät, die Sync-Passphrase
liegt nur im Arbeitsspeicher. Im Web-Bau fehlt der Abschnitt, weil CORS den
WebDAV-Zugriff blockt; dort bleiben Export und Import der Weg. Das Repo baut
den Web-Client.

## Abhängigkeiten von anderen Servern

Die App hat kein eigenes Backend. Alles, was sie von außen holt, geht direkt
aus dem Browser an öffentliche Dienste: kein Konto, keine Kennung, keine
Analyse. Sichtbar ist für die Dienste die IP des Geräts, bei Mangrove zusätzlich
die signierte Bewertung.

| Dienst | Adresse | Zweck in der App | Ohne Netz oder bei Ausfall | Lizenz/Bedingung |
|---|---|---|---|---|
| OpenFreeMap (Style und Vektorkacheln) | `https://tiles.openfreemap.org/styles/liberty` | Basiskarte, Straßen, Gebäude, POI-Ebene, Beschriftung | keine Karte; gespeicherte Orte und der eigene Standort bleiben als Flutter-Ebene sichtbar | frei, ohne Key; Daten ODbL |
| MapLibre GL JS | `https://unpkg.com/maplibre-gl@6.16.0/…` | Kartenbibliothek für das Web-Plugin (wird beim Start nachgeladen) | keine Karte | BSD-3; CDN von unpkg |
| Photon | `https://photon.komoot.io/` (`/api/`, `/reverse`) | Adress- und POI-Suche, Ortsauflösung („Apotheke Linden"), Tippfehler-Varianten, weltweite Kategoriensuche über `include` (höchstens 50 benannte POIs) | Suche nicht verfügbar; lokale Orte und Kategorien bleiben | OSM-Daten, ODbL; öffentlich, ohne Key |
| Nominatim | `https://nominatim.openstreetmap.org` | Details zum POI: Adresse, Website, Telefon, Öffnungszeiten, Betreiber, Barrierefreiheit | Info-Block bleibt leer | OSM-Daten, ODbL; eine Anfrage pro Sekunde |
| Overpass API | kein Standard-Endpunkt (bewusst offen); eigene Endpunkte über `OVERPASS_ENDPOINTS` | Kategoriensuche als optionaler Rückfall, wenn eine vorberechnete Region fehlt; ohne Endpunkt übernimmt Photon | Photon-Kategoriensuche übernimmt | OSM-Daten, ODbL |
| Wikipedia | `https://<sprache>.wikipedia.org/w/api.php`, Bilder von `upload.wikimedia.org` | Liste der drei besten Artikel (Einleitung, ein- und ausklappbar, Bild), über „Weitere Artikel" bis zehn und über „Weniger anzeigen" zurück auf drei; Geosuche mit wachsendem Umkreis (bis 10 km) plus Namenssuche für Ketten (beide in den Einstellungen schaltbar); Sprache folgt der Oberfläche (de/en) | Abschnitt entfällt | CC BY-SA |
| Mangrove Reviews | `https://api.mangrove.reviews` | Bewertungen lesen, Kurzfassung für Pins, eigene Bewertung signiert veröffentlichen, ändern, löschen | Bewertungen fehlen; Veröffentlichen nicht möglich | je Eintrag CC BY 4.0, CC BY-SA 4.0 oder 3.0; eigene Bewertungen CC BY-SA 4.0 |
| OpenStreetMap (Notes) | `https://api.openstreetmap.org/api/0.6/notes` | Meldungen: Korrektur an einem POI oder neuer Ort geht als Notiz raus; Stand und Kommentare werden gelesen | Meldungen bleiben als Entwurf/fehlgeschlagen liegen und lassen sich später senden | ODbL; anonym erlaubt, außer IP-Sperre und ModerationZone |
| OpenStreetMap (Anmeldung) | `https://www.openstreetmap.org/oauth2/…` | optional: Notiz unter dem eigenen OSM-Namen, Antworten per E-Mail, Kommentare | Anmeldung nicht verfügbar; anonyme Meldungen bleiben | OAuth 2.0 mit PKCE, Scope `write_notes read_prefs` |

Nicht extern: App-Shell und Kategorie-Kacheln liegen auf demselben Host
(`pois/<region>/tiles/<x>/<y>/<kategorie>.json`, Service Worker). Der
Signaturschlüssel bleibt auf dem Gerät; Mangrove bekommt nur die signierte
Bewertung.

Attribution wird aus dem Provider-Profil bzw. je Bewertung angezeigt.

### Adressen austauschen

Alle fremden Dienste stehen an zwei Stellen: `apps/app/lib/src/config/services.dart` (Photon, Nominatim, Wikipedia-Hostmuster, Mangrove) und `apps/app/lib/src/osm/osm_endpoints.dart` (OSM-Website, API, OAuth, Notiz- und Editor-Links). Adapter bekommen diese Werte, statt ihre Hosts selbst zu kennen; `packages/core` bleibt URL-frei.

Ohne Angabe läuft alles gegen Produktion. Beim Bauen umschaltbar:

| Angabe | Wirkung |
|---|---|
| `PHOTON_BASE` | Photon, z. B. ein eigener Spiegel |
| `NOMINATIM_BASE` | Nominatim |
| `WIKIPEDIA_HOST` | Hostmuster der Wikipedia, `{lang}` wird ersetzt (Standard `{lang}.wikipedia.org`) |
| `MANGROVE_BASE` | Mangrove-API |
| `OSM_HOST` | OSM-Website, API und OAuth gemeinsam auf einen eigenen Host |
| `OSM_PRODUCTION` | OSM auf Produktion (`true`); ohne Angabe gilt der Testserver |
| `OVERPASS_ENDPOINTS` | Kommagetrennte Overpass-Endpunkte für den Rückfall |

**OSM: Vorschau auf dem Testserver, Produktion auf Produktion.**
Der Pages-Workflow setzt für den `master`-Bau `--dart-define=OSM_PRODUCTION=true`
und lässt ihn beim `preview`-Bau weg; die Vorschau spricht damit
`master.apis.dev.openstreetmap.org` an, die Produktion
`www.openstreetmap.org`/`api.openstreetmap.org`. Lokal gilt weiterhin der
Testserver, bis man den Schalter selbst setzt. Für die Anmeldung müssen
Client-ID und Redirect-URI zur jeweiligen Umgebung gehören. Was gerade gilt,
steht in der App unter Einstellungen → App → Externe Dienste.

Dort lassen sich die Adressen auch **zur Laufzeit ändern**: pro Quelle
(einschließlich Kartenstil) „Adresse ändern", die neue Adresse wird vor der
Übernahme mit einem Leseaufruf geprüft und erst bei Erfolg gespeichert;
„Voreinstellung laden" holt den Stand des Baus zurück. Erlaubt sind `https`
und `http` nur für `localhost`. Ein Wechsel des OSM-Servers meldet nach
Rückfrage ab, weil das Token zum alten Server gehört. Die Angaben wandern in
Export und Import mit. Ohne eigene Adresse gelten weiter die Werte aus der
Tabelle.

**Gegen den Dev-Server testen** (eigene Datenbank, nichts landet auf openstreetmap.org) – das ist zurzeit der Standard, es braucht also keine Angabe:

1. Konto auf <https://master.apis.dev.openstreetmap.org> anlegen.
2. Dort unter „OAuth 2 applications" eine Anwendung registrieren – nicht vertraulich, Scopes `write_notes read_prefs`, Redirect-URI `http://127.0.0.1:8099/`.
3. Bauen mit `--dart-define=OSM_CLIENT_ID=…` und `OSM_REDIRECT_URI=http://127.0.0.1:8099/`; der Host ist bereits der Testserver.
4. Notizen, Statusabruf, Notiz- und Editor-Link zeigen dann auf den Dev-Server. Die Datenbank dort wird gelegentlich zurückgesetzt – nicht als Ablage missbrauchen.

## POI-Meldungen

Korrekturen und neue Orte gehen als **OSM-Notiz** raus; die App führt ein
lokales Journal darüber.

- **Korrektur:** Ortsblatt → Drei-Punkte-Knopf neben dem Lesezeichen →
  „Korrektur vorschlagen" → Typ (geschlossen,
  umgezogen, Öffnungszeiten, Name, Adresse, doppelt, sonstiges) → Angabe und
  optionaler Hinweis → Vorschau → senden.
- **Direkt in OSM bearbeiten:** Ist Art und Kennung des Objekts bekannt (der
  Info-Block löst sie über Nominatim auf, auch wenn die Kachel nur eine Zahl
  liefert), steht „In OSM bearbeiten" im selben Menü neben „Korrektur
  vorschlagen". Der Link
  öffnet den iD-Editor auf genau diesem Objekt; ein OSM-Konto braucht es erst
  beim Speichern. Der Weg über die Notiz bleibt für alle ohne Konto.
- **Neuer Ort:** im Editor „An OSM vorschlagen …", oder im Ortsblatt
  „Bei OSM vorschlagen". Adresse, Website, Telefon und Öffnungszeiten fragt
  schon der Editor ab („Weitere Angaben (optional)") und behält sie am Ort;
  die Meldung legt sie vor. Der Ort ist sofort lokal gespeichert; die Meldung ist
  ein eigener, ausdrücklicher Schritt: Im nächsten Blatt stehen Name und
  Kategorie, dazu optional Adresse, Website, Telefon und Öffnungszeiten, darunter
  die Vorschau – gesendet wird erst mit „An OpenStreetMap senden". Der Knopf
  erscheint nur, wenn der Ort keine OSM-Herkunft hat – ein Treffer aus der Suche
  existiert dort bereits, und ein über die Dublettenregel gefundener Datensatz
  wird nicht erneut gemeldet.
- **Öffentlich und nicht zurücknehmbar.** Der Hinweis steht über dem
  Senden-Knopf, nicht in einem zweiten Dialog. Scheitert der Versand oder
  antwortet OSM mit 429, bleibt der Text erhalten und lässt sich von Hand
  erneut senden – es gibt keinen Hintergrundversand.
- **Journal:** Einstellungen → OpenStreetMap → „Meine OSM-Meldungen": Datum, Typ, Stand (Entwurf,
  offen, bei OSM geschlossen, nicht gesendet), letzter Kommentar, „Notiz
  öffnen", „Senden". Beim Öffnen wird nur geholt, was älter als eine Stunde
  ist; „Status prüfen" fragt alles frisch. Die Abfragen laufen parallel, und
  ohne Änderung wird nichts gemeldet – sonst lüde jedes Öffnen die Karte neu.
- **Eigene Orte ausblenden:** Ein gemeldeter Ort ist ein normaler eigener Ort
  und erscheint in Suche und Karte – petrolfarben statt amber, in der Suche mit
  dem Zusatz „Vorschlag". `hiddenOnMap` nimmt ihn einzeln von Karte und Suche
  wieder weg; „Meine Orte" und die Meldungsliste behalten ihn. Der Menü-Eintrag
  „Auf Karte ausblenden" im Ortsblatt und der Schalter in der Meldungsliste
  tun das.

Alles davon steht im Datenexport: Orte samt `hiddenOnMap`, die Meldungen mit
Notiz und Stand, der Schalter „Nie mehr fragen" und der zuletzt verknüpfte
OSM-Name. Das Token nicht.

## OpenStreetMap-Konto (abgeschaltet)

Die Anmeldung ist optional; anonym melden geht immer. Vor einer anonymen
Meldung fragt die App einmal, ob man sich vorher anmelden möchte – mit
„Nie mehr fragen" als Häkchen; der Schalter in den Einstellungen holt die
Frage zurück.

**In diesem Bau ist die Anmeldung aus**, weil es noch keine registrierte
Redirect-URI gibt. Der Abschnitt in den Einstellungen erklärt das; ohne
Konfiguration erscheint kein Anmeldeknopf. Solange OSM auf dem Testserver
läuft, gehört auch die OAuth-Anwendung dorthin.

Anschalten:

1. Auf <https://www.openstreetmap.org/oauth2/applications> eine Anwendung
   anlegen. **„Confidential application?" nicht anhaken** – der Client ist
   öffentlich, der Schutz ist PKCE. Scopes: `write_notes`, `read_prefs`.
   Redirect-URI exakt eintragen; für lokal zusätzlich
   `http://127.0.0.1:<port>`.
2. Bauen mit beiden Werten; fehlt einer, bleibt der Weg aus:

   ```bash
   node tools/web/build.js \
     --dart-define=OSM_CLIENT_ID=… \
     --dart-define=OSM_REDIRECT_URI=https://…
   ```

3. Rücksprung: `?code=…&state=…` wird in `main()` vor dem ersten Frame
   eingelöst.

Ablauf: PKCE S256, `state` und Verifier liegen bis zum Rücksprung in der
Ablage, das Token danach in IndexedDB – im Web gibt es keinen sicheren
Speicher, „Abmelden" widerruft es bei OSM. Mit Konto erscheint die Notiz unter
dem OSM-Namen, Antworten kommen per E-Mail und sind im Meldungsblatt lesbar.

**Sicherheit.** Kein Client-Secret, `state` geprüft, Scope nur
`write_notes read_prefs`. Das Token wird nie exportiert, nie geloggt und nie
in eine Adresse geschrieben; Notizen *lesen* läuft ohne Token (`least
privilege`), nur das Anlegen trägt es. Der `code` aus dem Rücksprung fliegt
beim Start aus der Adresse, bevor die Karte etwas nachlädt; die
`Referrer-Policy` ist im Dokument festgeschrieben. Ein 401 wirft das Token
weg und lässt die Meldung als Entwurf stehen, statt still anonym zu senden.
Notiz-Links werden vor dem Öffnen geprüft (nur
`https://www.openstreetmap.org/note/<nr>`) – sie können aus einem Import
stammen. Die Geräteposition verlässt die App nicht; in der Notiz steht die
Position des angetippten Ortes. **Grenze:** Web-Speicher ist für XSS lesbar –
das ist der Preis eines Clients ohne Backend; der Widerruf im OSM-Profil
bleibt der Notausgang.

**Tests und lokale Läufe benutzen eine Fake-Konfiguration** (oder gar keine):
`test/osm_auth_test.dart` legt `state` und Verifier selbst ab und beantwortet
Token- und Benutzerabruf mit `MockClient`; `test/osm_notes_test.dart` prüft
Notiztext und Antwortauswertung gegen denselben Mock. Kein Test berührt das
Netz oder braucht einen OAuth-Client.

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
