extends GutTest
## Tests for DataValidator.validate_battle_setup with individual beasts (Individual beasts spec
## §7.1, §8.3): two beasts of one species may share a team, one beast cannot fill two slots.

const Fx = preload("res://tests/helpers/fixtures.gd")

var _twin: BeastSpeciesData


func before_each() -> void:
	_twin = Fx.species_with_pool(&"twin", 6, 4)


func _beast() -> BeastInstance:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	return BeastInstance.create(_twin, 10, rng, StatConfig.new(), XpConfig.new())


func _errors(own: Array) -> Array[String]:
	var team := TeamSetup.new()
	team.members.assign(own)
	var setup := Fx.battle_setup([team, Fx.team_setup(1, TrainerProfile.new())])
	return DataValidator.validate_battle_setup(setup)


func test_two_beasts_of_one_species_are_fine() -> void:
	var errors := _errors([TeamMember.of_beast(_beast()), TeamMember.of_beast(_beast())])
	assert_eq(errors, [] as Array[String])


func test_the_same_beast_twice_is_an_error() -> void:
	var beast := _beast()
	var errors := _errors([TeamMember.of_beast(beast), TeamMember.of_beast(beast)])
	assert_eq(errors.size(), 1)
	assert_string_contains(errors[0], "same beast twice")


func test_a_beast_loadout_outside_the_pool_is_an_error() -> void:
	var beast := _beast()
	beast.loadout.assign([Fx.ability(&"stranger")])
	var errors := _errors([TeamMember.of_beast(beast)])
	assert_eq(errors.size(), 1)
	assert_string_contains(errors[0], "stranger")
