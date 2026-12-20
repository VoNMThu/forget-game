class_name CutsceneController
extends Node

signal cutscene_started(cutscene_id: StringName)
signal step_started(step_index: int)
signal step_finished(step_index: int)
signal cutscene_finished(cutscene_id: StringName)
signal cutscene_failed(cutscene_id: StringName, reason: String)

const PlayerScript = preload("res://scenes/characters/player.gd")
const DetectorScript = preload("res://scripts/components/interaction_detector.gd")
const CameraScript = preload("res://scripts/components/camera_controller.gd")
const K = CutsceneAction.Kind
const DIRECTIONS := [Vector2.DOWN, Vector2.LEFT, Vector2.UP, Vector2.RIGHT]

enum Phase { IDLE, ENTER, PLAY, EXIT, CLEANUP }

class Job:
	var action: CutsceneAction
	var elapsed := 0.0
	var opacity := 0.0
	var movement: ScriptedActorMovement


@export var dialogue: DialogueController
@export var camera: CameraScript
## Relative to this controller.
@export var bindings: Dictionary[StringName, NodePath] = {}
@export var automatic: CutsceneData

@onready var _ui: CutsceneUI = $CutsceneUI

var _phase := Phase.IDLE
var _data: CutsceneData
var _scene: CutsceneBindings
var _jobs: Array[Job] = []
var _step := 0
var _next := 0
var _time := 0.0
var _movement_before := false
var _interaction_before := false
var _player: PlayerScript
var _detector: DetectorScript
var _expected: StringName
var _generation := 0
var _automatic_pending := false
var last_error := ""


func _ready() -> void:
	if automatic != null:
		_automatic_pending = true
		_start_automatic.call_deferred()


func _start_automatic() -> void:
	_automatic_pending = false
	if is_inside_tree() and automatic != null:
		start_cutscene(automatic)


func is_cutscene_active() -> bool:
	return _automatic_pending or _phase != Phase.IDLE


func _available(node: Variant) -> bool:
	return is_instance_valid(node) and node.is_inside_tree() and node.is_node_ready() and not node.is_queued_for_deletion()


func _reject(reason: String) -> bool:
	last_error = reason
	return false


func start_cutscene(data: CutsceneData) -> bool:
	if is_cutscene_active():
		return _reject("Cutscene already running")
	if not _available(self) or not _available(dialogue) or not _available(camera) or not _available(_ui):
		return _reject("Controller dependencies unavailable")
	if not _available(dialogue.player) or not _available(dialogue.detector):
		return _reject("Input dependencies unavailable")
	var scene := CutsceneBindings.new(self, bindings)
	var error := scene.validate(data, camera, dialogue.player)
	if not error.is_empty():
		return _reject(error)
	for node in [dialogue, dialogue.player, dialogue.detector, camera, _ui]:
		if not scene.required.has(node):
			scene.required.append(node)
	for node in scene.required:
		if not _available(node):
			return _reject("Binding unavailable")
	if not dialogue.reserve_for_cutscene(self):
		return _reject("Dialogue unavailable")

	last_error = ""
	_generation += 1
	_data = data
	_scene = scene
	_phase = Phase.ENTER
	_player = dialogue.player
	_detector = dialogue.detector
	_movement_before = dialogue.prior_movement_enabled()
	_interaction_before = dialogue.prior_interaction_enabled()
	for node in scene.required:
		node.tree_exiting.connect(_lost_dependency)
	dialogue.dialogue_finished.connect(_dialogue_done)
	# Publish ENTER and watch dependencies before invoking any close listeners.
	dialogue.begin_cutscene(self, _ui.bar_height)
	if _scene != scene:
		return false
	_ui.begin(data.steps[0].actions[0].kind == K.FADE_IN)
	_player.set_movement_enabled(false)
	_detector.set_interaction_enabled(false)
	if _scene == scene:
		cutscene_started.emit(data.cutscene_id)
	return true


func _physics_process(delta: float) -> void:
	if _phase == Phase.IDLE or _phase == Phase.CLEANUP:
		return
	for node in _scene.required:
		if not _available(node):
			_lost_dependency()
			return
	if _phase == Phase.PLAY:
		_play(delta)
		return
	_time += delta
	var entering := _phase == Phase.ENTER
	var duration := _ui.enter_duration if entering else _ui.exit_duration
	var progress := minf(_time / duration, 1.0) if duration > 0.0 else 1.0
	_ui.set_bars(progress if entering else 1.0 - progress)
	if progress >= 1.0:
		_time = 0.0
		if entering:
			_phase = Phase.PLAY
		else:
			_close("")


func _play(delta: float) -> void:
	var generation := _generation
	var step := _data.steps[_step]
	if _next == 0:
		step_started.emit(_step)
		if generation != _generation:
			return
	if _jobs.is_empty():
		for i in range(_next, step.actions.size()):
			var job := Job.new()
			job.action = step.actions[i]
			_jobs.append(job)
			_next += 1
			_launch(job)
			if generation != _generation:
				return
			if step.execution_mode == CutsceneStep.Mode.SEQUENTIAL:
				break

	# Launch the entire batch before retiring even instantaneous actions.
	for i in range(_jobs.size() - 1, -1, -1):
		var done := _tick(_jobs[i], delta)
		if generation != _generation:
			return
		if done:
			_jobs.remove_at(i)
	if not _jobs.is_empty() or _next < step.actions.size():
		return
	step_finished.emit(_step)
	if generation != _generation:
		return
	_next = 0
	_step += 1
	if _step == _data.steps.size():
		_phase = Phase.EXIT


func _launch(job: Job) -> void:
	var action := job.action
	var target := _scene.nodes.get(action.target_id) as Node2D
	match action.kind:
		K.DIALOGUE:
			_expected = action.dialogue.dialogue_id
			if not dialogue.start_dialogue(action.dialogue, self):
				_close("Dialogue failed to start")
		K.MOVE_ACTOR:
			job.movement = ScriptedActorMovement.new()
			job.movement.actor = target as CharacterBody2D
			for id in action.waypoint_ids:
				job.movement.route.append(_scene.nodes[id] as Marker2D)
			job.movement.route.append(_scene.nodes[action.destination_id] as Marker2D)
			if not job.movement.start(action):
				_close(job.movement.failure)
		K.SIT_ACTOR, K.STAND_ACTOR:
			var npc := target as NPCController
			if not _available(npc):
				_close("Seating actor unavailable")
				return
			var sit := action.kind == K.SIT_ACTOR
			var accepted := npc.try_sit(_scene.nodes[action.seat_id] as Node2D) if sit else npc.try_stand()
			if not accepted:
				_close("Posture transition failed for %s" % action.target_id)
		K.FACE_DIRECTION:
			if target is CharacterBody2D and ScriptedActorMovement.busy(target):
				_close("Facing actor busy")
				return
			target.call(&"set_scripted_facing", DIRECTIONS[action.facing])
		K.FADE_IN, K.FADE_OUT:
			job.opacity = _ui.fade.color.a
		K.SHOW_TEXT:
			_ui.show_text(action.text)
		K.HIDE_TEXT:
			_ui.hide_text()
		K.SHOW_NODE, K.HIDE_NODE:
			var visual := _scene.nodes[action.target_id] as CanvasItem
			visual.visible = action.kind == K.SHOW_NODE
		K.CAMERA_FOCUS:
			camera.focus_on(target.global_position)
		K.CAMERA_FIXED:
			camera.focus_on(camera.global_position)
		K.CAMERA_FOLLOW:
			camera.set_follow_target(target)


func _tick(job: Job, delta: float) -> bool:
	var action := job.action
	job.elapsed += delta
	match action.kind:
		K.WAIT:
			return job.elapsed >= action.duration
		K.DIALOGUE:
			if _expected != &"" and not dialogue.is_dialogue_active():
				_close("Dialogue interrupted")
			return _expected == &""
		K.MOVE_ACTOR:
			var done := job.movement.tick(delta)
			if not job.movement.failure.is_empty():
				_close(job.movement.failure)
			return done
		K.FADE_IN, K.FADE_OUT:
			var end := 1.0 if action.kind == K.FADE_OUT else 0.0
			var t := minf(job.elapsed / action.duration, 1.0) if action.duration > 0.0 else 1.0
			_ui.fade.color.a = lerpf(job.opacity, end, t)
			return t >= 1.0
		K.SHOW_TEXT:
			return not _ui.waiting
	return true


func _dialogue_done(id: StringName, _choice: StringName) -> void:
	if id == _expected:
		_expected = &""


func _lost_dependency() -> void:
	_close("Required scene node removed")


func _exit_tree() -> void:
	_close("Controller removed")


func _close(reason: String) -> void:
	if _phase == Phase.IDLE or _phase == Phase.CLEANUP:
		return
	_phase = Phase.CLEANUP
	_generation += 1
	var id := _data.cutscene_id
	for node in _scene.required:
		if is_instance_valid(node) and node.tree_exiting.is_connected(_lost_dependency):
			node.tree_exiting.disconnect(_lost_dependency)
	for job in _jobs:
		if job.movement != null:
			job.movement.stop()
	_jobs.clear()
	if is_instance_valid(dialogue) and dialogue.dialogue_finished.is_connected(_dialogue_done):
		dialogue.dialogue_finished.disconnect(_dialogue_done)
	if is_instance_valid(_ui):
		_ui.restore()
	if is_instance_valid(dialogue):
		dialogue.release_cutscene(self)
	# CLEANUP still blocks inventory until both flags are restored.
	if is_instance_valid(_player):
		_player.set_movement_enabled(_movement_before)
	if is_instance_valid(_detector):
		_detector.set_interaction_enabled(_interaction_before)
	_expected = &""
	_player = null
	_detector = null
	_scene = null
	_data = null
	_step = 0
	_next = 0
	_time = 0.0
	last_error = reason
	_phase = Phase.IDLE
	if reason.is_empty():
		cutscene_finished.emit(id)
	else:
		cutscene_failed.emit(id, reason)
