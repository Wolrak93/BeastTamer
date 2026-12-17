extends RefCounted
## Builders for test data. Use via: const Fx = preload("res://tests/helpers/fixtures.gd")

const D = DamageType.Type


static func creature_type(
	id: StringName = &"neutral",
	affinities: Array = [],
	resistances: Array = [],
	vulnerabilities: Array = [],
	immunities: Array = [],
) -> CreatureTypeData:
	var t := CreatureTypeData.new()
	t.id = id
	t.display_name = String(id).capitalize()
	t.affinities.assign(affinities)
	t.resistances.assign(resistances)
	t.vulnerabilities.assign(vulnerabilities)
	t.immunities.assign(immunities)
	return t


static func ability(
	id: StringName = &"strike",
	damage_types: Array = [D.SLASHING],
	power: float = 10.0,
	cooldown: float = 1.0,
) -> AbilityData:
	var a := AbilityData.new()
	a.id = id
	a.display_name = String(id).capitalize()
	a.damage_types.assign(damage_types)
	a.power = power
	a.cooldown = cooldown
	a.shape = AbilityData.Shape.SINGLE
	a.reach = 2.0
	return a


static func species(
	creature_types: Array = [],
	attack: float = 10.0,
	defense: float = 10.0,
	max_hp: float = 100.0,
) -> BeastSpeciesData:
	var s := BeastSpeciesData.new()
	s.id = &"test_beast"
	s.display_name = "Test Beast"
	if creature_types.is_empty():
		creature_types = [creature_type()]
	s.creature_types.assign(creature_types)
	s.max_hp = max_hp
	s.attack = attack
	s.defense = defense
	s.move_speed = 4.0
	s.reflex = 0.5
	s.basic_attack = ability(&"basic", [D.BLUDGEONING], 5.0, 1.0)
	return s


static func beast(species_data: BeastSpeciesData = null, team: int = 0) -> BeastState:
	if species_data == null:
		species_data = species()
	return BeastState.new(species_data, team)
