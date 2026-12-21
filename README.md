# TrueSpeed

Entspanntes Open-World-Speedgame im Anime-Look. Du startest zu Fuß, steigst aufs Hoverboard,
das sich in ein Bike verwandelt, und hebst am Ende ab. Der Planet ist wirklich rund: 200 km Umfang.

## Starten

- `Spielen.bat` doppelklicken. Beim ersten Mal lädt sie Godot 4.8 (etwa 70 MB, von der offiziellen
  GitHub-Seite) nach `_godot`. Es wird nichts installiert.
- `Editor.bat` öffnet das Projekt im Godot-Editor. Dort startet F5 das Spiel.

## Steuerung

| Taste | Wirkung |
|---|---|
| W A S D, Maus | Fahren, lenken, bremsen, umsehen |
| E, linke Maustaste oder Mausrad hoch | Hochschalten |
| Q oder Mausrad runter | Herunterschalten |
| Leertaste | Springen. Im Flug: steigen. Im Wasser: raus aufs Board |
| Maus im Flug | Nase hoch und runter |
| Strg, C oder rechte Maustaste | Abtauchen, im Flug sinken |
| F | Automatisch fahren |
| M | Weltkarte (ziehen dreht, Mausrad zoomt) |
| R | Zurück zum Start |
| Esc | Menü (die Welt läuft weiter), Lautstärke, Einstellungen |

Gamepad: linker Stick lenken, RT Gas, RB / LB schalten, A springen, B abtauchen, Y automatisch, Back Karte.

## Gänge

| Gang | Modus | ab | bis |
|---|---|---|---|
| 1 | Laufen | 0 | 15 km/h |
| 2 | Board | 0 | 450 km/h |
| 3 | Bike | 400 km/h | Mach 1 |
| 4 | Flug | 1.150 km/h | Mach 3 |

Zwischen zwei Schaltvorgängen liegt eine halbe Sekunde. Wer kurz nach dem Signal schaltet, bekommt
etwas Extraschub, aber nie über das Limit des Gangs. Zurückgeschaltet wird nur von Hand, außer im
Flug zu nah am Boden. Der Magnet hält in Gang 2 und 3 immer.

## Strecken

- Zwei Highways kreuzen sich an zwei Stellen. Sie halten die Spur und fahren Mach 4.
  Runter geht es mit Leertaste, S oder kurzem Halten von A oder D.
- Pipelines (orange auf der Karte): Kurven an der Wand, am Ende eine Rampe.
- Loopings, Spiralen, Schrauben, Brücken, Achterbahnen (pink): einfach in den Eingang fahren.

## Feintuning

Tempo, Beschleunigung, Magnet, Bremsen, Wasser: oben in `scripts/runner.gd` (Tabelle `GEARS`).
Kamera: `chase_camera.gd`. Tageslänge und Farben des Himmels: `daylight.gd`. Lautstärke der Gänge
zueinander: `GEAR_DB` in `sounds.gd`.

## Aufbau (`scripts/`)

- `planet.gd`: Kugel aus Kacheln, die in Hintergrund-Threads nachladen. Die Höhe ist eine Formel, es
  gibt keine Physik-Kollisionen, deshalb kann man auch bei Mach 4 nicht durch den Boden fallen.
  Wer `height()` oder `biome()` ändert, muss danach die Karte neu zeichnen:
  `godot --headless --path . -s tools/bake_map.gd`
- `highway.gd`: Verlauf der Magnetbahn. Die Kurve `sway` steht ein zweites Mal in `shaders/map.gdshader`.
- `pipeline.gd` und `stunt.gd`: Form der Pipelines und Loopings. `places.gd` verteilt sie, dazu Schilder
  und Gebietsnamen.
- `runner.gd` Bewegung, `runner_model.gd` Figur und Posen, `craft.gd` Board, Bike und Flügel.
- `main.gd` verbindet alles, `hud.gd` Anzeige, Karte und Menü, `sounds.gd` berechnete Klänge.
- `shaders/toon.gdshaderinc` und `outline.gdshader`: Lichtstufen und Konturlinien für den Anime-Look.

## Dauertest

`godot --headless --max-fps 60 --path . -s tests/soak.gd -- 80` lässt einen Bot durch alle Gänge fahren.
