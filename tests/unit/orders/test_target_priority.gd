extends GutTest
## Tests for TargetPriority resolution (design spec §3.2).

const Fx = preload("res://tests/helpers/fixtures.gd")

var _me: BeastState
var _partner: BeastState
var _near: BeastState
var _far: BeastState


func before_each() -> void:
	_me = Fx.beast(null, 0)
	_partner = Fx.beast(null, 0)
	_near = Fx.beast(null, 1)
	_far = Fx.beast(null, 1)


func _p() -> Perception:
	return Fx.perception(
		_me,
		Vector3.ZERO,
		[[_partner, Vector3(2, 0, 0)]],
		[[_near, Vector3(0, 0, -3)], [_far, Vector3(0, 0, -10)]]
	)


func test_default_targets_nearest_enemy() -> void:
	assert_eq(_me.target_priority.resolve(_p()), _near)


func test_nearest_skips_dead_enemies() -> void:
	_near.apply_damage(9999)
	assert_eq(_me.target_priority.resolve(_p()), _far)


func test_no_living_enemy_gives_null() -> void:
	_near.apply_damage(9999)
	_far.apply_damage(9999)
	assert_null(_me.target_priority.resolve(_p()))


func test_ordered_list_picks_first_living() -> void:
	_me.target_priority.set_ordered([_far, _near])
	assert_eq(_me.target_priority.resolve(_p()), _far)
	_far.apply_damage(9999)
	assert_eq(_me.target_priority.resolve(_p()), _near)


func test_ordered_list_falls_back_to_nearest_when_all_listed_dead() -> void:
	_me.target_priority.set_ordered([_far])
	_far.apply_damage(9999)
	assert_eq(_me.target_priority.resolve(_p()), _near)


func test_assist_partner_copies_partner_target() -> void:
	_partner.current_target = _far
	_me.target_priority.set_assist_partner()
	assert_eq(_me.target_priority.resolve(_p()), _far)


func test_assist_partner_without_partner_target_uses_nearest() -> void:
	_me.target_priority.set_assist_partner()
	assert_eq(_me.target_priority.resolve(_p()), _near)


func test_taunt_overrides_everything() -> void:
	_me.target_priority.set_ordered([_near])
	_me.add_status(AbilityData.Effect.TAUNT, 3.0, 0.0, _far)
	assert_eq(_me.target_priority.resolve(_p()), _far)


func test_dead_taunter_is_ignored() -> void:
	_me.add_status(AbilityData.Effect.TAUNT, 3.0, 0.0, _far)
	_far.apply_damage(9999)
	assert_eq(_me.target_priority.resolve(_p()), _near)
