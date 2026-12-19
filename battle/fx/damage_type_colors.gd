class_name DamageTypeColors
extends RefCounted
## Display colors per damage type (projectiles, effects). Presentation only.

const D = DamageType.Type
const COLORS := {
	D.SLASHING: Color(0.85, 0.85, 0.9),
	D.PIERCING: Color(0.75, 0.6, 0.35),
	D.BLUDGEONING: Color(0.6, 0.5, 0.4),
	D.FIRE: Color(1.0, 0.45, 0.1),
	D.COLD: Color(0.55, 0.85, 1.0),
	D.LIGHTNING: Color(1.0, 0.95, 0.3),
	D.ACID: Color(0.6, 1.0, 0.2),
	D.POISON: Color(0.6, 0.3, 0.85),
	D.SONIC: Color(0.9, 0.7, 1.0),
	D.NECROTIC: Color(0.35, 0.2, 0.4),
	D.RADIANT: Color(1.0, 0.95, 0.7),
	D.PSYCHIC: Color(1.0, 0.4, 0.8),
	D.WATER: Color(0.15, 0.45, 0.95),
}


## Color of the first damage type, or white for non-damaging abilities.
static func for_ability(ability: AbilityData) -> Color:
	if ability.damage_types.is_empty():
		return Color.WHITE
	return COLORS.get(ability.damage_types[0], Color.WHITE)
