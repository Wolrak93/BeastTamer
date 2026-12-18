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


## One Array of BeastSpeciesData per team, as BattleManager.setup takes it. Every entry is a
## battle copy of the member's species whose specials are the member's loadout. Random
## members are drawn from [param roster] with [param rng]: a species not yet in their team,
## with its default loadout.
func get_lineups(roster: Array = [], rng: RandomNumberGenerator = null) -> Array:
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()
	var lineups := []
	for team in teams:
		lineups.append(_team_lineup(team, roster, rng))
	return lineups


func _team_lineup(team: TeamSetup, roster: Array, rng: RandomNumberGenerator) -> Array:
	var used: Array[StringName] = []
	for member in team.members:
		if not member.random:
			used.append(member.species.id)
	var lineup := []
	for member in team.members:
		if not member.random:
			lineup.append(_battle_copy(member.species, member.get_loadout()))
			continue
		var drawn := _draw(roster, used, rng)
		if drawn == null:
			push_error("BattleSetup: no roster to draw a random beast from")
			continue
		used.append(drawn.id)
		lineup.append(_battle_copy(drawn, drawn.specials))
	return lineup


## A random roster species whose id is not in [param used]; any roster species when all are
## used (team larger than the roster). Null for an empty roster.
static func _draw(
	roster: Array, used: Array[StringName], rng: RandomNumberGenerator
) -> BeastSpeciesData:
	if roster.is_empty():
		return null
	var candidates := roster.filter(
		func(beast: BeastSpeciesData) -> bool: return not used.has(beast.id)
	)
	if candidates.is_empty():
		candidates = roster
	return candidates[rng.randi_range(0, candidates.size() - 1)]


## A copy of [param beast] for one battle; the species resource itself stays untouched.
static func _battle_copy(beast: BeastSpeciesData, loadout: Array[AbilityData]) -> BeastSpeciesData:
	var copy: BeastSpeciesData = beast.duplicate()
	copy.specials = loadout.duplicate()
	return copy
