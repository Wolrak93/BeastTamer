class_name BattleSetup
extends Resource
## Who fights in a battle (team index = team id) and who commands each team.
## Lives in data/battles/. Checked by DataValidator.validate_battle_setup.

@export var teams: Array[TeamSetup] = []
## Every member fights as an individual beast (Individual beasts spec §7.1): members without one
## get a throw-away BeastInstance in [method resolved]. Set by the team select; the setups in
## data/battles leave it unset and fight with placeholder IVs and training.
@export var individual_beasts := false
## The area of a wild battle (Obtaining beasts spec §3.3); null = a battle against a trainer. Not
## exported: wild battles are rolled, never stored in data/battles.
var wild_area: WildAreaData


## The team without a trainer (commanded by the player), or -1 for AI vs AI.
func get_player_team() -> int:
	for i in teams.size():
		if teams[i].trainer == null:
			return i
	return -1


## A copy of this setup in which every random member is replaced by a drawn species with
## its default loadout: a roster species not yet in that team (see [method _draw]). With
## [member individual_beasts], every member without a beast (training dummies excluded) is then
## replaced by a copy holding a throw-away BeastInstance of its species, level (0 =
## StatConfig.default_level) and chosen loadout; that needs [param stat_config] and
## [param xp_config]; [param genetics] sets their hidden defects (null = script defaults).
## Other members and the trainers are shared, not copied. The battle scene
## fights the resolved setup and replays it on restart, so a restart keeps the drawn beasts and
## their genomes. A drawn beast keeps the level of the slot it fills. Empty
## slots are left out. A random member is drawn from species whose base value sum is within
## [param strength_range] of the opposing beast in the same place (New game spec §7.2); INF = any.
func resolved(
	roster: Array = [],
	rng: RandomNumberGenerator = null,
	stat_config: StatConfig = null,
	xp_config: XpConfig = null,
	genetics: GeneticsConfig = null,
	strength_range: float = INF,
) -> BattleSetup:
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()
	var copy := BattleSetup.new()
	copy.individual_beasts = individual_beasts
	copy.wild_area = wild_area
	for i in teams.size():
		var opponents := _strengths(teams[(i + 1) % teams.size()])
		var team_copy := _resolved_team(teams[i], roster, rng, opponents, strength_range)
		if individual_beasts:
			_give_instances(team_copy, rng, stat_config, xp_config, genetics)
		copy.teams.append(team_copy)
	return copy


## One Array of Combatant per team, as BattleManager.setup takes it. Random members are
## drawn first (see [method resolved]). Every entry is a Combatant: a battle copy of the
## member's species, whose specials are the member's loadout, and the member's level. A member
## with a beast fights at the beast's level with its IVs and training. A training dummy's copy
## gets the member's [member TeamMember.dummy_type] as its only
## creature type and no specials (a dummy never acts, and its loadout is not validated).
## A setup with [member individual_beasts] must be [method resolved] with the configs first:
## get_lineups resolves without them.
func get_lineups(roster: Array = [], rng: RandomNumberGenerator = null) -> Array:
	var lineups := []
	for team in resolved(roster, rng).teams:
		lineups.append(_team_lineup(team))
	return lineups


## A copy whose enemy team (the one the player does not command) has random members in its first
## [param count] slots; its other slots are empty. The player's team is shared, not copied.
func with_random_enemies(count: int) -> BattleSetup:
	var player := maxi(get_player_team(), 0)
	var copy := BattleSetup.new()
	copy.individual_beasts = individual_beasts
	for i in teams.size():
		if i == player:
			copy.teams.append(teams[i])
			continue
		var enemy := TeamSetup.new()
		enemy.trainer = teams[i].trainer
		for slot in teams[i].members.size():
			enemy.members.append(TeamMember.random_pick() if slot < count else null)
		copy.teams.append(enemy)
	return copy


## The base value sums of the chosen beasts of [param team], in slot order. Random members and
## training dummies have none.
static func _strengths(team: TeamSetup) -> Array[int]:
	var strengths: Array[int] = []
	for member in team.members:
		if member != null and not member.random and not member.species.training_dummy:
			strengths.append(member.species.get_base_total())
	return strengths


## [param opponents]: see [method _strengths]. The first random member is compared with the first
## of them, the second with the second and so on, starting over at the end.
static func _resolved_team(
	team: TeamSetup,
	roster: Array,
	rng: RandomNumberGenerator,
	opponents: Array[int],
	strength_range: float,
) -> TeamSetup:
	var used: Array[StringName] = []
	for member in team.members:
		if member != null and not member.random:
			used.append(member.species.id)
	var copy := TeamSetup.new()
	copy.trainer = team.trainer
	var draws := 0
	for member in team.members:
		if member == null:
			continue
		if not member.random:
			copy.members.append(member)
			continue
		var strength := opponents[draws % opponents.size()] if not opponents.is_empty() else 0
		draws += 1
		var drawn := _draw(_fitting(roster, strength, strength_range), used, rng)
		if drawn == null:
			push_error("BattleSetup: no roster to draw a random beast from")
			continue
		used.append(drawn.id)
		var drawn_member := TeamMember.of(drawn)
		drawn_member.level = member.level
		copy.members.append(drawn_member)
	return copy


## Replaces every member of [param team] without a beast (training dummies excluded) by a copy
## holding a throw-away BeastInstance (Individual beasts spec §7.1).
static func _give_instances(
	team: TeamSetup,
	rng: RandomNumberGenerator,
	stat_config: StatConfig,
	xp_config: XpConfig,
	genetics: GeneticsConfig,
) -> void:
	for slot in team.members.size():
		var member := team.members[slot]
		if member.beast != null or member.species.training_dummy:
			continue
		assert(stat_config != null and xp_config != null, "Instances need StatConfig and XpConfig")
		var level := member.level if member.level > 0 else stat_config.default_level
		var instance := BeastInstance.create(
			member.species, level, rng, stat_config, xp_config, genetics
		)
		if not member.loadout.is_empty():
			instance.loadout.assign(member.loadout)
		var copy := TeamMember.of_beast(instance)
		copy.level = level
		team.members[slot] = copy


static func _team_lineup(team: TeamSetup) -> Array:
	var lineup: Array[Combatant] = []
	for member in team.members:
		var copy := _battle_copy(member.species, member.get_loadout())
		if copy.training_dummy:
			_make_dummy(copy, member.dummy_type)
		if member.beast != null:
			var beast := member.beast
			var combatant := Combatant.new(
				copy, beast.level, beast.get_ivs(), beast.training, beast.get_defects()
			)
			combatant.genome = beast.genome
			lineup.append(combatant)
		else:
			lineup.append(Combatant.new(copy, member.level))
	return lineup


## The playable species of [param roster] about as strong as [param strength] (0 = no yardstick);
## all playable ones when none fits. Training dummies are never playable.
static func _fitting(roster: Array, strength: int, strength_range: float) -> Array:
	var playable := roster.filter(
		func(beast: BeastSpeciesData) -> bool: return not beast.training_dummy
	)
	if strength <= 0:
		return playable
	var fitting := playable.filter(
		func(beast: BeastSpeciesData) -> bool:
			return absi(beast.get_base_total() - strength) <= strength * strength_range
	)
	return fitting if not fitting.is_empty() else playable


## A random species of [param playable] whose id is not in [param used]; any of them when all are
## used (a team larger than the choice). Null when there is nothing to draw.
static func _draw(
	playable: Array, used: Array[StringName], rng: RandomNumberGenerator
) -> BeastSpeciesData:
	if playable.is_empty():
		return null
	var candidates := playable.filter(
		func(beast: BeastSpeciesData) -> bool: return not used.has(beast.id)
	)
	if candidates.is_empty():
		candidates = playable
	return candidates[rng.randi_range(0, candidates.size() - 1)]


## Turns the battle copy [param copy] into a dummy of [param dummy_type]: no specials, and
## [param dummy_type] (if set) as its only creature type. Assigns new arrays: the copy shares
## its arrays with the species.
static func _make_dummy(copy: BeastSpeciesData, dummy_type: CreatureTypeData) -> void:
	var no_specials: Array[AbilityData] = []
	copy.specials = no_specials
	if dummy_type != null:
		var types: Array[CreatureTypeData] = [dummy_type]
		copy.creature_types = types


## A copy of [param beast] for one battle; the species resource itself stays untouched.
static func _battle_copy(beast: BeastSpeciesData, loadout: Array[AbilityData]) -> BeastSpeciesData:
	var copy: BeastSpeciesData = beast.duplicate()
	copy.specials = loadout.duplicate()
	return copy
