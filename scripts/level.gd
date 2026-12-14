class_name Level
extends Node2D
## Root of the playable scene. Wires the wave spawner to the hero, village,
## enemy container and spawn markers, then points the camera at the hero.
##
## The hero and village own their own damage/death handling (they call
## Game.lose()); the spawner owns the wave loop and calls Game.win().

const WAVES_PATH := "res://data/waves/waves.tres"

@onready var _hero: Node = $Hero
@onready var _village: Node = $Village
@onready var _enemies: Node = $Enemies
@onready var _spawn_points: Node = $SpawnPoints
@onready var _spawner: Node = $Spawner
@onready var _camera: Camera2D = $Camera


func _ready() -> void:
	_wire_spawner()
	_wire_camera()


func _wire_spawner() -> void:
	if _spawner == null or not _spawner.has_method("setup"):
		return
	var waves: Array = _load_waves()
	if waves.is_empty() and _spawner.has_method("default_waves"):
		waves = _spawner.call("default_waves")
	_spawner.call("setup", _hero, _village, _enemies, _spawn_points, waves)


## waves.tres is optional: when absent the spawner builds the five waves itself.
func _load_waves() -> Array:
	if not ResourceLoader.exists(WAVES_PATH):
		return []
	var res: Variant = load(WAVES_PATH)
	if res is Array:
		return res as Array
	return []


func _wire_camera() -> void:
	if _camera == null:
		return
	if _camera.has_method("follow"):
		_camera.call("follow", _hero)
