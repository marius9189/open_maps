# Karte – private Karten-App

Vorstufe zur großen Karten-App (`docs/plan-full.md`): Orte antippen, merken,
Notizen und eigene Sterne vergeben, Bewertungen aus Mangrove lesen und – auf
Knopfdruck – selbst welche veröffentlichen.
Kein eigener Server, kein Konto; veröffentlicht wird nur ausdrücklich und
signiert.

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
docs                         Pläne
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

## Entscheidungen und Abweichungen vom Plan

- **Speicher: sembast (Dokumente) statt drift/SQLite-WASM.** Dokumente statt
  SQL, kein WASM-Setup; gefiltert wird ohnehin im Speicher. Eingebaut ist
  vorerst `sembast_web`, also der Browser; für Android/iOS fehlt noch der
  Wechsel auf `databaseFactoryIo`. Die Schnittstellen `PlaceStore` und
  `SettingsStore` bleiben, ein SQL-Adapter ist später möglich.
- **POIs kommen aus dem Kartenstyle**, nicht aus einer eigenen Datenbank:
  angezeigt und getroffen werden die Style-Layer über `queryRenderedFeatures`
  der Basemap. Die Kategoriensuche liest dagegen vorberechnete Dateien
  (`CategorySearchProvider`, `tools/pois`) mit Overpass als Rückfall. Einen
  `PoiSource`-Adapter für den Kartenstil gibt es noch nicht; er kommt mit dem
  kanonischen Index aus Plan 1.
- **Eigene Bewertungen sind `myRating` + `note` am Ort**, direkt im
  Detail-Sheet über den Mangrove-Bewertungen erfasst (Sterne, Notizfeld,
  „Bewertung speichern") und privat. Ein eigener Knopf darunter
  veröffentlicht Sterne und Notiz signiert bei Mangrove; der private
  Datensatz bleibt davon unberührt. Damit sind `ReviewDraft` und
  `ReviewPublisher` eingelöst.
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
  Drücken (Touch) auf der Karte öffnet den Editor genau an dieser Stelle.
  Die Ereignisse hängen am Dokument,
  weil das Karten-Canvas Flutter-Gesten schluckt (`context_gestures_web.dart`).
  Ein Ziel in einem Eingabefeld ist davon ausgenommen – geprüft über den Pfad
  des Ereignisses und das gerade fokussierte Element, weil Flutter-Web seine
  Felder selbst anlegt. Ohne diese Ausnahme wäre in einem Dialog das
  Kontextmenü des Browsers unterdrückt und damit auch „Einfügen", und ein
  langes Drücken im Feld würde den Ortseditor öffnen. Die Einstellungen laufen
  ausserdem über `_modal` wie jedes andere Blatt, damit `_modalOpen` stimmt.
- **Passphrase-Felder sind für Passwortmanager gedacht:** eigene
  `AutofillGroup` mit `autofillHints` (`password` beziehungsweise
  `newPassword`), keine Rechtschreibhilfe, und ein „Einfügen"-Knopf, der die
  Zwischenablage über `Clipboard.getData` liest und in beide Felder schreibt.
  Der Knopf ist der verlässliche Weg, unabhängig davon, wie zuverlässig das
  Kontextmenü des jeweiligen Browsers in einem Flutter-Feld erscheint.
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
- **Ein neu geöffnetes Blatt ersetzt das vorige im selben Eintrag.** Es gibt
  genau einen `OverlayEntry` für alle Detail-Blätter; ein Wechsel auf einen
  anderen Ort baut ihn neu (`OverlayEntry.markNeedsBuild`), statt ihn zu
  ersetzen. Zwei Einträge im selben Frame brachten Flutters Ebenen durcheinander.
  Dabei wird `didUpdateWidget` **nicht** gerufen – der OverlayEntry-Stand
  überspringt es –, und ohne eigenen Schlüssel behielt die `ListView` ihre
  Kinder: Sterne und Notiz des vorigen Ortes standen im nächsten. Jeder Ort
  bekommt deshalb einen `ObjectKey` für den Blattinhalt; `poi_panel_test.dart`
  prüft beide Wege (mit Schließen und mit direktem Wechsel).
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
  Suche, ohne Rate-Limit. Liegt der Suchmittelpunkt außerhalb der gebauten
  Region, geht die Suche wie bisher über Overpass; neue Regionen sind ein
  Eintrag in `regions.json` plus ein Lauf des Skripts, die kleinste passende
  Box gewinnt.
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

- **Veröffentlichen ohne Konto und ohne Registrierung:** `MangrovePublisher`
  signiert mit einem ES256-Schlüssel (ECDSA P-256) auf dem Gerät und schickt
  den JWT als reinen Text an `POST /submit` – damit bleibt die Anfrage ohne
  CORS-Preflight, es braucht keinen Proxy und keine Client-ID. Der Schlüssel
  liegt als PKCS#8 hinter PBKDF2-HMAC-SHA256 und AES-256-GCM in der Ablage
  (`ReviewIdentityStore`) und wird nur zum Signieren entsperrt; der Umschlag
  ist reines JSON und taugt damit später als Sicherungsdatei. Krypto liegt in
  `packages/core` und rechnet mit pointycastle, damit dieselbe Umsetzung im
  Browser, im Test und später auf Android läuft – nicht über WebCrypto, dessen
  nicht exportierbare Schlüssel in WebKit eigene Fehler haben. `ReviewDraft`
  zählt Sterne; die Mangrove-Skala macht `starsToRating` (1★ = 0, 3★ = 50,
  5★ = 100).
- **Grenzen am Umschlag, nicht nur an der Oberfläche.** Die Passphrase muss
  mindestens 16 Zeichen haben (`IdentityVault.minPassphraseLength`, geprüft im
  Dialog und noch einmal beim Umschließen). Die Rundenzahl aus einer
  eingelesenen Datei wird gegen `minIterations`/`maxIterations` geprüft: darunter
  ist die Ableitung den Angriff nicht mehr wert, darüber hängt sie unbenutzbar
  lange. Nach dem Einlesen wird **neu umgeschlossen** – eigenes Verfahren,
  frisches Salz, eigene Runden – damit eine Fremddatei ihre Parameter nicht
  mitschleppt.
- **Der `kid` wird geprüft, nicht geglaubt.** Er steht neben dem Chiffrat und
  ist damit nicht durch den GCM-Tag gedeckt. Nach dem Entschlüsseln vergleicht
  `open` seine Kennung mit der des Schlüssels dahinter und bricht bei
  Abweichung mit beiden Kennungen in der Meldung ab; die Kennung taugt damit
  wirklich zum Vergleichen zweier Dateien. Auch sonst sagt der Umschlag jetzt,
  woran es lag: falsche Passphrase, unbrauchbare Rundenzahl, beschädigter
  Inhalt und unbrauchbarer Schlüssel sind getrennte Meldungen.
- **Der Schlüssel wird nur auf ausdrückliche Zustimmung ersetzt.** Eine
  Sicherung einzulesen, wenn schon ein Schlüssel liegt, fragt zuerst: warnen,
  den vorhandenen auf Wunsch vorher sichern („Erst sichern"), erst dann
  „Ersetzen und fortfahren". `importBackup` verweigert ohne
  `replaceExisting: true` – dieselbe Unwiederbringlichkeit wie bei `create`,
  an beiden Stellen.
- **Ein `geo:`-Subjekt braucht den Namen:** Mangrove weist ein Subjekt ohne
  `q` ab („Missing required parameter 'q' in geo URI"). `Place.geo` setzt ihn
  aus dem Ortsnamen, deshalb trägt jeder veröffentlichte Ort seinen Namen mit.
- **Der Signaturpfad ist gegen zwei unabhängige Umsetzungen geprüft:** die
  SPKI-Kodierung gegen einen mit Node erzeugten Schlüssel (SPKI- und
  PKCS#8-Bytes stimmen), die Signatur gegen Nodes
  `crypto.verify` – und einmal von Hand gegen die echte API mit dem Testsubjekt
  `geo:0,0`.

- **Eine Skala, eine Formel:** Mangrove rechnet 0–100, ein Stern sind 25
  Punkte ab null. Lesen und Schreiben teilen sich deshalb `ratingToStars` und
  `starsToRating` aus `packages/core` – vorher rechnete der Leseadapter mit
  `/20` und zeigte Bewertungen unter 25 Punkten einen Stern zu niedrig (60
  Punkte sind 3,4 Sterne, nicht 3). `Review.rating` ist dafür ein `double`
  mit Zwischenstufen; die Sterne-Anzeige konnte halbe Sterne ohnehin schon.
- **Zwei getrennte Handlungen, wie im Plan:** „Privat speichern" schreibt
  Sterne und Notiz am Ort und veröffentlicht nichts. „Bei Mangrove
  veröffentlichen" ist ein eigener Knopf: ohne Schlüssel erscheint statt des
  Versands ein Hinweis, der in die Einstellungen führt und daneben auf das
  private Speichern verweist.
- **Der Schlüssel wird in den Einstellungen verwaltet**, nicht im
  Veröffentlichen-Ablauf: anlegen, sichern, wiederherstellen, sperren. Zu
  erreichen über den Knopf auf der Karte und über die Bewertungskarte. Dort
  steht auch die Kennung des Schlüssels – die ersten 8 Byte des SHA-256 über
  den SPKI in Vierergruppen (etwa `4F5F 398F 2E8F A7B4`). Sie ist auch bei
  gesperrtem Schlüssel lesbar, weil sie aus dem `kid` im Umschlag kommt, und
  macht zwei Identitäten unterscheidbar.
- **Die Lizenz ist CC BY 4.0, nicht CC0.** Der Standard lässt genau
  `CC-BY-4.0`, `CC-BY-SA-4.0` und `CC-BY-SA-3.0` zu; ohne Angabe gilt
  CC-BY-4.0. CC0 ist also nicht möglich. Der Zustimmungsdialog nennt das
  vor dem Signieren, und die Bewertung trägt dieselbe Lizenz im Feld
  `metadata.license` – was zugestimmt wurde, steht auch im Datensatz.
- **Der Header braucht `jwk`:** Der Standard verlangt neben `kid` ein `jwk`
  mit `key_ops: ["verify"]` (MUST). Ohne das nahm der Originalserver es
  trotzdem an; ein anderer Mangrove-Server müsste es nicht.
- **Eine Grenze, überall dieselbe:** `opinion` darf höchstens 1000 Zeichen
  haben. Die Notiz der App ist derselbe Text, deshalb steht die Grenze als
  `maxReviewTextLength` in `packages/core` und begrenzt schon die Eingabe –
  im Bewertungsfeld und im Editor. Zusätzlich prüft die App vor dem Senden
  und der Kern noch einmal vor dem Signieren; sonst könnte eine alte, zu
  lange Notiz erst beim Veröffentlichen auffallen.
- **Sicherungsdatei:** `mangrove-id-<datum>.mangrove-id` enthält den
  umhüllten PKCS#8-Schlüssel, den `kid` und das Datum; dieselbe Datei stellt
  die Identität auf einem anderen Gerät wieder her. Sie ist die Wahrheit,
  die Ablage im Browser nur die Bequemlichkeit – Site-Daten können geräumt
  werden. Dateidialog und Download stecken hinter `BackupFiles`, damit der
  Ablauf prüfbar bleibt; der Browser-Anhang selbst ist nicht automatisch
  getestet.
- **Die Sicherung ist Pflicht, bevor etwas rausgeht.** Wer sichern will, tut
  das in den Einstellungen („Jetzt sichern"); erst wenn der Browser den
  Download angenommen hat, setzt `writeBackup` die Marke `backedUpAt` – ein
  abgelehnter Download gilt als keine Sicherung. Ob die Datei danach wirklich
  auf der Platte liegt, kann die App nicht wissen; die Zusage reicht bis zum
  Klick. Fehlt die Marke, erscheint beim Veröffentlichen ein Dialog, der sich
  nicht wegtippen und nicht mit Zurück schließen lässt – erst nach dem
  Herunterladen wird „Weiter" frei. Ein „Abbrechen" überspringt die Sicherung
  nicht, sondern bricht die Veröffentlichung ab; der nächste Versuch verlangt
  sie erneut. Der Schlüssel entsteht so nie unbemerkt ohne Datei. Wo es keinen
  Dateidialog gibt (`backupFilesSupported == false`, heute nur Testläufe und
  ein mögliches Android-Ziel), lässt sich das nicht erzwingen – dann weist ein
  eigener Dialog ausdrücklich darauf hin, statt stillschweigend weiterzumachen.
- **Lizenzhinweise in der App.** Die Einstellungen öffnen `showLicensePage`;
  Flutter sammelt die Lizenztexte aller gebündelten Pakete in `assets/NOTICES`,
  damit die MIT-Pflicht von pointycastle und die der übrigen Abhängigkeiten
  erfüllt sind.

- **Nickname ist Sache der App, nicht des Schlüssels.** Der Name gilt für alle
  Bewertungen und liegt deshalb neben dem Schlüssel in den Einstellungen, nicht
  im Umschlag: er wird bei jeder Veröffentlichung als `metadata.nickname`
  mitgeschickt (höchstens 50 Zeichen, leer heißt weglassen). Ein Profil wäre
  der elegantere Weg – das braucht aber eine DID als Subjekt, und die hat ein
  lokaler Schlüssel nicht; er kommt nur über den Signer. Der
  Zustimmungsdialog nennt deshalb vor jedem Einreichen den Namen, der
  mitgeht, oder sagt, dass die Herkunft der App dort steht.

- **Ein POI lässt sich unter den Bewertungen merken und wieder entfernen.** Der
  Knopf steht dort, weil man nach dem Bewerten nicht mehr nach oben scrollen
  will; er wird zu „Ort entfernen", sobald der POI gespeichert ist, und bleibt
  im Blatt stehen (früher schloss „Merken" das Blatt). Ob ein POI gespeichert
  ist, findet das Blatt über `sourceRef`, sonst über die Duplikatregel (25 m,
  gleicher Name); eine private Bewertung speichert den Ort ebenfalls. Entfernen
  ist ein Tombstone (`deletedAt`), keine Löschung – so bleibt ein späterer Sync
  möglich; die Bewertung bei Mangrove rührt es nicht an.
- **Die private und die veröffentlichte Bewertung sind getrennt.** Oben steht
  die private Bewertung am Ort (`myRating`, `note`), unten die eigene Bewertung
  bei Mangrove mit eigenen Sternen und eigenem Text. Beim ersten
  Veröffentlichen ist die öffentliche Fassung mit der privaten vorbelegt;
  danach gehen beide Wege auseinander, ohne dass einer den anderen
  überschreibt. Die öffentliche Fassung liegt in `PublishedReviewStore` unter
  `mangrove.published`, nach Subjekt geordnet, und trägt die Kennung der
  Bewertung (den dritten Teil ihres JWT).
- **Ändern und Löschen** laufen über `urn:maresi:<Kennung>` mit demselben
  Schlüssel: `action: "edit"` nennt immer die **ursprüngliche** Bewertung, nie
  eine frühere Änderung, `action: "delete"` entfernt sie. Eine gelöschte
  Bewertung lässt sich nicht mehr ändern; eine neue Bewertung desselben Ortes
  ist ein neuer Eintrag mit eigener Kennung (die `iat` unterscheidet ihn, es ist
  nicht dieselbe Signatur). Nach jedem Schreiben verwerfen die Quellen ihren
  Zwischenspeicher für dieses Subjekt und die sichtbaren Listen holen neu
  (`reviewWritten()`), sonst stünde dort minutenlang die Fassung von vorher.
- **Der ganze Weg ist gegen die echte API geprüft:** veröffentlichen, ändern,
  löschen — je Status 200, und die Bewertung verschwand danach aus der Liste
  des Subjekts. Hinterlassen hat das nur einen Löschvermerk (keine Bewertung,
  damit in keiner Liste sichtbar).

- **Sprache und Ort-anlegen sitzen in den Einstellungen, nicht auf der Karte.**
  Der Sprachknopf (DE/EN) ist weg; die Sprache wählt man in den Einstellungen
  aus drei Möglichkeiten – Systemsprache, Deutsch, English (die Sprachnamen
  selbst bleiben unübersetzt). Der Plus-Knopf für einen Ort in der Kartenmitte
  ist ebenfalls weg: Rechtsklick beziehungsweise langes Drücken leisten
  dasselbe. Damit bleiben auf der Karte nur Einstellungen, Meine Orte und
  Standort.
- **Die Karte bekommt keine Gesten, die der Oberfläche gelten.** Die Karte ist
  ein HTML-Element unter der Flutter-Ebene; ohne Riegel bewegt sie sich beim
  Scrollen in einem Blatt oder Dialog mit. Ein `PointerInterceptor` je Blatt
  wurde dabei mehrfach vergessen, deshalb steht der Riegel jetzt zentral: ein
  `NavigatorObserver` (`apps/app/lib/src/map/map_pointer.dart`) schaltet die
  Karte per `pointer-events: none` ab, solange eine Route über ihr liegt – die
  eigenen Bedienelemente der Karte eingeschlossen, die sich per CSS selbst
  wieder anschalten. Gilt damit für jedes Blatt und jeden Dialog, auch für
  später hinzugefügte; die Regeln für neue Oberflächen stehen in `AGENTS.md`.
- **Ein `await`-Fehler braucht einen Ort, der ihn zeigt.** Das Löschen holte die
  Passphrase nie: griff der Code auf den gesperrten Schlüssel zu, geschah das
  **außerhalb** des `try` von `_run` – ein unbehandelter Fehler in einem
  Callback, also ohne Meldung und ohne Wirkung. Jetzt entsperren beide Wege über
  dieselbe Stelle (`_ensureUnlocked`), und der Zugriff auf den Schlüssel steht
  im `try`. Wer einen Schreibweg ergänzt: derselbe Weg.
- **Veröffentlichen und Löschen wirken bei Mangrove sofort.** Gemessen am  2026-11-26 gegen die echte API, mit einem Wegwerfschlüssel auf dem Testsubjekt
  `geo:0,0?q=Test&u=100`: eine Sekunde nach dem Einreichen stand die Bewertung
  in der Liste **und** der Durchschnitt des Subjekts war von 8 auf 9 gestiegen;
  zwei Sekunden nach dem Löschen war sie aus der Liste verschwunden und der
  Durchschnitt wieder bei 8. Es gibt also keine Wartezeit zu überbrücken – die
  App verwirft nach einem Schreiben nur den Zwischenspeicher und holt den
  neuen Stand. Eine Angabe wie „kann ein paar Minuten dauern" wäre falsch und
  steht deshalb nicht in den Dialogen. Was länger braucht, sind fremde Clients
  mit eigenem Cache, nicht Mangrove.
- **Bearbeiten ist ein eigener Schritt.** Eine veröffentlichte Bewertung ist im
  Ortsblatt zu sehen, nicht zu ändern: die Sterne zeigen die abgegebene
  Bewertung in Gold, sind aber nicht anzutippen, und der Text steht in einem
  grauen Kasten mit Schloss und der Überschrift „Vorschau" – bewusst kein
  Eingabefeld. Erst „Bearbeiten" macht beides wieder änderbar, dann erscheinen
  „Änderungen veröffentlichen" und „Abbrechen"; Abbrechen stellt genau den
  veröffentlichten Stand wieder her. Eine **neue** Bewertung (noch keine oder
  eine gelöschte) ist sofort offen – dort gibt es nichts zu bearbeiten.
- **„Meine Orte" trennt private von veröffentlichten Bewertungen.** Statt eines
  Ordners „Meine Bewertungen" gibt es zwei: **Private Bewertungen** sind Orte mit
  eigenem Stern, zu denen nichts bei Mangrove steht; **Veröffentlichte
  Bewertungen** sind die eigenen Einträge bei Mangrove, neueste zuerst. Die
  zweite Liste kommt aus `PublishedReviewStore`, nicht aus den Orten – deshalb
  erscheint dort auch eine Bewertung, die aus einem POI heraus veröffentlicht
  wurde, ohne den Ort zu speichern. Ein Tipp darauf öffnet das Ortsblatt, wenn
  der Ort gespeichert ist, sonst das POI-Blatt an denselben Koordinaten
  (Name und Koordinaten kommen aus der Geo-URI des Subjekts). Gelöschte
  Bewertungen stehen in keiner der beiden Listen.
- **Abgleichen: die eigenen Bewertungen lassen sich von Mangrove holen.** Die
  API filtert nach `kid`, dem eigenen öffentlichen Schlüssel –
  `GET /reviews?kid=<pem>` liefert alles, was mit diesem Schlüssel
  unterschrieben wurde, auch von einem anderen Gerät oder aus einer anderen App,
  und `&action=delete` die Löschvermerke dazu. Beides ist live geprüft. Der
  Knopf „Eigene Bewertungen abrufen" steht in den Einstellungen, braucht **nur
  den öffentlichen Schlüssel** (die Passphrase nicht: er arbeitet auch gesperrt)
  und schreibt in `PublishedReviewStore`. Der Server gewinnt beim Inhalt, eigene
  Zeiten bleiben: kennt der Abruf dieselbe Kennung, bleiben `publishedAt` und
  `editedAt` – der Server liefert nur die jüngste Fassung und weiß die erste
  Veröffentlichung nicht mehr.
- **Was der Abgleich nicht kann:** eine Bewertung, die auf einem anderen Gerät
  gelöscht wurde, lässt sich nur streichen, wenn dieses Gerät sie kennt. Der
  Löschvermerk nennt `urn:maresi:<Kennung>`, also die Bewertung, nicht den Ort –
  aus ihm allein ist kein Ort abzuleiten. Für die eigene Bewertung ist das
  folgenlos, weil dieses Gerät sie beim Veröffentlichen selbst angelegt hat.
- **Die übertragene Signatur ist die Kennung.** `signature` im Antwortkörper ist
  der dritte Teil des JWT – dieselbe Angabe, die `urn:maresi:` in Änderung und
  Löschung erwartet. Deshalb genügt ein Abruf, um Bearbeiten und Löschen auf
  einem frisch wiederhergestellten Gerät zu ermöglichen.

- **Offline-Shell: eigener `sw.js`, nicht Flutters Service Worker.** Flutters
  Worker ist abgekündigt; übrig ist eine Datei, die sich beim ersten Aktivieren
  selbst abmeldet – sie teilt sich aber den Scope mit unserem und würde ihn
  verdrängen. Deshalb `web/flutter_bootstrap.js` ohne `serviceWorkerSettings`,
  ein eigener `sw.js` und `node tools/web/build.js`, das beides prüft. Die
  Fassung entsteht aus den Hashes in `precache_manifest.json`
  (`--web-content-hash`), nicht aus einer Versionsnummer im Code: ein neuer Bau
  braucht kein neues `sw.js`.

## Abhängigkeiten von anderen Servern

Die App hat kein eigenes Backend. Alles, was sie von außen holt, geht direkt
aus dem Browser an öffentliche Dienste: kein Konto, keine Kennung, keine
Analyse. Sichtbar ist für die Dienste die IP des Geräts, bei Mangrove zusätzlich
die signierte Bewertung.

| Dienst | Adresse | Zweck in der App | Ohne Netz oder bei Ausfall | Lizenz/Bedingung |
|---|---|---|---|---|
| OpenFreeMap (Style und Vektorkacheln) | `https://tiles.openfreemap.org/styles/liberty` | Basiskarte, Straßen, Gebäude, POI-Ebene, Beschriftung | keine Karte; gespeicherte Orte und der eigene Standort bleiben als Flutter-Ebene sichtbar | frei, ohne Key; Daten ODbL |
| Photon | `https://photon.komoot.io/api/` | Adress- und POI-Suche, Ortsauflösung („Apotheke Linden"), Tippfehler-Varianten | Suche nicht verfügbar; lokale Orte und Kategorien bleiben | OSM-Daten, ODbL; öffentlich, ohne Key |
| Nominatim | `https://nominatim.openstreetmap.org` | Details zum POI: Adresse, Website, Telefon, Öffnungszeiten, Betreiber, Barrierefreiheit | Info-Block bleibt leer | OSM-Daten, ODbL; eine Anfrage pro Sekunde |
| Overpass API | `https://overpass-api.de/api/interpreter`, `https://overpass.kumi.systems/api/interpreter`, `https://overpass.private.coffee/api/interpreter`, `https://maps.mail.ru/osm/tools/overpass/api/interpreter` | Kategoriensuche als Rückfall, wenn keine vorberechnete Region passt oder noch keine geladen ist | Kategoriensuche entfällt | OSM-Daten, ODbL |
| Wikipedia | `https://<sprache>.wikipedia.org/w/api.php`, Bilder von `upload.wikimedia.org` | Artikel, Einleitung und Bild zum Ort; Sprache folgt der Oberfläche (de/en) | Abschnitt entfällt | CC BY-SA |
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
