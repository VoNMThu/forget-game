class_name ProgressionGate
extends Node

const Interactable = preload("res://scripts/components/interactable.gd")

@export var debug_logging := false
var _source: SceneProgressionState
var _condition: ConditionData
var _evaluator := ConditionEvaluator.new()
var _open := false


func initialize(target: Interactable, source: SceneProgressionState, condition: ConditionData) -> bool:
	if not is_instance_valid(target) or not target.eligibility.is_null() or _source != null:
		return false
	target.eligibility = allows
	if not is_instance_valid(source) or not source.is_inside_tree():
		return false
	_source = source
	_condition = condition
	source.state_changed.connect(_refresh)
	source.flag_changed.connect(_refresh)
	source.tree_exiting.connect(_disconnect)
	allows(true)
	return _evaluator.validate(condition, source).status == ConditionResult.Status.VALID


func allows(refresh: bool = true) -> bool:
	if not is_inside_tree() or is_queued_for_deletion() or not is_instance_valid(_source) or _source.is_queued_for_deletion():
		return false
	if refresh:
		var result := _evaluator.evaluate(_condition, _source)
		if debug_logging and (_open != result.is_true() or result.status == ConditionResult.Status.INVALID):
			print("[Gate] ", name, " available=", result.is_true(), " ", result.reason)
		_open = result.is_true()
	return _open


func _refresh(_key: StringName, _before: Variant, _after: Variant = null) -> void:
	allows(true)


func _exit_tree() -> void:
	_disconnect()


func _disconnect() -> void:
	if is_instance_valid(_source):
		_source.state_changed.disconnect(_refresh)
		_source.flag_changed.disconnect(_refresh)
		_source.tree_exiting.disconnect(_disconnect)
	_source = null
	_open = false
