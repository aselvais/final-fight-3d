# Steel Jaw — Rust City Brawl

A pixel-art beat 'em up made in **Godot 4.7**. The street is 3D, but every fighter, prop and pickup is a pixel-art sprite, and the game draws at 400×225 so the whole screen keeps the same chunky look.

You play **Dex "Steel Jaw" Marlowe**. Fight your way from the neon-lit downtown of Rust City to the waterfront docks, where **Baron Krome** is waiting.

![Title screen](docs/screenshots/title.png)

## Screenshots

| | |
|---|---|
| ![Walking the downtown strip](docs/screenshots/street.png) | ![Trading blows with Skid](docs/screenshots/fight.png) |
| ![Up close with a punk](docs/screenshots/grab.png) | ![Title screen](docs/screenshots/title.png) |

## The game

- **One stage, two districts.** Six fight zones run along a 150 m street, from the shops and bars downtown to the warehouse docks. The music changes when you reach the docks and again for the boss.
- **Lock-and-clear waves.** The camera locks at each zone until you beat its waves, then a flashing **GO** arrow sends you on.
- **Fair-fight AI.** Only a couple of thugs attack at once; the rest circle around and wait for an opening.
- **Breakables.** Smash barrels, crates, trash cans and boxes to find food, which restores health, and loot worth points: cash, watches, gems and gold bars.
- **A 99-second clock**, 3 lives, continues, a saved hi-score and a time bonus when you clear the stage.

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
scripts/hud.gd          arcade HUD and title screen
scripts/props.gd        breakables, pickups and effects
assets/                 game-ready sprites, textures, UI, sound and music
art_src/spritelab/      source pixel art generated with SpriteLab
tools/build_spritelab.py  packs the SpriteLab art into assets/ (sprite sheets, props, logo)
tools/gen_assets.py     makes the pixel font, sound effects and procedural textures
```

## Art and audio

The characters, props, building fronts and title logo were made with [SpriteLab](https://spritelab.dev). After you change anything in `art_src/spritelab/`, rebuild with:

```bash
python3 tools/build_spritelab.py
```
