extends GutTest
## Tests for the sex, ancestry and hidden defects of newly generated beasts (Breeding spec §3.2,
## §3.4, §4.4) and for the config that reaches them.

const Fx = preload("res://tests/helpers/fixtures.gd")


func _rng() -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	return rng


func _config(broken_chance: float) -> GeneticsConfig:
	var config := GeneticsConfig.new()
	config.wild_broken_chance = broken_chance
	return config


## Share of broken alleles in the genome of [param beast].
func _broken_share(beast: BeastInstance) -> float:
	var broken := 0
	var total := 0
	for id in beast.genome.get_group_ids():
		for gene in beast.genome.get_group(id):
			broken += int(gene.active.broken) + int(gene.recessive.broken)
			total += 2
	return float(broken) / total


func test_a_created_beast_has_a_sex_and_no_ancestors() -> void:
	var beast := BeastInstance.create(Fx.species(), 5, _rng(), StatConfig.new(), XpConfig.new())
	assert_true(Sex.matches(beast.sex, beast.species))
	assert_eq(beast.mother_id, 0)
	assert_eq(beast.father_id, 0)
	assert_eq(beast.grandparent_ids, [0, 0, 0, 0] as Array[int])


## Number of genes of [param beast] with two broken alleles.
func _defective(beast: BeastInstance) -> int:
	var count := 0
	for id in beast.genome.get_group_ids():
		count += beast.genome.count_defective(id)
	return count


func test_a_wild_beast_uses_the_broken_chance_as_it_is() -> void:
	for chance: float in [0.0, 1.0]:
		var beast := BeastInstance.create(
			Fx.species(), 5, _rng(), StatConfig.new(), XpConfig.new(), _config(chance), true
		)
		assert_eq(_broken_share(beast), chance)


func test_other_new_beasts_carry_broken_alleles_but_no_defective_gene() -> void:
	var beast := BeastInstance.create(
		Fx.species(), 5, _rng(), StatConfig.new(), XpConfig.new(), _config(1.0)
	)
	assert_eq(_defective(beast), 0)
	assert_eq(_broken_share(beast), 0.5, "one allele of every gene stays broken")
	for id in beast.genome.get_group_ids():
		for gene in beast.genome.get_group(id):
			assert_true(gene.recessive.broken, "the broken allele is the recessive one")


func test_without_a_config_the_script_defaults_apply() -> void:
	var rng := _rng()
	var share := 0.0
	for i in 50:
		var beast := BeastInstance.create(Fx.species(), 5, rng, StatConfig.new(), XpConfig.new())
		share += _broken_share(beast) / 50.0
	assert_between(share, 0.035, 0.065)


func test_starters_use_the_config() -> void:
	var save := StarterCollection.create_save(
		[Fx.species()], 1, 0, _rng(), StatConfig.new(), XpConfig.new(), _config(1.0)
	)
	assert_eq(_broken_share(save.collection.find(1)), 0.5)
	assert_eq(_defective(save.collection.find(1)), 0, "starters have no ailment")


func test_enemy_instances_use_the_config() -> void:
	var setup := Fx.battle_setup([Fx.team_setup(1), Fx.team_setup(1)])
	setup.individual_beasts = true
	var resolved := setup.resolved([], _rng(), StatConfig.new(), XpConfig.new(), _config(1.0))
	var enemy: BeastInstance = resolved.teams[1].members[0].beast
	assert_eq(_broken_share(enemy), 0.5)
	assert_eq(_defective(enemy), 0, "enemies have no ailment")
