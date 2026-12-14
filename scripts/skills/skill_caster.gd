class_name SkillCaster
extends Node
## Casts the hero's four elemental skills, enforcing per-slot cooldowns and
## dispatching on SkillData.kind.
##
##   PROJECTILE  -> res://scenes/skills/projectile.tscn
##   RING_BLAST  -> res://scenes/skills/area_effect.tscn, centred on the caster
##   GROUND_AOE  -> res://scenes/skills/area_effect.tscn, telegraphed in front
##   CHAIN       -> instant damage to the nearest enemies + a Line2D flash
##   EARTH_CRACK -> res://scenes/skills/earth_crack.tscn (fissure along `dir`)
##   FLOOD       -> res://scenes/skills/flood.tscn (swell out, then recede)
##   METEOR      -> res://scenes/skills/meteor.tscn (falls on a marked circle)
##   ICE_SPIKE   -> res://scenes/skills/ice_spikes.tscn (erupt + permanent scar)
##
## Nothing here can hard-fail: scenes are loaded lazily and every target is
## probed with has_method() before it is touched (WS-ENEMY owns the enemies).

const SLOT_COUNT := 4
const PROJECTILE_SCENE := "res://scenes/skills/projectile.tscn"
const AREA_SCENE := "res://scenes/skills/area_effect.tscn"
const EARTH_CRACK_SCENE := "res://scenes/skills/earth_crack.tscn"
const FLOOD_SCENE := "res://scenes/skills/flood.tscn"
const METEOR_SCENE := "res://scenes/skills/meteor.tscn"
const ICE_SPIKE_SCENE := "res://scenes/skills/ice_spikes.tscn"
const VFX_HIT := "res://scenes/fx/vfx_hit.tscn"
const GROUND_AOE_FORWARD := 44.0
const PROJECTILE_SPAWN_OFFSET := 14.0
const ICE_SPIKE_FORWARD := 30.0
const METEOR_SEEK_RANGE := 260.0 ## snap onto the nearest monster within this
const METEOR_AHEAD := 200.0 ## ...otherwise drop this far in front of the hero
const CHAIN_LINE_LIFE := 0.15
const CHAIN_LINE_WIDTH := 3.0
const DEFAULT_SKILLS: Array[String] = [
	"res://data/skills/earth_crack.tres",
	"res://data/skills/flood.tres",
	"res://data/skills/meteor.tres",
	"res://data/skills/ice_spike.tres",
]

## The four skills, slot 0..3. Normally assigned in hero.tscn; when a slot is
## missing an entry it is filled from DEFAULT_SKILLS.
@export var skills: Array[SkillData] = []
## Extra camera shake multiplier, on top of the per-skill damage scaling.
@export var shake_scale := 1.0

var _end := PackedFloat32Array()
var _total := PackedFloat32Array()
var _reported := PackedFloat32Array()
var _projectile_scene: PackedScene
var _area_scene: PackedScene
var _earth_crack_scene: PackedScene
var _flood_scene: PackedScene
var _meteor_scene: PackedScene
var _ice_spike_scene: PackedScene
var _vfx_hit: PackedScene


func _ready() -> void:
	_ensure_skills()
	_ensure_arrays()


# ------------------------------------------------------------------ cooldowns

func cast(slot: int, origin: Vector2, dir: Vector2) -> bool:
	_ensure_skills()
	_ensure_arrays()
	if slot < 0 or slot >= skills.size():
		return false
	var data := skills[slot]
	if data == null:
		return false
	var now := _now()
	if now < _end[slot]:
		return false
	var aim := dir.normalized() if dir.length() > 0.01 else Vector2.DOWN
	var total := maxf(data.cooldown, 0.0)
	_end[slot] = now + total
	_total[slot] = total
	_reported[slot] = -1.0
	_dispatch(data, origin, aim)
	if data.sfx != &"":
		Audio.play(data.sfx)
	var shake := clampf(2.0 + float(data.damage) * 0.15, 2.0, 7.0) * maxf(shake_scale, 0.0)
	Events.camera_shake.emit(shake, 0.2)
	return true


## Cooldown in seconds left for a slot (0.0 when ready).
func cooldown_left(slot: int) -> float:
	_ensure_arrays()
	if slot < 0 or slot >= _end.size():
		return 0.0
	return maxf(_end[slot] - _now(), 0.0)


## True while the slot is still on cooldown.
func is_on_cooldown(slot: int) -> bool:
	return cooldown_left(slot) > 0.0


func _process(_delta: float) -> void:
	var n := _end.size()
	for slot in n:
		var total := _total[slot]
		var remaining := _end[slot] - _now()
		if remaining > 0.0:
			_reported[slot] = remaining
			Events.skill_cooldown.emit(slot, remaining, total)
		elif _reported[slot] >= 0.0:
			_reported[slot] = -1.0
			Events.skill_cooldown.emit(slot, 0.0, total)


func _now() -> float:
	return Time.get_ticks_msec() / 1000.0


func _ensure_arrays() -> void:
	var n := maxi(skills.size(), SLOT_COUNT)
	if _end.size() == n:
		return
	_end.resize(n)
	_total.resize(n)
	_reported.resize(n)
	for i in n:
		_reported[i] = -1.0


func _ensure_skills() -> void:
	if skills.size() >= SLOT_COUNT:
		return
	for i in SLOT_COUNT:
		if i < skills.size() and skills[i] != null:
			continue
		var path := DEFAULT_SKILLS[i]
		if not ResourceLoader.exists(path):
			continue
		var data := load(path) as SkillData
		if data == null:
			continue
		if i < skills.size():
			skills[i] = data
		else:
			skills.append(data)


# ------------------------------------------------------------------ dispatch

func _dispatch(data: SkillData, origin: Vector2, dir: Vector2) -> void:
	match data.kind:
		SkillData.Kind.PROJECTILE:
			_cast_projectile(data, origin, dir)
		SkillData.Kind.RING_BLAST:
			_spawn_area(data, origin, Vector2.DOWN, null)
		SkillData.Kind.GROUND_AOE:
			_spawn_area(data, origin + dir * GROUND_AOE_FORWARD, dir, null)
		SkillData.Kind.CHAIN:
			_cast_chain(data, origin, dir)
		SkillData.Kind.EARTH_CRACK:
			_spawn_effect(_earth_crack(), data, origin, dir)
		SkillData.Kind.FLOOD:
			_spawn_effect(_flood(), data, origin, Vector2.DOWN)
		SkillData.Kind.METEOR:
			var target := _meteor_target(origin, dir)
			_spawn_effect(_meteor(), data, target, (target - origin).normalized())
		SkillData.Kind.ICE_SPIKE:
			_spawn_effect(_ice_spike(), data, origin + dir * ICE_SPIKE_FORWARD, dir)
		_:
			_spawn_area(data, origin, Vector2.DOWN, null)


## Spawn one of the bespoke Node2D skill effects at `at` and hand it its data.
func _spawn_effect(scene: PackedScene, data: SkillData, at: Vector2, dir: Vector2) -> void:
	var root := _container()
	if root == null or scene == null:
		return
	var fx := scene.instantiate() as Node2D
	if fx == null:
		return
	root.add_child(fx)
	fx.global_position = at
	if fx.has_method("setup"):
		fx.call("setup", data, dir, null)


## Where the meteor should land: the nearest monster within METEOR_SEEK_RANGE,
## otherwise a spot METEOR_AHEAD in front of the caster.
func _meteor_target(origin: Vector2, dir: Vector2) -> Vector2:
	var targets := _nearest_enemies(origin, METEOR_SEEK_RANGE, 1)
	if not targets.is_empty():
		return (targets[0] as Node2D).global_position
	return origin + dir * METEOR_AHEAD


func _cast_projectile(data: SkillData, origin: Vector2, dir: Vector2) -> void:
	var root := _container()
	var scene := _projectile()
	if root == null or scene == null:
		return
	var body := origin + dir * PROJECTILE_SPAWN_OFFSET
	var shot := scene.instantiate() as Node2D
	if shot == null:
		return
	root.add_child(shot)
	shot.global_position = body
	if shot.has_method("setup"):
		shot.call("setup", data, dir)
	_spawn_vfx(data, body)


func _spawn_area(data: SkillData, at: Vector2, dir: Vector2, exclude: Node) -> void:
	var root := _container()
	var scene := _area()
	if root == null or scene == null:
		return
	var fx := scene.instantiate() as Node2D
	if fx == null:
		return
	root.add_child(fx)
	fx.global_position = at
	if fx.has_method("setup"):
		fx.call("setup", data, dir, exclude)


## Chain lightning: strike the closest enemies in radius, one hop at a time,
## then draw the arc for a fraction of a second.
func _cast_chain(data: SkillData, origin: Vector2, dir: Vector2) -> void:
	var targets := _nearest_enemies(origin, data.radius, maxi(1, data.chain_count))
	var points := PackedVector2Array()
	points.append(origin)
	var from := origin
	for target in targets:
		var at: Vector2 = (target as Node2D).global_position
		points.append(at)
		_apply_damage(target, data, at - from)
		from = at
	if targets.is_empty():
		points.append(origin + dir * 48.0)
	_spawn_line(points, data.color)
	_spawn_vfx(data, origin)


func _nearest_enemies(origin: Vector2, radius: float, count: int) -> Array[Node]:
	var found: Array = []
	for node in get_tree().get_nodes_in_group("enemy"):
		if not (node is Node2D):
			continue
		if node.get("is_dead") == true:
			continue
		var dist := (node as Node2D).global_position.distance_to(origin)
		if dist <= radius:
			found.append([dist, node])
	found.sort_custom(_sort_by_distance)
	var out: Array[Node] = []
	for entry in found:
		if out.size() >= count:
			break
		out.append(entry[1] as Node)
	return out


func _sort_by_distance(a: Array, b: Array) -> bool:
	return float(a[0]) < float(b[0])


# -------------------------------------------------------------------- damage

func _apply_damage(target: Node, data: SkillData, from_offset: Vector2) -> void:
	if target == null or not target.has_method("take_damage"):
		return
	var dir := from_offset.normalized() if from_offset.length() > 0.01 else Vector2.DOWN
	target.call("take_damage", data.damage, data.element, dir)
	_apply_status(target, data)
	_spawn_hit(target)


func _apply_status(target: Node, data: SkillData) -> void:
	if not target.has_method("apply_status"):
		return
	var args := status_args(data)
	if args.is_empty():
		return
	target.call("apply_status", args[0], args[1], args[2])


## Status name, strength and duration for a skill (delegated to SkillData, which
## honours its explicit `status` override or falls back to the element default).
func status_args(data: SkillData) -> Array:
	return data.status_args() if data != null else []


func _spawn_hit(target: Node) -> void:
	if not (target is Node2D):
		return
	_spawn_scene(_hit_scene(), (target as Node2D).global_position)


func _spawn_vfx(data: SkillData, at: Vector2) -> void:
	if data == null:
		return
	_spawn_scene(data.vfx, at)


func _spawn_scene(scene: PackedScene, at: Vector2) -> void:
	if scene == null:
		return
	var root := _container()
	if root == null:
		return
	var fx := scene.instantiate() as Node2D
	if fx == null:
		return
	root.add_child(fx)
	fx.global_position = at


func _spawn_line(points: PackedVector2Array, color: Color) -> void:
	if points.size() < 2:
		return
	var root := _container()
	if root == null:
		return
	var line := Line2D.new()
	line.points = points
	line.width = CHAIN_LINE_WIDTH
	line.default_color = Color(color.r, color.g, color.b, 1.0)
	line.z_index = 40
	root.add_child(line)
	var tween := line.create_tween()
	tween.tween_property(line, "modulate:a", 0.0, CHAIN_LINE_LIFE)
	tween.tween_callback(Callable(line, "queue_free"))


# -------------------------------------------------------------------- helpers

## Where spawned effects live: the level's Projectiles container when there is
## one, otherwise the current scene, otherwise the caster's parent.
func _container() -> Node:
	var tree := get_tree()
	if tree == null:
		return null
	var scene := tree.current_scene
	if scene != null:
		for name in ["Projectiles", "Effects", "Skills"]:
			var container := scene.get_node_or_null(NodePath(name))
			if container != null:
				return container
		return scene
	return get_parent()


func _projectile() -> PackedScene:
	if _projectile_scene == null and ResourceLoader.exists(PROJECTILE_SCENE):
		_projectile_scene = load(PROJECTILE_SCENE) as PackedScene
	return _projectile_scene


func _area() -> PackedScene:
	if _area_scene == null and ResourceLoader.exists(AREA_SCENE):
		_area_scene = load(AREA_SCENE) as PackedScene
	return _area_scene


func _earth_crack() -> PackedScene:
	if _earth_crack_scene == null and ResourceLoader.exists(EARTH_CRACK_SCENE):
		_earth_crack_scene = load(EARTH_CRACK_SCENE) as PackedScene
	return _earth_crack_scene


func _flood() -> PackedScene:
	if _flood_scene == null and ResourceLoader.exists(FLOOD_SCENE):
		_flood_scene = load(FLOOD_SCENE) as PackedScene
	return _flood_scene


func _meteor() -> PackedScene:
	if _meteor_scene == null and ResourceLoader.exists(METEOR_SCENE):
		_meteor_scene = load(METEOR_SCENE) as PackedScene
	return _meteor_scene


func _ice_spike() -> PackedScene:
	if _ice_spike_scene == null and ResourceLoader.exists(ICE_SPIKE_SCENE):
		_ice_spike_scene = load(ICE_SPIKE_SCENE) as PackedScene
	return _ice_spike_scene


func _hit_scene() -> PackedScene:
	if _vfx_hit == null and ResourceLoader.exists(VFX_HIT):
		_vfx_hit = load(VFX_HIT) as PackedScene
	return _vfx_hit
