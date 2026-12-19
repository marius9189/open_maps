# Vorberechnete POI-Kacheln

Die Kategoriensuche der App lädt zuerst Kacheln aus `apps/app/web/pois/` und
fragt nur bei fehlender Region oder Fehlern Photon (davor optional Overpass):

```
index.json                       Regionen mit Bbox, Pfad und Kachelgröße
de/tiles/379/284/pharmacy.json   [["Apotheke am Markt",52.3759,9.732], …]
```

Die Kacheln sind ein festes Grad-Raster (Standard 0,5° × 0,5°, Ursprung
-180/-90). Die App berechnet aus Suchmittelpunkt bzw. Kartenausschnitt die
berührten Kacheln und lädt nur die angetippte Kategorie herunter – im 6-km-
Umkreis sind das 1–4 kleine Dateien, nie das ganze Land. Bei mehr als neun
Kacheln (sehr weiter Ausschnitt) übernimmt der Rückfall. Eine Datei enthält
nur Name und Punkt; Adressen und Öffnungszeiten holt die App wie bisher über
Nominatim, wenn ein Treffer geöffnet wird.

## Bauen

```bash
python -m pip install osmium

# Deutschland (4,9 GB)
curl -O https://download.geofabrik.de/europe/germany-latest.osm.pbf
python tools/pois/build_pois.py --region de --pbf germany-latest.osm.pbf
```

Ergebnis für Deutschland: 78 Kategorien, 16.551 Kacheln, 1.596.910 Einträge,
60,8 MB roh (größte Datei `bus_stop.json` mit 262 KB). Der Tag-Filter läuft in
C++; ohne ihn braucht der Lauf auf dem Deutschland-Extrakt Stunden. Die Bbox
je Region entsteht aus allen Punkten des Laufs, nicht aus dem Extrakt-Rand.
`index.json` wird ergänzt; alte Kacheln derselben Region werden vorher
entfernt.

`categories.json` ist aus `packages/core` erzeugt und wird von einem Test
gegen `categoryOsmTags` geprüft:

```bash
cd apps/app && dart run tool/dump_categories.dart > ../../tools/pois/categories.json
```

Unter Windows PowerShell 5.1 schreibt `>` UTF-16LE; dort stattdessen:

```powershell
cd apps/app; dart run tool/dump_categories.dart | Set-Content -Encoding utf8 ../../tools/pois/categories.json
```

## Größer werden

Eine neue Region ist ein Eintrag in `regions.json` und ein Lauf mit dem
passenden Extrakt; die Kachelgröße lässt sich je Lauf über `--tile-deg`
setzen und steht danach im Index:

```bash
python tools/pois/build_pois.py --region fr --pbf france-latest.osm.pbf --tile-deg 0.5
```

Die App nimmt die **kleinste** passende Box, ein Stadt-Auszug gewinnt also
gegen das Land. Jede Region hat ihren eigenen Pfad, Kacheln am Grenzgebiet
überschreiben sich also nicht.

Grenzen beim Wachsen:

- **Arbeitsspeicher.** Wege brauchen die Knotenkoordinaten (`locations=True`);
  für Deutschland sind das einige GB. `--no-ways` halbiert das auf Kosten der
  Wege-POIs (Supermärkte, Hotels).
- **Dateizahl und GitHub Pages.** Weltweit wären es bei 0,5° sehr viele
  Kacheln und einige GB roh; GitHub Pages liegt bei 1 GB veröffentlichter
  Seite. Für größere Abdeckung andere Kachelgrößen, andere Hosts oder
  Photon als Rückfall nutzen.
- **Aktualität** ist der Stand des Extrakts. Neu bauen ist ein Befehl, ein
  paar Minuten.

Daten: © OpenStreetMap-Mitwirkende, ODbL.
