class_name BeastSpeciesData
extends Resource
## Static definition of a beast species (design spec §5.3). Runtime values live in BeastState.

const MAX_SPECIALS := 4
## Most abilities a species can know (its ability pool); loadouts are picked from it
## (Combat model v2 spec §5.3).
const MAX_POOL := 7

@export var id: StringName
@export var display_name: String
## One or two sentences for the player, shown when picking a starter (New game spec §3.2).
@export_multiline var description := ""
## 1–2 creature types.
@export var creature_types: Array[CreatureTypeData] = []
## A training dummy (Cycle 2 spec §7): never dies, never acts. Its creature type is set per
## team slot (TeamMember.dummy_type). Lives in data/dummy, so it is never in the roster.
@export var training_dummy := false
## Beasts of this species have no sex and take the missing role when breeding (Breeding spec §3.2).
@export var genderless := false

@export_group("Base stats")
## Base values 1–255 (Combat model v2 spec §3.2); 100 is an average beast.
@export_range(1, 255) var base_hp: int = 100
@export_range(1, 255) var base_strength: int = 100
@export_range(1, 255) var base_toughness: int = 100
@export_range(1, 255) var base_precision: int = 100
@export_range(1, 255) var base_agility: int = 100
@export_range(1, 255) var base_willpower: int = 100
@export_range(1, 255) var base_resolve: int = 100
@export_range(1, 255) var base_speed: int = 100
@export_range(1, 255) var base_reflex: int = 100

@export_group("Abilities")
## Used autonomously by the beast.
@export var basic_attack: AbilityData
## Every special the species knows (up to MAX_POOL); loadouts are picked from it.
@export var ability_pool: Array[AbilityData] = []
## Up to 4 specials, fired only on player order (slots Q/W/E/R). In data files this is the
## default loadout (taken from the pool); in battle it is the equipped loadout, because
## BattleSetup.get_lineups hands out a copy of the species per battle.
@export var specials: Array[AbilityData] = []

@export_group("Presentation")
@export var model_scene: PackedScene
## Uniform scale applied to the model (CC0 monster models are ~3-4 units tall).
@export var model_scale: float = 1.0
## The special colour (Breeding spec §6) as a change of the model's texture: hue shift in turns
## (0–1), factor on the saturation and factor on the brightness. Almost grey models need more
## saturation, because a hue shift alone is invisible on them.
@export_range(0.0, 1.0, 0.01) var special_hue_shift: float = 0.0
@export_range(0.0, 10.0, 0.1) var special_saturation: float = 1.0
@export_range(0.1, 5.0, 0.1) var special_brightness: float = 1.0


## Base value of [param stat] (a Stat.Type).
func get_base(stat: int) -> int:
	# Same order as Stat.Type.
	var bases: Array[int] = [
		base_hp,
		base_strength,
		base_toughness,
		base_precision,
		base_agility,
		base_willpower,
		base_resolve,
		base_speed,
		base_reflex,
	]
	assert(stat >= 0 and stat < bases.size(), "Unknown stat %d" % stat)
	return bases[stat]


## How many abilities a complete loadout has: MAX_SPECIALS, or the whole pool when it is smaller.
func get_loadout_size() -> int:
	return mini(MAX_SPECIALS, ability_pool.size())


## The sum of the nine base values: a rough measure of how strong the species is.
func get_base_total() -> int:
	var total := 0
	for stat in Stat.all():
		total += get_base(stat)
	return total
