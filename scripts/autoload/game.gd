extends Node
## Game state machine. Autoloaded as "Game".

enum State { MENU, PLAYING, WON, LOST }

const START_SCENE := "res://scenes/main.tscn"
const LEVEL_SCENE := "res://scenes/level.tscn"

var state: State = State.MENU

func start() -> void:
	state = State.PLAYING
	get_tree().paused = false
	get_tree().change_scene_to_file(LEVEL_SCENE)

func win() -> void:
	if state == State.WON or state == State.LOST:
		return
	state = State.WON
	Events.game_over.emit(true)
	get_tree().paused = true

func lose() -> void:
	if state == State.WON or state == State.LOST:
		return
	state = State.LOST
	Events.game_over.emit(false)
	get_tree().paused = true

func to_menu() -> void:
	state = State.MENU
	get_tree().paused = false
	get_tree().change_scene_to_file(START_SCENE)
