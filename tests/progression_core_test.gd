extends Node

const CONFIG: SceneProgressionData = preload("res://data/progression/test/progression_core_data.tres")

@onready var _progression: SceneProgressionState = $Progression
@onready var _other: SceneProgressionState = $OtherProgression

var _passed: int = 0
var _failed: int = 0
var _state_events: Array = []
var _flag_events: Array = []
var _probe_state_callback: bool = true
var _probe_flag_callback: bool = true


func _ready() -> void:
	var authored_values := _read_authored_values()
	_progression.state_changed.connect(_on_state_changed)
	_progression.flag_changed.connect(_on_flag_changed)
	print("[ProgressionCoreTest] Rejection checks intentionally produce diagnostic errors.")
	_test_before_initialization()
	_test_initialization()
	_test_transitions()
	_test_flags()
	_test_independent_instances()
	_test_invalid_configuration()
	_check(_read_authored_values() == authored_values, "Source configuration and child resources remain unchanged")
	var status := "PASS" if _failed == 0 else "FAIL"
	print("[ProgressionCoreTest] %s | passed=%d failed=%d" % [status, _passed, _failed])


func _test_before_initialization() -> void:
	_check(not _progression.is_initialized(), "Starts uninitialized")
	_check(_progression.get_current_state() == &"", "Uninitialized current state is empty")
	_check(not _progression.has_state(&"start"), "Uninitialized state lookup is unavailable")
	_check(not _progression.is_state(&"start"), "Uninitialized state comparison is unavailable")
	_check(not _progression.can_transition_to(&"north"), "Uninitialized transition query is rejected")
	_check(not _progression.transition_to(&"north"), "Uninitialized transition is rejected")
	_check(not _progression.has_flag(&"visited"), "Uninitialized flag lookup is unavailable")
	_check(not _progression.get_flag(&"visited"), "Uninitialized flag read returns false")
	_check(not _progression.set_flag(&"visited", true), "Uninitialized flag update is rejected")
	_check(_progression.get_flags().is_empty(), "Uninitialized flag snapshot is empty")
	_check(_state_events.is_empty() and _flag_events.is_empty(), "Uninitialized operations emit no signals")


func _test_initialization() -> void:
	_check(CONFIG.get_validation_error().is_empty(), "Authored Resource validates")
	_check(_progression.initialize(CONFIG) and _progression.is_initialized(), "Valid configuration initializes")
	_check(_progression.get_current_state() == &"start" and _progression.is_state(&"start"), "Declared initial state is active")
	_check(_progression.has_state(&"end") and not _progression.has_state(&"missing"), "State lookup distinguishes terminal and unknown state IDs")
	_check(_progression.has_flag(&"visited") and not _progression.get_flag(&"visited"), "False default is copied")
	_check(_progression.has_flag(&"available") and _progression.get_flag(&"available"), "True default is copied")
	_check(_state_events.is_empty() and _flag_events.is_empty(), "Initialization emits no change signals")


func _test_transitions() -> void:
	_check(_progression.can_transition_to(&"north") and _progression.can_transition_to(&"south"), "Start has two legal branches")
	_check(not _progression.can_transition_to(&"end") and not _progression.transition_to(&"end"), "Cannot skip an unlisted edge")
	_check(not _progression.can_transition_to(&"missing") and not _progression.transition_to(&"missing"), "Unknown state rejected")
	_check(not _progression.can_transition_to(&"start") and not _progression.transition_to(&"start"), "Current state rejected")
	_check(_progression.is_state(&"start") and _state_events.is_empty(), "Rejections preserve state and emit nothing")
	_check(_progression.transition_to(&"north"), "Legal transition succeeds")
	_check(_state_events == [[&"start", &"north"]], "State signal arguments are correct")
	_check(_progression.is_state(&"north") and not _progression.get_flag(&"visited"), "Reentrant attempts leave state and flags intact")
	_check(not _progression.transition_to(&"south"), "A branch cannot jump into its sibling")
	_check(_state_events.size() == 1, "Rejected branch jump emits no event")


func _test_flags() -> void:
	_check(_progression.set_flag(&"visited", true) and _progression.get_flag(&"visited"), "Declared flag updates")
	_check(_flag_events == [[&"visited", false, true]], "Flag signal arguments are correct")
	_check(_progression.set_flag(&"visited", true), "Unchanged flag write succeeds")
	_check(_flag_events.size() == 1, "Unchanged flag emits no event")
	_check(not _progression.has_flag(&"missing"), "Unknown flag is absent")
	_check(not _progression.get_flag(&"missing"), "Unknown flag read returns false with a diagnostic")
	_check(not _progression.set_flag(&"missing", true), "Unknown flag update is rejected")
	_check(_flag_events.size() == 1 and not _progression.has_flag(&"missing"), "Rejected update emits nothing and creates no flag")
	_check(_progression.is_state(&"north") and _progression.get_flag(&"available"), "Flag callback could not change other runtime data")

	var copy := _progression.get_flags()
	copy[&"visited"] = false
	copy[&"new_flag"] = true
	copy.erase(&"available")
	_check(_progression.get_flag(&"visited") and _progression.get_flag(&"available") and not _progression.has_flag(&"new_flag"), "Flag snapshot is defensive")
	_check(not _progression.initialize(CONFIG), "Active progression cannot be reinitialized")
	_check(_progression.is_state(&"north") and _progression.get_flag(&"visited"), "Rejected reinitialization preserves progress")
	_check(_state_events.size() == 1 and _flag_events.size() == 1, "Rejected reinitialization emits nothing")


func _test_independent_instances() -> void:
	_check(_other.initialize(CONFIG), "Second instance initializes from the same Resource")
	_check(_other.is_state(&"start") and not _other.get_flag(&"visited"), "Second instance gets original values")
	_check(_other.transition_to(&"south") and _other.set_flag(&"available", false), "Second instance uses the other branch and mutates its own flag")
	_check(_progression.is_state(&"north") and _progression.get_flag(&"available"), "Second instance does not affect the first")
	_check(_other.transition_to(&"end") and _progression.transition_to(&"end"), "Both branches can enter the terminal state")
	for state_id in CONFIG.state_ids:
		_check(not _progression.can_transition_to(state_id), "Terminal state cannot transition to '%s'" % state_id)
	_check(not _progression.transition_to(&"start") and _progression.is_state(&"end"), "Terminal rejection preserves the active state")
	_check(_state_events == [[&"start", &"north"], [&"north", &"end"]], "Terminal rejection emits no signal")


func _test_invalid_configuration() -> void:
	var candidate := SceneProgressionState.new()
	_check(not candidate.initialize(null) and not candidate.is_initialized(), "Missing configuration rejected")

	var data := _copy_configuration()
	data.scene_id = &" "
	_expect_invalid(candidate, data, "Scene ID is empty")
	data = _copy_configuration()
	data.state_ids.append(&"")
	_expect_invalid(candidate, data, "A state ID is empty")
	data = _copy_configuration()
	data.state_ids.append(&"start")
	_expect_invalid(candidate, data, "Duplicate state ID")
	data = _copy_configuration()
	data.initial_state_id = &"missing"
	_expect_invalid(candidate, data, "Initial state")
	data = _copy_configuration()
	data.transitions.append(null)
	_expect_invalid(candidate, data, "Transition at index")
	data = _copy_configuration()
	var edge := SceneStateTransition.new()
	edge.from_state = &"missing"
	edge.to_state = &"end"
	data.transitions.append(edge)
	_expect_invalid(candidate, data, "references an undeclared state")
	edge.from_state = &"start"
	edge.to_state = &"missing"
	_expect_invalid(candidate, data, "references an undeclared state")
	edge.to_state = &"start"
	_expect_invalid(candidate, data, "Self-transition")
	edge.to_state = &"north"
	_expect_invalid(candidate, data, "Duplicate transition")
	data = _copy_configuration()
	data.flags.append(null)
	_expect_invalid(candidate, data, "Flag definition at index")
	data = _copy_configuration()
	var flag := SceneFlagDefinition.new()
	data.flags.append(flag)
	_expect_invalid(candidate, data, "A flag ID is empty")
	flag.flag_id = &"visited"
	_expect_invalid(candidate, data, "Duplicate flag ID")
	_check(candidate.initialize(CONFIG) and candidate.is_state(&"start"), "Valid initialization can follow a failed attempt")
	candidate.free()


func _expect_invalid(candidate: SceneProgressionState, data: SceneProgressionData, expected_reason: String) -> void:
	_check(data.get_validation_error().contains(expected_reason), "Validation diagnoses " + expected_reason)
	_check(not candidate.initialize(data) and not candidate.is_initialized(), "Initialization rejects " + expected_reason)


func _copy_configuration() -> SceneProgressionData:
	var data := SceneProgressionData.new()
	data.scene_id = CONFIG.scene_id
	data.state_ids.assign(CONFIG.state_ids)
	data.initial_state_id = CONFIG.initial_state_id
	data.transitions.assign(CONFIG.transitions)
	data.flags.assign(CONFIG.flags)
	return data


func _read_authored_values() -> Array:
	var edges: Array = []
	for edge in CONFIG.transitions:
		edges.append([edge.from_state, edge.to_state])
	var flags: Array = []
	for flag in CONFIG.flags:
		flags.append([flag.flag_id, flag.default_value])
	return [CONFIG.scene_id, CONFIG.state_ids.duplicate(), CONFIG.initial_state_id, edges, flags]


func _on_state_changed(previous_state: StringName, current_state: StringName) -> void:
	_state_events.append([previous_state, current_state])
	_check(_progression.is_state(current_state), "State callback sees the committed state")
	if _probe_state_callback:
		_probe_state_callback = false
		_check(not _progression.transition_to(&"end"), "State callback cannot perform a nested transition")
		_check(not _progression.set_flag(&"visited", true), "State callback cannot perform a nested flag change")


func _on_flag_changed(flag_id: StringName, previous_value: bool, current_value: bool) -> void:
	_flag_events.append([flag_id, previous_value, current_value])
	_check(_progression.get_flag(flag_id) == current_value, "Flag callback sees the committed value")
	if _probe_flag_callback:
		_probe_flag_callback = false
		_check(_progression.set_flag(flag_id, current_value), "Callback may request an unchanged flag value")
		_check(not _progression.set_flag(&"available", false), "Flag callback cannot perform a nested flag change")
		_check(not _progression.transition_to(&"end"), "Flag callback cannot perform a nested transition")


func _check(condition: bool, label: String) -> void:
	if condition:
		_passed += 1
	else:
		_failed += 1
		push_error("[ProgressionCoreTest FAIL] " + label)
