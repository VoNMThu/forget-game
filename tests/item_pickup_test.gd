extends Node2D

const KEY_ITEM: ItemData = preload("res://data/items/test/test_key.tres")
const SEQUENCE: CutsceneData = preload("res://data/cutscenes/test/f_auto.tres")

@onready var _grants: ItemGrantController = $Grants
@onready var _inventory: InventoryComponent = $Inventory
@onready var _torch: ItemPickup = $Torch
@onready var _cutscene: CutsceneController = $CutsceneController
@onready var _dialogue: DialogueController = $DialogueController
@onready var _bag: InventoryController = $InventoryController

@onready var _key: ItemPickup = $Key
@onready var _document: ItemPickup = $Box/Document
@onready var _key_feedback: DialogueData = _key.feedback

var _interrupt_next := false
var _card := ItemData.new()


func _ready() -> void:
	_card.item_id = &"test_script_card"
	_card.display_name = "Thẻ thử nghiệm"
	_grants.item_granted.connect(_on_granted)
	_grants.feedback_failed.connect(_on_feedback_failed)
	_dialogue.dialogue_started.connect(_on_dialogue)
	_inventory.item_added.connect(_on_added)
	_report()


func _unhandled_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	match event.keycode:
		KEY_1:
			_torch.acquisition_enabled = not _torch.acquisition_enabled
			print("Torch enabled: ", _torch.acquisition_enabled)
		KEY_2:
			print("Scripted key: ", _grants.grant_item(KEY_ITEM.duplicate() as ItemData))
		KEY_3:
			print("Removed key: ", _inventory.remove_item(KEY_ITEM.item_id))
		KEY_4:
			print("Scripted card: ", _grants.grant_item(_card))
		KEY_5:
			_interrupt_next = not _interrupt_next
			print("Interrupt next pickup: ", _interrupt_next)
		KEY_6:
			_report()
		KEY_7:
			_key.feedback = DialogueData.new() if _key.feedback == _key_feedback else _key_feedback
			print("Valid key feedback: ", _key.feedback == _key_feedback)
		_:
			return
	get_viewport().set_input_as_handled()


func _on_added(item: ItemData) -> void:
	# Probe the synchronous preparation window before source and feedback callbacks.
	if item.item_id != _card.item_id:
		print("Reentrant grant (expect false): ", _grants.grant_item(_card))


func _on_granted(item: ItemData) -> void:
	print("Granted ", item.item_id, " owned=", _inventory.has_item(item.item_id))
	_report()
	if _interrupt_next and (item == _key.item or item == _document.item or item == _torch.item):
		_interrupt_next = false
		print("Open during preparation (expect false): ", _bag.open_inventory())
		print("Cutscene takeover: ", _cutscene.start_cutscene(SEQUENCE))


func _on_feedback_failed(item: ItemData, reason: String) -> void:
	print("Feedback failed for ", item.item_id, " / ", reason)
	_report()


func _on_dialogue(id: StringName) -> void:
	print("Dialogue started: ", id)
	_report()


func _report() -> void:
	print("Count=", _inventory.get_item_count(), " key owned=", _inventory.has_item(KEY_ITEM.item_id),
		" acquired: key=", _key.is_acquired(), " document=", _document.is_acquired(),
		" torch=", _torch.is_acquired())
