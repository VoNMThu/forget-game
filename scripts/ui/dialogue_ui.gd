class_name DialogueUI
extends CanvasLayer

var _cinematic_inset := 0.0

@export var accent := Color("ce658a")

@onready var _portrait: TextureRect = %Portrait
@onready var _placeholder: ColorRect = %Placeholder
@onready var _speaker: Label = %Speaker
@onready var _body: Label = %Body
@onready var _hint: Label = %Hint
@onready var _scroll: ScrollContainer = %Scroll
@onready var _items: VBoxContainer = %Items


func _ready() -> void:
	$Stack.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	reset()


func display_line(line: DialogueLine) -> int:
	var named := not line.speaker_name.strip_edges().is_empty()
	_speaker.visible = named
	_speaker.text = line.speaker_name
	_portrait.visible = named
	_portrait.texture = line.portrait
	_placeholder.visible = line.portrait == null
	_body.text = line.text
	reveal(0, false)
	show()
	return _body.get_total_character_count()


func reveal(count: int, complete: bool) -> void:
	_body.visible_characters = count
	# Keep the hint's layout space reserved while typing.
	_hint.modulate.a = 1.0 if complete else 0.0


func display_choices(choices: Array[DialogueChoice]) -> void:
	_hint.modulate.a = 1.0
	for choice in choices:
		var row := HBoxContainer.new()
		var marker := Label.new()
		marker.text = ">"
		marker.add_theme_color_override("font_color", accent)
		row.add_child(marker)
		var item := Label.new()
		item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		item.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		item.text = choice.text
		row.add_child(item)
		_items.add_child(row)
	_scroll.show()
	select(0)


func select(index: int) -> void:
	for i in _items.get_child_count():
		var row := _items.get_child(i) as HBoxContainer
		var marker := row.get_child(0) as Label
		var item := row.get_child(1) as Label
		marker.modulate.a = 1.0 if i == index else 0.0
		if i == index:
			item.add_theme_color_override("font_color", accent)
			_scroll.ensure_control_visible(row)
		else:
			item.remove_theme_color_override("font_color")


func reset() -> void:
	hide()
	_scroll.hide()
	_scroll.scroll_vertical = 0
	for item in _items.get_children():
		_items.remove_child(item)
		item.queue_free()
	_body.text = ""
	_speaker.text = ""
	_portrait.texture = null
	reveal(0, false)


func set_cinematic_inset(pixels: float) -> void:
	$Stack.position.y += _cinematic_inset - pixels
	_cinematic_inset = pixels
