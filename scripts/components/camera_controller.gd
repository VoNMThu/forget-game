extends Camera2D

enum CameraMode { FIXED, FOLLOW }

@export_group("Startup")
## FIXED starts at this node's authored Transform > Position, in parent coordinates.
@export var initial_mode: CameraMode = CameraMode.FIXED
## Assign a Node2D in the same scene when starting in FOLLOW.
@export var initial_follow_target: Node2D

@export_group("Room Limits")
## World-space bounds. A rectangle with no area leaves the camera unbounded.
@export var room_bounds: Rect2:
	set(value):
		room_bounds = value.abs()
		_apply_room_limits()

var _mode: CameraMode = CameraMode.FIXED
var _follow_target: WeakRef


func _ready() -> void:
	_apply_room_limits()
	set_process(false)
	if initial_mode == CameraMode.FOLLOW:
		set_follow_target(initial_follow_target)
	reset_smoothing()
	force_update_scroll()


func _process(_delta: float) -> void:
	var target := get_follow_target()
	if target == null:
		# The camera node still holds the last valid world-space focus.
		focus_on(global_position)
		return

	global_position = target.global_position


func focus_on(world_position: Vector2) -> void:
	_mode = CameraMode.FIXED
	_follow_target = null
	set_process(false)
	global_position = world_position


## Accepts a Node2D. Variant lets this method safely reject an already-freed reference.
func set_follow_target(target: Variant) -> void:
	var node: Node2D
	if typeof(target) == TYPE_OBJECT and is_instance_valid(target):
		node = target as Node2D
	if not _can_follow(node):
		focus_on(global_position)
		return

	_mode = CameraMode.FOLLOW
	_follow_target = weakref(node)
	global_position = node.global_position
	set_process(true)


func set_room_bounds(bounds: Rect2) -> void:
	room_bounds = bounds


func get_camera_mode() -> CameraMode:
	return _mode


func get_follow_target() -> Node2D:
	if _follow_target == null:
		return null
	var target := _follow_target.get_ref() as Node2D
	return target if _can_follow(target) else null


func _can_follow(target: Node2D) -> bool:
	return (
		target != null
		and target != self
		and target.is_inside_tree()
		and not target.is_queued_for_deletion()
	)


func _apply_room_limits() -> void:
	limit_enabled = room_bounds.has_area()
	if not limit_enabled:
		return

	# Camera2D limits use integer world coordinates.
	limit_left = ceili(room_bounds.position.x)
	limit_top = ceili(room_bounds.position.y)
	limit_right = maxi(limit_left, floori(room_bounds.end.x))
	limit_bottom = maxi(limit_top, floori(room_bounds.end.y))
