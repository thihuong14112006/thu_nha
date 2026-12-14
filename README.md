# Village Defense

A 2D top-down action game for Godot 4.8. You are a hero defending a village from five waves of
monsters. You have a basic attack and four elemental skills.

## Controls

| Action | Keys |
|---|---|
| Move (8-direction) | `W` `A` `S` `D` or arrow keys |
| Basic attack (melee, wide arc) | `J` or **left mouse** |
| Ranged attack (Ice Bolt) | `SPACE` or **right mouse** |
| Nứt Đất (Earth Crack) | `1` or `Q` |
| Lũ Quét (Flood) | `2` or `E` |
| Thiên Thạch (Meteor) | `3` or `R` |
| Băng Đâm (Ice Spikes) | `4` or `F` |
| Pause | `Esc` |

## Menu

The start screen is in **Vietnamese** and offers **CHƠI** (play), **HƯỚNG DẪN** (an in-game
guide panel), and a **mute** toggle for all game audio. The HUD, skill names and end screens are
Vietnamese too.

## Skills

- **Ice Bolt** (basic ranged, `SPACE`) — a fast frost shard thrown straight ahead; cheap,
  spammable, and it slows whatever it hits.
- **1 · Nứt Đất (Earth Crack)** — a jagged fissure rips forward from you for ~210 px, damaging,
  shoving and briefly stunning everything standing on the broken ground. The crack fades away.
- **2 · Lũ Quét (Flood)** — a small flood swells out from you, washing over every monster it
  reaches (damage + slow), then drains back toward you (the water recedes).
- **3 · Thiên Thạch (Meteor)** — a fireball falls out of the sky onto a marked circle (it seeks
  the nearest monster within range, otherwise lands in front of you). The impact cracks the ground
  and sets everything inside the circle on fire (damage + burn).
- **4 · Băng Đâm (Ice Spikes)** — ice spears erupt from below the ground, stabbing and freezing
  (1 s) every monster over the patch. The shattered ice leaves a **permanent** frozen scar on the
  ground that never disappears.

Skill buttons in the HUD show the real icon and name, with a radial cooldown sweep.

**Hit forgiveness:** attacks are deliberately generous. The melee swing is a wide ~127° arc with a
92 px reach, and it always connects with monsters touching the hero. The thrown ice bolt (and the
aimed skills) get light **aim assist**: if a living monster is within 340 px and 35° of the hero's
facing, the shot snaps onto it, so a throw that looks on target connects.

## Monsters

| Name | HP | Speed | Damage | Notes |
|---|---|---|---|---|
| Grunt | 30 | 50 | 5 | the standard walker |
| Runner | 15 | 95 | 3 | fast and fragile |
| Brute | 120 | 32 | 15 | slow, tanky, resists knockback |

Monsters march on the village and switch to the hero when you get close. Each has idle, walk,
attack and downed animations.

## Win / lose

Survive all **5 waves** to win. If the hero falls or the village is destroyed, you lose.

## Running

Open the project in Godot 4.8 and press **F5**, or from a terminal:

```
"D:\Godot_v4.8-stable_win64.exe" --path "D:\godot lam game\godot-"
```

## Tests

```powershell
# pure-logic unit tests (HP, animation mapping, placeholder frames) — 28 checks
"D:\Godot_v4.8-stable_win64_console.exe" --headless --path "D:\godot lam game\godot-" --script res://tests/smoke_test.gd

# full 5-wave loop: auto-plays the level and asserts the WIN path
"D:\Godot_v4.8-stable_win64_console.exe" --headless --path "D:\godot lam game\godot-" res://tests/game_loop_test.tscn

# visual capture — needs a display; writes PNGs to res://shots/
"D:\Godot_v4.8-stable_win64_console.exe" --path "D:\godot lam game\godot-" --resolution 1280x720 res://tests/capture.tscn
"D:\Godot_v4.8-stable_win64_console.exe" --path "D:\godot lam game\godot-" --resolution 1280x720 res://tests/capture2.tscn

# skill showcase — casts all four skills at a ring of monsters and checks the ice scar persists
"D:\Godot_v4.8-stable_win64_console.exe" --path "D:\godot lam game\godot-" --resolution 1280x720 res://tests/skill_showcase.tscn
```

`shots/` and `plans/` carry a `.gdignore` so the engine never tries to import them.

## Godot Editor MCP

The project ships the `godot_mcp` editor addon (`addons/godot_mcp`, enabled in
`project.godot`) plus the `MCPRuntimeProbe` autoload. Start the MCP server
(`uvx godot-editor-mcp`, already configured in `~/.config/opencode/opencode.json`) and open the
project in Godot; the addon dials `ws://127.0.0.1:9080` and the bridge comes up.

## Project layout

```
assets/      art + audio (CC0 — see assets/CREDITS.md)
data/        enemy + (optional) wave resources
scenes/      main.tscn (start), level.tscn (gameplay), actors/, skills/, ui/, fx/
scripts/     autoload/, actors/, skills/, systems/, ui/, resources/, fx/
shaders/     hit_flash.gdshader
tests/       headless smoke tests
plans/       the build plan + interface contract
```
