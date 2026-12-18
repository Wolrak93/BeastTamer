extends GutTest
## Tests for EnemyCommander: the AI trainer gives its team orders in the running battle,
## through a Commander, after its reaction delay.

const Fx = preload("res://tests/helpers/fixtures.gd")
const ARENA_SCENE := preload("res://battle/arena/arena.tscn")
const ACTOR_SCENE := preload("res://battle/beast_actor/beast_actor.tscn")
const AI_TEAM := 1

var _arena: Arena
var _controller: BeastAIController
var _trainer: EnemyCommander


func before_each() -> void:
	_arena = ARENA_SCENE.instantiate()
	add_child_autofree(_arena)
	_controller = BeastAIController.new()
	_controller.arena_half_size = _arena.half_size
	_controller.autonomous = false
	_arena.add_child(_controller)
	await wait_until(func() -> bool: return _arena.is_navigation_ready, 3.0)


## Fast, always uses the best special; no dodges, stances or focus fire.
func _profile(reaction_delay: float = 0.3) -> TrainerProfile:
	var profile := TrainerProfile.new()
	profile.decision_interval = 0.1
	profile.reaction_delay = reaction_delay
	profile.decision_quality = 1.0
	profile.special_chance = 1.0
	profile.dodge_chance = 0.0
	profile.focus_fire = false
	profile.manage_stances = false
	return profile


func _start_trainer(profile: TrainerProfile) -> void:
	_trainer = EnemyCommander.new()
	add_child_autofree(_trainer)
	_trainer.setup(_controller, AI_TEAM, profile, 5)


func _bite() -> AbilityData:
	var bite := Fx.ability(&"bite", [DamageType.Type.SLASHING], 10.0, 5.0)
	bite.reach = 3.0
	return bite


func _spawn(team: int, at: Vector3, specials: Array = [], reach: float = 2.0) -> BeastActor:
	var actor: BeastActor = ACTOR_SCENE.instantiate()
	var species := Fx.species()
	species.specials.assign(specials)
	species.basic_attack.reach = reach
	actor.setup(species, team)
	_arena.add_child(actor)
	actor.global_position = at
	_controller.register(actor, 3 + team)
	return actor


func _used_bite(actor: BeastActor) -> bool:
	return not actor.state.cooldowns.is_ready(&"bite")


func test_uses_a_special_after_its_reaction_delay() -> void:
	var mine := _spawn(AI_TEAM, Vector3.ZERO, [_bite()])
	_spawn(0, Vector3(0, 0, -2))
	_start_trainer(_profile(0.4))
	await wait_seconds(0.2)
	assert_false(_used_bite(mine), "still reacting")
	await wait_seconds(0.5)
	assert_true(_used_bite(mine))


func test_never_commands_the_other_team() -> void:
	var player_beast := _spawn(0, Vector3.ZERO, [_bite()])
	_spawn(AI_TEAM, Vector3(0, 0, -2))
	_start_trainer(_profile(0.0))
	await wait_seconds(0.4)
	assert_false(_used_bite(player_beast))


func test_disabled_trainer_gives_no_orders() -> void:
	var mine := _spawn(AI_TEAM, Vector3.ZERO, [_bite()])
	_spawn(0, Vector3(0, 0, -2))
	_start_trainer(_profile(0.0))
	_trainer.enabled = false
	await wait_seconds(0.4)
	assert_false(_used_bite(mine))


func test_waits_until_the_battle_runs() -> void:
	var mine := _spawn(AI_TEAM, Vector3.ZERO, [_bite()])
	_spawn(0, Vector3(0, 0, -2))
	_controller.set_physics_process(false)
	_start_trainer(_profile(0.0))
	await wait_seconds(0.4)
	assert_false(_used_bite(mine))


func test_sets_the_ranged_stance_for_a_ranged_beast() -> void:
	var mine := _spawn(AI_TEAM, Vector3.ZERO, [], 7.0)
	_spawn(0, Vector3(0, 0, -8))
	var profile := _profile(0.0)
	profile.manage_stances = true
	_start_trainer(profile)
	await wait_seconds(0.3)
	assert_eq(mine.state.stance.id, &"keep_distance")


func test_profile_can_be_switched_during_battle() -> void:
	_spawn(AI_TEAM, Vector3.ZERO, [_bite()])
	_start_trainer(_profile())
	var hard: TrainerProfile = load("res://data/trainers/hard.tres")
	_trainer.set_profile(hard)
	assert_eq(_trainer.get_profile(), hard)
