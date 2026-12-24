extends GutTest
## Tests for teams with empty slots (New game spec §7.1): validation, battle and team select.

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


func test_empty_slots_are_fine_next_to_a_beast() -> void:
	var team := Fx.team_setup(1, TrainerProfile.new())
	team.members.append(null)
	var setup := Fx.battle_setup([Fx.team_setup(1), team])
	assert_eq(DataValidator.validate_battle_setup(setup), [] as Array[String])


func test_a_team_of_empty_slots_is_rejected() -> void:
	var team := TeamSetup.new()
	team.members.assign([null, null])
	team.trainer = TrainerProfile.new()
	var setup := Fx.battle_setup([Fx.team_setup(1), team])
	var errors := DataValidator.validate_battle_setup(setup)
	assert_eq(errors.size(), 1)
	assert_string_contains(errors[0], "needs at least one beast")


func test_resolved_leaves_empty_slots_out() -> void:
	var team := Fx.team_setup(1)
	team.members.insert(0, null)
	var enemy := Fx.team_setup(2, TrainerProfile.new())
	var setup := Fx.battle_setup([team, enemy])
	var resolved := setup.resolved()
	assert_eq(resolved.teams[0].members, [team.members[1]] as Array[TeamMember])
	assert_eq(resolved.teams[1].members.size(), 2)
	assert_eq(setup.teams[0].members.size(), 2, "the setup keeps its slots")


func test_one_beast_per_side_is_enough() -> void:
	var setup := Fx.battle_setup(
		[TeamSetup.from_species([_a]), TeamSetup.from_species([_b], _normal)]
	)
	setup.teams[0].members.append(null)
	setup.teams[1].members.append(null)
	var selection := TeamSelection.from_setup(setup, _normal)
	assert_eq(selection.get_fight_problem(), "")
	var built := selection.to_battle_setup()
	assert_eq(built.teams[1].members.size(), 2, "the empty slot comes back after the battle")
	assert_eq(DataValidator.validate_battle_setup(built), [] as Array[String])


func test_a_side_without_a_beast_cannot_fight() -> void:
	var selection := _ready_selection()
	for slot in selection.get_slot_count(ENEMY):
		selection.clear_slot(ENEMY, slot)
	assert_eq(selection.get_fight_problem(), "The enemy needs a beast")
	for slot in selection.get_slot_count(OWN):
		selection.clear_slot(OWN, slot)
	assert_eq(selection.get_fight_problem(), "Your team needs a beast")


func test_clearing_a_slot_empties_and_selects_it() -> void:
	var selection := _ready_selection()
	selection.clear_slot(ENEMY, 1)
	assert_null(selection.get_member(ENEMY, 1))
	assert_eq([selection.get_selected_team(), selection.get_selected_slot()], [ENEMY, 1])


func test_one_dummy_next_to_an_empty_slot_is_practice() -> void:
	var selection := _ready_selection()
	selection.clear_slot(ENEMY, 1)
	selection.select(ENEMY, 0)
	selection.put_dummy(Fx.dummy_species(), Fx.creature_type(&"rock"))
	assert_eq(selection.get_fight_problem(), "")
