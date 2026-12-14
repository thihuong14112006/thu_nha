class_name Village
extends StaticBody2D
## The village the player has to keep alive. A static body with HP: monsters
## walk up to it and chew on it, and if it falls the run is lost.
##
## Every HP change is broadcast on Events.village_hp_changed so the HUD never
## needs a reference to this node.

const GROUP := &"village"

const DEFAULT_MAX_HP := 500
const HOUSE_SIZE := 96
## Base colour the generated house art is multiplied by (see _make_house_texture).
const BODY_COLOR := Color(0.74, 0.52, 0.38, 1.0)

var is_dead := false

@export var body_color: Color = BODY_COLOR

@onready var sprite: Sprite2D = $Sprite
@onready var collision: CollisionShape2D = $Collision
@onready var health: HealthComponent = $Health

var _shake_tween: Tween = null
var _sprite_home := Vector2.ZERO


func _ready() -> void:
	add_to_group(GROUP)
	if sprite != null:
		if sprite.texture == null:
			# No image asset exists for the village by design: draw one, so the
			# scene never depends on a res:// texture that might be missing.
			sprite.texture = _make_house_texture(HOUSE_SIZE)
		sprite.modulate = body_color
		_sprite_home = sprite.position
	if health != null:
		if health.max_hp <= 0:
			health.max_hp = DEFAULT_MAX_HP
		health.hp = health.max_hp
		health.changed.connect(_on_health_changed)
		health.died.connect(_die)
		_on_health_changed(health.hp, health.max_hp)
		_announce_hp_deferred()


# ------------------------------------------------------------------ public API

func take_damage(amount: int, element: int, knockback_dir: Vector2) -> void:
	if is_dead or amount <= 0 or health == null:
		return
	health.damage(amount) # -> changed -> Events.village_hp_changed
	if is_dead:
		return
	_hit_feedback(element)


func hp() -> int:
	return health.hp if health != null else 0


func max_hp() -> int:
	return health.max_hp if health != null else 0


# ------------------------------------------------------------------- feedback

func _hit_feedback(element: int) -> void:
	if sprite == null:
		return
	SpriteUtil.flash(sprite, _element_color(element), 0.15)
	_shake(5.0, 0.22)
	Events.camera_shake.emit(2.5, 0.12)
	_sfx(&"village_hit")


func _shake(strength: float, time: float) -> void:
	if sprite == null or not is_inside_tree():
		return
	if _shake_tween != null and _shake_tween.is_valid():
		_shake_tween.kill()
	sprite.position = _sprite_home
	_shake_tween = create_tween()
	var steps := maxi(4, int(time / 0.05))
	var step_time := time / float(steps)
	for i in steps:
		var amount := strength * (1.0 - float(i) / float(steps))
		var offset := _sprite_home + Vector2(randf_range(-amount, amount), randf_range(-amount, amount))
		_shake_tween.tween_property(sprite, "position", offset, step_time)
	_shake_tween.tween_property(sprite, "position", _sprite_home, 0.06)


func _die() -> void:
	if is_dead:
		return
	is_dead = true
	Events.village_hp_changed.emit(0, max_hp())
	if collision != null:
		collision.set_deferred("disabled", true)
	if sprite != null:
		SpriteUtil.flash(sprite, Color(1.0, 0.6, 0.35, 1.0), 0.4)
		var base_scale := sprite.scale
		var tw := create_tween()
		tw.set_parallel(true)
		tw.tween_property(sprite, "modulate", Color(0.24, 0.21, 0.19, 1.0), 0.8)
		tw.tween_property(sprite, "scale", base_scale * Vector2(1.06, 0.72), 0.8)
		tw.tween_property(sprite, "rotation", 0.14, 0.8)
	Events.camera_shake.emit(9.0, 0.6)
	_sfx(&"village_destroyed", 0.0)
	Game.lose()


# --------------------------------------------------------------------- wiring

func _on_health_changed(current: int, hp_max: int) -> void:
	Events.village_hp_changed.emit(current, hp_max)


## The HUD is created after this node, so repeat the opening value one frame
## later: whoever is listening then gets a correct first paint.
func _announce_hp_deferred() -> void:
	await get_tree().process_frame
	if health != null and not is_dead:
		Events.village_hp_changed.emit(health.hp, health.max_hp)


func _element_color(element: int) -> Color:
	match element:
		0:
			return Color(1.0, 0.62, 0.25, 1.0) # fire
		1:
			return Color(0.55, 0.85, 1.0, 1.0) # ice
		2:
			return Color(1.0, 1.0, 0.6, 1.0) # lightning
		3:
			return Color(0.85, 0.7, 0.45, 1.0) # earth
		_:
			return Color.WHITE


func _sfx(stream_name: StringName, volume_db := -4.0) -> void:
	if not is_inside_tree():
		return
	Audio.play(stream_name, volume_db)


# ------------------------------------------------------- generated house art

## Build a small grey house (roof, walls, door, windows) in code and let
## `modulate` colour it. Keeps the village free of any image dependency.
func _make_house_texture(size: int) -> ImageTexture:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))

	var wall := Color(1.0, 1.0, 1.0, 1.0)
	var wall_shade := Color(0.74, 0.74, 0.74, 1.0)
	var roof := Color(0.52, 0.52, 0.52, 1.0)
	var roof_dark := Color(0.34, 0.34, 0.34, 1.0)
	var door := Color(0.22, 0.19, 0.17, 1.0)
	var window := Color(1.0, 0.92, 0.5, 1.0)

	var body_top := int(size * 0.38)
	var body_left := int(size * 0.09)
	var body_w := size - body_left * 2

	# walls
	_fill(img, body_left, body_top, body_w, size - body_top - 2, wall)
	_fill(img, body_left, size - int(size * 0.16), body_w, int(size * 0.14), wall_shade)

	# stepped roof
	var roof_top := int(size * 0.06)
	var rows := maxi(body_top - roof_top, 1)
	var centre := int(size * 0.5)
	for i in rows:
		var y := roof_top + i
		var half := int(round(float(body_w) * 0.5 * (float(i) / float(rows))))
		_fill(img, centre - half, y, half * 2, 1, roof if i % 3 != 0 else roof_dark)
	_fill(img, body_left - 4, body_top - 1, body_w + 8, 3, roof_dark)

	# door + windows
	var door_w := int(size * 0.18)
	var door_h := int(size * 0.32)
	_fill(img, centre - int(door_w * 0.5), size - door_h - 2, door_w, door_h, door)
	var win := int(size * 0.16)
	_fill(img, int(size * 0.16), body_top + int(size * 0.09), win, win, window)
	_fill(img, size - int(size * 0.16) - win, body_top + int(size * 0.09), win, win, window)

	return ImageTexture.create_from_image(img)


func _fill(img: Image, x: int, y: int, w: int, h: int, col: Color) -> void:
	for yy in range(y, y + h):
		for xx in range(x, x + w):
			if xx >= 0 and yy >= 0 and xx < img.get_width() and yy < img.get_height():
				img.set_pixel(xx, yy, col)
