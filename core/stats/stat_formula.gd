class_name StatFormula
extends RefCounted
## Stat formulas of Combat model v2 (spec §3.2–§4.2). Pure functions; balancing values come
## from a StatConfig.
##
##   stat = floor((2 * base + iv + training) * level / 256) + 5
##   hp   = floor((2 * base + iv + training) * level / 256) + level + 10
##   level_factor = damage_scale * reference_hp(level) / 100

const MIN_LEVEL := 1
const MAX_LEVEL := 256
const MIN_BASE := 1
const MAX_BASE := 255
const MAX_IV := 31
const MAX_TRAINING := 63
## Flat bonus of every stat except HP.
const STAT_BONUS := 5
## Flat bonus of HP (on top of the level).
const HP_BONUS := 10
## Reference HP at which the level factor equals StatConfig.damage_scale.
const LEVEL_FACTOR_HP := 100.0
## Divisor of the stat formula (levels are measured in 256ths).
const LEVEL_DIVISOR := 256.0


static func stat(base: int, iv: int, training: int, level: int) -> int:
	return _scaled(base, iv, training, level) + STAT_BONUS


static func hp(base: int, iv: int, training: int, level: int) -> int:
	return _scaled(base, iv, training, level) + level + HP_BONUS


## A non-HP stat of an average beast (base = reference_base, IV placeholder, no training).
static func reference_stat(level: int, config: StatConfig) -> int:
	return stat(config.reference_base, config.iv_placeholder, 0, level)


## HP of an average beast at [param level].
static func reference_hp(level: int, config: StatConfig) -> int:
	return hp(config.reference_base, config.iv_placeholder, 0, level)


## Damage multiplier of an attacker at [param level]; grows like HP, so same-level fights
## last equally long at every level.
static func level_factor(level: int, config: StatConfig) -> float:
	return config.damage_scale * reference_hp(level, config) / LEVEL_FACTOR_HP


static func _scaled(base: int, iv: int, training: int, level: int) -> int:
	return floori(float(2 * base + iv + training) * level / LEVEL_DIVISOR)
