class_name BeastInfo
extends RefCounted
## Text for the team select info box (Combat model v2 spec §8.2): a beast's nine stats at its
## level, grouped by attack category, with what Speed means in battle.


## Six lines: name and level, HP, the three attack / defence pairs, Speed (move speed and
## cooldown factor) and Reflex.
static func describe(species: BeastSpeciesData, stats: StatBlock) -> String:
	var lines: Array[String] = [
		"%s · Level %d" % [species.display_name, stats.level],
		"HP %d" % stats.get_value(Stat.Type.HP),
		_pair("Melee", stats, Stat.Type.STRENGTH, Stat.Type.TOUGHNESS),
		_pair("Ranged", stats, Stat.Type.PRECISION, Stat.Type.AGILITY),
		_pair("Mental", stats, Stat.Type.WILLPOWER, Stat.Type.RESOLVE),
		(
			"Speed %d (%s m/s, cooldowns ×%s) · Reflex %d"
			% [
				stats.get_value(Stat.Type.SPEED),
				_num(stats.move_speed),
				_num(stats.cooldown_factor),
				stats.get_value(Stat.Type.REFLEX),
			]
		),
	]
	return "\n".join(lines)


static func _pair(category: String, stats: StatBlock, attack: int, defence: int) -> String:
	return (
		"%s: %s %d / %s %d"
		% [
			category,
			Stat.display_name(attack),
			stats.get_value(attack),
			Stat.display_name(defence),
			stats.get_value(defence),
		]
	)


## [param value] with up to 2 decimals and no trailing zeros: 4.20 → "4.2".
static func _num(value: float) -> String:
	return ("%.2f" % value).rstrip("0").rstrip(".")
