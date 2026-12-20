class_name SceneProgressionData
extends Resource
## Authored scene configuration. Treat as read-only when running a scene.

@export var scene_id: StringName
@export var state_ids: Array[StringName] = []
@export var initial_state_id: StringName
@export var transitions: Array[SceneStateTransition] = []
@export var flags: Array[SceneFlagDefinition] = []


## Returns the first configuration error, or an empty string for valid data.
func get_validation_error() -> String:
	if String(scene_id).strip_edges().is_empty():
		return "Scene ID is empty."

	var declared_states: Dictionary[StringName, bool] = {}
	for state_id in state_ids:
		if String(state_id).strip_edges().is_empty():
			return "A state ID is empty."
		if declared_states.has(state_id):
			return "Duplicate state ID '%s'." % state_id
		declared_states[state_id] = true
	if not declared_states.has(initial_state_id):
		return "Initial state '%s' is not declared." % initial_state_id

	var seen_transitions: Dictionary[StringName, Dictionary] = {}
	for index in range(transitions.size()):
		var transition := transitions[index]
		if transition == null:
			return "Transition at index %d is missing." % index
		var from_state := transition.from_state
		var to_state := transition.to_state
		if not declared_states.has(from_state) or not declared_states.has(to_state):
			return "Transition '%s' -> '%s' references an undeclared state." % [from_state, to_state]
		if from_state == to_state:
			return "Self-transition from '%s' is not allowed." % from_state
		if not seen_transitions.has(from_state):
			seen_transitions[from_state] = {}
		var destinations: Dictionary = seen_transitions[from_state]
		if destinations.has(to_state):
			return "Duplicate transition '%s' -> '%s'." % [from_state, to_state]
		destinations[to_state] = true

	var declared_flags: Dictionary[StringName, bool] = {}
	for index in range(flags.size()):
		var flag := flags[index]
		if flag == null:
			return "Flag definition at index %d is missing." % index
		if String(flag.flag_id).strip_edges().is_empty():
			return "A flag ID is empty."
		if declared_flags.has(flag.flag_id):
			return "Duplicate flag ID '%s'." % flag.flag_id
		declared_flags[flag.flag_id] = true
	return ""
