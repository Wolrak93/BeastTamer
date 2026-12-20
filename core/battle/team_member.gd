class_name TeamMember
extends Resource
## One slot of a team (Cycle 2 spec §3.2): a species and the abilities it takes into battle, an
## individual beast (Individual beasts spec §7.1), or a random species drawn when the battle
## starts.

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

## The individual beast in this slot (Individual beasts spec §7.1); null for a species member.
## For own members it is the collection's beast itself, not a copy: level and loadout then come
## from it. Not exported: beasts live in a save, not in data/battles.
var beast: BeastInstance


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


## A member holding [param instance]; its species is the beast's.
static func of_beast(instance: BeastInstance) -> TeamMember:
	var member := TeamMember.new()
	member.species = instance.species
	member.beast = instance
	return member


## The abilities this member fights with: the beast's loadout, or [member loadout]; an empty
## loadout means the default loadout.
func get_loadout() -> Array[AbilityData]:
	if beast != null:
		return beast.get_loadout()
	return loadout if not loadout.is_empty() else species.specials


## The loadout as chosen, the array itself to edit in place: the beast's or [member loadout]
## (empty = the default loadout).
func get_chosen_loadout() -> Array[AbilityData]:
	return beast.loadout if beast != null else loadout


## The level this member fights at: the beast's, else [member level] (0 = default level).
func get_level() -> int:
	return beast.level if beast != null else level


## The beast's name (nickname or species name), else the species name.
func get_display_name() -> String:
	return beast.get_display_name() if beast != null else species.display_name
