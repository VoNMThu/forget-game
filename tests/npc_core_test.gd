extends Node2D

@export var seated_sequence := false

const Pose = NPCController.Posture
const Face = NPCController.FacingDirection

@onready var left: NPCController = $WorldObjects/StandingNPC
@onready var right: NPCController = $WorldObjects/SittingNPC
@onready var player: CharacterBody2D = $WorldObjects/Player
@onready var _left_start := left.global_position
@onready var _right_start := right.global_position

const Motion = ScriptedActorMovement.Outcome
var _left_job: ScriptedActorMovement
var _seat_command := 0
var _check_stationary := true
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
	$WorldObjects/TestDesk/Interactable.set_interaction_enabled(false)
	$Director.cutscene_started.connect(_allow_scripted_changes)
	$Checks.travel_started.connect(_allow_scripted_changes.bind(&"test"))
	_check_requests()
	if seated_sequence:
		_check_stationary = false
		left.set_facing_direction(Face.UP)
		_seat_command = KEY_9
		$Checks.enable_sequence()
	print("[NPCCoreTest] Startup checks finished. Verify collisions and depth manually.")


func _on_posture(previous: int, current: int) -> void:
	assert(left.get_posture() == current)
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
	if _check_stationary:
		assert(left.global_position == _left_start and right.global_position == _right_start)
	if _seat_command != 0:
		var before := left.global_position
		var was_sitting := left.is_sitting()
		var sit := _seat_command == KEY_9
		_seat_command = 0
		var accepted := left.try_sit($WorldObjects/TestDesk) if sit else left.try_stand()
		if seated_sequence and sit and not accepted:
			push_error("Seated test setup failed. Check StandPoint and SeatPoint occupancy.")
		if accepted:
			assert(left.is_sitting() == sit and left.velocity == Vector2.ZERO)
			assert(left.global_position == ($WorldObjects/TestDesk/SeatPoint.global_position if sit else _left_start))
			if sit:
				var denied := left.move_along([$Points/West])
				assert(denied.outcome == Motion.REJECTED)
		else:
			assert(left.global_position == before and left.is_sitting() == was_sitting)
		print("[NPC] Seat transition accepted=", accepted, " sitting=", left.is_sitting())


func _unhandled_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.keycode != KEY_R and (not is_instance_valid(right) or $Dialogue.blocks_inventory() or $Director.is_cutscene_active()):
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
		KEY_5:
			_run(left, [$Points/West])
		KEY_6:
			_run(left, [$Points/North, $Points/East, $Points/South])
		KEY_7:
			_run(left, [$Points/South])
		KEY_8:
			_run(left, [$Points/West])
			_run(right, [$Points/Far])
		KEY_9, KEY_0:
			_check_stationary = false
			_seat_command = event.keycode
		KEY_C:
			if _left_job != null:
				_left_job.stop()
		KEY_X:
			var temporary := Marker2D.new()
			add_child(temporary)
			temporary.global_position = $Points/West.global_position
			_run(left, [temporary])
			temporary.queue_free()
		KEY_N:
			_run(left, [$Points/North, $Points/East, $Points/South, $Points/Occupied])
		KEY_B:
			_run(left, [$Points/BeyondWall])
		KEY_R:
			get_tree().reload_current_scene.call_deferred()


func _toggle(npc: NPCController) -> void:
	npc.set_posture(Pose.STANDING if npc.is_sitting() else Pose.SITTING)


func _check_requests() -> void:
	var settings := CutsceneAction.new()
	assert(settings.speed < player.get("movement_speed"))
	var seated := right.move_along([$Points/Far])
	var missing := left.move_along([null])
	var empty := left.move_along([])
	assert(seated.outcome == Motion.REJECTED and missing.outcome == Motion.REJECTED and empty.outcome == Motion.REJECTED)
	var invalid := ScriptedActorMovement.new()
	invalid.actor = left
	invalid.route.append($Points/West)
	settings.speed = 0.0
	var accepted := invalid.start(settings)
	assert(not accepted and not ScriptedActorMovement.busy(left))
	var first := left.move_along([$Points/West])
	var second := left.move_along([$Points/North])
	assert(first.outcome == Motion.RUNNING and second.outcome == Motion.REJECTED)
	var terminal_count := [0]
	first.finished.connect(_ended.bind(left, $Points/West, terminal_count))
	first.stop()
	first.stop()
	assert(terminal_count[0] == 1)
	assert(first.outcome == Motion.CANCELLED and not ScriptedActorMovement.busy(left))


func _run(npc: NPCController, points: Array[Marker2D]) -> void:
	var job := npc.move_along(points)
	if job.outcome == Motion.REJECTED:
		print("[NPC] Rejected ", npc.name, " ", job.failure)
		return
	_check_stationary = false
	if npc == left:
		_left_job = job
	job.finished.connect(_ended.bind(npc, points.back(), [0]))
	print("[NPC] Accepted ", npc.name, " points=", points.size())


func _ended(result: int, reason: String, npc: NPCController, destination: Variant, count: Array) -> void:
	count[0] += 1
	assert(count[0] == 1)
	if is_instance_valid(npc):
		assert(npc.velocity == Vector2.ZERO and not ScriptedActorMovement.busy(npc))
		if result == Motion.COMPLETED:
			var tolerance := npc.movement_settings.tolerance if npc.movement_settings != null else 2.0
			assert(is_instance_valid(destination) and npc.global_position.distance_to(destination.global_position) <= tolerance)
	print("[NPC] ", Motion.keys()[result], " ", reason)


func _allow_scripted_changes(_id: StringName) -> void:
	_check_stationary = false
