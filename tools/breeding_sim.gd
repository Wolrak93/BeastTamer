extends SceneTree
## Headless simulation of breeding lines (Breeding spec §10 item 6): how IVs and defects develop
## over the generations, one table per way of breeding. No battles.
##
## Run via ./scripts/breeding.ps1. Arguments after "--":
## - --lines=<n> (default 300): independent lines per table
## - --generations=<n> (default 12)
## - --level=<1–256> (default 0 = StatConfig.default_level): level of the column Strength
## - --way=<1–9> (default 0 = all): only this table of WAYS
## - --seed=<n> (default 1): the same seed gives the same tables

## Two stats for the ways that select by few IVs. Which ones does not matter: all stat genes follow
## the same rules.
const TWO_STATS: Array[int] = [Stat.Type.STRENGTH, Stat.Type.TOUGHNESS]
## Name, children per generation, fresh mate every n generations, wanted stats (see BreedingLine).
const WAYS := [
	["Siblings only, no selection", 2, 0, []],
	["Fresh mates only, no selection", 1, 1, []],
	["Siblings, a fresh mate every 3rd generation, no selection", 2, 3, []],
	["Siblings only, best of 8 by all IVs", 8, 0, []],
	["Fresh mates only, best of 8 by all IVs", 8, 1, []],
	["Siblings, a fresh mate every 3rd generation, best of 8 by all IVs", 8, 3, []],
	["Siblings only, best of 8 by two IVs", 8, 0, TWO_STATS],
	["Fresh mates only, best of 8 by two IVs", 8, 1, TWO_STATS],
	["Siblings, a fresh mate every 3rd generation, best of 8 by two IVs", 8, 3, TWO_STATS],
]
const SHOWN_GENERATIONS := [0, 1, 2, 3, 4, 5, 6, 8, 10, 12, 15, 20, 30]


func _init() -> void:
	var options := _parse_args()
	var config: StatConfig = load(BeastActor.STAT_CONFIG_PATH)
	var genetics: GeneticsConfig = load(GeneticsConfig.PATH)
	var level: int = options.level if options.level > 0 else config.default_level
	var level_ok := level >= StatFormula.MIN_LEVEL and level <= StatFormula.MAX_LEVEL
	var way_ok: bool = options.way >= 0 and options.way <= WAYS.size()
	if options.lines < 1 or options.generations < 1 or not level_ok or not way_ok:
		push_error("Bad options: %s" % options)
		quit(1)
		return
	print(
		(
			"Breeding lines: %d per table, mutation %.1f %%, wild %.1f %% broken, level %d, seed %d"
			% [
				options.lines,
				genetics.mutation_chance * 100.0,
				genetics.wild_broken_chance * 100.0,
				level,
				options.seed,
			]
		)
	)
	for way: Array in WAYS if options.way == 0 else [WAYS[options.way - 1]]:
		var rng := RandomNumberGenerator.new()
		rng.seed = options.seed
		var line := BreedingLine.new(way[1], way[2])
		line.wanted.assign(way[3])
		var stats := BreedingLineStats.new(config, level, line.wanted)
		for i in options.lines:
			stats.record(line.run(options.generations, genetics, rng))
		print("\n%s\n%s" % [way[0], stats.report(SHOWN_GENERATIONS)])
	quit()


func _parse_args() -> Dictionary:
	var options := {"lines": 300, "generations": 12, "level": 0, "way": 0, "seed": 1}
	for arg in OS.get_cmdline_user_args():
		var parts := arg.trim_prefix("--").split("=")
		if parts.size() == 2 and options.has(parts[0]):
			options[parts[0]] = int(parts[1])
	return options
