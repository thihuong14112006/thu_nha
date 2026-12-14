extends Node
## Visual verification harness.
## Runs the real menu + level, drives real input, and saves viewport PNGs to res://shots.
##
##   "D:\Godot_v4.8-stable_win64_console.exe" --path "D:\godot lam game\godot-" \
##       --resolution 1280x720 res://tests/capture.tscn

const OUT_DIR := "res://shots"

var _level: Node

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	_make_containers()
	_run()


## Mirror the real level: skills put their visuals under /Projectiles and the ice
## skill's permanent ground scar under /Scars on the current scene.
func _make_containers() -> void:
	var fx := Node2D.new()
	fx.name = "Projectiles"
	fx.z_index = 5
	add_child(fx)
	var scars := Node2D.new()
	scars.name = "Scars"
	scars.z_index = -6
	add_child(scars)

func _wait(sec: float) -> void:
	await get_tree().create_timer(sec).timeout

func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var tex := get_viewport().get_texture()
	if tex == null:
		print("[capture] %s FAILED (no viewport texture)" % name)
		return
	var img := tex.get_image()
	if img == null:
		print("[capture] %s FAILED (no image)" % name)
		return
	var path := ProjectSettings.globalize_path(OUT_DIR).path_join(name)
	var err := img.save_png(path)
	print("[capture] %-20s err=%d size=%s" % [name, err, str(img.get_size())])

func _tap(action: String, hold: float) -> void:
	Input.action_press(action)
	await _wait(hold)
	Input.action_release(action)

func _run() -> void:
	# --- start screen -------------------------------------------------------
	var menu: Node = load("res://scenes/main.tscn").instantiate()
	add_child(menu)
	await _wait(0.6)
	await _shot("00_menu.png")
	var guide := menu.get_node_or_null("GuidePanel")
	if guide != null:
		guide.visible = true
		await _wait(0.3)
		await _shot("00b_guide.png")
		guide.visible = false
	await _wait(0.2)
	menu.queue_free()
	await _wait(0.3)

	# --- level --------------------------------------------------------------
	_level = load("res://scenes/level.tscn").instantiate()
	add_child(_level)
	Game.state = Game.State.PLAYING
	await _wait(0.8)
	await _shot("01_idle.png")

	Input.action_press("move_right")
	Input.action_press("move_down")
	await _wait(0.8)
	await _shot("02_walk.png")
	Input.action_release("move_right")
	Input.action_release("move_down")
	await _wait(0.3)

	Input.action_press("move_left")
	await _wait(0.6)
	await _shot("03_walk_left.png")
	Input.action_release("move_left")
	await _wait(0.3)

	# melee
	await _tap("attack", 0.2)
	await _shot("04_attack.png")
	await _wait(0.5)

	# ranged ice bolt (SPACE)
	Input.action_press("attack_ranged")
	await _wait(0.1)
	Input.action_release("attack_ranged")
	await _wait(0.12)
	await _shot("04b_icebolt.png")
	await _wait(0.5)

	# four elemental skills
	for i in range(1, 5):
		var a := "skill_%d" % i
		Input.action_press(a)
		await _wait(0.22)
		await _shot("05_skill%d.png" % i)
		Input.action_release(a)
		await _wait(0.75)

	# fight: let monsters come to us and swing
	await _wait(3.2)
	await _shot("06_wave.png")
	for i in range(14):
		Input.action_press("attack")
		await _wait(0.06)
		Input.action_release("attack")
		await _wait(0.28)
	await _shot("07_fight.png")
	await _wait(3.0)
	await _shot("08_late.png")

	# defeat overlay
	Game.lose()
	await _wait(0.8)
	await _shot("09_defeat.png")

	print("[capture] done")
	get_tree().quit()
