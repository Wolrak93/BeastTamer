class_name BattleRewards
extends RefCounted
## The XP after a battle (Individual beasts spec §5.2, §7.2): which own beasts get XP, which
## enemies were defeated, and the award itself. Every own beast that took part gets its full XP,
## knocked out or not; enemies never get XP, training dummies neither get nor give any.


## The beasts of [param team] in the resolved [param setup] that [param collection] holds, in
## slot order. Members without a beast (setups from data/battles) and the throw-away instances a
## resolved setup gives members without a collection beast are left out: their XP could never be
## kept. No collection (no save loaded) gives no beasts.
static func team_beasts(
	setup: BattleSetup, team: int, collection: Collection
) -> Array[BeastInstance]:
	var beasts: Array[BeastInstance] = []
	if collection == null:
		return beasts
	for member in setup.teams[team].members:
		if member == null or member.beast == null:
			continue
		if collection.find(member.beast.id) == member.beast:
			beasts.append(member.beast)
	return beasts


## The levels the defeated enemies of [param player_team] fought at: the BeastStates of other
## teams in [param states] that are down. Training dummies never count.
static func defeated_levels(states: Array[BeastState], player_team: int) -> Array[int]:
	var levels: Array[int] = []
	for state in states:
		if state.team == player_team or state.is_alive() or state.species.training_dummy:
			continue
		levels.append(state.stats.level)
	return levels


## Gives each of [param beasts] the XP of the battle at its own level (XpRules.battle_xp with
## [param defeated] and [param won]) and returns what each award did, in the same order.
static func award(
	beasts: Array[BeastInstance],
	defeated: Array[int],
	won: bool,
	stat_config: StatConfig,
	xp_config: XpConfig,
) -> Array[LevelUpResult]:
	var results: Array[LevelUpResult] = []
	for beast in beasts:
		var xp := XpRules.battle_xp(beast.level, defeated, won, xp_config)
		results.append(Progression.award(beast, xp, stat_config, xp_config))
	return results
