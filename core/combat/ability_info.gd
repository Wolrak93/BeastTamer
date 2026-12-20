class_name AbilityInfo
extends RefCounted
## Text for the team select info box (Cycle 2 spec §4): an ability's values and effect,
## and its type multiplier against an enemy.

const _CATEGORY_NAMES := {
	AbilityData.Category.MELEE: "Melee",
	AbilityData.Category.RANGED: "Ranged",
	AbilityData.Category.MENTAL: "Mental",
}


## Name, damage types and category, shape and reach, power / cooldown / wind-up, and the effect (if
## any), one per line. [param heal_decay]: CombatConfig.heal_decay, shown for heals.
## [param cooldown_factor]: the user's StatBlock.cooldown_factor (1 = the base cooldown).
static func describe(ability: AbilityData, heal_decay: float, cooldown_factor := 1.0) -> String:
	var lines: Array[String] = [ability.display_name, _damage_types(ability), _shape(ability)]
	var timing := "Wind-up %s s" % _num(ability.wind_up) if ability.wind_up > 0.0 else "Instant"
	lines.append(
		(
			"Power %s · Cooldown %s s · %s"
			% [_num(ability.power), _num(ability.cooldown * cooldown_factor), timing]
		)
	)
	if ability.effect != AbilityData.Effect.NONE:
		lines.append(_effect(ability, heal_decay))
	return "\n".join(lines)


## The type multiplier of [param ability] used by a beast of [param attacker_types] against
## [param defender_types] (CreatureTypeData arrays): "×1.5 effective", "×0.5 resisted",
## "×1 neutral", "immune", or "no damage" for abilities without damage.
static func matchup(
	ability: AbilityData, attacker_types: Array, defender_types: Array, chart: TypeChart
) -> String:
	if not ability.is_damaging():
		return "no damage"
	var multiplier := chart.get_multiplier(ability.damage_types, attacker_types, defender_types)
	if is_zero_approx(multiplier):
		return "immune"
	if is_equal_approx(multiplier, 1.0):
		return "×1 neutral"
	var label := "effective" if multiplier > 1.0 else "resisted"
	return "×%s %s" % [_num(multiplier), label]


## "vs <enemy>: <matchup>" for the enemy in [param member] (a team slot; null = empty).
## Random and empty slots are "unknown"; a dummy is named with its creature type.
static func against(
	ability: AbilityData, attacker_types: Array, member: TeamMember, chart: TypeChart
) -> String:
	if member == null:
		return "vs empty slot: unknown"
	if member.random:
		return "vs Random: unknown"
	var defender_types: Array = member.species.creature_types
	var enemy_name := member.species.display_name
	if member.species.training_dummy and member.dummy_type != null:
		defender_types = [member.dummy_type]
		enemy_name = "%s (%s)" % [enemy_name, member.dummy_type.display_name]
	return "vs %s: %s" % [enemy_name, matchup(ability, attacker_types, defender_types, chart)]


## "Fire + Slashing · Melee"; "No damage" for abilities without damage.
static func _damage_types(ability: AbilityData) -> String:
	if ability.damage_types.is_empty():
		return "No damage"
	var names := PackedStringArray()
	for damage_type in ability.damage_types:
		names.append(DamageType.display_name(damage_type))
	var types := " + ".join(names)
	if not _CATEGORY_NAMES.has(ability.category):
		return types
	return "%s · %s" % [types, _CATEGORY_NAMES[ability.category]]


static func _shape(ability: AbilityData) -> String:
	match ability.shape:
		AbilityData.Shape.SINGLE, AbilityData.Shape.PROJECTILE:
			var kind := (
				"Single target" if ability.shape == AbilityData.Shape.SINGLE else "Projectile"
			)
			return "%s, reach %s m" % [kind, _num(ability.reach)]
		AbilityData.Shape.CONE:
			return "Cone %s m, %s°" % [_num(ability.area_size), _num(ability.cone_angle)]
		AbilityData.Shape.CIRCLE:
			if ability.reach > 0.0:
				return "Circle %s m, reach %s m" % [_num(ability.area_size), _num(ability.reach)]
			return "Circle %s m around itself" % _num(ability.area_size)
		AbilityData.Shape.DASH:
			return "Dash %s m" % _num(ability.reach)
	return "Self"


static func _effect(ability: AbilityData, heal_decay: float) -> String:
	var percent := roundi(ability.effect_magnitude * 100.0)
	var seconds := _num(ability.effect_duration)
	var texts := {
		AbilityData.Effect.IMMOBILIZE: "Immobilize for %s s" % seconds,
		AbilityData.Effect.TAUNT: "Taunt for %s s" % seconds,
		AbilityData.Effect.SHIELD: "Shield: -%d %% damage taken for %s s" % [percent, seconds],
		AbilityData.Effect.BUFF: "Buff: +%d %% damage dealt for %s s" % [percent, seconds],
		AbilityData.Effect.HEAL:
		"Heal %d %% of max HP (-%d %% per use)" % [percent, roundi((1.0 - heal_decay) * 100.0)],
		AbilityData.Effect.SLOW: "Slow: -%d %% move speed for %s s" % [percent, seconds],
		AbilityData.Effect.KNOCKBACK: "Knockback %s m" % _num(ability.effect_magnitude),
		AbilityData.Effect.WEAKEN: "Weaken: +%d %% damage taken for %s s" % [percent, seconds],
	}
	return texts.get(ability.effect, "")


## [param value] with up to 2 decimals and no trailing zeros: 2.0 → "2", 0.60 → "0.6".
static func _num(value: float) -> String:
	return ("%.2f" % value).rstrip("0").rstrip(".")
