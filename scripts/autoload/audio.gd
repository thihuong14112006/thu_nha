extends Node
## Tiny SFX player pool. Autoloaded as "Audio".
## Any stream may be missing: play() simply does nothing for an unknown name, so
## the game stays runnable before audio assets exist.

const POOL_SIZE := 8

var _players: Array[AudioStreamPlayer] = []
var _next := 0
var _streams: Dictionary = {}

func _ready() -> void:
	for i in POOL_SIZE:
		var p := AudioStreamPlayer.new()
		p.bus = "Master"
		add_child(p)
		_players.append(p)
	_scan_streams()

## Register every .ogg/.wav/.mp3 found under res://assets/audio/ by file name.
func _scan_streams() -> void:
	var dir := DirAccess.open("res://assets/audio")
	if dir == null:
		return
	for file in dir.get_files():
		if file.ends_with(".import"):
			file = file.trim_suffix(".import")
		if file.get_extension() in ["ogg", "wav", "mp3"]:
			var key := file.get_basename()
			var res := load("res://assets/audio/" + file)
			if res is AudioStream:
				_streams[key] = res

func has_sound(name: StringName) -> bool:
	return _streams.has(String(name))

func play(name: StringName, volume_db := 0.0, pitch_jitter := 0.08) -> void:
	var key := String(name)
	if not _streams.has(key):
		return
	var p := _players[_next]
	_next = (_next + 1) % POOL_SIZE
	p.stream = _streams[key] as AudioStream
	p.volume_db = volume_db
	p.pitch_scale = 1.0 + randf_range(-pitch_jitter, pitch_jitter)
	p.play()
