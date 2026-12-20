class_name ScriptedActorMovement
extends RefCounted

enum Outcome { PENDING, RUNNING, COMPLETED, FAILED, CANCELLED, REJECTED }
signal finished(outcome: Outcome, reason: String)

const OWNER := &"_scripted_actor_movement"

var outcome := Outcome.PENDING
var actor: CharacterBody2D:
	set(value):
		if outcome == Outcome.PENDING:
			actor = value
var route: Array[Marker2D] = []
var failure := ""
var _index := 0
var _best := INF
var _stalled := 0.0
var _speed: float
var _tolerance: float
var _timeout: float
var _points: Array[Marker2D] = []
var _dependencies: Array[Node] = []


static func busy(body: Variant) -> bool:
	return is_instance_valid(body) and body.has_meta(OWNER)


static func _live(node: Variant) -> bool:
	return is_instance_valid(node) and node.is_inside_tree() and not node.is_queued_for_deletion()


func start(action: CutsceneAction) -> bool:
	if outcome != Outcome.PENDING:
		return false
	if not _live(actor) or busy(actor) or not actor.has_method(&"set_scripted_facing"):
		return _reject("Actor missing or busy")
	if actor.has_method(&"is_sitting") and actor.call(&"is_sitting"):
		return _reject("Actor must stand first")
	if actor.has_method(&"is_movement_enabled") and actor.call(&"is_movement_enabled"):
		return _reject("Actor input still enabled")
	if action == null or route.is_empty():
		return _reject("Missing settings or route")
	for value: float in [action.speed, action.tolerance, action.blocked_timeout]:
		if not is_finite(value) or value <= 0.0:
			return _reject("Invalid movement settings")
	for point in route:
		if not _live(point) or point.get_world_2d() != actor.get_world_2d() or not point.global_position.is_finite():
			return _reject("Invalid waypoint")
	_points.assign(route)
	_speed = action.speed
	_tolerance = action.tolerance
	_timeout = action.blocked_timeout
	outcome = Outcome.RUNNING
	actor.set_meta(OWNER, self)
	_dependencies.append(actor)
	for point in _points:
		if not _dependencies.has(point):
			_dependencies.append(point)
	for node in _dependencies:
		node.tree_exiting.connect(_lost)
	return true


func _reject(reason: String) -> bool:
	outcome = Outcome.REJECTED
	failure = reason
	return false


func _lost() -> void:
	_finish(Outcome.FAILED, "Actor or waypoint removed")


# The accepting driver ticks once per physics frame. Settings are frozen at start.
func tick(delta: float) -> bool:
	if outcome != Outcome.RUNNING:
		return true
	for node in _dependencies:
		if not _live(node):
			return _finish(Outcome.FAILED, "Actor or waypoint unavailable")
	if not is_finite(delta) or delta <= 0.0 or not _points[_index].global_position.is_finite():
		return _finish(Outcome.FAILED, "Invalid movement tick")
	var offset := _points[_index].global_position - actor.global_position
	var distance := offset.length()
	if distance <= _tolerance:
		actor.velocity = Vector2.ZERO
		_index += 1
		_best = INF
		_stalled = 0.0
		if _index == _points.size():
			return _finish(Outcome.COMPLETED)
		return false

	# Measure progress over multiple frames so sliding and contact jitter differ.
	if distance < _best - minf(0.1, _speed * _timeout * 0.25):
		_best = distance
		_stalled = 0.0
	else:
		_stalled += delta
		if _stalled >= _timeout:
			return _finish(Outcome.FAILED, "%s blocked approaching %s" % [actor.name, _points[_index].name])

	var direction := offset.normalized()
	actor.call(&"set_scripted_facing", direction)
	# A facing listener may synchronously cancel or remove this job.
	if outcome != Outcome.RUNNING:
		return true
	if not _live(actor) or not _live(_points[_index]):
		return _finish(Outcome.FAILED, "Movement dependency lost during facing change")
	actor.velocity = direction * minf(_speed, distance / delta)
	actor.move_and_slide()
	return false


func stop() -> void:
	_finish(Outcome.CANCELLED, "Cancelled")


func _finish(result: Outcome, reason: String = "") -> bool:
	if outcome != Outcome.RUNNING:
		return true
	outcome = result
	failure = reason
	for node in _dependencies:
		if is_instance_valid(node) and node.tree_exiting.is_connected(_lost):
			node.tree_exiting.disconnect(_lost)
	_dependencies.clear()
	if busy(actor) and actor.get_meta(OWNER) == self:
		actor.velocity = Vector2.ZERO
		actor.remove_meta(OWNER)
	finished.emit(result, reason)
	return true
