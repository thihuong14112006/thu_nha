# CONTRACT v1 — "Village Defense" (Godot 4.8, 2D top-down)

Read this fully before writing anything. It is the frozen interface between all workstreams.

## Absolute rules
- Project root on disk: `D:\godot lam game\godot-`  (that folder **is** `res://`).
- Write files **only** with the `write` tool. Create directories implicitly by writing the file.
- **Do NOT run Godot. Do NOT call any `godot_*` tool.** The editor + MCP bridge is a single
  shared resource owned by the orchestrator; concurrent use corrupts its state.
- **Only touch the files listed in your assignment.** Other agents own the rest.
- GDScript = Godot 4.8, statically typed where practical, **tabs** for indentation.
- Never hard-fail on a missing asset: guard `if node == null: return` / always have a fallback.
- No third-party addons, no C#, no 3D.

## Already exists — USE IT, DO NOT EDIT IT
Autoloads: `Events`, `Game`, `Audio`.
```gdscript
# Events (signal bus) — emit / connect only, never store state
signal hero_hp_changed(current: int, max_hp: int)
signal village_hp_changed(current: int, max_hp: int)
signal wave_started(index: int, total: int)
signal wave_cleared(index: int)
signal enemy_died(enemy: Node)
signal skill_cooldown(slot: int, remaining: float, total: float)
signal game_over(won: bool)
signal camera_shake(strength: float, duration: float)

# Game
enum State { MENU, PLAYING, WON, LOST }
var state: State
func start() -> void      # -> change_scene_to_file(res://scenes/level.tscn)
func win() -> void        # emits Events.game_over(true), pauses tree
func lose() -> void       # emits Events.game_over(false), pauses tree
func to_menu() -> void    # -> change_scene_to_file(res://scenes/main.tscn)

# Audio (safe when a sound is missing)
func play(name: StringName, volume_db := 0.0, pitch_jitter := 0.08) -> void
func has_sound(name: StringName) -> bool
```

Core classes:
```gdscript
class_name HealthComponent extends Node
@export var max_hp: int = 100
var hp: int
signal changed(current: int, max_hp: int)
signal died
func damage(amount: int) -> void
func heal(amount: int) -> void
func is_alive() -> bool

class_name SkillData extends Resource          # scripts/resources/skill_data.gd
enum Element { FIRE, ICE, LIGHTNING, EARTH, WATER }
enum Kind { PROJECTILE, RING_BLAST, CHAIN, GROUND_AOE, EARTH_CRACK, FLOOD, METEOR, ICE_SPIKE }
@export var id: StringName
@export var display_name: String
@export var element: Element
@export var kind: Kind
@export var icon: Texture2D
@export var cooldown: float
@export var damage: int
@export var radius: float
@export var speed: float
@export var duration: float          # burn/slow/stun seconds
@export var status_strength: float    # dps / slow fraction / stun seconds
@export var status: StringName        # override: &"burn"/&"slow"/&"stun"/&"freeze"
@export var knockback: float
@export var chain_count: int
@export var vfx: PackedScene
@export var sfx: StringName
@export var color: Color
func status_args() -> Array           # [kind, strength, seconds] or [] (element default)

class_name EnemyData extends Resource          # scripts/resources/enemy_data.gd
@export var id: StringName
@export var display_name: String
@export var frames: SpriteFrames
@export var max_hp: int
@export var speed: float
@export var damage: int
@export var attack_range: float
@export var attack_cooldown: float
@export var aggro_range: float
@export var scale: float
@export var tint: Color
@export var knockback_resist: float

class_name WaveEntry extends Resource          # scripts/resources/wave_entry.gd
@export var enemy: EnemyData
@export var count: int
@export var interval: float
class_name WaveData extends Resource           # scripts/resources/wave_data.gd
@export var entries: Array[WaveEntry]
@export var delay_before: float
```

Sprite helper (scripts/fx/sprite_util.gd) — the ONLY sanctioned way to play art:
```gdscript
class_name SpriteUtil extends RefCounted
static func placeholder_frames(body: Color, size := 24) -> SpriteFrames  # idle/walk/attack/hurt/down
static func resolve_anim(sf: SpriteFrames, wanted: StringName) -> StringName
static func play(sprite: AnimatedSprite2D, wanted: StringName, restart := false) -> bool
static func flash(item: CanvasItem, color := Color.WHITE, time := 0.12) -> void
```

## Conventions everyone follows
- **Logical animation names**: `idle`, `walk`, `attack`, `hurt`, `down`.
  Play with `SpriteUtil.play($AnimatedSprite2D, &"walk")`. If it returns `false` (pack lacks it),
  assign `SpriteUtil.placeholder_frames(color)` to the sprite once and play that.
- **Flip, don't mirror**: `sprite.flip_h = facing.x < 0`. Art is single-facing side/¾ view; up/down
  reuse the side frames.
- **Hit feedback**: `SpriteUtil.flash(sprite, tint)` + knockback.
- **Damage flow**: attacker calls `target.take_damage(amount, element, knockback_dir)`.
- **Physics layers** (numbers): 1 world, 2 hero, 3 enemy, 4 village, 5 hero_projectile, 6 enemy_hitbox.
- **Input actions**: `move_left/right/up/down`, `attack`, `skill_1..skill_4`, `pause`.
- **Groups**: player is in group `hero`; monsters in `enemy`; village in `village`.

## `.tscn` format rules (Godot 4.8 text scenes)
```
[gd_scene load_steps=N format=3]

[ext_resource type="Script" path="res://scripts/actors/hero.gd" id="1_hero"]

[sub_resource type="CircleShape2D" id="CircleShape2D_1"]
radius = 10.0

[node name="Hero" type="CharacterBody2D"]
script = ExtResource("1_hero")

[node name="Sprite" type="AnimatedSprite2D" parent="."]
```
- `load_steps` = (number of ext_resource + sub_resource) + 1. It is only a hint.
- Give each ext_resource a unique `id` like `"1_hero"`; reference with `ExtResource("1_hero")`.
- Node paths use `parent="."` (child of root) or `parent="Sprite"` (relative path from root).
- Vector2 = `Vector2(1, 2)`, Color = `Color(1, 0, 0, 1)`, arrays = `Array[Type]([...])`.
- Never reference a `res://` file that will not exist. The asset paths listed in your assignment
  WILL exist; anything else you must avoid referencing.

---

# Assignments

## WS-PLAYER — hero, skills, projectile, VFX
Files you own:
- `res://scripts/actors/hero.gd`  → `class_name Hero extends CharacterBody2D`
- `res://scripts/skills/skill_caster.gd` → `class_name SkillCaster extends Node`
- `res://scripts/skills/projectile.gd` → `class_name Projectile extends Area2D`
- `res://scripts/skills/area_effect.gd` → `class_name AreaEffect extends Area2D`
- `res://scenes/actors/hero.tscn`
- `res://scenes/skills/projectile.tscn`, `res://scenes/skills/area_effect.tscn`
- `res://data/skills/earth_crack.tres`, `flood.tres`, `meteor.tres`, `ice_spike.tres`, `ice_bolt.tres`
  (each `[gd_resource type="Resource" script_class="SkillData" ...]` with the 4 designs below)
- `res://scripts/main.gd` is NOT yours. `res://scenes/main.tscn` is NOT yours.

Requirements:
- **hero.gd**: `enum State { IDLE, MOVE, ATTACK, HURT, DOWN }`; `@export var speed := 140.0`;
  `@export var frames: SpriteFrames` (optional override; else placeholder). Node names inside hero.tscn:
  `Sprite` (AnimatedSprite2D), `Collision` (CollisionShape2D, CircleShape2D r≈10),
  `Health` (HealthComponent), `Caster` (SkillCaster), `MeleeArea` (Area2D), `HurtBox` (Area2D).
  Behaviour: 8-dir `move_and_slide()`; sets sprite flip_h; state machine; `attack` input → 0.45s melee
  arc that damages enemies inside `MeleeArea` (mask layer 3); `skill_1..4` → `$Caster.cast(i, ...)`;
  `func take_damage(amount: int, element: int, knockback_dir: Vector2) -> void` → flash, knockback,
  state HURT. On HP death (`Health.died`) → state DOWN, disable input + collision, then
  `Game.lose()` after 1.0s. Emits `Events.hero_hp_changed` from `Health.changed`.
  Public: `func knockback(dir: Vector2, strength: float) -> void`.
- **skill_caster.gd**: `@export var skills: Array[SkillData]` (4 entries). `func cast(slot: int, origin: Vector2, dir: Vector2) -> bool`
  (false when on cooldown). Tracks cooldown end times; each `_process` emits
  `Events.skill_cooldown(slot, remaining, total)` while remaining > 0 and once at 0. Dispatches by
  `SkillData.kind`: PROJECTILE → instance `projectile.tscn`; RING_BLAST / GROUND_AOE → instance
  `area_effect.tscn` centred near origin/dir; CHAIN → find nearest enemies in group `enemy` up to
  `chain_count` within `radius` and damage each (draw with a quick Line2D optional). Plays vfx + sfx +
  `Events.camera_shake`.
- **projectile.gd** (`Area2D`): `func setup(data: SkillData, dir: Vector2) -> void`; flies, on body/area
  entered with layer 3 deals `data.damage` via `take_damage(...)`, applies status, spawns area_effect for
  fire explosion (`radius`), then `queue_free()`; expires after ~2s or off-screen.
- **area_effect.gd** (`Area2D`): `func setup(data: SkillData, dir: Vector2) -> void`; waits
  `data.duration` for GROUND_AOE telegraph, then damages every enemy in radius once (knockback + status),
  spawns vfx, `queue_free()`.
- Apply status by calling `enemy.apply_status(&"burn"|&"slow"|&"stun", strength, duration)` if the node
  `has_method("apply_status")` (WS-ENEMY implements it) — never assume.
- **VFX**: build each `data.skills/*.tres` with `vfx` left null is acceptable, but prefer: create
  `res://scenes/fx/vfx_fire.tscn` etc. as tiny CPUParticles2D scenes you own too. Keep them self-freeing
  (`one_shot`, `emitting = true`, `finished` → `queue_free()`).

Skill designs (the four were later redesigned — current `.tres` values):
1. Nứt Đất — EARTH, EARTH_CRACK, dmg 20, cd 4.5, radius 210 (range), stun 0.45 s
2. Lũ Quét — WATER, FLOOD, dmg 16, cd 6.0, radius 165, slow 0.45 for 2 s
3. Thiên Thạch — FIRE, METEOR, dmg 30, cd 7.0, radius 95, burn 5 dps 3 s
4. Băng Đâm — ICE, ICE_SPIKE, dmg 22, cd 6.0, radius 90, freeze 1 s (leaves a permanent scar)
Basic ranged: Băng Cầu — ICE, PROJECTILE, dmg 12, cd 0.7, slow 0.35 for 1.6 s

## WS-ENEMY — monsters + village
Files you own:
- `res://scripts/actors/enemy.gd` → `class_name Enemy extends CharacterBody2D`
- `res://scripts/actors/village.gd` → `class_name Village extends StaticBody2D`
- `res://scenes/actors/enemy.tscn`, `res://scenes/actors/village.tscn`
- `res://data/enemies/grunt.tres`, `runner.tres`, `brute.tres`

Requirements:
- **enemy.gd**: node names in enemy.tscn: `Sprite` (AnimatedSprite2D), `Collision` (CollisionShape2D,
  CircleShape2D r≈9), `Health` (HealthComponent), `AttackArea` (Area2D, layer 6, masked),
  `HpBar` (ProgressBar, hidden at full HP). `func setup(data: EnemyData, village: Node) -> void`
  sets stats, applies `data.scale`, `data.tint` (sprite `modulate`), and frames (use `data.frames`
  when set else `SpriteUtil.placeholder_frames(body_color)`).
  States: `MARCH` (move toward the village, or toward the hero when within `aggro_range`),
  `ATTACK` (deal `damage` to the target every `attack_cooldown`), `HURT`, `DOWN`.
  `func take_damage(amount: int, element: int, knockback_dir: Vector2) -> void` → reduce
  `data.knockback_resist`, flash, knockback, HURT.
  `func apply_status(kind: StringName, strength: float, duration: float) -> void` → ticked in
  `_physics_process`; `burn` = dps, `slow` = speed·(1-strength), `stun` = no move/attack.
  On death → DOWN, disable collision, `Events.enemy_died.emit(self)`, `queue_free()` after ~1.0s.
  Expose `var is_dead := false`.
- **village.gd**: `Sprite2D` or `AnimatedSprite2D` + `Collision` + `Health` (max_hp 500).
  `func take_damage(amount: int, element: int, knockback_dir: Vector2) -> void` → flash + shake,
  `Events.village_hp_changed`. On `Health.died` → `Game.lose()`.
- Enemy data: Grunt (hp 30, speed 50, dmg 5, scale 1.0), Runner (hp 15, speed 95, dmg 3, scale 0.85,
  tint pale), Brute (hp 120, speed 32, dmg 15, scale 1.4, knockback_resist 0.7). Leave `frames` null.

## WS-LEVEL — level scene, wave spawner, camera
Files you own:
- `res://scenes/level.tscn`
- `res://scripts/level.gd` → `class_name Level extends Node2D`
- `res://scripts/systems/wave_spawner.gd` → `class_name WaveSpawner extends Node`
- `res://scripts/systems/camera_shake.gd` → `class_name CameraShake extends Camera2D`
- `res://data/waves/waves.tres` → an Array of 5 `WaveData`

Requirements: level.tscn root `Level` (Node2D) with `y_sort_enabled = true`, children:
`Ground` (TileMapLayer — may be empty, no TileSet needed), `Decor` (Node2D, can be empty),
`Village` (instance of `res://scenes/actors/village.tscn`) at ~(640, 360),
`Hero` (instance of `res://scenes/actors/hero.tscn`) at ~(640, 470),
`Enemies` (Node2D), `Projectiles` (Node2D),
`SpawnPoints` (Node2D with 4 `Marker2D`: `N(640,-40) S(640,760) W(-40,360) E(1320,360)`),
`Spawner` (Node, `wave_spawner.gd`), `Camera` (Camera2D, `camera_shake.gd`, follows Hero),
`HUD` (instance of `res://scenes/ui/hud.tscn`).
- **level.gd** wires: `Spawner.setup($Hero, $Village, $Enemies, $SpawnPoints, waves)`. Loads
  `res://data/waves/waves.tres`. Emits `Events.village_hp_changed`/`hero_hp_changed` are already emitted
  by the actors. Camera follows the hero in `_process` with smoothing.
- **wave_spawner.gd**: coroutine loop over the 5 waves. For each wave emit `Events.wave_started(i, 5)`,
  wait `delay_before`, spawn each entry's monsters through the spawn point with ±16px jitter (instances
  `res://scenes/actors/enemy.tscn`, call `setup(data, village)`, add to the Enemies container). When the
  container is empty AND everything spawned → `Events.wave_cleared.emit(i)`, next wave. After wave 5 →
  `Game.win()`. Also `Game.lose()` if the village or hero dies (listen to `Events.game_over` to stop).
- **camera_shake.gd**: on `Events.camera_shake(strength, duration)`, offset a decaying random shake.
- **waves.tres**: 5 `WaveData` referencing the 3 `EnemyData` (`res://data/enemies/*.tres`):
  1) 6 grunts  2) 8 grunts + 3 runners  3) 5 runners + 4 grunts  4) 2 brutes + 8 grunts
  5) 3 brutes + 8 runners + 6 grunts. `delay_before` ~3.0.

## WS-UI — start screen, HUD, end screen
Files you own:
- `res://scenes/main.tscn` (the project's main scene — start screen only)
- `res://scripts/ui/start_screen.gd` → `class_name StartScreen extends Control`
- `res://scripts/ui/hud.gd` → `class_name HUD extends CanvasLayer`
- `res://scripts/ui/skill_slot.gd` → `class_name SkillSlot extends Control`
- `res://scripts/ui/end_screen.gd` → `class_name EndScreen extends Control`
- `res://scenes/ui/hud.tscn`, `res://scenes/ui/skill_slot.tscn`, `res://scenes/ui/end_screen.tscn`

Requirements:
- **main.tscn**: root `Control` (full-rect anchors) named `StartScreen`, script start_screen.gd, with a
  big title `Label` ("VILLAGE DEFENSE"), a subtitle, a `StartButton` (Button "START"), and a controls
  hint Label. Button pressed → `Game.start()`.
- **hud.tscn** root `CanvasLayer` (name `HUD`, script hud.gd). Children: `HeroBar` (ProgressBar, red),
  `VillageBar` (ProgressBar, blue), `WaveLabel` (Label "Wave 1 / 5"), `Skills` (HBoxContainer holding 4
  instances of `skill_slot.tscn`). hud.gd connects `Events.hero_hp_changed`, `village_hp_changed`,
  `wave_started`, `skill_cooldown`, `game_over`. On `game_over` it instances `end_screen.tscn` as a child
  (set `process_mode = PROCESS_MODE_ALWAYS`).
- **skill_slot.tscn**: root `Control` (script skill_slot.gd) with an icon `TextureRect` (may use a
  placeholder `ColorRect` background) + a cooldown `TextureProgressBar` in fill_mode=1 (FILL_CLOCKWISE)
  + a key hint `Label`. `func set_skill(i: int, data: SkillData) -> void`;
  `func set_cooldown(remaining: float, total: float) -> void`.
- **end_screen.tscn**: root `Control` full-rect dark overlay, a `Label` result ("VICTORY"/"DEFEAT"),
  a `RestartButton` (→ `Game.to_menu()`), and a `QuitButton` (→ `get_tree().quit()`).
  All UI `process_mode = PROCESS_MODE_ALWAYS` (the tree is paused at game over).
- Do **not** reference image files; use `ColorRect`/theme defaults so it renders with no assets.

## WS-TESTS — headless smoke test (owned by the orchestrator; ignore unless asked)

## Done criteria per workstream
- Every script parses (no syntax errors).
- Every scene you write loads in Godot 4.8 without "Failed to load" errors.
- No reference to a `res://` path that does not exist.
