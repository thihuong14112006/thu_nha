class_name EndScreen
extends Control
## Victory / defeat overlay. The HUD instances this on Events.game_over and adds it as
## its own child, so it draws above the level at CanvasLayer 10.
##
## Game.win()/lose() pause the tree, therefore every node here is PROCESS_MODE_ALWAYS
## (see end_screen.tscn and _ready below) or the buttons would be dead.

const COLOR_WIN := Color(1.0, 0.9, 0.45, 1.0)
const COLOR_LOSE := Color(0.95, 0.45, 0.45, 1.0)

@onready var _result_label: Label = $ResultLabel
@onready var _hint_label: Label = $HintLabel
@onready var _restart_button: Button = $RestartButton
@onready var _quit_button: Button = $QuitButton

var _won: bool = false
var _has_result: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if _restart_button != null and not _restart_button.pressed.is_connected(_on_restart_pressed):
		_restart_button.pressed.connect(_on_restart_pressed)
	if _quit_button != null and not _quit_button.pressed.is_connected(_on_quit_pressed):
		_quit_button.pressed.connect(_on_quit_pressed)
	# set_result() may legitimately be called before this node enters the tree.
	if _has_result:
		_apply_result()
	if _restart_button != null:
		_restart_button.grab_focus()


func set_result(won: bool) -> void:
	_won = won
	_has_result = true
	_apply_result()


func _apply_result() -> void:
	if _result_label != null:
		_result_label.text = "CHIẾN THẮNG" if _won else "THẤT BẠI"
		_result_label.add_theme_color_override("font_color", COLOR_WIN if _won else COLOR_LOSE)
	if _hint_label != null:
		_hint_label.text = "Ngôi làng đã được bảo vệ!" if _won else "Ngôi làng đã thất thủ."


func _on_restart_pressed() -> void:
	Game.to_menu()


func _on_quit_pressed() -> void:
	get_tree().quit()
