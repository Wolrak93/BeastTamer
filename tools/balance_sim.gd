extends SceneTree
## Headless AI-vs-AI balance run (TODO item 10). Plays every line-up of the roster
## (data/species) against every other line-up, from both sides, with an AI trainer on each
## team, and prints win rate / damage per beast and battle durations.
##
## Run via ./scripts/balance.ps1 (fixed frame rate: game time runs as fast as the CPU allows).
## Arguments after "--": --trainer=<id> (default normal), --runs=<n> (default 1),
## --team-size=<n> (default 2), --timeout=<game seconds> (default 120).

const SCENE_PATH := "res://battle/sandbox/actor_sandbox.tscn"
const SPECIES_DIR := "res://data/species"

var _stats := BalanceStats.new()


func _init() -> void:
	var options := _parse_args()
	var roster := _load_roster()
	var ids: Array = roster.keys()
	ids.sort()
	var trainer: TrainerProfile = load("res://data/trainers/%s.tres" % options.trainer)
	var matchups := BalanceStats.matchups(ids, options.team_size)
	print(
		(
			"Balance run: %d beasts, %d match-ups x %d run(s), trainer %s"
			% [ids.size(), matchups.size(), options.runs, options.trainer]
		)
	)
	for run in options.runs:
		for matchup: Array in matchups:
			await _play(matchup, roster, trainer, options.timeout)
	print(_stats.report())
	quit(1 if _stats.get_battle_count() == 0 else 0)


func _play(lineups: Array, roster: Dictionary, trainer: TrainerProfile, timeout: float) -> void:
	var setup := BattleSetup.new()
	for lineup: Array in lineups:
		var beasts := lineup.map(func(id: StringName) -> BeastSpeciesData: return roster[id])
		setup.teams.append(TeamSetup.from_species(beasts, trainer))
	var scene: Node = (load(SCENE_PATH) as PackedScene).instantiate()
	scene.setup = setup
	root.add_child(scene)
	await process_frame  # let the scene run _ready
	var manager: BattleManager = scene.find_children("*", "BattleManager", true, false)[0]
	var controller: BeastAIController = (
		scene.find_children("*", "BeastAIController", true, false)[0]
	)
	controller.hit.connect(_on_hit)
	while manager.get_phase() != BattleManager.Phase.OVER and manager.get_fight_time() < timeout:
		await physics_frame
	_stats.record_battle(lineups, manager.get_winner(), manager.get_fight_time())
	scene.queue_free()
	await process_frame


func _on_hit(
	attacker: BeastActor, target: BeastActor, result: DamageCalculator.Result, ability: AbilityData
) -> void:
	_stats.record_damage(attacker.state.species.id, result.amount)
	_stats.record_damage_taken(target.state.species.id, result.amount)
	_stats.record_ability_damage(ability.id, result.amount)


func _load_roster() -> Dictionary:
	var roster := {}
	for file in DirAccess.get_files_at(SPECIES_DIR):
		if file.ends_with(".tres"):
			var species: BeastSpeciesData = load(SPECIES_DIR.path_join(file))
			roster[species.id] = species
	return roster


func _parse_args() -> Dictionary:
	var options := {"trainer": "normal", "runs": 1, "team_size": 2, "timeout": 120.0}
	for arg in OS.get_cmdline_user_args():
		var parts := arg.trim_prefix("--").split("=")
		if parts.size() != 2:
			continue
		match parts[0]:
			"trainer":
				options.trainer = parts[1]
			"runs":
				options.runs = int(parts[1])
			"team-size":
				options.team_size = int(parts[1])
			"timeout":
				options.timeout = float(parts[1])
	return options
