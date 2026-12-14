# Planning brief (context only — you cannot see the repo)

You are planning for another coding agent (OpenCode) that will execute your plan against a
real Godot project through the Godot Editor MCP. Be specific: exact files, node types,
functions, commands. Keep the whole answer under ~800 lines.

## Goal
Build a complete, playable 2D top-down **village-defense hero game** in Godot 4.8:
- You are a hero defending a village from waves of monsters.
- The hero has **4 skills**, each themed on one **element** (Fire, Ice/Water, Lightning, Earth).
- The hero and every monster need animations + visual feedback for: **idle, move, attack,
  and knocked-down/death** ("gục ngã").
- Monsters spawn in waves and march on the village; if the village dies you lose; survive N
  waves to win.

## Environment (fixed)
- Godot **4.8-stable** editor is running with the `godot_mcp` addon; the MCP bridge is
  connected. Toolsets available: scene_edit, scripts, resources_edit, animation, tilemap,
  input_map, theme_ui, batch, composite, project, audio, asset_import, editor (screenshots),
  particles, physics, navigation, runtime, input, testing, debugger.
- Project root: `D:\godot lam game\godot-` (res:// = that folder). The project is EMPTY except
  the addon and one default `res://node_2d.tscn` (a bare Node2D). No main scene set.
- Renderer: GL Compatibility. Windows, Godot binary at `D:\Godot_v4.8-stable_win64.exe`.
- The executor can also write files directly to disk (GDScript `.gd`, `.tscn`, `.tres`) and
  run Godot headless for verification.
- Internet is available for downloading CC0 assets.

## Hard requirements
1. 2D, top-down or 3/4 view. Pixel art preferred (crisp, importable).
2. **Free** assets, license must allow use + redistribution in a game project (CC0 / CC-BY).
   Prefer CC0 (Kenney-style). The assets must be downloadable by URL or from the Godot Asset
   Library / GitHub.
3. Player: 8-direction movement, basic attack, 4 elemental skills with cooldowns, HP.
4. At least 2–3 distinct monster types, each with idle/walk/attack/downed animations.
5. Wave spawner + village target with HP + win/lose UI.
6. HUD: player HP bar, village HP bar, 4 skill icons with cooldown, wave counter.
7. Move/attack/idle/downed feedback: at minimum animation states; ideally particle VFX per
   element + a hit flash + camera shake + knockback.

## What I most need from you
A concrete plan that includes:
- **A specific asset recommendation**: name the exact free packs (with direct download URLs
  where possible) for (a) the hero with 4-direction idle/walk/attack/hurt frames, (b) 2–3
  monsters, (c) village/ground tileset, (d) UI, (e) 4 elemental VFX, (f) SFX. If a pack lacks
  an animation, say exactly how to fake it (frame offsets, squash/stretch tween, shader flash).
- **Architecture**: scene tree for the main level, player, enemy, skill, projectile, HUD, and
  the autoloads/singletons. Name node types and scripts.
- **File layout** under res:// (folders + file names).
- **Skill/element data model** (a Resource? a dictionary?) and how cooldowns/effects work.
- **Step-by-step build order** with a verification method per step (prefer headless run +
  MCP playtest/screenshot/assert).
- **Open questions / risks** (only if genuine).
- **Done when**: a concrete checkable definition.

## Constraints
- Keep scope to ONE playable level with endless/​fixed waves; no menus beyond start/win/lose.
- Prefer simple, robust GDScript (Godot 4.x typed syntax). No C#.
- Do not require paid assets, paid plugins, or 3D.
