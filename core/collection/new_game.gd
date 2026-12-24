class_name NewGame
extends RefCounted
## The save of a new game (New game spec §3.3): the chosen starter, alone in the first team slot.


## A new save created at [param now] (Unix time) with [param starter] at XpConfig.starter_level.
## [param nickname] is cleaned (NicknameRules). The own team has [param team_size] slots.
## [param economy]: the starting coins and seals (null = script defaults).
static func create_save(
	starter: BeastSpeciesData,
	nickname: String,
	team_size: int,
	now: int,
	rng: RandomNumberGenerator,
	stat_config: StatConfig,
	xp_config: XpConfig,
	genetics: GeneticsConfig = null,
	economy: EconomyConfig = null,
) -> SaveData:
	var save := SaveData.new()
	save.created_at = now
	save.played_at = now
	save.inventory = Inventory.starting(economy if economy != null else EconomyConfig.new())
	var beast := BeastInstance.create(
		starter, xp_config.starter_level, rng, stat_config, xp_config, genetics
	)
	beast.nickname = NicknameRules.clean(nickname)
	save.collection.add(beast)
	for slot in team_size:
		save.team.append(beast.id if slot == 0 else 0)
	return save
