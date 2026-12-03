# Regeln für dieses Repository

Kurz gehalten. Jede Zeile steht hier, weil sie schon einmal schiefgegangen ist.

## Karte und Oberfläche

- **Die Karte ist ein HTML-Element (Platform View) unter der Flutter-Ebene.**
  Jede Oberfläche darüber – Blatt, Dialog, Editor, Liste – braucht den Riegel,
  sonst bekommt die Karte die Gesten ab und bewegt sich mit. Das ist zentral
  gelöst: `map_pointer.dart` schaltet die Karte per `NavigatorObserver` ab,
  solange eine Route über ihr liegt (`routesAboveMap`). **Neue Blätter brauchen
  deshalb nichts Eigenes** – aber auch nicht umgehen: Wer eine Oberfläche
  *ohne* Route über die Karte legt (eigener `OverlayEntry`), muss
  `PointerInterceptor` selbst setzen (siehe Detail-Blatt).
- **Ein Detail-Blatt ist ein einziger `OverlayEntry`, der neu gebaut wird**, kein
  zweiter Eintrag: zwei Einträge in einem Frame bringen Flutters Ebenen
  durcheinander. Achtung: `OverlayEntry.markNeedsBuild` **überspringt
  `didUpdateWidget`**; Kinder in einer Liste brauchen deshalb einen Schlüssel je
  Subjekt (`ObjectKey`), sonst erbt das neue Blatt den Zustand des alten.

## Aufbau

- `packages/core` bleibt Flutter-frei: keine HTTP-Aufrufe, keine Endpunkte, kein
  Widget-Baum, keine Datenbank. URLs kommen nur als Daten vor (Geo-URI,
  `osmUrl`, Wikipedia-Adresse). Jede Außenwelt steckt hinter einer Schnittstelle
  im Kern und wird in `apps/app` umgesetzt.
- `packages/core` ist reines Dart, damit Test und Browser dasselbe rechnen
  (Krypto über pointycastle, nicht über WebCrypto).
- Sichtbare Texte nur über `l10n` in `app_de.arb` **und** `app_en.arb`, danach
  `flutter gen-l10n`.

## Daten

- **Jeder Schreibweg mit dem Schlüssel entsperrt zuerst** (`_ensureUnlocked`) und
  läuft vollständig im `try` von `_run`: ein Zugriff auf den gesperrten
  Schlüssel **außerhalb** des `try` verschwindet stumm – kein Fehler, keine
  Wirkung, und genau so sah der Fehler beim Löschen aus. Neue Schreibwege gehen
  durch dieselbe Stelle.
- Wer in `PublishedReviewStore` schreibt, muss nichts weiter melden: der Store
  ist ein `ChangeNotifier`, `AppState` hört zu und reicht es an sichtbare
  Listen weiter.
- Nach jedem eigenen Schreiben bei Mangrove: Zwischenspeicher der Quellen
  verwerfen (`ReviewCacheInvalidator.invalidate`) und `reviewWritten()`, sonst
  steht minutenlang die alte Fassung in den Listen.
- Private Bewertung (`Place.myRating`/`note`) und veröffentlichte Bewertung
  (`PublishedReviewStore`, nach Subjekt) bleiben getrennt; keine Seite
  überschreibt die andere.
- **Das Bewertungssubjekt kommt aus `resolveReviewSubject`**, nicht direkt aus
  `Place.geo`: Wo OSM den Ort kennt, gelten OSM-Punkt und -Name, sonst der Ort.
  Sonst bekommt derselbe POI je nach Kachel-Tap, Suche oder gespeichertem Ort
  ein eigenes `geo:`-Subjekt und damit einen zweiten Bewertungspunkt.
- Löschen heißt markieren (`deletedAt`), nicht entfernen – Sync bleibt möglich.
- **Jede neue Art von Nutzerdaten oder Einstellung gehört in Export und Import.**
  Wer ein Feld, eine Liste, einen Speicher oder eine Einstellung ergänzt, zieht
  `UserDataDocument`/`UserSettings`, `AppState.collectUserData`,
  `previewUserData` und `importUserData` mit – samt Tests und
  `docs/entscheidungen.md`. Export und Import sind der Weg zur
  Datenportabilität, keine optionale Zugabe. Grabsteine (`deletedAt`) und
  `updatedAt` gehören mit, sonst geht die Zusammenführung kaputt; sensible
  Daten (z. B. die Mangrove-ID) bekommen ein eigenes Häkchen und einen
  Warnhinweis.

## Werkzeuge

- Dart-Dateien nur mit den Bearbeitungswerkzeugen ändern, **nie** über eine
  `Get-Content`/`Set-Content`-Runde: PowerShell kodiert Umlaute sonst doppelt.

## Prüfen

```bash
cd packages/core && dart analyze && dart test
cd apps/app && dart analyze && flutter test
```
