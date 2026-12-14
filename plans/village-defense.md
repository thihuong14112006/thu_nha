Village Defense Hero (2D top-down, Godot 4.8)
Goal

One playable level: a hero with 4 elemental skills defends a village from 5 fixed waves of 3 monster types, with animations and VFX for idle, move, attack and downed states, a HUD, and start/win/lose screens.

Verify asset URLs first. Pack URLs below are from memory. Before downloading, confirm each page and its license (the CC0 or CC-BY text on the page). Record everything in res://assets/CREDITS.md. If a pack has moved, use the fallback listed.

Asset recommendations
Need	Pack	Source	License
(a) Hero (4-dir idle/walk/attack/hurt)	Tiny RPG Character Asset Pack (Zerie) or Tiny Swords (Pixel Frog)	itch.io: https://pixelfrog-assets.itch.io/tiny-swords	Tiny Swords is free for commercial use. Check the page.
Hero fallback	LPC (Liberated Pixel Cup) characters	https://opengameart.org/content/liberated-pixel-cup-lpc-base-assets-sprites-map-tiles	CC-BY-SA / GPL. Attribution is mandatory; avoid if you want a clean license.
(b) Monsters (2-3)	Tiny Swords enemy units (goblin/torch, skull, etc.)	same pack as above	see page
Monster fallback	Kenney Tiny Dungeon (CC0) https://kenney.nl/assets/tiny-dungeon	has single frames only, so animations must be faked	CC0
(c) Ground/village tiles	Kenney Tiny Town https://kenney.nl/assets/tiny-town	16x16 tilesheet with houses, fences, trees	CC0
(d) UI	Kenney UI Pack https://kenney.nl/assets/ui-pack plus Kenney Game Icons https://kenney.nl/assets/game-icons	bars, buttons, panels	CC0
(e) Elemental VFX	Kenney Particle Pack https://kenney.nl/assets/particle-pack for textures (circles, flames, sparks, smoke), plus Godot GPUParticles2D or CPUParticles2D	CC0	CC0
(f) SFX	Kenney Impact Sounds, Digital Audio, Sci-fi Sounds (https://kenney.nl/assets/impact-sounds and similar)	CC0	CC0

Recommended combination: Tiny Swords for characters and enemies, plus Kenney for tiles, UI, particles and SFX. If Tiny Swords is unavailable, use Kenney Tiny Dungeon for all characters and fake the animations (below). The pipeline is identical, since both go through SpriteFrames.

Mixed art scale warning: Tiny Swords units are about 192px, while Kenney Tiny Town tiles are 16px. If mixing, scale tiles and decor by 3x to 4x with texture_filter = NEAREST. Alternatively use Tiny Swords’ own terrain and buildings and drop Tiny Town entirely. Decide in step 2 after viewing the actual sheets.

Faking missing animations (all in code, res://scripts/fx/)
Idle (single frame): tween scale between (1,1) and (1.0,1.06), anchored at the feet, 0.6s loop. Anchor by setting the sprite offset.y to half the height.
Walk (single frame): bob position.y by ±2px and rotate ±4° at 8 Hz. Squash on alternate steps.
Attack (no frames): lunge the sprite 6px toward the target and back in 0.12s with scale (1.2, 0.85), then fire the hit.
Hurt: hit_flash.gdshader (below), plus knockback.
Downed/death: tween rotation to ±90°, modulate:a to 0 over 0.6s, scale to 0.9. Use queue_free at the end. For the hero, keep the body, tint it grey, and disable input.
Left/right: use sprite.flip_h and never author mirrored frames.
Hit-flash shader (res://shaders/hit_flash.gdshader)

glsl
shader_type canvas_item;
uniform vec4 flash_color : source_color = vec4(1.0);
uniform float flash_amount : hint_range(0.0, 1.0) = 0.0;
void fragment() {
    vec4 c = texture(TEXTURE, UV);
    COLOR = vec4(mix(c.rgb, flash_color.rgb, flash_amount), c.a);
}

Tween flash_amount from 1 to 0 over 0.12s via set_shader_parameter.

File layout

res://
  project.godot                  (autoloads, input map, main scene)
  assets/
    CREDITS.md
    sprites/{hero,enemies,tiles,ui,vfx}/
    audio/{sfx,music}/
  data/
    skills/fire.tres  ice.tres  lightning.tres  earth.tres
    enemies/grunt.tres  runner.tres  brute.tres
    waves/waves.tres
  scripts/
    autoload/ game.gd  audio.gd  events.gd
    resources/ skill_data.gd  enemy_data.gd  wave_data.gd  wave_entry.gd
    actors/ hero.gd  enemy.gd  village.gd  health_component.gd
    skills/ skill_caster.gd  projectile.gd  area_effect.gd
    systems/ wave_spawner.gd  camera_shake.gd
    ui/ hud.gd  skill_slot.gd  end_screen.gd  start_screen.gd
    fx/ hit_flash.gd  procedural_anim.gd
  scenes/
    main.tscn  level.tscn
    actors/ hero.tscn  enemy.tscn  village.tscn
    skills/ projectile.tscn  area_effect.tscn
    ui/ hud.tscn  skill_slot.tscn  start_screen.tscn  end_screen.tscn
    fx/ vfx_fire.tscn  vfx_ice.tscn  vfx_lightning.tscn  vfx_earth.tscn  vfx_hit.tscn
  shaders/ hit_flash.gdshader
  tests/ smoke_test.gd

Delete res://node_2d.tscn in step 1.

Architecture
Autoloads (Project Settings → Autoload)
Events (events.gd): signal bus only. Signals:
hero_hp_changed(cur:int, max:int)
village_hp_changed(cur:int, max:int)
wave_started(n:int, total:int)
enemy_died(enemy:Node)
skill_cooldown(slot:int, remaining:float, total:float)
game_over(won:bool)
camera_shake(strength:float, duration:float)
Game (game.gd): state enum {MENU, PLAYING, WON, LOST}. Methods start(), win(), lose(), restart(). Sets get_tree().paused on end.
Audio (audio.gd): play(name:StringName, pitch_jitter:=0.1), with a pool of 8 AudioStreamPlayer nodes and a dictionary of preloaded streams.
Collision layers (name them in Project Settings → Layer Names → 2D Physics)

1 world, 2 hero, 3 enemy, 4 village, 5 hero_projectile (hitbox), 6 enemy_hitbox.

Level (scenes/level.tscn, root Node2D)

Level (Node2D)               level.gd
 ├─ Ground (TileMapLayer)
 ├─ Decor (TileMapLayer)           houses/trees; set collision on a separate layer if needed
 ├─ Village (StaticBody2D)         village.gd, instance of village.tscn
 ├─ Hero (CharacterBody2D)         instance of hero.tscn
 ├─ Enemies (Node2D)               container
 ├─ Projectiles (Node2D)           container
 ├─ SpawnPoints (Node2D)           4 Marker2D children at map edges
 ├─ WaveSpawner (Node)             wave_spawner.gd
 ├─ Camera2D                       camera_shake.gd (follows Hero)
 └─ HUD (CanvasLayer)              instance of hud.tscn

Y-sort: enable y_sort_enabled on Level, Enemies and Hero so overlap looks right.

Hero (CharacterBody2D, group hero)

Hero
 ├─ AnimatedSprite2D    (SpriteFrames: idle, walk, attack, hurt, down; material = ShaderMaterial hit_flash)
 ├─ CollisionShape2D    (CircleShape2D r≈10)
 ├─ HealthComponent     (Node, health_component.gd)
 ├─ SkillCaster         (Node, skill_caster.gd)
 ├─ MeleeArea           (Area2D + CollisionShape2D, mask=enemy; shape enabled only during attack frames)
 ├─ HurtBox             (Area2D, layer=hero, mask=enemy_hitbox)
 └─ AudioAnchor         (Marker2D)

hero.gd outline (typed):


gdscript
class_name Hero extends CharacterBody2D
enum State { IDLE, MOVE, ATTACK, HURT, DOWN }
@export var speed := 140.0
var state: State = State.IDLE
var facing := Vector2.DOWN
@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var health: HealthComponent = $HealthComponent
func _physics_process(delta: float) -> void:
    if state == State.DOWN: return
    var dir := Input.get_vector("move_left","move_right","move_up","move_down")
    if state in [State.IDLE, State.MOVE]:
        velocity = dir * speed
        if dir != Vector2.ZERO: facing = dir.normalized()
        _set_state(State.MOVE if dir != Vector2.ZERO else State.IDLE)
        if Input.is_action_just_pressed("attack"): _attack()
        for i in 4:

            if Input.is_action_just_pressed("skill_%d" % (i+1)): $SkillCaster.cast(i, global_position, facing)
    move_and_slide()

Animation naming: idle_down, idle_side, idle_up and so on, or just idle with flip_h if the art is side-view only. Pick whichever the chosen pack provides. If only side-view art exists, use flip_h and treat up/down as the side animation.

On down: _set_state(DOWN) → play down (or the procedural fallback) → Game.lose() after 1.0s.

Enemy (CharacterBody2D, group enemy)

Enemy
 ├─ AnimatedSprite2D (hit_flash material)
 ├─ CollisionShape2D
 ├─ HealthComponent
 ├─ AttackArea (Area2D, layer=enemy_hitbox, monitoring toggled during attack)
 ├─ HpBar (ProgressBar, small, hidden at full HP)
 └─ NavigationAgent2D  (optional; skip if there are no obstacles)

enemy.gd:

@export var data: EnemyData; setup(data, village) sets HP, speed, damage, scale, sprite.sprite_frames.
States MARCH → ATTACK_VILLAGE, with a CHASE_HERO side branch if the hero is within aggro_range.
Target selection: the village is the default; the hero when closer than data.aggro_range (e.g. 90px).
When within data.attack_range of the target: wait for attack_cooldown, play the attack animation, then on the hit frame deal damage via target.take_damage(data.damage).
take_damage(amount, element, knockback_dir): apply HealthComponent.damage, flash, spawn a floating hit particle, apply knockback (velocity = dir * 220, decayed by lerp over 0.15s), and play hurt or the procedural jitter.
Death: set state DOWN, disable collision (set_deferred), play down, Events.enemy_died.emit(self), await the animation, then queue_free().
Village (StaticBody2D, group village)

Sprite2D (a house cluster or keep), CollisionShape2D, HealthComponent. Hit flash on damage. On death: tween shake, Game.lose(). Place it at the map centre; enemies path towards it.

HealthComponent (Node)

gdscript
class_name HealthComponent extends Node
signal changed(cur: int, max: int)
signal died
@export var max_hp := 100
var hp := 100
func _ready() -> void: hp = max_hp
func damage(n: int) -> void:
    if hp <= 0: return
    hp = maxi(hp - n, 0); changed.emit(hp, max_hp)
    if hp == 0: died.emit()
func heal(n: int) -> void: hp = mini(hp + n, max_hp); changed.emit(hp, max_hp)

Hero and village connect changed to Events.hero_hp_changed and village_hp_changed.

Skill / element data model

A Resource per skill, so skills are data-driven and editable in the inspector.


gdscript
# scripts/resources/skill_data.gd
class_name SkillData extends Resource
enum Element { FIRE, ICE, LIGHTNING, EARTH }
enum Kind { PROJECTILE, CONE_BLAST, CHAIN, GROUND_AOE }
@export var id: StringName
@export var display_name: String
@export var element: Element
@export var kind: Kind
@export var icon: Texture2D
@export var cooldown := 4.0
@export var damage := 20
@export var radius := 60.0          # AOE radius / chain range
@export var speed := 300.0          # projectile speed
@export var duration := 0.0         # DoT / slow duration
@export var status_strength := 0.0  # slow factor, burn dps, etc.
@export var knockback := 160.0

@export var chain_count := 3
@export var vfx: PackedScene
@export var sfx: StringName
@export var color: Color = Color.WHITE

Skill designs (values are starting points):

Slot	Skill	Kind	Effect
1	Fireball (Fire)	PROJECTILE	Hits the first enemy and explodes in a 50px radius. Applies burn: 5 dps for 3s.
2	Frost Nova (Ice)	CONE_BLAST or ring at hero	Damages enemies within 90px and slows them 50% for 2.5s.
3	Chain Lightning (Lightning)	CHAIN	Strikes the nearest enemy within 160px, then jumps up to 3 times. Draws a Line2D flash between targets for 0.1s.
4	Earth Spike (Earth)	GROUND_AOE	Spawns a 70px circle at the cursor or in front of the hero. After 0.4s delay it deals damage and a heavy knockback, and stuns for 0.8s.

Basic attack: a melee arc via MeleeArea, 10 damage, 0.45s cooldown.

SkillCaster (skill_caster.gd)
@export var skills: Array[SkillData] (4 entries, assigned in hero.tscn).
var _ready_at: PackedFloat32Array timestamps via Time.get_ticks_msec()/1000.0.
cast(slot, origin, dir): returns false if on cooldown; sets the cooldown; then match data.kind to spawn the right thing; plays the SFX and emits Events.camera_shake.
_process: for each slot emit Events.skill_cooldown(slot, remaining, total). Emit only while the remaining time is > 0, plus one final emit at 0.
Status effects: enemy.apply_status(kind:StringName, strength, duration) with a small dict statuses = {}, ticked in _physics_process. Statuses: burn (dot), slow (speed multiplier), stun (skip movement and attack).

Enemies are found with get_tree().get_nodes_in_group("enemy") plus a distance check. This is fine at this scale.

Enemy and wave data

gdscript
class_name EnemyData extends Resource
@export var id: StringName
@export var frames: SpriteFrames
@export var max_hp := 30
@export var speed := 50.0
@export var damage := 5
@export var attack_range := 20.0
@export var attack_cooldown := 1.0
@export var aggro_range := 80.0
@export var scale := 1.0
@export var tint: Color = Color.WHITE

gdscript
class_name WaveEntry extends Resource
@export var enemy: EnemyData
@export var count := 5
@export var interval := 1.0
class_name WaveData extends Resource
@export var entries: Array[WaveEntry]
@export var delay_before := 3.0

waves.tres holds Array[WaveData] with 5 waves, for example:

6 grunts
8 grunts + 3 runners
5 runners + 4 grunts
2 brutes + 8 grunts
3 brutes + 8 runners + 6 grunts

Monster types:

Grunt: 30 HP, speed 50, damage 5.
Runner: 15 HP, speed 95, damage 3, tint for contrast.
Brute: 120 HP, speed 32, damage 15, scale 1.4, resists knockback.

wave_spawner.gd: coroutine loop, for each wave emit Events.wave_started, spawn via entries at a random SpawnPoints marker with ±16px jitter. Wait until Enemies.get_child_count() == 0 and all entries have spawned, then wait delay_before. After the last wave is cleared: Game.win().

Steps
Step 1 — Project setup
Files: project.godot, folder skeleton, delete node_2d.tscn.
Change:
Set the main scene to res://scenes/main.tscn.
Set window 1280×720, stretch/mode=canvas_items, default texture filter Nearest (rendering/textures/canvas_textures/default_texture_filter=0).
Input map: move_left/right/up/down (WASD + arrows), attack (J / left mouse), skill_1..4 (1,2,3,4, or Q,E,R,F), pause.
Name the physics layers.
Register the three autoloads as empty stubs.
Verify: godot --headless --path "D:\godot lam game\godot-" --quit exits 0 with no errors. Via MCP, read project settings back and assert the main scene and autoloads.
Step 2 — Download and import assets
Files: assets/**, CREDITS.md.
Change: download the packs (PowerShell: Invoke-WebRequest <url> -OutFile x.zip; Expand-Archive). Copy only what is needed. Inspect the sheets and record the frame size and animation row layout in CREDITS.md (needed for step 4). Set import presets to 2D Pixel (filter off, no mipmaps). Run godot --headless --import after copying.
Verify: the .import files exist for every texture and the headless import prints no errors. List the folder via MCP and check the file count. Open one sprite sheet through MCP and take a screenshot to confirm the frame grid.
Itch.io note: itch.io downloads usually need a browser click. If Invoke-WebRequest fails, say so and use the Kenney fallback (Kenney links are direct zips).
Step 3 — Data resources and core scripts
Files: scripts/resources/*.gd, scripts/actors/health_component.gd, scripts/autoload/*.gd.
Change: implement the classes above.
Verify: a headless script tests/smoke_test.gd (extends SceneTree, run with --script) instantiates HealthComponent, damages it to 0, and asserts died fired. Exit code 0.
Step 4 — SpriteFrames and Hero scene
Files: data/frames/hero_frames.tres (built via a one-off tools/build_frames.gd EditorScript, or by MCP), scenes/actors/hero.tscn, scripts/actors/hero.gd, shaders/hit_flash.gdshader.
Change: build SpriteFrames for idle, walk, attack (no loop), hurt, down from the sheet’s regions (AtlasTexture), with speeds around 8, 10, 14, 10, 8 fps. Where the pack lacks one, use the procedural fallbacks. Implement the movement and state machine, 8-direction, with flip_h.
Verify: headless run of a test scene that injects Input.action_press("move_right") for 30 physics frames and asserts hero.position.x > start.x and the sprite’s animation == "walk". Via MCP, run the scene and screenshot (idle, then moving, then attack).
Step 5 — Enemy scene and AI
Files: scenes/actors/enemy.tscn, enemy.gd, data/enemies/*.tres, plus frames for each monster.
Change: implement states, knockback, status effects, the HP bar and the death sequence. Create three EnemyData resources.
Verify: a test spawns a grunt 200px from the village, steps 600 physics frames, and asserts it reached attack_range and the village HP dropped. A second test applies 999 damage and asserts it enters DOWN, then is freed within 2s. Screenshot all three types.
Step 6 — Village, level and camera
Files: scenes/actors/village.tscn, scenes/level.tscn, scripts/systems/camera_shake.gd, tilemaps.
Change: build the ground with a TileSet (physics layer on the walls or trees if used). Place the village centre, four spawn markers, and the camera following the hero with limits. Camera shake: on Events.camera_shake, set a decaying random offset.
Verify: run the level headlessly for 5 seconds with no errors. Take a screenshot and confirm the village and hero are visible. Assert the Camera2D limits contain the spawn markers.
Step 7 — Skills
Files: skill_caster.gd, projectile.gd, area_effect.gd, scenes/skills/*.tscn, data/skills/*.tres, scenes/fx/vfx_*.tscn.
Change: implement the four kinds. VFX per element:
Fire: CPUParticles2D orange to red gradient, flame texture, additive blend, upward gravity.
Ice: a ring of blue shards, with a blue modulate tint on slowed enemies.
Lightning: Line2D with jittered points plus a white screen flash on the sprite.
Earth: brown dust particles and a quick sprite scale pop from 0 to 1 plus camera shake.
Common hit spark vfx_hit.tscn.
Use CPUParticles2D with one_shot = true and emitting = true, and queue_free on finished.
Verify: headless test: spawn 5 dummy enemies, call cast(i) for each skill, assert that damage landed, the slot is on cooldown (cast returns false immediately after), and Events.skill_cooldown fired. After the cooldown expires, assert cast succeeds again. Screenshot each skill’s effect.
Step 8 — Wave spawner, game state
Files: wave_spawner.gd, data/waves/waves.tres, game.gd.
Change: implement as above, and connect village.died and hero down → Game.lose(), the last wave clear → Game.win().
Verify: headless test with the spawn interval set low and the hero auto-casting skills in a loop. Assert Game.state becomes WON. A second test with the hero disabled asserts LOST within N seconds.
Step 9 — HUD and screens
Files: scenes/ui/hud.tscn, skill_slot.tscn, start_screen.tscn, end_screen.tscn and scripts.
Change:
HUD: top-left TextureProgressBar for hero HP, top-centre for village HP, a wave Label (“Wave 2 / 5”), bottom-centre HBoxContainer with 4 SkillSlot (TextureRect icon, a radial TextureProgressBar with fill mode Clockwise for the cooldown overlay, a key hint Label). All driven only through Events.
Start screen: title and a Start button. End screen: “Victory” or “Defeat” and a Restart button (Game.restart() → get_tree().reload_current_scene() after unpausing).
Set the HUD and screens process_mode = ALWAYS where needed.
Verify: emit the events from a test and assert the bar values and label text. Screenshot the HUD mid-wave and both end screens.
Step 10 — Juice, audio, balance
Files: audio.gd, procedural_anim.gd, tuning in .tres.
Change: hit flash on all damage, knockback, damage numbers (optional Label tween), SFX on attack, skill, hit and death, a looping BGM if a CC0 track is available (otherwise skip). Tune the numbers so wave 5 is winnable but not trivial (target: a competent player finishes with the village at 30–70% HP).
Verify: MCP playtest: run the game, send inputs, take screenshots at wave 1, 3 and 5. Confirm no push_error or warning lines in the output log.
Step 11 — Export sanity and final pass
Files: CREDITS.md, README.md (controls).
Verify: run the full smoke suite headless (godot --headless --path ... --script res://tests/smoke_test.gd), plus a clean launch with --quit-after 300 and zero errors. Check that every used asset is listed in CREDITS.md with license and URL.
Open questions / risks
Itch.io downloads. Tiny Swords and other itch packs usually need a browser session. If a direct download fails, fall back to Kenney (direct zip links) and use the procedural animation fallbacks. This is the biggest schedule risk.
Art scale mismatch between character packs (about 192px) and Kenney tiles (16px). Decide the world scale in step 2 and apply one consistent scale factor on the actors and tilemap.
License of the character pack. If it is not clearly free for redistribution, replace it before shipping. Do not use anything marked NC or No-Redistribution.
Sprite sheet layout. The exact frame counts and sizes are unknown until the sheets are opened. Do not hard-code them before step 2 records them.
MCP limits. If the MCP addon cannot set SpriteFrames or TileSet content conveniently, write the .tres and .tscn files directly to disk and then reload the editor filesystem.
Headless input. Input.action_press works in headless tests, but physics-based tests need the scene tree running (await get_tree().physics_frame).
Godot 4.8 specifics. Check API changes against the 4.8 docs if any error appears. Avoid TileMap (deprecated), and use TileMapLayer.
Done when
godot --headless --path "D:\godot lam game\godot-" --quit-after 300 exits with code 0 and no error or warning lines in its output.
The smoke test suite passes: health, hero movement and animation state, enemy march and village damage, enemy death, skill cooldowns for all four, the wave loop reaching WON, and the LOST path.
Launching the project shows the start screen, then the level, with the hero visibly animating idle, walk, attack and hurt, and a downed pose on death.
All 3 monster types spawn across 5 waves, and each shows idle or march, attack, and downed animations (real or procedural).
Each of the 4 skills has its own VFX, SFX, cooldown overlay on the HUD, and a visible gameplay effect (burn, slow, chain, stun and knockback).
HUD shows hero HP, village HP, a wave counter, and 4 skill icons with cooldowns. Hit flash, knockback and camera shake all fire on hits.
Clearing wave 5 shows Victory, and village or hero death shows Defeat. Restart works from both.
assets/CREDITS.md lists every asset with its source URL and license, and all are CC0 or CC-BY.