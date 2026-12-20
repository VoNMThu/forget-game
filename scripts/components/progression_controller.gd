class_name ProgressionController
extends Node

signal event_started(event_id: StringName, execution_token: int)
signal event_completed(event_id: StringName, execution_token: int)
signal event_failed(event_id: StringName, execution_token: int, reason: String)

enum Status { INVALID, IDLE, RUNNING, COMPLETED, FAILED }
enum Notification { NONE, START, FINISH }

const MAX_TOKEN := 9223372036854775807

class EventRecord:
	var condition: ConditionData
	var repeatable: bool
	var status := Status.IDLE
	var count := 0
	var failure := ""

	func _init(definition: ProgressionEventData) -> void:
		condition = definition.condition
		repeatable = definition.repeatable


@export var progression: SceneProgressionState
@export var events: Array[ProgressionEventData] = []
@export var debug_logging := false

var _records: Dictionary[StringName, EventRecord] = {}
var _evaluator := ConditionEvaluator.new()
var _source: SceneProgressionState
var _initialized := false
var _disposed := false
var _active_id: StringName
var _token := 0
var _last_token := 0
var _notification := Notification.NONE
var _pending := Status.IDLE
var _pending_reason := ""


func initialize() -> bool:
	if _initialized or _disposed or is_queued_for_deletion():
		return _configuration_error("Already initialized or shutting down")
	if not is_instance_valid(progression) or progression.is_queued_for_deletion() or not progression.is_initialized():
		return _configuration_error("Missing or uninitialized SceneProgressionState")

	var validated: Dictionary[StringName, EventRecord] = {}
	for index in events.size():
		var definition := events[index]
		if definition == null:
			return _configuration_error("events[%d] is missing" % index)
		var id := definition.event_id
		if String(id).strip_edges().is_empty():
			return _configuration_error("events[%d] has a blank ID" % index)
		if validated.has(id):
			return _configuration_error("Duplicate event '%s'" % id)
		var result := _evaluator.validate(definition.condition, progression)
		if result.status != ConditionResult.Status.VALID:
			return _configuration_error("Event '%s': %s" % [id, result.reason])
		validated[id] = EventRecord.new(definition)

	_source = progression
	_records = validated
	_initialized = true
	_log("Initialized with %d registered events: %s" % [_records.size(), _records.keys()])
	return true


func is_initialized() -> bool:
	return _initialized


## Conditions and gameplay effects must address the same registered instance.
func get_progression_state() -> SceneProgressionState:
	return _source if _initialized and is_instance_valid(_source) else null


func has_event(event_id: StringName) -> bool:
	return _initialized and _records.has(event_id)


func get_event_status(event_id: StringName) -> Status:
	return _records[event_id].status if has_event(event_id) else Status.INVALID


func get_event_completion_count(event_id: StringName) -> int:
	return _records[event_id].count if has_event(event_id) else 0


func has_event_completed(event_id: StringName) -> bool:
	return get_event_completion_count(event_id) > 0


func get_last_failure_reason(event_id: StringName) -> String:
	return _records[event_id].failure if has_event(event_id) else ""


func is_event_running() -> bool:
	return _token > 0


func get_active_event_id() -> StringName:
	return _active_id


func can_trigger_event(event_id: StringName) -> bool:
	return _rejection(event_id).is_empty()


func _rejection(id: StringName) -> String:
	if not _initialized or _disposed or is_queued_for_deletion():
		return "Controller unavailable"
	if not has_event(id):
		return "Unknown event"
	if _notification != Notification.NONE:
		return "Lifecycle notification in progress"
	if is_event_running():
		return "Running '%s' with token %d" % [_active_id, _token]
	var record := _records[id]
	if not record.repeatable and record.count > 0:
		return "One-shot already completed"
	if not is_instance_valid(_source) or _source.is_queued_for_deletion():
		return "Progression dependency unavailable"
	if _last_token == MAX_TOKEN:
		return "Execution tokens exhausted"
	var result := _evaluator.evaluate(record.condition, _source)
	if result.is_true():
		return ""
	return result.reason if result.status == ConditionResult.Status.INVALID else "Condition is false"


func trigger_event(event_id: StringName) -> int:
	var reason := _rejection(event_id)
	if not reason.is_empty():
		_log("Rejected '%s': %s" % [event_id, reason])
		return 0

	_last_token += 1
	var accepted := _last_token
	_active_id = event_id
	_token = accepted
	_records[event_id].status = Status.RUNNING
	_records[event_id].failure = ""
	_notification = Notification.START
	_log("Started '%s' token %d" % [event_id, accepted])
	event_started.emit(event_id, accepted)
	_notification = Notification.NONE
	# All started listeners see RUNNING, even if the first executor already responded.
	if _pending != Status.IDLE:
		_finish(_pending, _pending_reason)
	elif _disposed:
		_clear()
	return accepted


func complete_event(execution_token: int) -> bool:
	return _resolve(execution_token, Status.COMPLETED, "")


func fail_event(execution_token: int, reason: String) -> bool:
	return _resolve(execution_token, Status.FAILED, reason)


func _resolve(token: int, outcome: Status, reason: String) -> bool:
	if _disposed or is_queued_for_deletion() or token <= 0 or token != _token:
		_log("Rejected stale or inactive token %d (active %d)" % [token, _token])
		return false
	if _notification == Notification.FINISH or _pending != Status.IDLE:
		_log("Rejected duplicate resolution of token %d" % token)
		return false
	if _notification == Notification.START:
		_pending = outcome
		_pending_reason = reason
	else:
		_finish(outcome, reason)
	return true


func _finish(outcome: Status, reason: String) -> void:
	var id := _active_id
	var token := _token
	var record := _records[id]
	record.status = outcome
	record.failure = reason
	if outcome == Status.COMPLETED:
		record.count += 1
	_active_id = &""
	_token = 0
	_pending = Status.IDLE
	_pending_reason = ""
	_notification = Notification.FINISH
	if outcome == Status.COMPLETED:
		_log("Completed '%s' token %d" % [id, token])
		event_completed.emit(id, token)
	else:
		_log("Failed '%s' token %d: %s" % [id, token, reason])
		event_failed.emit(id, token, reason)
	_notification = Notification.NONE
	if _disposed:
		_clear()


func _exit_tree() -> void:
	_disposed = true
	# Let an accepted synchronous response finish its notification before teardown.
	if _notification == Notification.NONE:
		_clear()


func _clear() -> void:
	_initialized = false
	_active_id = &""
	_token = 0
	_source = null
	_records.clear()


func _configuration_error(reason: String) -> bool:
	push_warning("[ProgressionController] Initialization rejected: " + reason)
	return false


func _log(message: String) -> void:
	if debug_logging:
		print("[ProgressionController] " + message)
