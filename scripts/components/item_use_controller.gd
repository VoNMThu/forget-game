class_name ItemUseController
extends Node

## Scene-specific effects run here, after ownership and modal state are final.
signal item_used(target_id: StringName, item: ItemData, result: ItemUseResult)
signal feedback_unavailable(item: ItemData)

@export var bag: InventoryController
@export var failure_feedback: DialogueData

var _pending: ItemData
var _executing := false
var _session := 0


func _ready() -> void:
	set_physics_process(false)
	if is_instance_valid(bag):
		bag.use_requested.connect(_request)
		bag.use_unavailable.connect(_request)
		bag.selection_changed.connect(_selection_changed)
		bag.inventory_closed.connect(_cancel)


func _exit_tree() -> void:
	_cancel()
	if is_instance_valid(bag):
		if bag.use_requested.is_connected(_request):
			bag.use_requested.disconnect(_request)
		if bag.use_unavailable.is_connected(_request):
			bag.use_unavailable.disconnect(_request)
		if bag.selection_changed.is_connected(_selection_changed):
			bag.selection_changed.disconnect(_selection_changed)
		if bag.inventory_closed.is_connected(_cancel):
			bag.inventory_closed.disconnect(_cancel)
	request_ready()


func _selection_changed(_item: ItemData) -> void:
	# Returning to the original slot must not revive a queued Space press.
	if _pending != null:
		_cancel()


func _cancel() -> void:
	_session += 1
	_pending = null
	set_physics_process(false)


func _request(item: ItemData) -> void:
	if _executing or _pending != null or not bag.can_attempt_selected(item):
		return
	_pending = item
	set_physics_process(true)


func _physics_process(_delta: float) -> void:
	var item := _pending
	_cancel()
	if not _ready_for_use(item):
		return
	_executing = true
	if item.can_use:
		_resolve(item)
	else:
		_fail(item, null)
	_executing = false


func _ready_for_use(item: ItemData) -> bool:
	if not is_inside_tree() or is_queued_for_deletion() or not is_instance_valid(bag):
		return false
	return not bag.is_queued_for_deletion() and bag.can_attempt_selected(item)


func _eligible(node: Node) -> bool:
	return node is ItemUseTarget and node.is_available()


func _resolve(item: ItemData) -> void:
	# Physics queries are safe here even when normal interaction is disabled.
	var detector := bag.dialogue.detector
	var target := detector.query_target(_eligible) as ItemUseTarget
	if target == null:
		_fail(item, null)
		return
	var result := target.evaluate(item)
	if not _ready_for_use(item):
		return
	if not is_instance_valid(target) or detector.query_target(_eligible) != target:
		_fail(item, null)
		return
	if result == null or not result.success:
		_fail(item, result.feedback if result != null else null)
		return

	var finish := Callable()
	if not target.meets_gate(true):
		_fail(item, null)
		return
	if not target.reserve_use.is_null():
		if not target.reserve_use.is_valid():
			_fail(item, null)
			return
		var requested_id := target.interaction_id
		var requested_session := _session
		finish = target.reserve_use.call(target, item)
		if not finish.is_valid():
			_fail(item, null)
			return
		# Event listeners may change selection, availability or modal ownership.
		if requested_session != _session or not _ready_for_use(item) or not is_instance_valid(target) \
				or target.interaction_id != requested_id or not target.meets_gate(true) \
				or detector.query_target(_eligible) != target:
			finish.call(false)
			_fail(item, null)
			return
		result = target.evaluate(item)
		if result == null or not result.success or not _ready_for_use(item):
			finish.call(false)
			_fail(item, null)
			return
	# No callbacks between the ownership check, target commit and dictionary erase.
	# Snapshot the ID before removal listeners can destroy the target.
	var session := _session
	var id := target.interaction_id
	var presenter := bag.dialogue
	var feedback := result.feedback
	if not target.commit_use():
		if finish.is_valid():
			finish.call(false)
		_fail(item, null)
		return
	if result.consume_item:
		bag.inventory.remove_item(item.item_id)
	if session == _session and is_instance_valid(bag):
		bag.close_inventory()
	item_used.emit(id, item, result)
	if finish.is_valid():
		finish.call(true)
	if feedback != null:
		if not is_instance_valid(presenter) or not presenter.start_dialogue(feedback):
			feedback_unavailable.emit(item)


func _fail(item: ItemData, feedback: DialogueData) -> void:
	if not _ready_for_use(item):
		return
	if feedback == null or not feedback.is_valid():
		feedback = failure_feedback
	if not bag.show_use_failure(feedback):
		feedback_unavailable.emit(item)
