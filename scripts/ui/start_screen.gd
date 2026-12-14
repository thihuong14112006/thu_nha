class_name StartScreen
extends Control
## Title screen. This is the project's main scene (res://scenes/main.tscn), so the
## game boots here and only leaves once the player presses BẮT ĐẦU.
##
## It owns no game logic beyond the menu itself: BẮT ĐẦU calls Game.start(), the
## sound toggle mutes the Master bus, and HƯỚNG DẪN toggles the guide panel.

## Guide body, filled at run time so the scene stays free of a huge escaped string.
const GUIDE_TEXT := """ĐIỀU KHIỂN
• WASD / phím mũi tên — di chuyển 8 hướng
• J hoặc chuột trái — chém cận chiến
• SPACE hoặc chuột phải — ném BĂNG CẦU (đánh xa)
• 1 · 2 · 3 · 4 — bốn chiêu nguyên tố
• ESC — tạm dừng

BỐN CHIÊU NGUYÊN TỐ
1. NỨT ĐẤT — rạch đất chạy tới trước, gây sát thương và choáng
2. LŨ QUÉT — nước dâng cuốn phăng quái rồi rút đi, làm chậm
3. THIÊN THẠCH — cầu lửa từ trời rơi xuống, nổ và thiêu đốt
4. BĂNG ĐÂM — băng trồi lên đâm xuyên, đóng băng 1 giây
   (mặt đất nứt vì băng sẽ còn mãi trên bản đồ)

QUÁI VẬT
Grunt (yếu, đông) · Runner (nhanh, máu thấp) · Brute (trâu, kháng đẩy lùi)

MỤC TIÊU
Bảo vệ ngôi làng qua 5 đợt quái vật.
Làng bị phá hoặc bạn gục ngã là thua."""

@onready var _start_button: Button = $StartButton
@onready var _mute_button: CheckButton = $MuteButton
@onready var _guide_button: Button = $GuideButton
@onready var _guide_panel: Panel = $GuidePanel
@onready var _guide_text: Label = $GuidePanel/GuideText
@onready var _guide_close: Button = $GuidePanel/GuideClose


func _ready() -> void:
	# Coming back to the menu from a paused game must never leave it frozen.
	var tree := get_tree()
	if tree != null:
		tree.paused = false

	if _guide_text != null:
		_guide_text.text = GUIDE_TEXT
	if _guide_panel != null:
		_guide_panel.visible = false

	_connect(_start_button, _on_start_pressed)
	_connect(_guide_button, _on_guide_pressed)
	_connect(_guide_close, _on_guide_pressed)
	if _mute_button != null:
		_mute_button.button_pressed = AudioServer.is_bus_mute(0)
		if not _mute_button.toggled.is_connected(_on_mute_toggled):
			_mute_button.toggled.connect(_on_mute_toggled)

	if _start_button != null:
		_start_button.grab_focus()
	else:
		push_warning("StartScreen: the StartButton node is missing.")


func _connect(button: Button, handler: Callable) -> void:
	if button != null and not button.pressed.is_connected(handler):
		button.pressed.connect(handler)


func _on_start_pressed() -> void:
	Audio.play(&"ui_click")
	Game.start()


func _on_guide_pressed() -> void:
	Audio.play(&"ui_click")
	if _guide_panel != null:
		_guide_panel.visible = not _guide_panel.visible


func _on_mute_toggled(muted: bool) -> void:
	AudioServer.set_bus_mute(0, muted)
	if not muted:
		Audio.play(&"ui_click")
