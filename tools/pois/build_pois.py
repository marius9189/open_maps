#!/usr/bin/env python3
"""Baut die vorberechneten Kategorie-Dateien aus einem OSM-Extrakt.

    python build_pois.py --region ni --pbf niedersachsen-latest.osm.pbf

Ausgabe (Standard: apps/app/web/pois):

    index.json                          Regionen mit Bbox, Pfad und tileSize
    de/tiles/379/284/pharmacy.json      [["Apotheke am Markt",52.3759,9.732], ...]

Warum vorberechnet: Die Kategoriensuche fragt sonst bei jeder Suche einen
öffentlichen Overpass-Spiegel (langsam, rate-limitiert, oft nicht erreichbar).
Hier wird einmal gefiltert, was die App ohnehin nur braucht: Name + Punkt je
Kategorie und 0,5°-Kachel; die App lädt nur die Kacheln um den Suchpunkt.

Eine neue Region ist ein Eintrag in regions.json und ein weiterer Lauf mit
dem passenden Extrakt – die App liest beim Start nur index.json.
"""
import argparse
import json
import math
import os
import shutil
import sys
import unicodedata
from collections import defaultdict

import osmium

# Duplikatregel wie in der App: gleicher Name, unter 150 m.
DEDUPE_DEGREES = 3

NAME_TAGS = ('name:de', 'name')

TILE_DEGREES = 0.5


def norm_name(value):
    """Entspricht normalizeSearchText in packages/core."""
    if not value:
        return ''
    text = unicodedata.normalize('NFKD', value.lower())
    text = ''.join(c for c in text if not unicodedata.combining(c))
    text = text.replace('ß', 'ss')
    cleaned = ''.join(c if c.isalnum() else ' ' for c in text)
    return ' '.join(cleaned.split())


class Collector(osmium.SimpleHandler):
    def __init__(self, tag_to_categories, bbox):
        super().__init__()
        self.tag_to_categories = tag_to_categories
        self.bbox = bbox
        self.entries = defaultdict(dict)  # category -> dedupe key -> [name, lat, lon]
        self.skipped_no_name = 0

    def _inside(self, lat, lon):
        if self.bbox is None:
            return True
        west, south, east, north = self.bbox
        return west <= lon <= east and south <= lat <= north

    def _add(self, tags, lat, lon):
        if tags is None or not self._inside(lat, lon):
            return
        categories = set()
        for tag in tags:
            for category in self.tag_to_categories.get(f'{tag.k}={tag.v}', ()):
                categories.add(category)
        if not categories:
            return
        name = ''
        for tag in NAME_TAGS:
            candidate = (tags.get(tag) or '').strip()
            if candidate:
                name = candidate
                break
        if not name:
            self.skipped_no_name += 1
            return
        name = ' '.join(name.split())[:120]
        for category in categories:
            key = (norm_name(name), round(lat, DEDUPE_DEGREES), round(lon, DEDUPE_DEGREES))
            self.entries[category].setdefault(key, [name, round(lat, 5), round(lon, 5)])

    def node(self, n):
        if n.location.valid():
            self._add(n.tags, n.location.lat, n.location.lon)

    def way(self, w):
        # Schwerpunkt der Knoten; Gebiete ohne Knoten (Relationen) fehlen.
        lats = lons = 0.0
        count = 0
        for node in w.nodes:
            if not node.location.valid():
                continue
            lats += node.location.lat
            lons += node.location.lon
            count += 1
        if count:
            self._add(w.tags, lats / count, lons / count)


def data_bbox(entries, fallback):
    """Bbox aus den Daten, damit die Abdeckung stimmt, ohne Handarbeit."""
    lats = [point[1] for values in entries.values() for point in values.values()]
    lons = [point[2] for values in entries.values() for point in values.values()]
    if not lats:
        return fallback
    return [min(lons), min(lats), max(lons), max(lats)]


def main():
    root = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--region', required=True, help='id aus regions.json')
    parser.add_argument('--pbf', required=True, help='OSM-Extrakt (.osm.pbf)')
    parser.add_argument('--out', default=os.path.join(root, 'apps/app/web/pois'))
    parser.add_argument('--regions', default=os.path.join(root, 'tools/pois/regions.json'))
    parser.add_argument('--categories', default=os.path.join(root, 'tools/pois/categories.json'))
    parser.add_argument('--no-ways', action='store_true', help='nur Knoten, spart Arbeitsspeicher')
    parser.add_argument('--limit-km', type=float, default=0, help='nur Punkte um diesen Radius (Debug)')
    parser.add_argument('--tile-deg', type=float, default=TILE_DEGREES,
                        help='Kantenlänge der Kacheln in Grad (Standard: 0.5)')
    args = parser.parse_args()
    if not 0 < args.tile_deg <= 10:
        sys.exit('--tile-deg muss zwischen 0 und 10 liegen')

    with open(args.regions, encoding='utf-8') as handle:
        regions = {region['id']: region for region in json.load(handle)}
    region = regions.get(args.region)
    if region is None:
        sys.exit(f'Region "{args.region}" fehlt in {args.regions}')

    with open(args.categories, encoding='utf-8') as handle:
        category_tags = json.load(handle)
    tag_to_categories = defaultdict(list)
    for category, tags in category_tags.items():
        for tag in tags:
            tag_to_categories[tag].append(category)

    # Der Tag-Filter läuft in C++; sonst bekommt Python jeden der hunderten
    # Millionen Knoten und Wege Deutschlands einzeln zu sehen und braucht
    # dafür Stunden. Die Knotenstandorte für die Wege-Schwerpunkte werden
    # weiterhin für die Datei aufgebaut.
    tag_filter = osmium.filter.TagFilter(*[
        tuple(tag.split('=', 1)) for tag in tag_to_categories
    ])

    bbox = region.get('bbox')
    collector = Collector(tag_to_categories, bbox)
    print(f'Lese {args.pbf} …', flush=True)
    collector.apply_file(
        args.pbf,
        locations=not args.no_ways,
        filters=[tag_filter],
    )
    print('Gelesen, schreibe Kacheln …', flush=True)

    out_dir = os.path.join(args.out, region['path'].strip('/'))
    # Alte Kacheln und Kategorien dieser Region verschwinden mit; andere
    # Regionen liegen unter eigenen Pfaden und bleiben unberührt.
    if os.path.isdir(out_dir):
        shutil.rmtree(out_dir)
    os.makedirs(out_dir, exist_ok=True)

    tile_deg = args.tile_deg
    written_files = 0
    category_count = 0
    total_entries = 0
    total_bytes = 0
    category_bytes = defaultdict(int)
    for category in sorted(collector.entries):
        tiles = defaultdict(list)
        for entry in collector.entries[category].values():
            _, lat, lon = entry
            x = math.floor((lon + 180.0) / tile_deg)
            y = math.floor((lat + 90.0) / tile_deg)
            tiles[(x, y)].append(entry)
        if not tiles:
            continue
        category_count += 1
        for (x, y), values in tiles.items():
            values.sort(key=lambda e: (e[1], e[2]))
            tile_dir = os.path.join(out_dir, 'tiles', str(x), str(y))
            os.makedirs(tile_dir, exist_ok=True)
            payload = json.dumps(values, ensure_ascii=False, separators=(',', ':'))
            with open(os.path.join(tile_dir, f'{category}.json'), 'w', encoding='utf-8') as handle:
                handle.write(payload)
            size = len(payload.encode('utf-8'))
            written_files += 1
            total_entries += len(values)
            total_bytes += size
            category_bytes[category] += size

    index_path = os.path.join(args.out, 'index.json')
    index = {'regions': []}
    if os.path.exists(index_path):
        with open(index_path, encoding='utf-8') as handle:
            index = json.load(handle)
    # Regionen ohne Verzeichnis (früherer Aufbau) fliegen aus dem Index.
    index['regions'] = [
        r for r in index.get('regions', [])
        if r['id'] != region['id']
        and os.path.isdir(os.path.join(args.out, r.get('path', '').strip('/')))
    ]
    index['regions'].append({
        'id': region['id'],
        'label': region['label'],
        'path': region['path'],
        'bbox': data_bbox(collector.entries, bbox),
        'tileSize': tile_deg,
        'license': 'ODbL – © OpenStreetMap-Mitwirkende',
    })
    # Kleinste Region zuerst: ein Stadt-Auszug gewinnt gegen das Land.
    index['regions'].sort(key=lambda r: (r['bbox'][2] - r['bbox'][0]) * (r['bbox'][3] - r['bbox'][1]))
    with open(index_path, 'w', encoding='utf-8') as handle:
        json.dump(index, handle, ensure_ascii=False, indent=2)
        handle.write('\n')

    for category, size in sorted(category_bytes.items(), key=lambda row: -row[1])[:10]:
        print(f'  {category:20s} {size / 1024:8.1f} KB')
    print(f'{category_count} Kategorien, {written_files} Kacheln, '
          f'{total_entries} Einträge, {total_bytes / 1048576:.1f} MB roh')
    print(f'Ohne Namen übersprungen: {collector.skipped_no_name}')
    print(f'Geschrieben: {out_dir}')


if __name__ == '__main__':
    main()
