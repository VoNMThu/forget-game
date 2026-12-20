class_name DialogueController
extends Node

signal dialogue_interrupted(dialogue_id: StringName)
signal dialogue_started(dialogue_id: StringName)
signal line_changed(line_index: int)
signal choice_selected(dialogue_id: StringName, choice_id: StringName)
signal dialogue_finished(dialogue_id: StringName, selected_choice_id: StringName)

const PlayerScript = preload("res://scenes/characters/player.gd")
const Detector = preload("res://scripts/components/interaction_detector.gd")

enum State { IDLE, TYPING, WAITING_FOR_ADVANCE, WAITING_FOR_CHOICE }

@export var player: PlayerScript
@export var detector: Detector
@export_range(1, 200, 1, "or_greater") var characters_per_second := 35.0

@onready var _ui: DialogueUI = $DialogueUI

var _state := State.IDLE
var _data: DialogueData
var _line := 0
var _choice := 0
var _revealed := 0.0
var _length := 0
var _movement_before: bool
var _interaction_before: bool
var _closing := false
var _director: Node
var _resume_inventory: Callable
var _on_closed: Callable
var _inventory_close: Callable
var _pending_dialogue: Node
var _last_modal_end := -1


func blocks_inventory() -> bool:
	return is_instance_valid(_pending_dialogue) or _closing or is_dialogue_active() or is_instance_valid(_director) or _inventory_close.is_valid()


func accepts_inventory_tab(frame: int) -> bool:
	return not blocks_inventory() and frame > _last_modal_end


func owns_inventory(owner_close: Callable) -> bool:
	return _inventory_close == owner_close and not _closing and not is_dialogue_active() \
		and not is_instance_valid(_director) and not is_instance_valid(_pending_dialogue)


func reserve_inventory(close_for_handoff: Callable) -> bool:
	if blocks_inventory() or not close_for_handoff.is_valid():
		return false
	_inventory_close = close_for_handoff
	_movement_before = player.is_movement_enabled()
	_interaction_before = detector.is_interaction_enabled()
	return true


func release_inventory(close_for_handoff: Callable) -> bool:
	if _inventory_close != close_for_handoff:
		return false
	_inventory_close = Callable()
	_resume_inventory = Callable()
	return not is_dialogue_active() and not is_instance_valid(_director)


# A higher priority owner inherits the original flags, never the temporary lock.
func prior_movement_enabled() -> bool:
	if _inventory_close.is_valid() or is_dialogue_active():
		return _movement_before
	return player.is_movement_enabled()


func prior_interaction_enabled() -> bool:
	if _inventory_close.is_valid() or is_dialogue_active():
		return _interaction_before
	return detector.is_interaction_enabled()


func _take_inventory() -> void:
	var close := _inventory_close
	_inventory_close = Callable()
	if close.is_valid():
		close.call()


func is_dialogue_active() -> bool:
	return _state != State.IDLE


func reserve_for_cutscene(director: Node) -> bool:
	if not is_instance_valid(director) or _closing or is_instance_valid(_director):
		return false
	if not is_instance_valid(_ui) or not _ui.is_node_ready() or not _ui.is_inside_tree() or _ui.is_queued_for_deletion():
		return false
	_pending_dialogue = null
	_director = director
	return true


func begin_cutscene(director: Node, inset: float) -> void:
	if director != _director:
		return
	_abort()
	_take_inventory()
	if director == _director and is_instance_valid(_ui):
		_ui.set_cinematic_inset(inset)


func release_cutscene(director: Node) -> void:
	if director != _director or director == null:
		return
	_abort()
	if is_instance_valid(_ui):
		_ui.set_cinematic_inset(0.0)
	_last_modal_end = Engine.get_process_frames()
	_director = null


## Reserve only for the synchronous commit preceding a dialogue.
func reserve_dialogue(requester: Node, data: DialogueData) -> bool:
	if not is_instance_valid(requester) or not _can_start_dialogue(data, null):
		return false
	_pending_dialogue = requester
	return true


func release_dialogue_reservation(requester: Node) -> bool:
	if not is_instance_valid(requester) or _pending_dialogue != requester:
		return false
	_pending_dialogue = null
	return true


func _can_start_dialogue(data: DialogueData, director: Node) -> bool:
	if is_instance_valid(_pending_dialogue):
		return false
	if director != _director:
		return false
	if _closing or is_dialogue_active() or data == null or not data.is_valid():
		return false
	for dependency in [self, player, detector, _ui]:
		if not is_instance_valid(dependency) or not dependency.is_inside_tree():
			return false
		if not dependency.is_node_ready() or dependency.is_queued_for_deletion():
			return false
	return true


func start_dialogue(data: DialogueData, director: Node = null, on_closed: Callable = Callable()) -> bool:
	return _start(data, director, Callable(), on_closed)


func start_inventory_feedback(data: DialogueData, owner_close: Callable, resume: Callable) -> bool:
	if not resume.is_valid() or owner_close != _inventory_close or not owner_close.is_valid():
		return false
	return _start(data, null, resume)


func _start(data: DialogueData, director: Node, resume: Callable, on_closed: Callable = Callable()) -> bool:
	if not _can_start_dialogue(data, director):
		return false
	_movement_before = prior_movement_enabled()
	_interaction_before = prior_interaction_enabled()
	_data = data
	_on_closed = on_closed
	_state = State.TYPING
	for dependency in [player, detector, _ui]:
		dependency.tree_exiting.connect(_abort)
	_resume_inventory = resume
	if not resume.is_valid():
		_take_inventory()
	if _data != data or director != _director:
		return false
	player.set_movement_enabled(false)
	detector.set_interaction_enabled(false)
	if _data != data or director != _director:
		return false
	_begin_line()
	dialogue_started.emit(data.dialogue_id)
	if is_dialogue_active():
		line_changed.emit(_line)
	return true


func _begin_line() -> void:
	_state = State.TYPING
	_revealed = 0.0
	_length = _ui.display_line(_data.lines[_line])


func _process(delta: float) -> void:
	if _state == State.TYPING:
		_revealed += delta * maxf(1.0, characters_per_second)
		_reveal(mini(int(_revealed), _length))


func _reveal(count: int) -> void:
	if count == _length:
		_state = State.WAITING_FOR_ADVANCE
	_ui.reveal(count, count == _length)


func _input(event: InputEvent) -> void:
	if not is_dialogue_active() or not event is InputEventKey:
		return
	var advance := event.is_action(&"dialogue_advance")
	var up := event.is_action(&"dialogue_choice_up")
	if not advance and not up and not event.is_action(&"dialogue_choice_down"):
		return
	get_viewport().set_input_as_handled()
	if event.is_echo() or not event.is_pressed():
		return
	if advance:
		_advance()
	elif _state == State.WAITING_FOR_CHOICE:
		_choice = clampi(_choice + (-1 if up else 1), 0, _data.choices.size() - 1)
		_ui.select(_choice)


func _advance() -> void:
	match _state:
		State.TYPING:
			_reveal(_length)
		State.WAITING_FOR_ADVANCE:
			if _line + 1 < _data.lines.size():
				_line += 1
				_begin_line()
				line_changed.emit(_line)
			elif not _data.choices.is_empty():
				_state = State.WAITING_FOR_CHOICE
				_ui.display_choices(_data.choices)
			else:
				_finish(&"")
		State.WAITING_FOR_CHOICE:
			_finish(_data.choices[_choice].choice_id)


func _finish(result: StringName) -> void:
	var id := _data.dialogue_id
	# Only this completed run may return to its suspended inventory.
	var resume := _resume_inventory
	_resume_inventory = Callable()
	_abort(true)
	# Keep both notifications together. A finished listener may start another run.
	_closing = true
	if result != &"":
		choice_selected.emit(id, result)
	_closing = false
	dialogue_finished.emit(id, result)
	if resume.is_valid() and _inventory_close.is_valid() and not is_dialogue_active():
		if is_instance_valid(_director) or is_instance_valid(_pending_dialogue):
			_inventory_close.call()
		else:
			resume.call()


func _exit_tree() -> void:
	_abort()


func _abort(completed: bool = false) -> void:
	if not is_dialogue_active():
		return
	_closing = true
	var aborted_id := _data.dialogue_id
	var cleanup := _on_closed
	_on_closed = Callable()
	_state = State.IDLE
	for dependency in [player, detector, _ui]:
		if is_instance_valid(dependency) and dependency.tree_exiting.is_connected(_abort):
			dependency.tree_exiting.disconnect(_abort)
	if is_instance_valid(_ui):
		_ui.reset()
	_data = null
	_line = 0
	_choice = 0
	_length = 0
	_revealed = 0.0
	_last_modal_end = Engine.get_process_frames()
	# A director owns the outer lock, including interrupted standalone dialogue.
	var interrupted := _resume_inventory.is_valid()
	_resume_inventory = Callable()
	if interrupted and _inventory_close.is_valid() and not is_instance_valid(_director):
		_inventory_close.call()
	elif not is_instance_valid(_director) and not _inventory_close.is_valid():
		if is_instance_valid(player):
			player.set_movement_enabled(_movement_before)
		if is_instance_valid(detector):
			detector.set_interaction_enabled(_interaction_before)
	# Execution-local cleanup runs once while new starts are still excluded.
	if cleanup.is_valid():
		cleanup.call()
	if not completed:
		dialogue_interrupted.emit(aborted_id)
	_closing = false
