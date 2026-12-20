class_name ConditionEvaluator
extends RefCounted

const Kind = ConditionData.Type
const Status = ConditionResult.Status
## Root counts as level one.
const MAX_DEPTH := 32

var debug_logging := false


func validate(condition: ConditionData, progression: SceneProgressionState) -> ConditionResult:
	if not is_instance_valid(progression) or progression.is_queued_for_deletion():
		return _invalid("root: missing progression dependency")
	if not progression.is_initialized():
		return _invalid("root: progression is not initialized")
	var error := _validate_node(condition, progression, "root", 1, {})
	if not error.is_empty():
		return _invalid(error)
	return ConditionResult.new(Status.VALID)


func evaluate(condition: ConditionData, progression: SceneProgressionState) -> ConditionResult:
	var validation := validate(condition, progression)
	if validation.status != Status.VALID:
		return validation
	var matched := _matches(condition, progression)
	if debug_logging:
		print("[ConditionEvaluator] ", Kind.keys()[condition.condition_type], " => ", matched)
	return ConditionResult.new(Status.TRUE if matched else Status.FALSE)


func _invalid(reason: String) -> ConditionResult:
	push_warning("[ConditionEvaluator] INVALID " + reason)
	return ConditionResult.new(Status.INVALID, reason)


func _validate_node(node: ConditionData, progression: SceneProgressionState,
		path: String, depth: int, ancestors: Dictionary) -> String:
	if depth > MAX_DEPTH:
		return "%s: exceeded depth limit %d" % [path, MAX_DEPTH]
	if node == null:
		return "%s: missing condition" % path
	if ancestors.has(node):
		return "%s: cycle back to %s" % [path, ancestors[node]]
	var kind := node.condition_type
	if not Kind.values().has(kind):
		return "%s: unsupported condition type %d" % [path, kind]
	var location := "%s (%s)" % [path, Kind.keys()[kind]]
	var count := node.children.size()
	match kind:
		Kind.AND, Kind.OR:
			if count == 0:
				return location + ": expected at least one child"
		Kind.NOT:
			if count != 1:
				return location + ": expected exactly one child"
		_:
			if count != 0:
				return location + ": leaf cannot have children"
			if kind == Kind.STATE_IS:
				if String(node.state_id).strip_edges().is_empty():
					return location + ": empty state ID"
				if not progression.has_state(node.state_id):
					return "%s: unknown state '%s'" % [location, node.state_id]
			if kind == Kind.FLAG_IS:
				if String(node.flag_id).strip_edges().is_empty():
					return location + ": empty flag ID"
				if not progression.has_flag(node.flag_id):
					return "%s: unknown flag '%s'" % [location, node.flag_id]
			return ""

	# Track the current path only. A sibling can reuse the very same Resource.
	var errors := PackedStringArray()
	ancestors[node] = path
	for index in count:
		var child_path := "%s.children[%d]" % [path, index]
		var error := _validate_node(node.children[index], progression, child_path, depth + 1, ancestors)
		if not error.is_empty():
			errors.append(error)
	ancestors.erase(node)
	return " | ".join(errors)


## Called only after the entire tree passes validation.
func _matches(node: ConditionData, progression: SceneProgressionState) -> bool:
	match node.condition_type:
		Kind.ALWAYS:
			return true
		Kind.STATE_IS:
			return progression.is_state(node.state_id)
		Kind.FLAG_IS:
			return progression.get_flag(node.flag_id) == node.expected_flag_value
		Kind.NOT:
			return not _matches(node.children[0], progression)
		Kind.AND:
			for child in node.children:
				if not _matches(child, progression):
					return false
			return true
		Kind.OR:
			for child in node.children:
				if _matches(child, progression):
					return true
			return false
	return false
