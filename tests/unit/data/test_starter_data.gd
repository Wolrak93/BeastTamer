extends GutTest
## The five starters (Starter beasts spec): their abilities, values and the type pentagon.

const D = DamageType.Type
const C = AbilityData.Category
const S = AbilityData.Shape
const E = AbilityData.Effect

## Spec §5.3: [damage types, category, shape, power, cooldown, effect].
const NEW_ABILITIES := {
	&"acid_drop": [[D.ACID], C.RANGED, S.PROJECTILE, 14.0, 7.0, E.NONE],
	&"twin_horn_jab": [[D.PIERCING], C.MELEE, S.SINGLE, 14.0, 6.0, E.NONE],
	&"talon_scratch": [[D.SLASHING], C.MELEE, S.SINGLE, 15.0, 5.0, E.NONE],
	&"shrill_peep": [[D.SONIC], C.RANGED, S.PROJECTILE, 12.0, 6.0, E.NONE],
	&"fixating_stare": [[], C.NONE, S.SINGLE, 0.0, 12.0, E.IMMOBILIZE],
	&"buzzing_frenzy": [[], C.NONE, S.SELF, 0.0, 14.0, E.BUFF],
	&"flicker": [[], C.NONE, S.SELF, 0.0, 14.0, E.SHIELD],
	&"soothing_glow": [[], C.NONE, S.CIRCLE, 0.0, 16.0, E.HEAL],
	&"rest": [[], C.NONE, S.SELF, 0.0, 18.0, E.HEAL],
}

## Spec §2: each starter beats the next two in this circle.
const CIRCLE: Array[StringName] = [
	&"wirrauge", &"zweihornwespe", &"knisterklotz", &"zeterling", &"irrwisch"
]
## Spec §2: least multiplier against a victim, most against a beast that beats the starter.
const ADVANTAGE := 1.8
const NO_ADVANTAGE := 1.25
## Spec §6: a starter is at most this tall compared with the smallest roster beast.
const MAX_RELATIVE_HEIGHT := 0.75

var _starters := {}
var _chart: TypeChart


func before_all() -> void:
	_chart = TypeChart.new(load("res://data/type_config.tres") as TypeConfig)
	for species in Roster.load_species(Roster.STARTER_DIR):
		_starters[species.id] = species


func test_new_abilities_match_the_spec() -> void:
	for id: StringName in NEW_ABILITIES:
		var path := "res://data/abilities/%s.tres" % id
		assert_true(ResourceLoader.exists(path), path)
		if not ResourceLoader.exists(path):
			continue
		var ability := load(path) as AbilityData
		var actual := [
			Array(ability.damage_types),
			ability.category,
			ability.shape,
			ability.power,
			ability.cooldown,
			ability.effect,
		]
		var expected: Array = NEW_ABILITIES[id]
		for i in expected.size():
			assert_eq(actual[i], expected[i], "%s field %d" % [id, i])


func test_the_five_starters_exist_and_are_complete() -> void:
	assert_eq(_starters.size(), CIRCLE.size())
	for id in CIRCLE:
		assert_true(_starters.has(id), "%s exists" % id)
	for species: BeastSpeciesData in _starters.values():
		assert_eq(DataValidator.validate_species(species), [] as Array[String], str(species.id))
		assert_not_null(species.model_scene, "%s has a model" % species.id)
		assert_eq(species.ability_pool.size(), BeastSpeciesData.MAX_POOL, str(species.id))
		assert_eq(species.specials.size(), BeastSpeciesData.MAX_SPECIALS, str(species.id))
		assert_eq(species.genderless, species.id == &"knisterklotz", str(species.id))


func test_starters_are_not_in_the_roster() -> void:
	for species in Roster.load_species():
		assert_false(CIRCLE.has(species.id), str(species.id))


func test_starters_have_low_base_values() -> void:
	for species: BeastSpeciesData in _starters.values():
		var total := 0
		for stat in Stat.all():
			total += species.get_base(stat)
		assert_between(total, 250, 320, "%s base values" % species.id)


func test_each_starter_beats_the_next_two() -> void:
	assert_eq(_starters.size(), CIRCLE.size())
	for id: StringName in _starters:
		var species: BeastSpeciesData = _starters[id]
		for step: int in [1, 2]:
			var victim := _neighbour(id, step)
			var best := _best(species, species.specials, victim)
			assert_gt(best, ADVANTAGE, "%s against %s" % [id, victim.id])


func test_no_pool_attack_counters_the_two_that_beat_the_starter() -> void:
	assert_eq(_starters.size(), CIRCLE.size())
	for id: StringName in _starters:
		var species: BeastSpeciesData = _starters[id]
		for step: int in [3, 4]:
			var counter := _neighbour(id, step)
			var best := _best(species, species.ability_pool, counter)
			assert_lt(best, NO_ADVANTAGE + 0.001, "%s against %s" % [id, counter.id])


func test_every_starter_can_damage_every_starter() -> void:
	assert_eq(_starters.size(), CIRCLE.size())
	for attacker: BeastSpeciesData in _starters.values():
		for defender: BeastSpeciesData in _starters.values():
			var best := _best(attacker, attacker.specials, defender)
			assert_gt(best, 0.0, "%s against %s" % [attacker.id, defender.id])


func test_starters_are_clearly_smaller_than_the_roster() -> void:
	assert_eq(_starters.size(), CIRCLE.size())
	var smallest := INF
	for species in Roster.load_species():
		smallest = minf(smallest, _height(species))
	for species: BeastSpeciesData in _starters.values():
		assert_lt(_height(species), smallest * MAX_RELATIVE_HEIGHT, str(species.id))


## The starter [param step] places after [param id] in the circle.
func _neighbour(id: StringName, step: int) -> BeastSpeciesData:
	return _starters[CIRCLE[(CIRCLE.find(id) + step) % CIRCLE.size()]]


## Highest type multiplier of the basic attack and [param abilities] against [param defender].
func _best(attacker: BeastSpeciesData, abilities: Array, defender: BeastSpeciesData) -> float:
	var best := 0.0
	for ability: AbilityData in [attacker.basic_attack] + abilities:
		if ability.is_damaging():
			var multiplier := _chart.get_multiplier(
				ability.damage_types, attacker.creature_types, defender.creature_types
			)
			best = maxf(best, multiplier)
	return best


func _height(species: BeastSpeciesData) -> float:
	var model := species.model_scene.instantiate() as Node3D
	var height := MeshBounds.of(model).size.y * species.model_scale
	model.free()
	return height
