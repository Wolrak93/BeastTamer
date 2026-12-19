extends GutTest
## Smoke test: a whole AI-vs-AI battle with the real roster runs to its end without errors.
## Runs at 4x game speed; physics ticks are raised by the same factor, so every physics
## step still covers 1/60 s like in a normal battle.

const SCENE := preload("res://battle/battle_scene.tscn")
const SPEED := 4.0
## Game seconds until the test gives up (countdown + a long battle).
const TIMEOUT := 150.0
const TRAINER := preload("res://data/trainers/normal.tres")

var _ticks := 60
var _max_steps := 8


func before_each() -> void:
	_ticks = Engine.physics_ticks_per_second
	_max_steps = Engine.max_physics_steps_per_frame
	Engine.physics_ticks_per_second = int(_ticks * SPEED)
	Engine.max_physics_steps_per_frame = int(_max_steps * SPEED)
	Engine.time_scale = SPEED


func after_each() -> void:
	Engine.time_scale = 1.0
	Engine.physics_ticks_per_second = _ticks
	Engine.max_physics_steps_per_frame = _max_steps


func test_ai_vs_ai_battle_ends_with_a_result() -> void:
	var manager := await _run(load("res://data/battles/ai_vs_ai.tres"))
	assert_eq(manager.get_phase(), BattleManager.Phase.OVER)
	assert_ne(manager.get_winner(), BattleRules.ONGOING)
	gut.p("AI vs AI: winner %d after %.1f s" % [manager.get_winner(), manager.get_fight_time()])


## Spec §5/§9: heals fade (heal_decay), so even two teams that all heal reach a result.
func test_heal_heavy_ai_battle_still_ends() -> void:
	var trainer: TrainerProfile = TRAINER
	var blue := TeamSetup.new()
	blue.members.assign([_healer(&"felsbrecher"), _healer(&"dornranke")])
	blue.trainer = trainer
	var red := TeamSetup.new()
	red.members.assign([_healer(&"glutschwinge"), _healer(&"funkenwerk")])
	red.trainer = trainer
	var setup := BattleSetup.new()
	setup.teams.assign([blue, red])
	var manager := await _run(setup)
	assert_eq(manager.get_phase(), BattleManager.Phase.OVER)
	gut.p("Heal-heavy: winner %d after %.1f s" % [manager.get_winner(), manager.get_fight_time()])


## Spec §10: a battle where every beast has a random loadout also ends.
func test_random_loadout_ai_battle_ends() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var trainer: TrainerProfile = TRAINER
	var roster := Roster.load_species()
	var setup := BattleSetup.new()
	for team in 2:
		var team_setup := TeamSetup.new()
		for species in roster.slice(team * 2, team * 2 + 2):
			team_setup.members.append(TeamMember.of(species, RandomLoadout.draw(species, rng)))
		team_setup.trainer = trainer
		setup.teams.append(team_setup)
	assert_eq(DataValidator.validate_battle_setup(setup), [] as Array[String])
	var manager := await _run(setup)
	assert_eq(manager.get_phase(), BattleManager.Phase.OVER)
	assert_ne(manager.get_winner(), BattleRules.ONGOING)
	gut.p(
		"Random loadouts: winner %d after %.1f s" % [manager.get_winner(), manager.get_fight_time()]
	)


## Plays [param setup] until the battle is over or TIMEOUT game seconds have passed.
func _run(setup: BattleSetup) -> BattleManager:
	var scene: Node = SCENE.instantiate()
	scene.setup = setup
	add_child_autofree(scene)
	await wait_physics_frames(1)
	var manager: BattleManager = scene.find_children("*", "BattleManager", true, false)[0]
	await wait_until(
		func() -> bool: return manager.get_phase() == BattleManager.Phase.OVER, TIMEOUT
	)
	return manager


## A member of [param species_id] whose loadout is its heal plus its first three specials.
func _healer(species_id: StringName) -> TeamMember:
	var species: BeastSpeciesData = load("res://data/species/%s.tres" % species_id)
	var heal: AbilityData = null
	for ability in species.ability_pool:
		if ability.effect == AbilityData.Effect.HEAL:
			heal = ability
	var loadout: Array = [heal]
	loadout.append_array(species.specials.slice(0, 3))
	return TeamMember.of(species, loadout)
