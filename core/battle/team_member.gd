class_name TeamMember
extends Resource
## One slot of a team (Cycle 2 spec §3.2): a species and the abilities it takes into battle,
## or a random species drawn when the battle starts.

## The species in this slot; unused when [member random] is set.
@export var species: BeastSpeciesData
## Equipped abilities in slot order (Q, W, E, R), picked from the species' ability pool.
## Empty = the species' default loadout ([member BeastSpeciesData.specials]).
@export var loadout: Array[AbilityData] = []
## The species is drawn from the roster when the battle starts (with its default loadout).
@export var random := false
## The creature type of a training dummy in this slot; used only when [member species] is a
## training dummy.
@export var dummy_type: CreatureTypeData
## Beast level 1–256 (Combat model v2 spec §2); 0 = StatConfig.default_level. The team select
## screen sets one level per team.
@export_range(0, 256) var level := 0


## A member with [param beast] and [param abilities] (empty = default loadout).
static func of(beast: BeastSpeciesData, abilities: Array = []) -> TeamMember:
	var member := TeamMember.new()
	member.species = beast
	member.loadout.assign(abilities)
	return member


## A member whose species is drawn when the battle starts.
static func random_pick() -> TeamMember:
	var member := TeamMember.new()
	member.random = true
	return member


## The abilities this member fights with: [member loadout], or the default loadout if empty.
func get_loadout() -> Array[AbilityData]:
	return loadout if not loadout.is_empty() else species.specials
