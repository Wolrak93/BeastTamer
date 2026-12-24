class_name DataValidator
extends RefCounted
## Validates game data (design spec §5.3). Each function returns a list of human-readable
## errors; an empty list means valid. Callers loading data must refuse invalid data loudly.

const Shape = AbilityData.Shape
const Effect = AbilityData.Effect
const Category = AbilityData.Category


static func validate_ability(ability: AbilityData) -> Array[String]:
	var errors: Array[String] = []
	var label := "Ability '%s'" % ability.id
	if ability.id == &"":
		errors.append("Ability is missing an id")

	if ability.power < 0.0:
		errors.append("%s: power must not be negative" % label)
	var type_count := ability.damage_types.size()
	if ability.is_damaging() and (type_count < 1 or type_count > 2):
		errors.append("%s: damaging ability needs 1-2 damage types, has %d" % [label, type_count])
	if not ability.is_damaging() and type_count > 0:
		errors.append("%s: non-damaging ability must not have a damage type" % label)
	if _has_duplicates(ability.damage_types):
		errors.append("%s: duplicate damage types" % label)
	if ability.is_damaging():
		errors.append_array(_validate_category(ability, label))

	if ability.cooldown <= 0.0:
		errors.append("%s: cooldown must be > 0" % label)
	if ability.wind_up < 0.0:
		errors.append("%s: wind_up must not be negative" % label)

	if ability.shape in [Shape.SINGLE, Shape.PROJECTILE, Shape.DASH] and ability.reach <= 0.0:
		errors.append("%s: reach must be > 0 for this shape" % label)
	if ability.shape in [Shape.CONE, Shape.CIRCLE] and ability.area_size <= 0.0:
		errors.append("%s: area_size must be > 0 for cone/circle" % label)
	if ability.shape == Shape.CONE and (ability.cone_angle <= 0.0 or ability.cone_angle > 360.0):
		errors.append("%s: cone_angle must be in (0, 360]" % label)
	if ability.shape == Shape.PROJECTILE and ability.projectile_speed <= 0.0:
		errors.append("%s: projectile_speed must be > 0 for projectiles" % label)

	if ability.has_status_effect() and ability.effect_duration <= 0.0:
		errors.append("%s: effect_duration must be > 0 for a status effect" % label)
	errors.append_array(_validate_effect_values(ability, label))
	return errors


static func validate_combat_config(config: CombatConfig) -> Array[String]:
	var errors: Array[String] = []
	if config.dodge_invulnerability < 0.0:
		errors.append("CombatConfig: dodge_invulnerability must not be negative")
	if config.auto_dodge_cooldown <= 0.0:
		errors.append("CombatConfig: auto_dodge_cooldown must be > 0")
	if config.dodge_now_cooldown <= 0.0:
		errors.append("CombatConfig: dodge_now_cooldown must be > 0")
	if config.dodge_distance <= 0.0:
		errors.append("CombatConfig: dodge_distance must be > 0")
	if config.battle_countdown < 0.0:
		errors.append("CombatConfig: battle_countdown must not be negative")
	if config.focus_capacity <= 0.0:
		errors.append("CombatConfig: focus_capacity must be > 0")
	if config.focus_recharge_rate < 0.0:
		errors.append("CombatConfig: focus_recharge_rate must not be negative")
	if config.focus_time_scale <= 0.0 or config.focus_time_scale >= 1.0:
		errors.append("CombatConfig: focus_time_scale must be in (0, 1)")
	if config.focus_min_to_start < 0.0 or config.focus_min_to_start > config.focus_capacity:
		errors.append("CombatConfig: focus_min_to_start must be in [0, focus_capacity]")
	if config.heal_decay <= 0.0 or config.heal_decay >= 1.0:
		errors.append("CombatConfig: heal_decay must be in (0, 1)")
	if config.random_strength_range < 0.0:
		errors.append("CombatConfig: random_strength_range must not be negative")
	return errors


static func validate_stat_config(config: StatConfig) -> Array[String]:
	var errors: Array[String] = []
	if config.reference_base < StatFormula.MIN_BASE or config.reference_base > StatFormula.MAX_BASE:
		errors.append(
			(
				"StatConfig: reference_base must be %d-%d"
				% [StatFormula.MIN_BASE, StatFormula.MAX_BASE]
			)
		)
	if config.iv_placeholder < 0 or config.iv_placeholder > StatFormula.MAX_IV:
		errors.append("StatConfig: iv_placeholder must be 0-%d" % StatFormula.MAX_IV)
	if config.training_placeholder < 0 or config.training_placeholder > StatFormula.MAX_TRAINING:
		errors.append("StatConfig: training_placeholder must be 0-%d" % StatFormula.MAX_TRAINING)
	if config.damage_scale <= 0.0:
		errors.append("StatConfig: damage_scale must be > 0")
	if config.default_level < StatFormula.MIN_LEVEL or config.default_level > StatFormula.MAX_LEVEL:
		errors.append(
			(
				"StatConfig: default_level must be %d-%d"
				% [StatFormula.MIN_LEVEL, StatFormula.MAX_LEVEL]
			)
		)
	if config.base_move_speed <= 0.0:
		errors.append("StatConfig: base_move_speed must be > 0")
	if config.move_exponent < 0.0:
		errors.append("StatConfig: move_exponent must not be negative")
	if config.move_min <= 0.0 or config.move_min > config.move_max:
		errors.append("StatConfig: need 0 < move_min <= move_max")
	if config.cooldown_exponent < 0.0:
		errors.append("StatConfig: cooldown_exponent must not be negative")
	if config.cooldown_min <= 0.0 or config.cooldown_min > config.cooldown_max:
		errors.append("StatConfig: need 0 < cooldown_min <= cooldown_max")
	if config.training_max < 0 or config.training_max > StatFormula.MAX_TRAINING:
		errors.append("StatConfig: training_max must be 0-%d" % StatFormula.MAX_TRAINING)
	var last_level := config.training_last_level
	if last_level < StatFormula.MIN_LEVEL or last_level > StatFormula.MAX_LEVEL:
		errors.append(
			(
				"StatConfig: training_last_level must be %d-%d"
				% [StatFormula.MIN_LEVEL, StatFormula.MAX_LEVEL]
			)
		)
	if config.ailment_penalty < 0.0 or config.ailment_penalty * GeneGroups.STAT_GENES >= 1.0:
		errors.append("StatConfig: need 0 <= ailment_penalty * %d < 1" % GeneGroups.STAT_GENES)
	return errors


static func validate_xp_config(config: XpConfig) -> Array[String]:
	var errors: Array[String] = []
	if config.curve_scale <= 0.0:
		errors.append("XpConfig: curve_scale must be > 0")
	elif _xp_curve_too_large(config):
		errors.append("XpConfig: the XP of level 256 must stay below 2^53 (exact in JSON saves)")
	elif not _xp_curve_rises(config):
		errors.append("XpConfig: every level must need more XP than the one before")
	if config.xp_per_level <= 0.0:
		errors.append("XpConfig: xp_per_level must be > 0")
	if config.ratio_exponent < 0.0:
		errors.append("XpConfig: ratio_exponent must not be negative")
	if config.ratio_min <= 0.0 or config.ratio_min > config.ratio_max:
		errors.append("XpConfig: need 0 < ratio_min <= ratio_max")
	if config.win_bonus < 1.0:
		errors.append("XpConfig: win_bonus must be >= 1")
	var level := config.starter_level
	if level < StatFormula.MIN_LEVEL or level > StatFormula.MAX_LEVEL:
		errors.append(
			"XpConfig: starter_level must be %d-%d" % [StatFormula.MIN_LEVEL, StatFormula.MAX_LEVEL]
		)
	return errors


static func validate_genetics_config(config: GeneticsConfig) -> Array[String]:
	var errors: Array[String] = []
	for field in ["mutation_chance", "wild_broken_chance"]:
		var chance := float(config.get(field))
		if chance < 0.0 or chance > 1.0:
			errors.append("GeneticsConfig: %s must be between 0 and 1" % field)
	if config.size_scale_min <= 0.0 or config.size_scale_max < config.size_scale_min:
		errors.append("GeneticsConfig: size_scale_min must be > 0 and at most size_scale_max")
	if config.special_colour_min < 1 or config.special_colour_min > StatFormula.MAX_IV:
		errors.append("GeneticsConfig: special_colour_min must be 1-%d" % StatFormula.MAX_IV)
	if config.incubation_seconds < 0:
		errors.append("GeneticsConfig: incubation_seconds must not be negative")
	if config.child_level < StatFormula.MIN_LEVEL or config.child_level > StatFormula.MAX_LEVEL:
		errors.append(
			(
				"GeneticsConfig: child_level must be %d-%d"
				% [StatFormula.MIN_LEVEL, StatFormula.MAX_LEVEL]
			)
		)
	return errors


## [param seals]: every kind of seal, from weak to strong (SealCatalog.load_seals).
static func validate_seals(seals: Array[SealData]) -> Array[String]:
	var errors: Array[String] = []
	var ids := seals.map(func(seal: SealData) -> StringName: return seal.id)
	if ids.has(&""):
		errors.append("SealData: a seal has no id")
	if _has_duplicates(ids):
		errors.append("SealData: two seals have the same id")
	for index in seals.size():
		var seal := seals[index]
		if seal.max_level < StatFormula.MIN_LEVEL or seal.max_level > StatFormula.MAX_LEVEL:
			errors.append("SealData %s: max_level must be 1-%d" % [seal.id, StatFormula.MAX_LEVEL])
		if seal.price <= 0:
			errors.append("SealData %s: price must be > 0" % seal.id)
		if index > 0 and seal.price < seals[index - 1].price:
			errors.append("SealData %s: costs less than a weaker seal" % seal.id)
	if seals.is_empty() or not seals.back().can_bind(StatFormula.MAX_LEVEL):
		errors.append("SealData: no seal binds level %d" % StatFormula.MAX_LEVEL)
	return errors


## [param seals]: every kind of seal, for the ids in EconomyConfig.starting_seals.
static func validate_economy_config(config: EconomyConfig, seals: Array[SealData]) -> Array[String]:
	var errors: Array[String] = []
	if config.coins_per_level < 0:
		errors.append("EconomyConfig: coins_per_level must not be negative")
	if config.starting_coins < 0:
		errors.append("EconomyConfig: starting_coins must not be negative")
	for id in config.starting_seals:
		if not seals.any(func(seal: SealData) -> bool: return seal.id == id):
			errors.append("EconomyConfig: starting_seals has the unknown seal '%s'" % id)
		if config.starting_seals[id] < 0:
			errors.append("EconomyConfig: the number of %s seals must not be negative" % id)
	return errors


static func validate_wild_area(area: WildAreaData) -> Array[String]:
	var errors: Array[String] = []
	var label := "WildAreaData %s" % area.id
	if area.id == &"" or area.display_name.is_empty():
		errors.append("%s: needs an id and a display_name" % label)
	if area.level_min < StatFormula.MIN_LEVEL or area.level_max > StatFormula.MAX_LEVEL:
		errors.append("%s: levels must be 1-%d" % [label, StatFormula.MAX_LEVEL])
	if area.level_min > area.level_max:
		errors.append("%s: level_min must be at most level_max" % label)
	if area.species.is_empty():
		errors.append("%s: needs at least one species" % label)
	if area.species.has(null):
		errors.append("%s: has an empty species entry" % label)
	elif area.species.any(func(entry: BeastSpeciesData) -> bool: return entry.training_dummy):
		errors.append("%s: a training dummy is no wild beast" % label)
	if _has_duplicates(area.species):
		errors.append("%s: has the same species twice" % label)
	return errors


static func validate_wild_config(config: WildConfig) -> Array[String]:
	var errors: Array[String] = []
	if config.single_chance < 0.0 or config.single_chance > 1.0:
		errors.append("WildConfig: single_chance must be between 0 and 1")
	if config.level_offset_min > config.level_offset_max:
		errors.append("WildConfig: level_offset_min must be at most level_offset_max")
	if config.outnumbered_bonus < 0.0:
		errors.append("WildConfig: outnumbered_bonus must not be negative")
	return errors


static func validate_trainer_profile(profile: TrainerProfile) -> Array[String]:
	var errors: Array[String] = []
	var label := "TrainerProfile '%s'" % profile.id
	if profile.id == &"":
		errors.append("TrainerProfile is missing an id")
	if profile.decision_interval <= 0.0:
		errors.append("%s: decision_interval must be > 0" % label)
	if profile.reaction_delay < 0.0:
		errors.append("%s: reaction_delay must not be negative" % label)
	for field in ["decision_quality", "special_chance", "dodge_chance", "low_hp_fraction"]:
		var value := float(profile.get(field))
		if value < 0.0 or value > 1.0:
			errors.append("%s: %s must be in [0, 1]" % [label, field])
	if profile.manage_stances:
		for field in ["melee_stance", "ranged_stance", "low_hp_stance"]:
			if profile.get(field) == &"":
				errors.append("%s: %s needs a stance id" % [label, field])
	return errors


static func validate_battle_setup(setup: BattleSetup) -> Array[String]:
	var errors: Array[String] = []
	if setup.teams.size() < 2:
		errors.append("BattleSetup: needs at least 2 teams, has %d" % setup.teams.size())
	var player_teams := 0
	for i in setup.teams.size():
		var team := setup.teams[i]
		if team == null:
			errors.append("BattleSetup: team %d is empty" % i)
			continue
		errors.append_array(_validate_team(team, "BattleSetup: team %d" % i))
		if team.trainer == null:
			player_teams += 1
	if player_teams > 1:
		errors.append(
			"BattleSetup: at most one team without trainer (player), has %d" % player_teams
		)
	if not setup.teams.is_empty() and not _has_real_beast(setup):
		errors.append(
			(
				"BattleSetup: a battle needs at least one team with a beast that is not a "
				+ "training dummy"
			)
		)
	return errors


## Whether some member is a beast that is not a training dummy. Random members count:
## draws never pick dummies.
static func _has_real_beast(setup: BattleSetup) -> bool:
	for team in setup.teams:
		if team == null:
			continue
		for member in team.members:
			if member == null:
				continue
			if member.random or (member.species != null and not member.species.training_dummy):
				return true
	return false


static func validate_creature_type(creature_type: CreatureTypeData) -> Array[String]:
	var errors: Array[String] = []
	var label := "Creature type '%s'" % creature_type.id
	if creature_type.id == &"":
		errors.append("Creature type is missing an id")
	if creature_type.breeding_group == CreatureTypeData.BreedingGroup.NONE:
		errors.append("%s: breeding group is missing" % label)
	var lists := {
		"resistances": creature_type.resistances,
		"vulnerabilities": creature_type.vulnerabilities,
		"immunities": creature_type.immunities,
	}
	for damage_type in DamageType.all():
		var found_in: Array[String] = []
		for list_name: String in lists:
			if (lists[list_name] as Array).has(damage_type):
				found_in.append(list_name)
		if found_in.size() > 1:
			errors.append(
				(
					"%s: %s is listed in contradicting relations %s"
					% [label, DamageType.display_name(damage_type), found_in]
				)
			)
	for list_name: String in lists:
		if _has_duplicates(lists[list_name]):
			errors.append("%s: duplicate entries in %s" % [label, list_name])
	if _has_duplicates(creature_type.affinities):
		errors.append("%s: duplicate entries in affinities" % label)
	return errors


static func validate_species(species: BeastSpeciesData) -> Array[String]:
	var errors: Array[String] = []
	var label := "Species '%s'" % species.id
	if species.id == &"":
		errors.append("Species is missing an id")

	var type_count := species.creature_types.size()
	if type_count < 1 or type_count > 2:
		errors.append("%s: needs 1-2 creature types, has %d" % [label, type_count])
	if species.creature_types.has(null):
		errors.append("%s: creature type slot is empty" % label)
	elif _has_duplicates(species.creature_types):
		errors.append("%s: duplicate creature types" % label)

	for stat in Stat.all():
		var base := species.get_base(stat)
		if base < StatFormula.MIN_BASE or base > StatFormula.MAX_BASE:
			errors.append(
				(
					"%s: base %s must be %d-%d"
					% [label, Stat.display_name(stat), StatFormula.MIN_BASE, StatFormula.MAX_BASE]
				)
			)
	if species.model_scale <= 0.0:
		errors.append("%s: model_scale must be > 0" % label)
	if species.special_hue_shift < 0.0 or species.special_hue_shift > 1.0:
		errors.append("%s: special_hue_shift must be between 0 and 1" % label)
	if species.special_saturation < 0.0:
		errors.append("%s: special_saturation must not be negative" % label)
	if species.special_brightness <= 0.0:
		errors.append("%s: special_brightness must be > 0" % label)

	var ability_ids: Array[StringName] = []
	if species.basic_attack == null:
		errors.append("%s: basic_attack is missing" % label)
	else:
		if not species.basic_attack.is_damaging():
			errors.append("%s: basic_attack must deal damage" % label)
		errors.append_array(validate_ability(species.basic_attack))
		ability_ids.append(species.basic_attack.id)

	if species.specials.size() > BeastSpeciesData.MAX_SPECIALS:
		errors.append(
			(
				"%s: at most %d specials allowed, has %d"
				% [label, BeastSpeciesData.MAX_SPECIALS, species.specials.size()]
			)
		)
	for special in species.specials:
		if special == null:
			errors.append("%s: specials contain an empty slot" % label)
			continue
		errors.append_array(validate_ability(special))
		ability_ids.append(special.id)
	if _has_duplicates(ability_ids):
		errors.append("%s: duplicate ability ids" % label)
	errors.append_array(_validate_pool(species, label))
	return errors


static func validate_stance(stance: StanceData) -> Array[String]:
	var errors: Array[String] = []
	var label := "Stance '%s'" % stance.id
	if stance.id == &"":
		errors.append("Stance is missing an id")
	for field in [
		"attack_rate_multiplier",
		"damage_dealt_multiplier",
		"damage_taken_multiplier",
		"keep_away_distance",
		"guard_radius",
	]:
		if float(stance.get(field)) <= 0.0:
			errors.append("%s: %s must be > 0" % [label, field])
	if stance.dodge_chance_multiplier < 0.0:
		errors.append("%s: dodge_chance_multiplier must not be negative" % label)
	return errors


## A team needs at least one beast, no species twice and valid loadouts (random members are
## checked when drawn). Empty slots are allowed (New game spec §7.1).
static func _validate_team(team: TeamSetup, label: String) -> Array[String]:
	var errors: Array[String] = []
	if team.members.all(func(member: TeamMember) -> bool: return member == null):
		errors.append("%s needs at least one beast" % label)
	var species_ids: Array[StringName] = []
	var beasts: Array[BeastInstance] = []
	for member in team.members:
		if member == null:
			continue
		if member.level != 0:
			if member.level < StatFormula.MIN_LEVEL or member.level > StatFormula.MAX_LEVEL:
				errors.append(
					(
						"%s: level must be 0 (default) or %d-%d, is %d"
						% [label, StatFormula.MIN_LEVEL, StatFormula.MAX_LEVEL, member.level]
					)
				)
		if member.random:
			continue
		if member.species == null:
			errors.append("%s has an empty beast slot" % label)
			continue
		if member.species.training_dummy:
			if member.dummy_type == null:
				errors.append("%s: a training dummy needs a dummy_type" % label)
			continue
		# Individual beasts are told apart by object: two of one species may share a team.
		if member.beast == null:
			species_ids.append(member.species.id)
		elif beasts.has(member.beast):
			errors.append("%s has the same beast twice" % label)
		else:
			beasts.append(member.beast)
		errors.append_array(_validate_loadout(member, "%s, %s" % [label, member.species.id]))
	if _mixes_dummies(team):
		errors.append("%s mixes training dummies with other beasts" % label)
	if _has_duplicates(species_ids):
		errors.append("%s has the same species twice" % label)
	return errors


## Whether [param team] has training dummies and other members (beasts or random ones):
## a team is either all dummies (practice) or has none (user decision 2026-12-19).
static func _mixes_dummies(team: TeamSetup) -> bool:
	var dummies := 0
	var others := 0
	for member in team.members:
		if member == null or (not member.random and member.species == null):
			continue  # an empty slot, reported on its own
		if not member.random and member.species.training_dummy:
			dummies += 1
		else:
			others += 1
	return dummies > 0 and others > 0


## A chosen loadout: at most MAX_SPECIALS distinct abilities from the species' pool.
## An empty loadout means the default loadout, which validate_species checks.
static func _validate_loadout(member: TeamMember, label: String) -> Array[String]:
	var errors: Array[String] = []
	var loadout := member.get_chosen_loadout()
	if loadout.size() > BeastSpeciesData.MAX_SPECIALS:
		errors.append(
			(
				"%s: at most %d abilities in the loadout, has %d"
				% [label, BeastSpeciesData.MAX_SPECIALS, loadout.size()]
			)
		)
	if _has_duplicates(loadout):
		errors.append("%s: duplicate abilities in the loadout" % label)
	for ability in loadout:
		if ability == null or not member.species.ability_pool.has(ability):
			var ability_id: StringName = ability.id if ability != null else &"<empty>"
			errors.append("%s: loadout ability '%s' is not in the pool" % [label, ability_id])
	return errors


## Pool rules (Cycle 2 spec §3.1): at most MAX_POOL distinct abilities, every special comes
## from the pool. An empty pool is allowed (test species, beasts without a choice).
static func _validate_pool(species: BeastSpeciesData, label: String) -> Array[String]:
	var errors: Array[String] = []
	var pool := species.ability_pool
	if pool.size() > BeastSpeciesData.MAX_POOL:
		errors.append(
			(
				"%s: ability_pool holds at most %d abilities, has %d"
				% [label, BeastSpeciesData.MAX_POOL, pool.size()]
			)
		)
	if pool.has(null):
		errors.append("%s: ability_pool contains an empty slot" % label)
		return errors
	if _has_duplicates(pool.map(func(a: AbilityData) -> StringName: return a.id)):
		errors.append("%s: duplicate abilities in ability_pool" % label)
	if pool.is_empty():
		return errors
	for special in species.specials:
		if special != null and not pool.has(special):
			errors.append("%s: special '%s' is not in ability_pool" % [label, special.id])
	for ability in pool:
		if not species.specials.has(ability):
			errors.append_array(validate_ability(ability))
	return errors


## Combat model v2 spec §5.1: a damaging ability needs a category; a projectile is never
## melee, a damaging dash always is.
static func _validate_category(ability: AbilityData, label: String) -> Array[String]:
	var errors: Array[String] = []
	if ability.category == Category.NONE:
		errors.append("%s: damaging ability needs a category" % label)
	elif ability.shape == Shape.PROJECTILE and ability.category == Category.MELEE:
		errors.append("%s: a projectile cannot be a melee attack" % label)
	elif ability.shape == Shape.DASH and ability.category != Category.MELEE:
		errors.append("%s: a damaging dash must be a melee attack" % label)
	return errors


## Value ranges of the Cycle 2 effects (spec §5). A heal deals no damage and is SELF or a
## CIRCLE around the caster (it heals the caster and the allies in the area).
static func _validate_effect_values(ability: AbilityData, label: String) -> Array[String]:
	var errors: Array[String] = []
	var magnitude := ability.effect_magnitude
	if ability.effect in [Effect.HEAL, Effect.KNOCKBACK] and ability.effect_duration != 0.0:
		errors.append("%s: heal and knockback act at once (effect_duration must be 0)" % label)
	match ability.effect:
		Effect.HEAL:
			if magnitude <= 0.0 or magnitude > 1.0:
				errors.append("%s: heal magnitude must be in (0, 1] (share of max HP)" % label)
			if ability.is_damaging():
				errors.append("%s: a heal deals no damage (power 0)" % label)
			var around_caster := ability.shape == Shape.CIRCLE and ability.reach == 0.0
			if ability.shape != Shape.SELF and not around_caster:
				errors.append("%s: a heal is SELF or a CIRCLE around the caster (reach 0)" % label)
		Effect.SLOW:
			if magnitude <= 0.0 or magnitude >= 1.0:
				errors.append("%s: slow magnitude must be in (0, 1)" % label)
		Effect.KNOCKBACK:
			if magnitude <= 0.0:
				errors.append("%s: knockback distance (magnitude) must be > 0" % label)
			if ability.shape == Shape.SELF:
				errors.append("%s: knockback needs a target (not SELF)" % label)
		Effect.WEAKEN:
			if magnitude <= 0.0:
				errors.append("%s: weaken magnitude must be > 0" % label)
	return errors


static func _has_duplicates(values: Array) -> bool:
	var seen := {}
	for value in values:
		if seen.has(value):
			return true
		seen[value] = true
	return false


## Whether the XP of the top level are not finite or not below XpRules.MAX_TOTAL_XP.
static func _xp_curve_too_large(config: XpConfig) -> bool:
	var top := config.curve_scale * pow(float(StatFormula.MAX_LEVEL), config.curve_exponent)
	return not is_finite(top) or top >= XpRules.MAX_TOTAL_XP


## Whether every level needs more XP than the level before it.
static func _xp_curve_rises(config: XpConfig) -> bool:
	for level in range(StatFormula.MIN_LEVEL + 1, StatFormula.MAX_LEVEL + 1):
		if XpRules.total_xp(level, config) <= XpRules.total_xp(level - 1, config):
			return false
	return true
