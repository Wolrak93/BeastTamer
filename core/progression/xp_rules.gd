class_name XpRules
extends RefCounted
## XP rules (Individual beasts spec §5): the XP curve, the level of an XP total and the XP of a
## battle. Pure functions; the values come from an XpConfig.

## Exclusive upper bound for XP totals (2^53): JSON saves store numbers as doubles, which hold
## integers exactly only below it. DataValidator.validate_xp_config keeps the curve below it.
const MAX_TOTAL_XP := 9007199254740992.0


## Total XP a beast needs for [param level]: floor(curve_scale · level ^ curve_exponent) −
## floor(curve_scale), so 0 at level 1 (spec §5.1).
static func total_xp(level: int, config: XpConfig) -> int:
	var raw := config.curve_scale * pow(float(level), config.curve_exponent)
	return floori(raw) - floori(config.curve_scale)


## The highest level (1–256) whose total XP is at most [param xp].
static func level_for_xp(xp: int, config: XpConfig) -> int:
	var level := StatFormula.MIN_LEVEL
	while level < StatFormula.MAX_LEVEL and total_xp(level + 1, config) <= xp:
		level += 1
	return level


## XP one own beast at [param own_level] gets from a battle (spec §5.2): per defeated enemy
## xp_per_level · enemy level · clamp((enemy level / own level) ^ ratio_exponent, ratio_min,
## ratio_max); a win multiplies the sum by win_bonus. Rounded once at the end. Every level must be
## at least 1.
static func battle_xp(
	own_level: int, defeated_levels: Array[int], won: bool, config: XpConfig
) -> int:
	assert(own_level >= StatFormula.MIN_LEVEL, "own level must be >= 1")
	var total := 0.0
	for enemy_level in defeated_levels:
		assert(enemy_level >= StatFormula.MIN_LEVEL, "enemy level must be >= 1")
		var ratio := float(enemy_level) / float(own_level)
		var factor := clampf(pow(ratio, config.ratio_exponent), config.ratio_min, config.ratio_max)
		total += config.xp_per_level * enemy_level * factor
	if won:
		total *= config.win_bonus
	return roundi(total)


## How far [param xp] has filled [param level] (the XP bar, spec §7.2): 0 at the level's total
## XP, towards 1 just before the next level; always 1 at level 256.
static func level_progress(xp: int, level: int, config: XpConfig) -> float:
	if level >= StatFormula.MAX_LEVEL:
		return 1.0
	var start := total_xp(level, config)
	var span := total_xp(level + 1, config) - start
	return clampf(float(xp - start) / span, 0.0, 1.0)
