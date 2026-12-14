extends Node
## Headless end-to-end game-loop test: runs the real level, aims the hero at the
## nearest monster and auto-attacks (with a long melee reach) so the 5-wave loop
## can reach Game.State.WON.
##
##   Godot --headless --path <proj> res://tests/game_loop_test.tscn
## Exit code 0 = reached WON.

const FAST_SCALE := 8.0
const MAX_REAL_SECONDS := 150.0

var _frame := 0
var _start_ms := 0
var _hero: Node2D

func _ready() -> void:
	Engine.time_scale = FAST_SCALE
	_start_ms = Time.get_ticks_msec()

	# Connect before adding the level so wave 1 is not missed.
	Events.wave_started.connect(func(i: int, total: int) -> void:
		print("[loop] wave %d / %d started" % [i + 1, total]))
	Events.wave_cleared.connect(func(i: int) -> void:
		print("[loop] wave %d cleared" % (i + 1)))
	Events.village_hp_changed.connect(func(cur: int, mx: int) -> void:
		print("[loop] village hp %d / %d" % [cur, mx]))
	Events.game_over.connect(func(won: bool) -> void:
		print("[loop] game_over won=%s" % str(won))
		print("[loop] RESULT ", "PASS" if won else "FAIL")
		get_tree().quit(0 if won else 1))

	var level: Node = load("res://scenes/level.tscn").instantiate()
	add_child(level)
	Game.state = Game.State.PLAYING

	_hero = level.get_node("Hero") as Node2D
	_hero.set("melee_reach", 6000.0)
	# Survive: the point of this test is the wave loop, not balance.
	_hero.get_node("Health").set("max_hp", 1000000)
	_hero.get_node("Health").set("hp", 1000000)
	var vhealth: Node = level.get_node("Village/Health")
	vhealth.set("max_hp", 1000000)
	vhealth.set("hp", 1000000)

	print("[loop] started (time_scale=%s, real budget %ds)" % [str(FAST_SCALE), int(MAX_REAL_SECONDS)])


func _physics_process(_delta: float) -> void:
	_frame += 1
	_aim_at_nearest_enemy()
	# Toggle attack every other frame so is_action_just_pressed fires repeatedly.
	if _frame % 2 == 0:
		Input.action_press("attack")
	else:
		Input.action_release("attack")

	if (Time.get_ticks_msec() - _start_ms) > MAX_REAL_SECONDS * 1000.0:
		print("[loop] TIMEOUT, Game.state=%s" % str(Game.state))
		print("[loop] RESULT FAIL")
		get_tree().quit(1)


func _aim_at_nearest_enemy() -> void:
	if _hero == null:
		return
	var best: Node2D = null
	var best_d := INF
	for node in get_tree().get_nodes_in_group("enemy"):
		if node.get("is_dead") == true or not (node is Node2D):
			continue
		var d: float = _hero.global_position.distance_to((node as Node2D).global_position)
		if d < best_d:
			best_d = d
			best = node as Node2D
	if best != null and best_d > 1.0:
		var dir := (best.global_position - _hero.global_position).normalized()
		_hero.set("facing", dir)
