extends Node2D

const CONVERSATION = preload("res://data/dialogue/test/test_conversation.tres")
const SEQUENCE = preload("res://data/cutscenes/test/f_auto.tres")
const KEY_ITEM = preload("res://data/items/test/test_key.tres")

@onready var _bag: InventoryController = $InventoryController
@onready var _ui: InventoryUI = $InventoryController/InventoryUI
@onready var _items: InventoryComponent = $Inventory
@onready var _grants: ItemGrantController = $Grants
@onready var _dialogue: DialogueController = $DialogueController
@onready var _director: CutsceneController = $CutsceneController
@onready var _torch: ItemPickup = $Torch
@onready var _document: ItemPickup = $Box/Document
@onready var _key: ItemPickup = $Key
@onready var _player := $Player
@onready var _detector := $Player/InteractionDetector

var _transition_test := 0
var _serial := 0
var _chain_dialogue := false
var _effects := 0
var _door_open := false
var _destroy_lamp := false
var _attempted: ItemData
var _effect_count_before := 0
var _checking := false
var _reenter := false


func _ready() -> void:
	var document := _document.item.duplicate() as ItemData
	for i in range(1, 13):
		document.inspect_text += "\n\nMục %02d — Kiểm tra dấu tiếng Việt và cách xuống dòng. Cuộn xuống để tiếp tục đọc tài liệu thử nghiệm." % i
	document.inspect_text += "\n\nHết tài liệu."
	_document.item = document
	$Talk.interacted.connect(func(_actor: Node2D): _talk())
	$Memory.interacted.connect(func(_actor: Node2D): _cutscene())
	$UseController.item_used.connect(_apply)
	_bag.use_requested.connect(_before_physics)
	_bag.use_unavailable.connect(_record_attempt)
	_bag.inventory_closed.connect(_on_closed)
	_ui.visibility_changed.connect(_during_transition)
	_items.inventory_changed.connect(_status)
	_grants.item_granted.connect(_granted)
	_grants.feedback_failed.connect(func(item: ItemData, reason: String): print(item.item_id, " ", reason))
	_dialogue.dialogue_started.connect(_dialogue_started)
	_dialogue.dialogue_finished.connect(_dialogue_finished)
	_director.cutscene_started.connect(_enter)
	_director.cutscene_finished.connect(func(_id: StringName): _status())
	_check(_items.is_empty() and _bag.get_selected_item() == null, "Empty start")
	_status()


func _check(ok: bool, message: String) -> void:
	if ok:
		print("[PASS] ", message)
	else:
		push_error("[FAIL] " + message)


func _status() -> void:
	if not is_inside_tree() or is_queued_for_deletion() or not is_instance_valid(_detector):
		return
	$Status.text = "Số món  %d     |     Hiệu ứng  %d     |     Di chuyển  %s     |     Tương tác  %s" % [
		_items.get_item_count(), _effects, _player.is_movement_enabled(), _detector.is_interaction_enabled()]
	print($Status.text)


func _granted(item: ItemData) -> void:
	_check(_items.get_item(item.item_id) == item, "Ownership before feedback")
	_check(not _grants.grant_item(_grant_probe_item()), "Recursive grant rejected")
	if item == _key.item or item == _document.item or item == _torch.item:
		if is_instance_valid(_bag):
			_check(not _bag.open_inventory(), "No inventory during pickup preparation")


func _grant_probe_item() -> ItemData:
	var probe := ItemData.new()
	probe.item_id = &"recursive_probe"
	return probe


func _apply(id: StringName, item: ItemData, result: ItemUseResult) -> void:
	_effects += 1
	_check(result.success and not _bag.is_inventory_open(), "Closed before effect")
	_check(_items.has_item(item.item_id) != result.consume_item, "Consumption matches result")
	match id:
		&"door":
			_check(not _door_open and result.consume_item, "Door opens once and consumes key")
			_door_open = true
			$Door/Block.hide()
			$Door/CollisionShape2D.set_deferred("disabled", true)
			if _key.is_acquired():
				_check(not $Key/Interactable.interaction_enabled, "Consumed key source stays retired")
		&"lamp", &"behind":
			_check(not result.consume_item, "Target keeps item")
			var light: Polygon2D = $Lamp/Block if id == &"lamp" else $Behind/Light
			light.modulate = Color("ce658a") if light.modulate == Color.WHITE else Color.WHITE
	if _reenter and id == &"lamp":
		_reenter = false
		# Make another request eligible inside the success callback.
		_check(_bag.open_inventory() and _bag.can_use_selected(item), "Reentry preconditions")
		_bag.use_requested.emit(item)
	print("Effect ", id, " / ", item.item_id)
	_status()


func _on_closed() -> void:
	if _director.is_cutscene_active() and is_instance_valid(_bag) and not _bag.is_queued_for_deletion():
		_check(not _bag.open_inventory(), "Reservation blocks reopen before cutscene presentation")
		_check(not _player.is_movement_enabled() and not _detector.is_interaction_enabled(), "Unbroken handoff")
	_status()


func _record_attempt(item: ItemData) -> void:
	_attempted = item
	_effect_count_before = _effects


func _before_physics(item: ItemData) -> void:
	_record_attempt(item)
	if _destroy_lamp:
		_destroy_lamp = false
		var target := get_node_or_null("Lamp/Target")
		if target != null:
			target.queue_free()


func _dialogue_started(id: StringName) -> void:
	print("Dialogue ", id)
	_check(not _player.is_movement_enabled() and not _detector.is_interaction_enabled(), "Dialogue locks")
	if is_instance_valid(_bag):
		_check(not _bag.open_inventory(), "Dialogue blocks inventory")


func _dialogue_finished(id: StringName, _choice: StringName) -> void:
	if id == &"use_failure" or id == &"use_rejected":
		_verify_return.call_deferred(_attempted, _effect_count_before, _chain_dialogue)
	if _chain_dialogue:
		_chain_dialogue = false
		_talk()
	_status.call_deferred()


func _verify_return(item: ItemData, count: int, chained: bool) -> void:
	if not is_inside_tree() or not is_instance_valid(_bag):
		return
	_check(item != null and _items.get_item(item.item_id) == item and _effects == count, "Failure preserves ownership and effects")
	if chained or _director.is_cutscene_active():
		_check(not _bag.is_inventory_open(), "No stale inventory return")
	else:
		_check(_bag.is_inventory_open() and _bag.get_selected_item() == item, "Failure restores selection")


func _enter(_id: StringName) -> void:
	if is_instance_valid(_bag):
		_check(not _bag.open_inventory(), "Entry blocks inventory")
	_check(not _player.is_movement_enabled() and not _detector.is_interaction_enabled(), "Cutscene locks")


func _talk() -> void:
	print("Dialogue request ", _dialogue.start_dialogue(CONVERSATION))


func _cutscene() -> void:
	_chain_dialogue = false
	print("Cutscene request ", _director.start_cutscene(SEQUENCE))


func _during_transition() -> void:
	var test := _transition_test
	_transition_test = 0
	if test == KEY_7:
		_talk()
	elif test == KEY_8:
		_cutscene()


func _race(key: int) -> void:
	if _dialogue.is_dialogue_active() or _director.is_cutscene_active():
		return
	# Run inside the synchronous show/hide callback, before the transition returns.
	_transition_test = key
	_bag.toggle_inventory()
	_transition_test = 0
	_check(not _ui.visible and not _bag.is_inventory_open(), "Higher priority won transition")


func _fill() -> void:
	for i in 10:
		_serial += 1
		var item := ItemData.new()
		item.item_id = StringName("sample_%d" % _serial)
		item.display_name = "Vật mẫu %02d" % _serial
		item.description = "Mẫu thử không có hình ảnh."
		_items.add_item(item)


func _probe() -> void:
	if not _items.is_empty() or _dialogue.is_dialogue_active() or _director.is_cutscene_active():
		print("Reset with R before P")
		return
	_bag.close_inventory()
	var movement: bool = _player.is_movement_enabled()
	var interaction: bool = _detector.is_interaction_enabled()
	_fill()
	var first := _items.get_items()[0]
	_check(_items.get_item_count() == 10 and not _items.add_item(first.duplicate() as ItemData), "Capacity and duplicate ID")
	_check(_bag.open_inventory(), "Open populated bag")
	_bag.select_previous()
	_check(_bag.get_selected_item() == _items.get_items()[9], "Wrap to last")
	_bag.close_inventory()
	_bag.open_inventory()
	_check(_bag.get_selected_item() == _items.get_items()[9], "Remember selected ID")
	_bag.select_next()
	_bag.inspect_requested.emit(first)
	_check(_bag.is_inspecting(), "Inspect first item without texture")
	_items.remove_item(first.item_id)
	_check(not _bag.is_inspecting() and _bag.get_selected_item() == _items.get_items()[0], "Remove inspected item")
	for item in _items.get_items():
		_items.remove_item(item.item_id)
	_bag.close_inventory()
	_check(_bag.get_selected_item() == null and _items.is_empty(), "Empty after removals")
	_check(movement == _player.is_movement_enabled() and interaction == _detector.is_interaction_enabled(), "Prior flags restored")


func _use_probe(stale: bool) -> void:
	var item := _bag.get_selected_item()
	if not _bag.can_use_selected(item) or _items.get_item_count() < 2:
		print("Select a usable item at the lamp with at least two items")
		return
	_checking = true
	_reenter = not stale
	var before := _effects
	_bag.use_requested.emit(item)
	if stale:
		_bag.select_next()
		_bag.select_previous()
	else:
		_bag.use_requested.emit(item)
	await get_tree().physics_frame
	await get_tree().physics_frame
	await get_tree().physics_frame
	_check(_effects == before + (0 if stale else 1) and not _reenter and _bag.is_inventory_open(), "Expected effects after queued and nested requests")
	_reenter = false
	_checking = false


func _unhandled_input(event: InputEvent) -> void:
	if _checking or not event is InputEventKey or not event.pressed or event.echo:
		return
	if not is_instance_valid(_bag) and event.keycode != KEY_R:
		return
	match event.keycode:
		KEY_F:
			if is_instance_valid(_bag) and _bag.is_inventory_open():
				_bag.queue_free()
				_verify_cleanup.call_deferred()
		KEY_R:
			get_tree().reload_current_scene.call_deferred()
		KEY_P:
			_probe()
		KEY_1:
			_torch.acquisition_enabled = not _torch.acquisition_enabled
			print("Torch enabled ", _torch.acquisition_enabled)
		KEY_2:
			_fill()
		KEY_3:
			var selected := _bag.get_selected_item()
			if selected != null:
				_items.remove_item(selected.item_id)
		KEY_4:
			print("Scripted key ", _grants.grant_item(KEY_ITEM.duplicate() as ItemData))
		KEY_5:
			_talk()
		KEY_6:
			_cutscene()
		KEY_7, KEY_8:
			_race(event.keycode)
		KEY_9, KEY_0:
			if _bag.is_inventory_open() or _director.is_cutscene_active() or _dialogue.is_dialogue_active():
				return
			if event.keycode == KEY_9:
				_player.set_movement_enabled(not _player.is_movement_enabled())
			else:
				_detector.set_interaction_enabled(not _detector.is_interaction_enabled())
			_status()
		KEY_H:
			_chain_dialogue = true
		KEY_X:
			_destroy_lamp = true
		KEY_V, KEY_B:
			_use_probe(event.keycode == KEY_V)
		_:
			return
	get_viewport().set_input_as_handled()


func _verify_cleanup() -> void:
	await get_tree().process_frame
	_check(not is_instance_valid(_bag) and _player.is_movement_enabled() and _detector.is_interaction_enabled(), "Bag removal restores initially enabled flags")
