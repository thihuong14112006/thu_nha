class_name SpriteUtil
extends RefCounted
## Shared sprite helpers used by every actor.
##
## Two jobs:
##  1. A guaranteed-to-work stand-in SpriteFrames so the game runs even when no
##     art pack is present (generated from solid colours, no external files).
##  2. A per-node white "hit flash" driven by res://shaders/hit_flash.gdshader.
##
## Both are cheap and asset-independent, so actors never hard-fail on missing art.

const FLASH_SHADER := "res://shaders/hit_flash.gdshader"
const ANIM_NAMES := ["idle", "walk", "attack", "hurt", "down"]

# ------------------------------------------------- logical animation mapping

## Map our logical animation names onto whatever a pack actually provides
## (Duelyst uses idle/breathing/run/attack/hit/death; Kenney uses single frames).
const LOGICAL_ALIASES := {
	"idle": ["idle", "breathing", "breath", "default"],
	"walk": ["walk", "run", "move"],
	"attack": ["attack", "swing"],
	"hurt": ["hurt", "hit", "damage"],
	"down": ["down", "death", "die", "dead"],
}

## Return the real animation name in `sf` for a logical name, or &"" if the pack
## has none (caller should then use SpriteUtil.placeholder_frames()).
static func resolve_anim(sf: SpriteFrames, wanted: StringName) -> StringName:
	if sf == null:
		return &""
	if sf.has_animation(wanted):
		return wanted
	for cand in LOGICAL_ALIASES.get(String(wanted), []):
		var c := StringName(cand)
		if sf.has_animation(c):
			return c
	return &""

## Play a logical animation on a sprite, resolving aliases. Returns true if it
## played something; false means the caller must supply placeholder frames.
static func play(sprite: AnimatedSprite2D, wanted: StringName, restart := false) -> bool:
	if sprite == null or sprite.sprite_frames == null:
		return false
	var real := resolve_anim(sprite.sprite_frames, wanted)
	if real == &"":
		return false
	if sprite.animation != real or restart:
		sprite.play(real)
	return true

# ------------------------------------------------------- art bounds (for UI)

static var _art_top_cache := {}

## Local Y of the visible top edge of a frame, relative to the sprite's centre
## (negative = above centre). Cached per SpriteFrames/animation/frame.
##
## Used to park a floating HP bar just above a monster's real artwork: packs wrap
## their art in cells of different sizes (Duelyst uses 80 px for one unit family
## and 150 px for another), so a fixed offset drifts badly.
static func art_top_local(sf: SpriteFrames, anim: StringName, frame := 0) -> float:
	if sf == null or not sf.has_animation(anim):
		return 0.0
	var key := int(sf.get_instance_id()) * 131 + frame
	if _art_top_cache.has(key):
		return _art_top_cache[key]
	var result := 0.0
	var tex := sf.get_frame_texture(anim, frame)
	var img: Image = null
	if tex is AtlasTexture:
		var at := tex as AtlasTexture
		if at.atlas != null:
			var full := at.atlas.get_image()
			if full != null:
				img = full.get_region(at.region)
	elif tex != null:
		img = tex.get_image()
	if img != null:
		var used := img.get_used_rect()
		if used.size.y > 0:
			result = float(used.position.y) - float(img.get_height()) * 0.5
	_art_top_cache[key] = result
	return result

# ---------------------------------------------------------------- hit flash

## Give a CanvasItem its OWN ShaderMaterial (shared materials would flash every
## node at once) and return it.
static func ensure_flash_material(item: CanvasItem) -> ShaderMaterial:
	var sh: Shader = load(FLASH_SHADER)
	if item.material is ShaderMaterial:
		var existing := item.material as ShaderMaterial
		if existing.shader == sh:
			return existing
	var mat := ShaderMaterial.new()
	mat.shader = sh
	item.material = mat
	return mat

## Briefly tint the item, then fade the tint back to 0.
static func flash(item: CanvasItem, color := Color.WHITE, time := 0.12) -> void:
	if item == null or not item.is_inside_tree():
		return
	var mat := ensure_flash_material(item)
	mat.set_shader_parameter("flash_color", color)
	mat.set_shader_parameter("flash_amount", 1.0)
	var tween := item.create_tween()
	tween.tween_method(
		func(v: float) -> void: mat.set_shader_parameter("flash_amount", v),
		1.0, 0.0, time
	)

# ------------------------------------------------------- placeholder frames

## Build a full SpriteFrames set (idle/walk/attack/hurt/down) from generated
## textures. `size` is the sprite size in pixels.
static func placeholder_frames(body: Color, size := 24) -> SpriteFrames:
	var sf := SpriteFrames.new()
	for name in ANIM_NAMES:
		if sf.has_animation(name):
			sf.remove_animation(name)
	sf.add_animation("idle")
	sf.add_animation("walk")
	sf.add_animation("attack")
	sf.add_animation("hurt")
	sf.add_animation("down")

	sf.set_animation_speed("idle", 5.0)
	sf.set_animation_speed("walk", 8.0)
	sf.set_animation_speed("attack", 12.0)
	sf.set_animation_speed("hurt", 8.0)
	sf.set_animation_speed("down", 6.0)

	sf.set_animation_loop("idle", true)
	sf.set_animation_loop("walk", true)
	sf.set_animation_loop("attack", false)
	sf.set_animation_loop("hurt", false)
	sf.set_animation_loop("down", false)

	# idle: gentle 2-frame breathing
	for i in 2:
		sf.add_frame("idle", _tex(_draw_body(size, body, 0, 0, false, i == 1), size))
	# walk: 4-frame bob
	for i in 4:
		sf.add_frame("walk", _tex(_draw_body(size, body, 0, (i % 2) * 2, false, false), size))
	# attack: body + a bright slash
	for i in 3:
		var img := _draw_body(size, body, 0, 0, true, false)
		_draw_slash(img, size, i)
		sf.add_frame("attack", _tex(img, size))
	# hurt: white-tinted body
	sf.add_frame("hurt", _tex(_draw_body(size, body.lightened(0.5), 0, 0, false, false), size))
	# down: flattened, grey
	sf.add_frame("down", _tex(_draw_body(size, body.darkened(0.4), size * 0.5, 0, false, false, true), size))
	return sf

# ------------------------------------------------------------- image helpers

static func _tex(img: Image, size: int) -> ImageTexture:
	return ImageTexture.create_from_image(img)

static func _blank(size: int) -> Image:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	return img

static func _rect(img: Image, x: int, y: int, w: int, h: int, col: Color) -> void:
	for yy in range(y, y + h):
		for xx in range(x, x + w):
			if xx >= 0 and yy >= 0 and xx < img.get_width() and yy < img.get_height():
				img.set_pixel(xx, yy, col)

static func _draw_body(
	size: int, body: Color, y_off: float, x_off: float, _attack: bool, breathe: bool, flat := false
) -> Image:
	var img := _blank(size)
	var ox := int(x_off)
	var oy := int(y_off)
	var w := size - 6
	var h := size - 6
	if flat:
		w = size - 2
		h = maxi(4, (size - 6) / 2)
		_rect(img, 1, size - h - 1, w, h, body)
		_rect(img, 1, size - h - 1, w, 2, body.darkened(0.3))
		return img
	var bx := 3 + ox
	var by := 3 + oy + (1 if breathe else 0)
	# body
	_rect(img, bx, by + 6, w, h - 6, body)
	# head
	_rect(img, bx + 2, by, w - 4, 6, body.lightened(0.25))
	# simple eyes
	_rect(img, bx + 3, by + 2, 2, 2, Color(0.1, 0.1, 0.12, 1.0))
	return img

static func _draw_slash(img: Image, size: int, frame: int) -> void:
	var col := Color(1, 1, 0.85, 0.95)
	var x := size - 4 + frame
	for y in range(6, size - 5):
		if x >= 0 and x < size:
			img.set_pixel(x, y, col)
