class_name HUD
extends CanvasLayer
## In-level HUD. Purely reactive: it listens on Events and never reaches into gameplay
## code, so any actor can be swapped out without touching the UI.
##
## Lives inside the level scene as an instance of res://scenes/ui/hud.tscn.
## Skill tiles get their real SkillData (icon + name) loaded from res://data/skills,
## so the HUD never has to reach into the hero.

const END_SCREEN_SCENE: PackedScene = preload("res://scenes/ui/end_screen.tscn")

## The four hero skills, in slot order (1..4).
const SKILL_PATHS: Array[String] = [
	"res://data/skills/earth_crack.tres",
	"res://data/skills/flood.tres",
	"res://data/skills/meteor.tres",
	"res://data/skills/ice_spike.tres",
]

## Values shown before the first HP event arrives (hero / village starting health).
const DEFAULT_HERO_HP := 100
const DEFAULT_VILLAGE_HP := 500

@onready var hero_bar: ProgressBar = $HeroBar
@onready var village_bar: ProgressBar = $VillageBar
@onready var wave_label: Label = $WaveLabel
@onready var skill_row: HBoxContainer = $Skills

var _slots: Array[SkillSlot] = []
var _end_screen: EndScreen = null


func _ready() -> void:
	# The tree is paused at game over; the HUD must keep running to show the overlay.
	process_mode = Node.PROCESS_MODE_ALWAYS

	_collect_slots()
	_set_bar(hero_bar, DEFAULT_HERO_HP, DEFAULT_HERO_HP)
	_set_bar(village_bar, DEFAULT_VILLAGE_HP, DEFAULT_VILLAGE_HP)

	Events.hero_hp_changed.connect(_on_hero_hp_changed)
	Events.village_hp_changed.connect(_on_village_hp_changed)
	Events.wave_started.connect(_on_wave_started)
	Events.skill_cooldown.connect(_on_skill_cooldown)
	Events.game_over.connect(_on_game_over)


func _collect_slots() -> void:
	_slots.clear()
	if skill_row == null:
		return
	for child in skill_row.get_children():
		if child is SkillSlot:
			_slots.append(child as SkillSlot)
	# Bind each tile to its slot index and its real skill data (icon + name).
	for i in _slots.size():
		_slots[i].set_skill(i, _load_skill(i))


func _load_skill(index: int) -> SkillData:
	if index < 0 or index >= SKILL_PATHS.size():
		return null
	var path := SKILL_PATHS[index]
	if not ResourceLoader.exists(path):
		return null
	return load(path) as SkillData


func _set_bar(bar: ProgressBar, current: int, max_hp: int) -> void:
	if bar == null:
		return
	var top := float(maxi(max_hp, 1))
	bar.min_value = 0.0
	bar.max_value = top
	bar.value = clampf(float(current), 0.0, top)


func _on_hero_hp_changed(current: int, max_hp: int) -> void:
	_set_bar(hero_bar, current, max_hp)


func _on_village_hp_changed(current: int, max_hp: int) -> void:
	_set_bar(village_bar, current, max_hp)


func _on_wave_started(index: int, total: int) -> void:
	if wave_label == null:
		return
	var count := maxi(total, 1)
	wave_label.text = "Đợt %d / %d" % [clampi(index + 1, 1, count), count]


func _on_skill_cooldown(slot: int, remaining: float, total: float) -> void:
	if slot < 0 or slot >= _slots.size():
		return
	_slots[slot].set_cooldown(remaining, total)


func _on_game_over(won: bool) -> void:
	if _end_screen != null:
		return
	var end := END_SCREEN_SCENE.instantiate() as EndScreen
	if end == null:
		return
	end.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(end)
	end.set_result(won)
	_end_screen = end
