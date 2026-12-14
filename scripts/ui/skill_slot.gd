class_name SkillSlot
extends Control
## One HUD skill tile: a colour placeholder icon, a radial cooldown overlay, a flat
## cooldown shade and a key hint. Fully passive - the HUD drives it through
## set_skill() / set_cooldown().
##
## No image, texture or font files are referenced anywhere: the icon is a ColorRect and
## the radial sweep is produced by a procedural GradientTexture2D built in code, so the
## tile looks the same with zero art on disk.

## Fallback tile colours, in the skill-slot order used by the hero (slots 1..4).
const PLACEHOLDER_COLORS: Array[Color] = [
	Color(0.68, 0.46, 0.24, 1.0), # 1 - Earth
	Color(0.35, 0.62, 1.0, 1.0),  # 2 - Water
	Color(0.95, 0.38, 0.16, 1.0), # 3 - Fire
	Color(0.5, 0.82, 1.0, 1.0),   # 4 - Ice
]

## Alpha of the radial cooldown sweep / of the flat fallback shade.
const RADIAL_SHADE_ALPHA := 0.5
const FLAT_SHADE_ALPHA := 0.25

@onready var icon: ColorRect = $Icon
@onready var icon_image: TextureRect = $IconImage
@onready var cooldown: TextureProgressBar = $Cooldown
@onready var shade: ColorRect = $Shade
@onready var key_label: Label = $Key

var slot_index: int = 0
var skill_data: SkillData = null


func _ready() -> void:
	if cooldown != null:
		_build_radial_texture()
		cooldown.min_value = 0.0
		cooldown.max_value = 100.0
		# Radial sweep starting at 12 o'clock, draining clockwise.
		cooldown.fill_mode = TextureProgressBar.FILL_CLOCKWISE
		cooldown.radial_initial_angle = -90.0
		cooldown.radial_fill_degrees = 360.0
	set_cooldown(0.0, 0.0)


## Bind this tile to a skill (data may be null - an element placeholder is shown instead).
func set_skill(index: int, data: SkillData) -> void:
	slot_index = index
	skill_data = data
	if key_label != null:
		key_label.text = str(index + 1)
	if data != null:
		if icon != null:
			icon.color = data.color
		if icon_image != null:
			icon_image.texture = data.icon
			icon_image.visible = data.icon != null
		tooltip_text = data.display_name
	else:
		if icon != null and not PLACEHOLDER_COLORS.is_empty():
			icon.color = PLACEHOLDER_COLORS[index % PLACEHOLDER_COLORS.size()]
		if icon_image != null:
			icon_image.texture = null
			icon_image.visible = false
		tooltip_text = "Chiêu %d" % (index + 1)
	set_cooldown(0.0, 0.0)


## remaining / total seconds. remaining <= 0 (or a non-positive total) clears the overlay.
func set_cooldown(remaining: float, total: float) -> void:
	var ratio := 0.0
	if total > 0.0 and remaining > 0.0:
		ratio = clampf(remaining / total, 0.0, 1.0)
	if cooldown != null:
		cooldown.value = ratio * 100.0
		cooldown.visible = ratio > 0.0
	if shade != null:
		# Flat dim on top of the radial sweep; also the visible fallback if the
		# procedural texture could not be created.
		shade.visible = ratio > 0.0
		shade.color = Color(0.0, 0.0, 0.0, FLAT_SHADE_ALPHA * ratio)


## Uniform dark texture masked by FILL_CLOCKWISE - a zero-asset radial cooldown pie.
func _build_radial_texture() -> void:
	if cooldown.texture_progress != null:
		return
	var tint := Color(0.0, 0.0, 0.0, RADIAL_SHADE_ALPHA)
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray([tint, tint])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = 64
	texture.height = 64
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(0.5, 0.0)
	cooldown.texture_progress = texture
