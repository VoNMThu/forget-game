extends Node2D

@export var examples: Array[CutsceneData] = []

@onready var _controller: CutsceneController = $CutsceneController


func _ready() -> void:
	$Actor.set_movement_enabled(false)
	_controller.cutscene_started.connect(func(id: StringName): print("Started ", id))
	_controller.step_started.connect(func(index: int): print("Step started ", index))
	_controller.step_finished.connect(func(index: int): print("Step finished ", index))
	_controller.cutscene_finished.connect(func(id: StringName): print("Finished ", id))
	_controller.cutscene_failed.connect(_failed)
	for i in examples.size():
		var station := $Stations.get_child(i)
		station.get_node("Interactable").interacted.connect(_trigger.bind(examples[i]))


func _trigger(_actor: Node2D, data: CutsceneData) -> void:
	if not _controller.start_cutscene(data):
		print("Rejected ", _controller.last_error)


func _failed(id: StringName, reason: String) -> void:
	print("Failed ", id, " - ", reason)
