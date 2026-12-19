extends Node2D

const KEY_ITEM = preload("res://data/items/test/test_key.tres")
const DOCUMENT = preload("res://data/items/test/test_document.tres")
const REUSABLE = preload("res://data/items/test/test_reusable_item.tres")
const CONVERSATION = preload("res://data/dialogue/test/test_conversation.tres")
const SEQUENCE = preload("res://data/cutscenes/test/f_auto.tres")

@onready var _controller: InventoryController = $InventoryController
@onready var _inventory: InventoryComponent = $Inventory
@onready var _dialogue: DialogueController = $DialogueController
@onready var _cutscene: CutsceneController = $CutsceneController

var _serial := 0


func _ready() -> void:
	$Station/Interactable.interacted.connect(_talk)
	_controller.inspect_requested.connect(func(item: ItemData): print("inspect_requested ", item.item_id))
	_controller.use_requested.connect(func(item: ItemData): print("use_requested ", item.item_id))
	_controller.inventory_opened.connect(func(): _report("inventory_opened"))
	_controller.inventory_closed.connect(_on_closed)
	_cutscene.cutscene_finished.connect(func(_id: StringName): _report("cutscene_finished"))
	_dialogue.dialogue_finished.connect(func(_id: StringName, _choice: StringName): _report("dialogue_finished"))
	_controller.selection_changed.connect(_selected)


func _talk(_actor: Node2D) -> void:
	print("Dialogue started: ", _dialogue.start_dialogue(CONVERSATION))


func _input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	match event.keycode:
		KEY_1:
			_clear()
			_inventory.add_item(KEY_ITEM)
			_inventory.add_item(DOCUMENT)
			_inventory.add_item(REUSABLE)
			for i in 7:
				_add_sample()
		KEY_2:
			_add_sample()
		KEY_3:
			var item := _controller.get_selected_item()
			if item != null:
				_inventory.remove_item(item.item_id)
		KEY_4:
			_clear()
		KEY_0:
			if not _inventory.is_empty():
				_inventory.remove_item(_inventory.get_items()[0].item_id)
		KEY_5:
			_talk($Player)
		KEY_6:
			print("Cutscene started: ", _cutscene.start_cutscene(SEQUENCE))
		KEY_7, KEY_8:
			if _controller.is_inventory_open() or _dialogue.is_dialogue_active() or _cutscene.is_cutscene_active():
				return
			if event.keycode == KEY_7:
				$Player.set_movement_enabled(not $Player.is_movement_enabled())
			else:
				var detector := $Player/InteractionDetector
				detector.set_interaction_enabled(not detector.is_interaction_enabled())
			_report("Prior flags")
		KEY_T, KEY_Y:
			_same_frame.call_deferred(event.keycode == KEY_T)
		KEY_9:
			print("Open accepted: ", _controller.open_inventory())
		_:
			return
	get_viewport().set_input_as_handled()


func _clear() -> void:
	for item in _inventory.get_items():
		_inventory.remove_item(item.item_id)


func _add_sample() -> void:
	_serial += 1
	var item := ItemData.new()
	item.item_id = StringName("sample_%d" % _serial)
	item.display_name = "Vật mẫu %02d" % _serial
	item.can_inspect = _serial % 2 == 0
	item.can_use = _serial % 3 == 0
	_inventory.add_item(item)


func _selected(item: ItemData) -> void:
	print("selection_changed ", item.item_id if item != null else &"none")


func _report(label: String) -> void:
	print(label, " movement=", $Player.is_movement_enabled(),
		" interaction=", $Player/InteractionDetector.is_interaction_enabled())


func _on_closed() -> void:
	_report("inventory_closed")
	if _cutscene.is_cutscene_active() or _dialogue.is_dialogue_active():
		print("Reopen during handoff (expect false): ", _controller.open_inventory())


func _same_frame(tab_first: bool) -> void:
	if not is_inside_tree():
		return
	if tab_first:
		_tap_tab()
	print("Same-frame cutscene accepted: ", _cutscene.start_cutscene(SEQUENCE))
	if not tab_first:
		_tap_tab()


func _tap_tab() -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = KEY_TAB
		event.keycode = KEY_TAB
		event.pressed = pressed
		get_viewport().push_input(event)
