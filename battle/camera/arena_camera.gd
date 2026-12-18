class_name ArenaCamera
extends Node3D
## Arena overview camera. This node is the pivot (place it at the arena center);
## the child Camera3D orbits it at a fixed pitch.
##
## Controls (InputMap actions): camera_rotate_left/right (arrows), camera_zoom_in/out
## (wheel, up/down arrows), camera_orbit_drag (hold Alt + move mouse).

@export var pitch_degrees: float = 55.0
@export var distance: float = 30.0
@export var min_distance: float = 8.0
@export var max_distance: float = 40.0
@export var zoom_step: float = 2.0
## Radians per second for keyboard rotation.
@export var rotate_speed: float = 1.8
## Radians per pixel for Alt + mouse drag.
@export var mouse_sensitivity: float = 0.006

var _yaw := 0.0

@onready var _camera: Camera3D = $Camera3D


func _ready() -> void:
	_apply_transform()


func _process(delta: float) -> void:
	# Unscaled delta so camera speed is unaffected by Focus slow-motion.
	var real_delta := delta / maxf(Engine.time_scale, 0.001)
	var direction := Input.get_axis("camera_rotate_left", "camera_rotate_right")
	if direction != 0.0:
		rotate_yaw(direction * rotate_speed * real_delta)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("camera_zoom_in"):
		zoom(1)
	elif event.is_action_pressed("camera_zoom_out"):
		zoom(-1)
	elif event is InputEventMouseMotion and Input.is_action_pressed("camera_orbit_drag"):
		rotate_yaw(-(event as InputEventMouseMotion).relative.x * mouse_sensitivity)


func get_camera() -> Camera3D:
	return _camera


func get_distance() -> float:
	return distance


## Positive steps zoom in, negative zoom out; clamped to min/max distance.
func zoom(steps: int) -> void:
	distance = clampf(distance - steps * zoom_step, min_distance, max_distance)
	_apply_transform()


func rotate_yaw(radians: float) -> void:
	_yaw = wrapf(_yaw + radians, -PI, PI)
	_apply_transform()


func _apply_transform() -> void:
	if _camera == null:
		return
	var pitch := deg_to_rad(pitch_degrees)
	var offset := Vector3(0.0, sin(pitch), cos(pitch)) * distance
	_camera.position = offset.rotated(Vector3.UP, _yaw)
	_camera.look_at(global_position, Vector3.UP)
