extends GutTest
## Tests for TeamSelection: loadouts, the FIGHT rules and the battle setup it produces.

const Fx = preload("res://tests/helpers/fixtures.gd")
const OWN := TeamSelection.OWN
const ENEMY := TeamSelection.ENEMY

var _a: BeastSpeciesData
var _b: BeastSpeciesData
var _normal := TrainerProfile.new()


func before_each() -> void:
	_a = Fx.species_with_pool(&"alpha", 6, 4)
	_a.display_name = "Alpha"
	_b = Fx.species_with_pool(&"beta", 6, 4)


func _ready_selection() -> TeamSelection:
	var setup := Fx.battle_setup(
		[TeamSetup.from_species([_a, _b]), TeamSetup.from_species([_a, _b], _normal)]
	)
	var selection := TeamSelection.from_setup(setup, _normal)
	selection.select(OWN, 0)
	return selection


func test_toggle_unequips_and_equips_in_click_order() -> void:
	var selection := _ready_selection()
	var pool := _a.ability_pool
	assert_true(selection.toggle_ability(pool[1]), "unequip W")
	assert_true(selection.toggle_ability(pool[5]), "equip a pool ability")
	assert_eq(selection.get_member(OWN, 0).loadout, [pool[0], pool[2], pool[3], pool[5]])


func test_toggle_refuses_a_fifth_ability() -> void:
	var selection := _ready_selection()
	assert_false(selection.toggle_ability(_a.ability_pool[4]))
	assert_eq(selection.get_member(OWN, 0).loadout.size(), BeastSpeciesData.MAX_SPECIALS)


func test_toggle_refuses_abilities_outside_the_pool() -> void:
	var selection := _ready_selection()
	selection.toggle_ability(_a.ability_pool[0])
	assert_false(selection.toggle_ability(_b.ability_pool[0]))


func test_enemy_loadouts_cannot_be_changed() -> void:
	var selection := _ready_selection()
	selection.select(ENEMY, 0)
	assert_false(selection.toggle_ability(_a.ability_pool[0]))
	selection.reset_loadout()
	assert_true(selection.get_member(ENEMY, 0).loadout.is_empty())


func test_reset_restores_the_default_loadout() -> void:
	var selection := _ready_selection()
	selection.toggle_ability(_a.ability_pool[0])
	selection.toggle_ability(_a.ability_pool[4])
	selection.reset_loadout()
	assert_eq(selection.get_member(OWN, 0).loadout, _a.specials)
	selection.toggle_ability(_a.specials[0])
	assert_eq(_a.specials.size(), 4, "the reset loadout is a copy, never the species' array")


func test_a_ready_selection_can_fight() -> void:
	var selection := _ready_selection()
	assert_eq(selection.get_fight_problem(), "")
	assert_true(selection.can_fight())


func test_fight_needs_every_slot_filled() -> void:
	var setup := Fx.battle_setup(
		[TeamSetup.from_species([_a]), TeamSetup.from_species([_b], _normal)]
	)
	setup.teams[1].members.append(null)
	var selection := TeamSelection.from_setup(setup, _normal)
	assert_eq(selection.get_fight_problem(), "Fill every slot")
	assert_false(selection.can_fight())


func test_fight_needs_four_abilities_or_the_whole_pool() -> void:
	var selection := _ready_selection()
	selection.toggle_ability(_a.ability_pool[0])
	assert_eq(selection.get_fight_problem(), "Alpha needs 4 abilities")
	var small := Fx.species_with_pool(&"small", 3, 3)
	small.display_name = "Small"
	selection.select(OWN, 0)
	selection.put_species(small)
	assert_eq(selection.get_fight_problem(), "", "a pool of 3 needs all 3")
	selection.select(OWN, 0)
	selection.toggle_ability(small.ability_pool[2])
	assert_eq(selection.get_fight_problem(), "Small needs 3 abilities")


func test_fight_needs_all_or_no_enemy_dummies() -> void:
	var selection := _ready_selection()
	var rock := Fx.creature_type(&"rock")
	selection.select(ENEMY, 0)
	selection.put_dummy(Fx.dummy_species(), rock)
	assert_eq(selection.get_fight_problem(), "Training dummies: make every enemy a dummy")
	selection.select(ENEMY, 1)
	selection.put_dummy(Fx.dummy_species(), rock)
	assert_eq(selection.get_fight_problem(), "")


func test_to_battle_setup_is_valid_and_puts_the_player_first() -> void:
	var selection := _ready_selection()
	selection.select(ENEMY, 0)
	selection.put_random()
	var setup := selection.to_battle_setup()
	assert_eq(DataValidator.validate_battle_setup(setup), [] as Array[String])
	assert_eq(setup.get_player_team(), 0)
	assert_eq(setup.teams[1].trainer, _normal)
	assert_true(setup.teams[1].members[0].random)
	assert_eq(setup.teams[0].members[0].loadout, _a.specials)


func test_to_battle_setup_round_trips_and_stays_independent() -> void:
	var selection := _ready_selection()
	selection.toggle_ability(_a.ability_pool[0])
	selection.toggle_ability(_a.ability_pool[4])
	var setup := selection.to_battle_setup()
	selection.reset_loadout()
	var again := TeamSelection.from_setup(setup, TrainerProfile.new())
	assert_eq(again.get_member(OWN, 0).loadout, setup.teams[0].members[0].loadout)
	assert_has(setup.teams[0].members[0].loadout, _a.ability_pool[4], "later edits stay out")
	assert_eq(again.trainer, _normal)


func test_toggling_after_to_battle_setup_leaves_the_built_setup_alone() -> void:
	var selection := _ready_selection()
	var setup := selection.to_battle_setup()
	selection.toggle_ability(_a.ability_pool[0])
	assert_eq(setup.teams[0].members[0].loadout, _a.specials)


func test_a_species_with_an_empty_pool_can_fight() -> void:
	var bare := Fx.species_with_pool(&"bare", 0)
	bare.specials.assign([Fx.ability(&"x")])
	var selection := _ready_selection()
	selection.put_species(bare)
	assert_true(selection.get_member(OWN, 0).loadout.is_empty())
	selection.select(OWN, 0)
	selection.toggle_ability(bare.specials[0])
	selection.reset_loadout()
	assert_true(selection.get_member(OWN, 0).loadout.is_empty())
	assert_eq(selection.get_fight_problem(), "")
	assert_eq(DataValidator.validate_battle_setup(selection.to_battle_setup()), [] as Array[String])
	var own := TeamSetup.from_species([bare])
	var from_setup := TeamSelection.from_setup(
		Fx.battle_setup([own, TeamSetup.from_species([_b], _normal)]), _normal
	)
	assert_true(from_setup.get_member(OWN, 0).loadout.is_empty())
	assert_true(from_setup.can_fight())


func test_put_dummy_refuses_a_missing_creature_type() -> void:
	var selection := _ready_selection()
	selection.select(ENEMY, 0)
	assert_false(selection.put_dummy(Fx.dummy_species(), null))
	assert_eq(selection.get_member(ENEMY, 0).species, _a, "slot untouched")


func test_fight_needs_an_enemy_trainer() -> void:
	var setup := Fx.battle_setup([TeamSetup.from_species([_a]), TeamSetup.from_species([_b])])
	var selection := TeamSelection.from_setup(setup, null)
	assert_eq(selection.get_fight_problem(), "Pick a trainer for the enemy")
	selection.trainer = _normal
	assert_eq(selection.get_fight_problem(), "")


func test_random_with_a_dummy_still_counts_as_mixed() -> void:
	var selection := _ready_selection()
	selection.select(ENEMY, 0)
	selection.put_random()
	selection.select(ENEMY, 1)
	selection.put_dummy(Fx.dummy_species(), Fx.creature_type(&"rock"))
	assert_eq(selection.get_fight_problem(), "Training dummies: make every enemy a dummy")


func test_loadout_edits_on_an_empty_own_slot_do_nothing() -> void:
	var setup := Fx.battle_setup(
		[TeamSetup.from_species([_a]), TeamSetup.from_species([_b], _normal)]
	)
	setup.teams[0].members.append(null)
	var selection := TeamSelection.from_setup(setup, _normal)
	selection.select(OWN, 1)
	assert_false(selection.toggle_ability(_a.ability_pool[0]))
	selection.reset_loadout()
	assert_null(selection.get_member(OWN, 1))
