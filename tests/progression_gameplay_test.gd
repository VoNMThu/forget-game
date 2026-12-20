extends Node2D

const REVEAL = preload("res://data/dialogue/test/signal_reveal.tres")
const REPEAT = preload("res://data/dialogue/test/signal_repeat.tres")

@export var conflict_after_use := false
@export var reload_on_completion := false
@export var fail_opening := false
@export var interrupt_first_dialogue := false
@export var remove_coordinator_during_dialogue := false
@onready var state: SceneProgressionState = $State
@onready var events: ProgressionController = $Events
@onready var coordinator: SceneProgressionCoordinator = $Coordinator
@onready var pickup: ItemPickup = $Key
@onready var door: ItemUseTarget = $Door/Target
@onready var inventory: InventoryComponent = $Inventory
@onready var talk_gate: ProgressionGate = $TalkGate
@onready var pickup_gate: ProgressionGate = $PickupGate
var _old_result: Callable
var _unlock_count := 0


func _ready() -> void:
	var data := SceneProgressionData.new()
	data.scene_id = &"integration"
	data.state_ids = [&"opening", &"exploration", &"closing", &"completed"]
	data.initial_state_id = data.state_ids[0]
	for index in range(1, data.state_ids.size()):
		var edge := SceneStateTransition.new()
		edge.from_state = data.state_ids[index - 1]
		edge.to_state = data.state_ids[index]
		data.transitions.append(edge)
	for key in [&"revealed", &"acquired", &"unlocked"]:
		var definition := SceneFlagDefinition.new()
		definition.flag_id = key
		data.flags.append(definition)
	if not state.initialize(data):
		return
	var exploration := _at(&"exploration")
	_define(&"open", _at(&"opening"))
	_define(&"reveal", exploration)
	_define(&"repeat", _has(&"revealed"), true)
	_define(&"collect", _has(&"revealed"))
	_define(&"unlock", _has(&"acquired"))
	_define(&"close", _at(&"closing"))
	_define(&"probe", _at(&"opening"), true)
	if not events.initialize():
		return
	if not talk_gate.initialize($Talk, state, exploration):
		return
	if not pickup_gate.initialize($Key/Interactable, state, _has(&"revealed")):
		return
	pickup.reserve_pickup = coordinator.reserve_pickup.bind(pickup, &"test_key", &"collect", &"acquired")
	door.reserve_use = coordinator.reserve_use.bind(&"door", &"test_key", &"unlock", &"unlocked", &"closing")
	$Talk.interacted.connect(_talk)
	$DialogueController.dialogue_started.connect(_check_feedback)
	events.event_completed.connect(_completed)
	events.event_failed.connect(_failed)
	state.flag_changed.connect(_flag_changed)
	if conflict_after_use:
		$UseController.item_used.connect(_inject_conflict)
	_start.call_deferred()


func _at(id: StringName) -> ConditionData:
	var condition := ConditionData.new()
	condition.condition_type = ConditionData.Type.STATE_IS
	condition.state_id = id
	return condition


func _has(id: StringName) -> ConditionData:
	var condition := ConditionData.new()
	condition.condition_type = ConditionData.Type.FLAG_IS
	condition.flag_id = id
	condition.expected_flag_value = true
	return condition


func _define(id: StringName, condition: ConditionData, repeatable := false) -> void:
	var definition := ProgressionEventData.new()
	definition.event_id = id
	definition.condition = condition
	definition.repeatable = repeatable
	events.events.append(definition)


func _movie(id: StringName) -> CutsceneData:
	var action := CutsceneAction.new()
	action.duration = 1.5
	var step := CutsceneStep.new()
	step.actions.append(action)
	var movie := CutsceneData.new()
	movie.cutscene_id = id
	movie.steps.append(step)
	return movie


func _start() -> void:
	assert(inventory.is_empty() and not pickup.is_acquired() and door.is_available())
	assert(not events.is_event_running() and events.get_event_completion_count(&"open") == 0)
	assert(events.get_event_status(&"unlock") == ProgressionController.Status.IDLE)
	assert(state.is_state(&"opening") and not talk_gate.allows() and not pickup_gate.allows())
	assert(not state.get_flag(&"revealed") and not state.get_flag(&"acquired") and not state.get_flag(&"unlocked"))
	assert(not events.can_trigger_event(&"reveal"))
	var invalid := coordinator.request_dialogue(&"probe", REVEAL, &"unknown")
	assert(not invalid and not state.has_flag(&"unknown"))
	var rejected := coordinator.request_dialogue(&"probe", DialogueData.new())
	assert(not rejected and not events.is_event_running())
	assert(not state.can_apply_effect(&"revealed", &"completed"))
	$Talk.interaction_enabled = false
	var started := coordinator.request_cutscene(&"open", _movie(&"arrival"), &"exploration")
	assert(started and state.is_state(&"opening") and events.is_event_running())
	assert(not $Player.is_movement_enabled() and not $Player/InteractionDetector.is_interaction_enabled())
	assert(not $InventoryController.is_inventory_open())
	if fail_opening:
		# Real dependency loss after acceptance, isolated to this test instance.
		$CameraController.queue_free()


func _talk(_actor: Node2D) -> void:
	if not is_instance_valid(coordinator):
		return
	var seen := state.get_flag(&"revealed")
	var id: StringName = &"repeat" if seen else &"reveal"
	if not coordinator.request_dialogue(id, REPEAT if seen else REVEAL, &"" if seen else &"revealed"):
		return
	assert(state.get_flag(&"revealed") == seen)
	assert(not $Player.is_movement_enabled() and not $Player/InteractionDetector.is_interaction_enabled())
	assert(not $InventoryController.is_inventory_open())
	if _old_result.is_valid():
		_old_result.call(&"signal_reveal", &"")
	for link in $DialogueController.dialogue_finished.get_connections():
		var callback: Callable = link.callable
		if callback.get_object() == coordinator:
			callback.call(&"unrelated", &"")
			if not seen:
				_old_result = callback
	assert(events.get_active_event_id() == id)
	if remove_coordinator_during_dialogue:
		coordinator.queue_free()
	elif interrupt_first_dialogue:
		interrupt_first_dialogue = false
		$CutsceneController.start_cutscene(_movie(&"interrupt"))
		assert(not events.is_event_running() and not state.get_flag(&"revealed"))


func _flag_changed(id: StringName, _previous: bool, value: bool) -> void:
	if id == &"unlocked" and value:
		_unlock_count += 1
		assert(_unlock_count == 1 and state.is_state(&"closing"))


func _completed(id: StringName, _token: int) -> void:
	match id:
		&"open":
			assert(state.is_state(&"exploration") and talk_gate.allows(false))
			assert(not $Talk.can_interact($Player))
			$Talk.interaction_enabled = true
			assert(not pickup_gate.allows())
		&"reveal":
			assert(state.get_flag(&"revealed") and pickup_gate.allows(false))
			_old_result.call(&"signal_reveal", &"")
			_check_reveal.call_deferred()
		&"repeat":
			assert(events.get_event_completion_count(id) >= 1)
		&"collect":
			assert(pickup.is_acquired() and inventory.has_item(&"test_key") and state.get_flag(&"acquired"))
			assert(not $Key/Interactable.can_interact($Player))
			_check_duplicate.call_deferred()
		&"unlock":
			assert(not inventory.has_item(&"test_key") and state.get_flag(&"acquired"))
			assert(_unlock_count == 1 and state.is_state(&"closing"))
			assert(not $InventoryController.is_inventory_open())
			_close.call_deferred()
		&"close":
			assert(state.is_state(&"completed") and not talk_gate.allows(false))
			assert(events.get_event_completion_count(&"unlock") == 1 and _unlock_count == 1)
			assert(pickup_gate.allows(false) and not $Key/Interactable.can_interact($Player))
			print("[Integration] A-D completed")
			if reload_on_completion:
				get_tree().reload_current_scene.call_deferred()


func _check_reveal() -> void:
	assert(not events.can_trigger_event(&"reveal") and events.can_trigger_event(&"repeat"))


func _check_duplicate() -> void:
	var duplicate := pickup.grants.grant_item(pickup.item)
	assert(not duplicate and events.get_event_completion_count(&"collect") == 1)


func _close() -> void:
	var started := coordinator.request_cutscene(&"close", _movie(&"departure"), &"completed")
	assert(started and state.is_state(&"closing"))


func _check_feedback(id: StringName) -> void:
	if id != &"use_failure":
		return
	assert(state.is_state(&"exploration") and not state.get_flag(&"unlocked"))
	assert(inventory.has_item(&"test_key") and state.get_flag(&"acquired"))
	assert(not events.is_event_running() and events.get_event_completion_count(&"unlock") == 0)
	assert(not $Player.is_movement_enabled() and not $Player/InteractionDetector.is_interaction_enabled())


# Force a competing writer only after the real controller committed consumption.
func _inject_conflict(target_id: StringName, item: ItemData, result: ItemUseResult) -> void:
	assert(target_id == &"door" and item == pickup.item and result.success and result.consume_item)
	assert(not inventory.has_item(item.item_id) and events.get_active_event_id() == &"unlock")
	var moved := state.transition_to(&"closing")
	assert(moved)


func _check_conflict() -> void:
	assert(not events.is_event_running() and not events.has_event_completed(&"unlock"))
	assert(state.get_flag(&"acquired") and not state.get_flag(&"unlocked") and _unlock_count == 0)
	assert(pickup.is_acquired() and not inventory.has_item(&"test_key") and not door.is_available())
	assert(events.can_trigger_event(&"unlock"))
	# A valid alternative request must still be blocked by the coordinator.
	var retry := coordinator.request_dialogue(&"unlock", REPEAT)
	assert(not retry and events.get_event_status(&"unlock") == ProgressionController.Status.FAILED)
	print("[Integration] Conflict contained, no retry or rollback")


func _failed(id: StringName, _token: int, reason: String) -> void:
	print("[Integration] ", id, " failed: ", reason)
	if id == &"unlock" and conflict_after_use:
		_check_conflict.call_deferred()
	if id == &"reveal":
		assert(not state.get_flag(&"revealed") and not events.is_event_running())
	if id == &"open":
		assert(state.is_state(&"opening") and not events.is_event_running())
