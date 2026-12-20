extends Node

signal travel_started

const K = CutsceneAction.Kind
const LEFT_TEXT = preload("res://data/dialogue/test/npc_left.tres")
const RIGHT_TEXT = preload("res://data/dialogue/test/npc_right.tres")
const MOVIE_TEXT = preload("res://data/dialogue/test/npc_movie.tres")
const CONFIG = preload("res://data/progression/test/progression_core_data.tres")

@onready var left: NPCController = $"../WorldObjects/StandingNPC"
@onready var right: NPCController = $"../WorldObjects/SittingNPC"
@onready var talk: NPCInteraction = left.get_node("InteractionPoint/Talk")
@onready var other: NPCInteraction = right.get_node("InteractionPoint/Talk")
@onready var dialogue: DialogueController = $"../Dialogue"
@onready var director: CutsceneController = $"../Director"
@onready var events: ProgressionController = $"../Events"
@onready var state: SceneProgressionState = $"../State"
var _before: Dictionary = {}
var _speaker: NPCController
var _expected := -1
var _movie_open := false
var _sequence := false
var _turn_revision := 0
var _during := 0
var _override := false
var _moving_turn := false
var _westbound: ScriptedActorMovement
var _movement_before := true
var _interaction_before := true
var _removed := false
var _shrink_reach := false
var _departure_results := 0
@onready var coordinator: SceneProgressionCoordinator = $"../Coordinator"


func _ready() -> void:
	director.bindings = {
		&"left": ^"../WorldObjects/StandingNPC", &"right": ^"../WorldObjects/SittingNPC",
		&"desk": ^"../WorldObjects/TestDesk", &"north": ^"../Points/North",
		&"east": ^"../Points/East", &"south": ^"../Points/South",
		&"west": ^"../Points/West", &"far": ^"../Points/Far"
	}
	var definition := ProgressionEventData.new()
	definition.event_id = &"conversation"
	definition.condition = ConditionData.new()
	definition.repeatable = true
	events.events.append(definition)
	var greeting := ProgressionEventData.new()
	greeting.event_id = &"greeting"
	greeting.condition = ConditionData.new()
	events.events.append(greeting)
	var departure := ProgressionEventData.new()
	departure.event_id = &"departure"
	departure.condition = ConditionData.new()
	departure.condition.condition_type = ConditionData.Type.FLAG_IS
	departure.condition.flag_id = &"visited"
	departure.condition.expected_flag_value = true
	events.events.append(departure)
	if not state.initialize(CONFIG) or not events.initialize():
		push_error("NPC test configuration failed")
		return
	events.event_started.connect(_change_reach)
	events.event_completed.connect(_progressed)
	events.event_failed.connect(_failed)
	var gate := ProgressionGate.new()
	add_child(gate)
	var enabled := ConditionData.new()
	enabled.condition_type = ConditionData.Type.FLAG_IS
	enabled.flag_id = &"available"
	enabled.expected_flag_value = true
	if not gate.initialize(talk, state, enabled):
		push_error("NPC test gate setup failed")
		return
	talk.dialogue = dialogue
	talk.data = LEFT_TEXT
	talk.interaction_id = &"left"
	other.dialogue = dialogue
	other.data = RIGHT_TEXT
	other.interaction_id = &"right"
	other.coordinator = $"../Coordinator"
	other.event_id = definition.event_id
	other.flag = &"visited"
	# Sample before the detector consumes queued E in the physics tick.
	process_physics_priority = -10
	dialogue.dialogue_started.connect(_started)
	dialogue.dialogue_finished.connect(_ended)
	dialogue.dialogue_interrupted.connect(_ended)
	director.cutscene_started.connect(_movie_started)
	director.cutscene_failed.connect(_movie_ended)
	director.cutscene_finished.connect(_movie_ended)
	talk.interacted.connect(_after_attempt)


func _physics_process(_delta: float) -> void:
	if _removed:
		return
	if _speaker == left and _westbound != null and not _moving_turn and left.get_facing_revision() != _turn_revision:
		_moving_turn = true
		print("[NPC test] Movement owns facing. Finish dialogue now.")
	if _speaker != null and not _override:
		assert(_speaker.get_facing_direction() == _during)
	if ScriptedActorMovement.busy(left):
		assert(not talk.can_interact(dialogue.player))
	if not dialogue.is_dialogue_active():
		_before[left] = left.get_facing_direction()
		_before[right] = right.get_facing_direction()


func _after_attempt(_player: Node2D) -> void:
	if talk.data != LEFT_TEXT:
		assert(not dialogue.is_dialogue_active() and left.get_facing_direction() == _before[left])
		print("[NPC test] Rejected start restored facing")
		talk.data = LEFT_TEXT


func _started(id: StringName) -> void:
	if id == MOVIE_TEXT.dialogue_id:
		assert(_speaker == null and director.is_cutscene_active())
		return
	_speaker = left if id == LEFT_TEXT.dialogue_id else right
	_expected = _before[_speaker]
	if _speaker == right:
		assert(events.get_active_event_id() == &"conversation")
	assert(not dialogue.player.is_movement_enabled() and not dialogue.detector.is_interaction_enabled())
	var offset := dialogue.player.global_position - _speaker.global_position
	var expected_direction := NPCController.FacingDirection.LEFT if offset.x < 0 else NPCController.FacingDirection.RIGHT
	if absf(offset.y) > absf(offset.x):
		expected_direction = NPCController.FacingDirection.UP if offset.y < 0 else NPCController.FacingDirection.DOWN
	_during = expected_direction
	_override = false
	_moving_turn = false
	_turn_revision = _speaker.get_facing_revision()
	if _sequence and _speaker == left:
		assert(left.is_sitting())
		assert(events.get_active_event_id() == &"greeting")
	assert(_speaker.get_facing_direction() == expected_direction)
	print("[NPC test] Facing ", _expected, " -> ", expected_direction)


func _ended(id: StringName, _choice: StringName = &"") -> void:
	if _speaker == null or id != (LEFT_TEXT.dialogue_id if _speaker == left else RIGHT_TEXT.dialogue_id):
		return
	if _moving_turn:
		assert(_speaker.get_facing_direction() == NPCController.FacingDirection.LEFT)
		_expected = NPCController.FacingDirection.LEFT
	elif not _override:
		assert(_speaker.get_facing_revision() == _turn_revision + 1)
	assert(_speaker.get_facing_direction() == _expected)
	print("[NPC test] Final facing ", _expected)
	_speaker = null
	_westbound = null


func _movie_started(_id: StringName) -> void:
	assert(not _movie_open)
	_movie_open = true
	assert(not dialogue.player.is_movement_enabled() and not dialogue.detector.is_interaction_enabled())


func _movie_ended(id: StringName, reason: String = "") -> void:
	assert(_movie_open and not director.is_cutscene_active())
	_movie_open = false
	assert(dialogue.player.is_movement_enabled() == _movement_before)
	assert(dialogue.detector.is_interaction_enabled() == _interaction_before)
	if _removed:
		assert(not reason.is_empty() and left.velocity == Vector2.ZERO and not dialogue.is_dialogue_active())
	if reason.is_empty() and id in [&"sequence", &"interrupt"]:
		assert(left.get_facing_direction() == NPCController.FacingDirection.RIGHT)
	if id == &"blocked":
		assert(not reason.is_empty() and left.velocity == Vector2.ZERO and not dialogue.is_dialogue_active())
	print("[NPC test] ", id, " finished ", reason)


func _action(kind: CutsceneAction.Kind, actor: StringName = &"", destination: StringName = &"") -> CutsceneAction:
	var action := CutsceneAction.new()
	action.kind = kind
	action.target_id = actor
	action.destination_id = destination
	action.seat_id = &"desk"
	action.facing = CutsceneAction.Facing.RIGHT
	action.dialogue = MOVIE_TEXT
	return action


func _play(id: StringName, actions: Array[CutsceneAction], parallel := false, reject := false) -> void:
	var movie := CutsceneData.new()
	movie.cutscene_id = id
	var step := CutsceneStep.new()
	step.actions = actions
	if parallel:
		step.execution_mode = CutsceneStep.Mode.PARALLEL
	movie.steps.append(step)
	if _speaker == null:
		_capture_permissions()
	else:
		_movement_before = dialogue.prior_movement_enabled()
		_interaction_before = dialogue.prior_interaction_enabled()
	var accepted := director.start_cutscene(movie)
	if not accepted:
		print("[NPC test] Rejected ", id, " ", director.last_error)
	if reject:
		assert(not accepted)


func _unhandled_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo or _removed:
		return
	if director.is_cutscene_active():
		if event.keycode == KEY_DELETE and ScriptedActorMovement.busy(right):
			_removed = true
			right.queue_free()
		return
	if _speaker != null:
		match event.keycode:
			KEY_I:
				_play(&"interrupt", [_action(K.FACE_DIRECTION, &"left"), _action(K.DIALOGUE)])
			KEY_U:
				var current := _speaker.get_facing_direction()
				dialogue.dialogue_finished.emit(&"unrelated", &"")
				assert(_speaker.get_facing_direction() == current)
			KEY_K:
				if _speaker == left and not left.is_sitting() and not _sequence and not _override and left.global_position == Vector2(480, 360):
					var travel := left.move_along([$"../Points/West"])
					if travel.outcome == ScriptedActorMovement.Outcome.RUNNING:
						_override = true
						travel_started.emit()
						_westbound = travel
			KEY_O:
				_override = true
				_expected = _speaker.get_facing_direction()
				_speaker.set_facing_direction(_expected)
		return
	if dialogue.blocks_inventory():
		return
	match event.keycode:
		KEY_Q:
			_shrink_reach = true
			print("[NPC test] Next right conversation will lose reach during event_started")
		KEY_Z:
			state.set_flag(&"available", not state.get_flag(&"available"))
			print("[NPC test] Gate open ", state.get_flag(&"available"))
		KEY_V:
			talk.set_interaction_enabled(not talk.interaction_enabled)
			print("[NPC test] Target enabled ", talk.interaction_enabled)
		KEY_M:
			dialogue.player.set_movement_enabled(not dialogue.player.is_movement_enabled())
		KEY_L:
			dialogue.detector.set_interaction_enabled(not dialogue.detector.is_interaction_enabled())
		KEY_J:
			talk.data = DialogueData.new()
		KEY_T:
			_play(&"seat", [_action(K.SIT_ACTOR, &"left"), _action(K.DIALOGUE)], true)
		KEY_Y:
			var move := _action(K.MOVE_ACTOR, &"left", &"south")
			move.waypoint_ids = [&"north", &"east"]
			_play(&"sequence", [_action(K.STAND_ACTOR, &"left"), move, _action(K.FACE_DIRECTION, &"left"), _action(K.DIALOGUE)])
		KEY_P:
			var actions: Array[CutsceneAction] = [_action(K.MOVE_ACTOR, &"left", &"west"), _action(K.DIALOGUE)]
			if not right.is_sitting():
				actions.append(_action(K.MOVE_ACTOR, &"right", &"far"))
			_play(&"parallel", actions, true)
		KEY_F:
			_play(&"blocked", [_action(K.MOVE_ACTOR, &"left", &"south"), _action(K.DIALOGUE)], true)
		KEY_G:
			_play(&"two_moves", [_action(K.MOVE_ACTOR, &"left", &"west"), _action(K.MOVE_ACTOR, &"left", &"north")], true, true)
			_play(&"move_sit", [_action(K.MOVE_ACTOR, &"left", &"west"), _action(K.SIT_ACTOR, &"left")], true, true)
			_play(&"sit_stand", [_action(K.SIT_ACTOR, &"left"), _action(K.STAND_ACTOR, &"left")], true, true)
			_play(&"conflict", [_action(K.MOVE_ACTOR, &"left", &"west"), _action(K.FACE_DIRECTION, &"left")], true, true)
		KEY_H:
			var bad := _action(K.SIT_ACTOR, &"left")
			bad.seat_id = &"north"
			_play(&"bad_seat", [bad], false, true)
			_play(&"invalid", [_action(K.MOVE_ACTOR, &"missing", &"west")], false, true)


func enable_sequence() -> void:
	_sequence = true
	talk.coordinator = coordinator
	talk.event_id = &"greeting"
	talk.flag = &"visited"
	other.flag = &""


func _capture_permissions() -> void:
	_movement_before = dialogue.player.is_movement_enabled()
	_interaction_before = dialogue.detector.is_interaction_enabled()


func _progressed(id: StringName, _token: int) -> void:
	if id == &"greeting":
		assert(_sequence and state.get_flag(&"visited") and not dialogue.is_dialogue_active())
		assert(left.is_sitting() and left.get_facing_direction() == _expected)
		talk.set_interaction_enabled(false)
		_depart.call_deferred()
	elif id == &"departure":
		_departure_results += 1
		assert(_departure_results == 1 and events.get_event_completion_count(id) == 1)
		assert(state.is_state(&"north") and not director.is_cutscene_active())
		assert(not left.is_sitting() and not dialogue.is_dialogue_active())
		assert(left.velocity == Vector2.ZERO and not ScriptedActorMovement.busy(left))
		assert(left.global_position.distance_to($"../Points/South".global_position) <= 2.0)
		assert(left.get_facing_direction() == NPCController.FacingDirection.DOWN)
		print("[NPC test] Departure completed once")


func _failed(id: StringName, _token: int, reason: String) -> void:
	if id != &"departure":
		return
	_departure_results += 1
	assert(_departure_results == 1 and not events.has_event_completed(id))
	assert(state.is_state(&"start") and not events.is_event_running())
	assert(not director.is_cutscene_active() and not dialogue.is_dialogue_active())
	assert(left.velocity == Vector2.ZERO)
	if left.is_sitting():
		assert(left.global_position == $"../WorldObjects/TestDesk/SeatPoint".global_position)
	print("[NPC test] Departure failed without completion: ", reason)


func _depart() -> void:
	if not is_inside_tree() or is_queued_for_deletion():
		return
	_capture_permissions()
	var stand := CutsceneStep.new()
	stand.actions.append(_action(K.STAND_ACTOR, &"left"))
	var move := _action(K.MOVE_ACTOR, &"left", &"south")
	move.waypoint_ids = [&"north", &"east"]
	var parallel := CutsceneStep.new()
	parallel.execution_mode = CutsceneStep.Mode.PARALLEL
	parallel.actions = [move, _action(K.DIALOGUE)]
	var movie := CutsceneData.new()
	movie.cutscene_id = &"departure_movie"
	movie.steps = [stand, parallel]
	var accepted := coordinator.request_cutscene(&"departure", movie, &"north")
	assert(accepted and events.get_active_event_id() == &"departure")
	assert(state.is_state(&"start"))


func _change_reach(id: StringName, _token: int) -> void:
	if id != &"conversation" or not _shrink_reach:
		return
	_shrink_reach = false
	var radius := dialogue.detector.interaction_radius
	dialogue.detector.interaction_radius = 1.0
	_verify_rejection.call_deferred(radius, right.get_facing_revision())


func _verify_rejection(radius: float, revision: int) -> void:
	dialogue.detector.interaction_radius = radius
	assert(not dialogue.is_dialogue_active() and right.get_facing_revision() == revision)
	assert(events.get_event_status(&"conversation") == ProgressionController.Status.FAILED)
	print("[NPC test] Range loss rejected without turning")
