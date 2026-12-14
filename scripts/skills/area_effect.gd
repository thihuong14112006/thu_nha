class_name AreaEffect
extends Area2D
## One-shot radial hero effect, used for two SkillData kinds:
##
##   RING_BLAST  Frost Nova: centred on the hero, damages immediately.
##   GROUND_AOE  Earth Spike: telegraphed for data.duration, then bursts.
##
## setup(data, dir, exclude) does everything. The node damages the `enemy`
## group by distance (no physics frame required), then fades and frees itself.

const VFX_HIT := "res://scenes/fx/vfx_hit.tscn"
const DEFAULT_RADIUS := 60.0
const DEFAULT_DAMAGE := 10
const MIN_SEGMENTS := 8

## How long the visual lingers after the burst before the node frees itself.
@export var linger := 0.35
## Circle resolution of the drawn fill / ring.
@export var segments := 36

var data: SkillData
var dir := Vector2.DOWN
var exclude: Node

var _fired := false
var _booted := false
var _vfx_hit: PackedScene

@onready var fill: Polygon2D = get_node_or_null("Fill") as Polygon2D
@onready var ring: Line2D = get_node_or_null("Ring") as Line2D


func setup(new_data: SkillData, new_dir: Vector2, new_exclude: Node = null) -> void:
	data = new_data
	dir = new_dir.normalized() if new_dir.length() > 0.01 else Vector2.DOWN
	exclude = new_exclude
	if _booted:
		return
	_booted = true
	if not is_inside_tree():
		await ready
	if not is_inside_tree():
		return
	_boot()


func element() -> int:
	return data.element if data != null else 0


func radius() -> float:
	if data != null and data.radius > 0.0:
		return data.radius
	return DEFAULT_RADIUS


# ----------------------------------------------------------------------- boot

func _telegraphed() -> bool:
	return data != null and data.kind == SkillData.Kind.GROUND_AOE and data.duration > 0.0


func _boot() -> void:
	_build_visual()
	if _telegraphed():
		await _telegraph()
	elif is_inside_tree():
		scale = Vector2(0.55, 0.55)
		var pop := create_tween()
		pop.tween_property(self, "scale", Vector2.ONE, 0.12)
	_fire()


func _telegraph() -> void:
	scale = Vector2(0.25, 0.25)
	modulate.a = 0.7
	var tween := create_tween()
	tween.tween_property(self, "scale", Vector2.ONE, maxf(data.duration, 0.05))
	var tree := get_tree()
	if tree == null:
		return
	await tree.create_timer(data.duration).timeout


func _fire() -> void:
	if _fired:
		return
	_fired = true
	var hits := _damage_targets()
	if _telegraphed():
		Events.camera_shake.emit(clampf(4.0 + hits * 0.5, 4.0, 7.0), 0.25)
	if not is_inside_tree():
		call_deferred("queue_free")
		return
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 0.0, maxf(linger, 0.05))
	tween.tween_callback(Callable(self, "queue_free"))


# --------------------------------------------------------------------- damage

func _damage_targets() -> int:
	var origin := global_position
	var r := radius()
	var hits := 0
	for node in get_tree().get_nodes_in_group("enemy"):
		if node == exclude or not (node is Node2D):
			continue
		if node.get("is_dead") == true:
			continue
		var offset: Vector2 = (node as Node2D).global_position - origin
		if offset.length() > r:
			continue
		_hit_target(node, offset)
		hits += 1
	if hits > 0:
		Events.camera_shake.emit(clampf(2.0 + hits * 0.4, 2.0, 5.0), 0.15)
	return hits


func _hit_target(node: Node, offset: Vector2) -> void:
	if not node.has_method("take_damage"):
		return
	var away := dir if offset.length() <= 0.01 else offset.normalized()
	var amount := data.damage if data != null else DEFAULT_DAMAGE
	node.call("take_damage", amount, element(), away)
	if data != null and data.knockback > 0.0 and node.has_method("knockback"):
		node.call("knockback", away, data.knockback)
	_apply_status(node)
	_spawn_scene(_hit_scene(), (node as Node2D).global_position)


func _apply_status(node: Node) -> void:
	if not node.has_method("apply_status"):
		return
	var args := status_args()
	if args.is_empty():
		return
	node.call("apply_status", args[0], args[1], args[2])


## Status name, strength and duration for this skill (delegated to SkillData,
## which honours its explicit `status` override or the element default).
func status_args() -> Array:
	return data.status_args() if data != null else []


# -------------------------------------------------------------------- visuals

func _build_visual() -> void:
	var r := radius()
	var shape := get_node_or_null("Collision") as CollisionShape2D
	if shape != null:
		var circle := CircleShape2D.new()
		circle.radius = r
		shape.shape = circle
	var points := _circle_points(r)
	if fill != null:
		fill.polygon = points
		fill.color = _tint(0.22)
	if ring != null:
		var loop := points.duplicate()
		loop.append(points[0])
		ring.points = loop
		ring.width = 2.5
		ring.default_color = _tint(0.95)


func _circle_points(r: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var n := maxi(segments, MIN_SEGMENTS)
	for i in n:
		var angle := TAU * float(i) / float(n)
		out.append(Vector2(cos(angle), sin(angle)) * r)
	if out.is_empty():
		out.append(Vector2.ZERO)
	return out


func _tint(alpha: float) -> Color:
	var base := Color(1.0, 0.85, 0.4, 1.0)
	if data != null:
		base = data.color
	return Color(base.r, base.g, base.b, alpha)


func _spawn_scene(scene: PackedScene, at: Vector2) -> void:
	if scene == null:
		return
	var root := get_parent()
	if root == null:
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
