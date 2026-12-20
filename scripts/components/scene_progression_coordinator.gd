class_name SceneProgressionCoordinator
extends Node

@export var controller: ProgressionController
@export var dialogue: DialogueController
@export var cutscene: CutsceneController
@export var debug_logging := false

var _token := 0
var _id: StringName
var _expected: StringName
var _choice: StringName
var _flag: StringName
var _destination: StringName
var _state: SceneProgressionState
var _listeners: Array[Callable] = []
var _blocked: Dictionary[StringName, bool] = {}


func _live(node: Node) -> bool:
	return is_instance_valid(node) and node.is_inside_tree() and not node.is_queued_for_deletion()


func _begin(id: StringName, flag: StringName, destination: StringName) -> int:
	_log("Request %s" % id)
	if _blocked.has(id) or _token != 0 or not _live(self) or not _live(controller):
		_log("Rejected %s" % id)
		return 0
	var token := controller.trigger_event(id)
	if token == 0 or not is_instance_valid(controller) or controller.get_active_event_id() != id:
		_log("Unavailable %s" % id)
		return 0
	_token = token
	_id = id
	_flag = flag
	_destination = destination
	_state = controller.get_progression_state()
	if not _live(self) or not _live(controller) or not _live(_state) or not _state.can_apply_effect(flag, destination):
		_fail("Invalid progression effect or dependency", token)
		return 0
	_watch(controller.tree_exiting, _lost.bind(token))
	_watch(_state.tree_exiting, _lost.bind(token))
	_watch(controller.event_completed, _external_end)
	_watch(controller.event_failed, _external_end)
	_log("Accepted %s #%d" % [id, token])
	return token


func request_dialogue(id: StringName, data: DialogueData, flag: StringName = &"", choice: StringName = &"",
		starter: Callable = Callable()) -> bool:
	var token := _begin(id, flag, &"")
	if not token:
		return false
	if not _live(dialogue) or data == null:
		return _fail("Missing dialogue", token)
	_expected = data.dialogue_id
	_choice = choice
	_watch(dialogue.tree_exiting, _lost.bind(token))
	_watch(dialogue.dialogue_finished, _dialogue_done.bind(token))
	_watch(dialogue.dialogue_interrupted, _interrupted.bind(token))
	_log("Starting dialogue %s" % _expected)
	if not starter.is_null() and not starter.is_valid():
		return _fail("Missing dialogue starter", token)
	var accepted: bool = dialogue.start_dialogue(data) if starter.is_null() else starter.call(dialogue, data)
	if not accepted:
		return _fail("Dialogue rejected", token)
	return true


func request_cutscene(id: StringName, data: CutsceneData, destination: StringName) -> bool:
	var token := _begin(id, &"", destination)
	if not token:
		return false
	if not _live(cutscene) or not _live(dialogue) or cutscene.dialogue != dialogue or data == null:
		return _fail("Missing or mismatched cutscene dependencies", token)
	_expected = data.cutscene_id
	_watch(cutscene.tree_exiting, _lost.bind(token))
	_watch(cutscene.cutscene_finished, _cutscene_done.bind(token))
	_watch(cutscene.cutscene_failed, _cutscene_failed.bind(token))
	_log("Starting cutscene %s" % _expected)
	if not cutscene.start_cutscene(data):
		return _fail("Cutscene rejected", token)
	return true


## Bind expected identities in the scene. Only the original commit path receives the receipt.
func reserve_pickup(source: ItemPickup, expected_source: ItemPickup, item_id: StringName,
		id: StringName, flag: StringName) -> Callable:
	if not _live(source) or source != expected_source or source.item == null or source.item.item_id != item_id:
		return Callable()
	return _receipt(id, flag, &"")


func reserve_use(target: ItemUseTarget, item: ItemData, target_id: StringName, item_id: StringName,
		id: StringName, flag: StringName, destination: StringName = &"") -> Callable:
	if not _live(target) or target.interaction_id != target_id or item == null or item.item_id != item_id:
		return Callable()
	return _receipt(id, flag, destination)


func _receipt(id: StringName, flag: StringName, destination: StringName) -> Callable:
	var token := _begin(id, flag, destination)
	if not token:
		return Callable()
	_log("Starting item commit %s" % id)
	return _item_done.bind(token)


func _item_done(success: bool, token: int) -> void:
	if success:
		_success(token)
	else:
		_fail("Item commit rejected", token)


func _matches(identity: StringName, token: int) -> bool:
	if token != 0 and token == _token and identity == _expected:
		return true
	_log("Ignored unrelated result %s #%d" % [identity, token])
	return false


func _dialogue_done(identity: StringName, choice: StringName, token: int) -> void:
	if _matches(identity, token):
		if _choice != &"" and choice != _choice:
			_fail("Required choice not selected", token)
		else:
			_success(token)


func _interrupted(identity: StringName, token: int) -> void:
	if _matches(identity, token):
		_fail("Dialogue interrupted", token)


func _cutscene_done(identity: StringName, token: int) -> void:
	if _matches(identity, token):
		_success(token)


func _cutscene_failed(identity: StringName, reason: String, token: int) -> void:
	if _matches(identity, token):
		_fail(reason, token)


func _lost(token: int) -> void:
	_fail("Dependency removed", token)


func _external_end(_event: StringName, token: int, _reason: String = "") -> void:
	if token == _token:
		_clear()


func _success(token: int) -> void:
	if token != _token or token == 0:
		_log("Ignored stale success #%d" % token)
		return
	var id := _id
	_clear()
	_log("Gameplay succeeded %s, flag=%s state=%s" % [id, _flag, _destination])
	if not _live(self) or not _live(_state) or not _live(controller) or not _state.apply_effect(_flag, true, _destination):
		_block(id)
		if _live(controller):
			controller.fail_event(token, "Gameplay committed but progression failed")
	elif not _live(controller) or not controller.complete_event(token):
		_block(id)


func _block(id: StringName) -> void:
	_blocked[id] = true
	push_error("[Coordinator] Gameplay already succeeded for %s. Progression inconsistent, retry blocked." % id)


func _fail(reason: String, token: int) -> bool:
	if token == _token and token != 0:
		_log("Failed %s: %s" % [_id, reason])
		_clear()
		if _live(controller):
			controller.fail_event(token, reason)
	else:
		_log("Ignored stale failure #%d" % token)
	return false


func _watch(notification: Signal, callback: Callable) -> void:
	notification.connect(callback)
	_listeners.append(_detach.bind(notification, callback))


func _detach(notification: Signal, callback: Callable) -> void:
	if not notification.is_null() and notification.is_connected(callback):
		notification.disconnect(callback)


func _clear() -> void:
	_token = 0
	for detach in _listeners:
		detach.call()
	_listeners.clear()


func _exit_tree() -> void:
	if _token:
		_fail("Coordinator removed", _token)


func _log(message: String) -> void:
	if debug_logging:
		print("[Coordinator] " + message)
