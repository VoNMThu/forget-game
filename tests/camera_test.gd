extends Node2D

const CAMERA_CONTROLLER = preload("res://scripts/components/camera_controller.gd")

@onready var _camera: CAMERA_CONTROLLER = $TestRoom/CameraController
@onready var _player: Node2D = $TestRoom/PlayerSpawn/Player
@onready var _mode_label: Label = %ModeLabel
@onready var _target_label: Label = %TargetLabel
@onready var _zoom_label: Label = %ZoomLabel


func _process(_delta: float) -> void:
	var mode: String = "FOLLOW" if _camera.get_camera_mode() == CAMERA_CONTROLLER.CameraMode.FOLLOW else "FIXED"
	var target := _camera.get_follow_target()
	_mode_label.text = "Mode: %s" % mode
	_target_label.text = "Target: %s" % (target.name if target != null else "None")
	_zoom_label.text = "Zoom: %.3f x %.3f" % [_camera.zoom.x, _camera.zoom.y]


func _on_fixed_camera_pressed() -> void:
	var bounds: Rect2 = _camera.room_bounds
	var ratios: Vector2 = get_viewport_rect().size / bounds.size
	var fit: float = minf(ratios.x, ratios.y)
	_camera.zoom = Vector2(fit, fit)
	_camera.focus_on(bounds.get_center())


func _on_follow_player_pressed() -> void:
	_camera.zoom = Vector2.ONE
	_camera.set_follow_target(_player)
