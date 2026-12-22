extends GutTest
## Every game data file under data/ must load and pass DataValidator.

const DUMMY_PATH := "res://data/dummy/training_dummy.tres"

## Combat model v2 spec §7.2: tuned base values (docs/balance.md), 900 in total per species.
const BASE_VALUES := {
	&"felsbrecher": [130, 130, 140, 80, 120, 60, 120, 60, 60],
	&"glutschwinge": [80, 135, 125, 85, 120, 110, 70, 115, 60],
	&"gezeitenschlund": [105, 110, 120, 110, 110, 90, 120, 80, 55],
	&"dornranke": [130, 100, 75, 100, 100, 110, 115, 80, 90],
	&"funkenwerk": [110, 85, 100, 115, 125, 80, 75, 100, 110],
	&"aschmotte": [85, 105, 75, 90, 105, 120, 85, 115, 120],
}

## Combat model v2 spec §5.1: category of every damaging ability (1 melee, 2 ranged, 3 mental).
const CATEGORIES := {
	&"abyssal_gaze": 3,
	&"acid_bite": 1,
	&"arc_bolt": 2,
	&"boulder_toss": 2,
	&"bramble_snare": 2,
	&"caustic_seed": 2,
	&"chill_touch": 1,
	&"chilling_mist": 2,
	&"crushing_pressure": 1,
	&"crystal_flash": 2,
	&"dash": 1,
	&"dread_whisper": 3,
	&"fire_breath": 2,
	&"flame_blade": 1,
	&"frost_wave": 2,
	&"hypnotic_bloom": 3,
	&"necrotic_dust": 2,
	&"numbing_sting": 1,
	&"prism_beam": 2,
	&"quake": 1,
	&"repulsor_pulse": 2,
	&"rock_smash": 1,
	&"shock_field": 2,
	&"shoulder_charge": 1,
	&"solar_flare": 3,
	&"sonic_screech": 2,
	&"spore_cloud": 2,
	&"tail_slam": 1,
	&"thorn_volley": 2,
	&"thunder_roar": 3,
	&"tidal_slam": 1,
	&"water_jet": 2,
	&"wing_gust": 2,
	&"withering_curse": 3,
	&"aschmotte_basic": 1,
	&"dornranke_basic": 2,
	&"felsbrecher_basic": 1,
	&"funkenwerk_basic": 2,
	&"gezeitenschlund_basic": 1,
	&"glutschwinge_basic": 1,
}


func _load_all(dir_path: String) -> Array[Resource]:
	var resources: Array[Resource] = []
	for file in DirAccess.get_files_at(dir_path):
		if file.ends_with(".tres"):
			resources.append(load(dir_path.path_join(file)))
	return resources


func test_abilities_are_valid() -> void:
	var abilities := _load_all("res://data/abilities")
	assert_gt(abilities.size(), 0)
	for ability: AbilityData in abilities:
		assert_eq(DataValidator.validate_ability(ability), [] as Array[String], str(ability.id))


func test_ability_ids_are_unique_and_match_file_names() -> void:
	var seen := {}
	for file in DirAccess.get_files_at("res://data/abilities"):
		if not file.ends_with(".tres"):
			continue
		var ability: AbilityData = load("res://data/abilities".path_join(file))
		assert_eq(String(ability.id), file.get_basename())
		assert_false(seen.has(ability.id), "duplicate id %s" % ability.id)
		seen[ability.id] = true


func test_creature_types_are_valid() -> void:
	for creature_type: CreatureTypeData in _load_all("res://data/creature_types"):
		assert_eq(DataValidator.validate_creature_type(creature_type), [] as Array[String])


func test_stances_are_valid() -> void:
	for stance: StanceData in _load_all("res://data/stances"):
		assert_eq(DataValidator.validate_stance(stance), [] as Array[String])


func test_combat_config_is_valid() -> void:
	var config: CombatConfig = load("res://data/combat_config.tres")
	assert_eq(DataValidator.validate_combat_config(config), [] as Array[String])


func test_stat_config_is_valid() -> void:
	var config: StatConfig = load("res://data/stat_config.tres")
	assert_eq(DataValidator.validate_stat_config(config), [] as Array[String])


func test_xp_config_is_valid() -> void:
	var config: XpConfig = load("res://data/xp_config.tres")
	assert_not_null(config)
	assert_eq(DataValidator.validate_xp_config(config), [] as Array[String])


func test_trainer_profiles_are_valid_and_use_existing_stances() -> void:
	var profiles := _load_all("res://data/trainers")
	assert_gt(profiles.size(), 0)
	for profile: TrainerProfile in profiles:
		assert_eq(DataValidator.validate_trainer_profile(profile), [] as Array[String])
		for stance_id in [profile.melee_stance, profile.ranged_stance, profile.low_hp_stance]:
			var path := "res://data/stances/%s.tres" % stance_id
			assert_true(ResourceLoader.exists(path), "%s: %s" % [profile.id, path])


func test_trainer_profile_ids_match_file_names() -> void:
	for file in DirAccess.get_files_at("res://data/trainers"):
		if file.ends_with(".tres"):
			var profile: TrainerProfile = load("res://data/trainers".path_join(file))
			assert_eq(String(profile.id), file.get_basename())


func test_roster_species_are_valid_and_complete() -> void:
	var roster := _load_all("res://data/species")
	assert_eq(roster.size(), 6)
	for species: BeastSpeciesData in roster:
		assert_eq(DataValidator.validate_species(species), [] as Array[String], str(species.id))
		assert_not_null(species.model_scene, "%s has a model" % species.id)
		assert_eq(
			species.specials.size(), BeastSpeciesData.MAX_SPECIALS, "%s: Q/W/E/R" % species.id
		)
		assert_eq(species.ability_pool.size(), BeastSpeciesData.MAX_POOL, "%s: pool" % species.id)


func test_roster_pools_contain_the_default_loadout() -> void:
	for species: BeastSpeciesData in _load_all("res://data/species"):
		assert_between(
			species.ability_pool.size(),
			species.specials.size(),
			BeastSpeciesData.MAX_POOL,
			"%s pool size" % species.id
		)
		for special in species.specials:
			assert_has(species.ability_pool, special, "%s pool has %s" % [species.id, special.id])


func test_species_ids_match_file_names() -> void:
	for file in DirAccess.get_files_at("res://data/species"):
		if file.ends_with(".tres"):
			var species: BeastSpeciesData = load("res://data/species".path_join(file))
			assert_eq(String(species.id), file.get_basename())


func test_battle_setups_are_valid() -> void:
	var setups := _load_all("res://data/battles")
	assert_gt(setups.size(), 0)
	for setup: BattleSetup in setups:
		assert_eq(DataValidator.validate_battle_setup(setup), [] as Array[String])
		for team in setup.teams:
			for member in team.members:
				if not member.random:
					assert_eq(DataValidator.validate_species(member.species), [] as Array[String])


func test_default_battle_setup_exists() -> void:
	var setup: BattleSetup = load("res://data/battles/default.tres")
	assert_not_null(setup)
	assert_eq(setup.get_player_team(), 0)


## Spec §8: the ★ ability of every beast joins its default loadout on R.
func test_default_loadouts_end_with_the_starred_ability() -> void:
	var starred := {
		&"glutschwinge": &"thunder_roar",
		&"felsbrecher": &"rallying_stomp",
		&"dornranke": &"bramble_snare",
		&"aschmotte": &"withering_curse",
		&"gezeitenschlund": &"water_jet",
		&"funkenwerk": &"repulsor_pulse",
	}
	for species: BeastSpeciesData in _load_all("res://data/species"):
		assert_eq(species.specials[-1].id, starred[species.id], str(species.id))


func test_every_new_effect_is_used_by_an_ability() -> void:
	var used := {}
	for ability: AbilityData in _load_all("res://data/abilities"):
		used[ability.effect] = true
	for effect: AbilityData.Effect in [
		AbilityData.Effect.HEAL,
		AbilityData.Effect.SLOW,
		AbilityData.Effect.KNOCKBACK,
		AbilityData.Effect.WEAKEN,
	]:
		assert_true(used.has(effect), "effect %d is used" % effect)


func test_training_dummy_is_valid_and_not_in_the_roster() -> void:
	var dummy: BeastSpeciesData = load(DUMMY_PATH)
	assert_not_null(dummy)
	assert_eq(DataValidator.validate_species(dummy), [] as Array[String])
	assert_true(dummy.training_dummy)
	assert_eq(dummy.id, &"training_dummy")
	assert_eq(dummy.specials.size(), 0, "a dummy has no specials")
	for species in Roster.load_species():
		assert_false(species.training_dummy, "%s is no dummy" % species.id)


func test_roster_species_have_their_base_values() -> void:
	var all_species := _load_all("res://data/species")
	assert_eq(all_species.size(), BASE_VALUES.size(), "one base value row per species")
	for species: BeastSpeciesData in all_species:
		assert_true(BASE_VALUES.has(species.id), "no base values listed for %s" % species.id)
		if not BASE_VALUES.has(species.id):
			continue
		var bases := []
		for stat in Stat.all():
			bases.append(species.get_base(stat))
		assert_eq(bases, BASE_VALUES[species.id], str(species.id))
		var total := 0
		for value: int in bases:
			total += value
		assert_eq(total, 900, "%s base values sum to 900" % species.id)


func test_training_dummy_is_average() -> void:
	var dummy: BeastSpeciesData = load(DUMMY_PATH)
	for stat in Stat.all():
		assert_eq(dummy.get_base(stat), 100, Stat.display_name(stat))


func test_damaging_abilities_have_their_category() -> void:
	var damaging: Array[AbilityData] = []
	for ability: AbilityData in _load_all("res://data/abilities"):
		if ability.is_damaging():
			damaging.append(ability)
	for species: BeastSpeciesData in _load_all("res://data/species"):
		damaging.append(species.basic_attack)
	assert_eq(damaging.size(), CATEGORIES.size())
	for ability in damaging:
		assert_true(CATEGORIES.has(ability.id), "%s has no expected category" % ability.id)
		if CATEGORIES.has(ability.id):
			assert_eq(int(ability.category), CATEGORIES[ability.id], str(ability.id))


func test_every_roster_species_has_a_special_colour() -> void:
	for species in Roster.load_species():
		var unchanged := (
			fposmod(species.special_hue_shift, 1.0) == 0.0
			and species.special_saturation == 1.0
			and species.special_brightness == 1.0
		)
		assert_false(unchanged, "%s looks the same in its special colour" % species.id)
