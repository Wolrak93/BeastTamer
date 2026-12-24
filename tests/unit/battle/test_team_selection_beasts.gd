extends GutTest
## Tests for TeamSelection with collection beasts (Individual beasts spec §8.3).

const Fx = preload("res://tests/helpers/fixtures.gd")
const OWN := TeamSelection.OWN
const ENEMY := TeamSelection.ENEMY

var _twin: BeastSpeciesData
var _other: BeastSpeciesData
## Beasts 1 and 2 are twins (same species), beast 3 is another species; index = id - 1.
var _beasts: Array[BeastInstance] = []
var _normal := TrainerProfile.new()


func before_each() -> void:
	_twin = Fx.species_with_pool(&"twin", 6, 4)
	_other = Fx.species_with_pool(&"other", 6, 4)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	_beasts = []
	for species: BeastSpeciesData in [_twin, _twin, _other]:
		var beast := BeastInstance.create(species, 10, rng, StatConfig.new(), XpConfig.new())
		beast.id = _beasts.size() + 1
		_beasts.append(beast)


## Two own slots holding [param own] (BeastInstance or null; empty = the setup's species), two
## enemy slots.
func _selection(own: Array) -> TeamSelection:
	var setup := Fx.battle_setup(
		[TeamSetup.from_species([_other, _twin]), TeamSetup.from_species([_other, _twin], _normal)]
	)
	var selection := TeamSelection.from_setup(setup, _normal, 128, own)
	selection.select(OWN, 0)
	return selection


func test_own_slots_hold_the_given_beasts() -> void:
	var selection := _selection([_beasts[0], null])
	assert_same(selection.get_member(OWN, 0).beast, _beasts[0])
	assert_null(selection.get_member(OWN, 1), "an empty slot stays empty")
	assert_eq(selection.get_member(ENEMY, 0).species.id, &"other", "the enemy is the setup's")


func test_without_beasts_the_own_team_comes_from_the_setup() -> void:
	var selection := _selection([])
	assert_null(selection.get_member(OWN, 0).beast)
	assert_eq(selection.get_member(OWN, 0).species.id, &"other")


func test_put_beast_fills_the_selected_slot() -> void:
	var selection := _selection([_beasts[0], null])
	selection.select(OWN, 1)
	assert_true(selection.put_beast(_beasts[2]))
	assert_same(selection.get_member(OWN, 1).beast, _beasts[2])


func test_two_beasts_of_one_species_may_share_the_team() -> void:
	var selection := _selection([_beasts[0], null])
	selection.select(OWN, 1)
	assert_false(selection.is_used(_twin, _beasts[1]))
	assert_true(selection.put_beast(_beasts[1]))


func test_a_beast_appears_only_once_in_the_team() -> void:
	var selection := _selection([_beasts[0], null])
	selection.select(OWN, 1)
	assert_true(selection.is_used(_twin, _beasts[0]))
	assert_false(selection.put_beast(_beasts[0]))
	assert_null(selection.get_member(OWN, 1))
	selection.select(OWN, 0)
	assert_false(selection.is_used(_twin, _beasts[0]), "the selected slot's own beast")


func test_beasts_go_only_into_own_slots() -> void:
	var selection := _selection([_beasts[0], null])
	selection.select(ENEMY, 0)
	assert_false(selection.put_beast(_beasts[1]))


func test_an_empty_beast_loadout_is_spelled_out() -> void:
	_beasts[1].loadout.clear()
	var selection := _selection([null, null])
	selection.select(OWN, 1)
	selection.put_beast(_beasts[1])
	assert_eq(Fx.ids(_beasts[1].loadout), Fx.ids(_twin.specials))


func test_loadout_edits_write_to_the_beast() -> void:
	var selection := _selection([_beasts[0], _beasts[2]])
	assert_true(selection.toggle_ability(_twin.ability_pool[0]), "unequip")
	assert_eq(_beasts[0].loadout.size(), 3)
	assert_true(selection.toggle_ability(_twin.ability_pool[5]))
	assert_true(_beasts[0].loadout.has(_twin.ability_pool[5]))
	selection.reset_loadout()
	assert_eq(Fx.ids(_beasts[0].loadout), Fx.ids(_twin.specials))


func test_the_fight_problem_names_the_beast() -> void:
	_beasts[0].nickname = "Rocky"
	var selection := _selection([_beasts[0], _beasts[2]])
	selection.toggle_ability(_twin.ability_pool[0])
	assert_eq(selection.get_fight_problem(), "Rocky needs 4 abilities")


func test_the_battle_setup_shares_the_beasts_and_wants_instances() -> void:
	var selection := _selection([_beasts[0], _beasts[2]])
	var setup := selection.to_battle_setup()
	assert_true(setup.individual_beasts)
	assert_same(setup.teams[OWN].members[0].beast, _beasts[0])
	assert_same(setup.teams[OWN].members[1].beast, _beasts[2])
	assert_eq(DataValidator.validate_battle_setup(setup), [] as Array[String])


func test_a_team_of_two_twins_can_fight() -> void:
	var selection := _selection([_beasts[0], _beasts[1]])
	assert_eq(selection.get_fight_problem(), "")
	var errors := DataValidator.validate_battle_setup(selection.to_battle_setup())
	assert_eq(errors, [] as Array[String])
