class_name ConditionData
extends Resource
## Authored condition only. Never store playback or evaluation state here.

enum Type { ALWAYS, STATE_IS, FLAG_IS, AND, OR, NOT }

@export var condition_type: Type = Type.ALWAYS
@export var state_id: StringName
@export var flag_id: StringName
@export var expected_flag_value: bool = false
@export var children: Array[ConditionData] = []
