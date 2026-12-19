# Entscheidungen

Begründungen zu Aufbau, Daten und Oberfläche der Karten-App. Überblick und
Befehle stehen im [README](../README.md).

- **Speicher: sembast (Dokumente) statt drift/SQLite-WASM.** Dokumente statt
  SQL, kein WASM-Setup; gefiltert wird ohnehin im Speicher. Eingebaut ist
  `sembast_web`, also der Browser. Die Schnittstellen `PlaceStore` und
  `SettingsStore` kapseln die Ablage; der Rest kennt nur sie.
- **POIs kommen aus dem Kartenstyle**, nicht aus einer eigenen Datenbank:
  angezeigt und getroffen werden die Style-Layer über `queryRenderedFeatures`
  der Basemap. Die Kategoriensuche liest dagegen vorberechnete Dateien
  (`CategorySearchProvider`, `tools/pois`) mit Overpass als Rückfall. Einen
  `PoiSource`-Adapter für den Kartenstil gibt es nicht; gelesen wird der Stil
  selbst.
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
- **Ordner-Punkte lassen sich auf der Karte ein- und ausblenden.** Jeder Ordner
  in „Meine Orte" – auch die automatischen – hat einen Sichtbarkeitsknopf. Ist
  er aus, verschwinden die Orte, für die kein anderer Ordner mehr an ist;
  „Private Bewertungen" holt seine Orte also auch bei ausgeblendetem
  „Gespeichert" zurück. Die Ordner-Einstellung entscheidet; „Auf Karte
  ausblenden" am einzelnen Ort wirkt nicht gegen einen eingeschalteten Ordner.
  Farben: automatische Ordner fest, eigene Listen nach
  `PlaceList.sort` aus einer Palette; bei Überschneidungen gewinnt der festere
  Ordner (eigener Ordner, Gespeichert, Private Bewertungen, Veröffentlicht,
  Besucht). Die Auswahl liegt
  als `folderPoints` in den Einstellungen (nur ausgeblendete Ordner mit
  `false`) und wandert durch Export und Import. „Veröffentlicht" zeichnet die
  eigenen veröffentlichten Bewertungspunkte direkt aus dem lokalen Bestand –
  unabhängig von Zoom und Netz; die Mangrove-Ebene zeigt sie deshalb nicht
  doppelt.
- **Quellen-Identität:** ULID pro Ort, `sourceRef` nur als Herkunft
  (`osm:node/123`). Duplikatprüfung: 25 m + gleicher Name.
- **Standort ist eine eigene Ebene** (`my-position`), nicht der Puck des
  Karten-Plugins. Er bleibt sichtbar, wenn die Karte zu einem Suchtreffer
  fliegt oder das Tracking endet. Berechtigung wird erst beim Tippen auf den
  Standort-Knopf abgefragt, danach läuft der Positionsstrom weiter. Der Knopf
  springt sofort zur zuletzt bekannten Position – aus dem laufenden Strom oder
  aus der zuletzt gemerkten des Systems – und zieht den echten Fix danach nach
  (höchstens einmal, und nicht, wenn der Nutzer inzwischen selbst weggeschoben
  hat). Nur wenn gar nichts bekannt ist, wartet er auf einen frischen Fix.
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
  Strg+V/Cmd+V läuft über dasselbe `_paste`: als `CallbackShortcuts` im Dialog
  und – im Browser – als Rückfall am Dokument, wenn der Tastendruck noch am
  Karten-Canvas hängt statt am Feld (`paste_fallback_web.dart`).
- **Eigene Orte sind Teil der Suche.** Sie erscheinen vor den Netztreffern,
  mit Amber-Pin und dem Vermerk „Eigener Ort"; ein Klick führt in ihre
  Details statt in einen neuen Entwurf. Ein gleichnamiger Netztreffer an
  derselben Stelle wird verdrängt, damit nichts doppelt in der Liste steht.
  Fällt das Netz aus, bleiben die eigenen Treffer sichtbar.
- **Trefferliste:** zeigt Bewertung (Sterne + Anzahl) je Eintrag, sobald
  Mangrove eine hat; die Kurzfassung kommt aus `/subject/...` und wird pro
  Geo-URI gecacht. Am Ende der Liste lädt „Weitere Treffer laden" jeweils
  zehn mehr (Photon bis 50); die Kamera bleibt dabei stehen.
- **Wikipedia in der Nähe:** Geosuche im Umkreis. Der Abschnitt zeigt die
  Artikel als **Liste** (Einleitung als reiner Text, Vorschaubild; „mehr" klappt
  den Text auf und „weniger" wieder zu, „Artikel" öffnet die Seite): drei
  sofort, der Rest über „Weitere Artikel" bis zu zehn und über „Weniger
  anzeigen" wieder zurück auf drei. Der Bildplatz steht immer (48 Punkte, ohne
  Bild eine graue Kachel) – sonst beginnen die bildlosen Artikel am linken Rand
  und die Liste wirkt ausgefranst. Ob es „mehr" gibt,
  entscheidet der Text selbst (`TextPainter.didExceedMaxLines`), nicht eine
  Zeichenzahl – die riet nur und ließ lange Einleitungen ohne Knopf stehen.
  Die Slideshow mit Pfeilen und „Weitere laden"-Kachel war der erste Wurf; sie
  bediente sich anders als alles im Blatt und ließ sich nur als eigene Mechanik
  verstehen. Zuerst stehen die Treffer zum Ortsnamen (Titel
  enthält den Namen oder beide teilen ein aussagekräftiges Wort), dahinter die
  nächstgelegenen Nachbarartikel. Reichen 600 m nicht für drei Artikel, wächst
  der Radius über 5 km auf 10 km (mehr erlaubt die Geosuche nicht). Neben der
  Geosuche läuft eine Namenssuche der Wikipedia, damit auch Ketten und Läden
  mit eigenem Artikel erscheinen, deren Artikel keine Koordinaten am Standort
  hat (etwa „Becker + Flöge"); solche Namenstreffer stehen vorn. Inhalte
  CC BY-SA 4.0, Quelle wird angezeigt. Der ganze Abschnitt lässt sich in den
  Einstellungen abschalten, die Namenssuche darin eigens; die Wahlen liegen als
  `wikiNearby` und `wikiNameSearch` in den Einstellungen und gelten für alle
  Orte.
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
  Über dem Blatt scrollt das Mausrad das Blatt, nicht die Karte. Auf schmalen
  Anzeigen rückt die Knopfleiste über das Blatt, statt dahinter zu verschwinden. Der Editor
  und „Meine Orte" bleiben bewusst modal.
- **Das Blatt ist in Abschnitte gegliedert, alle mit demselben Kopf.** `SectionHeader`
  (Symbol, Name, Linie) steht vor „OSM-Infos", „Wikipedia", „Deine Bewertung",
  „Bewertungen anderer" und „Quellen". Vorher wechselten eine nackte Überschrift
  ohne Symbol, Symbolzeilen und Abschnitte ganz ohne Kopf einander ab; der
  Trenner vor „Bewertungen" war ein `Divider(height: 32)` ohne Bedeutung.
- **Etiketten und Aktionen sind unterscheidbar.** Kategorie und Besuch sind
  `Chip`s und lösen nichts aus; alles Auslösbare ist ein Knopf mit Symbol im
  abgerundeten Quadrat (`IconButton.outlined`). Sichtbar stehen nur die
  häufigen Griffe da – „Bearbeiten" beim gemerkten Ort, das Lesezeichen zum
  Merken beim POI; Verbergen, Entfernen und die beiden Wege nach OSM liegen im
  Menü daneben (`PanelActionMenu`). Statt einer
  Beschriftung trägt der Knopf einen Kurzhinweis – der ist auch die
  Vorlese-Beschriftung. „Auf Karte verbergen" war ein `ActionChip` zwischen den
  Etiketten.
- **Beide Blätter haben dieselbe Kopfzeile: Etiketten links, Aktionen rechts.**
  Beim gemerkten Ort stehen die Koordinaten als Angabe links unter der
  Kategorie, nicht mehr rechts zwischen den Knöpfen.
- **Die beiden Wege nach OSM stehen hinter dem Drei-Punkte-Knopf** neben dem
  Lesezeichen: „In OSM bearbeiten" (Konto, ändert die Karte) und „Korrektur
  vorschlagen" (Notiz, auch anonym). Vorher waren es zwei beschriftete Knöpfe
  unter den Angaben; der OSM-Block bleibt dadurch ruhig. Beim gemerkten Ort
  kommen „Auf Karte ausblenden" und „Entfernen" hinter denselben Knopf, durch
  eine Linie getrennt. Das Menü braucht
  `MenuAnchor` und je Eintrag `PointerInterceptor` – ein `PopupMenuButton`
  landet hinter dem Overlay-Eintrag des Blattes (`PanelActionMenu`). Gibt es
  nichts anzubieten, verschwindet der Knopf; die Zeile „Gemeldet am …" bleibt
  im Block sichtbar.
- **Die Angaben stehen als Liste** – Name links in fester Breite, Wert rechts,
  einzeilig. Vorher stand der Name über dem Wert, und acht Angaben waren acht
  gestapelte Blöcke. Der Abschnitt heißt **„OSM-Infos"**; die Herkunftszeile
  steht nicht mehr darunter, sondern unter „Quellen".
- **Wikipedia ist eine Liste, keine Slideshow.** Drei Artikel stehen sofort, der
  Rest hinter „Weitere Artikel (n)"; je Artikel zwei Zeilen Vorschau, ein
  Vorschaubild und ein Knopf zum Artikel. Die Slideshow mit Pfeilen, Punkten,
  fester Höhe und „Weitere laden"-Kachel mitten im Blatt bediente sich anders als
  alles darin und ließ sich nur als eigene Mechanik verstehen.
- **Alle Quellen- und Lizenzzeilen stehen gebündelt am Ende** (`SourcesSection`):
  OSM-Mitwirkende, Wikipedia, Mangrove. Vorher unterbrach jede Zeile ihren
  Abschnitt mitten im Inhalt. Sichtbar bleiben sie – die Lizenz verlangt die
  Nennung –, nur eben nicht mehr im Weg.
- **Bewertungspunkte liegen als eigene Kartenebene über OSM.** Ab Zoom 12
  holt die Karte die Mangrove-Bewertungen im sichtbaren Ausschnitt (`bbox`),
  damit die Suche sie findet. Gezeichnet und gegen OSM geprüft werden sie erst
  ab Zoom 17: Dort zeichnet der Liberty-Stil auch die kleinen POIs; vorher
  fehlten sie in der Prüfung. Kennt OSM denselben Namen am selben Ort, entfällt der
  Punkt dort – der OSM-POI genügt. Damit bleiben Orte sichtbar, die OSM nicht
  (mehr) kennt – etwa ein umbenanntes oder geschlossenes Geschäft. Sie
  erscheinen auch in der Suche, wenn ihr Name zum
  Suchtext passt – ein gleichnamiger OSM-Treffer an derselben Stelle gewinnt.
  Trägt der heutige OSM-POI dort einen anderen Namen und kennt seine Historie
  den alten, wird der Punkt zu einem dünnen grauen **Ring** um den heutigen
  POI – der POI darunter bleibt sichtbar und antippbar; die Bewertung steht in
  der Suche. Beispiel: derselbe OSM-Knoten 11174608800 war bis Januar 2026
  „Wilma Wunder“ und heißt seit Mai 2026 „Mezem“. Die Punkte werden bewusst
  **nicht** mit OSM-POIs zusammengeführt. Der Schalter steht unter
  „Mangrove-Bewertungen“ in den Einstellungen, ist standardmäßig an und wandert
  als `showReviewPoints` durch Export und Import.
- **OSM-Historie beweist keine Schließung.** Sie zeigt, wann ein Objekt
  existierte, umbenannt oder gelöscht wurde – nicht, ob es ein Fehler, eine
  Dublette oder eine Geschäftsaufgabe war. Ein Zeitfenster „in den letzten n
  Jahren verschwunden“ ist aus der Historie ableitbar, braucht aber einen
  eigenen Index/Cache; live per Overpass bei jedem Kartenausschnitt ist es zu
  teuer. Solange es den nicht gibt, bleibt es bei den Bewertungspunkten als
  Gedächtnis und bei der klaren Trennung von Nachfolgebetrieben.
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
- **Suche: Enthält der Text einen Ortsnamen („Apotheke Linden"), löst der
  Adapter ihn zuerst auf (Stadt, Stadtteil, Quartier, Platz) und sucht den
  Rest in dessen Umkreis – Stadt 10 km, Stadtteil 3 km, Quartier 1,5 km.
  Die Karte fährt automatisch auf die Treffer, der Kopf zeigt den Bezug.
  Sortiert wird nach Namensgleichheit (exakt zuerst), dann nach Distanz.
- **Suche: Adressen gehen an Photons strukturierte Suche.** Erkennt der
  Suchtext eine Hausnummer (`parseSearchAddress` in `packages/core`), werden
  Straße, Hausnummer, Postleitzahl und Ort getrennt an `/structured`
  geschickt – auch bei „Hannover, Am Marstall 19" oder ohne Komma. Vorher
  löste die Ortsnamen-Erkennung „19 30159 hannover" als Ort auf und lieferte
  Läden statt der Hausadresse. Gibt es die gefragte Hausnummer, bleibt nur
  sie übrig (nicht „166a"/„166b" für „166"), und dieselbe Adresse erscheint
  trotz Laden im Haus und Gebäudeknoten einmal. Liefert `/structured` nichts
  oder kennt ein älterer Spiegel den Endpunkt nicht, sucht der Freitext
  weiter – ohne erneute Ortsauflösung.
- **Ortsvorschlag von einer Adresse:** Das Detail-Blatt eines Adresstreffers
  bietet im Drei-Punkte-Menü zusätzlich „Ort vorschlagen" an – gedacht für
  ein Geschäft im Haus, neben „In OSM bearbeiten" und „Korrektur
  vorschlagen". Die Adresse steht im Melde-Blatt vorbelegt, wie sie die
  Kopfzeile zeigt (Straße, Hausnummer, PLZ, Ort); der Name bleibt offen und
  muss eingetippt werden, sonst geht der Vorschlag nicht raus.
- **Kategoriensuche aus vorberechneten Kacheln:** `tools/pois` filtert aus
  einem OSM-Extrakt je Region, Kachel (0,5° × 0,5°) und Kategorie eine Datei
  mit Name und Punkt (`apps/app/web/pois/<region>/tiles/<x>/<y>/<kategorie>.json`).
  Die App lädt nur die 1–4 Kacheln um den Suchpunkt bzw. die vom Ausschnitt
  berührten (höchstens neun; bei mehr übernimmt der Rückfall), hält sie im
  Speicher und filtert im 6-km-Umkreis bzw. im Ausschnitt – ohne Netz pro
  Suche, ohne Rate-Limit, und ein Client lädt nie das ganze Land. Deutschland
  liegt so komplett auf der GitHub-Seite; neue Regionen sind ein Eintrag in
  `regions.json` plus ein Lauf des Skripts, die kleinste passende Box gewinnt.
  Ältere Dateien ohne `tileSize` im Index werden ignoriert und fallen an
  Photon zurück.
- **Kategoriensuche über Overpass:** Umkreis 6 km oder sichtbarer Ausschnitt,
  ein Endpunkt je Versuch. Standardmäßig ist **kein** Endpunkt eingetragen –
  den öffentlichen Spiegeln wird nicht vertraut; ohne Endpunkt oder nach dem
  Ausfall aller Endpunkte übernimmt die Photon-Kategoriensuche. Wer einen
  geprüften Server hat, übergibt ihn an `OverpassCategorySearch`. Ein
  ausgefallener Endpunkt wird eine Minute nicht mehr gefragt, der zuletzt
  erfolgreiche kommt zuerst – vorher galt eine einzige Störung fünf Minuten
  lang für alle Endpunkte. Das Zeitlimit von 20 s liegt über dem
  serverseitigen von 15 s, sonst gilt ein langsamer, aber gesunder Spiegel als
  tot.
- **Kategoriensuche weltweit über Photon:** `PhotonCategorySearch` nutzt
  Photons Kategoriefilter (`include=osm.amenity.pharmacy`; mehrere Tags einer
  Kategorie als ODER-Liste) ohne Suchtext. Bei einem Mittelpunkt fragt sie
  `/reverse` mit 6 km Radius, bei einem Kartenausschnitt `/api/` mit `bbox`
  (ein Radius bis zur entferntesten Ecke war bei weiten Ausschnitten zu groß
  und lief in den Timeout); sortiert wird nach Nähe. Vorher ging der Suchtext
  plus `osm_tag` an Photon und fand nur POIs, deren Name zur Kategorie passte.
  Grenzen: Photon liefert höchstens 50 Treffer und nur benannte POIs, die
  öffentliche Instanz garantiert keine Rate-Limits (Drosselung oder Timeout
  lässt die Suche auf die Namenssuche zurückfallen und zeigt den Hinweis);
  wo eine vorberechnete Region fehlt, ist Photon der weltweite Weg.
- **Suche: Synonyme.** `searchSynonyms` in `packages/core` listet Wörter, die
  dasselbe meinen – von Hochschulsport/Unisport über Bahnhof/„Hbf“ und
  Arzt/„Doctor“ bis zu Übersetzungen wie Apotheke/Pharmacy/Pharmacie für
  englischsprachige Oberfläche und Reisen. Der Adapter fragt je Fassung
  einmal an (höchstens vier, parallel) und rankt alle Treffer gemeinsam gegen
  alle Fassungen – „hochschulsport göttingen" findet so das „Uni-Sportzentrum"
  in Göttingen, das bei Photon unter diesem Namen gar nicht auftaucht.
  Ersetzt wird nur ein ganzes Wort; ohne Treffer in der Tabelle bleibt es bei
  einer Anfrage. Dazu kommen `categoryAliases` in `category.dart`: deutsche
  Alltagsbegriffe, Plural- und Schreibvarianten, Abkürzungen und gängige
  englische Begriffe je Kategorie, damit „Tiefgarage“, „Kieferorthopäde“ oder
  „Waschsalon“ direkt die passende Kategoriensuche auslösen; Synonyme und
  Aliase sind reine Daten in der App, kein Server nötig. Tests prüfen, dass
  jede Gruppe nur eindeutige einzelne Wörter enthält und jeder Alias zu einer
  bekannten Kategorie gehört.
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
  ist reines JSON und taugt damit auch als Sicherungsdatei. Krypto liegt in
  `packages/core` und rechnet mit pointycastle, damit dieselbe Umsetzung im
  Browser, im Test und in nativen Bauten läuft – nicht über WebCrypto, dessen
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
  Bei Orten **ohne OSM-Herkunft** und bei **Adressen** (Gebäude in OSM, aber
  kein POI) steht der Name deshalb im Mangrove-Block zur Eingabe, vorbelegt mit
  dem Orts- bzw. Adressnamen – im Editor nicht doppelt, dort fragt schon das
  Formular. Solange eine Bewertung veröffentlicht ist, bleibt er fest: ein
  anderer Name wäre ein anderes Subjekt. Beim ersten Veröffentlichen wird ein
  geänderter Name am Ort gespeichert, damit Subjekt und Ort zusammenbleiben.
- **Ein Ort, ein Subjekt – auch beim Tipp auf ein POI-Symbol.** Die Kachel
  liefert nur `osm_id` (eine Zahl), daraus wurde `osm:123`; ein gültiger Bezug
  ist erst `osm:node/123`. Der Bewertungsblock löst deshalb vor dem Schreiben
  über `PoiDetails` auf: Name und Punkt kommen aus dem OSM-Objekt, nicht aus
  dem je nach Zoom wandernden Kachel-Punkt. So treffen Kachel-Tap, Suchtreffer
  und gemerkter Ort dasselbe `geo:`-Subjekt. Die Auflösung ist eine Hilfe,
  keine Sperre: ohne Netz bleibt es beim Ort selbst, und der Hinweis sagt
  nicht mehr vorschnell „nicht in OpenStreetMap". Kennt OSM den Ort, kommt
  auch der Name von dort; dann fragt der Block ihn nicht noch einmal ab,
  sondern übernimmt ihn stillschweigend. Findet die App eine
  vorhandene Bewertung unter einem anderen, aber passenden Subjekt (gleicher
  Name, unter 50 m; abweichende Schreibweise enger), bietet sie „dort
  veröffentlichen" an, statt einen zweiten Punkt anzulegen. Für Altdaten sucht
  `PublishedReviewStore.forPlace` nach Name und Nähe, damit die eigene
  Bewertung auch unter abweichender Schreibweise als vorhanden gilt. Eine
  bereits veröffentlichte Bewertung lässt sich nicht umhängen – sie wird
  gefunden und bearbeitet; zusammenführen ginge nur über Löschen und neu
  Veröffentlichen.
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
- **Zwei getrennte Handlungen:** „Privat speichern" schreibt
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
- **Die Lizenz ist CC BY-SA 4.0, nicht CC0.** Der Standard lässt genau
  `CC-BY-4.0`, `CC-BY-SA-4.0` und `CC-BY-SA-3.0` zu; CC0 ist also nicht
  möglich. Gewählt ist CC BY-SA 4.0, damit Bearbeitungen unter derselben
  Lizenz bleiben und die Inhalte zur zweiten Quelle lib.reviews passen (dort
  ebenfalls CC BY-SA 4.0). Der Zustimmungsdialog nennt das vor dem Signieren,
  und die Bewertung trägt dieselbe Lizenz im Feld `metadata.license` – was
  zugestimmt wurde, steht auch im Datensatz.
- **Der Header braucht `jwk` – als String:** Der Standard verlangt neben
  `kid` ein `jwk` mit `key_ops: ["verify"]` (MUST). Mangrove liest das Feld
  als **JSON-Text**, nicht als Objekt: als Objekt antwortet der Server mit
  „Incorrect JWT: invalid type: map, expected a string" (400). RFC 7515 lässt
  beides zu; der Header trägt deshalb `jwkJson` als Zeichenkette. Gegen die
  echte API mit `geo:0,0?q=…` geprüft.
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
  Dateidialog gibt (`backupFilesSupported == false`, heute nur Testläufe), lässt sich das nicht erzwingen – dann weist ein
  eigener Dialog ausdrücklich darauf hin, statt stillschweigend weiterzumachen.
- **Lizenzhinweise in der App.** Die Einstellungen öffnen `showLicensePage`;
  Flutter sammelt die Lizenztexte aller gebündelten Pakete in `assets/NOTICES`,
  damit die MIT-Pflicht von pointycastle und die der übrigen Abhängigkeiten
  erfüllt sind.

- **Der Datenexport ist ein Dokument, kein Archiv.** `UserDataDocument` bündelt
  Orte samt Grabsteinen (`deletedAt`), Listen, die `UserSettings` (Sprache,
  Wikipedia-Schalter) und auf Wunsch den umhüllten
  Signaturschlüssel (Häkchen „Mangrove-ID einschließen", Standard an, wenn eine
  vorhanden ist). Der Schlüssel liegt so in der Datei, wie er in der Ablage
  liegt: bereits durch die Mangrove-Passphrase geschützt, beim verschlüsselten
  Export zusätzlich durch die Export-Passphrase. Diese ist eine eigene, neue
  Passphrase und nicht die der Mangrove-ID – Oberfläche und Passphrase-Dialog
  sagen das ausdrücklich. Die Mangrove-Passphrase bleibt auch nach einem Import
  nötig, um den Schlüssel zu entsperren und zu signieren. Veröffentlichte
  Bewertungen bleiben draußen, sie sind bei Mangrove kanonisch und werden über
  `kid` abgeglichen. Ein offener Export ist JSON
  (`open-maps-data-<datum>.json`); verschlüsselt ist derselbe Umschlag mit
  PBKDF2-HMAC-SHA256 und AES-256-GCM (`open-maps-data-<datum>.enc.json`).
  Krypto und Umschlag liegen in `packages/core` (`SecretBox`,
  `PassphraseCipher`, `UserDataFile`); Export und WebDAV-Sync nutzen dieselben
  Primitive statt eigener Kopien. Der Sync nimmt denselben Umschlag mit einer
  eigenen Sync-Passphrase (`UserDataFile.encode`/`decode`), nicht den Schlüssel
  aus der Identität.
- **Import führt zusammen, statt zu überschreiben.** Je Ort und je Liste
  gewinnt die jüngere `updatedAt`; bei Gleichstand bleibt der lokale Stand.
  Listen tragen `updatedAt` deshalb seit dieser Stufe (alte Ablagen lesen das
  Anlagedatum). Grabsteine sind normale Einträge: ein Löschen setzt sich nur
  durch, wenn es neuer ist. Vor dem Schreiben zeigt die App eine Vorschau mit
  Zahl der übernommenen, beibehaltenen und **ersetzten** Einträge und verlangt
  ausdrückliche Zustimmung; „Erst exportieren" sichert den aktuellen Stand
  vorher. Enthält die Datei einen Signaturschlüssel, entscheidet ein eigenes
  Häkchen, ob er übernommen wird; ohne Häkchen bleibt der lokale Schlüssel
  unverändert. Soll er übernommen werden, fragt die App **vor dem Schreiben**
  nach der **Passphrase der Mangrove-ID** (nicht der Export-Passphrase), prüft
  damit den Umschlag und entsperrt den Schlüssel. Schlägt das fehl oder bricht
  der Nutzer ab, wurde noch nichts geschrieben: Ein Popup sagt, dass der Import
  abgebrochen ist und er es erneut oder ohne Mangrove-ID versuchen kann. Erst
  nach erfolgreicher Prüfung werden Orte, Listen, Einstellungen und Schlüssel
  übernommen und die eigenen Bewertungen abgerufen. Ersetzt der Schlüssel einen
  anderen, warnt der Dialog davor und die Liste der veröffentlichten
  Bewertungen wird geleert, weil die alten Signaturen nicht mehr passen.

- **Nickname ist Sache der ID, nicht der App.** Jede ID trägt ihren eigenen
  Namen im Umschlag und ändert ihn über ihr Menü („Nickname ändern"). Er wird
  bei jeder Veröffentlichung als `metadata.nickname` mitgeschickt (höchstens 50
  Zeichen, leer heißt weglassen). So tragen die Bewertungen verschiedener IDs
  nicht denselben Namen. Ein Profil wäre
  der elegantere Weg – das braucht aber eine DID als Subjekt, und die hat ein
  lokaler Schlüssel nicht; er kommt nur über den Signer. Der
  Zustimmungsdialog nennt deshalb vor jedem Einreichen den Namen, der
  mitgeht, oder sagt, dass die Bewertung anonym erscheint. `client_id` geht
  immer mit: der Standard verlangt sie nicht, der Server ergänzt sie sonst
  selbst, und sie benennt die App im Mangrove-Ökosystem. Die Bewertungsliste
  zeigt sie trotzdem nicht als Autor – ohne Nickname steht dort „Anonym".

- **Ein POI lässt sich merken und wieder entfernen.** Der Lesezeichen-Knopf
  steht rechts neben der Kategorie, der Drei-Punkte-Knopf daneben; er wird zu
  „Ort entfernen", sobald der POI gespeichert ist, und bleibt
  im Blatt stehen (früher schloss „Merken" das Blatt). Ob ein POI gespeichert
  ist, findet das Blatt über `sourceRef`, sonst über die Duplikatregel (25 m,
  gleicher Name); eine private Bewertung speichert den Ort ebenfalls. Entfernen
  ist ein Tombstone (`deletedAt`), keine Löschung – so bleibt ein Sync
  möglich; die Bewertung bei Mangrove rührt es nicht an.
- **Nachgefragt wird nur bei einem eigenen Ort.** Ein POI aus OpenStreetMap
  bleibt auf der Karte stehen, wenn das Lesezeichen zurückgenommen wird – der
  Hinweis „wird von deiner Karte genommen" wäre dort schlicht falsch, und ein
  Tipp auf das Lesezeichen merkt ihn wieder. Nur ein eigener Ort verschwindet
  wirklich (`PlaceSource.self`), und nur er fragt vorher nach – im Ortsblatt wie
  am POI. Eine private Bewertung oder Notiz geht beim Entfernen trotzdem mit,
  sie hängt an diesem Datensatz; die veröffentlichte Bewertung bleibt.
- **Die private und die veröffentlichte Bewertung sind getrennt.** Oben steht
  die private Bewertung am Ort (`myRating`, `note`), unten die eigene Bewertung
  bei Mangrove mit eigenen Sternen und eigenem Text. Beim ersten
  Veröffentlichen ist die öffentliche Fassung mit der privaten vorbelegt;
  danach gehen beide Wege auseinander, ohne dass einer den anderen
  überschreibt. Die öffentliche Fassung liegt in `PublishedReviewStore` unter
  `mangrove.published`, nach Subjekt geordnet, und trägt die Kennung der
  Bewertung (den dritten Teil ihres JWT).
- **Bilder gehören zu genau einer der beiden Bewertungen.** Die private
  Bewertung trägt ihre Bilder in `Place.images`, die veröffentlichte in
  `PublishedReview.images`. Die privaten hängen am Ort und wandern deshalb in
  Export und Import; die veröffentlichten sind bei Mangrove kanonisch und
  kommen über den Abgleich zurück. Mangrove liest Bilder als Objekte mit `src` und optionalem
  `label` (höchstens fünf). Der Dateidialog schreibt jedes Bild über ein Canvas
  neu als JPEG (längste Kante 1000 px). Damit fallen **alle Metadaten** weg –
  EXIF, GPS, Kamera und Aufnahmezeit –, bevor ein Bild gespeichert oder zu
  `files.mangrove.reviews` hochgeladen wird. Der Upload läuft beim
  Veröffentlichen im selben Versuch wie das Signieren; erst danach steht die
  öffentliche Adresse in der Bewertung. Über „Bilder hinzufügen" lässt sich die
  jeweils andere Seite ausdrücklich übernehmen, aber nur, wenn dort Bilder
  liegen – die private Bewertung wird nie stillschweigend mitveröffentlicht.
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
  dasselbe. Damit bleiben auf der Karte nur Norden, Einstellungen, Meine Orte
  und Standort. „Norden" dreht die Karte zurück auf 0°; ohne den Knopf ist nach
  einer Drehgeste unklar, wo Norden liegt.
- **Die Karte bekommt keine Gesten, die der Oberfläche gelten.** Die Karte ist
  ein HTML-Element unter der Flutter-Ebene; ohne Riegel bewegt sie sich beim
  Scrollen in einem Blatt oder Dialog mit. Ein `PointerInterceptor` je Blatt
  wurde dabei mehrfach vergessen, deshalb steht der Riegel jetzt zentral: ein
  `NavigatorObserver` (`apps/app/lib/src/map/map_pointer.dart`) schaltet die
  Karte per `pointer-events: none` ab, solange eine Route über ihr liegt – die
  eigenen Bedienelemente der Karte eingeschlossen, die sich per CSS selbst
  wieder anschalten. Gilt damit für jedes Blatt und jeden Dialog, auch für
  neue; die Regeln für neue Oberflächen stehen in `AGENTS.md`.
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

- **POI-Meldungen sind OSM-Notizen, kein direkter Datensatz-Edit.** Ein
  Korrekturvorschlag ist ein Gespräch mit Mappern, keine Schreiboperation:
  Notizen sind anonym erlaubt (außer IP-Sperre und ModerationZone), CORS ist
  offen, und die API liefert Stand und Kommentare zurück. Die App hält den
  eigenen Vorschlag als `PoiReport` fest, damit er in der Liste, im Ortsblatt
  und im Export steht.
- **Der Notiztext entsteht in `packages/core`** (`OsmNoteText`), obwohl er nur
  eine Zeichenkette ist. Er muss in beiden Sprachen und je Meldungstyp prüfbar
  sein, ohne Widgets und ohne Netz; die Formulierungen sind der Teil, der über
  die Qualität der Meldung entscheidet.
- **Ein Fehlschlag wird nicht automatisch wiederholt.** Notizen sind
  Mensch-zu-Mensch; ein Zeitgeber würde im Hintergrund Dinge veröffentlichen,
  die der Nutzer nicht mehr sieht. Der Text bleibt gespeichert, „Erneut senden"
  steht im Ortsblatt und in der Meldungsliste. 429 von OSM ist der
  Regelfall für eine gesperrte Adresse und bekommt eine eigene Meldung.
- **`hiddenOnMap` statt Löschen.** Ein gemeldeter Ort soll auf der Karte nicht
  stören, aber auch nicht verschwinden: Karte und Suche filtern ihn, „Meine
  Orte" und die Meldungsliste behalten ihn, der Schalter holt ihn zurück. Das
  Feld reist im `Place`-JSON mit und braucht keinen eigenen Exportweg.
- **Das OSM-Konto ist optional und hinter Konfiguration.** Ohne
  `OSM_CLIENT_ID`/`OSM_REDIRECT_URI` gibt es keinen Anmeldeknopf; der Code
  bleibt gebaut und getestet. Ein Zugangsmittel ist das Token der einzige
  Nutzerdatensatz, der bewusst nicht exportiert wird; der zuletzt verknüpfte
  Name schon, damit ein Import „bitte erneut anmelden" sagen kann statt
  „angemeldet".
- **Die Meldungsliste sitzt in den Einstellungen, nicht in „Meine Orte".**
  „Meine Orte" sammelt Orte, die Meldungsliste verwaltet Vorschläge samt Stand
  und Sichtbarkeit. Zwei verschiedene Dinge, zwei Einstiege.
- **Einstellungen sind nach Datenquelle gruppiert:** App (Sprache, Daten,
  Dienste, Rechtliches), Mangrove-Bewertungen, OpenStreetMap (Konto, Meldungen)
  und Wikipedia. Vier Hauptzeilen statt zehn; „Zurück" führt in die Gruppe,
  nicht gleich in die Übersicht.
- **Blätter wachsen und schrumpfen animiert** (`SmoothSize`, 220 ms): beim
  Seitenwechsel in den Einstellungen, in „Meine Orte" und im Melde-Blatt.
  Modale Blätter nehmen die Höhe ihres Inhalts; ohne Animation springt die
  Unterkante, sobald eine Seite kürzer oder länger ist.
- **Der Ort trägt Adresse, Website, Telefon und Öffnungszeiten selbst.** Dieselben
  Angaben, die ein OSM-Vorschlag abfragt, stehen schon im Editor, in der Gruppe
  „Weitere Angaben (optional)", und bleiben am Ort (`Place.address` und
  Geschwister). Eine Meldung an OSM legt sie vor, statt sie erneut zu verlangen
  (`Place.osmAttributes`); auch der Weg über den Drei-Punkte-Knopf am gemerkten
  POI nimmt sie mit. Es sind Nutzerdaten und gehen deshalb in Export und Import
  mit – `user_data_test.dart` prüft die Runde.
- **Löschen fragt im Blatt selbst nach, nicht in einem Dialog.** Das Detail-Blatt
  ist ein eigener `OverlayEntry` über den Routen; ein `showDialog` von dort
  landet **hinter** dem Blatt und ist nicht bedienbar (im Test aufgefallen).
  Deshalb ersetzt die Rückfrage („Ort entfernen?") den Kopf des Blattes — und
  zwar **nur bei einem eigenen Ort**: ein gemerkter POI aus OSM bleibt auf der
  Karte stehen und lässt sich mit einem Tipp neu merken, er braucht keine
  Rückfrage. Der Editor darf weiter einen Dialog
  benutzen – er liegt als eigene Route über allem.
- **Alle fremden Adressen stehen in einer Datei je Umgebung.** `Services`
  (`apps/app/lib/src/config/services.dart`) bündelt Photon, Nominatim,
  Wikipedia, Mangrove und die Overpass-Endpunkte, `OsmEndpoints` zusätzlich
  Website/API/OAuth und die daraus gebauten Notiz- und Editor-Links. Adapter
  kennen keine Hosts mehr; `packages/core` bleibt URL-frei. Tests und Umgebungen
  tauschen die Werte über `--dart-define`, ohne Codeänderung.
- **Bis auf Weiteres ist OSM auf dem Dev-Server die Vorgabe.** Notizen,
  Statusabruf und Links betreffen die Testdatenbank; Produktion nur mit
  `OSM_PRODUCTION=true`. Welche Adressen gerade gelten, zeigt die App unter
  Einstellungen → Externe Dienste – dieselbe `Services`-Instanz, mit der die
  Adapter laufen, keine zweite Liste.
- **Adressen sind zur Laufzeit austauschbar.** `Services` ist ein lebendes
  Objekt: Adapter bekommen es einmal und lesen beim Aufruf, `OsmAuth`,
  `OsmNotes` und die Overpass-Suche holen sich ihre Adressen ebenfalls erst
  dann. Ein Wechsel wirkt damit ohne Neustart. Gespeichert werden nur
  Abweichungen (`services.overrides` in der Ablage, `ServiceOverrides` in
  `config/service_overrides.dart`); „Voreinstellung laden" entfernt sie und
  damit gilt wieder der Stand des Baus aus `--dart-define`. Zusätzlich tragen
  die Caches von Nominatim, Wikipedia und Mangrove den Host im Schlüssel –
  sonst antwortete nach einem Wechsel noch der alte Server.
- **Eine Adresse ersetzt die alte nur nach bestandener Prüfung.** Der
  `ServiceProbe` macht dafür je Quelle einen harmlosen Leseaufruf (Photon
  `/api/`, Nominatim `/search`, Wikipedia `siteinfo`, Mangrove `/reviews`,
  OSM `capabilities`, Overpass `node(1)`). Schlägt er fehl, bleibt der Dialog
  offen und nichts wird geschrieben; im Browser ist CORS die häufigste Ursache,
  die Meldung sagt das. Erlaubt ist `https`, dazu `http` nur für `localhost`
  und `127.0.0.1` (eigener Testserver; im Browser blockt Mixed Content das
  meist trotzdem). Zugangsdaten in der Adresse und Query/Fragment werden
  abgelehnt.
- **Der Kartenstil ist Teil derselben Einstellung.** Das Menü bietet die
  OpenFreeMap-Stile (Liberty als Vorgabe) und „Eigene Adresse". Ein Stil wird
  nur übernommen, wenn er JSON der Version 8 mit Quellen ist und die
  Quellenangabe geklärt ist: entweder steht sie in `sources.*.attribution`
  oder – bei den bekannten Presets – im mitgelieferten Profil. Die App zeigt
  `ProviderProfile.attribution` als kleine Zeile unten links, weil die
  OpenFreeMap-Stile selbst keine tragen. Ein eigener Stil mit eigener Angabe
  im JSON braucht nichts weiter; fehlt sie, fragt der Dialog nach einer
  **Quellenangabe**, die dann an derselben Stelle erscheint. Eine bloße
  Stil-URL genügt nicht – die ODbL verlangt den Hinweis auf die Datenquelle. Ein Wechsel baut `MapLibreMap` neu
  auf und behält Mittelpunkt und Zoom; eigene Layer (Orte, Treffer, Standort,
  Bewertungen) werden danach neu angelegt. Die POI-Hervorhebung hängt an
  Layernamen mit `poi` – ein fremder Stil ohne solche Namen verliert nur sie.
- **Hausnummern kommen aus den Kacheln, nicht aus dem Stil.** Die
  OpenFreeMap-Stile enthalten den Vektor-Layer `housenumber` (ab Kachel-Zoom
  14), zeichnen ihn aber nicht. Deshalb legt die App beim Stilwechsel selbst
  eine Beschriftung darüber: ab Zoom 17, Zahl mit weißem Hof, Kollisionen
  blendet MapLibre aus. Fehlt der Layer in einem eigenen Stil, schlägt nur
  dieser Versuch fehl; die übrige Karte bleibt. Ein Tipp auf die Zahl öffnet
  das Adressblatt: die Adresse kommt per Rückwärtsauflösung, die Nummer bleibt
  Ersatztitel, wenn keine Antwort kommt.
- **Ein OSM-Serverwechsel verwirft die Anmeldung nur mit Zustimmung.** Website
  und API bestimmen OAuth und Token; wechseln sie, fragt die Oberfläche vorher
  und meldet erst nach ausdrücklichem Ja ab (Token, Name, offene
  Anmeldedaten). Betrifft auch „Voreinstellung laden". Der Import fragt nicht
  einzeln, sagt es aber in der Vorschau (`osmSignOut`).
- **Dienste-Adressen wandern mit Export und Import.** Sie stehen als
  `services` in `UserSettings` und damit im Datenbestand. Der Import prüft nur
  syntaktisch und ruft bewusst keinen Server – offline muss funktionieren. Ein
  Wechsel der OSM-Adresse meldet dabei ab; die Vorschau nennt das.
- **Auslieferung über GitHub Pages, gebaut in Actions.** Pages liefert unter
  einem Unterpfad aus, deshalb baut der Workflow mit
  `--base-href /open_maps/`; sonst unverändert über `tools/web/build.js`, damit
  Start-Cache, Inhalts-Hashes und `pois/` dieselben bleiben wie lokal. Deployt
  wird nur `master`: die Adresse ist auch der Ablageort der Gerätedaten, jede
  Vorschau-URL hätte einen eigenen, leeren Bestand. Pages für ein privates Repo
  gäbe es nur mit Pro, darum ist das Repo öffentlich; Schlüssel entstehen erst
  auf dem Gerät und stehen nicht im Repo.

- **Sync: eigene Sync-Passphrase, kein Schlüssel aus der Identität.** HKDF über
  den Identitätsschlüssel wäre ein Zirkel, sobald die
  Mangrove-ID selbst im Sync-Dokument liegt: Das neue Gerät müsste die Datei
  öffnen, um die ID zu bekommen, und bräuchte dafür die ID. Deshalb derselbe
  Umschlag wie beim Export (`UserDataFile.encode`/`decode` mit Passphrase,
  PBKDF2-HMAC-SHA256 + AES-256-GCM), ohne neue Krypto. Die Sync-Passphrase
  liegt nur im Arbeitsspeicher und wird nach einem Neustart einmal erfragt; die
  Zugangsdaten (Adresse, Benutzer, App-Passwort) stehen in der lokalen Ablage
  und bewusst nicht in `UserSettings` – also nie in Export oder Import. Wird
  statt der Datei ein Ordner eingetragen (Schrägstrich am Ende oder letztes
  Pfadstück ohne Endung), fragt die Oberfläche und ergänzt `sync.enc`; ein
  Ordner ist ein gültiger Einstieg, kein Fehler. Bei Nextcloud ist der
  **Anmeldename** (oft die E-Mail) einzutragen, nicht die Benutzer-ID aus dem
  Pfad – live geprüft.
- **Ein Dokument, feldweiser Drei-Wege-Abgleich.** `SyncBase` merkt sich je
  Eintrag `feld → Hash` (aus `toJson`, SHA-256), keine Werte und keine
  Bilddaten. Nur eine Seite weicht von der Basis ab → diese Änderung gilt. Beide
  weichen ab → der Konfliktdialog fragt je Feld (lokal, Server, beide); „beide"
  legt die unterlegene Fassung als Kopie „(Konflikt)" an. Gibt es keinen
  gemeinsamen Stand (etwa nach einem früheren Export/Import), fragt der ganze
  Eintrag, statt Felder zu raten. Meldungen an OSM bleiben ganz: `state`,
  `noteId` und `sentAt` sind ein Zustandsautomat, den Feld-Mischen in unmögliche
  Kombinationen bringen könnte. Einstellungen werden je Schlüssel gemischt;
  haben beide Seiten denselben Schlüssel anders gesetzt, gewinnt der lokale
  Wert und das Ergebnis nennt ihn. Export/Import bleibt beim bisherigen
  `UserDataMerge` (jüngere `updatedAt` gewinnt), weil dort keine Basis vorliegt.
- **Nichts wird ohne Entscheidung geschrieben.** Der Abgleich rechnet im
  Speicher; erst nach der Antwort (oder wenn es keinen Konflikt gibt) geht die
  Datei mit `If-Match` zum Server und danach in die Ablage. Die Basis wandert
  erst nach erfolgreichem `PUT`; ein `412` holt neu und mischt erneut. Der
  automatische Lauf (Schalter „nach jeder Änderung") hält bei einem Konflikt an,
  ohne zu schreiben, und die Statuszeile sagt es – niemand wird beim Tippen von
  einem Dialog unterbrochen. Fehlt die Sync-Passphrase in der Sitzung, wartet
  auch der automatische Lauf.
- **Mangrove-IDs reisen mit und werden nur ergänzt.** Der Schalter
  „Mangrove-ID mitsynchronisieren" ist die Vorgabe; aus heißt: weder lesen noch
  schreiben, eine ID auf dem Server bleibt unangetastet. Sonst werden die
  Umschläge beider Seiten vereinigt: gleiche Kennung = dieselbe ID, der lokale
  Umschlag bleibt; neue IDs kommen hinzu. Es gibt keinen Ersetzen-Dialog mehr.
  Die Haupt-ID bleibt eine manuelle Wahl; ohne Wahl ist es die jüngste ID.
- **Mehrere Mangrove-IDs, eine Haupt-ID.** Neue Bewertungen signiert nur die
  Haupt-ID. Ältere Bewertungen tragen ihre signierende ID in
  `PublishedReview.identity` und werden mit genau dieser ID geändert oder
  gelöscht. Bei aktivem „Profilbildung verhindern" fragt die App nach der
  eingestellten Zahl (Vorgabe 7) vor der nächsten neuen Bewertung, ob eine neue
  ID angelegt werden soll. Über das Menü der ID („Bewertungen anzeigen") listet
  die App die veröffentlichten Bewertungen genau dieser ID – dieselben Einträge
  wie in „Meine Orte", nur eingegrenzt. Wird eine ID entfernt, vergisst die App
  ihre veröffentlichten Bewertungen lokal (`PublishedReviewStore.forget`): ohne
  ihren Schlüssel ließen sie sich hier nicht mehr ändern oder löschen, deshalb
  stehen sie auch nicht mehr in „Meine Orte". Bei Mangrove bleiben sie; kehrt
  die ID über eine Sicherung zurück, holt ein Abgleich sie wieder.
- **Sicherung ist Sache der IDs.** „Jetzt sichern" in den Einstellungen schreibt
  eine Datei mit **allen** IDs (dieselbe Sammeldatei wie „Alle IDs sichern"),
  damit die Pflichtsicherung den ganzen Bestand abdeckt. Jede einzelne ID lässt
  sich zusätzlich über „Jetzt sichern" in ihrem Menü als `.mangrove-id` sichern.
  Der Knopf „Alle IDs sichern" in der Knopfreihe ist entfallen – derselbe
  Effekt, zwei Knöpfe waren zu viel; die Sammeldatei entsteht außerdem im
  Sicherungsdialog vor dem ersten Veröffentlichen und als Vorschlag nach dem
  Ändern der Master-Passphrase, weil die dann alle betrifft.
- **Ein Umschlag je ID, eine Master- oder eine eigene Passphrase.** Jede ID
  bleibt einzeln als `.mangrove-id` sicherbar; eine gemeinsame Datei enthält
  alle Umschläge ohne Orte. „Aus Sicherung wiederherstellen" liest beide
  Formate: die einzelne `.mangrove-id` (Passphrase der ID) und die Sammeldatei
  (Passphrase der Datei; die Umschläge darin bleiben mit ihrer jeweiligen
  Passphrase verschlossen und werden nur ergänzt). Neue Umschläge nutzen
  Argon2id (`v: 2`) mit AAD
  über KDF-Parameter, Salz und `kid`; `v: 1` (PBKDF2) bleibt lesbar. Auch der
  verschlüsselte Datenexport nutzt Argon2id (Umschlag `v: 2`); alte
  PBKDF2-Exporte bleiben lesbar. Eine Passphrase-Änderung versiegelt neu und
  markiert die alte Sicherung als veraltet – sie bleibt mit der alten
  Passphrase gültig.
- **CORS bleibt der bekannte Haken – deshalb gibt es den Sync nur in den
  Apps.** Im Browser scheitert WebDAV an Nextcloud meist an fehlenden
  `Access-Control-Allow-Origin`-Headern für `PUT`, `MKCOL`, `Authorization` und
  `If-Match`; der Vorflug `OPTIONS` bekommt sogar 401, weil er keine Anmeldung
  trägt. Safari auf dem iPhone kann man nicht umgehen (jeder Browser dort ist
  WebKit). Deshalb ist der Abgleich an `!kIsWeb` gebunden (`syncSupported`):
  Im Web-Bau werden Controller, Zuhörer und Einstellungsabschnitt gar nicht
  erst angelegt; Export und Import bleiben der Weg im Browser. Ein Proxy gibt
  es nicht, weil er die Zugangsdaten sehen würde. Für einen Web-Betrieb müsste
  der WebDAV-Server den Vorflug beantworten und `ETag` freigeben, oder die App
  müsste unter derselben Herkunft laufen.
