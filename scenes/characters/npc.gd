class_name NPCController
extends CharacterBody2D

enum Posture { STANDING, SITTING }
enum FacingDirection { DOWN, LEFT, UP, RIGHT }

signal posture_changed(previous_posture: int, current_posture: int)
signal facing_changed(previous_direction: int, current_direction: int)

const STANDING_HEIGHT := 48.0
const SITTING_HEIGHT := 32.0
const PROMPT_GAP := 8.0
# Existing StudentDesk places StandPoint exactly 72 px west of SeatPoint.
const SEAT_OFFSET := Vector2(72, 0)
const ALIGNMENT_TOLERANCE := 2.0

@export var movement_settings: CutsceneAction
var _driven_job: ScriptedActorMovement
var _seat: Node2D
var _anchored := false
var _facing_revision := 0

@export var posture: Posture = Posture.STANDING:
	set(value):
		if (_anchored and value == Posture.STANDING) or ScriptedActorMovement.busy(self):
			return
		if value == posture or not Posture.values().has(value):
			return
		var previous := posture
		posture = value
		if is_node_ready():
			_refresh_visuals()
		posture_changed.emit(previous, posture)

@export var facing_direction: FacingDirection = FacingDirection.DOWN:
	set(value):
		if not FacingDirection.values().has(value):
			return
		# Even an explicit command in the current direction supersedes a temporary turn.
		_facing_revision += 1
		if value == facing_direction:
			return
		var previous := facing_direction
		facing_direction = value
		if is_node_ready():
			_refresh_visuals()
		facing_changed.emit(previous, facing_direction)

@onready var interaction_point: Marker2D = $InteractionPoint
@onready var prompt_point: Marker2D = $PromptPoint


func _ready() -> void:
	set_physics_process(false)
	_refresh_visuals()


func set_posture(value: int) -> void:
	if Posture.values().has(value):
		posture = value as Posture


func get_posture() -> Posture:
	return posture


func is_sitting() -> bool:
	return posture == Posture.SITTING


func set_facing_direction(value: int) -> void:
	if FacingDirection.values().has(value):
		facing_direction = value as FacingDirection


func get_facing_revision() -> int:
	return _facing_revision


func get_facing_direction() -> FacingDirection:
	return facing_direction


func face_towards(target_position: Vector2) -> void:
	set_scripted_facing(target_position - global_position)


## Existing scripted actors receive a direction vector, not a world position.
func set_scripted_facing(direction: Vector2) -> void:
	if not direction.is_finite() or direction.is_zero_approx():
		return
	# Match Player's horizontal preference on exact diagonals.
	if absf(direction.x) >= absf(direction.y):
		facing_direction = FacingDirection.LEFT if direction.x < 0.0 else FacingDirection.RIGHT
	else:
		facing_direction = FacingDirection.UP if direction.y < 0.0 else FacingDirection.DOWN


func _refresh_visuals() -> void:
	var height := SITTING_HEIGHT if is_sitting() else STANDING_HEIGHT
	$VisualRoot/Standing.visible = not is_sitting()
	$VisualRoot/Sitting.visible = is_sitting()
	$VisualRoot/FacingIndicator.position.y = -height * 0.5
	$VisualRoot/FacingIndicator.rotation = facing_direction * PI / 2.0
	prompt_point.position.y = -height - PROMPT_GAP
	# The chair footprint ends 3 px below SeatPoint. Keep its collision in LOS.
	interaction_point.position.y = 5.0 if _anchored else 0.0


## Each request returns its own handle, including rejected attempts.
func move_along(points: Array[Marker2D]) -> ScriptedActorMovement:
	var job := ScriptedActorMovement.new()
	job.actor = self
	job.route.assign(points)
	var settings := movement_settings if movement_settings != null else CutsceneAction.new()
	if job.start(settings):
		_driven_job = job
		job.finished.connect(_release_driver.bind(job), CONNECT_ONE_SHOT)
		set_physics_process(true)
	return job


func _exit_tree() -> void:
	if _driven_job != null:
		_driven_job.stop()


func _physics_process(delta: float) -> void:
	if _driven_job != null:
		_driven_job.tick(delta)


func _release_driver(_result: int, _reason: String, job: ScriptedActorMovement) -> void:
	if job == _driven_job:
		_driven_job = null
		set_physics_process(false)


## Explicit local alignment only. Invoke during a physics tick.
func try_sit(desk: Node2D) -> bool:
	if is_sitting() or _anchored:
		return false
	return _align(desk, true)


func try_stand() -> bool:
	if not _anchored or not is_sitting() or not is_instance_valid(_seat):
		return false
	return _align(_seat, false)


func _align(desk: Node2D, sitting: bool) -> bool:
	if not Engine.is_in_physics_frame() or not is_inside_tree() or is_queued_for_deletion() or ScriptedActorMovement.busy(self):
		return false
	if not is_instance_valid(desk) or not desk.is_inside_tree() or desk.is_queued_for_deletion() or desk.get_world_2d() != get_world_2d():
		return false
	var chair := desk.get_node_or_null("Chair") as StaticBody2D
	var seat := desk.get_node_or_null("SeatPoint") as Marker2D
	var stand := desk.get_node_or_null("StandPoint") as Marker2D
	if not chair or not seat or not stand or seat.is_queued_for_deletion() or stand.is_queued_for_deletion() or chair.is_queued_for_deletion():
		return false
	if not chair.global_position.is_equal_approx(seat.global_position) or not (seat.global_position - stand.global_position).is_equal_approx(SEAT_OFFSET):
		return false
	var origin := stand.global_position if sitting else seat.global_position
	var destination := seat.global_position if sitting else stand.global_position
	if not origin.is_finite() or not destination.is_finite() or global_position.distance_to(origin) > ALIGNMENT_TOLERANCE:
		return false
	var feet: CollisionShape2D = $CollisionShape2D
	if feet.disabled or feet.shape == null:
		return false
	var space := get_world_2d().direct_space_state
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = feet.shape
	query.transform = feet.global_transform
	query.collision_mask = collision_mask
	query.exclude = [get_rid(), chair.get_rid()]
	# cast_motion ignores initial overlaps. Inspect both endpoints separately.
	if not space.intersect_shape(query, 1).is_empty():
		return false
	var travel := destination - global_position
	query.motion = travel
	var sweep := space.cast_motion(query)
	if sweep.is_empty() or sweep[0] < 1.0:
		return false
	query.motion = Vector2.ZERO
	query.transform = feet.global_transform.translated(travel)
	if not sitting:
		query.exclude = [get_rid()]
	if not space.intersect_shape(query, 1).is_empty():
		return false
	global_position = destination
	velocity = Vector2.ZERO
	_seat = desk if sitting else null
	_anchored = sitting
	posture = Posture.SITTING if sitting else Posture.STANDING
	return true
