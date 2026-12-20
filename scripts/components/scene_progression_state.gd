class_name SceneProgressionState
extends Node
## Holds a private copy of the authored graph and one scene's runtime values.

signal state_changed(previous_state: StringName, current_state: StringName)
signal flag_changed(flag_id: StringName, previous_value: bool, current_value: bool)

@export var debug_logging: bool = false

var _initialized: bool = false
var _notifying: bool = false
var _scene_id: StringName
var _current_state: StringName
var _transitions: Dictionary[StringName, Dictionary] = {}
var _flags: Dictionary[StringName, bool] = {}


func initialize(data: SceneProgressionData) -> bool:
	if _initialized:
		return _reject("initialize", "This instance is already initialized.", true)
	if data == null:
		return _reject("initialize", "SceneProgressionData is missing.", true)
	var validation_error := data.get_validation_error()
	if not validation_error.is_empty():
		return _reject("initialize", validation_error, true)

	for state_id in data.state_ids:
		_transitions[state_id] = {}
	for transition in data.transitions:
		var destinations: Dictionary = _transitions[transition.from_state]
		destinations[transition.to_state] = true
	for flag in data.flags:
		_flags[flag.flag_id] = flag.default_value
	_scene_id = data.scene_id
	_current_state = data.initial_state_id
	_initialized = true
	_log("Initialized at state '%s' with %d flags." % [_current_state, _flags.size()])
	return true


func is_initialized() -> bool:
	return _initialized


func get_current_state() -> StringName:
	return _current_state if _require_initialized("get_current_state") else &""


func has_state(state_id: StringName) -> bool:
	return _require_initialized("has_state") and _transitions.has(state_id)


func is_state(state_id: StringName) -> bool:
	return _require_initialized("is_state") and _current_state == state_id


func can_transition_to(state_id: StringName) -> bool:
	return _require_initialized("can_transition_to") and _allows_transition(state_id)


func transition_to(state_id: StringName) -> bool:
	if not _require_initialized("transition_to"):
		return false
	if not _transitions.has(state_id):
		return _reject("transition_to", "Unknown state '%s'." % state_id, true)
	if _notifying:
		return _reject("transition_to", "Changes during a change signal are rejected.", true)
	if _current_state == state_id:
		return _reject("transition_to", "State '%s' is already active." % state_id)
	if not _allows_transition(state_id):
		return _reject("transition_to", "Transition '%s' -> '%s' is not allowed." % [_current_state, state_id])

	var previous_state := _current_state
	_current_state = state_id
	_log("State '%s' -> '%s'." % [previous_state, state_id])
	_notifying = true
	state_changed.emit(previous_state, state_id)
	_notifying = false
	return true


func has_flag(flag_id: StringName) -> bool:
	return _require_initialized("has_flag") and _flags.has(flag_id)


## Check has_flag() before using this value in a logical condition.
func get_flag(flag_id: StringName) -> bool:
	if not _require_initialized("get_flag"):
		return false
	if not _flags.has(flag_id):
		return _reject("get_flag", "Undeclared flag '%s'." % flag_id, true)
	return _flags[flag_id]


func set_flag(flag_id: StringName, value: bool) -> bool:
	if not _require_initialized("set_flag"):
		return false
	if not _flags.has(flag_id):
		return _reject("set_flag", "Undeclared flag '%s'." % flag_id, true)
	var previous_value: bool = _flags[flag_id]
	if previous_value == value:
		return true
	if _notifying:
		return _reject("set_flag", "Changes during a change signal are rejected.", true)

	_flags[flag_id] = value
	_log("Flag '%s' %s -> %s." % [flag_id, previous_value, value])
	_notifying = true
	flag_changed.emit(flag_id, previous_value, value)
	_notifying = false
	return true


func get_flags() -> Dictionary[StringName, bool]:
	if not _require_initialized("get_flags"):
		return {}
	return _flags.duplicate()


func _allows_transition(state_id: StringName) -> bool:
	var destinations: Dictionary = _transitions[_current_state]
	return destinations.has(state_id)


func _require_initialized(operation: String) -> bool:
	return _initialized or _reject(operation, "This instance is not initialized.", true)


func _reject(operation: String, reason: String, report_error: bool = false) -> bool:
	var message := "%s rejected. %s" % [operation, reason]
	if report_error:
		push_error(_format_message(message))
	else:
		_log(message)
	return false


func _log(message: String) -> void:
	if debug_logging:
		print(_format_message(message))


func _format_message(message: String) -> String:
	var label := String(_scene_id) if _initialized else "uninitialized"
	return "[SceneProgression:%s] %s" % [label, message]


## One optional flag and one optional edge. Both values are visible to every listener.
func can_apply_effect(flag: StringName, destination: StringName) -> bool:
	return _initialized and not _notifying and (flag == &"" or has_flag(flag)) \
		and (destination == &"" or can_transition_to(destination))


func apply_effect(flag: StringName, value: bool, destination: StringName) -> bool:
	if not can_apply_effect(flag, destination):
		return false
	var previous := _current_state
	var changed := flag != &"" and _flags[flag] != value
	if changed:
		_flags[flag] = value
	if destination != &"":
		_current_state = destination
	_notifying = true
	if changed:
		flag_changed.emit(flag, not value, value)
	if destination != &"":
		state_changed.emit(previous, destination)
	_notifying = false
	return true
