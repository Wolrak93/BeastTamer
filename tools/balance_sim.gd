extends SceneTree
## Headless AI-vs-AI balance run (Cycle 1 item 10, Cycle 2 spec §9). Plays every line-up of the
## roster (data/species) against every other line-up, from both sides, with an AI trainer on
## each team. It prints:
## - per beast: win rate, damage dealt and taken, healing
## - per ability: the win rate when equipped
## - battle durations, and one line per timeout (to find stalemates)
##
## Run via ./scripts/balance.ps1 (fixed frame rate: game time runs as fast as the CPU allows).
## Arguments after "--":
## - --trainer=<id> (default normal)
## - --runs=<n> (default 1)
## - --team-size=<n> (default 2)
## - --timeout=<game seconds> (default 120)
## - --loadouts=default|random (default: default loadouts; random: every beast gets
##   MAX_SPECIALS random pool abilities, drawn anew for every battle)
## - --level=<1–256> (default 0 = StatConfig.default_level): level of every beast
## - --level-gap=<n> (default 0): team 0 is n levels above --level. Every pairing is played from
##   both sides, so every line-up is ahead once and behind once. The report gives the win rate of
##   the team that is ahead.
## - --random-genomes=true|false (default false): every beast gets a random genome and the
##   automatic training of its level (BattleSetup.individual_beasts), and the report gives the
##   win rate of the team with the higher IV sum (IvLead)

const SCENE_PATH := "res://battle/battle_scene.tscn"
const LOADOUT_MODES: Array[String] = ["default", "random"]
const MAX_LEVEL := 256

var _stats := BalanceStats.new()
var _rng := RandomNumberGenerator.new()
var _controller: BeastAIController


func _init() -> void:
	var options := _parse_args()
	if not LOADOUT_MODES.has(options.loadouts):
		push_error("Unknown --loadouts=%s (use default or random)" % options.loadouts)
		quit(1)
		return
	var config: StatConfig = load(BeastActor.STAT_CONFIG_PATH)
	var xp_config: XpConfig = load(XpConfig.PATH)
	var level: int = options.level if options.level > 0 else config.default_level
	var gap: int = options.level_gap
	if level < 1 or gap < 0 or level + gap > MAX_LEVEL:
		push_error(
			"Levels out of range: --level=%d --level-gap=%d (1–%d)" % [level, gap, MAX_LEVEL]
		)
		quit(1)
		return
	var levels: Array[int] = [level + gap, level]
	_rng.randomize()
	var roster := _load_roster()
	var ids: Array = roster.keys()
	ids.sort()
	var trainer: TrainerProfile = load("res://data/trainers/%s.tres" % options.trainer)
	var matchups := BalanceStats.matchups(ids, options.team_size)
	print(
		(
			"Balance run: %d beasts, %d match-ups x %d run(s), trainer %s, %s loadouts, levels %s, %s"
			% [
				ids.size(),
				matchups.size(),
				options.runs,
				options.trainer,
				options.loadouts,
				levels,
				"random genomes" if options.random_genomes else "placeholders",
			]
		)
	)
	var random: bool = options.loadouts == "random"
	var leader: int = 0 if gap > 0 else -1
	for run in options.runs:
		for matchup: Array in matchups:
			var setup := _setup_for(matchup, roster, trainer, random, levels)
			if options.random_genomes:
				setup = _with_random_genomes(setup, config, xp_config)
			await _play(matchup, setup, options.timeout, leader)
	print(_stats.report())
	quit(1 if _stats.get_battle_count() == 0 else 0)


## One team per line-up. Each beast gets its default loadout, or a random one when
## [param random] is set, and the level of its team from [param levels].
func _setup_for(
	lineups: Array, roster: Dictionary, trainer: TrainerProfile, random: bool, levels: Array[int]
) -> BattleSetup:
	var setup := BattleSetup.new()
	for team_index in lineups.size():
		var team := TeamSetup.new()
		for id: StringName in lineups[team_index]:
			var species: BeastSpeciesData = roster[id]
			var loadout: Array = RandomLoadout.draw(species, _rng) if random else []
			var member := TeamMember.of(species, loadout)
			member.level = levels[team_index]
			team.members.append(member)
		team.trainer = trainer
		setup.teams.append(team)
	return setup


## [param setup] with individual beasts: every member becomes a throw-away instance with a random
## genome and the automatic training of its level (BattleSetup.resolved). The battle scene keeps
## these instances when it resolves the setup again, so the IV lead is measured on the genomes
## that fight.
func _with_random_genomes(
	setup: BattleSetup, config: StatConfig, xp_config: XpConfig
) -> BattleSetup:
	setup.individual_beasts = true
	var genetics := load(GeneticsConfig.PATH) as GeneticsConfig
	return setup.resolved([], _rng, config, xp_config, genetics)


## [param leader]: the team with the higher level, or -1 when both teams have the same level.
func _play(lineups: Array, setup: BattleSetup, timeout: float, leader: int) -> void:
	var scene: Node = (load(SCENE_PATH) as PackedScene).instantiate()
	scene.setup = setup
	root.add_child(scene)
	await process_frame  # let the scene run _ready
	var manager: BattleManager = scene.find_children("*", "BattleManager", true, false)[0]
	_controller = scene.find_children("*", "BeastAIController", true, false)[0]
	_controller.hit.connect(_on_hit)
	_controller.healed.connect(_on_healed)
	while manager.get_phase() != BattleManager.Phase.OVER and manager.get_fight_time() < timeout:
		await physics_frame
	var winner := manager.get_winner()
	_stats.record_battle(lineups, winner, manager.get_fight_time())
	_stats.abilities.record_loadouts(AbilityStats.team_loadouts(setup), winner)
	var iv_leader := IvLead.leader(setup)
	if iv_leader >= 0:
		_stats.iv_lead.record(iv_leader, winner)
	if leader >= 0:
		_stats.record_level_lead(leader, winner)
	if winner == BattleRules.ONGOING:
		print(_timeout_line(setup))
	scene.queue_free()
	await process_frame


func _on_hit(
	attacker: BeastActor, target: BeastActor, result: DamageCalculator.Result, ability: AbilityData
) -> void:
	_stats.record_damage(attacker.state.species.id, result.amount)
	_stats.record_damage_taken(target.state.species.id, result.amount)
	_stats.abilities.record_damage(ability.id, result.amount)
	# The hit signal comes before the knockback, so a target that is still casting now is
	# interrupted by this hit. The knockback condition mirrors AbilityRunner._hit
	# (battle/abilities/ability_runner.gd) and must stay in step with it.
	var knocks_back := ability.effect == AbilityData.Effect.KNOCKBACK and not result.evaded
	if knocks_back and target.state.is_alive() and _controller.is_casting(target):
		_stats.abilities.record_interrupt(ability.id)


func _on_healed(healer: BeastActor, _target: BeastActor, amount: int, ability: AbilityData) -> void:
	_stats.record_healing(healer.state.species.id, amount)
	_stats.abilities.record_healing(ability.id, amount)


## A battle that ran out of time: every beast with its team and HP, and the loadouts.
func _timeout_line(setup: BattleSetup) -> String:
	var beasts: Array[String] = []
	for actor in _controller.get_actors():
		var state := actor.state
		beasts.append(
			(
				"%s (team %d) %d/%d HP"
				% [state.species.id, state.team, roundi(state.hp), roundi(state.max_hp)]
			)
		)
	return "Timeout: %s · loadouts %s" % [", ".join(beasts), AbilityStats.team_loadouts(setup)]


func _load_roster() -> Dictionary:
	var roster := {}
	for species in Roster.load_species():
		roster[species.id] = species
	return roster


func _parse_args() -> Dictionary:
	var options := {
		"trainer": "normal",
		"runs": 1,
		"team_size": 2,
		"timeout": 120.0,
		"loadouts": "default",
		"level": 0,
		"level_gap": 0,
		"random_genomes": false,
	}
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
			"loadouts":
				options.loadouts = parts[1].to_lower()
			"level":
				options.level = int(parts[1])
			"level-gap":
				options.level_gap = int(parts[1])
			"random-genomes":
				options.random_genomes = parts[1].to_lower() == "true"
	return options
