class_name WaveSpawner
extends Node
## Drives the five fixed waves of the level.
##
## The spawner is wired up once by level.gd through [method setup], then runs the
## whole wave loop as a single coroutine. It never keeps a hard reference to a
## scene that might be missing: waves are loaded from data when available and
## otherwise built in code by [method default_waves].

const ENEMY_SCENE_PATH := "res://scenes/actors/enemy.tscn"
const GRUNT_PATH := "res://data/enemies/grunt.tres"
const RUNNER_PATH := "res://data/enemies/runner.tres"
const BRUTE_PATH := "res://data/enemies/brute.tres"

## Spawn positions are jittered by this many pixels around the chosen marker.
const JITTER := 16.0
## How often we check whether the enemy container has emptied.
const CLEAR_POLL := 0.2
## Fallback centre used when no spawn markers exist.
const FALLBACK_CENTRE := Vector2(640, 360)
const FALLBACK_RADIUS := 360.0

var _hero: Node = null
var _village: Node = null
var _container: Node = null
var _spawn_points: Node = null
var _waves: Array = []
var _enemy_scene: PackedScene = null
var _running := false
var _aborted := false
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	if Events.has_signal("game_over") and not Events.game_over.is_connected(_on_game_over):
		Events.game_over.connect(_on_game_over)


## Called by level.gd. [param waves] may be empty, in which case the built-in
## five-wave composition is used.
func setup(hero: Node, village: Node, container: Node, spawn_points: Node, waves: Array) -> void:
	_hero = hero
	_village = village
	_container = container
	_spawn_points = spawn_points

	_waves = []
	if not waves.is_empty():
		for wave in waves:
			_waves.append(wave)
	else:
		_waves = default_waves()

	if is_inside_tree() and not _running:
		_run()


## The hero the spawner was wired with (kept so callers can re-target if needed).
func get_hero() -> Node:
	return _hero


## The five waves, built in code when no waves resource is present.
## 1) 6 grunts
## 2) 8 grunts + 3 runners
## 3) 5 runners + 4 grunts
## 4) 2 brutes + 8 grunts
## 5) 3 brutes + 8 runners + 6 grunts
func default_waves() -> Array[WaveData]:
	var grunt: EnemyData = _load_enemy(GRUNT_PATH, &"grunt")
	var runner: EnemyData = _load_enemy(RUNNER_PATH, &"runner")
	var brute: EnemyData = _load_enemy(BRUTE_PATH, &"brute")

	var waves: Array[WaveData] = []
	waves.append(_make_wave(3.0, [[grunt, 6, 0.7]]))
	waves.append(_make_wave(3.0, [[grunt, 8, 0.6], [runner, 3, 0.6]]))
	waves.append(_make_wave(3.0, [[runner, 5, 0.5], [grunt, 4, 0.7]]))
	waves.append(_make_wave(3.0, [[brute, 2, 1.4], [grunt, 8, 0.6]]))
	waves.append(_make_wave(3.0, [[brute, 3, 1.4], [runner, 8, 0.5], [grunt, 6, 0.6]]))
	return waves


func _run() -> void:
	if _container == null or not is_instance_valid(_container):
		return
	_running = true
	_rng.randomize()
	_run_waves()


func _run_waves() -> void:
	var total: int = _waves.size()
	if total <= 0:
		Game.win()
		return

	for index in range(total):
		if _should_stop():
			return

		Events.wave_started.emit(index, total)

		var wave: WaveData = _waves[index] as WaveData
		var delay := 3.0
		if wave != null:
			delay = maxf(wave.delay_before, 0.0)
		var delay_ok: bool = await _wait(delay)
		if not delay_ok:
			return

		if wave != null:
			var spawned: bool = await _spawn_wave(wave)
			if not spawned:
				return
		var cleared: bool = await _wait_for_clear()
		if not cleared:
			return

		Events.wave_cleared.emit(index)

	if _should_stop():
		return
	Game.win()


func _spawn_wave(wave: WaveData) -> bool:
	for entry in wave.entries:
		if entry == null or entry.enemy == null:
			continue
		var count: int = maxi(entry.count, 0)
		var interval: float = maxf(entry.interval, 0.0)
		for n in range(count):
			if _should_stop():
				return false
			_spawn_one(entry.enemy)
			if interval > 0.0 and n < count - 1:
				var ok: bool = await _wait(interval)
				if not ok:
					return false
	return true


func _spawn_one(data: EnemyData) -> void:
	if _container == null or not is_instance_valid(_container):
		return
	if _enemy_scene == null and ResourceLoader.exists(ENEMY_SCENE_PATH):
		_enemy_scene = load(ENEMY_SCENE_PATH) as PackedScene
	if _enemy_scene == null:
		return

	var enemy: Node = _enemy_scene.instantiate()
	if enemy == null:
		return

	_container.add_child(enemy)
	if enemy is Node2D:
		(enemy as Node2D).global_position = _random_spawn_position()
	if enemy.has_method("setup"):
		enemy.call("setup", data, _village)


func _wait_for_clear() -> bool:
	while true:
		if _should_stop():
			return false
		if _container == null or not is_instance_valid(_container):
			return false
		if _container.get_child_count() == 0:
			return true
		await get_tree().create_timer(CLEAR_POLL).timeout
	return true


func _wait(seconds: float) -> bool:
	if seconds > 0.0:
		await get_tree().create_timer(seconds).timeout
	return not _should_stop()


func _should_stop() -> bool:
	if _aborted:
		return true
	return Game.state == Game.State.WON or Game.state == Game.State.LOST


func _on_game_over(_won: bool) -> void:
	_aborted = true


func _random_spawn_position() -> Vector2:
	var markers: Array = _spawn_markers()
	if markers.is_empty():
		var angle: float = _rng.randf() * TAU
		return FALLBACK_CENTRE + Vector2.RIGHT.rotated(angle) * FALLBACK_RADIUS + _jitter()
	var marker: Node2D = markers[_rng.randi_range(0, markers.size() - 1)] as Node2D
	return marker.global_position + _jitter()


func _jitter() -> Vector2:
	return Vector2(_rng.randf_range(-JITTER, JITTER), _rng.randf_range(-JITTER, JITTER))


func _spawn_markers() -> Array:
	var result: Array = []
	if _spawn_points == null or not is_instance_valid(_spawn_points):
		return result
	for child in _spawn_points.get_children():
		if child is Marker2D:
			result.append(child)
	return result


func _load_enemy(path: String, fallback_id: StringName) -> EnemyData:
	if ResourceLoader.exists(path):
		var res: Variant = load(path)
		if res is EnemyData:
			return res as EnemyData
	return _fallback_enemy(fallback_id)


func _fallback_enemy(id: StringName) -> EnemyData:
	var data := EnemyData.new()
	data.id = id
	data.display_name = str(id).capitalize()
	match id:
		&"runner":
			data.max_hp = 15
			data.speed = 95.0
			data.damage = 3
			data.scale = 0.85
			data.tint = Color(0.82, 0.9, 1.0, 1.0)
		&"brute":
			data.max_hp = 120
			data.speed = 32.0
			data.damage = 15
			data.scale = 1.4
			data.knockback_resist = 0.7
		_:
			data.max_hp = 30
			data.speed = 50.0
			data.damage = 5
	return data


func _make_wave(delay: float, specs: Array) -> WaveData:
	var wave := WaveData.new()
	wave.delay_before = delay
	var entries: Array[WaveEntry] = []
	for spec in specs:
		var entry := WaveEntry.new()
		entry.enemy = spec[0] as EnemyData
		entry.count = int(spec[1])
		entry.interval = float(spec[2])
		entries.append(entry)
	wave.entries = entries
	return wave
