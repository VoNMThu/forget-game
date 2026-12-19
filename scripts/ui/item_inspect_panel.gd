class_name ItemInspectPanel
extends PanelContainer

@export var scroll_step := 72
@onready var _image: TextureRect = $Row/Image
@onready var _title: Label = $Row/Content/Title
@onready var _scroll: ScrollContainer = $Row/Content/Scroll
@onready var _body: Label = $Row/Content/Scroll/Body

var item: ItemData


func _ready() -> void:
	mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	hide()


func present(definition: ItemData) -> void:
	item = definition
	_title.text = item.display_name
	_image.texture = item.inspect_texture if item.inspect_texture != null else item.icon
	_image.get_node("Placeholder").visible = _image.texture == null
	_body.text = item.description if item.inspect_text.strip_edges().is_empty() else item.inspect_text
	show()
	_scroll.scroll_vertical = 0


func scroll_text(direction: int) -> void:
	_scroll.scroll_vertical += direction * scroll_step


func dismiss() -> void:
	hide()
	item = null
	_image.texture = null
	_body.text = ""
	_title.text = ""
