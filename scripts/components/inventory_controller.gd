class_name InventoryController
extends Node

signal inventory_opened()
signal inventory_closed()
## Null when the last item is removed.
signal selection_changed(item: ItemData)
signal inspect_requested(item: ItemData)
signal use_requested(item: ItemData)
signal use_unavailable(item: ItemData)

const PlayerScript = preload("res://scenes/characters/player.gd")
const Detector = preload("res://scripts/components/interaction_detector.gd")

@export var inventory: InventoryComponent
@export var dialogue: DialogueController
@export var cutscene: CutsceneController

@onready var _ui: InventoryUI = $InventoryUI

var _open := false
var _suspended := false
var _tab_down := false
var _pending_tab := -1
var _transitioning := false
var _selected_id: StringName
var _index := 0
var _player: PlayerScript
var _detector: Detector
var _movement_before := false
var _interaction_before := false
var _watched: Array[Node] = []


func _ready() -> void:
	set_process(false)
	if not inspect_requested.is_connected(_inspect):
		inspect_requested.connect(_inspect)
	if is_instance_valid(inventory):
		inventory.inventory_changed.connect(_sync_selection)
		_sync_selection()


func _exit_tree() -> void:
	request_ready()
	_clear_tab()
	close_inventory()
	if is_instance_valid(inventory) and inventory.inventory_changed.is_connected(_sync_selection):
		inventory.inventory_changed.disconnect(_sync_selection)


func is_inventory_open() -> bool:
	return _open and not _suspended


func is_inspecting() -> bool:
	return is_inventory_open() and is_instance_valid(_ui) and _ui.is_inspecting()


func _inspect(item: ItemData) -> void:
	if is_inventory_open() and item != null and item.can_inspect and item == get_selected_item():
		_ui.show_inspection(item)


func can_use_selected(item: ItemData) -> bool:
	return item != null and item.can_use and can_attempt_selected(item)


func can_attempt_selected(item: ItemData) -> bool:
	if not is_inventory_open() or _transitioning or _pending_tab >= 0:
		return false
	for dependency in _watched:
		if not is_instance_valid(dependency) or not dependency.is_inside_tree() or dependency.is_queued_for_deletion():
			return false
	if cutscene.is_cutscene_active() or not dialogue.owns_inventory(close_inventory):
		return false
	return item != null and item == get_selected_item()


func show_use_failure(data: DialogueData) -> bool:
	if not is_inventory_open() or data == null or not data.is_valid():
		return false
	_pending_tab = -1
	set_process(false)
	_suspended = true
	_ui.hide()
	if not _open or not is_instance_valid(dialogue):
		close_inventory()
		return false
	if dialogue.start_inventory_feedback(data, close_inventory, _resume_after_feedback):
		return true
	_resume_after_feedback()
	return false


func _resume_after_feedback() -> void:
	if not _open or not _suspended:
		return
	if not is_instance_valid(dialogue) or not dialogue.owns_inventory(close_inventory):
		close_inventory()
		return
	if not is_instance_valid(_ui) or not is_instance_valid(cutscene) or cutscene.is_cutscene_active():
		close_inventory()
		return
	_suspended = false
	_ui.show()


func open_inventory() -> bool:
	if _open or _transitioning or not is_node_ready() or not is_inside_tree() or is_queued_for_deletion():
		return false
	if not is_instance_valid(dialogue) or not is_instance_valid(cutscene):
		return false
	if cutscene.dialogue != dialogue or dialogue.is_dialogue_active() or cutscene.is_cutscene_active():
		return false
	var dependencies: Array[Node] = [inventory, dialogue, cutscene, dialogue.player, dialogue.detector, _ui]
	for node in dependencies:
		if not is_instance_valid(node) or not node.is_inside_tree() or not node.is_node_ready() or node.is_queued_for_deletion():
			return false
	if not dialogue.reserve_inventory(close_inventory):
		return false
	_pending_tab = -1
	set_process(false)
	_transitioning = true
	_watched = dependencies
	for node in _watched:
		node.tree_exiting.connect(close_inventory)
	_player = dialogue.player
	_detector = dialogue.detector
	_movement_before = _player.is_movement_enabled()
	_interaction_before = _detector.is_interaction_enabled()
	_open = true
	_player.set_movement_enabled(false)
	_detector.set_interaction_enabled(false)
	if not _open:
		return false
	_sync_selection()
	if not _open:
		return false
	_ui.show()
	if not _open:
		return false
	_transitioning = false
	inventory_opened.emit()
	return true


func close_inventory() -> void:
	if not _open:
		return
	_pending_tab = -1
	set_process(false)
	var announced := not _transitioning
	_open = false
	_suspended = false
	_transitioning = true
	for node in _watched:
		if is_instance_valid(node) and node.tree_exiting.is_connected(close_inventory):
			node.tree_exiting.disconnect(close_inventory)
	_watched.clear()
	if is_instance_valid(_ui):
		_ui.close_inspection()
		_ui.hide()
	if is_instance_valid(_player):
		if Input.is_action_pressed(&"inventory_previous") or Input.is_action_pressed(&"inventory_next"):
			_player.ignore_held_horizontal_input()
	# A handoff clears this reservation before calling us. Only a normal
	# close still owns the right to restore the gameplay flags.
	if not is_instance_valid(dialogue) or dialogue.release_inventory(close_inventory):
		if is_instance_valid(_player):
			_player.set_movement_enabled(_movement_before)
		if is_instance_valid(_detector):
			_detector.set_interaction_enabled(_interaction_before)
	_transitioning = false
	if announced:
		inventory_closed.emit()


func toggle_inventory() -> void:
	if _open:
		close_inventory()
	else:
		open_inventory()


func get_selected_item() -> ItemData:
	return inventory.get_item(_selected_id) if is_instance_valid(inventory) else null


func select_next() -> void:
	_move_selection(1)


func select_previous() -> void:
	_move_selection(-1)


func _move_selection(delta: int) -> void:
	if not is_inventory_open() or not is_instance_valid(inventory) or inventory.get_item_count() < 2:
		return
	var items := inventory.get_items()
	_select(items, posmod(_index + delta, items.size()))


func _sync_selection() -> void:
	var items := inventory.get_items()
	var index := items.find(get_selected_item())
	if index < 0:
		# A removed item leaves its successor at the old index.
		index = _index if _index < items.size() else 0
	_select(items, index)


func _select(items: Array[ItemData], index: int) -> void:
	var previous := _selected_id
	_index = index
	var item: ItemData = null if items.is_empty() else items[index]
	_selected_id = item.item_id if item != null else &""
	if _open:
		_ui.render(items, index)
	if previous != _selected_id:
		selection_changed.emit(item)


func _clear_tab() -> void:
	_tab_down = false
	_pending_tab = -1
	set_process(false)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_clear_tab()


func _can_open_from_tab(frame: int) -> bool:
	if not is_instance_valid(cutscene) or cutscene.is_cutscene_active():
		return false
	return is_instance_valid(dialogue) and dialogue.accepts_inventory_tab(frame)


func _handle_tab(event: InputEventKey) -> void:
	if not event.pressed:
		_tab_down = false
		return
	if event.echo or _tab_down:
		return
	_tab_down = true
	var frame := Engine.get_process_frames()
	if is_inventory_open() or _can_open_from_tab(frame):
		# Let any higher-priority request in this frame reserve first.
		_pending_tab = frame
		set_process(true)


func _process(_delta: float) -> void:
	if _pending_tab == Engine.get_process_frames():
		return
	var frame := _pending_tab
	_pending_tab = -1
	set_process(false)
	if frame < 0:
		return
	if _open:
		close_inventory()
	elif _can_open_from_tab(frame):
		open_inventory()


func _input(event: InputEvent) -> void:
	if not event is InputEventKey:
		return
	if event.is_action(&"inventory_toggle"):
		get_viewport().set_input_as_handled()
		_handle_tab(event)
		return
	if not is_inventory_open():
		return
	var previous := event.is_action(&"inventory_previous")
	var following := event.is_action(&"inventory_next")
	var inspect := event.is_action(&"inventory_inspect")
	var use_item := event.is_action(&"inventory_use")
	if is_inspecting() and (event.is_action(&"move_up") or event.is_action(&"move_down")):
		get_viewport().set_input_as_handled()
		if event.pressed and not event.echo:
			_ui.scroll_inspection(-1 if event.is_action(&"move_up") else 1)
		return
	if not (previous or following or inspect or use_item):
		return
	# The detector must see E release to clear its own held-key guard.
	if inspect and not event.is_pressed():
		return
	get_viewport().set_input_as_handled()
	if event.is_echo() or not event.is_pressed():
		return
	if is_inspecting() and inspect:
		_ui.close_inspection()
		return
	if previous:
		select_previous()
	elif following:
		select_next()
	else:
		var item := get_selected_item()
		if item == null:
			return
		if inspect and item.can_inspect:
			inspect_requested.emit(item)
		elif use_item:
			if item.can_use:
				use_requested.emit(item)
			else:
				use_unavailable.emit(item)
