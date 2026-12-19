extends GutTest
## Tests for TeamSelection: team select slots (Cycle 2 spec §4).

const Fx = preload("res://tests/helpers/fixtures.gd")
const OWN := TeamSelection.OWN
const ENEMY := TeamSelection.ENEMY

var _a: BeastSpeciesData
var _b: BeastSpeciesData
var _c: BeastSpeciesData
var _normal := TrainerProfile.new()
var _hard := TrainerProfile.new()


func before_each() -> void:
	_a = Fx.species_with_pool(&"alpha", 6, 4)
	_b = Fx.species_with_pool(&"beta", 6, 4)
	_c = Fx.species_with_pool(&"gamma", 6, 4)


## Own team [param own] (species or null = empty slot), enemy [param enemy], led by _normal.
func _selection(own: Array, enemy: Array) -> TeamSelection:
	var setup := Fx.battle_setup([_team(own, null), _team(enemy, _normal)])
	return TeamSelection.from_setup(setup, _hard)


func _team(beasts: Array, trainer: TrainerProfile) -> TeamSetup:
	var team := TeamSetup.new()
	for beast: BeastSpeciesData in beasts:
		team.members.append(TeamMember.of(beast) if beast != null else null)
	team.trainer = trainer
	return team


func _species_at(selection: TeamSelection, team: int, slot: int) -> BeastSpeciesData:
	var member := selection.get_member(team, slot)
	return member.species if member != null else null


func test_from_setup_copies_the_teams_and_the_trainer() -> void:
	var selection := _selection([_a, _b], [_c, null])
	assert_eq(selection.get_slot_count(OWN), 2)
	assert_eq(_species_at(selection, OWN, 1), _b)
	assert_eq(_species_at(selection, ENEMY, 0), _c)
	assert_null(selection.get_member(ENEMY, 1))
	assert_eq(selection.trainer, _normal)


func test_the_enemy_gets_the_fallback_trainer_when_it_has_none() -> void:
	var setup := Fx.battle_setup([_team([_a], null), _team([_b], null)])
	assert_eq(TeamSelection.from_setup(setup, _hard).trainer, _hard)


func test_own_beasts_start_with_their_default_loadout_spelled_out() -> void:
	var selection := _selection([_a], [_b])
	assert_eq(selection.get_member(OWN, 0).loadout, _a.specials)
	assert_true(selection.get_member(ENEMY, 0).loadout.is_empty(), "enemy: default loadout")


func test_own_random_and_dummy_members_become_empty_slots() -> void:
	var own := _team([_a], null)
	own.members.append(TeamMember.random_pick())
	own.members.append(Fx.dummy_member(Fx.creature_type()))
	var setup := Fx.battle_setup([own, _team([_b], _normal)])
	var selection := TeamSelection.from_setup(setup, _hard)
	assert_null(selection.get_member(OWN, 1))
	assert_null(selection.get_member(OWN, 2))


func test_editing_never_changes_the_source_setup() -> void:
	var setup := Fx.battle_setup([_team([_a], null), _team([_b], _normal)])
	var selection := TeamSelection.from_setup(setup, _hard)
	selection.select(OWN, 0)
	selection.put_species(_c)
	assert_eq(setup.teams[0].members[0].species, _a)


func test_put_species_fills_the_selected_slot_and_moves_to_the_next_empty_one() -> void:
	var selection := _selection([_a, null], [null, null])
	selection.select(OWN, 1)
	assert_true(selection.put_species(_b))
	assert_eq(_species_at(selection, OWN, 1), _b)
	assert_eq([selection.get_selected_team(), selection.get_selected_slot()], [ENEMY, 0])


func test_the_selection_wraps_around_to_an_earlier_empty_slot() -> void:
	var selection := _selection([null, _a], [_b, null])
	selection.select(ENEMY, 1)
	selection.put_species(_c)
	assert_eq([selection.get_selected_team(), selection.get_selected_slot()], [OWN, 0])


func test_the_selection_stays_when_every_slot_is_filled() -> void:
	var selection := _selection([_a, _b], [_a, _b])
	selection.select(OWN, 1)
	selection.put_species(_c)
	assert_eq([selection.get_selected_team(), selection.get_selected_slot()], [OWN, 1])


func test_a_species_appears_only_once_per_team() -> void:
	var selection := _selection([_a, _b], [null, null])
	selection.select(OWN, 1)
	assert_false(selection.put_species(_a), "alpha is already in the own team")
	assert_eq(_species_at(selection, OWN, 1), _b)


func test_mirror_matches_across_teams_are_allowed() -> void:
	var selection := _selection([_a, _b], [null, null])
	selection.select(ENEMY, 0)
	assert_true(selection.put_species(_a))


func test_is_used_looks_at_the_selected_team_without_the_selected_slot() -> void:
	var selection := _selection([_a, _b], [_c, null])
	selection.select(OWN, 1)
	assert_true(selection.is_used(_a))
	assert_false(selection.is_used(_b), "the selected slot itself does not count")
	assert_false(selection.is_used(_c), "the enemy's beasts do not count")
	selection.select(ENEMY, 1)
	assert_true(selection.is_used(_c))
	assert_false(selection.is_used(_a))


func test_random_and_dummies_go_only_into_enemy_slots() -> void:
	var selection := _selection([null], [null, null])
	var rock := Fx.creature_type(&"rock")
	selection.select(OWN, 0)
	assert_false(selection.put_random())
	assert_false(selection.put_dummy(Fx.dummy_species(), rock))
	assert_false(selection.put_species(Fx.dummy_species()), "a dummy is no species pick")
	selection.select(ENEMY, 0)
	assert_true(selection.put_random())
	assert_true(selection.get_member(ENEMY, 0).random)
	assert_true(selection.put_dummy(Fx.dummy_species(), rock))
	assert_eq(selection.get_member(ENEMY, 1).dummy_type, rock)


func test_set_dummy_type_changes_only_dummies() -> void:
	var selection := _selection([_a], [null, _b])
	selection.select(ENEMY, 0)
	selection.put_dummy(Fx.dummy_species(), Fx.creature_type(&"rock"))
	var aquatic := Fx.creature_type(&"aquatic")
	selection.set_dummy_type(0, aquatic)
	selection.set_dummy_type(1, aquatic)
	assert_eq(selection.get_member(ENEMY, 0).dummy_type, aquatic)
	assert_null(selection.get_member(ENEMY, 1).dummy_type)


func test_enemy_species_keep_the_default_loadout() -> void:
	var selection := _selection([_a], [null])
	selection.select(ENEMY, 0)
	selection.put_species(_b)
	assert_true(selection.get_member(ENEMY, 0).loadout.is_empty())
	selection.select(OWN, 0)
	selection.put_species(_c)
	assert_eq(selection.get_member(OWN, 0).loadout, _c.specials)


func test_toggling_never_writes_into_the_species_specials() -> void:
	var selection := _selection([_a], [_b])
	selection.select(OWN, 0)
	selection.toggle_ability(_a.specials[0])
	assert_eq(_a.specials.size(), 4, "own beast from from_setup")
	selection.put_species(_b)
	selection.select(OWN, 0)
	selection.toggle_ability(_b.specials[0])
	assert_eq(_b.specials.size(), 4, "own beast from put_species")


func test_toggling_never_writes_into_the_source_setup_members() -> void:
	var own := _team([_a, _b], null)
	var explicit: Array[AbilityData] = [_a.ability_pool[0], _a.ability_pool[1]]
	own.members[0].loadout = explicit
	var setup := Fx.battle_setup([own, _team([_c], _normal)])
	var selection := TeamSelection.from_setup(setup, _hard)
	selection.select(OWN, 0)
	selection.toggle_ability(_a.ability_pool[2])
	assert_eq(own.members[0].loadout.size(), 2, "explicit source loadout")
	selection.select(OWN, 1)
	selection.toggle_ability(_b.specials[0])
	assert_true(own.members[1].loadout.is_empty(), "empty source loadout stays empty")


func test_is_used_ignores_random_members() -> void:
	var enemy := _team([_a], _normal)
	enemy.members.append(TeamMember.random_pick())
	var selection := TeamSelection.from_setup(Fx.battle_setup([_team([_b], null), enemy]), _hard)
	selection.select(ENEMY, 0)
	assert_false(selection.is_used(_c), "a random member never blocks a species")
	selection.select(ENEMY, 1)
	assert_true(selection.is_used(_a))
	assert_false(selection.is_used(_b))
