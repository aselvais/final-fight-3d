# Steel Jaw — Rust City Brawl

A pixel-art beat 'em up made in **Godot 4.7**. The street is 3D, but every fighter, prop and pickup is a pixel-art sprite, and the game draws at 400×225 so the whole screen keeps the same chunky look.

You play **Dex "Steel Jaw" Marlowe**. Fight your way from the neon-lit downtown of Rust City to the waterfront docks, where **Baron Krome** is waiting, then follow the trail into the **Krome Steelworks** and up to the roof to face **Vulka, the Iron Matron**.

![Title screen](docs/screenshots/title.png)

## Screenshots

| | |
|---|---|
| ![Walking the downtown strip](docs/screenshots/street.png) | ![Trading blows with Skid](docs/screenshots/fight.png) |
| ![Up close with a punk](docs/screenshots/grab.png) | ![Title screen](docs/screenshots/title.png) |

| ![Conveyor and presses in the smelting hall](docs/screenshots/steelworks.png) | ![Fighting on the freight lift](docs/screenshots/lift.png) |
|---|---|
| ![Vulka on the rooftop crucible](docs/screenshots/rooftop.png) | |

## The game

- **One stage, two districts.** Six fight zones run along a 150 m street, from the shops and bars downtown to the warehouse docks. The music changes when you reach the docks and again for the boss.
- **Lock-and-clear waves.** The camera locks at each zone until you beat its waves, then a flashing **GO** arrow sends you on.
- **Fair-fight AI.** Only a couple of thugs attack at once; the rest circle around and wait for an opening.
- **Breakables.** Smash barrels, crates, trash cans and boxes to find food, which restores health, and loot worth points: cash, watches, gems and gold bars.
- **A 99-second clock**, 3 lives, continues, a saved hi-score and a time bonus when you clear the stage.

### Stage 2: Krome Steelworks

Stage 2 leans on the mix of a 3D world and pixel-art sprites:

- **The smelting hall.** A molten channel glows along the back wall, girders and columns pass in front of the camera, and open bays look out over the far end of the foundry.
- **Conveyor and presses.** A moving belt drags everyone sideways under two hydraulic presses. A flashing red plate warns before each slam, and the presses flatten thugs as happily as they flatten you.
- **The freight lift.** The hall drops away and the shaft rushes past while enemies jump down from above. At the top the walls sink and the rooftop arrives.
- **The rooftop crucible.** 3D smokestacks carry pixel-art flames, and a ladle pours steel behind the boss arena.
- **Weapons**, found in toolboxes and lockers. Each is its own sprite, swung in 3D around Dex's hand. They wear out, and you drop them when knocked down.
- **Bonuses.** Lunchbox, thermos, donut and turkey leg restore health; silver ingots and trophies are worth points; the stopwatch refills the clock; the heart gives an extra life; the flaming fist starts **Steel Rage** (10 seconds of double damage and extra speed).
- **Oil drums explode.** Break one next to a crowd. A blast you did not start hurts you too, and drums set each other off.

| Weapon | Use | Uses |
|---|---|---|
| Steel pipe | Fast, long reach; the third hit in a row knocks down | 12 |
| Sledgehammer | Slow, huge damage, always knocks down | 7 |
| Rivet gun | Shoots glowing rivets down the lane | 10 |

| Enemy | Style | Points |
|---|---|---|
| Welder (Torch, Arc, Slag, Flux) | Blowtorch burst with long reach | 600 |
| Wrench (Ratchet, Spanner, Bolts, Torque) | Keeps her distance and throws wrenches; jump them or change lane | 550 |
| Drone (Eye-7, Buzz, K-Drone, Hornet) | Hovers out of reach, dives to shock you; hit it while it is low or jump-kick it | 400 |
| **Vulka** | Boss: hammer slam with a ground shockwave (jump it), shoulder charge; at half health slag rains from above | 20,000 |

You can pick the starting stage on the title screen.

### The gang

| Enemy | Style | Points |
|---|---|---|
| Punk (Jag, Rix, Spud, Nails, Skid) | Basic brawler, punches | 300 |
| Punk II (Ziggy, Bolt, Duke, Fuzz) | Punches and kicks | 350 |
| Slick (Vex, Sly, Ace) | Fast, kicks and dashes | 500 |
| Bruiser (Moose, Tank, Bubba) | Slow, armoured, hits hard | 900 |
| **Baron Krome** | Boss: armoured, charges, can't be grabbed | 10,000 |

## Controls

| Action | Keyboard | Gamepad |
|---|---|---|
| Move | Arrows / WASD | D-pad |
| Punch (tap for combos) | J / Z | X |
| Jump (punch in the air to jump-kick) | K / X / Space | A |
| Special (costs a little health if it lands) | L / C, or Punch + Jump | B |
| Start / Pause | Enter | Start |

**Grab:** walk into a thug, then punch for knees or press **back + punch** to throw him.

## Running it

1. Install [Godot 4.7](https://godotengine.org/) (any build with the Compatibility renderer).
2. Open `project.godot` and press **Play**. The main scene is `scenes/main.tscn`.

**Web build:** the project includes a `Web` export preset that writes to `build/web/index.html`.

## Project layout

```
scenes/main.tscn        entry scene
scripts/game.gd         game director: modes, camera, waves, scoring, audio
scripts/player.gd       Dex: moves, combos, grabs, throws, special
scripts/enemy.gd        thugs and the boss, with attack-token AI
scripts/level.gd        builds the 3D street from pixel-art textures (32 texels/m)
scripts/level2.gd       stage 2: smelting hall, conveyor, presses, freight lift, rooftop
scripts/hud.gd          arcade HUD and title screen
scripts/props.gd        breakables, pickups and effects
assets/                 game-ready sprites, textures, UI, sound and music
art_src/spritelab/      source pixel art generated with SpriteLab
tools/build_spritelab.py  packs the SpriteLab art into assets/ (sprite sheets, props, logo)
tools/gen_assets.py     makes the pixel font, sound effects and procedural textures
```

## Debug shortcuts

In debug builds (running from the editor) these keys help with testing: **F2** knocks out every enemy, **F3** warps to the next fight, **F4** skips a fight, **F5** cycles weapons, **F6** starts Steel Rage and drops the boss to half health. They do nothing in release exports.

## Art and audio

The characters, props, building fronts and title logo were made with [SpriteLab](https://spritelab.dev). After you change anything in `art_src/spritelab/`, rebuild with:

```bash
python3 tools/build_spritelab.py
```
