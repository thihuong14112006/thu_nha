class_name EnemyData
extends Resource
## Per-monster-type configuration. One .tres per monster.

@export var id: StringName = &"grunt"
@export var display_name := "Monster"
@export var frames: SpriteFrames
@export var max_hp := 30
@export var speed := 50.0
@export var damage := 5
@export var attack_range := 22.0
@export var attack_cooldown := 1.0
@export var aggro_range := 90.0
@export var scale := 1.0
@export var tint: Color = Color.WHITE
@export var knockback_resist := 0.0
