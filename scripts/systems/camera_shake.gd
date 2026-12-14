class_name CameraShake
extends Camera2D
## Level camera: smoothly follows a target and adds a decaying random shake
## whenever anything emits Events.camera_shake(strength, duration).
##
## The shake is written to [member offset] so the follow position stays clean;
## a stronger new request always replaces a weaker one still in flight.

const FOLLOW_SPEED := 7.0
const SHAKE_RECOVER := 14.0

var _target: Node2D = null
var _shake_strength := 0.0
var _shake_time := 0.0
var _shake_duration := 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	enabled = true
	if Events.has_signal("camera_shake") and not Events.camera_shake.is_connected(_on_camera_shake):
		Events.camera_shake.connect(_on_camera_shake)


## Called by level.gd with the hero (or any Node2D).
func follow(target: Node) -> void:
	_target = target as Node2D
	if _target != null and is_instance_valid(_target):
		global_position = _target.global_position
		offset = Vector2.ZERO


func _process(delta: float) -> void:
	_follow(delta)
	_update_shake(delta)


func _follow(delta: float) -> void:
	if _target == null or not is_instance_valid(_target):
		_target = null
		return
	var goal: Vector2 = _target.global_position
	global_position = global_position.lerp(goal, clampf(FOLLOW_SPEED * delta, 0.0, 1.0))


func _update_shake(delta: float) -> void:
	if _shake_time <= 0.0:
		offset = offset.lerp(Vector2.ZERO, clampf(SHAKE_RECOVER * delta, 0.0, 1.0))
		if offset.length_squared() < 0.05:
			offset = Vector2.ZERO
		return

	_shake_time = maxf(_shake_time - delta, 0.0)
	var fade := 1.0
	if _shake_duration > 0.0:
		fade = _shake_time / _shake_duration
	var amount: float = _shake_strength * fade
	offset = Vector2(_rng.randf_range(-1.0, 1.0), _rng.randf_range(-1.0, 1.0)) * amount


func _on_camera_shake(strength: float, duration: float) -> void:
	var current := 0.0
	if _shake_duration > 0.0:
		current = _shake_strength * (_shake_time / _shake_duration)
	if strength < current:
		return
	_shake_strength = maxf(strength, 0.0)
	_shake_duration = maxf(duration, 0.05)
	_shake_time = _shake_duration
