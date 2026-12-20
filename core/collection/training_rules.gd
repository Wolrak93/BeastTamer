class_name TrainingRules
extends RefCounted
## Training rules (Individual beasts spec §4): the training budget of a level and the automatic
## distribution that enemies, starters and generated beasts get. Pure functions; the limits come
## from a StatConfig.

## Stats the automatic distribution fills: the species' highest base values.
const AUTO_STATS := 4


## Training points a beast has earned at [param level]: one per level-up up to
## StatConfig.training_last_level, so 0 at level 1 and 199 from level 200 on (spec §4.2).
static func budget(level: int, config: StatConfig) -> int:
	return maxi(mini(level, config.training_last_level) - 1, 0)


## The AUTO_STATS stats (Stat.Type) with the highest base values of [param species], highest
## first; on a tie the lower Stat.Type comes first.
static func focus_order(species: BeastSpeciesData) -> Array[int]:
	var stats := Stat.all()
	stats.sort_custom(
		func(a: int, b: int) -> bool:
			var base_a := species.get_base(a)
			var base_b := species.get_base(b)
			return base_a > base_b or (base_a == base_b and a < b)
	)
	var order: Array[int] = []
	order.assign(stats.slice(0, AUTO_STATS))
	return order
