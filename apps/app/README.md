# open_maps

Flutter-Client der Karten-App. Der ausgelieferte Bau läuft im Browser (PWA);
der Flutter-Teil zeichnet Blätter, Dialoge und Ebenen über einer MapLibre-Karte,
die selbst ein HTML-Element ist. Der WebDAV-Abgleich ist nur in nativen Bauten
vorhanden.

Überblick, alle Befehle und die Liste der angefragten Server stehen im
[README im Wurzelverzeichnis](../../README.md). Die Regeln für Änderungen stehen
in [AGENTS.md](../../AGENTS.md).

## Befehle

```bash
flutter pub get
flutter gen-l10n          # nach jeder Änderung an lib/l10n/*.arb
flutter run -d chrome
dart analyze
flutter test
```

Sichtbare Texte stehen ausschließlich in `lib/l10n/app_de.arb` und
`lib/l10n/app_en.arb`; `gen-l10n` schreibt daraus `lib/l10n/generated/`.
