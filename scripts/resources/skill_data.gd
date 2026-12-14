class_name SkillData
extends Resource
## Data-driven description of one hero skill. One .tres per skill.
##
## `element` tints hits and is the fallback source of the status effect.
## `kind` picks which effect scene SkillCaster spawns.
## `status` overrides the element's default status (e.g. ice spikes freeze
## instead of merely slowing).

enum Element { FIRE, ICE, LIGHTNING, EARTH, WATER }
enum Kind {
	PROJECTILE, ## flies, bursts on the first hit (ice bolt)
	RING_BLAST, ## instant radial burst centred on the caster
	CHAIN, ## instant damage to the nearest enemies
	GROUND_AOE, ## telegraphed ground burst in front of the caster
	EARTH_CRACK, ## a fissure rips forward along `dir` for `radius` px
	FLOOD, ## water swells out from the caster, then recedes
	METEOR, ## a fireball falls from the sky onto a marked circle
	ICE_SPIKE, ## ice erupts from the ground; leaves a permanent scar
}

@export var id: StringName = &"skill"
@export var display_name := "Skill"
@export var element: Element = Element.FIRE
@export var kind: Kind = Kind.PROJECTILE
@export var icon: Texture2D
@export var cooldown := 4.0
@export var damage := 20
@export var mana_cost := 0
@export var radius := 60.0
@export var speed := 320.0
@export var duration := 0.0
@export var status_strength := 0.0
## Explicit status override: &"burn", &"slow", &"stun", &"freeze" (or &"" to
## derive one from `element`). See status_args().
@export var status: StringName = &""
@export var knockback := 160.0
@export var chain_count := 3
@export var vfx: PackedScene
@export var sfx: StringName = &""
@export var color: Color = Color.WHITE


## [kind, strength, seconds] for apply_status(), or [] when the skill carries no
## status. Uses the explicit `status` when set, otherwise the element default.
func status_args() -> Array:
	if status_strength <= 0.0:
		return []
	var kind := status
	if kind == &"":
		match element:
			Element.FIRE:
				kind = &"burn"
			Element.ICE:
				kind = &"slow"
			Element.LIGHTNING, Element.EARTH:
				kind = &"stun"
			Element.WATER:
				kind = &"slow"
			_:
				kind = &""
	if kind == &"":
		return []
	# stun-like effects carry their length in `status_strength`.
	var seconds := duration if duration > 0.0 else status_strength
	if seconds <= 0.0:
		return []
	return [kind, status_strength, seconds]
