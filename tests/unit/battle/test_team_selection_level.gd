extends GutTest
## Tests for the beast level per team in TeamSelection (Combat model v2 spec §2, §8.2).

const Fx = preload("res://tests/helpers/fixtures.gd")
const OWN := TeamSelection.OWN
const ENEMY := TeamSelection.ENEMY


func _setup(own_level: int, enemy_level: int) -> BattleSetup:
	var own := Fx.team_setup(2)
	var enemy := Fx.team_setup(2, TrainerProfile.new())
	for member in own.members:
		member.level = own_level
	for member in enemy.members:
		member.level = enemy_level
	return Fx.battle_setup([own, enemy])


func test_team_levels_come_from_the_setup() -> void:
	var selection := TeamSelection.from_setup(_setup(140, 90), TrainerProfile.new(), 128)
	assert_eq(selection.get_level(OWN), 140)
	assert_eq(selection.get_level(ENEMY), 90)


func test_an_unset_level_becomes_the_default_level() -> void:
	var selection := TeamSelection.from_setup(_setup(0, 0), TrainerProfile.new(), 128)
	assert_eq(selection.get_level(OWN), 128)
	assert_eq(selection.get_member(OWN, 0).level, 128, "members get it spelled out")


func test_setting_a_level_changes_every_member_of_the_team() -> void:
	var selection := TeamSelection.from_setup(_setup(0, 0), TrainerProfile.new(), 128)
	selection.set_level(ENEMY, 200)
	assert_eq(selection.get_level(ENEMY), 200)
	for slot in selection.get_slot_count(ENEMY):
		assert_eq(selection.get_member(ENEMY, slot).level, 200)
	assert_eq(selection.get_member(OWN, 0).level, 128, "the other team keeps its level")


func test_a_placed_beast_takes_its_team_level() -> void:
	var selection := TeamSelection.from_setup(_setup(0, 0), TrainerProfile.new(), 128)
	selection.set_level(ENEMY, 60)
	selection.select(ENEMY, 1)
	assert_true(selection.put_random())
	assert_eq(selection.get_member(ENEMY, 1).level, 60)


func test_the_battle_setup_carries_the_levels() -> void:
	var selection := TeamSelection.from_setup(_setup(0, 0), TrainerProfile.new(), 128)
	selection.set_level(OWN, 150)
	var setup := selection.to_battle_setup()
	for member in setup.teams[OWN].members:
		assert_eq(member.level, 150)
	for member in setup.teams[ENEMY].members:
		assert_eq(member.level, 128)
