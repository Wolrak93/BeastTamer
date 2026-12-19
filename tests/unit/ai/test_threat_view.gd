extends GutTest
## Tests for Perception.ThreatView: circle and cone shaped telegraphs.

const Fx = preload("res://tests/helpers/fixtures.gd")


func test_circle_threat_covers_points_inside() -> void:
	var threat := Perception.ThreatView.new(1, Vector3.ZERO, 3.0, 1.0, 1, Fx.NEUTRAL_STAT)
	assert_true(threat.covers(Vector3(2, 0, 0)))
	assert_false(threat.covers(Vector3(4, 0, 0)))


func test_cone_threat_only_covers_its_sector() -> void:
	var threat := Perception.ThreatView.new(
		1, Vector3.ZERO, 5.0, 1.0, 1, Fx.NEUTRAL_STAT, Vector3(1, 0, 0), 60.0
	)
	assert_true(threat.covers(Vector3(3, 0, 0)))
	assert_false(threat.covers(Vector3(-3, 0, 0)), "behind the caster")
	assert_false(threat.covers(Vector3(0, 0, 3)), "to the side")
