class_name HealthComponent
extends Node
## Reusable HP holder. Attach as a child of any actor.
##
## `hp` is lazily initialised to `max_hp`, so it is already correct even before
## `_ready()` runs (a hit landing on the same frame the node is added still works).

signal changed(current: int, max_hp: int)
signal died

@export var max_hp := 100

var _hp := -1

var hp: int:
	get:
		return max_hp if _hp < 0 else _hp
	set(value):
		_hp = clampi(value, 0, max_hp)

func _ready() -> void:
	if _hp < 0:
		_hp = max_hp
	changed.emit(hp, max_hp)

func damage(amount: int) -> void:
	if hp <= 0:
		return
	hp = hp - amount
	changed.emit(hp, max_hp)
	if hp == 0:
		died.emit()

func heal(amount: int) -> void:
	hp = hp + amount
	changed.emit(hp, max_hp)

func is_alive() -> bool:
	return hp > 0
