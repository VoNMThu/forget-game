extends Node2D

const Pose = NPCController.Posture
const Face = NPCController.FacingDirection

@onready var left: NPCController = $WorldObjects/StandingNPC
@onready var right: NPCController = $WorldObjects/SittingNPC
@onready var player: CharacterBody2D = $WorldObjects/Player
@onready var _left_start := left.global_position
@onready var _right_start := right.global_position

var _poses: Array[Vector2i] = []
var _turns: Array[Vector2i] = []


func _ready() -> void:
	assert($WorldObjects.y_sort_enabled and left.z_index == player.z_index and right.z_index == player.z_index)
	assert(left.get_posture() == Pose.STANDING and left.get_facing_direction() == Face.DOWN)
	assert(right.is_sitting() and right.get_facing_direction() == Face.LEFT)
	assert(right.get_node("VisualRoot/Sitting").visible)
	assert(left.interaction_point.global_position == _left_start)
	left.posture_changed.connect(_on_posture)
	left.facing_changed.connect(_on_facing)
	var feet: CollisionShape2D = left.get_node("CollisionShape2D")
	var shape := feet.shape as CircleShape2D
	assert(shape != null and shape.radius == 10.0 and feet.position == Vector2.ZERO)
	assert(left.motion_mode == CharacterBody2D.MOTION_MODE_FLOATING)
	assert((player.collision_mask & left.collision_layer) != 0)
	left.set_posture(Pose.SITTING)
	left.set_posture(Pose.SITTING)
	left.set_posture(-1)
	left.set_posture(2)
	assert(left.is_sitting() and _poses.size() == 1)
	assert(not feet.disabled and feet.shape == shape and left.global_position == _left_start)
	left.set_posture(Pose.STANDING)
	assert(_poses == [Vector2i(Pose.STANDING, Pose.SITTING), Vector2i(Pose.SITTING, Pose.STANDING)])
	assert(not feet.disabled and feet.shape == shape and left.global_position == _left_start)
	for direction in [Face.LEFT, Face.UP, Face.RIGHT, Face.DOWN]:
		_expect_turn(direction)
	left.set_facing_direction(-1)
	left.set_facing_direction(4)
	left.set_facing_direction(Face.DOWN)
	assert(_turns.size() == 4 and left.get_facing_direction() == Face.DOWN)
	_aim(Vector2.UP, Face.UP)
	_aim(Vector2.LEFT, Face.LEFT)
	_aim(Vector2.DOWN, Face.DOWN)
	_aim(Vector2.RIGHT, Face.RIGHT)
	_aim(Vector2(-8, 8), Face.LEFT)
	_aim(Vector2(8, -8), Face.RIGHT)
	_aim(Vector2(2, -9), Face.UP)
	_aim(Vector2(-9, 2), Face.LEFT)
	var count := _turns.size()
	_aim(Vector2.ZERO, Face.LEFT)
	assert(_turns.size() == count)
	_expect_turn(Face.DOWN)
	assert(right.is_sitting() and right.get_facing_direction() == Face.LEFT)
	assert(right.global_position == _right_start)
	print("[NPCCoreTest] Startup checks finished. Verify collisions and depth manually.")


func _on_posture(previous: int, current: int) -> void:
	assert(left.get_posture() == current and left.global_position == _left_start)
	assert(left.get_node("VisualRoot/Sitting").visible == left.is_sitting())
	assert(left.get_node("VisualRoot/Standing").visible != left.is_sitting())
	assert(not left.get_node("CollisionShape2D").disabled)
	_poses.append(Vector2i(previous, current))


func _on_facing(previous: int, current: int) -> void:
	assert(left.get_facing_direction() == current and previous != current)
	_turns.append(Vector2i(previous, current))


func _expect_turn(direction: int) -> void:
	var previous := left.get_facing_direction()
	var count := _turns.size()
	left.set_facing_direction(direction)
	assert(_turns.size() == count + 1 and _turns.back() == Vector2i(previous, direction))


func _aim(offset: Vector2, expected: int) -> void:
	left.face_towards(_left_start + offset)
	assert(left.get_facing_direction() == expected)


func _physics_process(_delta: float) -> void:
	# Only the test harness monitors immobility during the manual collision pass.
	assert(left.global_position == _left_start and right.global_position == _right_start)


func _unhandled_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	match event.keycode:
		KEY_1:
			_toggle(left)
		KEY_2:
			_toggle(right)
		KEY_3:
			left.set_facing_direction((left.get_facing_direction() + 1) % Face.values().size())
		KEY_4:
			left.face_towards(player.global_position)


func _toggle(npc: NPCController) -> void:
	npc.set_posture(Pose.STANDING if npc.is_sitting() else Pose.SITTING)
