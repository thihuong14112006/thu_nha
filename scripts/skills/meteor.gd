class_name Meteor
extends Node2D
## Skill 3 — "Thiên Thạch". The caster calls a fireball down out of the sky onto a
## marked circle. The impact cracks the ground and sets fire to every monster caught
## inside the circle (damage + burn).
##
## setup(data, dir) is the whole public surface. The node is positioned on the
## target before setup() and falls straight down from above it.

const VFX_HIT := "res://scenes/fx/vfx_hit.tscn"
const VFX_FIRE := "res://scenes/fx/vfx_fire.tscn"
const TELEGRAPH := 0.65 ## seconds the target circle is shown before impact
const FALL := 0.42 ## seconds the fireball spends falling
const LINGER := 0.9
const FALL_FROM := -520.0 ## start height of the fireball, px above the ground
const SEGMENTS := 40
const DEFAULT_RADIUS := 95.0
const CRACK_RAYS := 6
const MARK_ALPHA := 0.2
const RING_ALPHA := 0.95

var data: SkillData
var dir := Vector2.DOWN

var _radius := DEFAULT_RADIUS
var _base := Color(1.0, 0.52, 0.15)
var _mark: Polygon2D
var _ring: Line2D
var _ball: Node2D
var _shadow: Polygon2D
var _age := 0.0
var _fired := false
var _vfx_hit: PackedScene
var _vfx_fire: PackedScene


func setup(new_data: SkillData, new_dir: Vector2, _exclude: Node = null) -> void:
	data = new_data
	dir = new_dir.normalized() if new_dir.length() > 0.01 else Vector2.DOWN
	if not is_inside_tree():
		await ready
	if not is_inside_tree():
		return
	_build()
	set_process(true)


func _ready() -> void:
	set_process(false)


func _build() -> void:
	_radius = maxf(data.radius if data != null else DEFAULT_RADIUS, 40.0)
	_base = data.color if data != null else Color(1.0, 0.52, 0.15)
	var circle := FxUtil.unit_circle(SEGMENTS)

	_shadow = Polygon2D.new()
	_shadow.polygon = circle
	_shadow.color = Color(0, 0, 0, 0.35)
	_shadow.z_index = -2
	add_child(_shadow)

	_mark = Polygon2D.new()
	_mark.polygon = circle
	_mark.color = Color(_base.r, _base.g, _base.b, MARK_ALPHA)
	_mark.z_index = -1
	add_child(_mark)

	# Rebuilt per frame: scaling a Line2D would scale its stroke width too.
	_ring = FxUtil.line(PackedVector2Array(), 3.0, Color(_base.lightened(0.25), RING_ALPHA))
	add_child(_ring)

	_ball = _make_ball()
	add_child(_ball)
	_ball.position = Vector2(0, FALL_FROM)


func _make_ball() -> Node2D:
	var ball := Node2D.new()
	var outer := Polygon2D.new()
	outer.polygon = FxUtil.unit_circle(16)
	outer.scale = Vector2(26, 26)
	outer.color = _base
	ball.add_child(outer)
	var core := Polygon2D.new()
	core.polygon = FxUtil.unit_circle(16)
	core.scale = Vector2(14, 14)
	core.color = Color(1.0, 0.92, 0.55)
	ball.add_child(core)
	return ball


func _process(delta: float) -> void:
	_age += delta
	var impact := TELEGRAPH + FALL
	if _age <= TELEGRAPH:
		# Target circle pulse.
		var pulse := 0.85 + 0.15 * sin(_age * 18.0)
		var rx := _radius * pulse
		var ry := _radius * pulse * 0.5
		_shadow.scale = Vector2(rx, ry)
		_mark.scale = Vector2(rx, ry)
		_ring.points = FxUtil.closed(FxUtil.ellipse_points(SEGMENTS, rx, ry))
		_ball.position = Vector2(0, FALL_FROM)
		return
	if _age < impact:
		var k := clampf((_age - TELEGRAPH) / FALL, 0.0, 1.0)
		_ball.position = Vector2(0, lerpf(FALL_FROM, 0.0, k * k))
		return
	if not _fired:
		_fired = true
		_impact()
	var fade := clampf((_age - impact) / LINGER, 0.0, 1.0)
	modulate.a = 1.0 - fade
	if _age >= impact + LINGER:
		set_process(false)
		queue_free()


func _impact() -> void:
	var origin := global_position
	var amount := data.damage if data != null else 30
	var element := data.element if data != null else SkillData.Element.FIRE
	var status: Array = data.status_args() if data != null else []
	var hits := 0
	for node in get_tree().get_nodes_in_group("enemy"):
		if node.get("is_dead") == true or not (node is Node2D):
			continue
		var world: Vector2 = (node as Node2D).global_position
		var offset := world - origin
		if offset.length() > _radius:
			continue
		if node.has_method("take_damage"):
			node.call("take_damage", amount, element, offset.normalized())
		if status.size() >= 3 and node.has_method("apply_status"):
			node.call("apply_status", status[0], status[1], status[2])
		_spawn(_hit_scene(), world)
		hits += 1
	Events.camera_shake.emit(clampf(5.0 + hits * 0.5, 5.0, 8.0), 0.3)
	_spawn(_fire_scene(), origin)
	_crack(origin)
	_ball.queue_free()


## A ring of dark fissures radiating from the impact, fading with the node.
func _crack(origin: Vector2) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(absf(origin.x) * 3.1 + absf(origin.y) * 9.7) + 1
	for i in CRACK_RAYS:
		var a := TAU * float(i) / float(CRACK_RAYS) + rng.randf_range(-0.3, 0.3)
		var far := Vector2(cos(a), sin(a)) * (_radius * rng.randf_range(0.7, 1.15))
		var pts := FxUtil.jagged_line(Vector2.ZERO, far, 4, 8.0, rng)
		add_child(FxUtil.line(pts, 7.0, Color(0.12, 0.08, 0.05, 0.9)))


func _spawn(scene: PackedScene, at: Vector2) -> void:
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


func _fire_scene() -> PackedScene:
	if _vfx_fire == null and ResourceLoader.exists(VFX_FIRE):
		_vfx_fire = load(VFX_FIRE) as PackedScene
	return _vfx_fire
