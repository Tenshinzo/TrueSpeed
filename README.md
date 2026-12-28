# TrueSpeed

*Gotta Speed quick!*

An open-world game about speed and light. You are a robot Runner on a small round planet, 200 km around. You start on
foot, hop on a hoverboard that transforms into a bike, and finally take off. Whoever stays in the dark too long fades.
Bring the light back to five cities, alone or with up to seven friends.

## Play

Download `TrueSpeed-Windows.zip` from [Releases](https://github.com/Tenshinzo/TrueSpeed/releases/latest), unzip it and
start `TrueSpeed.exe`. The game downloads and installs new versions by itself (you can turn that off on the **Game** page). The exe is
not signed, so Windows may ask for confirmation the first time.

From source: `Spielen.bat` downloads Godot 4.8 (about 70 MB) to `_godot` the first time and starts the game.
`Editor.bat` opens the project in the editor.

## Trial tracks

Esc, page **World**, then **Ride**. The clock starts at the first arch, R starts over at any time. Tracks are board only.

- The sun bar is your energy. Sunlight and techniques fill it, and the fuller it is, the faster you can go.
- **Slope surf:** hold Ctrl downhill, let go as the slope climbs again.
- **Drift boost:** hold the drift until the ring is full, then let go.
- **Perfect landing:** touch down along the slope instead of slamming into it.
- **Near miss:** pass trees, rocks and poles closely at speed.
- Repeating the same technique brings less and less. A crash costs energy.

## More to do

- **Seals teach moves:** the first one Double Jump, the second one Slam (X in the air). Both are off on timed tracks.
- **Practice spots:** a glowing ring near every town, 30 seconds for one technique. New medals pay in materials.
- **Gold** on every track of a city earns a board nobody sells.
- **Twin Lights:** a dark track for two. One holds the mirror and lights the way, H passes it on.
- **Shadow Tag:** the host starts it on the **Players** page.
- **Workshop** at the north pole, stories and hats in the towns, the world round, and the Master Trial at the south pole.

## Light up the cities

- The first ride leads out of the old Runner Bunker: ten halls, each teaches one move. Skip it or repeat it in the menu, page **Game**. You can play with others once it's finished or skipped.
- The way out ends at the base on the north pole, where it never gets dark. The marker leads to the first city, Stonebridge.
- Two tracks end at Light Anchors there. Finish both, at any speed: the Lighthouse goes on and the city stays bright at night.
- What burns, burns for everyone in the world. The city's Seal is personal: you only get it for tracks you finished yourself.
- The world is saved on the host's PC (`user://world.cfg`). Guests see it while they visit and return to their own world.
- Playing alone, the menu and the map stop time. With other players the world keeps going.
- Page **World** also starts a new world: cosy, normal or hard sun.

## Shadow and night

- Sunlight fills your energy. The shadow of a mountain empties it in 30 s, the night in 15 s, night flight in 10 s.
  Trees and houses are harmless. The bar shows how many seconds are left.
- A day takes 30 minutes. The north pole never gets dark, nights grow longer towards the south.
- At zero you fade within 3 s. Light saves you; otherwise you wake at the last bright place.
- Your cargo stays where you faded. It sends a radio signal and shows on the map. You get one chance to fetch it.

## Play together

- Esc, page **Players**: open your own world or join an open one, up to 8 players. Whoever opened the world is the
  host. If the host leaves, everyone keeps playing on their own.
- **Jump there** takes you to another player, if you are both in a safe place and you carry no cargo.
- Enter opens the chat. V switches the microphone on and off, the symbol next to the minimap shows its state.
  It is always off after starting the game. Others can hear you up to 600 m away, louder the closer they are.
- The connection goes directly to the host. The host and guests can see each other's IP address.

## Controls

| Key | Action |
|---|---|
| W A S D, mouse | Ride, steer, brake, look around |
| Left mouse button or Shift | Drift, hold it to charge a boost |
| S, S and drift key | Brake gently, emergency stop |
| E or mouse wheel up | Shift up |
| Q or mouse wheel down | Shift down |
| Space | Jump. In flight: climb. In water: back onto the board |
| Mouse in flight | Nose up and down |
| Ctrl, C or right mouse button | Surf slopes, dive, descend in flight |
| X | Slam (after two Seals) |
| H | Share energy, pull a fading friend back |
| F | Auto ride |
| M | World map (drag to rotate, mouse wheel to zoom, right click sets or removes the waypoint) |
| G | Talk to a client, deliver packages |
| I | Inventory |
| R | Back to the start, on a track: try again |
| Enter or T | Chat |
| V | Microphone on and off |
| Esc | Menu (the world keeps running), volume, settings, report a bug |

Gamepad: left stick steer, RT throttle, LT drift, RB / LB shift, A jump, B dive, Y auto ride, X client, D-pad up inventory, Back map.

## Gears

| Gear | Mode | from | to |
|---|---|---|---|
| 1 | Run | 0 | 29 km/h |
| 2 | Board | 0 | 250 km/h, 450 with energy |
| 3 | Bike | 210 km/h | 750 km/h, Mach 1 with energy |
| 4 | Flight | 1,150 km/h | Mach 1.5, Mach 3 with energy |

There is half a second between two shifts. Shifting right after the signal gives a small boost, but never beyond the
limit of the gear. You only shift down by hand, except when flying too close to the ground. The magnet always holds
in gears 2 and 3.

## Highways

- Five glass tunnels can connect the lit cities. You build them together: open the map, pick a line and donate coins and
  materials. The names of everyone who helped stand at the on-ramp. Top speed is Mach 4.
- The only way in and out is by on-ramps and exits. Ride through the yellow arch at full speed, then you follow the lane automatically.
- A and D change lanes. On the outer lane you take the next exit automatically. S brakes. No flying or jumping inside.

## Crashes

Trees, rocks, walls, pillars and slopes that are too steep throw you off if you hit them at more than about 110 km/h. Below that you just bounce off.
Rider and vehicle then fly on separately. You get up on foot, and E puts you back on the board.

## Tips

Every new situation is explained once at the bottom of the screen. The tip stays for at least 8 seconds and until you
have done the action. You can turn tips off or show them again in the menu under **Game**.

## Deliveries

- Every town has a client at a stand with an exclamation mark. Stop there and press G.
- You carry up to three packages. Each has up to three traits, for example Fragile, Heavy or Express.
- A package is never lost: its condition never drops below 50%, and late Express packages pay less.
- If you jump to the start or to other players with cargo, those packages pay half.

Packages, traits and pay are at the top of `scripts/orders.gd`, damage is in `scripts/courier.gd`.

## Terrain

Mountains with ridges and passes, hills and flat land. The deserts have dunes, mesas with a ramp on one side and an
edge on the other, and round dry valleys you can ride like a half-pipe. Steep edges and sharp crests launch you on
their own, and a jump just before a crest carries further.

## Tuning

Speed, acceleration, magnet, brakes, water: top of `scripts/runner.gd` (table `GEARS`).
Camera: `chase_camera.gd`. Day length and sky colors: `daylight.gd`. Volume of the gears relative to
each other: `LOOP_DB` in `sounds.gd`.

## Structure (`scripts/`)

All text shown in the game is in English. Comments in the code are in German.

- `planet.gd`: a sphere made of tiles that load in background threads. The height is a formula and there are no physics
  collisions, so you can't fall through the ground even at Mach 4.
  After changing `height()` or `biome()`, redraw the map:
  `godot --headless --path . -s tools/bake_map.gd`
- Place towns, ruins and country roads again, needed after changing the terrain, the highways or the town names:
  `godot --headless --path . -s tools/bake_country.gd`
- `highway.gd`: course and roadway of the highways. The curve `sway` exists a second time in `shaders/map.gdshader`.
- `roads.gd` lays out on-ramps, exits and junctions, `ramp.gd` is a single ramp. `places.gd` puts them into the world,
  along with signs and area names.
- `guide.gd` tips. To add one: `hud.guide.show_tip(id, text, done)`.
- `runner.gd` movement, magnet and crashes, `runner_model.gd` character and poses, `craft.gd` board, bike and wings.
- `orders.gd` packages and traits, `courier.gd` delivery logic, `courier_ui.gd` its windows and display,
  `giver.gd` clients with their stands.
- `net.gd` shared session, `remote_player.gd` other players, `lan.gd` and `online.gd` connection, `mic.gd`,
  `voice_codec.gd`, `voice_out.gd` voice, `updater.gd` updates. Folder `server`: the internet lobby.
- `menu.gd` menu, `chat.gd` chat, `reporter.gd` bug reports as GitHub tickets.
- `main.gd` connects everything, `hud.gd` display and map, `sounds.gd` computed sounds.

## Soak test

`godot --headless --fixed-fps 60 --path . -s tests/extras.gd` checks practice spots, moves and rewards. `tests/party.gd` (host and gast) plays tag and rides the track for two.

`godot --headless --max-fps 60 --path . -s tests/soak.gd -- 80` lets a bot ride through all gears.
`godot --headless --path . -s tests/orders.gd` checks the deliveries.
`godot --headless --path . -s tests/shade.gd` checks shadow, night and fading.
`godot --headless --path . -s tests/course.gd` rides the trial tracks.
`godot --headless --path . -s tests/city.gd` checks Light Anchors, Lighthouse, Seal and saving.
`godot --headless --fixed-fps 60 --path . -s tests/start.gd` starts a new world and travels to the first city.
`tests/net.gd` needs two processes at once, one with `-- host` and one with `-- gast`.
`tests/pair.gd` works the same way and checks everything two players can do together.
`godot --headless --path . -s tests/sound.gd` measures the loudness of all sounds.

## Release a new version

Raise `config/version` in `project.godot`, write what is new into `releases/<version>.md`, commit and push to `main` or a
`claude/` branch. If that version has no tag yet, GitHub creates the tag and the release by itself. Without the file
nothing is published, and test builds with their own name never are.
GitHub then builds the Windows version, starts it on a real Windows, attaches it and publishes the release.
`[windows]` in a commit message runs the same check without publishing. If anything about the data sent between
players changes, also raise `PROTOCOL` in `net.gd`.
