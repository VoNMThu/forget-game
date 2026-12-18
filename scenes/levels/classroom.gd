extends Node2D

const INTERACTABLE = preload("res://scripts/components/interactable.gd")

@export var debug_log_interactions: bool = false


func _ready() -> void:
	if not OS.is_debug_build():
		return
	for object in $WorldObjects.get_children():
		var target := object.get_node_or_null("Interactable") as INTERACTABLE
		if target != null:
			target.interacted.connect(_on_interacted.bind(target))


func _on_interacted(_interactor: Node2D, target: INTERACTABLE) -> void:
	if debug_log_interactions:
		print("[Interaction] ", target.interaction_id)
