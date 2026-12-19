class_name DialogueData
extends Resource

@export var dialogue_id: StringName
@export var lines: Array[DialogueLine] = []
@export var choices: Array[DialogueChoice] = []


func is_valid() -> bool:
	if String(dialogue_id).strip_edges().is_empty() or lines.is_empty():
		return false
	for line in lines:
		if line == null or line.text.strip_edges().is_empty():
			return false
		if not line.speaker_name.strip_edges().is_empty() and String(line.speaker_id).strip_edges().is_empty():
			return false
	var ids := {}
	for choice in choices:
		if choice == null or choice.text.strip_edges().is_empty():
			return false
		if String(choice.choice_id).strip_edges().is_empty() or ids.has(choice.choice_id):
			return false
		ids[choice.choice_id] = true
	return true
