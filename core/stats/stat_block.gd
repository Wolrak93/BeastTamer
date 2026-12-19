class_name StatBlock
extends RefCounted
## The nine computed stats of one beast in battle, with its level and the damage multiplier
## of its level (Combat model v2 spec §3.2, §4.2).

var level: int
## Multiplies the damage of this beast's attacks (StatFormula.level_factor).
var level_factor: float
var _values: Array[int] = []


## [param values]: one value per Stat.Type, in Stat.Type order.
func _init(beast_level: int, values: Array[int], factor: float) -> void:
	assert(values.size() == Stat.Type.size(), "StatBlock needs one value per stat")
	assert(values.all(func(v: int) -> bool: return v >= 1), "StatBlock values must be >= 1")
	level = beast_level
	_values = values.duplicate()
	level_factor = factor


## The stats of [param species] at [param beast_level], with the IV and training
## placeholders of [param config].
static func compute(species: BeastSpeciesData, beast_level: int, config: StatConfig) -> StatBlock:
	var iv := config.iv_placeholder
	var training := config.training_placeholder
	var values: Array[int] = []
	for stat in Stat.all():
		var base := species.get_base(stat)
		if stat == Stat.Type.HP:
			values.append(StatFormula.hp(base, iv, training, beast_level))
		else:
			values.append(StatFormula.stat(base, iv, training, beast_level))
	return StatBlock.new(beast_level, values, StatFormula.level_factor(beast_level, config))


## The value of [param stat] (a Stat.Type).
func get_value(stat: int) -> int:
	assert(stat >= 0 and stat < _values.size(), "Unknown stat %d" % stat)
	return _values[stat]
