class_name ItemUseTarget
extends "res://scripts/components/interactable.gd"

enum Consumption { ITEM_DEFAULT, ALWAYS, NEVER }

@export var accepted_ids: Array[StringName] = []
@export var one_time := true
@export var consumption: Consumption = Consumption.ITEM_DEFAULT
@export var dialogue: DialogueController
@export var before_use: DialogueData
@export var after_use: DialogueData
@export var success_feedback: DialogueData
@export var rejection_feedback: DialogueData

## Optional precommit check supplied by the owning scene.
var reserve_use: Callable
var _used := false
var _last_execution := -1


func _ready() -> void:
	super._ready()
	interacted.connect(_on_interacted)


func _on_interacted(_interactor: Node2D) -> void:
	var message := after_use if _used else before_use
	if message != null and is_instance_valid(dialogue):
		dialogue.start_dialogue(message)


func is_available() -> bool:
	return interaction_enabled and not (one_time and _used) and not String(interaction_id).strip_edges().is_empty()


## Override for additional puzzle conditions. This query must be side-effect free.
func accepts(item: ItemData) -> bool:
	return accepted_ids.has(item.item_id)


func evaluate(item: ItemData) -> ItemUseResult:
	if not is_available() or item == null or not item.can_use or not accepts(item):
		return ItemUseResult.new(false, false, rejection_feedback)
	var consume := item.consume_on_use
	if consumption != Consumption.ITEM_DEFAULT:
		consume = consumption == Consumption.ALWAYS
	return ItemUseResult.new(true, consume, success_feedback)


## Commit without invoking listeners. The controller publishes the effect after closing.
func commit_use() -> bool:
	var frame := Engine.get_physics_frames()
	if not is_available() or _last_execution == frame:
		return false
	_last_execution = frame
	_used = true
	return true


func can_interact(interactor: Node2D) -> bool:
	# A completed one-shot target can still describe its state on E.
	var can_describe := _used and after_use != null and is_instance_valid(dialogue)
	return (is_available() or can_describe) and super.can_interact(interactor)
