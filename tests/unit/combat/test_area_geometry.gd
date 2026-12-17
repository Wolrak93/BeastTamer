extends GutTest
## Tests for AreaGeometry: hit areas on the ground plane (y is ignored).


func test_circle_contains_points_within_radius() -> void:
	assert_true(AreaGeometry.in_circle(Vector3(1, 0, 1), 2.0, Vector3(2.5, 0, 1)))
	assert_false(AreaGeometry.in_circle(Vector3(1, 0, 1), 2.0, Vector3(3.5, 0, 1)))


func test_circle_ignores_height() -> void:
	assert_true(AreaGeometry.in_circle(Vector3.ZERO, 1.0, Vector3(0.5, 9.0, 0)))


func test_cone_contains_point_ahead_within_length() -> void:
	var forward := Vector3(0, 0, -1)
	assert_true(AreaGeometry.in_cone(Vector3.ZERO, forward, 5.0, 60.0, Vector3(0, 0, -4)))


func test_cone_excludes_point_beyond_length() -> void:
	var forward := Vector3(0, 0, -1)
	assert_false(AreaGeometry.in_cone(Vector3.ZERO, forward, 5.0, 60.0, Vector3(0, 0, -6)))


func test_cone_excludes_point_outside_angle() -> void:
	var forward := Vector3(0, 0, -1)
	# 45 degrees off-axis is outside a 60 degree cone (half angle 30).
	assert_false(AreaGeometry.in_cone(Vector3.ZERO, forward, 5.0, 60.0, Vector3(2, 0, -2)))
	assert_true(AreaGeometry.in_cone(Vector3.ZERO, forward, 5.0, 100.0, Vector3(2, 0, -2)))


func test_cone_excludes_points_behind() -> void:
	var forward := Vector3(0, 0, -1)
	assert_false(AreaGeometry.in_cone(Vector3.ZERO, forward, 5.0, 60.0, Vector3(0, 0, 2)))


func test_cone_contains_its_origin() -> void:
	assert_true(AreaGeometry.in_cone(Vector3.ZERO, Vector3.FORWARD, 5.0, 60.0, Vector3.ZERO))


func test_segment_distance() -> void:
	var a := Vector3.ZERO
	var b := Vector3(10, 0, 0)
	assert_true(AreaGeometry.near_segment(a, b, 1.0, Vector3(5, 0, 0.8)))
	assert_false(AreaGeometry.near_segment(a, b, 1.0, Vector3(5, 0, 1.2)))
	assert_false(AreaGeometry.near_segment(a, b, 1.0, Vector3(12, 0, 0)), "past the end")
	assert_true(AreaGeometry.near_segment(a, a, 1.0, Vector3(0.5, 0, 0)), "zero-length segment")
