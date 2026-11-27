# Vorberechnete POI-Dateien

Die Kategoriensuche der App lädt zuerst eine Datei je Kategorie aus
`apps/app/web/pois/`; Overpass dient nur noch als Rückfall, wenn der
Suchmittelpunkt außerhalb der gebauten Region liegt oder die Datei nicht
erreichbar ist:

```
index.json          Regionen mit Bbox und Pfad
ni/pharmacy.json    [["Apotheke am Markt",52.3759,9.732], …]
```

Eine Datei enthält nur, was die Liste braucht: Name und Punkt. Adressen und
Öffnungszeiten holt die App wie bisher über Nominatim, wenn ein Treffer
geöffnet wird.

## Bauen

```bash
python -m pip install osmium

# Extrakt holen (Beispiel Niedersachsen, 511 MB)
curl -O https://download.geofabrik.de/europe/germany/niedersachsen-latest.osm.pbf

python tools/pois/build_pois.py --region ni --pbf niedersachsen-latest.osm.pbf
```

Ergebnis für Niedersachsen: 78 Kategorien, 166.897 Einträge, 6,3 MB roh,
2,2 MB gzip. Geladen wird immer nur die angetippte Kategorie. Die Bbox je
Region entsteht aus allen Punkten des Laufs, nicht aus dem Extrakt-Rand.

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
passenden Extrakt:

```bash
# Deutschland, mittelfristig
curl -O https://download.geofabrik.de/europe/germany-latest.osm.pbf   # 4,9 GB
python tools/pois/build_pois.py --region de --pbf germany-latest.osm.pbf
```

`index.json` wird dabei ergänzt, nicht überschrieben. Die App nimmt die
**kleinste** passende Box, ein Stadt-Auszug gewinnt also gegen das Land.

Grenzen beim Wachsen:

- **Arbeitsspeicher.** Wege brauchen die Knotenkoordinaten (`locations=True`);
  für Deutschland sind das einige GB. `--no-ways` halbiert das auf Kosten der
  Wege-POIs (Supermärkte, Hotels).
- **Die Welt** passt nicht in eine Datei je Kategorie (~60 Mio. POIs, einige
  GB). Dafür muss nach Kacheln geteilt werden (`de/52-9/pharmacy.json` oder
  ähnlich); die App-Seite (`PoiArchive`) kennt heute nur Regionen.
- **Aktualität** ist der Stand des Extrakts. Neu bauen ist ein Befehl, ein
  paar Minuten.

Daten: © OpenStreetMap-Mitwirkende, ODbL.
