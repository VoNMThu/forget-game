class_name NPCController
extends CharacterBody2D

enum Posture { STANDING, SITTING }
enum FacingDirection { DOWN, LEFT, UP, RIGHT }

signal posture_changed(previous_posture: int, current_posture: int)
signal facing_changed(previous_direction: int, current_direction: int)

const STANDING_HEIGHT := 48.0
const SITTING_HEIGHT := 32.0
const PROMPT_GAP := 8.0

@export var posture: Posture = Posture.STANDING:
	set(value):
		if value == posture or not Posture.values().has(value):
			return
		var previous := posture
		posture = value
		if is_node_ready():
			_refresh_visuals()
		posture_changed.emit(previous, posture)

@export var facing_direction: FacingDirection = FacingDirection.DOWN:
	set(value):
		if value == facing_direction or not FacingDirection.values().has(value):
			return
		var previous := facing_direction
		facing_direction = value
		if is_node_ready():
			_refresh_visuals()
		facing_changed.emit(previous, facing_direction)

@onready var interaction_point: Marker2D = $InteractionPoint
@onready var prompt_point: Marker2D = $PromptPoint


func _ready() -> void:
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
