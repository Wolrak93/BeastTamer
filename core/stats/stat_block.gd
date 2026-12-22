class_name StatBlock
extends RefCounted
## The nine computed stats of one beast in battle, with its level and the damage multiplier
## of its level (Combat model v2 spec §3.2, §4.2). It also holds the values derived from them
## once per beast: move speed, cooldown factor and dodge reference (spec §3.4, §3.5).

var level: int
## Multiplies the damage of this beast's attacks (StatFormula.level_factor).
var level_factor: float
## Meters per second from Speed (StatFormula.move_speed).
var move_speed: float
## Multiplies every cooldown this beast starts (StatFormula.cooldown_factor).
var cooldown_factor: float
## The reference stat of this beast's level: a defender whose Reflex equals it dodges this
## beast's telegraphed attacks half of the time before stance (Combat model v2 spec §3.5).
var dodge_reference: int
var _values: Array[int] = []


## [param values]: one value per Stat.Type, in Stat.Type order. The other arguments are the
## precomputed values of [method compute].
func _init(
	beast_level: int,
	values: Array[int],
	factor: float,
	move: float,
	cooldown: float,
	reference: int,
) -> void:
	assert(values.size() == Stat.Type.size(), "StatBlock needs one value per stat")
	assert(values.all(func(v: int) -> bool: return v >= 1), "StatBlock values must be >= 1")
	level = beast_level
	_values = values.duplicate()
	level_factor = factor
	move_speed = move
	cooldown_factor = cooldown
	dodge_reference = reference


## The stats of [param species] at [param beast_level]. [param ivs] and [param training] hold one
## value per Stat.Type, in Stat.Type order (a beast's IVs and training, Individual beasts spec
## §4.4); an empty array means the placeholder of [param config] for every stat. [param defects]:
## the defective genes per stat (Breeding spec §5); empty = none.
static func compute(
	species: BeastSpeciesData,
	beast_level: int,
	config: StatConfig,
	ivs: Array[int] = [],
	training: Array[int] = [],
	defects: Array[int] = [],
) -> StatBlock:
	assert(ivs.is_empty() or ivs.size() == Stat.Type.size(), "StatBlock needs one IV per stat")
	assert(
		training.is_empty() or training.size() == Stat.Type.size(),
		"StatBlock needs one training value per stat"
	)
	assert(
		defects.is_empty() or defects.size() == Stat.Type.size(),
		"StatBlock needs one defect count per stat"
	)
	var values: Array[int] = []
	for stat in Stat.all():
		var base := species.get_base(stat)
		var iv: int = config.iv_placeholder if ivs.is_empty() else ivs[stat]
		var trained: int = config.training_placeholder if training.is_empty() else training[stat]
		var value := (
			StatFormula.hp(base, iv, trained, beast_level)
			if stat == Stat.Type.HP
			else StatFormula.stat(base, iv, trained, beast_level)
		)
		if not defects.is_empty() and defects[stat] > 0:
			value = StatFormula.weakened(value, defects[stat], config)
		values.append(value)
	var speed := values[Stat.Type.SPEED]
	var factor := StatFormula.level_factor(beast_level, config)
	var move := StatFormula.move_speed(speed, beast_level, config)
	var cooldown := StatFormula.cooldown_factor(speed, beast_level, config)
	var reference := StatFormula.reference_stat(beast_level, config)
	return StatBlock.new(beast_level, values, factor, move, cooldown, reference)


## The value of [param stat] (a Stat.Type).
func get_value(stat: int) -> int:
	assert(stat >= 0 and stat < _values.size(), "Unknown stat %d" % stat)
	return _values[stat]
