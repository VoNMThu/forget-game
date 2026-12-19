class_name ItemUseResult
extends RefCounted

var success := false
var consume_item := false
var feedback: DialogueData


func _init(accepted: bool, consume: bool, message: DialogueData = null) -> void:
	success = accepted
	consume_item = accepted and consume
	feedback = message
