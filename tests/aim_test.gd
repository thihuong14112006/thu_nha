extends Node
## Regression test for hit forgiveness:
##   - the thrown ice bolt snaps onto a monster up to AIM_MAX_ANGLE_DEG off the
##     hero's facing (the "looks on target but misses" case)
##   - the melee swing hits a monster beside the hero and one pressed against the
##     hero's back
##   - the earth crack hits a monster a little way off the fissure line
##
##   Godot --headless --path <proj> res://tests/aim_test.tscn
## Exit code 0 = every hit landed.

const ENEMY_SCENE := "res://scenes/actors/enemy.tscn"
const ENEMY_DATA := "res://data/enemies/grunt.tres"
const BIG_HP := 1000

var _failures := 0
var _level: Node
var _hero: Node2D
var _enemies: Node
var _village: Node


func _ready() -> void:
	_run()


func _ok(cond: bool, label: String) -> void:
	if cond:
		print("  PASS  ", label)
	else:
		_failures += 1
		printerr("  FAIL  ", label)


func _wait(sec: float) -> void:
	await get_tree().create_timer(sec).timeout


func _run() -> void:
	_level = load("res://scenes/level.tscn").instantiate()
	add_child(_level)
	Game.state = Game.State.PLAYING
	await _wait(0.4)
	_hero = _level.get_node("Hero")
	_enemies = _level.get_node("Enemies")
	_village = _level.get_node("Village")

	print("== aim / hitbox test ==")

	# 1. Ice bolt: monster 26° off straight up, inside the 35° assist cone.
	var e1 := _spawn(Vector2(sin(deg_to_rad(26.0)), -cos(deg_to_rad(26.0))) * 220.0)
	_hero.set("facing", Vector2(0, -1))
	await _wait(0.1)
	await _tap("attack_ranged", 0.05)
	await _wait(1.0)
	_ok(_hp(e1) < BIG_HP, "ice bolt hits a monster 26° off the facing")
	e1.queue_free()
	await _wait(0.2)

	# 2. Melee: monster 30° to the side, inside the reach.
	var e2 := _spawn(Vector2(sin(deg_to_rad(30.0)), -cos(deg_to_rad(30.0))) * 70.0)
	_hero.set("facing", Vector2(0, -1))
	await _wait(0.1)
	await _tap("attack", 0.35)
	await _wait(0.3)
	_ok(_hp(e2) < BIG_HP, "melee hits a monster 30° to the side")
	e2.queue_free()
	await _wait(0.2)

	# 3. Melee: monster right behind but touching the hero.
	var e3 := _spawn(Vector2(0, 40.0))
	_hero.set("facing", Vector2(0, -1))
	await _wait(0.1)
	await _tap("attack", 0.35)
	await _wait(0.3)
	_ok(_hp(e3) < BIG_HP, "melee hits a monster pressed against the hero's back")
	e3.queue_free()
	await _wait(0.2)

	# 4. Earth crack: monster 30 px to the side of the fissure.
	var e4 := _spawn(Vector2(30.0, -170.0))
	_hero.set("facing", Vector2(0, -1))
	await _wait(0.1)
	var caster: Node = _hero.get_node("Caster")
	caster.call("cast", 0, _hero.global_position, Vector2(0, -1))
	await _wait(0.5)
	_ok(_hp(e4) < BIG_HP, "earth crack hits a monster 30 px off the fissure")

	print("-- %d failure(s) --" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


func _spawn(offset: Vector2) -> Node:
	var e: Node = load(ENEMY_SCENE).instantiate()
	_enemies.add_child(e)
	(e as Node2D).global_position = _hero.global_position + offset
	e.call("setup", load(ENEMY_DATA), _village)
	e.set_physics_process(false) # keep it still so the test is deterministic
	var health: Node = e.get_node("Health")
	health.set("max_hp", BIG_HP)
	health.set("hp", BIG_HP)
	return e


func _hp(e: Node) -> int:
	return int(e.get_node("Health").get("hp"))


func _tap(action: String, hold: float) -> void:
	Input.action_press(action)
	await _wait(hold)
	Input.action_release(action)
