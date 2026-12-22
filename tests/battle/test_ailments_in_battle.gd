extends GutTest
## Tests that the defective genes of a beast reach its battle stats (Breeding spec §5).

const Fx = preload("res://tests/helpers/fixtures.gd")
const Genes = preload("res://tests/helpers/genes.gd")
const ARENA_SCENE := preload("res://battle/arena/arena.tscn")


func _beast() -> BeastInstance:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var beast := BeastInstance.create(Fx.species(), 128, rng, StatConfig.new(), XpConfig.new())
	Genes.make_defective(beast, Stat.Type.HP, 1)
	Genes.make_defective(beast, Stat.Type.REFLEX, 3)
	return beast


func test_a_beast_lists_its_defects_per_stat() -> void:
	assert_eq(_beast().get_defects(), [1, 0, 0, 0, 0, 0, 0, 0, 3] as Array[int])


func test_a_combatant_keeps_its_own_copy() -> void:
	var defects := _beast().get_defects()
	var none: Array[int] = []
	var combatant := Combatant.new(Fx.species(), 40, none, none, defects)
	defects[0] = 0
	assert_eq(combatant.defects[0], 1)
	assert_true(Combatant.new(Fx.species()).defects.is_empty())


func test_the_battle_uses_the_weakened_stats() -> void:
	var beast := _beast()
	var own := TeamSetup.new()
	own.members.append(TeamMember.of_beast(beast))
	var setup := Fx.battle_setup([own, Fx.team_setup(1)])
	var arena: Arena = ARENA_SCENE.instantiate()
	add_child_autofree(arena)
	var controller := BeastAIController.new()
	controller.arena_half_size = arena.half_size
	controller.autonomous = false
	arena.add_child(controller)
	await wait_until(func() -> bool: return arena.is_navigation_ready, 3.0)
	var manager := BattleManager.new()
	add_child_autofree(manager)
	var config := StatConfig.new()
	manager.setup(arena, controller, setup.get_lineups(), CombatConfig.new(), config)
	var stats := manager.get_actors()[0].state.stats
	var healthy := StatBlock.compute(beast.species, 128, config, beast.get_ivs(), beast.training)
	for stat in Stat.all():
		var expected := StatFormula.weakened(
			healthy.get_value(stat), beast.get_defects()[stat], config
		)
		assert_eq(stats.get_value(stat), expected, Stat.display_name(stat))
	assert_lt(stats.get_value(Stat.Type.HP), healthy.get_value(Stat.Type.HP))
