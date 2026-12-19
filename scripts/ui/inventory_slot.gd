class_name InventorySlot
extends PanelContainer

@export var accent := Color("ce658a")
@onready var _icon: TextureRect = $Center/Icon
@onready var _placeholder: Polygon2D = $Center/Icon/Placeholder
@onready var _number: Label = $Center/Icon/Number

var _normal: StyleBoxFlat
var _selected: StyleBoxFlat


func _ready() -> void:
	_normal = get_theme_stylebox("panel") as StyleBoxFlat
	_selected = _normal.duplicate() as StyleBoxFlat
	_selected.border_color = accent
	_selected.set_border_width_all(4)


func render(item: ItemData, index: int, selected: bool) -> void:
	add_theme_stylebox_override("panel", _selected if selected else _normal)
	_icon.texture = item.icon if item != null else null
	_placeholder.visible = item != null and item.icon == null
	_number.text = "%02d" % (index + 1) if _placeholder.visible else ""
