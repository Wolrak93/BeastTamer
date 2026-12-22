class_name BeastSerializer
extends RefCounted
## BeastInstance ↔ JSON-ready Dictionary (Individual beasts spec §6.3, §6.4). Loading repairs every
## value the beast's rules depend on and adds a line per repair to a warnings list. An entry that
## cannot become a beast (unknown species, no id > 0) gives null; the caller keeps it raw.

## Bound for [method to_int]: larger floats would wrap around when converted to int.
const INT_LIMIT := 9.0e18


static func to_data(beast: BeastInstance) -> Dictionary:
	var loadout := []
	for ability in beast.loadout:
		loadout.append(String(ability.id))
	return {
		"id": beast.id,
		"species": String(beast.species.id),
		"nickname": beast.nickname,
		"level": beast.level,
		"xp": beast.xp,
		"training": Array(beast.training),
		"focus": beast.focus,
		"banked_points": beast.banked_points,
		"loadout": loadout,
		"sex": Sex.to_id(beast.sex),
		"mother_id": beast.mother_id,
		"father_id": beast.father_id,
		"grandparent_ids": Array(beast.grandparent_ids),
		"genome": GenomeSerializer.to_data(beast.genome),
	}


## The beast stored in [param data], or null when its species is not in [param species_by_id]
## (StringName id -> BeastSpeciesData) or it has no id > 0. Every repaired value adds a line to
## [param warnings]. [param rng] draws a missing sex or appearance genes (null = a new one).
## [param needs_id] false: the child of an egg, which gets id 0.
static func from_data(
	data: Dictionary,
	species_by_id: Dictionary,
	stat_config: StatConfig,
	xp_config: XpConfig,
	warnings: Array[String],
	rng: RandomNumberGenerator = null,
	needs_id: bool = true,
) -> BeastInstance:
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()
	var species_id := StringName(str(data.get("species", "")))
	var species: BeastSpeciesData = species_by_id.get(species_id)
	if species == null:
		warnings.append("unknown species '%s'" % species_id)
		return null
	var beast_id := to_int(data.get("id"), 0) if needs_id else 0
	if needs_id and beast_id <= 0:
		warnings.append("a %s without a valid id" % species_id)
		return null
	var label := "beast %d" % beast_id if needs_id else "the child of an egg"
	var beast := BeastInstance.new()
	beast.id = beast_id
	beast.species = species
	var nickname: Variant = data.get("nickname", "")
	beast.nickname = NicknameRules.clean(nickname) if nickname is String else ""
	if nickname is String and beast.nickname != nickname:
		warnings.append("%s: nickname normalised" % label)
	beast.level = _read_int(
		data, "level", StatFormula.MIN_LEVEL, StatFormula.MAX_LEVEL, label, warnings
	)
	var lowest_xp := XpRules.total_xp(beast.level, xp_config)
	var highest_xp := XpRules.total_xp(StatFormula.MAX_LEVEL, xp_config)
	beast.xp = _read_int(data, "xp", lowest_xp, highest_xp, label, warnings)
	_read_training(beast, data, stat_config, label, warnings)
	_read_loadout(beast, data.get("loadout", []), label, warnings)
	var genome_warnings: Array[String] = []
	beast.genome = GenomeSerializer.from_data(data.get("genome"), genome_warnings, rng)
	for warning in genome_warnings:
		warnings.append("%s: %s" % [label, warning])
	_read_origin(beast, data, rng, label, warnings)
	return beast


## [param raw] as an int when it is an int or a finite float (JSON numbers are floats), kept within
## ±INT_LIMIT; else [param fallback].
static func to_int(raw: Variant, fallback: int) -> int:
	if (raw is int or raw is float) and is_finite(float(raw)):
		return int(clampf(float(raw), -INT_LIMIT, INT_LIMIT)) if raw is float else raw
	return fallback


## data[key] as an int clamped to low..high; a missing, non-numeric, fractional or out-of-range
## value adds a warning.
static func _read_int(
	data: Dictionary, key: String, low: int, high: int, label: String, warnings: Array[String]
) -> int:
	var raw: Variant = data.get(key)
	var value := to_int(raw, low)
	var clamped := clampi(value, low, high)
	if not (raw is int or raw is float) or float(raw) != value or clamped != value:
		warnings.append("%s: %s %s replaced by %d" % [label, key, raw, clamped])
	return clamped


static func _read_training(
	beast: BeastInstance,
	data: Dictionary,
	config: StatConfig,
	label: String,
	warnings: Array[String],
) -> void:
	var raw: Variant = data.get("training")
	var values: Array = raw if raw is Array else []
	if values.size() != Stat.Type.size():
		warnings.append(
			"%s: training has %d values, expected %d" % [label, values.size(), Stat.Type.size()]
		)
	for stat in Stat.all():
		var raw_value: Variant = values[stat] if stat < values.size() else 0
		var value := to_int(raw_value, 0)
		beast.training[stat] = clampi(value, 0, config.training_max)
		if beast.training[stat] != value or not (raw_value is int or raw_value is float):
			warnings.append("%s: training value %s replaced" % [label, raw_value])
	var focus := to_int(data.get("focus"), -1)
	if focus < 0 or focus >= Stat.Type.size():
		warnings.append("%s: focus %s replaced" % [label, data.get("focus")])
		focus = TrainingRules.focus_order(beast.species)[0]
	beast.focus = focus
	var budget := TrainingRules.budget(beast.level, config)
	beast.banked_points = _read_int(data, "banked_points", 0, budget, label, warnings)
	_fit_to_budget(beast, budget, label, warnings)
	# Banked points belong in the focus while it has room (spec §4.2).
	beast.set_focus(beast.focus, config)


## Makes sum(training) + banked_points equal [param budget] (spec §6.4): surplus points come off the
## banked points first, then one at a time off the highest training value; missing points are
## banked.
static func _fit_to_budget(
	beast: BeastInstance, budget: int, label: String, warnings: Array[String]
) -> void:
	var spent := 0
	for value in beast.training:
		spent += value
	var surplus := spent + beast.banked_points - budget
	if surplus == 0:
		return
	warnings.append("%s: training does not match the level (%+d points)" % [label, surplus])
	if surplus < 0:
		beast.banked_points -= surplus
		return
	var from_bank := mini(surplus, beast.banked_points)
	beast.banked_points -= from_bank
	surplus -= from_bank
	while surplus > 0:
		var highest := 0
		for stat in Stat.all():
			if beast.training[stat] > beast.training[highest]:
				highest = stat
		beast.training[highest] -= 1
		surplus -= 1


static func _read_loadout(
	beast: BeastInstance, raw: Variant, label: String, warnings: Array[String]
) -> void:
	if not raw is Array:
		warnings.append("%s: loadout is not a list" % label)
		return
	for raw_id in raw:
		var ability := _pool_ability(beast.species, str(raw_id))
		var full := beast.loadout.size() >= BeastSpeciesData.MAX_SPECIALS
		if ability == null or full or beast.loadout.has(ability):
			warnings.append("%s: loadout entry '%s' dropped" % [label, raw_id])
		else:
			beast.loadout.append(ability)


static func _pool_ability(species: BeastSpeciesData, ability_id: String) -> AbilityData:
	for ability in species.ability_pool:
		if String(ability.id) == ability_id:
			return ability
	return null


## Sex and ancestry (Breeding spec §8.3): a sex that is missing or does not fit the species is drawn
## anew, a bad ancestor id becomes unknown (0).
static func _read_origin(
	beast: BeastInstance,
	data: Dictionary,
	rng: RandomNumberGenerator,
	label: String,
	warnings: Array[String],
) -> void:
	beast.sex = Sex.from_id(data.get("sex"))
	if not Sex.matches(beast.sex, beast.species):
		warnings.append("%s: sex %s drawn anew" % [label, data.get("sex")])
		beast.sex = Sex.random(beast.species, rng)
	beast.mother_id = _ancestor_id(data.get("mother_id"), label, warnings)
	beast.father_id = _ancestor_id(data.get("father_id"), label, warnings)
	var raw: Variant = data.get("grandparent_ids")
	if not raw is Array or raw.size() != beast.grandparent_ids.size():
		warnings.append("%s: the grandparents are not a list of four ids" % label)
		return
	for index in beast.grandparent_ids.size():
		beast.grandparent_ids[index] = _ancestor_id(raw[index], label, warnings)


static func _ancestor_id(raw: Variant, label: String, warnings: Array[String]) -> int:
	var id := to_int(raw, -1)
	if id < 0:
		warnings.append("%s: ancestor id %s replaced by 0" % [label, raw])
		return 0
	return id
