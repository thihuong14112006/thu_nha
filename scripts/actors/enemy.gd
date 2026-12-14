class_name Enemy
extends CharacterBody2D
## One monster. Everything that makes it dangerous comes from an EnemyData
## resource handed over by setup(), so the wave spawner stays in charge of what
## spawns where.
##
## States:
##   MARCH  - walk to the village; chase the hero instead while it is closer than
##            data.aggro_range.
##   ATTACK - stand still and damage the target once per data.attack_cooldown.
##   HURT   - short recovery after a hit, carrying the knockback impulse.
##   DOWN   - death flop, then queue_free() (Events.enemy_died already emitted).
##
## Statuses, applied through apply_status(): burn (dps), slow (speed), stun
## (no movement, no attack) and freeze (like stun, but reads as solid ice). All
## of them are ticked in _physics_process().

enum State { MARCH, ATTACK, HURT, DOWN }

const GROUP := &"enemy"

## Body colour for the stand-in art used while data.frames is still null
## (the real SpriteFrames are wired centrally later).
const PLACEHOLDER_BODY := Color(0.78, 0.30, 0.32, 1.0)

const KNOCKBACK_SPEED := 220.0 ## impulse applied by take_damage(), px/s
const KNOCKBACK_DECAY := 1500.0 ## px/s^2 bleed-off of the impulse
const HURT_TIME := 0.18
const ATTACK_WINDUP := 0.14 ## delay between the swing starting and the hit landing
const ATTACK_ANIM_TIME := 0.30 ## how long the attack pose is held
const DEATH_TIME := 1.0 ## seconds until the corpse is freed
const MIN_SLOW_MULT := 0.15
## SkillData.Element.LIGHTNING - a bright neutral flash reads best for a melee bite.
const MELEE_ELEMENT := 2

@export var data: EnemyData
@export var body_color: Color = PLACEHOLDER_BODY

var village: Node = null
var hero: Node2D = null
var target: Node2D = null
var state: State = State.MARCH
var facing := Vector2.DOWN
var is_dead := false

var _anim: StringName = &""
var _base_modulate := Color.WHITE
var _using_placeholder := false
var _knock_velocity := Vector2.ZERO
var _hurt_timer := 0.0
var _attack_timer := 0.0
var _swing_timer := -1.0
var _attack_anim_timer := 0.0
var _swing_target: Node = null
## kind (StringName) -> { "strength": float, "remaining": float }
var _statuses: Dictionary = {}
var _burn_accum := 0.0

@onready var sprite: AnimatedSprite2D = $Sprite
@onready var collision: CollisionShape2D = $Collision
@onready var health: HealthComponent = $Health
@onready var attack_area: Area2D = $AttackArea
@onready var hp_bar: ProgressBar = $HpBar


func _ready() -> void:
	add_to_group(GROUP)
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	if data == null:
		data = EnemyData.new() # spawn the scene by hand and it still works
	if health == null:
		push_warning("Enemy scene is missing its Health node; the monster cannot be damaged.")
		return
	_apply_data()
	health.changed.connect(_on_health_changed)
	health.died.connect(_die)
	_on_health_changed(health.hp, health.max_hp)
	if attack_area != null:
		attack_area.monitoring = true
		attack_area.monitorable = false
	_refresh_anim(&"idle", true)


# ------------------------------------------------------------------ public API

## Called by the wave spawner. Safe to call before the node is inside the tree
## (the stats are re-applied in _ready()).
func setup(p_data: EnemyData, p_village: Node) -> void:
	if p_data != null:
		data = p_data
	village = p_village
	hero = null
	_apply_data()


func take_damage(amount: int, element: int, knockback_dir: Vector2) -> void:
	if is_dead or amount <= 0:
		return
	if data == null:
		data = EnemyData.new()
	if health == null:
		return
	health.damage(amount)
	if sprite != null:
		SpriteUtil.flash(sprite, _element_color(element))
	if is_dead:
		return # health.died already ran the death sequence
	if knockback_dir != Vector2.ZERO:
		var resist := clampf(data.knockback_resist, 0.0, 0.95)
		_knock_velocity += knockback_dir.normalized() * KNOCKBACK_SPEED * (1.0 - resist)
	_enter_hurt()
	_sfx(&"enemy_hit")


func apply_status(kind: StringName, strength: float, duration: float) -> void:
	if is_dead or duration <= 0.0:
		return
	var old_strength := 0.0
	var old_remaining := 0.0
	if _statuses.has(kind):
		var cur: Dictionary = _statuses[kind]
		old_strength = float(cur.get("strength", 0.0))
		old_remaining = float(cur.get("remaining", 0.0))
	_statuses[kind] = {
		"strength": maxf(old_strength, strength),
		"remaining": maxf(old_remaining, duration),
	}
	if kind == &"burn":
		_burn_accum = 0.0
	_update_status_visuals()


# ------------------------------------------------------------------ main loop

func _physics_process(delta: float) -> void:
	if is_dead:
		return
	_tick_statuses(delta)
	_tick_timers(delta)
	var moving := false
	if state == State.HURT:
		_hurt_timer -= delta
		if _hurt_timer <= 0.0:
			state = State.MARCH
		velocity = _knock_velocity
	elif has_status(&"stun") or has_status(&"freeze"):
		velocity = _knock_velocity
		moving = false
	else:
		moving = _step_ai(delta)
	move_and_slide()
	_update_anim(moving)
	if sprite != null:
		sprite.flip_h = facing.x < 0.0


## Walk or attack. Returns true when the monster actually moved this frame.
func _step_ai(delta: float) -> bool:
	target = _pick_target()
	if target == null:
		velocity = _knock_velocity
		return false
	var to := target.global_position - global_position
	var dist := to.length()
	var dir := to / dist if dist > 0.001 else Vector2.ZERO
	if dir != Vector2.ZERO:
		facing = dir
	if dist <= _reach_for(target):
		state = State.ATTACK
		velocity = _knock_velocity
		_attack_timer -= delta
		if _attack_timer <= 0.0 and _swing_timer <= 0.0:
			_start_attack(target)
		return false
	state = State.MARCH
	velocity = dir * data.speed * _speed_multiplier() + _knock_velocity
	return dir != Vector2.ZERO


func _start_attack(t: Node) -> void:
	_attack_timer = maxf(data.attack_cooldown, 0.15)
	_swing_target = t
	_swing_timer = ATTACK_WINDUP
	_attack_anim_timer = ATTACK_ANIM_TIME
	_refresh_anim(&"attack", true)


func _deal_hit() -> void:
	_swing_timer = -1.0
	var t := _pick_hit_target()
	var aimed := _swing_target
	_swing_target = null
	if t == null:
		return
	var tn := t as Node2D
	if tn == null or not _targetable(t) or not t.has_method("take_damage"):
		return
	var dir := (tn.global_position - global_position).normalized()
	t.take_damage(data.damage, MELEE_ELEMENT, dir)
	if t == aimed and t.is_in_group(&"hero"):
		Events.camera_shake.emit(2.0, 0.12)
	_sfx(&"enemy_attack" if t.is_in_group(&"hero") else &"village_hit")


## The swing lands on whatever is still in reach if the intended target is still
## there, otherwise on anything the AttackArea is overlapping right now.
func _pick_hit_target() -> Node:
	var aimed := _swing_target
	if aimed != null and is_instance_valid(aimed) and aimed is Node2D and _targetable(aimed):
		if global_position.distance_to((aimed as Node2D).global_position) <= _reach_for(aimed) + 16.0:
			return aimed
	var overlapping := _overlapping_targets()
	if not overlapping.is_empty():
		if aimed != null and overlapping.has(aimed):
			return aimed
		return overlapping[0]
	return null


func _overlapping_targets() -> Array[Node]:
	var found: Array[Node] = []
	if attack_area == null:
		return found
	for body in attack_area.get_overlapping_bodies():
		if _is_damageable(body) and not found.has(body):
			found.append(body)
	for area in attack_area.get_overlapping_areas():
		if area == null or not is_instance_valid(area):
			continue
		var owner_node: Node = area.get_parent()
		if owner_node == null:
			owner_node = area
		if _is_damageable(owner_node) and not found.has(owner_node):
			found.append(owner_node)
	return found


func _is_damageable(n: Node) -> bool:
	return (
		n != null
		and is_instance_valid(n)
		and n != self
		and not n.is_in_group(GROUP)
		and n.has_method("take_damage")
		and _targetable(n)
	)


# ------------------------------------------------------------------ targeting

func _pick_target() -> Node2D:
	var h := _get_hero()
	if h != null and _targetable(h) and global_position.distance_to(h.global_position) <= data.aggro_range:
		return h
	var v := village as Node2D
	if v != null and _targetable(v):
		return v
	if h != null and _targetable(h):
		return h # no village wired up: the hero is the only thing left to eat
	return null


func _get_hero() -> Node2D:
	if hero != null and is_instance_valid(hero) and hero.is_inside_tree():
		return hero
	hero = get_tree().get_first_node_in_group(&"hero") as Node2D
	return hero


## False for anything dead or already gone (the hero exposes is_dead too).
func _targetable(n: Node) -> bool:
	if n == null or not is_instance_valid(n):
		return false
	var dead: Variant = n.get("is_dead")
	return not (dead != null and bool(dead))


## Distance from the target's centre at which the monster stops and swings.
## Uses the target's own Collision shape so the range means "to its edge".
func _reach_for(t: Node) -> float:
	return maxf(data.attack_range, 1.0) + _target_radius(t) + 6.0


func _target_radius(t: Node) -> float:
	var cs := t.get_node_or_null("Collision") as CollisionShape2D
	if cs == null or cs.shape == null:
		return 0.0
	var s := _node_scale(t)
	var shape := cs.shape
	if shape is CircleShape2D:
		return (shape as CircleShape2D).radius * s
	if shape is RectangleShape2D:
		var r := shape as RectangleShape2D
		return maxf(r.size.x, r.size.y) * 0.5 * s
	return 0.0


func _node_scale(n: Node) -> float:
	if n is Node2D:
		var gs := (n as Node2D).global_transform.get_scale()
		return maxf(absf(gs.x), absf(gs.y))
	return 1.0


# -------------------------------------------------------------------- timers

func _tick_timers(delta: float) -> void:
	if _knock_velocity != Vector2.ZERO:
		_knock_velocity = _knock_velocity.move_toward(Vector2.ZERO, KNOCKBACK_DECAY * delta)
	if _attack_anim_timer > 0.0:
		_attack_anim_timer -= delta
	if _swing_timer > 0.0:
		_swing_timer -= delta
		if _swing_timer <= 0.0:
			_deal_hit()


# ------------------------------------------------------------------- statuses

func _tick_statuses(delta: float) -> void:
	if _statuses.is_empty():
		return
	var expired: Array[StringName] = []
	for key in _statuses.keys():
		var s: Dictionary = _statuses[key]
		var remaining := float(s.get("remaining", 0.0)) - delta
		if key == &"burn":
			_burn_accum += float(s.get("strength", 0.0)) * delta
			if _burn_accum >= 1.0:
				var tick_count := int(_burn_accum)
				_burn_accum -= float(tick_count)
				_burn_tick(tick_count)
		if remaining <= 0.0:
			expired.append(key)
		else:
			s["remaining"] = remaining
	for key in expired:
		_statuses.erase(key)
	_update_status_visuals()


func _burn_tick(amount: int) -> void:
	if is_dead or health == null or amount <= 0:
		return
	health.damage(amount)
	if sprite != null:
		SpriteUtil.flash(sprite, Color(1.0, 0.55, 0.2, 1.0), 0.08)


func has_status(kind: StringName) -> bool:
	return _statuses.has(kind)


func _status_strength(kind: StringName) -> float:
	if not _statuses.has(kind):
		return 0.0
	return float((_statuses[kind] as Dictionary).get("strength", 0.0))


func _speed_multiplier() -> float:
	return clampf(1.0 - _status_strength(&"slow"), MIN_SLOW_MULT, 1.0)


func _update_status_visuals() -> void:
	if sprite == null:
		return
	var tint := _base_modulate
	if has_status(&"burn"):
		tint = tint * Color(1.35, 0.7, 0.5, 1.0)
	if has_status(&"slow"):
		tint = tint * Color(0.6, 0.9, 1.4, 1.0)
	if has_status(&"stun"):
		tint = tint * Color(1.5, 1.45, 0.7, 1.0)
	if has_status(&"freeze"):
		tint = tint * Color(0.55, 0.8, 1.35, 1.0)
	sprite.modulate = tint
	sprite.speed_scale = 0.0 if (has_status(&"stun") or has_status(&"freeze")) else 1.0


func _enter_hurt() -> void:
	if has_status(&"stun") or has_status(&"freeze"):
		return # already locked in place; no need to interrupt anything
	state = State.HURT
	_hurt_timer = HURT_TIME
	_refresh_anim(&"hurt", true)


# ---------------------------------------------------------------------- death

func _die() -> void:
	if is_dead:
		return
	is_dead = true
	state = State.DOWN
	target = null
	_swing_target = null
	_swing_timer = -1.0
	_knock_velocity = Vector2.ZERO
	velocity = Vector2.ZERO
	_statuses.clear()
	if collision != null:
		collision.set_deferred("disabled", true)
	if attack_area != null:
		attack_area.set_deferred("monitoring", false)
	if hp_bar != null:
		hp_bar.visible = false
	set_physics_process(false)

	if sprite != null:
		sprite.speed_scale = 1.0
		sprite.modulate = Color(_base_modulate.r, _base_modulate.g, _base_modulate.b, 1.0)
		if not SpriteUtil.play(sprite, &"down", true):
			sprite.sprite_frames = SpriteUtil.placeholder_frames(body_color)
			_using_placeholder = true
			SpriteUtil.play(sprite, &"down", true)
		var flop := (PI * 0.5) * (1.0 if facing.x >= 0.0 else -1.0)
		var tw := create_tween()
		tw.set_parallel(true)
		tw.tween_property(sprite, "rotation", flop, DEATH_TIME * 0.5)
		tw.tween_property(self, "modulate:a", 0.0, DEATH_TIME * 0.55).set_delay(DEATH_TIME * 0.45)

	_sfx(&"enemy_die")
	Events.enemy_died.emit(self)
	# create_timer keeps running while the tree is paused, so the corpse always
	# gets collected even if the village fell on the same frame.
	await get_tree().create_timer(DEATH_TIME).timeout
	queue_free()


# ------------------------------------------------------------------ animation

func _ensure_frames() -> void:
	if sprite == null:
		return
	if data != null and data.frames != null:
		sprite.sprite_frames = data.frames
		_using_placeholder = false
	elif not _using_placeholder:
		sprite.sprite_frames = SpriteUtil.placeholder_frames(body_color)
		_using_placeholder = true


func _refresh_anim(anim: StringName, force := false) -> void:
	if sprite == null:
		return
	if anim == _anim and not force:
		return
	if not SpriteUtil.play(sprite, anim, true):
		# The pack has no such animation: fall back to generated art and replay.
		sprite.sprite_frames = SpriteUtil.placeholder_frames(body_color)
		_using_placeholder = true
		SpriteUtil.play(sprite, anim, true)
	_anim = anim


func _update_anim(moving: bool) -> void:
	if state == State.HURT:
		_refresh_anim(&"hurt")
	elif _swing_timer > 0.0 or _attack_anim_timer > 0.0:
		_refresh_anim(&"attack")
	elif moving:
		_refresh_anim(&"walk")
	else:
		_refresh_anim(&"idle")


# --------------------------------------------------------------------- wiring

func _apply_data() -> void:
	if data == null or not is_node_ready():
		return
	var hp_max := maxi(data.max_hp, 1)
	if health != null:
		health.max_hp = hp_max
		health.hp = hp_max
	var s := data.scale if data.scale > 0.0 else 1.0
	scale = Vector2(s, s)
	_base_modulate = data.tint
	if sprite != null:
		sprite.modulate = _base_modulate
	_ensure_frames()
	# The frames may have been swapped (placeholder -> real pack): make sure the
	# animation actually restarts on the new set.
	var anim := _anim if _anim != &"" else &"idle"
	_refresh_anim(anim, true)
	_place_hp_bar()
	_update_status_visuals()


## Park the floating HP bar just above this monster's real artwork instead of at a
## fixed cell offset (cell sizes differ per art family).
func _place_hp_bar() -> void:
	if hp_bar == null or sprite == null or sprite.sprite_frames == null:
		return
	var anim_name := sprite.animation
	if anim_name == &"" or not sprite.sprite_frames.has_animation(anim_name):
		return
	var top := SpriteUtil.art_top_local(sprite.sprite_frames, anim_name)
	hp_bar.offset_top = top - 11.0
	hp_bar.offset_bottom = top - 3.0


func _on_health_changed(current: int, max_hp: int) -> void:
	if hp_bar == null:
		return
	hp_bar.max_value = float(maxi(max_hp, 1))
	hp_bar.value = float(current)
	# Always visible: the player needs to read every monster's health at a glance.
	hp_bar.visible = true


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
		4:
			return Color(0.45, 0.7, 1.0, 1.0) # water
		_:
			return Color.WHITE


func _sfx(stream_name: StringName, volume_db := -4.0) -> void:
	if not is_inside_tree():
		return
	Audio.play(stream_name, volume_db)
