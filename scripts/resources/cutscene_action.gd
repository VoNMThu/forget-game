class_name CutsceneAction
extends Resource

enum Kind {
	WAIT,
	DIALOGUE,
	MOVE_ACTOR,
	FACE_DIRECTION,
	FADE_IN,
	FADE_OUT,
	SHOW_TEXT,
	HIDE_TEXT,
	SHOW_NODE,
	HIDE_NODE,
	CAMERA_FOCUS,
	CAMERA_FIXED,
	CAMERA_FOLLOW,
	SIT_ACTOR,
	STAND_ACTOR
}

enum Facing { DOWN, LEFT, UP, RIGHT }

@export var kind: Kind = Kind.WAIT
@export var target_id: StringName
@export var duration := 0.0
@export var dialogue: DialogueData
@export_multiline var text: String
@export var facing: Facing = Facing.DOWN

@export var seat_id: StringName

@export_group("Movement")
@export var destination_id: StringName
@export var waypoint_ids: Array[StringName] = []
@export var speed := 80.0
@export var tolerance := 2.0
@export var blocked_timeout := 2.0
