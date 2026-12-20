extends Area2D

## Cached for detector queries, checked again on E. A lost gate fails closed.
var eligibility: Callable

signal interacted(interactor: Node2D)
signal availability_changed(enabled: bool)

@export var interaction_enabled: bool = true:
	set(enabled):
		if interaction_enabled == enabled:
			return
		interaction_enabled = enabled
		availability_changed.emit(enabled)
@export var interaction_id: StringName = &""
## The scene origin is the interaction point, in parent-local coordinates.
## Offset from that point to the bottom center of the prompt.
@export var prompt_offset: Vector2 = Vector2(0, -32)
## Only this target-owned body is excluded from the obstruction test.
@export var obstruction_body: CollisionObject2D
## Additional local approach points share the same interaction ID and prompt.
@export var approach_offsets: PackedVector2Array


func _ready() -> void:
	var point_shape: Shape2D = $CollisionShape2D.shape
	for offset in approach_offsets:
		var point := CollisionShape2D.new()
		point.shape = point_shape
		point.position = offset
		add_child(point)


func interact(interactor: Node2D) -> void:
	if can_interact(interactor) and meets_gate(true):
		interacted.emit(interactor)


func can_interact(interactor: Node2D) -> bool:
	return interaction_enabled and meets_gate(false) and is_inside_tree() and not is_queued_for_deletion() and is_instance_valid(interactor)


func meets_gate(refresh: bool) -> bool:
	return eligibility.is_null() or (eligibility.is_valid() and eligibility.call(refresh))


func set_interaction_enabled(enabled: bool) -> void:
	interaction_enabled = enabled


func get_interaction_position() -> Vector2:
	return global_position


func get_interaction_positions() -> PackedVector2Array:
	var positions := PackedVector2Array([get_interaction_position()])
	for offset in approach_offsets:
		positions.append(to_global(offset))
	return positions


func get_prompt_position() -> Vector2:
	return to_global(prompt_offset)
