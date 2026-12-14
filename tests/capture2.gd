extends Node
## Showcase capture: 3 monster types, an enemy's down/death frame, the hero's
## downed pose, and the VICTORY overlay. Kept under 3 s so wave 1 never spawns.
##
##   Godot --path <proj> --resolution 1280x720 res://tests/capture2.tscn

const OUT_DIR := "res://shots"

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	_run()

func _wait(sec: float) -> void:
	await get_tree().create_timer(sec).timeout

func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img == null:
		print("[show] %s FAILED" % name)
		return
	var err := img.save_png(ProjectSettings.globalize_path(OUT_DIR).path_join(name))
	print("[show] %-20s err=%d" % [name, err])

func _run() -> void:
	var level: Node = load("res://scenes/level.tscn").instantiate()
	add_child(level)
	Game.state = Game.State.PLAYING
	await _wait(0.3)

	var hero: Node2D = level.get_node("Hero") as Node2D
	var village: Node = level.get_node("Village")
	var container: Node = level.get_node("Enemies")
	var enemy_scene: PackedScene = load("res://scenes/actors/enemy.tscn")
	var base: Vector2 = hero.global_position

	var specs := [
		["grunt", base + Vector2(130, -10)],
		["runner", base + Vector2(-140, 30)],
		["brute", base + Vector2(0, 150)],
	]
	var spawned: Array[Node] = []
	for spec in specs:
		var data: Resource = load("res://data/enemies/%s.tres" % spec[0])
		var e: Node = enemy_scene.instantiate()
		container.add_child(e)
		(e as Node2D).global_position = spec[1]
		e.call("setup", data, village)
		spawned.append(e)

	await _wait(0.45)
	await _shot("10_monsters.png")

	# Kill the grunt and catch its down/death frames.
	if spawned.size() > 0:
		spawned[0].call("take_damage", 99999, 0, Vector2.RIGHT)
	await _wait(0.3)
	await _shot("11_enemy_down.png")

	# Victory overlay.
	Game.win()
	await _wait(0.5)
	await _shot("12_victory.png")

	# Clear the overlay, unpause, then kill the hero for the downed pose.
	get_tree().paused = false
	Game.state = Game.State.PLAYING
	var hud: Node = level.get_node("HUD")
	for child in hud.get_children():
		if str(child.name).to_lower().contains("end"):
			child.queue_free()
	await _wait(0.1)
	hero.call("take_damage", 999999, 0, Vector2.ZERO)
	await _wait(0.45)
	await _shot("13_hero_down.png")

	print("[show] done")
	get_tree().quit()
