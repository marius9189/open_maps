/// Kategorien für eigene Orte. Die Vorstufe braucht ~40, Plan 1 ~120;
/// deshalb ist die Liste Daten, kein Code.
class PlaceCategory {
  const PlaceCategory(
    this.id,
    this.de,
    this.en, {
    this.group = 'sonstiges',
  });

  final String id;
  final String de;
  final String en;
  final String group;
}

const placeCategories = <PlaceCategory>[
  PlaceCategory('bakery', 'Bäckerei', 'Bakery', group: 'essen'),
  PlaceCategory('cafe', 'Café', 'Café', group: 'essen'),
  PlaceCategory('restaurant', 'Restaurant', 'Restaurant', group: 'essen'),
  PlaceCategory('bar', 'Bar', 'Bar', group: 'essen'),
  PlaceCategory('pub', 'Kneipe', 'Pub', group: 'essen'),
  PlaceCategory('fast_food', 'Imbiss', 'Fast food', group: 'essen'),
  PlaceCategory('ice_cream', 'Eis', 'Ice cream', group: 'essen'),
  PlaceCategory('biergarten', 'Biergarten', 'Beer garden', group: 'essen'),
  PlaceCategory('supermarket', 'Supermarkt', 'Supermarket', group: 'einkaufen'),
  PlaceCategory('convenience', 'Kiosk', 'Convenience', group: 'einkaufen'),
  PlaceCategory('greengrocer', 'Obst und Gemüse', 'Greengrocer', group: 'einkaufen'),
  PlaceCategory('butcher', 'Metzgerei', 'Butcher', group: 'einkaufen'),
  PlaceCategory('marketplace', 'Wochenmarkt', 'Market', group: 'einkaufen'),
  PlaceCategory('pharmacy', 'Apotheke', 'Pharmacy', group: 'gesundheit'),
  PlaceCategory('doctors', 'Arzt', 'Doctor', group: 'gesundheit'),
  PlaceCategory('dentist', 'Zahnarzt', 'Dentist', group: 'gesundheit'),
  PlaceCategory('hospital', 'Krankenhaus', 'Hospital', group: 'gesundheit'),
  PlaceCategory('veterinary', 'Tierarzt', 'Veterinary', group: 'gesundheit'),
  PlaceCategory('school', 'Schule', 'School', group: 'bildung'),
  PlaceCategory('kindergarten', 'Kita', 'Kindergarten', group: 'bildung'),
  PlaceCategory('library', 'Bibliothek', 'Library', group: 'bildung'),
  PlaceCategory('university', 'Hochschule', 'University', group: 'bildung'),
  PlaceCategory('bank', 'Bank', 'Bank', group: 'dienstleistung'),
  PlaceCategory('atm', 'Geldautomat', 'ATM', group: 'dienstleistung'),
  PlaceCategory('post', 'Post', 'Post office', group: 'dienstleistung'),
  PlaceCategory('laundry', 'Wäscherei', 'Laundry', group: 'dienstleistung'),
  PlaceCategory('repair', 'Reparatur', 'Repair', group: 'dienstleistung'),
  PlaceCategory('hairdresser', 'Friseur', 'Hairdresser', group: 'dienstleistung'),
  PlaceCategory('hotel', 'Hotel', 'Hotel', group: 'unterkunft'),
  PlaceCategory('guest_house', 'Pension', 'Guest house', group: 'unterkunft'),
  PlaceCategory('camp_site', 'Campingplatz', 'Campsite', group: 'unterkunft'),
  PlaceCategory('park', 'Park', 'Park', group: 'freizeit'),
  PlaceCategory('playground', 'Spielplatz', 'Playground', group: 'freizeit'),
  PlaceCategory('sports_centre', 'Sportanlage', 'Sports centre', group: 'freizeit'),
  PlaceCategory('swimming_pool', 'Schwimmbad', 'Swimming pool', group: 'freizeit'),
  PlaceCategory('cinema', 'Kino', 'Cinema', group: 'freizeit'),
  PlaceCategory('theatre', 'Theater', 'Theatre', group: 'freizeit'),
  PlaceCategory('museum', 'Museum', 'Museum', group: 'freizeit'),
  PlaceCategory('viewpoint', 'Aussichtspunkt', 'Viewpoint', group: 'freizeit'),
  PlaceCategory('bus_stop', 'Haltestelle', 'Bus stop', group: 'verkehr'),
  PlaceCategory('parking', 'Parkplatz', 'Parking', group: 'verkehr'),
  PlaceCategory('fuel', 'Tankstelle', 'Fuel', group: 'verkehr'),
  PlaceCategory('bicycle_repair', 'Fahrradwerkstatt', 'Bike repair', group: 'verkehr'),
  PlaceCategory('toilets', 'Toilette', 'Toilets', group: 'sonstiges'),
  PlaceCategory('drinking_water', 'Trinkwasser', 'Drinking water', group: 'sonstiges'),
  PlaceCategory('bench', 'Bank', 'Bench', group: 'sonstiges'),
  PlaceCategory('other', 'Sonstiges', 'Other', group: 'sonstiges'),
];

PlaceCategory? categoryById(String? id) {
  if (id == null) return null;
  for (final c in placeCategories) {
    if (c.id == id) return c;
  }
  return null;
}

/// Übersetzt häufige OSM-Klassen in unsere Kategorien.
String categoryFromOsm(String? klass, [String? subclass]) {
  final key = subclass ?? klass;
  if (key == null) return 'other';
  return switch (key) {
    'bakery' => 'bakery',
    'cafe' => 'cafe',
    'restaurant' || 'food_court' => 'restaurant',
    'bar' => 'bar',
    'pub' => 'pub',
    'fast_food' => 'fast_food',
    'ice_cream' => 'ice_cream',
    'biergarten' => 'biergarten',
    'supermarket' || 'grocery' => 'supermarket',
    'convenience' => 'convenience',
    'greengrocer' => 'greengrocer',
    'butcher' => 'butcher',
    'marketplace' => 'marketplace',
    'pharmacy' || 'chemist' => 'pharmacy',
    'doctors' || 'clinic' => 'doctors',
    'dentist' => 'dentist',
    'hospital' => 'hospital',
    'veterinary' => 'veterinary',
    'school' => 'school',
    'kindergarten' => 'kindergarten',
    'library' => 'library',
    'college' || 'university' => 'university',
    'bank' => 'bank',
    'atm' => 'atm',
    'post' || 'post_office' => 'post',
    'laundry' || 'dry_cleaning' => 'laundry',
    'hairdresser' => 'hairdresser',
    'hotel' => 'hotel',
    'guest_house' || 'hostel' => 'guest_house',
    'campsite' => 'camp_site',
    'park' || 'garden' => 'park',
    'playground' => 'playground',
    'sports_centre' => 'sports_centre',
    'swimming_pool' => 'swimming_pool',
    'cinema' => 'cinema',
    'theatre' => 'theatre',
    'museum' => 'museum',
    'viewpoint' => 'viewpoint',
    'bus_stop' || 'bus_station' || 'tram_stop' => 'bus_stop',
    'parking' => 'parking',
    'fuel' || 'charging_station' => 'fuel',
    'bicycle_repair_station' || 'bicycle' => 'bicycle_repair',
    'toilets' => 'toilets',
    'drinking_water' => 'drinking_water',
    'bench' => 'bench',
    _ => 'other',
  };
}
