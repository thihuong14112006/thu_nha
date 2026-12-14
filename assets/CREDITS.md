# Asset credits

All art and audio in `res://assets/` is **CC0** (public domain) and free to use, modify and
redistribute in this game.

## Characters and monsters — "Duelyst Animated Sprites"
- Source: https://github.com/Jordyfel/duelyst-animated-sprites-godot (Godot port)
- Upstream: the open-sourced **Duelyst** game assets, released **CC0**.
- Used for: hero + 3 monsters.
- Format: `SpriteFrames` resources (`.tres`) + spritesheets; cell sizes differ per unit family
  (brute 80×80, runner 120×120, grunt 150×150, 1 px gutter). Animations: `idle`, `breathing`,
  `run`, `attack`, `hit`, `death` (mapped to the game's logical `idle` / `walk` / `attack` /
  `hurt` / `down`). Monsters' floating HP bars measure the artwork inside each cell at runtime
  (`SpriteUtil.art_top_local`) so they sit correctly on every family.
- Files copied into the project:
  - `assets/characters/f1_sunstonetemplar.png` (hero) → `assets/frames/hero.tres`
  - `assets/monsters/f4_husk.png` (grunt) → `assets/frames/grunt.tres`
  - `assets/monsters/f2_kindling.png` (runner) → `assets/frames/runner.tres`
  - `assets/monsters/neutral_golemstone.png` (brute) → `assets/frames/brute.tres`

## Skill VFX
Generated in-engine with `CPUParticles2D` (`scenes/fx/vfx_*.tscn`, a `GradientTexture2D`
sub-resource — no external files), plus `shaders/hit_flash.gdshader` for the white hit flash.
The basic ice bolt reuses `scenes/skills/projectile.tscn` (white `Polygon2D` core/glow tinted by
the skill's colour), so it needs no texture either.

The four redesigned elemental skills are drawn procedurally too (`scripts/skills/fx_util.gd`
builds the geometry, one script/scene per effect under `scenes/skills/`):
- `earth_crack.tscn` — a jagged `Line2D` fissure + `Polygon2D` chips.
- `flood.tscn` — an expanding `Polygon2D` swell with a `Line2D` foam rim and a draining ring.
- `meteor.tscn` — a falling `Polygon2D` fireball, blast ring and radiating ground cracks.
- `ice_spikes.tscn` — `Polygon2D` ice shards erupting from the ground. The **permanent** frozen
  ground scar it leaves (added to the level's `Scars` node, under the actors) is drawn the same
  way and is never freed.

## Skill icons — "Duelyst Animated Sprites" (icons subset)
- Same CC0 Duelyst pack as the characters (see above).
- Used for: the four HUD skill buttons. Each icon is the first frame of the relevant Duelyst
  icon `SpriteFrames` region, cropped and upscaled 3× with nearest-neighbour for a crisp look.
- Files:
  - `assets/ui/icons/earth_crack.png` ← `icon_f5_tremor`
  - `assets/ui/icons/flood.png` ← `generalspell_f6_waterball`
  - `assets/ui/icons/meteor.png` ← `icon_f5_meteorimpact`
  - `assets/ui/icons/ice_spike.png` ← `icon_f6_glacialfissure`

## Environment tiles — "Kenney Roguelike/RPG pack (1700 tiles)"
- Source: https://opengameart.org/content/roguelikerpg-pack-1700-tiles
- License: **CC0** (Kenney).
- Used for: the grass ground fill and decorative trees/hedges, plus the village path and props.
- File: `assets/tiles/roguelikeSheet_transparent.png` — 16×16 px tiles, 1 px margin, 57×31 grid.
  - Grass (plain): cell `(col 10, row 26)`.
  - Dirt / padded path: cells `(1, 26)`.
  - Pine tree: cell `(col 16, row 9)`; pine 2 `(18, 9)`; autumn tree `(17, 9)`; bush: `(19, 9)`;
    berry tree: `(23, 9)`; hedge `(19, 10)`.
  - Village keep: 3×2 block starting `(col 16, row 14)`.
  - Tents (2×2, upscaled 4×): green `(col 46, row 10)`, white `(col 48, row 10)`; brazier
    `(col 52, row 8)`.

## Audio — "Kenney RPG Sound FX" and "Kenney UI Sound FX"
- Sources:
  - https://opengameart.org/content/50-rpg-sound-effects
  - https://opengameart.org/content/51-ui-sound-effects-buttons-switches-and-clicks
- License: **CC0** (Kenney).
- Mapping (project file ← original):
  - `attack.ogg` ← `knifeSlice.ogg`
  - `hit.ogg` ← `metalClick.ogg`
  - `hero_hurt.ogg` ← `dropLeather.ogg`
  - `hero_down.ogg` ← `bookClose.ogg`
  - `enemy_hit.ogg` ← `metalClick.ogg`
  - `enemy_attack.ogg` ← `chop.ogg`
  - `enemy_die.ogg` ← `dropLeather.ogg`
  - `village_hit.ogg` ← `doorClose_2.ogg`
  - `village_destroyed.ogg` ← `doorClose_4.ogg`
  - `fireball.ogg` ← `doorOpen_1.ogg`
  - `ice_bolt.ogg` ← `bookFlip1.ogg`
  - `frost_nova.ogg` ← `metalLatch.ogg`
  - `chain_lightning.wav` ← `switch10.wav`
  - `earth_spike.ogg` ← `chop.ogg`
  - `win.ogg` ← `handleCoins.ogg`
  - `lose.ogg` ← `bookOpen.ogg`
  - `ui_click.wav` ← `click1.wav`
- `Audio` (`scripts/autoload/audio.gd`) scans `assets/audio/` at start-up and plays by base
  file name, so a sound name that has no file simply plays nothing (never errors).

## Generated fallbacks
`res://scripts/fx/sprite_util.gd` can synthesise placeholder `SpriteFrames` at runtime (solid
colour shapes) so the game still runs if an art file is missing. Everything under `assets/` in
this project was downloaded from the sources above; nothing else was generated.
