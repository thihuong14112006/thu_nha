class_name Flood
extends Node2D
## Skill 2 — "Lũ Quét". A small flood swells out from the caster, washing over every
## monster it reaches (damage + slow), then drains away again: the water recedes
## back toward the caster and the ground is left dry.
##
## setup(data, dir) is the whole public surface. The node frees itself.

const SEGMENTS := 44
const RISE := 0.4 ## seconds for the water to reach its full breadth
const HOLD := 0.12 ## seconds the crest lingers
const RECEDE := 0.55 ## seconds for the water to drain back
const DEFAULT_RADIUS := 150.0
const WATER_ALPHA := 0.5
const FOAM_ALPHA := 1.0

var data: SkillData
var dir := Vector2.DOWN

var _radius := DEFAULT_RADIUS
var _base := Color(0.35, 0.62, 1.0)
var _water: Polygon2D
var _foam: Line2D
var _drain: Line2D
var _age := 0.0
var _hit: Dictionary = {}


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
	_base = data.color if data != null else Color(0.35, 0.62, 1.0)
	var circle := FxUtil.unit_circle(SEGMENTS)

	_water = Polygon2D.new()
	_water.polygon = circle
	_water.color = Color(_base.r, _base.g, _base.b, WATER_ALPHA)
	_water.z_index = -1
	add_child(_water)

	# Rings are rebuilt per frame (not scaled): scaling a Line2D would scale its
	# stroke width, turning the thin foam edge into a giant blob.
	_foam = FxUtil.line(PackedVector2Array(), 3.0, Color(_base.lightened(0.55), FOAM_ALPHA))
	add_child(_foam)

	# The draining water: a ring that shrinks back to the centre on the way out.
	_drain = FxUtil.line(PackedVector2Array(), 2.5, Color(1, 1, 1, 0.0))
	add_child(_drain)

	_water.scale = Vector2.ZERO


func _set_ring(line: Line2D, r: float) -> void:
	if line == null:
		return
	if r <= 0.5:
		line.points = PackedVector2Array()
		return
	line.points = FxUtil.closed(FxUtil.ring_points(SEGMENTS, r))


func _process(delta: float) -> void:
	_age += delta
	var crest := RISE + HOLD
	if _age <= crest:
		var k := clampf(_age / RISE, 0.0, 1.0)
		k = 1.0 - (1.0 - k) * (1.0 - k) # ease-out swell
		var r := _radius * k
		_water.scale = Vector2(r, r)
		_set_ring(_foam, r)
		_water.color = Color(_base.r, _base.g, _base.b, WATER_ALPHA)
		_foam.default_color = Color(_base.lightened(0.55), FOAM_ALPHA)
		_swell(r)
		return
	var k := clampf((_age - crest) / RECEDE, 0.0, 1.0)
	_water.scale = Vector2(_radius, _radius)
	_set_ring(_foam, _radius)
	_set_ring(_drain, _radius * (1.0 - k))
	_water.color = Color(_base.r, _base.g, _base.b, WATER_ALPHA * (1.0 - k))
	_foam.default_color = Color(_base.lightened(0.55), FOAM_ALPHA * (1.0 - k))
	_drain.default_color = Color(1, 1, 1, 0.85 * (1.0 - k))
	if _age >= crest + RECEDE:
		set_process(false)
		queue_free()


## Damage + slow every enemy the crest has reached but not yet washed over.
func _swell(r: float) -> void:
	var origin := global_position
	var amount := data.damage if data != null else 12
	var element := data.element if data != null else SkillData.Element.WATER
	var status: Array = data.status_args() if data != null else []
	for node in get_tree().get_nodes_in_group("enemy"):
		if node.get("is_dead") == true or not (node is Node2D):
			continue
		var id := node.get_instance_id()
		if _hit.has(id):
			continue
		var world: Vector2 = (node as Node2D).global_position
		if world.distance_to(origin) > r:
			continue
		_hit[id] = true
		if node.has_method("take_damage"):
			node.call("take_damage", amount, element, (world - origin).normalized())
		if status.size() >= 3 and node.has_method("apply_status"):
			node.call("apply_status", status[0], status[1], status[2])
