extends Node2D

const DOCUMENT = preload("res://data/items/test/test_document.tres")
const KEY_ITEM = preload("res://data/items/test/test_key.tres")
const TOOL = preload("res://data/items/test/test_reusable_item.tres")
const SEQUENCE = preload("res://data/cutscenes/test/f_auto.tres")
const CONVERSATION = preload("res://data/dialogue/test/test_conversation.tres")

@onready var _bag: InventoryController = $InventoryController
@onready var _inventory: InventoryComponent = $Inventory
@onready var _dialogue: DialogueController = $DialogueController
@onready var _cutscene: CutsceneController = $CutsceneController

var _follow_up := false


func _ready() -> void:
	var document := DOCUMENT.duplicate() as ItemData
	document.inspect_text = "BẢN KIỂM TRA HIỂN THỊ\n\n"
	for i in range(1, 13):
		document.inspect_text += "Mục %02d — Dòng chữ tiếng Việt có dấu. Hãy đọc chậm và kiểm tra vị trí xuống dòng ở mép phải của khung.\n\n" % i
	document.inspect_text += "Hết tài liệu."
	var key := KEY_ITEM.duplicate() as ItemData
	key.inspect_text = ""
	_inventory.add_item(document)
	_inventory.add_item(key)
	_inventory.add_item(TOOL)
	$UseController.item_used.connect(_apply_effect)
	$UseController.feedback_unavailable.connect(func(item: ItemData): print("Feedback unavailable ", item.item_id))
	_dialogue.dialogue_finished.connect(_on_finished)


func _apply_effect(id: StringName, item: ItemData, result: ItemUseResult) -> void:
	match id:
		&"door":
			$Door/Block.hide()
			$Door/CollisionShape2D.set_deferred("disabled", true)
		&"lamp":
			$Lamp/Block.modulate = Color("ce658a") if $Lamp/Block.modulate == Color.WHITE else Color.WHITE
		&"behind":
			$Behind/Light.modulate = Color("ce658a") if $Behind/Light.modulate == Color.WHITE else Color.WHITE
	print("Used ", item.item_id, " at ", id, " consumed=", result.consume_item,
		" owned=", _inventory.has_item(item.item_id), " open=", _bag.is_inventory_open())


func _on_finished(_id: StringName, _choice: StringName) -> void:
	if _follow_up:
		_follow_up = false
		_dialogue.start_dialogue(CONVERSATION)


func _unhandled_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	match event.keycode:
		KEY_1:
			_follow_up = false
			print("Cutscene started: ", _cutscene.start_cutscene(SEQUENCE))
		KEY_2:
			var item := _bag.get_selected_item()
			if item != null:
				_inventory.remove_item(item.item_id)
		KEY_3:
			_follow_up = not _follow_up
			print("Chain unrelated dialogue: ", _follow_up)
		_:
			return
	get_viewport().set_input_as_handled()
