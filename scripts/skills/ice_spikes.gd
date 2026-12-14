class_name IceSpikes
extends Node2D
## Skill 4 — "Băng Đâm". Ice spears erupt from below the ground, stabbing and
## freezing (1 s) every monster over the patch. The shattered ice leaves a
## permanent frozen scar on the ground that never disappears: it is added to the
## level's `Scars` node and is never freed.
##
## setup(data, dir) is the whole public surface. The spikes themselves free
## themselves; the scar does not.

const VFX_HIT := "res://scenes/fx/vfx_hit.tscn"
const VFX_ICE := "res://scenes/fx/vfx_ice.tscn"
const SCARS := "Scars"
const RISE := 0.12 ## wind-up before the ice bursts out
const HOLD := 0.6 ## how long the spikes stand
const SINK := 0.5 ## how long the spikes take to melt back down
const DEFAULT_RADIUS := 90.0
const SHARD_COUNT := 9
const CRACK_RAYS := 7

var data: SkillData
var dir := Vector2.DOWN

var _radius := DEFAULT_RADIUS
var _base := Color(0.55, 0.85, 1.0)
var _shards: Array[Node2D] = []
var _fired := false
var _vfx_hit: PackedScene
var _vfx_ice: PackedScene


func setup(new_data: SkillData, new_dir: Vector2, _exclude: Node = null) -> void:
	data = new_data
	dir = new_dir.normalized() if new_dir.length() > 0.01 else Vector2.DOWN
	if not is_inside_tree():
		await ready
	if not is_inside_tree():
		return
	_build()
	var tw := create_tween()
	tw.tween_interval(RISE)
	tw.tween_callback(_erupt)
	tw.tween_interval(HOLD)
	tw.tween_callback(_sink)
	tw.tween_interval(SINK)
	tw.tween_callback(Callable(self, "queue_free"))


func _build() -> void:
	_radius = maxf(data.radius if data != null else DEFAULT_RADIUS, 40.0)
	_base = data.color if data != null else Color(0.55, 0.85, 1.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(absf(global_position.x) * 5.3 + absf(global_position.y) * 17.1) + 3

	# Ground cracks that appear just before the ice breaks through (temporary).
	for i in CRACK_RAYS:
		var a := TAU * float(i) / float(CRACK_RAYS) + rng.randf_range(-0.25, 0.25)
		var far := Vector2(cos(a), sin(a)) * (_radius * rng.randf_range(0.75, 1.05))
		var pts := FxUtil.jagged_line(Vector2.ZERO, far, 4, 7.0, rng)
		var crack := FxUtil.line(pts, 4.0, Color(0.75, 0.9, 1.0, 0.55))
		crack.z_index = -1
		add_child(crack)

	for i in SHARD_COUNT:
		var shard := _make_shard(rng)
		var a := TAU * float(i) / float(SHARD_COUNT) + rng.randf_range(-0.35, 0.35)
		var r := _radius * rng.randf_range(0.12, 0.72)
		shard.position = Vector2(cos(a), sin(a)) * r
		shard.rotation = rng.randf_range(-0.25, 0.25)
		shard.scale = Vector2(1.0, 0.0)
		add_child(shard)
		_shards.append(shard)


func _make_shard(rng: RandomNumberGenerator) -> Node2D:
	var shard := Node2D.new()
	var h := rng.randf_range(30.0, 54.0)
	var w := rng.randf_range(14.0, 24.0)
	var body := Polygon2D.new()
	body.polygon = FxUtil.shard_polygon(w, h)
	body.color = Color(_base.r, _base.g, _base.b, 0.95)
	shard.add_child(body)
	var core := Polygon2D.new()
	core.polygon = FxUtil.shard_polygon(w * 0.45, h * 0.72)
	core.position = Vector2(0, -h * 0.14)
	core.color = Color(1, 1, 1, 0.85)
	shard.add_child(core)
	return shard


func _erupt() -> void:
	if _fired:
		return
	_fired = true

	for shard in _shards:
		var tw := shard.create_tween()
		tw.tween_property(shard, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	_damage()
	_leave_scar()
	_spawn(_ice_scene(), global_position)


func _damage() -> void:
	var origin := global_position
	var amount := data.damage if data != null else 20
	var element := data.element if data != null else SkillData.Element.ICE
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
			node.call("take_damage", amount, element, Vector2.ZERO)
		if status.size() >= 3 and node.has_method("apply_status"):
			node.call("apply_status", status[0], status[1], status[2])
		_spawn(_hit_scene(), world)
		hits += 1
	if hits > 0:
		Events.camera_shake.emit(clampf(3.0 + hits * 0.4, 3.0, 6.0), 0.2)


func _sink() -> void:
	for shard in _shards:
		var tw := shard.create_tween()
		tw.tween_property(shard, "scale", Vector2(1.0, 0.0), SINK)
	modulate.a = 1.0
	create_tween().tween_property(self, "modulate:a", 0.0, SINK)


# ------------------------------------------------------------------ the scar

## Permanent frozen ground. Added to the level's `Scars` node (drawn under the
## actors) and never freed, so the ice damage stays on the map for the whole run.
func _leave_scar() -> void:
	var holder := _scar_holder()
	if holder == null:
		return
	var at := global_position

	var decal := Node2D.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = int(absf(at.x) * 2.7 + absf(at.y) * 11.3) + 7

	var patch := Polygon2D.new()
	patch.polygon = FxUtil.ring_points(16, _radius * 0.85, 0.3)
	patch.color = Color(0.55, 0.8, 1.0, 0.3)
	decal.add_child(patch)

	var rim := FxUtil.line(FxUtil.closed(FxUtil.ring_points(16, _radius * 0.85, 0.3)), 2.0, Color(0.8, 0.92, 1.0, 0.5))
	decal.add_child(rim)

	for i in CRACK_RAYS + 2:
		var a := TAU * float(i) / float(CRACK_RAYS + 2) + rng.randf_range(-0.25, 0.25)
		var far := Vector2(cos(a), sin(a)) * (_radius * rng.randf_range(0.8, 1.05))
		var pts := FxUtil.jagged_line(Vector2.ZERO, far, 4, 7.0, rng)
		decal.add_child(FxUtil.line(pts, 4.0, Color(0.88, 0.96, 1.0, 0.8)))

	for i in 5:
		var shard := _make_shard(rng)
		var a := rng.randf_range(0.0, TAU)
		var r := _radius * rng.randf_range(0.2, 0.7)
		shard.position = Vector2(cos(a), sin(a)) * r
		shard.scale = Vector2(rng.randf_range(0.5, 0.9), rng.randf_range(0.5, 0.9))
		shard.rotation = rng.randf_range(-0.3, 0.3)
		decal.add_child(shard)

	# No z override: the decal inherits the Scars container's layer, which the
	# level already places above the ground and below the actors.
	holder.add_child(decal)
	decal.global_position = at


## The node the permanent scar should live under: the level's `Scars` container
## (so the decal is drawn under the actors), falling back to the nearest ancestor
## that has one, then to the parent holding the other skill effects.
func _scar_holder() -> Node2D:
	var tree := get_tree()
	var scene := tree.current_scene if tree != null else null
	if scene != null and scene.is_inside_tree():
		var found := scene.get_node_or_null(NodePath(SCARS))
		if found is Node2D:
			return found as Node2D
	var p := get_parent()
	while p != null:
		var near := p.get_node_or_null(NodePath(SCARS))
		if near is Node2D:
			return near as Node2D
		p = p.get_parent()
	return get_parent() as Node2D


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


func _ice_scene() -> PackedScene:
	if _vfx_ice == null and ResourceLoader.exists(VFX_ICE):
		_vfx_ice = load(VFX_ICE) as PackedScene
	return _vfx_ice
