class_name BattleSetup
extends Resource
## Who fights in a battle (team index = team id) and who commands each team.
## Lives in data/battles/. Checked by DataValidator.validate_battle_setup.

@export var teams: Array[TeamSetup] = []


## The team without a trainer (commanded by the player), or -1 for AI vs AI.
func get_player_team() -> int:
	for i in teams.size():
		if teams[i].trainer == null:
			return i
	return -1


## A copy of this setup in which every random member is replaced by a drawn species with
## its default loadout: a roster species not yet in that team (see [method _draw]). Other
## members and the trainers are shared, not copied. The battle scene fights the resolved
## setup and replays it on restart, so a restart keeps the drawn beasts. A drawn beast keeps
## the level of the slot it fills.
func resolved(roster: Array = [], rng: RandomNumberGenerator = null) -> BattleSetup:
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()
	var copy := BattleSetup.new()
	for team in teams:
		copy.teams.append(_resolved_team(team, roster, rng))
	return copy


## One Array of Combatant per team, as BattleManager.setup takes it. Random members are
## drawn first (see [method resolved]). Every entry is a Combatant: a battle copy of the
## member's species, whose specials are the member's loadout, and the member's level. A
## training dummy's copy gets the member's [member TeamMember.dummy_type] as its only
## creature type and no specials (a dummy never acts, and its loadout is not validated).
func get_lineups(roster: Array = [], rng: RandomNumberGenerator = null) -> Array:
	var lineups := []
	for team in resolved(roster, rng).teams:
		lineups.append(_team_lineup(team))
	return lineups


static func _resolved_team(team: TeamSetup, roster: Array, rng: RandomNumberGenerator) -> TeamSetup:
	var used: Array[StringName] = []
	for member in team.members:
		if not member.random:
			used.append(member.species.id)
	var copy := TeamSetup.new()
	copy.trainer = team.trainer
	for member in team.members:
		if not member.random:
			copy.members.append(member)
			continue
		var drawn := _draw(roster, used, rng)
		if drawn == null:
			push_error("BattleSetup: no roster to draw a random beast from")
			continue
		used.append(drawn.id)
		var drawn_member := TeamMember.of(drawn)
		drawn_member.level = member.level
		copy.members.append(drawn_member)
	return copy


static func _team_lineup(team: TeamSetup) -> Array:
	var lineup: Array[Combatant] = []
	for member in team.members:
		var copy := _battle_copy(member.species, member.get_loadout())
		if copy.training_dummy:
			_make_dummy(copy, member.dummy_type)
		lineup.append(Combatant.new(copy, member.level))
	return lineup


## A random roster species whose id is not in [param used]; any roster species when all are
## used (team larger than the roster). Training dummies are never drawn. Null when there is
## nothing to draw.
static func _draw(
	roster: Array, used: Array[StringName], rng: RandomNumberGenerator
) -> BeastSpeciesData:
	var playable := roster.filter(
		func(beast: BeastSpeciesData) -> bool: return not beast.training_dummy
	)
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
