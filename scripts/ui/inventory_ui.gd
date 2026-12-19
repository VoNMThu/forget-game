class_name InventoryUI
extends CanvasLayer

const SLOT = preload("res://scenes/ui/inventory_slot.tscn")
const VISIBLE_SLOTS := 7
const DISABLED_ALPHA := 0.45

@onready var _slots: HBoxContainer = %Slots
@onready var _counter: Label = %Counter
@onready var _name_label: Label = %ItemName
@onready var _navigate: Label = %Navigate
@onready var _inspect: Label = %Inspect
@onready var _use: Label = %Use

var _first := 0


func _ready() -> void:
	hide()
	$Panel.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	for i in VISIBLE_SLOTS:
		_slots.add_child(SLOT.instantiate())


func render(items: Array[ItemData], index: int) -> void:
	# Slide a fixed window and reuse its seven controls regardless of capacity.
	var count := items.size()
	var last_start := maxi(0, count - VISIBLE_SLOTS)
	_first = clampi(_first, maxi(0, index - VISIBLE_SLOTS + 1), mini(index, last_start))
	for i in VISIBLE_SLOTS:
		var position := _first + i
		var slot := _slots.get_child(i) as InventorySlot
		var item: ItemData = items[position] if position < count else null
		slot.render(item, position, item != null and position == index)

	var selected: ItemData = items[index] if count > 0 else null
	_counter.text = "%d / %d" % [index + 1 if count > 0 else 0, count]
	_name_label.text = selected.display_name if selected != null else "Túi đồ trống"
	_navigate.modulate.a = 1.0 if count > 1 else DISABLED_ALPHA
	_inspect.modulate.a = 1.0 if selected != null and selected.can_inspect else DISABLED_ALPHA
	_use.modulate.a = 1.0 if selected != null and selected.can_use else DISABLED_ALPHA
