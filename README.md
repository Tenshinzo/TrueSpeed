# TrueSpeed

*Gotta Speed quick!*

Entspanntes Open-World-Speedgame im Anime-Look. Du startest zu Fuß, steigst aufs Hoverboard,
das sich in ein Bike verwandelt, und hebst am Ende ab. Der Planet ist wirklich rund: 200 km Umfang.

## Spielen

Unter [Releases](https://github.com/Tenshinzo/TrueSpeed/releases/latest) `TrueSpeed-Windows.zip` laden, entpacken,
`TrueSpeed.exe` starten. Neue Versionen meldet das Spiel im Menü und lädt sie auf Knopfdruck. Die exe ist nicht
signiert, deshalb kann Windows beim ersten Start nachfragen.

Aus dem Quellcode: `Spielen.bat` lädt beim ersten Mal Godot 4.8 (etwa 70 MB) nach `_godot` und startet das Spiel.
`Editor.bat` öffnet das Projekt im Editor.

## Zusammen spielen

- Esc, Seite **Mitspieler**: eigene Welt öffnen oder einer offenen beitreten, bis zu 8 Spieler. Wer die Welt
  geöffnet hat, ist der Host. Verlässt er sie, spielt jeder für sich weiter.
- **Hinspringen** bringt dich zu einem Mitspieler, gleiches Tempo inklusive.
- Enter öffnet den Chat. V schaltet das Mikrofon an und aus, das Symbol neben der Minikarte zeigt
  den Zustand. Nach dem Start ist es immer aus. Andere hören dich bis 600 m, je näher, desto lauter.
- Die Verbindung geht direkt zum Host. Der Host und seine Gäste können dabei gegenseitig ihre IP-Adresse sehen.

## Steuerung

| Taste | Wirkung |
|---|---|
| W A S D, Maus | Fahren, lenken, bremsen, umsehen |
| Linke Maustaste oder Shift | Driften, für enge Kurven mit Board und Bike |
| S, S und Drifttaste | Sanft bremsen, Vollbremsung |
| E oder Mausrad hoch | Hochschalten |
| Q oder Mausrad runter | Herunterschalten |
| Leertaste | Springen. Im Flug: steigen. Im Wasser: raus aufs Board |
| Maus im Flug | Nase hoch und runter |
| Strg, C oder rechte Maustaste | Abtauchen, im Flug sinken |
| F | Automatisch fahren |
| M | Weltkarte (ziehen dreht, Mausrad zoomt, Rechtsklick setzt oder entfernt den Navigationspunkt) |
| G | Mit dem Auftraggeber reden, Pakete abgeben |
| I | Inventar |
| R | Zurück zum Start |
| Enter oder T | Chat |
| V | Mikrofon an und aus |
| Esc | Menü (die Welt läuft weiter), Lautstärke, Einstellungen, Fehler melden |

Gamepad: linker Stick lenken, RT Gas, LT driften, RB / LB schalten, A springen, B abtauchen, Y automatisch, X Auftraggeber, Steuerkreuz hoch Inventar, Back Karte.

## Gänge

| Gang | Modus | ab | bis |
|---|---|---|---|
| 1 | Laufen | 0 | 29 km/h |
| 2 | Board | 0 | 250 km/h |
| 3 | Bike | 210 km/h | Mach 1 |
| 4 | Flug | 1.150 km/h | Mach 3 |

Zwischen zwei Schaltvorgängen liegt eine halbe Sekunde. Wer kurz nach dem Signal schaltet, bekommt
etwas Extraschub, aber nie über das Limit des Gangs. Zurückgeschaltet wird nur von Hand, außer im
Flug zu nah am Boden. Der Magnet hält in Gang 2 und 3 immer.

## Autobahnen

- Zwei Glastunnel führen um den Planeten, stellenweise unter dem Meer und durch Berge. Rechtsverkehr mit zwei Spuren je Richtung, Höchsttempo Mach 4.
- Hinein und hinaus geht es nur über Auf- und Abfahrten. Sie liegen quer zur Autobahn; durch den gelben Bogen einer Auffahrt kann man mit vollem Tempo fahren. Danach fährst du von selbst auf der inneren Spur und folgst der Bahn. Wer von außen gegen das Glas fährt, stürzt.
- A und D wechseln die Spur. Auf der äußeren Spur nimmst du automatisch die nächste Abfahrt.
- An den zwei Kreuzen führen Abfahrten auf die andere Autobahn: vor der Brücke rechts ab, dahinter über
  die Schleife in die Gegenrichtung.
- S bremst. Fliegen und springen geht im Tunnel nicht.

## Stürze

Bäume, Felsen, Mauern, Pfeiler und zu steile Hänge werfen dich ab, wenn du mit mehr als etwa 110 km/h aufprallst. Darunter prallst du nur ab.
Figur und Fahrzeug fliegen dann getrennt weiter. Nach dem Aufstehen geht es zu Fuß los, E bringt dich zurück aufs Board.

## Infotexte

Jede neue Lage wird beim ersten Mal unten im Bild erklärt. Der Text bleibt mindestens 8 Sekunden und bis die
Aktion geklappt hat. Im Menü unter **Spiel** lassen sie sich abschalten oder noch einmal zeigen.

## Lieferungen

- In jeder Stadt steht ein Auftraggeber an einem Stand mit Ausrufezeichen. Halte dort an und drück G.
- Du trägst bis zu drei Pakete. Jedes hat bis zu drei Eigenschaften, zum Beispiel zerbrechlich, schwer oder Express.
- Ein Paket geht nie verloren: Der Zustand fällt höchstens auf 50 %, zu späte Expresspakete bringen weniger Lohn.
- Wer mit Fracht zum Start oder zu Mitspielern springt, bekommt für diese Pakete den halben Lohn.

Pakete, Eigenschaften und Lohn stehen oben in `scripts/orders.gd`, die Schäden in `scripts/courier.gd`.

## Gelände

Gebirge mit Graten und Pässen, Hügelland und flache Gebiete. In den Wüsten gibt es Dünen, Tafelberge mit einer
Rampe auf der einen und einer Kante auf der anderen Seite und runde Trockentäler, die man wie eine Halfpipe fährt.
An steilen Kanten und spitzen Kuppen hebt man von selbst ab, ein Sprung kurz vor einer Kuppe trägt weiter.

## Feintuning

Tempo, Beschleunigung, Magnet, Bremsen, Wasser: oben in `scripts/runner.gd` (Tabelle `GEARS`).
Kamera: `chase_camera.gd`. Tageslänge und Farben des Himmels: `daylight.gd`. Lautstärke der Gänge
zueinander: `LOOP_DB` in `sounds.gd`.

## Aufbau (`scripts/`)

- `planet.gd`: Kugel aus Kacheln, die in Hintergrund-Threads nachladen. Die Höhe ist eine Formel, es
  gibt keine Physik-Kollisionen, deshalb kann man auch bei Mach 4 nicht durch den Boden fallen.
  Wer `height()` oder `biome()` ändert, muss danach die Karte neu zeichnen:
  `godot --headless --path . -s tools/bake_map.gd`
- Städte, Ruinen und Landstraßen neu verlegen, nötig nach Änderungen an Gelände oder Autobahnen:
  `godot --headless --path . -s tools/bake_country.gd`
- `highway.gd`: Verlauf und Fahrbahn der Autobahnen. Die Kurve `sway` steht ein zweites Mal in `shaders/map.gdshader`.
- `roads.gd` legt Auf- und Abfahrten und die Kreuze an, `ramp.gd` ist eine einzelne Rampe. `places.gd` stellt
  sie in die Welt, dazu Schilder und Gebietsnamen.
- `guide.gd` Infotexte. Ein neuer Text: `hud.guide.show_tip(id, text, done)`.
- `runner.gd` Bewegung, Magnet und Stürze, `runner_model.gd` Figur und Posen, `craft.gd` Board, Bike und Flügel.
- `orders.gd` Pakete und Eigenschaften, `courier.gd` Ablauf der Lieferungen, `courier_ui.gd` Fenster und Anzeige dazu,
  `giver.gd` Auftraggeber mit Stand.
- `net.gd` gemeinsame Sitzung, `remote_player.gd` Mitspieler, `lan.gd` und `online.gd` Verbindung, `mic.gd`,
  `voice_codec.gd`, `voice_out.gd` Stimme, `updater.gd` Aktualisierung. Ordner `server`: Vermittlung fürs Internet.
- `menu.gd` Menü, `chat.gd` Chat, `reporter.gd` Fehlermeldungen als Tickets auf GitHub.
- `main.gd` verbindet alles, `hud.gd` Anzeige, Karte und Menü, `sounds.gd` berechnete Klänge.
- `shaders/toon.gdshaderinc` und `outline.gdshader`: Lichtstufen und Konturlinien für den Anime-Look.

## Dauertest

`godot --headless --max-fps 60 --path . -s tests/soak.gd -- 80` lässt einen Bot durch alle Gänge fahren.
`godot --headless --path . -s tests/orders.gd` prüft die Lieferungen.

## Neue Version veröffentlichen

`config/version` in `project.godot` erhöhen, einchecken und auf GitHub ein Release mit demselben Wert als Tag
anlegen, zum Beispiel `v0.4.1`, am besten als Vorabversion.
GitHub baut dann die Windows-Fassung, hängt sie an und schaltet das Release frei. Ändert sich etwas an der Übertragung zwischen
Spielern, auch `PROTOCOL` in `net.gd` erhöhen.
