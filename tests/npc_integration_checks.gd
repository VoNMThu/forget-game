extends Node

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
	if not state.initialize(CONFIG) or not events.initialize():
		push_error("NPC test configuration failed")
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
	assert(_speaker.get_facing_direction() == expected_direction)
	print("[NPC test] Facing ", _expected, " -> ", expected_direction)


func _ended(id: StringName, _choice: StringName = &"") -> void:
	if _speaker == null or id != (LEFT_TEXT.dialogue_id if _speaker == left else RIGHT_TEXT.dialogue_id):
		return
	assert(_speaker.get_facing_direction() == _expected)
	print("[NPC test] Final facing ", _expected)
	_speaker = null


func _movie_started(_id: StringName) -> void:
	assert(not _movie_open)
	_movie_open = true


func _movie_ended(id: StringName, reason: String = "") -> void:
	assert(_movie_open and not director.is_cutscene_active())
	_movie_open = false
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
	var accepted := director.start_cutscene(movie)
	if not accepted:
		print("[NPC test] Rejected ", id, " ", director.last_error)
	if reject:
		assert(not accepted)


func _unhandled_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo or director.is_cutscene_active():
		return
	if _speaker != null:
		match event.keycode:
			KEY_I:
				_play(&"interrupt", [_action(K.FACE_DIRECTION, &"left"), _action(K.DIALOGUE)])
			KEY_U:
				var current := _speaker.get_facing_direction()
				dialogue.dialogue_finished.emit(&"unrelated", &"")
				assert(_speaker.get_facing_direction() == current)
			KEY_O:
				_expected = _speaker.get_facing_direction()
				_speaker.set_facing_direction(_expected)
		return
	if dialogue.blocks_inventory():
		return
	match event.keycode:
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
			_play(&"conflict", [_action(K.MOVE_ACTOR, &"left", &"west"), _action(K.FACE_DIRECTION, &"left")], true, true)
		KEY_H:
			_play(&"invalid", [_action(K.MOVE_ACTOR, &"missing", &"west")], false, true)
