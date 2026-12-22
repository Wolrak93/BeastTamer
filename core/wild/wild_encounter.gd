class_name WildEncounter
extends RefCounted
## Rolls who appears in a wild area and builds the battle (Obtaining beasts spec §3.2, §3.3).

## How wild beasts play: a TrainerProfile that the team select does not offer.
const INSTINCT_PATH := "res://data/trainers/wild.tres"


## The wild beasts that the team [param own] (at least one beast) meets in [param area]. They are
## not in a collection yet and can have ailments.
static func roll(
	area: WildAreaData,
	own: Array[BeastInstance],
	rng: RandomNumberGenerator,
	config: WildConfig,
	stat_config: StatConfig,
	xp_config: XpConfig,
	genetics: GeneticsConfig,
) -> Array[BeastInstance]:
	assert(not own.is_empty(), "A wild encounter needs an own team")
	var average := CollectionTeam.average_level_of(own)
	var count := 1 if rng.randf() < config.single_chance else own.size()
	var beasts: Array[BeastInstance] = []
	for i in count:
		var species := area.species[rng.randi_range(0, area.species.size() - 1)]
		var level := average + rng.randi_range(config.level_offset_min, config.level_offset_max)
		if count < own.size() and config.outnumbered_bonus > 0.0:
			level += maxi(1, roundi(level * config.outnumbered_bonus))
		level = clampi(level, area.level_min, area.level_max)
		beasts.append(
			BeastInstance.create(species, level, rng, stat_config, xp_config, genetics, true)
		)
	return beasts


## The battle of [param own] (commanded by the player) against [param wild], led by
## [param instinct].
static func to_battle_setup(
	area: WildAreaData,
	own: Array[BeastInstance],
	wild: Array[BeastInstance],
	instinct: TrainerProfile,
) -> BattleSetup:
	var setup := BattleSetup.new()
	setup.individual_beasts = true
	setup.wild_area = area
	for beasts: Array[BeastInstance] in [own, wild]:
		var team := TeamSetup.new()
		for beast in beasts:
			team.members.append(TeamMember.of_beast(beast))
		setup.teams.append(team)
	setup.teams[1].trainer = instinct
	return setup


## Why the team [param own] cannot go into the wild; "" when it can.
static func team_problem(own: Array[BeastInstance]) -> String:
	if own.is_empty():
		return "Pick your team in the team select first"
	for beast in own:
		var needed := beast.species.get_loadout_size()
		if beast.get_loadout().size() != needed:
			return "%s needs %d abilities" % [beast.get_display_name(), needed]
	return ""
