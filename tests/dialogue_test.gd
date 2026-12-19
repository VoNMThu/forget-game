extends Node2D

@export var conversation: DialogueData
@export var paper: DialogueData

@onready var _controller: DialogueController = $DialogueController


func _ready() -> void:
	$Conversation.interacted.connect(_start.bind(conversation))
	$Paper.interacted.connect(_start.bind(paper))
	_controller.choice_selected.connect(_report)


func _start(_interactor: Node2D, data: DialogueData) -> void:
	_controller.start_dialogue(data)


func _report(_dialogue_id: StringName, choice_id: StringName) -> void:
	print("Selected choice: ", choice_id)
