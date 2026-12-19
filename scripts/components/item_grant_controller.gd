class_name ItemGrantController
extends Node

signal item_granted(item: ItemData)
signal feedback_failed(item: ItemData, reason: String)

@export var inventory: InventoryComponent
@export var dialogue: DialogueController
@export var cutscene: CutsceneController

var _granting := false


func grant_item(item: ItemData, feedback: DialogueData = null) -> bool:
	return _grant(item, feedback, Callable())


func grant_from_source(item: ItemData, feedback: DialogueData, commit_source: Callable) -> bool:
	if not commit_source.is_valid():
		return false
	return _grant(item, feedback, commit_source)


func _available(node: Node) -> bool:
	return is_instance_valid(node) and node.is_inside_tree() and node.is_node_ready() and not node.is_queued_for_deletion()


func _grant(item: ItemData, feedback: DialogueData, commit_source: Callable) -> bool:
	if _granting or not _available(self) or not _available(inventory):
		return false
	if item == null or String(item.item_id).strip_edges().is_empty() or inventory.has_item(item.item_id):
		return false

	var presenter := dialogue
	if feedback != null:
		if not _available(presenter) or not _available(cutscene):
			return false
		if cutscene.dialogue != presenter or cutscene.is_cutscene_active():
			return false
		if not presenter.reserve_dialogue(self, feedback):
			return false

	# Inventory signals run synchronously. Keep the guard through all callbacks.
	_granting = true
	var added := inventory.add_item(item)
	if added:
		if commit_source.is_valid():
			commit_source.call()
		item_granted.emit(item)

	if feedback != null:
		var reserved := is_instance_valid(presenter) and presenter.release_dialogue_reservation(self)
		if added:
			if not reserved or not _available(self) or not _available(cutscene) or cutscene.is_cutscene_active():
				feedback_failed.emit(item, "Dialogue reservation lost after acquisition")
			elif not presenter.start_dialogue(feedback):
				feedback_failed.emit(item, "Pickup dialogue could not start")
	_granting = false
	return added
