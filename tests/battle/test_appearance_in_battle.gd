extends GutTest
## Tests that the look of an individual beast reaches the battle and its HUD (Breeding spec §6).

const Fx = preload("res://tests/helpers/fixtures.gd")
const Genes = preload("res://tests/helpers/genes.gd")
const ARENA_SCENE := preload("res://battle/arena/arena.tscn")


func _beast() -> BeastInstance:
	var beast := Fx.save_of(["glutschwinge"], [1]).collection.find(1)
	Genes.set_value(beast.genome, GeneGroups.SIZE, 31)
	Genes.set_value(beast.genome, GeneGroups.COLOUR, 30)
	return beast


func _setup(beast: BeastInstance) -> BattleSetup:
	var own := TeamSetup.new()
	own.members.append(TeamMember.of_beast(beast))
	return Fx.battle_setup([own, Fx.team_setup(1)])


func test_the_lineup_carries_the_genome() -> void:
	var beast := _beast()
	var lineups := _setup(beast).get_lineups()
	assert_eq((lineups[0][0] as Combatant).genome, beast.genome)
	assert_null((lineups[1][0] as Combatant).genome, "a placeholder beast")


func test_the_battle_and_the_hud_show_the_look() -> void:
	var arena: Arena = ARENA_SCENE.instantiate()
	add_child_autofree(arena)
	var controller := BeastAIController.new()
	controller.arena_half_size = arena.half_size
	controller.autonomous = false
	arena.add_child(controller)
	await wait_until(func() -> bool: return arena.is_navigation_ready, 3.0)
	var manager := BattleManager.new()
	add_child_autofree(manager)
	manager.setup(arena, controller, _setup(_beast()).get_lineups())
	var actors := manager.get_actors()
	assert_almost_eq(actors[0].appearance.size_scale, 1.15, 0.001)
	assert_true(actors[0].appearance.special_colour)
	assert_eq(actors[1].appearance.size_scale, 1.0)
	assert_false(actors[1].appearance.special_colour)
	var hud := BattleHud.new()
	add_child_autofree(hud)
	hud.setup(actors)
	var portrait := hud.get_cards(0)[0].portrait
	var mesh: MeshInstance3D = portrait.find_children("*", "MeshInstance3D", true, false)[0]
	assert_true(mesh.get_surface_override_material(0) is ShaderMaterial)
