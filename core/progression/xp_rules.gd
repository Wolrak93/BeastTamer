class_name XpRules
extends RefCounted
## XP rules (Individual beasts spec §5): the XP curve, the level of an XP total and the XP of a
## battle. Pure functions; the values come from an XpConfig.


## Total XP a beast needs for [param level]: floor(curve_scale · level ^ curve_exponent) −
## floor(curve_scale), so 0 at level 1 (spec §5.1).
static func total_xp(level: int, config: XpConfig) -> int:
	var raw := config.curve_scale * pow(float(level), config.curve_exponent)
	return floori(raw) - floori(config.curve_scale)
