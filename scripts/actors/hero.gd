class_name Hero
extends CharacterBody2D
## Player-controlled hero.
##
## Owns: 8-direction movement with flip_h, an idle/walk/attack/hurt/down state
## machine, a short melee swing that damages enemies on physics layer 3, four
## data-driven elemental skills (through $Caster) and a downed sequence that
## ends the game.
##
## Every animation goes through SpriteUtil, so a missing art pack can never
## hard-fail the actor: when a logical animation cannot be played the node falls
## back to SpriteUtil.placeholder_frames() and replays.
##
## Damage contract (frozen): take_damage(amount, element, knockback_dir).

enum State { IDLE, MOVE, ATTACK, HURT, DOWN }

## Movement speed in pixels per second.
@export var speed := 140.0
## Optional art override. When null (or when it lacks a logical animation) the
## generated placeholder set is used instead.
@export var frames: SpriteFrames
## Body colour of the generated placeholder sprites.
@export var body_color := Color(0.42, 0.66, 1.0)
## Damage of the basic melee swing.
@export var melee_damage := 10
## Reach of the melee arc, measured from the hero centre.
@export var melee_reach := 92.0
## How far in front of the hero the MeleeArea sits (it follows `facing`).
@export var melee_offset := 26.0
## Ranged basic attack (SPACE / right mouse): the bolt thrown on a short cooldown.
@export var ice_bolt: SkillData
## Cooldown of the ice bolt, in seconds.
@export var ice_bolt_cooldown := 0.7

const ATTACK_DURATION := 0.45
const ATTACK_HIT_AT := 0.14
const HURT_DURATION := 0.22
const DEATH_DELAY := 1.0
const MELEE_ELEMENT := 0
## cos(angle) threshold of the melee cone: -0.6 ≈ a ~127°-wide arc in front.
const MELEE_DIR_DOT := -0.6
## Aim assist for the thrown ice bolt and the aimed skills: snap onto the nearest
## monster within this range and this many degrees of where the hero is facing.
const AIM_MAX_RANGE := 340.0
const AIM_MAX_ANGLE_DEG := 35.0
const VFX_HIT_PATH := "res://scenes/fx/vfx_hit.tscn"
const PROJECTILE_SCENE := "res://scenes/skills/projectile.tscn"

var state: State = State.IDLE
var facing := Vector2.DOWN
## True once the hero is downed. Other actors (WS-ENEMY) read this duck-typed
## through Node.get("is_dead") to stop targeting a defeated hero.
var is_dead := false

var _attack_timer := 0.0
var _attack_landed := true
var _hurt_timer := 0.0
var _ice_cd := 0.0
var _vfx_hit: PackedScene
var _projectile_scene: PackedScene

@onready var sprite: AnimatedSprite2D = $Sprite
@onready var body_shape: CollisionShape2D = $Collision
@onready var health: HealthComponent = $Health
@onready var caster: SkillCaster = $Caster
@onready var melee_area: Area2D = $MeleeArea
@onready var melee_shape: CollisionShape2D = $MeleeArea/Collision
@onready var hurt_box: Area2D = $HurtBox


func _ready() -> void:
	add_to_group("hero")
	if frames != null:
		sprite.sprite_frames = frames
	health.changed.connect(_on_health_changed)
	health.died.connect(_on_health_died)
	_set_melee_active(false)
	facing = Vector2.DOWN
	_update_facing()
	_play(&"idle")
	Events.hero_hp_changed.emit(health.hp, health.max_hp)


func _physics_process(delta: float) -> void:
	if state == State.DOWN:
		return
	if _ice_cd > 0.0:
		_ice_cd -= delta
	match state:
		State.ATTACK:
			_process_attack(delta)
		State.HURT:
			_process_hurt(delta)
		_:
			_process_movement(delta)
	move_and_slide()


# ------------------------------------------------------------------ movement

func _process_movement(_delta: float) -> void:
	var dir := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	velocity = dir * speed
	if dir.length() > 0.01:
		facing = dir.normalized()
	_update_facing()
	_set_state(State.MOVE if dir.length() > 0.01 else State.IDLE)

	if Input.is_action_just_pressed("attack"):
		_attack()
	elif Input.is_action_just_pressed("attack_ranged"):
		_throw_ice_bolt()
	else:
		for i in 4:
			if Input.is_action_just_pressed("skill_%d" % (i + 1)):
				_cast_skill(i)
				break


func _process_attack(delta: float) -> void:
	_attack_timer -= delta
	if not _attack_landed and _attack_timer <= ATTACK_DURATION - ATTACK_HIT_AT:
		_attack_landed = true
		_melee_swing()
	velocity = velocity.move_toward(Vector2.ZERO, 900.0 * delta)
	if _attack_timer <= 0.0:
		_set_melee_active(false)
		_set_state(State.IDLE)


func _process_hurt(delta: float) -> void:
	_hurt_timer -= delta
	velocity = velocity.move_toward(Vector2.ZERO, 700.0 * delta)
	if _hurt_timer <= 0.0 and health.is_alive():
		_set_state(State.IDLE)


# ------------------------------------------------------------------- actions

func _attack() -> void:
	_set_state(State.ATTACK)
	_attack_timer = ATTACK_DURATION
	_attack_landed = false
	_set_melee_active(true)
	Audio.play(&"attack")


## SPACE / right mouse: throw an ice bolt straight ahead (its own short cooldown,
## separate from the four elemental skills).
func _throw_ice_bolt() -> void:
	if _ice_cd > 0.0 or ice_bolt == null:
		return
	var scene := _bolt_scene()
	if scene == null:
		return
	var root := get_parent()
	if root == null:
		return
	var aim := _aim_dir()
	var bolt := scene.instantiate() as Node2D
	if bolt == null:
		return
	root.add_child(bolt)
	bolt.global_position = global_position + aim * 24.0
	if bolt.has_method("setup"):
		bolt.call("setup", ice_bolt, aim)
	_ice_cd = maxf(ice_bolt_cooldown, 0.05)
	_play(&"attack", true)
	Audio.play(ice_bolt.sfx if ice_bolt.sfx != &"" else &"hit")
	Events.camera_shake.emit(1.0, 0.08)


## Where an aimed attack should actually go. When a living monster sits within
## AIM_MAX_RANGE and AIM_MAX_ANGLE_DEG of where the hero faces, aim straight at it
## so a bolt that "looks on target" reliably connects; otherwise keep facing.
func _aim_dir() -> Vector2:
	var cos_limit := cos(deg_to_rad(AIM_MAX_ANGLE_DEG))
	var best: Vector2 = facing
	var best_dist := INF
	for node in get_tree().get_nodes_in_group("enemy"):
		if node.get("is_dead") == true or not (node is Node2D):
			continue
		var offset: Vector2 = (node as Node2D).global_position - global_position
		var dist := offset.length()
		if dist <= 1.0 or dist > AIM_MAX_RANGE or dist >= best_dist:
			continue
		if offset.normalized().dot(facing) < cos_limit:
			continue
		best_dist = dist
		best = offset.normalized()
	return best


func _bolt_scene() -> PackedScene:
	if _projectile_scene == null and ResourceLoader.exists(PROJECTILE_SCENE):
		_projectile_scene = load(PROJECTILE_SCENE) as PackedScene
	return _projectile_scene


func _cast_skill(slot: int) -> void:
	if caster == null:
		return
	caster.cast(slot, global_position, _aim_dir())


func _melee_swing() -> void:
	var targets := _melee_targets()
	for target in targets:
		_hit_target(target)
	if not targets.is_empty():
		Events.camera_shake.emit(1.6, 0.1)


## Everything worth hitting this swing: whatever the physics MeleeArea already
## sees on layer 3, plus a distance/arc query over the `enemy` group so the hit
## lands even without an extra physics frame of overlap data.
func _melee_targets() -> Array[Node]:
	var out: Array[Node] = []
	var origin := global_position
	if melee_area != null:
		for body in melee_area.get_overlapping_bodies():
			if body != self and not out.has(body):
				out.append(body)
	var nodes := get_tree().get_nodes_in_group("enemy")
	for node in nodes:
		if node == self or out.has(node) or not (node is Node2D):
			continue
		if node.get("is_dead") == true:
			continue
		var offset: Vector2 = (node as Node2D).global_position - origin
		var dist := offset.length()
		if dist <= 0.01 or dist > melee_reach:
			continue
		# A monster standing right next to the hero is hit whichever way it is, so
		# a swing never whiffs on something the player is clearly in contact with.
		if dist > melee_reach * 0.5 and offset.normalized().dot(facing) < MELEE_DIR_DOT:
			continue
		out.append(node)
	return out


func _hit_target(target: Node) -> void:
	if target == null or not target.has_method("take_damage"):
		return
	var dir := facing
	if target is Node2D:
		var offset: Vector2 = (target as Node2D).global_position - global_position
		if offset.length() > 0.01:
			dir = offset.normalized()
	target.call("take_damage", melee_damage, MELEE_ELEMENT, dir)
	_spawn_hit_vfx(target)
	Audio.play(&"hit")


# -------------------------------------------------------------------- damage

func take_damage(amount: int, _element: int, knockback_dir: Vector2) -> void:
	if state == State.DOWN:
		return
	health.damage(amount)
	SpriteUtil.flash(sprite, Color.WHITE, 0.12)
	knockback(knockback_dir, 170.0)
	Audio.play(&"hero_hurt")
	if health.is_alive():
		_set_state(State.HURT)
		_hurt_timer = HURT_DURATION


func knockback(dir: Vector2, strength: float) -> void:
	if state == State.DOWN:
		return
	var push := dir.normalized() if dir.length() > 0.01 else -facing
	velocity = push * maxf(strength, 0.0)


func _on_health_changed(current: int, max_hp: int) -> void:
	Events.hero_hp_changed.emit(current, max_hp)


func _on_health_died() -> void:
	if state == State.DOWN:
		return
	is_dead = true
	_set_state(State.DOWN)
	# Art packs usually mark death as a looping animation; the hero must stay
	# down, so pin the resolved animation to a single pass (in memory only).
	if sprite != null and sprite.sprite_frames != null and sprite.sprite_frames.has_animation(sprite.animation):
		sprite.sprite_frames.set_animation_loop(sprite.animation, false)
	velocity = Vector2.ZERO
	_set_melee_active(false)
	_disable_combat()
	_death_tween()
	Audio.play(&"hero_down")
	var tree := get_tree()
	if tree != null:
		await tree.create_timer(DEATH_DELAY).timeout
	if is_inside_tree():
		Game.lose()


func _disable_combat() -> void:
	set_deferred("collision_layer", 0)
	set_deferred("collision_mask", 0)
	if body_shape != null:
		body_shape.set_deferred("disabled", true)
	if melee_shape != null:
		melee_shape.set_deferred("disabled", true)
	if hurt_box != null:
		hurt_box.set_deferred("monitoring", false)
		hurt_box.set_deferred("monitorable", false)
	if caster != null:
		caster.set_process(false)


func _death_tween() -> void:
	if sprite == null:
		return
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(sprite, "rotation", deg_to_rad(-90.0), 0.4)
	tween.tween_property(sprite, "modulate", Color(0.62, 0.62, 0.68, 1.0), 0.4)
	tween.tween_property(sprite, "scale", sprite.scale * 0.9, 0.4)


# ------------------------------------------------------------------- visuals

func _set_state(new_state: State) -> void:
	if state == new_state:
		return
	state = new_state
	match state:
		State.MOVE:
			_play(&"walk")
		State.ATTACK:
			_play(&"attack", true)
		State.HURT:
			_play(&"hurt", true)
		State.DOWN:
			_play(&"down", true)
		_:
			_play(&"idle")


func _update_facing() -> void:
	if sprite != null:
		sprite.flip_h = facing.x < 0.0
	if melee_area != null:
		melee_area.position = facing * melee_offset


func _play(anim: StringName, restart := false) -> void:
	if sprite == null:
		return
	if SpriteUtil.play(sprite, anim, restart):
		return
	sprite.sprite_frames = SpriteUtil.placeholder_frames(body_color)
	SpriteUtil.play(sprite, anim, true)


func _set_melee_active(active: bool) -> void:
	if melee_shape != null:
		melee_shape.set_deferred("disabled", not active)


func _spawn_hit_vfx(target: Node) -> void:
	var scene := _hit_scene()
	var parent := get_parent()
	if scene == null or parent == null:
		return
	var fx := scene.instantiate() as Node2D
	if fx == null:
		return
	parent.add_child(fx)
	if target is Node2D:
		fx.global_position = (target as Node2D).global_position
	else:
		fx.global_position = global_position


func _hit_scene() -> PackedScene:
	if _vfx_hit == null and ResourceLoader.exists(VFX_HIT_PATH):
		_vfx_hit = load(VFX_HIT_PATH) as PackedScene
	return _vfx_hit
