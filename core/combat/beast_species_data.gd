class_name BeastSpeciesData
extends Resource
## Static definition of a beast species (design spec §5.3). Runtime values live in BeastState.

const MAX_SPECIALS := 4
## Most abilities a species can know (its ability pool); loadouts are picked from the pool.
const MAX_POOL := 6

@export var id: StringName
@export var display_name: String
## 1–2 creature types.
@export var creature_types: Array[CreatureTypeData] = []
## A training dummy (Cycle 2 spec §7): never dies, never acts. Its creature type is set per
## team slot (TeamMember.dummy_type). Lives in data/dummy, so it is never in the roster.
@export var training_dummy := false

@export_group("Stats")
@export var max_hp: float = 100.0
@export var attack: float = 10.0
@export var defense: float = 10.0
## Meters per second.
@export var move_speed: float = 4.0
## 0..1 — how well the beast dodges autonomously.
@export_range(0.0, 1.0) var reflex: float = 0.5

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
