class_name NPCInteraction
extends "res://scripts/components/interactable.gd"

# The owning scene supplies content and optionally a progression route.
var dialogue: DialogueController
var data: DialogueData
var coordinator: SceneProgressionCoordinator
var event_id: StringName
var flag: StringName
## Setup-only reachability checks without a dialogue resource.
var debug_probe := false

@onready var _npc: NPCController = get_parent().get_parent() as NPCController

var _session := 0
var _active := false
var _before := 0
var _revision := 0


func _ready() -> void:
	super._ready()
	obstruction_body = _npc
	interacted.connect(_talk)


func get_prompt_position() -> Vector2:
	return _npc.prompt_point.global_position


func can_interact(interactor: Node2D) -> bool:
	if not super.can_interact(interactor) or _active or not is_instance_valid(_npc) or not _npc.is_node_ready():
		return false
	if _npc.is_queued_for_deletion() or ScriptedActorMovement.busy(_npc):
		return false
	if data == null and not (OS.is_debug_build() and debug_probe):
		return false
	if not is_instance_valid(dialogue) or not dialogue.is_inside_tree() or dialogue.is_queued_for_deletion():
		return false
	if dialogue.player != interactor or dialogue.blocks_inventory():
		return false
	if event_id != &"" and (not is_instance_valid(coordinator) or coordinator.dialogue != dialogue):
		return false
	return true


func _talk(player: Node2D) -> void:
	if data == null or not can_interact(player) or not is_instance_valid(dialogue.detector):
		return
	if not dialogue.detector.is_interaction_enabled() or dialogue.detector.get_current_target() != self:
		return
	if event_id == &"":
		_begin(dialogue, data)
	else:
		coordinator.request_dialogue(event_id, data, flag, &"", _begin)


# For progression routes this runs only after the execution token is reserved.
func _begin(presenter: DialogueController, message: DialogueData) -> bool:
	if presenter != dialogue or message != data or not can_interact(presenter.player) or not meets_gate(true):
		return false
	if not is_instance_valid(presenter.detector) or not presenter.detector.is_interaction_enabled() or presenter.detector.get_current_target() != self:
		return false
	# event_started listeners can move a target or change its line of sight.
	# Re-query the whole candidate set, preserving normal nearest-target rules.
	if event_id != &"" and presenter.detector.query_target(_include_all) != self:
		return false
	_session += 1
	var ticket := _session
	_active = true
	_before = _npc.get_facing_direction()
	var target := presenter.player.global_position
	# Capture the expected revision before synchronous facing_changed listeners run.
	_revision = _npc.get_facing_revision()
	if not (target - _npc.global_position).is_zero_approx():
		_revision += 1
	_npc.face_towards(target)
	if _active and is_instance_valid(presenter) and not presenter.blocks_inventory() \
			and is_instance_valid(_npc) and not _npc.is_queued_for_deletion() and not ScriptedActorMovement.busy(_npc):
		if presenter.start_dialogue(message, null, _restore.bind(ticket)):
			return true
	_restore(ticket)
	return false


func _include_all(_target: Node) -> bool:
	return true


func _restore(ticket: int) -> void:
	if not _active or ticket != _session:
		return
	_active = false
	if not is_instance_valid(_npc) or not _npc.is_inside_tree() or _npc.is_queued_for_deletion():
		return
	if _npc.get_facing_revision() == _revision and not ScriptedActorMovement.busy(_npc):
		_npc.set_facing_direction(_before)


func _exit_tree() -> void:
	_restore(_session)
