extends GutTest
## Tests for BeastBrain: stance-driven decisions (design spec §3).

const Fx = preload("res://tests/helpers/fixtures.gd")
const Kind = Intent.Kind
## Reflex that always dodges: the brain caps the chance at 0.95.
const SURE_REFLEX := 1000000

var _brain: BeastBrain


func before_each() -> void:
	_brain = BeastBrain.new(12345)


func _threat(
	id: int, center: Vector3, radius: float = 2.0, source_reference: int = Fx.NEUTRAL_STAT
) -> Perception.ThreatView:
	return Perception.ThreatView.new(id, center, radius, 0.8, 1, source_reference)


# --- basics -------------------------------------------------------------------


func test_dead_beast_idles() -> void:
	var me := Fx.beast()
	me.apply_damage(9999)
	var p := Fx.perception(me, Vector3.ZERO, [], [[Fx.beast(null, 1), Vector3(0, 0, -1)]])
	assert_eq(_brain.decide(p).kind, Kind.IDLE)


func test_no_enemies_idles() -> void:
	assert_eq(_brain.decide(Fx.perception(Fx.beast(), Vector3.ZERO)).kind, Kind.IDLE)


func test_attacks_target_in_reach_when_ready() -> void:
	var me := Fx.beast_with_reach(2.0)
	var enemy := Fx.beast(null, 1)
	var intent := _brain.decide(Fx.perception(me, Vector3.ZERO, [], [[enemy, Vector3(0, 0, -1.5)]]))
	assert_eq(intent.kind, Kind.ATTACK)
	assert_eq(intent.target, enemy)


func test_decision_records_current_target() -> void:
	var me := Fx.beast_with_reach(2.0)
	var enemy := Fx.beast(null, 1)
	_brain.decide(Fx.perception(me, Vector3.ZERO, [], [[enemy, Vector3(0, 0, -8)]]))
	assert_eq(me.current_target, enemy)


func test_holds_position_in_reach_while_on_cooldown() -> void:
	var me := Fx.beast_with_reach(2.0)
	me.cooldowns.start(me.species.basic_attack.id, 1.0)
	var p := Fx.perception(me, Vector3.ZERO, [], [[Fx.beast(null, 1), Vector3(0, 0, -1.5)]])
	assert_eq(_brain.decide(p).kind, Kind.IDLE)


# --- balanced: approach into attack range ---------------------------------------


func test_balanced_moves_into_reach() -> void:
	var me := Fx.beast_with_reach(2.0)
	var target_pos := Vector3(0, 0, -10)
	var intent := _brain.decide(
		Fx.perception(me, Vector3.ZERO, [], [[Fx.beast(null, 1), target_pos]])
	)
	assert_eq(intent.kind, Kind.MOVE_TO)
	assert_lt(intent.position.distance_to(target_pos), 2.0, "move point must be in reach")


# --- seek melee / reckless: close in ------------------------------------------------


func test_seek_melee_closes_in_even_with_ranged_attack() -> void:
	var me := Fx.beast_with_reach(7.0)
	me.set_stance(Fx.stance(&"seek_melee"))
	me.cooldowns.start(me.species.basic_attack.id, 1.0)
	var target_pos := Vector3(0, 0, -5)
	var intent := _brain.decide(
		Fx.perception(me, Vector3.ZERO, [], [[Fx.beast(null, 1), target_pos]])
	)
	assert_eq(intent.kind, Kind.MOVE_TO)
	assert_lt(intent.position.distance_to(target_pos), 1.6)


# --- keep distance: retreat / kite ---------------------------------------------------


func test_keep_distance_retreats_from_close_enemy() -> void:
	var me := Fx.beast_with_reach(7.0)
	me.set_stance(Fx.stance(&"keep_distance"))
	me.cooldowns.start(me.species.basic_attack.id, 1.0)
	var enemy_pos := Vector3(0, 0, -2)
	var intent := _brain.decide(
		Fx.perception(me, Vector3.ZERO, [], [[Fx.beast(null, 1), enemy_pos]])
	)
	assert_eq(intent.kind, Kind.MOVE_TO)
	assert_gt(intent.position.distance_to(enemy_pos), 5.5)


func test_keep_distance_still_attacks_when_ready_and_in_reach() -> void:
	var me := Fx.beast_with_reach(7.0)
	me.set_stance(Fx.stance(&"keep_distance"))
	var intent := _brain.decide(
		Fx.perception(me, Vector3.ZERO, [], [[Fx.beast(null, 1), Vector3(0, 0, -2)]])
	)
	assert_eq(intent.kind, Kind.ATTACK)


func test_retreat_point_stays_inside_arena() -> void:
	var me := Fx.beast_with_reach(7.0)
	me.set_stance(Fx.stance(&"keep_distance"))
	me.cooldowns.start(me.species.basic_attack.id, 1.0)
	var p := Fx.perception(me, Vector3(0, 0, 14), [], [[Fx.beast(null, 1), Vector3(0, 0, 12)]])
	p.arena_half_size = 15.0
	var intent := _brain.decide(p)
	assert_lt(absf(intent.position.z), 15.0)
	assert_lt(absf(intent.position.x), 15.0)


# --- protect partner -----------------------------------------------------------------


func test_protector_returns_to_far_partner() -> void:
	var me := Fx.beast_with_reach(2.0)
	me.set_stance(Fx.stance(&"protect_partner"))
	var partner := Fx.beast(null, 0)
	var partner_pos := Vector3(10, 0, 0)
	var intent := _brain.decide(
		Fx.perception(
			me, Vector3.ZERO, [[partner, partner_pos]], [[Fx.beast(null, 1), Vector3(0, 0, -1.5)]]
		)
	)
	assert_eq(intent.kind, Kind.MOVE_TO)
	assert_lt(intent.position.distance_to(partner_pos), me.stance.guard_radius)


func test_protector_engages_enemy_attacking_partner() -> void:
	var me := Fx.beast_with_reach(2.0)
	me.set_stance(Fx.stance(&"protect_partner"))
	var partner := Fx.beast(null, 0)
	var bully := Fx.beast(null, 1)
	var bystander := Fx.beast(null, 1)
	bully.current_target = partner
	var p := Fx.perception(
		me,
		Vector3.ZERO,
		[[partner, Vector3(2, 0, 0)]],
		[[bystander, Vector3(0, 0, -1)], [bully, Vector3(1.5, 0, -1)]]
	)
	var intent := _brain.decide(p)
	assert_eq(intent.kind, Kind.ATTACK)
	assert_eq(intent.target, bully)


# --- dodging ---------------------------------------------------------------------------


func test_dodges_threat_covering_it() -> void:
	var me := Fx.beast_with_reach(2.0, 0, SURE_REFLEX)
	me.set_stance(Fx.stance(&"evasive"))
	var p := Fx.perception(me, Vector3.ZERO, [], [[Fx.beast(null, 1), Vector3(0, 0, -1.5)]])
	p.threats.append(_threat(1, Vector3(0.5, 0, 0), 2.0))
	var intent := _brain.decide(p)
	assert_eq(intent.kind, Kind.DODGE)
	assert_gt(intent.position.distance_to(Vector3(0.5, 0, 0)), 2.0, "must land outside the area")


func test_ignores_threat_not_covering_it() -> void:
	var me := Fx.beast_with_reach(2.0, 0, SURE_REFLEX)
	var p := Fx.perception(me, Vector3.ZERO, [], [[Fx.beast(null, 1), Vector3(0, 0, -1.5)]])
	p.threats.append(_threat(1, Vector3(10, 0, 0), 2.0))
	assert_ne(_brain.decide(p).kind, Kind.DODGE)


func test_no_dodge_while_dodge_on_cooldown() -> void:
	var me := Fx.beast_with_reach(2.0, 0, SURE_REFLEX)
	me.cooldowns.start(BeastBrain.DODGE_COOLDOWN_KEY, 2.0)
	var p := Fx.perception(me, Vector3.ZERO, [], [[Fx.beast(null, 1), Vector3(0, 0, -1.5)]])
	p.threats.append(_threat(1, Vector3.ZERO, 2.0))
	assert_ne(_brain.decide(p).kind, Kind.DODGE)


func test_dodge_roll_is_made_once_per_threat() -> void:
	var me := Fx.beast_with_reach(2.0, 0, 1)
	var p := Fx.perception(me, Vector3.ZERO, [], [[Fx.beast(null, 1), Vector3(0, 0, -1.5)]])
	p.threats.append(_threat(7, Vector3.ZERO, 2.0, SURE_REFLEX))  # chance ~0: the roll fails
	assert_ne(_brain.decide(p).kind, Kind.DODGE)
	me.stats = Fx.stats(100, 10, 10, 1.0, {Stat.Type.REFLEX: SURE_REFLEX * 1000})  # chance at the cap
	assert_ne(_brain.decide(p).kind, Kind.DODGE, "the first roll is cached")


func test_evasive_dodges_far_more_often_than_reckless() -> void:
	var evasive_dodges := _count_dodges(&"evasive", 300)
	var reckless_dodges := _count_dodges(&"reckless", 300)
	assert_gt(evasive_dodges, 220, "evasive: 10 / (10 + 10) x 1.8 = 0.9")
	assert_lt(reckless_dodges, 90, "reckless: 0.5 x 0.3 = 0.15")


func _count_dodges(stance_id: StringName, trials: int) -> int:
	var dodges := 0
	for i in trials:
		var me := Fx.beast_with_reach(2.0)
		me.set_stance(Fx.stance(stance_id))
		var p := Fx.perception(me, Vector3.ZERO, [], [[Fx.beast(null, 1), Vector3(0, 0, -1.5)]])
		p.threats.append(_threat(i, Vector3.ZERO, 2.0))
		if _brain.decide(p).kind == Kind.DODGE:
			dodges += 1
	return dodges


func test_dodge_chance_compares_reflex_with_the_attacker() -> void:
	var weak := _count_dodges_against(10, 30, 400)  # 10 / 40 = 0.25
	var strong := _count_dodges_against(30, 10, 400)  # 30 / 40 = 0.75
	assert_between(weak, 60, 140)
	assert_between(strong, 260, 340)


func _count_dodges_against(reflex: int, source_reference: int, trials: int) -> int:
	var dodges := 0
	for i in trials:
		var me := Fx.beast_with_reach(2.0, 0, reflex)
		var p := Fx.perception(me, Vector3.ZERO, [], [[Fx.beast(null, 1), Vector3(0, 0, -1.5)]])
		p.threats.append(_threat(i, Vector3.ZERO, 2.0, source_reference))
		if _brain.decide(p).kind == Kind.DODGE:
			dodges += 1
	return dodges
