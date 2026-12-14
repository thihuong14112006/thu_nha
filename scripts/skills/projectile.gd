class_name Projectile
extends Area2D
## Travelling hero skill bolt (Fireball today; any PROJECTILE SkillData works).
##
## setup(data, dir) is the whole public surface: the caster spawns the scene,
## positions it and calls setup. The bolt flies straight, damages the first
## enemy it touches, applies the skill's status, optionally bursts into an
## area_effect explosion (fire) and then frees itself.

const AREA_SCENE := "res://scenes/skills/area_effect.tscn"
const VFX_HIT := "res://scenes/fx/vfx_hit.tscn"
const DEFAULT_SPEED := 340.0
const DEFAULT_DAMAGE := 10
const OFFSCREEN_MARGIN := 96.0

@export var lifetime := 2.0

var data: SkillData
var dir := Vector2.RIGHT
var speed := DEFAULT_SPEED

var _age := 0.0
var _dead := false
var _area_scene: PackedScene
var _vfx_hit: PackedScene


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	area_entered.connect(_on_area_entered)
	_apply_look()


func setup(new_data: SkillData, new_dir: Vector2) -> void:
	data = new_data
	dir = new_dir.normalized() if new_dir.length() > 0.01 else Vector2.RIGHT
	if data != null and data.speed > 0.0:
		speed = data.speed
	rotation = dir.angle()
	_apply_look()


func element() -> int:
	return data.element if data != null else 0


func _physics_process(delta: float) -> void:
	if _dead:
		return
	_age += delta
	position += dir * speed * delta
	if _age >= maxf(lifetime, 0.1):
		_explode(null)
		return
	if _offscreen():
		_explode(null)


func _offscreen() -> bool:
	var view := get_viewport_rect()
	if view.size.x <= 1.0 or view.size.y <= 1.0:
		return false
	var screen := get_global_transform_with_canvas().origin
	return not view.grow(OFFSCREEN_MARGIN).has_point(screen)


# -------------------------------------------------------------------- impacts

func _on_body_entered(body: Node2D) -> void:
	_hit(body)


func _on_area_entered(area: Area2D) -> void:
	_hit(area)


func _hit(node: Node) -> void:
	if _dead or node == null:
		return
	if node.has_method("take_damage"):
		_apply_damage(node)
		_explode(node)
		return
	# Friends and other non-damageable actors are flown through; anything else
	# (world geometry) stops the bolt.
	if node.is_in_group("hero") or node.is_in_group("village") or node.is_in_group("enemy"):
		return
	if node.is_in_group("walls") or node is StaticBody2D or node is TileMapLayer:
		_explode(null)


func _apply_damage(node: Node) -> void:
	var amount := data.damage if data != null else DEFAULT_DAMAGE
	var away := dir
	if node is Node2D:
		var offset: Vector2 = (node as Node2D).global_position - global_position
		if offset.length() > 0.01:
			away = offset.normalized()
	node.call("take_damage", amount, element(), away)
	_apply_status(node)
	if node is Node2D:
		_spawn_scene(_hit_scene(), (node as Node2D).global_position)


func _apply_status(node: Node) -> void:
	if not node.has_method("apply_status"):
		return
	var args := status_args()
	if args.is_empty():
		return
	node.call("apply_status", args[0], args[1], args[2])


## Status name, strength and duration for this skill (delegated to SkillData).
func status_args() -> Array:
	return data.status_args() if data != null else []


## Fire bolts burst into a radius explosion; `exclude` keeps the directly hit
## enemy from taking the same damage twice.
func _explode(exclude: Node) -> void:
	if _dead:
		return
	_dead = true
	if data != null and data.element == SkillData.Element.FIRE and data.radius > 0.0:
		var scene := _area()
		var root := get_parent()
		if scene != null and root != null:
			var fx := scene.instantiate() as Node2D
			if fx != null:
				root.add_child(fx)
				fx.global_position = global_position
				if fx.has_method("setup"):
					fx.call("setup", data, dir, exclude)
	queue_free()


# -------------------------------------------------------------------- visuals

func _apply_look() -> void:
	if data == null:
		return
	modulate = Color(data.color.r, data.color.g, data.color.b, 1.0).lightened(0.25)
	var core := get_node_or_null("Core") as Node2D
	if core != null:
		var s := clampf(data.radius / 50.0, 0.9, 2.2)
		core.scale = Vector2(s, s)
	var glow := get_node_or_null("Glow") as Node2D
	if glow != null:
		var s2 := clampf(data.radius / 50.0, 0.9, 2.2)
		glow.scale = Vector2(s2, s2)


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


func _area() -> PackedScene:
	if _area_scene == null and ResourceLoader.exists(AREA_SCENE):
		_area_scene = load(AREA_SCENE) as PackedScene
	return _area_scene


func _hit_scene() -> PackedScene:
	if _vfx_hit == null and ResourceLoader.exists(VFX_HIT):
		_vfx_hit = load(VFX_HIT) as PackedScene
	return _vfx_hit
