extends Node

const CONFIG: SceneProgressionData = preload("res://data/progression/test/progression_core_data.tres")
const Status = ProgressionController.Status

@onready var _state: SceneProgressionState = $Progression
@onready var _controller: ProgressionController = $Controller
@onready var _other: ProgressionController = $Other

var _passed := 0
var _failed := 0
var _trace: Array = []
var _response := Status.IDLE
var _writes := 0
var _teardown_notifications := 0


func _ready() -> void:
	# Run after the parent has finished adding children so teardown is testable.
	_run.call_deferred()


func _run() -> void:
	print("[ProgressionEventTest] Invalid configuration warnings are intentional.")
	_check(_state.initialize(CONFIG), "Initialize the progression core")
	var authored := _snapshot()
	_state.state_changed.connect(func(_a: StringName, _b: StringName): _writes += 1)
	_state.flag_changed.connect(func(_id: StringName, _a: bool, _b: bool): _writes += 1)
	_controller.event_started.connect(_executor)
	_controller.event_started.connect(_observer)
	_controller.event_completed.connect(_completed)
	_controller.event_failed.connect(_failure)
	_registration()
	_one_shot()
	_repeatable()
	_conditions()
	_synchronous()
	_isolation()
	_teardown()
	_check(_snapshot() == authored, "Authored definitions and conditions unchanged")
	_check(_writes == 4 and _state.is_state(&"start") and not _state.get_flag(&"visited") and _state.get_flag(&"available"), "Only the four explicit flag changes wrote progression")
	var status := "PASS" if _failed == 0 else "FAIL"
	print("[ProgressionEventTest] %s | passed=%d failed=%d" % [status, _passed, _failed])


func _snapshot() -> Array:
	var values := []
	for event in _controller.events:
		var rule := event.condition
		values.append([event, event.event_id, event.repeatable, rule, rule.condition_type,
			rule.state_id, rule.flag_id, rule.expected_flag_value, rule.children.duplicate()])
	return values


func _registration() -> void:
	var c := _controller
	_check(not c.is_initialized() and not c.has_event(&"once"), "Starts uninitialized")
	_check(c.trigger_event(&"once") == 0 and not c.complete_event(1) and not c.fail_event(1, "early"), "No operation before initialization")
	_check(c.get_event_status(&"once") == Status.INVALID, "Unavailable status")
	var candidate := ProgressionController.new()
	_check(not candidate.initialize(), "Missing progression")
	var empty := SceneProgressionState.new()
	candidate.progression = empty
	_check(not candidate.initialize(), "Uninitialized progression")
	candidate.progression = _state
	empty.free()
	var first := c.events[0]
	var bad := ProgressionEventData.new()
	bad.condition = ConditionData.new()
	candidate.events = [first, bad]
	bad.event_id = &" "
	_check(not candidate.initialize(), "Blank ID")
	bad.event_id = first.event_id
	_check(not candidate.initialize(), "Duplicate ID across resources")
	candidate.events[1] = null
	_check(not candidate.initialize(), "Missing event")
	candidate.events[1] = bad
	bad.event_id = &"scratch"
	bad.condition = null
	_check(not candidate.initialize(), "Missing explicit condition")
	bad.condition = ConditionData.new()
	bad.condition.condition_type = ConditionData.Type.FLAG_IS
	bad.condition.flag_id = &"missing"
	_check(not candidate.initialize() and not candidate.has_event(first.event_id), "Invalid tree leaves no partial registrations")
	bad.condition.flag_id = &"visited"
	_check(candidate.initialize() and candidate.can_trigger_event(&"scratch"), "Retry after correcting configuration")
	# Deliberate corruption of a disposable fixture, never a shared .tres.
	bad.condition.flag_id = &"missing"
	_check(candidate.trigger_event(&"scratch") == 0 and candidate.get_event_status(&"scratch") == Status.IDLE, "INVALID cannot start even after a successful query")
	candidate.free()
	_check(c.initialize() and c.is_initialized() and c.has_event(&"gated"), "Valid registration includes false condition")
	_check(not c.initialize(), "Duplicate initialization rejected")
	for event in c.events:
		_check(c.get_event_status(event.event_id) == Status.IDLE and c.get_event_completion_count(event.event_id) == 0, "Initial record " + String(event.event_id))
	_check(not c.has_event(&"unknown") and c.get_event_status(&"unknown") == Status.INVALID and c.trigger_event(&"unknown") == 0, "Unknown event")
	_check(not c.can_trigger_event(&"gated") and c.trigger_event(&"gated") == 0, "FALSE cannot start")
	_check(_trace.is_empty() and c.get_event_status(&"gated") == Status.IDLE, "No rejected notification or record change")


func _one_shot() -> void:
	var c := _controller
	_check(c.can_trigger_event(&"once") and not c.is_event_running(), "Query does not reserve")
	var token := c.trigger_event(&"once")
	_check(token > 0 and c.get_active_event_id() == &"once", "Positive accepted token")
	_check(c.trigger_event(&"once") == 0 and c.trigger_event(&"repeat") == 0, "Reject duplicate and concurrent triggers")
	_check(not c.complete_event(0) and not c.fail_event(-1, "invalid") and not c.complete_event(token + 1), "Invalid tokens")
	_check(c.get_event_status(&"once") == Status.RUNNING and c.get_event_status(&"repeat") == Status.IDLE, "Rejected requests preserve records")
	_check(c.fail_event(token, "blocked"), "Failed one-shot")
	_check(not c.fail_event(token, "duplicate") and not c.complete_event(token), "No second resolution")
	_check(c.get_last_failure_reason(&"once") == "blocked" and not c.has_event_completed(&"once"), "Failure reason without success")
	var retry := c.trigger_event(&"once")
	_check(retry > token, "Retry uses a fresh token")
	_check(not c.complete_event(token) and not c.fail_event(token, "stale"), "Old callbacks cannot resolve retry")
	_check(c.complete_event(retry) and c.get_event_completion_count(&"once") == 1, "Exactly one successful completion")
	_check(not c.complete_event(retry) and not c.fail_event(retry, "late"), "Duplicate and late callbacks rejected")
	_check(not c.can_trigger_event(&"once") and c.trigger_event(&"once") == 0, "Completed one-shot retired")
	_check(_trace == [["start", &"once", token], ["fail", &"once", token, "blocked"],
		["start", &"once", retry], ["done", &"once", retry]], "Exact notification count, order, ID, token and reason")


func _repeatable() -> void:
	var c := _controller
	for i in 2:
		var token := c.trigger_event(&"repeat")
		_check(token > 0 and c.complete_event(token), "Repeat success %d" % (i + 1))
	var failed := c.trigger_event(&"repeat")
	_check(c.fail_event(failed, "later"), "Repeat failure")
	_check(c.get_event_status(&"repeat") == Status.FAILED and c.has_event_completed(&"repeat") and c.get_event_completion_count(&"repeat") == 2, "Failure preserves two successes")


func _conditions() -> void:
	var c := _controller
	_state.set_flag(&"visited", true)
	_check(not c.is_event_running() and c.can_trigger_event(&"gated"), "No automatic trigger")
	_state.set_flag(&"visited", false)
	_check(c.trigger_event(&"gated") == 0, "Trigger rechecks after a true query")
	_state.set_flag(&"visited", true)
	var token := c.trigger_event(&"gated")
	_state.set_flag(&"visited", false)
	_check(token > 0 and c.complete_event(token), "Changed condition cannot invalidate completion")
	_check(c.trigger_event(&"gated") == 0 and c.get_event_completion_count(&"gated") == 1, "Repeat rechecks condition")


func _synchronous() -> void:
	_trace.clear()
	_response = Status.COMPLETED
	var first := _controller.trigger_event(&"repeat")
	_response = Status.FAILED
	var second := _controller.trigger_event(&"repeat")
	_response = Status.IDLE
	_check(first > 0 and second > first and not _controller.is_event_running(), "Synchronous triggers retain accepted tokens")
	_check(_controller.get_event_completion_count(&"repeat") == 3, "Synchronous failure does not increment")
	_check(_trace == [["start", &"repeat", first], ["done", &"repeat", first],
		["start", &"repeat", second], ["fail", &"repeat", second, "sync"]], "Synchronous outcomes delivered once")


func _executor(id: StringName, token: int) -> void:
	_trace.append(["start", id, token])
	_check(_controller.get_active_event_id() == id and _controller.get_event_status(id) == Status.RUNNING, "Started sees reservation")
	_check(_controller.trigger_event(&"repeat") == 0, "No nested start")
	if _response == Status.COMPLETED:
		_check(_controller.complete_event(token) and not _controller.fail_event(token, "second"), "First synchronous completion wins")
	elif _response == Status.FAILED:
		_check(_controller.fail_event(token, "sync") and not _controller.complete_event(token), "First synchronous failure wins")


func _observer(id: StringName, _token: int) -> void:
	_check(_controller.is_event_running() and _controller.get_event_status(id) == Status.RUNNING, "Later start listener still sees RUNNING")


func _completed(id: StringName, token: int) -> void:
	_trace.append(["done", id, token])
	_check(not _controller.is_event_running() and _controller.get_event_status(id) == Status.COMPLETED and _controller.has_event_completed(id), "Completion sees committed record")
	_check(_controller.trigger_event(&"repeat") == 0 and not _controller.complete_event(token), "Completion cannot chain or repeat")


func _failure(id: StringName, token: int, reason: String) -> void:
	_trace.append(["fail", id, token, reason])
	_check(not _controller.is_event_running() and _controller.get_event_status(id) == Status.FAILED and _controller.get_last_failure_reason(id) == reason, "Failure sees committed record")
	_check(_controller.trigger_event(&"repeat") == 0 and not _controller.fail_event(token, reason), "Failure cannot chain or repeat")


func _isolation() -> void:
	_check(_other.initialize() and _other.events[0] == _controller.events[0], "Second controller shares definitions")
	var original := _other.progression
	_other.progression = null
	_check(_other.get_progression_state() == original, "Registered state remains stable after export reassignment")
	_other.progression = original
	_check(not _other.has_event_completed(&"once") and _other.get_event_completion_count(&"repeat") == 0, "Independent records")
	_check(_controller.get_event_status(&"once") == Status.COMPLETED, "First controller retains its completion")


func _teardown() -> void:
	_other.event_completed.connect(_count_completion)
	var token := _other.trigger_event(&"once")
	_check(token > 0 and _other.is_event_running(), "Other execution started before teardown")
	remove_child(_other)
	_check(not _other.is_initialized() and not _other.is_event_running() and not _other.complete_event(token), "Detached controller rejects late completion")
	_other.free()
	_check(_teardown_notifications == 0, "No artificial completion during teardown")

	var transient := ProgressionController.new()
	transient.progression = _state
	transient.events.assign(_controller.events)
	add_child(transient)
	transient.event_started.connect(_finish_and_detach.bind(transient))
	transient.event_completed.connect(_count_completion)
	_check(transient.initialize() and transient.trigger_event(&"once") > 0, "Accepted start survives listener removal")
	_check(_teardown_notifications == 1 and not transient.is_initialized(), "Accepted completion delivered before clearing records")
	transient.free()


func _finish_and_detach(_id: StringName, token: int, controller: ProgressionController) -> void:
	_check(controller.complete_event(token), "Accept synchronous response before detach")
	remove_child(controller)


func _count_completion(_id: StringName, _token: int) -> void:
	_teardown_notifications += 1


func _check(ok: bool, label: String) -> void:
	if ok:
		_passed += 1
		print("[PASS] ", label)
	else:
		_failed += 1
		push_error("[ProgressionEventTest FAIL] " + label)
