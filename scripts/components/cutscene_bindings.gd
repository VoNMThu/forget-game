class_name CutsceneBindings
extends RefCounted

const K = CutsceneAction.Kind

var nodes: Dictionary[StringName, Node] = {}
var required: Array[Node] = []
var _root: Node
var _paths: Dictionary[StringName, NodePath]


func _init(root: Node, paths: Dictionary[StringName, NodePath]) -> void:
	_root = root
	_paths = paths


func resolve(id: StringName) -> Node:
	if nodes.has(id):
		return nodes[id]
	if String(id).strip_edges().is_empty() or not _paths.has(id):
		return null
	var path := _paths[id]
	if path.is_empty() or path.is_absolute():
		return null
	var node := _root.get_node_or_null(path)
	if is_instance_valid(node):
		nodes[id] = node
		if not required.has(node):
			required.append(node)
	return node


func validate(data: CutsceneData, camera: Camera2D, player: CharacterBody2D) -> String:
	if data == null or String(data.cutscene_id).strip_edges().is_empty() or data.steps.is_empty():
		return "Missing cutscene ID or steps"
	# Predict only explicit posture changes. Occupancy is checked at execution.
	var seated: Dictionary = {}
	for step in data.steps:
		if step == null or step.actions.is_empty() or not CutsceneStep.Mode.values().has(step.execution_mode):
			return "Missing actions or invalid execution mode"
		var claims := {}
		for action in step.actions:
			if action == null or not K.values().has(action.kind):
				return "Missing or unknown action"
			if not is_finite(action.duration) or action.duration < 0.0:
				return "Invalid duration"
			var channel := ""
			match action.kind:
				K.DIALOGUE, K.SHOW_TEXT, K.HIDE_TEXT:
					channel = "presentation"
					if action.kind == K.DIALOGUE and (action.dialogue == null or not action.dialogue.is_valid()):
						return "Invalid dialogue"
					if action.kind == K.SHOW_TEXT and action.text.strip_edges().is_empty():
						return "Empty fullscreen text"
				K.FADE_IN, K.FADE_OUT:
					channel = "fade"
				K.CAMERA_FIXED, K.CAMERA_FOCUS, K.CAMERA_FOLLOW:
					channel = "camera"
					if action.kind != K.CAMERA_FIXED:
						var focus := resolve(action.target_id)
						if not focus is Node2D or focus == camera:
							return "Invalid camera target %s" % action.target_id
				K.SHOW_NODE, K.HIDE_NODE:
					var visual := resolve(action.target_id)
					if not visual is CanvasItem:
						return "Invalid visual %s" % action.target_id
					channel = "visibility:%s" % visual.get_instance_id()
				K.MOVE_ACTOR, K.FACE_DIRECTION, K.SIT_ACTOR, K.STAND_ACTOR:
					var actor := resolve(action.target_id)
					if not actor is CharacterBody2D or not actor.has_method(&"set_scripted_facing"):
						return "Invalid actor %s" % action.target_id
					if actor != player and actor.has_method(&"is_movement_enabled") and actor.call(&"is_movement_enabled"):
						return "Disable autonomous movement for %s" % action.target_id
					channel = "actor:%s" % actor.get_instance_id()
					if not CutsceneAction.Facing.values().has(action.facing):
						return "Invalid facing"
					if ScriptedActorMovement.busy(actor):
						return "Actor busy: %s" % action.target_id
					if actor is NPCController and not seated.has(actor):
						seated[actor] = actor.is_sitting()
					if action.kind == K.SIT_ACTOR or action.kind == K.STAND_ACTOR:
						if not actor is NPCController:
							return "Actor does not support seating"
						var sit := action.kind == K.SIT_ACTOR
						if seated[actor] == sit:
							return "Invalid posture transition for %s" % action.target_id
						if sit:
							var desk := resolve(action.seat_id)
							if not desk is Node2D or not desk.get_node_or_null("Chair") is StaticBody2D \
									or not desk.get_node_or_null("SeatPoint") is Marker2D or not desk.get_node_or_null("StandPoint") is Marker2D:
								return "Invalid seat binding %s" % action.seat_id
						seated[actor] = sit
					if action.kind == K.MOVE_ACTOR:
						if seated.get(actor, false):
							return "Actor busy or seated: %s" % action.target_id
						for value: float in [action.speed, action.tolerance, action.blocked_timeout]:
							if not is_finite(value) or value <= 0.0:
								return "Invalid movement settings"
						var route: Array[StringName] = action.waypoint_ids.duplicate()
						route.append(action.destination_id)
						for id in route:
							if not resolve(id) is Marker2D:
								return "Invalid waypoint %s" % id
			if step.execution_mode == CutsceneStep.Mode.PARALLEL and not channel.is_empty():
				if claims.has(channel):
					return "Parallel conflict on %s" % channel
				claims[channel] = true
	return ""
