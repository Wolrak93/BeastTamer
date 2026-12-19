extends GutTest
## Tests for BeastBrain.manual_dodge_point ("Dodge now!" order).

const Fx = preload("res://tests/helpers/fixtures.gd")


func test_escapes_a_covering_threat() -> void:
	var me := Fx.beast(null, 0)
	var p := Fx.perception(me, Vector3(1, 0, 0), [], [[Fx.beast(null, 1), Vector3(8, 0, 8)]])
	p.threats.append(Perception.ThreatView.new(1, Vector3.ZERO, 3.0, 0.5, 1, Fx.NEUTRAL_STAT))
	var point := BeastBrain.manual_dodge_point(p, 3.5)
	assert_false(p.threats[0].covers(point), "ends outside the threat")


func test_own_team_threats_are_ignored() -> void:
	var me := Fx.beast(null, 0)
	var p := Fx.perception(me, Vector3(1, 0, 0), [], [[Fx.beast(null, 1), Vector3(-5, 0, 0)]])
	p.threats.append(Perception.ThreatView.new(1, Vector3.ZERO, 3.0, 0.5, 0, Fx.NEUTRAL_STAT))
	var point := BeastBrain.manual_dodge_point(p, 3.5)
	assert_gt(point.x, 1.0, "moves away from the enemy, not out of the own telegraph")


func test_without_threat_moves_away_from_nearest_enemy() -> void:
	var me := Fx.beast(null, 0)
	var p := Fx.perception(me, Vector3.ZERO, [], [[Fx.beast(null, 1), Vector3(0, 0, 2)]])
	var point := BeastBrain.manual_dodge_point(p, 3.5)
	assert_almost_eq(point.z, -3.5, 0.01)


func test_stays_inside_the_arena() -> void:
	var me := Fx.beast(null, 0)
	var p := Fx.perception(me, Vector3(0, 0, 13.5), [], [[Fx.beast(null, 1), Vector3(0, 0, 11)]])
	var point := BeastBrain.manual_dodge_point(p, 3.5)
	assert_lt(absf(point.z), p.arena_half_size)
	assert_gt(Perception.flat_distance(point, Vector3(0, 0, 13.5)), 1.5, "sidesteps the wall")
