extends Node

const CONFIG: SceneProgressionData = preload("res://data/progression/test/progression_core_data.tres")
const Kind = ConditionData.Type
const Status = ConditionResult.Status

@onready var _state: SceneProgressionState = $Progression

var _evaluator := ConditionEvaluator.new()
var _passed := 0
var _failed := 0
var _notifications := 0


func _ready() -> void:
	print("[ProgressionConditionTest] INVALID warnings are expected for rejection checks.")
	_check(_state.initialize(CONFIG), "Core initialization")
	_state.state_changed.connect(_on_state_changed)
	_state.flag_changed.connect(_on_flag_changed)
	_test_logic()
	_test_invalid()
	_test_graphs()
	_test_read_only()
	var status := "PASS" if _failed == 0 else "FAIL"
	print("[ProgressionConditionTest] %s | passed=%d failed=%d" % [status, _passed, _failed])


func _node(kind: ConditionData.Type, children: Array[ConditionData] = []) -> ConditionData:
	var node := ConditionData.new()
	node.condition_type = kind
	node.children.assign(children)
	return node


func _state_is(id: StringName) -> ConditionData:
	var node := _node(Kind.STATE_IS)
	node.state_id = id
	return node


func _flag_is(id: StringName, expected: bool) -> ConditionData:
	var node := _node(Kind.FLAG_IS)
	node.flag_id = id
	node.expected_flag_value = expected
	return node


func _expect(node: ConditionData, expected: ConditionResult.Status, label: String) -> void:
	var result := _evaluator.evaluate(node, _state)
	_check(result.status == expected and result.reason.is_empty() and result.is_true() == (expected == Status.TRUE), label)


func _invalid(node: ConditionData, fragment: String, label: String) -> void:
	var result := _evaluator.evaluate(node, _state)
	_check(result.status == Status.INVALID and not result.is_true() and result.reason.contains(fragment), label)


func _test_logic() -> void:
	var yes := _node(Kind.ALWAYS)
	var start := _state_is(&"start")
	var north := _state_is(&"north")
	var visited := _flag_is(&"visited", true)
	var fresh := _flag_is(&"visited", false)
	var valid := _evaluator.validate(north, _state)
	_check(valid.status == Status.VALID and not valid.is_true(), "Validation does not grant truth")
	_expect(yes, Status.TRUE, "ALWAYS")
	_expect(start, Status.TRUE, "Matching state")
	_expect(north, Status.FALSE, "Different declared state")
	_expect(_flag_is(&"available", true), Status.TRUE, "Expected true")
	_expect(fresh, Status.TRUE, "Expected false")
	_expect(visited, Status.FALSE, "Flag mismatch")
	_expect(_node(Kind.AND, [start, fresh]), Status.TRUE, "AND all true")
	_expect(_node(Kind.AND, [start, visited]), Status.FALSE, "AND with false")
	_expect(_node(Kind.OR, [north, fresh]), Status.TRUE, "OR with true")
	_expect(_node(Kind.OR, [north, visited]), Status.FALSE, "OR all false")
	_expect(_node(Kind.NOT, [yes]), Status.FALSE, "NOT true")
	_expect(_node(Kind.NOT, [visited]), Status.TRUE, "NOT false")
	var nested := _node(Kind.AND, [
		_node(Kind.OR, [start, north]),
		_node(Kind.NOT, [visited])
	])
	_expect(nested, Status.TRUE, "Nested AND OR NOT")
	_check(_notifications == 0, "Initial queries emit nothing")
	_check(_state.transition_to(&"north"), "Explicit state change")
	_expect(north, Status.TRUE, "Same definition reads new state")
	_expect(start, Status.FALSE, "Old state no longer matches")
	_check(_state.set_flag(&"visited", true), "Explicit flag change")
	_expect(fresh, Status.FALSE, "Expected false observes new flag")
	_expect(visited, Status.TRUE, "Expected true observes new flag")
	_expect(nested, Status.FALSE, "Nested result changes without a cache")


func _test_invalid() -> void:
	var yes := _node(Kind.ALWAYS)
	var no := _state_is(&"start")
	var missing := _flag_is(&"missing", false)
	_invalid(_state_is(&"missing"), "unknown state", "Unknown state")
	_invalid(missing, "unknown flag", "Unknown flag cannot match false")
	_invalid(_state_is(&" "), "empty state ID", "Blank state")
	_invalid(_flag_is(&"", false), "empty flag ID", "Empty flag")
	_invalid(_node(Kind.NOT, [missing]), "root.children[0]", "NOT invalid")
	_invalid(_node(Kind.OR, [yes, missing]), "root.children[1]", "TRUE OR INVALID")
	_invalid(_node(Kind.AND, [no, missing]), "root.children[1]", "FALSE AND INVALID")
	_invalid(_node(Kind.AND), "at least one", "Empty AND")
	_invalid(_node(Kind.OR), "at least one", "Empty OR")
	_invalid(_node(Kind.NOT), "exactly one", "Empty NOT")
	_invalid(_node(Kind.NOT, [yes, no]), "exactly one", "Two children of NOT")
	_invalid(null, "root", "Missing root")
	_invalid(_node(Kind.OR, [yes, null]), "root.children[1]", "Null child")
	for leaf: ConditionData in [yes, no, missing]:
		leaf.children.append(_node(Kind.ALWAYS))
		_invalid(leaf, "leaf", "Unexpected child of %s" % Kind.keys()[leaf.condition_type])
		leaf.children.clear()
	var unknown := ConditionData.new()
	unknown.set(&"condition_type", 999)
	_invalid(unknown, "unsupported", "Unsupported type")
	var uninitialized := SceneProgressionState.new()
	_check(_evaluator.evaluate(yes, null).status == Status.INVALID, "Missing progression")
	_check(_evaluator.evaluate(yes, uninitialized).status == Status.INVALID, "Uninitialized progression")
	uninitialized.free()
	var both := _evaluator.validate(_node(Kind.OR, [yes, missing, null]), _state)
	_check(both.status == Status.INVALID and both.reason.contains("children[1]") and both.reason.contains("children[2]"), "Both invalid siblings diagnosed")


func _test_graphs() -> void:
	var direct := _node(Kind.NOT)
	direct.children.append(direct)
	_invalid(direct, "cycle back to root", "Direct cycle")
	# Break test-only strong reference cycles even when a check fails.
	direct.children.clear()
	var first := _node(Kind.AND)
	var second := _node(Kind.OR, [_node(Kind.ALWAYS), first])
	first.children.append(second)
	_invalid(first, "root.children[0].children[1]", "Indirect cycle behind true OR")
	first.children.clear()
	second.children.clear()
	var shared := _node(Kind.NOT, [_state_is(&"start")])
	_expect(_node(Kind.AND, [shared, _node(Kind.OR, [shared])]), Status.TRUE, "Shared subtree")
	var deep := _node(Kind.ALWAYS)
	for i in range(ConditionEvaluator.MAX_DEPTH - 1):
		deep = _node(Kind.AND, [deep])
	_expect(deep, Status.TRUE, "Exact depth limit")
	_invalid(_node(Kind.NOT, [deep]), "depth limit", "Excessive nesting")


func _test_read_only() -> void:
	var flag := _flag_is(&"visited", true)
	var state := _state_is(&"north")
	var root := _node(Kind.AND, [flag, state])
	var original_children := root.children.duplicate()
	var flags := _state.get_flags()
	var current := _state.get_current_state()
	_expect(root, Status.TRUE, "Read-only query")
	_check(_state.get_current_state() == current and _state.get_flags() == flags, "Runtime unchanged")
	_check(_state.is_state(&"north") and _state.get_flag(&"visited") and _state.get_flag(&"available"), "Only explicit mutations persisted")
	_check(root.condition_type == Kind.AND and root.children == original_children and flag.flag_id == &"visited" and flag.expected_flag_value and state.state_id == &"north", "Definitions unchanged")
	_check(_notifications == 2, "Only the two explicit mutations emitted signals")


func _on_state_changed(_previous: StringName, _current: StringName) -> void:
	_notifications += 1


func _on_flag_changed(_id: StringName, _previous: bool, _current: bool) -> void:
	_notifications += 1


func _check(ok: bool, label: String) -> void:
	if ok:
		_passed += 1
		print("[PASS] ", label)
	else:
		_failed += 1
		push_error("[ProgressionConditionTest FAIL] " + label)
