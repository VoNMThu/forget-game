extends CharacterBody2D

enum FacingDirection { DOWN, LEFT, UP, RIGHT }

@export var movement_speed: float = 160.0

var facing_direction: FacingDirection = FacingDirection.DOWN
var _movement_enabled: bool = true

@onready var _facing_indicator: Polygon2D = $VisualRoot/FacingIndicator


func _ready() -> void:
	_update_facing_indicator()


func _physics_process(_delta: float) -> void:
	if not _movement_enabled:
		return

	var direction: Vector2 = Input.get_vector(&"move_left", &"move_right", &"move_up", &"move_down")
	if direction != Vector2.ZERO:
		_update_facing(direction)

	velocity = direction * movement_speed
	move_and_slide()


func set_movement_enabled(enabled: bool) -> void:
	_movement_enabled = enabled
	if not enabled:
		velocity = Vector2.ZERO


func is_movement_enabled() -> bool:
	return _movement_enabled


func _update_facing(direction: Vector2) -> void:
	if direction.x != 0.0:
		facing_direction = FacingDirection.LEFT if direction.x < 0.0 else FacingDirection.RIGHT
	else:
		facing_direction = FacingDirection.UP if direction.y < 0.0 else FacingDirection.DOWN
	_update_facing_indicator()


func _update_facing_indicator() -> void:
	# The down-facing triangle turns clockwise through the enum order.
	_facing_indicator.rotation = facing_direction * PI / 2.0


func set_scripted_facing(direction: Vector2) -> void:
	if direction != Vector2.ZERO:
		_update_facing(direction)
