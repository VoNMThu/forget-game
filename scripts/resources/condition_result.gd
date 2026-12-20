class_name ConditionResult
extends RefCounted

## VALID means validation alone succeeded. Only TRUE satisfies a condition.
enum Status { INVALID, VALID, FALSE, TRUE }

var status: Status
var reason: String


func _init(outcome: Status, diagnostic: String = "") -> void:
	status = outcome
	reason = diagnostic


func is_true() -> bool:
	return status == Status.TRUE
