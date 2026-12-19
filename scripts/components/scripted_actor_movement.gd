class_name ScriptedActorMovement
extends RefCounted

var actor: CharacterBody2D
var route: Array[Marker2D] = []
var failure := ""
var _index := 0
var _best := INF
var _stalled := 0.0


# Called once per physics frame by the owning cutscene.
func tick(action: CutsceneAction, delta: float) -> bool:
	var offset := route[_index].global_position - actor.global_position
	var distance := offset.length()
	if distance <= action.tolerance:
		stop()
		_index += 1
		_best = INF
		_stalled = 0.0
		return _index == route.size()

	# Measure cumulative progress toward this waypoint, ignoring contact jitter.
	if distance < _best - minf(0.1, action.speed * action.blocked_timeout * 0.25):
		_best = distance
		_stalled = 0.0
	else:
		_stalled += delta
		if _stalled >= action.blocked_timeout:
			failure = "%s blocked approaching %s" % [actor.name, route[_index].name]
			stop()
			return true

	var direction := offset.normalized()
	actor.call(&"set_scripted_facing", direction)
	actor.velocity = direction * minf(action.speed, distance / delta)
	actor.move_and_slide()
	return false


func stop() -> void:
	if is_instance_valid(actor):
		actor.velocity = Vector2.ZERO
