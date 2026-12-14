class_name EarthCrack
extends Node2D
## Skill 1 — "Nứt Đất". A jagged fissure rips forward from the caster along `dir`
## for up to `data.radius` pixels. Everything standing on the broken ground takes
## damage, is shoved to one side and is briefly stunned.
##
## setup(data, dir) is the whole public surface. The node frees itself: the crack
## (unlike the ice skill) does not stay behind.

const VFX_HIT := "res://scenes/fx/vfx_hit.tscn"
const HALF_WIDTH := 38.0 ## damaging half-width of the fissure, px (generous on purpose)
const TELEGRAPH := 0.12
const LINGER := 0.7
const DEFAULT_RANGE := 200.0
const SEGMENT_LENGTH := 26.0
const CHIP_COUNT := 10

var data: SkillData
var dir := Vector2.RIGHT

var _points := PackedVector2Array()
var _reach := DEFAULT_RANGE
var _fired := false
var _vfx_hit: PackedScene


func setup(new_data: SkillData, new_dir: Vector2, _exclude: Node = null) -> void:
	data = new_data
	dir = new_dir.normalized() if new_dir.length() > 0.01 else Vector2.RIGHT
	if not is_inside_tree():
		await ready
	if not is_inside_tree():
		return
	_build()


func _build() -> void:
	_reach = maxf(data.radius if data != null else DEFAULT_RANGE, 40.0)
	var base := data.color if data != null else Color(0.72, 0.5, 0.28)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(absf(global_position.x) * 7.13 + absf(global_position.y) * 13.7) + 1
	var segs := int(clampf(_reach / SEGMENT_LENGTH, 7.0, 18.0))
	_points = FxUtil.jagged_line(Vector2.ZERO, dir * _reach, segs, 5.0, rng)

	# A dark fissure with a thin bright seam down its middle.
	add_child(FxUtil.line(_points, 17.0, Color(base.darkened(0.78), 0.95)))
	add_child(FxUtil.line(_points, 4.0, Color(base.lightened(0.45), 0.95)))
	_chips(base, rng)

	modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 1.0, TELEGRAPH)
	tw.tween_callback(_fire)
	tw.tween_property(self, "modulate:a", 0.0, LINGER)
	tw.tween_callback(Callable(self, "queue_free"))


## Ragged chunks of earth thrown up on either side of the seam.
func _chips(base: Color, rng: RandomNumberGenerator) -> void:
	var perp := Vector2(-dir.y, dir.x)
	for i in CHIP_COUNT:
		var t := rng.randf_range(0.05, 0.95)
		var side := 1.0 if rng.randf() > 0.5 else -1.0
		var w := rng.randf_range(4.0, 9.0)
		var h := rng.randf_range(4.0, 9.0)
		var chip := Polygon2D.new()
		chip.polygon = PackedVector2Array([Vector2(-w, 0), Vector2(0, -h), Vector2(w, h * 0.2)])
		chip.position = dir * (_reach * t) + perp * side * rng.randf_range(10.0, 22.0)
		chip.rotation = rng.randf_range(-0.6, 0.6)
		chip.color = Color(base.darkened(rng.randf_range(0.3, 0.6)), 0.95)
		add_child(chip)


func _fire() -> void:
	if _fired:
		return
	_fired = true
	var origin := global_position
	var perp := Vector2(-dir.y, dir.x)
	var amount := data.damage if data != null else 12
	var element := data.element if data != null else SkillData.Element.EARTH
	var status: Array = data.status_args() if data != null else []
	var hits := 0
	for node in get_tree().get_nodes_in_group("enemy"):
		if node.get("is_dead") == true or not (node is Node2D):
			continue
		var world: Vector2 = (node as Node2D).global_position
		var local := world - origin
		if FxUtil.polyline_distance(local, _points) > HALF_WIDTH:
			continue
		var side := signf(local.dot(perp))
		if side == 0.0:
			side = 1.0
		if node.has_method("take_damage"):
			node.call("take_damage", amount, element, perp * side)
		_apply_status(node, status)
		_spawn_scene(_hit_scene(), world)
		hits += 1
	if hits > 0:
		Events.camera_shake.emit(clampf(3.0 + hits * 0.4, 3.0, 6.0), 0.2)


func _apply_status(node: Node, status: Array) -> void:
	if status.size() < 3 or not node.has_method("apply_status"):
		return
	node.call("apply_status", status[0], status[1], status[2])


func _spawn_scene(scene: PackedScene, at: Vector2) -> void:
	var root := get_parent()
	if scene == null or root == null:
		return
	var fx := scene.instantiate() as Node2D
	if fx == null:
		return
	root.add_child(fx)
	fx.global_position = at


func _hit_scene() -> PackedScene:
	if _vfx_hit == null and ResourceLoader.exists(VFX_HIT):
		_vfx_hit = load(VFX_HIT) as PackedScene
	return _vfx_hit
