extends RefCounted
## Builders for test data. Use via: const Fx = preload("res://tests/helpers/fixtures.gd")

const D = DamageType.Type
## Every non-HP stat of Fx.stats(), and its dodge reference: a neutral matchup.
const NEUTRAL_STAT := 10
## Move speed of Fx.stats() beasts (m/s).
const MOVE_SPEED := 4.0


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
	t.breeding_group = CreatureTypeData.BreedingGroup.NATURE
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
	a.category = AbilityData.Category.MELEE
	a.cooldown = cooldown
	a.shape = AbilityData.Shape.SINGLE
	a.reach = 2.0
	return a


## A test species with default base values (all 100). Battle numbers in tests come from
## [method stats], not from the base values.
static func species(creature_types: Array = []) -> BeastSpeciesData:
	var s := BeastSpeciesData.new()
	s.id = &"test_beast"
	s.display_name = "Test Beast"
	if creature_types.is_empty():
		creature_types = [creature_type()]
	s.creature_types.assign(creature_types)
	s.basic_attack = ability(&"basic", [D.BLUDGEONING], 5.0, 1.0)
	return s


## Explicit battle stats: HP [param hp], Strength [param strength], Toughness [param toughness],
## every other stat 10, level 128 and level factor [param level_factor]. [param others] maps
## further Stat.Type values to values and wins over the other arguments. With the defaults a
## neutral hit deals exactly its power.
## Move speed 4 m/s, cooldown factor 1, dodge reference 10.
static func stats(
	hp: int = 100,
	strength: int = 10,
	toughness: int = 10,
	level_factor: float = 1.0,
	others: Dictionary = {},
) -> StatBlock:
	var values: Array[int] = []
	values.resize(Stat.Type.size())
	values.fill(NEUTRAL_STAT)
	values[Stat.Type.HP] = hp
	values[Stat.Type.STRENGTH] = strength
	values[Stat.Type.TOUGHNESS] = toughness
	for stat: int in others:
		values[stat] = others[stat]
	return StatBlock.new(128, values, level_factor, MOVE_SPEED, 1.0, NEUTRAL_STAT)


## Fx.stats() with cooldown factor [param factor] (Speed effect, Combat model v2 spec §3.4).
static func stats_with_cooldown_factor(factor: float) -> StatBlock:
	var neutral := stats()
	var values: Array[int] = []
	for stat in Stat.all():
		values.append(neutral.get_value(stat))
	return StatBlock.new(128, values, 1.0, MOVE_SPEED, factor, NEUTRAL_STAT)


## Fx.stats() with dodge reference [param reference] (Combat model v2 spec §3.5).
static func stats_with_dodge_reference(reference: int) -> StatBlock:
	var neutral := stats()
	var values: Array[int] = []
	for stat in Stat.all():
		values.append(neutral.get_value(stat))
	return StatBlock.new(128, values, 1.0, MOVE_SPEED, 1.0, reference)


static func beast(
	species_data: BeastSpeciesData = null, team: int = 0, stat_block: StatBlock = null
) -> BeastState:
	if species_data == null:
		species_data = species()
	return BeastState.new(species_data, team, stat_block if stat_block != null else stats())


## A beast whose basic attack reaches [param reach] meters (2 = melee, 7 = ranged), with
## Reflex [param reflex] (NEUTRAL_STAT: dodges a neutral attacker half of the time).
static func beast_with_reach(reach: float, team: int = 0, reflex: int = NEUTRAL_STAT) -> BeastState:
	var s := species()
	s.basic_attack.reach = reach
	return BeastState.new(s, team, stats(100, 10, 10, 1.0, {Stat.Type.REFLEX: reflex}))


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


## The ids of [param items]: resources with an id, or Combatants (their species' id).
static func ids(items: Array) -> Array:
	return items.map(
		func(item: Object) -> StringName:
			return (item as Combatant).species.id if item is Combatant else item.get("id")
	)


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


## A fresh, empty directory under user:// for tests that write files. Remove it with
## [method remove_dir] in after_each.
static func temp_dir(prefix: String) -> String:
	var dir := "user://test_%s_%d" % [prefix, Time.get_ticks_usec()]
	DirAccess.make_dir_recursive_absolute(dir)
	return dir


## Deletes the files in [param dir] (no subdirectories) and the directory itself.
static func remove_dir(dir: String) -> void:
	if not DirAccess.dir_exists_absolute(dir):
		return
	for file in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(file))
	DirAccess.remove_absolute(dir)


## [param data] after a trip through JSON text, as a save file makes it (numbers become floats).
static func json_round_trip(data: Variant) -> Variant:
	return JSON.parse_string(JSON.stringify(data, "", false, true))


## A save holding beasts of [param species_ids] (data/species; ids 1, 2, ... in that order) at
## [param level], with the own team [param team] (beast ids, 0 = empty slot). Seeded: the same
## call gives the same genomes.
static func save_of(species_ids: Array, team: Array, level: int = 5) -> SaveData:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var stat_config := load(BeastActor.STAT_CONFIG_PATH) as StatConfig
	var xp_config := load(XpConfig.PATH) as XpConfig
	var save := SaveData.new()
	for species_id in species_ids:
		var species := load("res://data/species/%s.tres" % species_id) as BeastSpeciesData
		save.collection.add(BeastInstance.create(species, level, rng, stat_config, xp_config))
	save.team.assign(team)
	return save


## [param data] (SaveSerializer.to_data) as schema version 1 wrote it: no sex, ancestry or appearance
## genes.
static func as_version_1(data: Dictionary) -> Dictionary:
	var old := data.duplicate(true)
	old["schema_version"] = 1
	for beast: Dictionary in old["beasts"]:
		for key in ["sex", "mother_id", "father_id", "grandparent_ids"]:
			beast.erase(key)
		for id in GeneGroups.appearance_groups():
			(beast["genome"] as Dictionary).erase(String(id))
	return old
