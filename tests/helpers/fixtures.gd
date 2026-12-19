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


## A beast whose basic attack reaches [param reach] meters (2 = melee, 7 = ranged).
static func beast_with_reach(reach: float, team: int = 0, reflex: float = 0.5) -> BeastState:
	var s := species()
	s.basic_attack.reach = reach
	s.reflex = reflex
	return BeastState.new(s, team)


## Builds a Perception for [param me] at [param my_pos].
## [param allies] / [param enemies]: arrays of [BeastState, Vector3] pairs.
static func perception(
	me: BeastState, my_pos: Vector3, allies: Array = [], enemies: Array = []
) -> Perception:
	var p := Perception.new()
	p.me = Perception.BeastView.new(me, my_pos)
	for pair: Array in allies:
		p.allies.append(Perception.BeastView.new(pair[0], pair[1]))
	for pair: Array in enemies:
		p.enemies.append(Perception.BeastView.new(pair[0], pair[1]))
	return p


static func stance(id: StringName) -> StanceData:
	return load("res://data/stances/%s.tres" % id) as StanceData


## A species with [param pool_size] pool abilities (<id>_0, <id>_1, ...); the first
## [param default_size] of them form its default loadout (specials).
static func species_with_pool(
	id: StringName, pool_size: int, default_size: int = 0
) -> BeastSpeciesData:
	var s := species()
	s.id = id
	for i in pool_size:
		s.ability_pool.append(ability(StringName("%s_%d" % [id, i])))
	s.specials.assign(s.ability_pool.slice(0, default_size))
	return s


## The ids of [param resources] (abilities, species, ...) in order.
static func ids(resources: Array) -> Array:
	return resources.map(func(r: Resource) -> StringName: return r.get("id"))


## A team of [param size] test beasts with distinct species ids (beast_0, beast_1, ...)
## and default loadouts; [param trainer] null = the player's team.
static func team_setup(size: int, trainer: TrainerProfile = null) -> TeamSetup:
	var beasts := []
	for i in size:
		var s := species()
		s.id = StringName("beast_%d" % i)
		beasts.append(s)
	return TeamSetup.from_species(beasts, trainer)


static func battle_setup(teams: Array) -> BattleSetup:
	var setup := BattleSetup.new()
	setup.teams.assign(teams)
	return setup


## A training dummy species (passive, never dies) for tests.
static func dummy_species() -> BeastSpeciesData:
	var s := species()
	s.id = &"training_dummy"
	s.display_name = "Training Dummy"
	s.training_dummy = true
	return s


## A team member that is a training dummy of [param dummy_type].
static func dummy_member(dummy_type: CreatureTypeData) -> TeamMember:
	var member := TeamMember.of(dummy_species())
	member.dummy_type = dummy_type
	return member
