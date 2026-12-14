extends Node
## Visual verification for the four redesigned skills.
##
## Spawns a ring of beefy monsters around the hero, casts each skill at the right
## moment and saves a screenshot at the effect's climax, then checks that the ice
## skill's ground scar is still there once the spikes are gone.
##
##   "D:\Godot_v4.8-stable_win64_console.exe" --path "D:\godot lam game\godot-" \
##       --resolution 1280x720 res://tests/skill_showcase.tscn

const OUT_DIR := "res://shots"
const ENEMY_SCENE := "res://scenes/actors/enemy.tscn"
const ENEMY_DATA := "res://data/enemies/grunt.tres"
const MONSTER_HP := 400

var _level: Node


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	_make_containers()
	_run()


## Skill effects look for /Projectiles and ice scars for /Scars on the current
## scene; provide them here so the harness matches the real level layout.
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
		print("[skill] %s FAILED" % name)
		return
	var img := tex.get_image()
	print("[skill] %-22s err=%d" % [name, img.save_png(ProjectSettings.globalize_path(OUT_DIR).path_join(name))])


func _run() -> void:
	_level = load("res://scenes/level.tscn").instantiate()
	# Behave like the real game: this scene is the "current scene", so the skill
	# effects land in a Projectiles container and ice scars in a Scars container.
	get_tree().current_scene = self
	add_child(_level)
	Game.state = Game.State.PLAYING
	await _wait(0.5)

	var hero: Node2D = _level.get_node("Hero")
	var enemies: Node = _level.get_node("Enemies")
	var village: Node = _level.get_node("Village")
	var scene: PackedScene = load(ENEMY_SCENE)
	var data: Resource = load(ENEMY_DATA)

	var spots := [
		Vector2(655, 300), Vector2(705, 470), Vector2(575, 470),
		Vector2(640, 345), Vector2(560, 375), Vector2(725, 405),
	]
	for p in spots:
		var e: Node = scene.instantiate()
		enemies.add_child(e)
		(e as Node2D).global_position = p
		e.call("setup", data, village)
		var health: Node = e.get_node("Health")
		health.set("max_hp", MONSTER_HP)
		health.set("hp", MONSTER_HP)
	await _wait(0.5)

	# Face the cluster (up and slightly right) so aimed skills land on it.
	hero.set("facing", Vector2(0.25, -1.0).normalized())
	await _wait(0.2)

	var caster: Node = hero.get_node("Caster")

	# 1 - Nứt Đất (earth crack)
	caster.call("cast", 0, hero.global_position, hero.get("facing"))
	await _wait(0.26)
	await _shot("20_skill_earth_crack.png")
	await _wait(1.3)

	# 2 - Lũ Quét (flood): catch it at the crest
	caster.call("cast", 1, hero.global_position, Vector2.DOWN)
	await _wait(0.38)
	await _shot("21_skill_flood.png")
	await _wait(1.2)

	# 3 - Thiên Thạch (meteor): catch it right after impact
	caster.call("cast", 2, hero.global_position, hero.get("facing"))
	await _wait(1.12)
	await _shot("22_skill_meteor.png")
	await _wait(1.3)

	# 4 - Băng Đâm (ice spikes): spikes up, then the permanent scar
	caster.call("cast", 3, hero.global_position, hero.get("facing"))
	await _wait(0.3)
	await _shot("23_skill_ice_spikes.png")
	await _wait(2.2)
	await _shot("24_ice_scar_persists.png")

	# Melee reach demo (attack), aimed at the nearest monster.
	var nearest := _nearest(hero)
	if nearest != null:
		hero.set("facing", (nearest.global_position - hero.global_position).normalized())
	Input.action_press("attack")
	await _wait(0.06)
	Input.action_release("attack")
	await _wait(0.16)
	await _shot("25_melee_reach.png")

	# Count the surviving scars so the log proves they are permanent.
	var scars := get_node_or_null("Scars")
	print("[skill] persistent scars in Scars container: %d" % (scars.get_child_count() if scars != null else -1))
	print("[skill] done")
	get_tree().quit()


func _nearest(from: Node2D) -> Node2D:
	var best: Node2D = null
	var best_d := INF
	for node in get_tree().get_nodes_in_group("enemy"):
		if not (node is Node2D) or node.get("is_dead") == true:
			continue
		var d: float = from.global_position.distance_to((node as Node2D).global_position)
		if d < best_d:
			best_d = d
			best = node as Node2D
	return best
