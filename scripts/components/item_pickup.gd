class_name ItemPickup
extends Node2D

const Interactable = preload("res://scripts/components/interactable.gd")

@export var grants: ItemGrantController
@export var item: ItemData
@export var feedback: DialogueData
## Only assign a removable visual. Leave empty for furniture.
@export var pickup_visual: CanvasItem
@export var obstruction_body: CollisionObject2D
@export var acquisition_enabled := true:
	set(value):
		acquisition_enabled = value
		if is_node_ready():
			_sync_availability()

@onready var _target: Interactable = $Interactable

## Optional synchronous reservation returns a completion callback or rejects.
var reserve_pickup: Callable
var _acquired := false


func _ready() -> void:
	_target.interaction_id = StringName(name)
	_target.obstruction_body = obstruction_body
	_target.interacted.connect(_on_interacted)
	_sync_availability()


func is_acquired() -> bool:
	return _acquired


func _sync_availability() -> void:
	if is_instance_valid(_target):
		_target.set_interaction_enabled(acquisition_enabled and not _acquired)


func _on_interacted(interactor: Node2D) -> void:
	if _acquired or not acquisition_enabled or not is_instance_valid(grants):
		return
	var requested := item
	var finish := Callable()
	if not reserve_pickup.is_null():
		if not reserve_pickup.is_valid():
			return
		finish = reserve_pickup.call(self)
		if not finish.is_valid():
			return
	var added := false
	if is_instance_valid(grants) and requested == item and not _acquired and acquisition_enabled \
			and is_instance_valid(_target) and _target.can_interact(interactor) and _target.meets_gate(true):
		added = grants.grant_from_source(item, feedback, _commit_pickup)
	if finish.is_valid():
		finish.call(added and _acquired)


func _commit_pickup() -> void:
	_acquired = true
	_sync_availability()
	if not is_instance_valid(pickup_visual) or pickup_visual is CollisionObject2D:
		return
	if pickup_visual != self and not pickup_visual.is_ancestor_of(self):
		pickup_visual.hide()
