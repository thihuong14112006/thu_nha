extends SceneTree
## Headless smoke test for the pure logic that does not need a live scene.
##
## Run:
##   "D:\Godot_v4.8-stable_win64.exe" --headless --path "D:\godot lam game\godot-" \
##       --script res://tests/smoke_test.gd
## Exit code 0 = all passed.

var _failures := 0
var _checks := 0

func _ok(cond: bool, label: String) -> void:
	_checks += 1
	if cond:
		print("  PASS  ", label)
	else:
		_failures += 1
		printerr("  FAIL  ", label)

func _initialize() -> void:
	print("== Village Defense smoke tests ==")
	_test_health()
	_test_placeholder_frames()
	_test_anim_resolution()
	print("-- %d checks, %d failures --" % [_checks, _failures])
	quit(1 if _failures > 0 else 0)

func _test_health() -> void:
	print("[HealthComponent]")
	var hc := HealthComponent.new()
	hc.max_hp = 10
	root.add_child(hc)
	var died := {"v": false}
	var changed := {"n": 0}
	hc.died.connect(func() -> void: died["v"] = true)
	hc.changed.connect(func(_c: int, _m: int) -> void: changed["n"] += 1)
	_ok(hc.hp == 10, "starts at max_hp")
	hc.damage(4)
	_ok(hc.hp == 6, "damage reduces hp")
	hc.heal(2)
	_ok(hc.hp == 8, "heal raises hp")
	hc.heal(999)
	_ok(hc.hp == 10, "heal clamps to max_hp")
	hc.damage(999)
	_ok(hc.hp == 0, "damage floors at 0")
	_ok(died["v"], "died signal fires once")
	_ok(hc.is_alive() == false, "is_alive() is false at 0 hp")
	hc.damage(5)
	_ok(changed["n"] >= 4, "changed signal fired")
	hc.free()

func _test_placeholder_frames() -> void:
	print("[SpriteUtil.placeholder_frames]")
	var sf := SpriteUtil.placeholder_frames(Color(0.2, 0.6, 0.9))
	for name in ["idle", "walk", "attack", "hurt", "down"]:
		_ok(sf.has_animation(name), "has animation '%s'" % name)
		_ok(sf.get_frame_count(name) > 0, "animation '%s' has frames" % name)
	_ok(sf.get_frame_count("walk") >= 4, "walk has >= 4 frames")
	_ok(sf.get_frame_texture("idle", 0) != null, "idle frame 0 has a texture")

func _test_anim_resolution() -> void:
	print("[SpriteUtil.resolve_anim / play mapping]")
	var sf := SpriteFrames.new()
	sf.add_animation("idle")
	sf.add_animation("run")
	sf.add_animation("attack")
	sf.add_animation("hit")
	sf.add_animation("death")
	_ok(SpriteUtil.resolve_anim(sf, &"idle") == &"idle", "idle -> idle")
	_ok(SpriteUtil.resolve_anim(sf, &"walk") == &"run", "walk -> run (Duelyst alias)")
	_ok(SpriteUtil.resolve_anim(sf, &"hurt") == &"hit", "hurt -> hit")
	_ok(SpriteUtil.resolve_anim(sf, &"down") == &"death", "down -> death")
	_ok(SpriteUtil.resolve_anim(sf, &"nonexistent") == &"", "unknown -> empty")
	var empty := SpriteFrames.new()
	empty.remove_animation("default")
	_ok(SpriteUtil.resolve_anim(empty, &"idle") == &"", "empty frames -> empty")
	_ok(SpriteUtil.resolve_anim(empty, &"attack") == &"", "empty frames -> empty (attack)")
	var only_default := SpriteFrames.new()
	_ok(SpriteUtil.resolve_anim(only_default, &"idle") == &"default", "default anim -> idle")
