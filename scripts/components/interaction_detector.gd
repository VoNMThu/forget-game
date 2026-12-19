extends Node2D

const INTERACTABLE = preload("res://scripts/components/interactable.gd")
const INTERACT_ACTION: StringName = &"interact"
const INTERACTABLE_MASK: int = 1 << 1

signal target_changed(previous_target: INTERACTABLE, current_target: INTERACTABLE)

@export_range(1.0, 512.0, 1.0, "or_greater") var interaction_radius: float = 48.0:
	set(value):
		interaction_radius = maxf(value, 1.0)
		_reach.radius = interaction_radius
@export_flags_2d_physics var obstruction_mask: int = 1

var _reach := CircleShape2D.new()
var _query := PhysicsShapeQueryParameters2D.new()
var _current_target: INTERACTABLE
var _interaction_enabled: bool = true
var _key_held: bool = false
var _pending_interactions: int = 0

@onready var _interactor: Node2D = get_parent()
@onready var _prompt: Node2D = $InteractionPrompt


func _ready() -> void:
	_reach.radius = interaction_radius
	_query.shape = _reach
	_query.collision_mask = INTERACTABLE_MASK
	_query.collide_with_areas = true
	_query.collide_with_bodies = false


func _input(event: InputEvent) -> void:
	# Observe release even if a UI Control consumes it.
	if event.is_action_released(INTERACT_ACTION):
		_key_held = false


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(INTERACT_ACTION) and not _key_held:
		_key_held = true
		try_interact()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_key_held = false
		_pending_interactions = 0


func _physics_process(_delta: float) -> void:
	if not _interaction_enabled:
		return

	_set_current_target(_select_target())
	var requests: int = _pending_interactions
	for index in range(requests):
		if _pending_interactions == 0:
			break
		_pending_interactions -= 1
		if index > 0:
			_set_current_target(_select_target())
		var target := get_current_target()
		if target != null:
			target.interact(_interactor)


func get_current_target() -> INTERACTABLE:
	if is_instance_valid(_current_target) and _current_target.can_interact(_interactor):
		return _current_target
	return null


func set_interaction_enabled(enabled: bool) -> void:
	_interaction_enabled = enabled
	if not enabled:
		_pending_interactions = 0
		if is_node_ready():
			_set_current_target(null)


func is_interaction_enabled() -> bool:
	return _interaction_enabled


## Revalidates and attempts one interaction on the next physics tick.
func try_interact() -> void:
	if _interaction_enabled:
		_pending_interactions += 1


## Physics tick only. Never changes the world prompt or activation queue.
func query_target(eligible: Callable) -> INTERACTABLE:
	if not eligible.is_valid() or not is_inside_tree() or not is_instance_valid(_interactor):
		return null
	return _select_target(eligible)


func _select_target(eligible: Callable = Callable()) -> INTERACTABLE:
	var origin: Vector2 = _interactor.global_position
	var space: PhysicsDirectSpaceState2D = get_world_2d().direct_space_state
	var selected: INTERACTABLE
	var selected_distance: float = INF
	var visited: Dictionary = {}
	for result in _get_nearby_areas(space, origin):
		var candidate := result.get("collider") as INTERACTABLE
		if not is_instance_valid(candidate) or visited.has(candidate) or not candidate.can_interact(_interactor):
			continue
		visited[candidate] = true
		if eligible.is_valid() and not eligible.call(candidate):
			continue
		var distance := _nearest_clear_distance(space, origin, candidate)
		if distance < INF and _is_preferred(candidate, distance, selected, selected_distance):
			selected = candidate
			selected_distance = distance
	return selected


func _nearest_clear_distance(space: PhysicsDirectSpaceState2D, origin: Vector2, target: INTERACTABLE) -> float:
	var nearest: float = INF
	var reach_squared: float = interaction_radius * interaction_radius
	for point in target.get_interaction_positions():
		var distance: float = origin.distance_squared_to(point)
		if distance <= reach_squared and distance < nearest and _is_clear(space, origin, point, target):
			nearest = distance
	return nearest


func _get_nearby_areas(space: PhysicsDirectSpaceState2D, origin: Vector2) -> Array[Dictionary]:
	_query.transform = Transform2D(0.0, origin)
	var capacity: int = 32
	var results := space.intersect_shape(_query, capacity)
	while results.size() == capacity:
		capacity *= 2
		results = space.intersect_shape(_query, capacity)
	return results


func _is_preferred(candidate: INTERACTABLE, distance: float, selected: INTERACTABLE, selected_distance: float) -> bool:
	if selected == null:
		return true
	if not is_equal_approx(distance, selected_distance):
		return distance < selected_distance
	if candidate == _current_target or selected == _current_target:
		return candidate == _current_target
	if candidate.interaction_id != selected.interaction_id:
		return String(candidate.interaction_id) < String(selected.interaction_id)
	return String(candidate.get_path()) < String(selected.get_path())


func _is_clear(space: PhysicsDirectSpaceState2D, origin: Vector2, point: Vector2, target: INTERACTABLE) -> bool:
	if origin == point:
		return true
	var ray := PhysicsRayQueryParameters2D.create(origin, point, obstruction_mask)
	ray.collide_with_areas = false
	ray.hit_from_inside = true
	var excluded: Array[RID] = []
	var player_body := _interactor as CollisionObject2D
	if player_body != null:
		excluded.append(player_body.get_rid())
	if is_instance_valid(target.obstruction_body):
		excluded.append(target.obstruction_body.get_rid())
	ray.exclude = excluded
	return space.intersect_ray(ray).is_empty()


func _set_current_target(target: INTERACTABLE) -> void:
	var previous := _current_target if is_instance_valid(_current_target) else null
	if previous == target:
		_update_prompt(target)
		return
	if previous != null:
		previous.availability_changed.disconnect(_on_target_availability_changed)
		previous.tree_exiting.disconnect(_on_target_exiting)
	_current_target = target
	if target != null:
		target.availability_changed.connect(_on_target_availability_changed)
		target.tree_exiting.connect(_on_target_exiting)
	_update_prompt(target)
	target_changed.emit(previous, target)


func _update_prompt(target: INTERACTABLE) -> void:
	if target == null:
		_prompt.hide()
	else:
		_prompt.global_position = target.get_prompt_position()
		_prompt.show()


func _on_target_availability_changed(enabled: bool) -> void:
	if not enabled:
		_set_current_target(null)


func _on_target_exiting() -> void:
	_set_current_target(null)
