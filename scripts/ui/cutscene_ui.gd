class_name CutsceneUI
extends CanvasLayer

@export_range(1, 160) var bar_height := 80
@export var bar_color := Color("05070c")
@export_range(0.0, 3.0) var enter_duration := 0.3
@export_range(0.0, 3.0) var exit_duration := 0.3

@onready var fade: ColorRect = $Fade
@onready var _top: ColorRect = $Top
@onready var _bottom: ColorRect = $Bottom
@onready var _screen: ColorRect = $Screen
@onready var _caption: Label = $Screen/Caption

var waiting := false
var _previous_alpha := 0.0


func _ready() -> void:
	_top.color = bar_color
	_bottom.color = bar_color
	set_bars(0.0)
	hide_text()


func begin(opaque: bool) -> void:
	_previous_alpha = fade.color.a
	if opaque:
		fade.color.a = 1.0


func set_bars(progress: float) -> void:
	var height := bar_height * smoothstep(0.0, 1.0, progress)
	_top.offset_bottom = height
	_bottom.offset_top = -height


func show_text(value: String) -> void:
	_caption.text = value
	_screen.show()
	waiting = true


func _input(event: InputEvent) -> void:
	if waiting and event is InputEventKey and not event.is_echo() and event.is_action_pressed(&"dialogue_advance"):
		get_viewport().set_input_as_handled()
		hide_text()


func hide_text() -> void:
	waiting = false
	_screen.hide()
	_caption.text = ""


func restore() -> void:
	hide_text()
	set_bars(0.0)
	fade.color.a = _previous_alpha
