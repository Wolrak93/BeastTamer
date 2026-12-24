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
## - --roster=species|starters|early|starters-vs-early (default species): the beasts that play, by
##   folder: data/species, data/starters or data/early_species. starters-vs-early plays only
##   line-ups of starters against line-ups of early species.
## - --early-level=<1–256> (default 0 = like the others): level of the early species
## - --team-size=<n> (default 2)
## - --timeout=<game seconds> (default 120)
## - --loadouts=default|random (default: default loadouts; random: every beast gets
##   MAX_SPECIALS random pool abilities, drawn anew for every battle)
## - --level=<1–256> (default 0 = StatConfig.default_level): level of every beast
## - --level-gap=<n> (default 0): team 0 is n levels above --level. Every pairing is played from
##   both sides, so every line-up is ahead once and behind once. The report gives the win rate of
##   the team that is ahead.
## - --genomes=<team 0>[,<team 1>] (default placeholder): where the beasts get their genomes from,
##   see GenomeSource: placeholder, random, wild, bred or perfect. Every beast except placeholders
##   also gets the automatic training of its level. The report then gives the win rates of the team
##   with the higher IV sum (IvLead) and of the healthier team (DefectLead). Placeholders cannot be
##   mixed with other sources.
## - --generations=<n> (default 8), --litter=<n> (default 2), --fresh-every=<n> (default 0),
##   --wanted=<n> (default 0): the lines of bred beasts, see BreedingLine and GenomeSource
## - --random-genomes=true: short for --genomes=random; not together with other sources

const SCENE_PATH := "res://battle/battle_scene.tscn"
const LOADOUT_MODES: Array[String] = ["default", "random"]
## --roster -> the folders whose species play.
const ROSTERS := {
	"species": [Roster.SPECIES_DIR],
	"starters": [Roster.STARTER_DIR],
	"early": [Roster.EARLY_DIR],
	"starters-vs-early": [Roster.STARTER_DIR, Roster.EARLY_DIR],
}
const MAX_LEVEL := 256

var _stats := BalanceStats.new()
var _rng := RandomNumberGenerator.new()
var _controller: BeastAIController
## One GenomeSource per team; empty = placeholders.
var _sources: Array[GenomeSource] = []
## Level of the early species in starters-vs-early; 0 = like every other beast.
var _early_level := 0
## Ids of the early species.
var _early_ids := []


func _init() -> void:
	var options := _parse_args()
	if not LOADOUT_MODES.has(options.loadouts):
		push_error("Unknown --loadouts=%s (use default or random)" % options.loadouts)
		quit(1)
		return
	if not ROSTERS.has(options.roster):
		push_error(
			(
				"Unknown --roster=%s (use species, starters, early or starters-vs-early)"
				% options.roster
			)
		)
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
	if options.early_level < 0 or options.early_level > MAX_LEVEL:
		push_error("Level out of range: --early-level=%d (0–%d)" % [options.early_level, MAX_LEVEL])
		quit(1)
		return
	if not _read_sources(options):
		push_error("Bad genome options, see tools/balance_sim.gd: %s" % options)
		quit(1)
		return
	var levels: Array[int] = [level + gap, level]
	_rng.randomize()
	var roster := _load_roster(ROSTERS[options.roster])
	_early_level = options.early_level
	for species in Roster.load_species(Roster.EARLY_DIR):
		_early_ids.append(species.id)
	var ids: Array = roster.keys()
	ids.sort()
	var trainer: TrainerProfile = load("res://data/trainers/%s.tres" % options.trainer)
	var matchups := BalanceStats.matchups(ids, options.team_size)
	if options.roster == "starters-vs-early":
		matchups = matchups.filter(_is_starters_against_early)
	print(
		(
			(
				"Balance run: %d beasts, %d match-ups x %d run(s), trainer %s, %s loadouts, "
				+ "levels %s, genomes %s"
			)
			% [
				ids.size(),
				matchups.size(),
				options.runs,
				options.trainer,
				options.loadouts,
				levels,
				_describe_sources(options),
			]
		)
	)
	var random: bool = options.loadouts == "random"
	var leader: int = 0 if gap > 0 else -1
	for run in options.runs:
		for matchup: Array in matchups:
			var setup := _setup_for(matchup, roster, trainer, random, levels)
			if not _sources.is_empty():
				_give_beasts(setup, config, xp_config)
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
			var own_level := _early_level > 0 and _early_ids.has(id)
			member.level = _early_level if own_level else levels[team_index]
			team.members.append(member)
		team.trainer = trainer
		setup.teams.append(team)
	return setup


## Fills [member _sources] from [param options]; false when they are not valid.
func _read_sources(options: Dictionary) -> bool:
	if options.random_genomes:
		if not options.genomes in [GenomeSource.PLACEHOLDER, GenomeSource.RANDOM]:
			return false
		options.genomes = GenomeSource.RANDOM
	var kinds: PackedStringArray = options.genomes.split(",")
	if kinds.size() == 1:
		kinds.append(kinds[0])
	if kinds.size() != 2 or not Array(kinds).all(GenomeSource.is_known):
		return false
	if kinds.has(GenomeSource.PLACEHOLDER):
		return kinds[0] == kinds[1]
	var smallest: int = 1 if options.fresh_every == 1 else 2
	var line_ok: bool = options.litter >= smallest and options.fresh_every >= 0
	var wanted_ok: bool = options.wanted >= 0 and options.wanted <= TrainingRules.AUTO_STATS
	if not line_ok or not wanted_ok or options.generations < 1:
		return false
	for kind in kinds:
		var line := BreedingLine.new(options.litter, options.fresh_every)
		var source := GenomeSource.new(kind, line, options.generations)
		source.wanted_stats = options.wanted
		_sources.append(source)
	return true


func _describe_sources(options: Dictionary) -> String:
	if not options.genomes.contains(GenomeSource.BRED):
		return options.genomes
	return (
		"%s (%d generations, litter %d, fresh mate every %d, wanted stats %d)"
		% [
			options.genomes,
			options.generations,
			options.litter,
			options.fresh_every,
			options.wanted,
		]
	)


## Gives [param setup] individual beasts: every member becomes a throw-away beast with a genome from
## the source of its team and the automatic training of its level. The battle scene keeps these
## beasts, so the leads are measured on the genomes that fight.
func _give_beasts(setup: BattleSetup, config: StatConfig, xp_config: XpConfig) -> void:
	var genetics: GeneticsConfig = load(GeneticsConfig.PATH)
	setup.individual_beasts = true
	for index in setup.teams.size():
		var members := setup.teams[index].members
		for slot in members.size():
			var member := members[slot]
			var level := member.get_level()
			var beast := _sources[index].create(
				member.species, level, _rng, config, xp_config, genetics
			)
			if not member.loadout.is_empty():
				beast.loadout.assign(member.loadout)
			members[slot] = TeamMember.of_beast(beast)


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
	_stats.iv_lead.record(IvLead.leader(setup), winner)
	_stats.defect_lead.record(DefectLead.leader(setup), winner)
	_stats.first_team.record(0, winner)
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


## Whether one line-up holds only starters and the other only early species.
func _is_starters_against_early(matchup: Array) -> bool:
	var early := matchup.map(
		func(lineup: Array) -> int:
			return lineup.filter(func(id: StringName) -> bool: return _early_ids.has(id)).size()
	)
	return (
		(early[0] == 0 and early[1] == matchup[1].size())
		or (early[1] == 0 and early[0] == matchup[0].size())
	)


func _load_roster(dirs: Array) -> Dictionary:
	var roster := {}
	for dir: String in dirs:
		for species in Roster.load_species(dir):
			roster[species.id] = species
	return roster


func _parse_args() -> Dictionary:
	var options := {
		"trainer": "normal",
		"runs": 1,
		"roster": "species",
		"team_size": 2,
		"timeout": 120.0,
		"loadouts": "default",
		"level": 0,
		"level_gap": 0,
		"early_level": 0,
		"random_genomes": false,
		"genomes": GenomeSource.PLACEHOLDER,
		"generations": 8,
		"litter": 2,
		"fresh_every": 0,
		"wanted": 0,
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
			"roster":
				options.roster = parts[1].to_lower()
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
			"early-level":
				options.early_level = int(parts[1])
			"random-genomes":
				options.random_genomes = parts[1].to_lower() == "true"
			"genomes":
				options.genomes = parts[1].to_lower()
			"generations":
				options.generations = int(parts[1])
			"litter":
				options.litter = int(parts[1])
			"fresh-every":
				options.fresh_every = int(parts[1])
			"wanted":
				options.wanted = int(parts[1])
	return options
