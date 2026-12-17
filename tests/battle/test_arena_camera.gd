extends GutTest
## Tests for ArenaCamera: orbit around the arena center and clamped zoom.

const CAMERA_SCENE := preload("res://battle/camera/arena_camera.tscn")

var _cam: ArenaCamera


func before_each() -> void:
	_cam = CAMERA_SCENE.instantiate()
	add_child_autofree(_cam)


func test_camera_looks_at_pivot_from_above() -> void:
	var camera := _cam.get_camera()
	var to_pivot := (_cam.global_position - camera.global_position).normalized()
	var forward := -camera.global_transform.basis.z
	assert_almost_eq(forward.dot(to_pivot), 1.0, 0.001, "camera must look at the pivot")
	assert_gt(camera.global_position.y, _cam.global_position.y, "camera must be above the arena")


func test_zoom_in_reduces_distance() -> void:
	var before := _cam.get_distance()
	_cam.zoom(1)
	assert_lt(_cam.get_distance(), before)


func test_zoom_is_clamped() -> void:
	_cam.zoom(100)
	assert_eq(_cam.get_distance(), _cam.min_distance)
	_cam.zoom(-100)
	assert_eq(_cam.get_distance(), _cam.max_distance)


func test_rotate_yaw_orbits_camera() -> void:
	var before := _cam.get_camera().global_position
	_cam.rotate_yaw(PI / 2.0)
	var after := _cam.get_camera().global_position
	assert_gt(before.distance_to(after), 1.0, "camera position must change when orbiting")
	assert_almost_eq(Vector2(after.x, after.z).length(), Vector2(before.x, before.z).length(), 0.01)
