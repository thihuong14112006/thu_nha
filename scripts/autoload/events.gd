extends Node
## Global signal bus. Autoloaded as "Events".
## Nothing here holds state or scene references; it only relays signals so that
## actors, skills and UI never need hard references to each other.

signal hero_hp_changed(current: int, max_hp: int)
signal village_hp_changed(current: int, max_hp: int)
signal wave_started(index: int, total: int)
signal wave_cleared(index: int)
signal enemy_died(enemy: Node)
signal skill_cooldown(slot: int, remaining: float, total: float)
signal game_over(won: bool)
signal camera_shake(strength: float, duration: float)
