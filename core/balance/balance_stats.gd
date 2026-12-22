class_name BalanceStats
extends RefCounted
## Results of an AI-vs-AI balance run (Cycle 1 item 10, Cycle 2 spec §9):
## - which line-ups play
## - per beast: how often it wins, how much damage it deals and takes, how much it heals
## - battles with a level lead: how often the higher-level team wins
## - battles with an IV or health lead: see [member iv_lead] and [member defect_lead]
## - how often team 0 wins: see [member first_team]
## Per-ability numbers are in [member abilities]. Line-ups are Arrays of species ids;
## team index = team id.

## Per-ability results: games equipped, win rate when equipped, damage, healing, interrupts.
var abilities := AbilityStats.new()
## The IV lead of runs with individual genomes.
var iv_lead := IvLead.new()
## The health lead of runs with individual genomes.
var defect_lead := DefectLead.new()
## How often team 0 wins: about half when both teams are alike, else what its genomes or its level
## are worth.
var first_team := TeamLead.new("First team", "team 0")
## Win rates per pairing of runs with one beast per team.
var pairs := PairStats.new()

var _battles := 0
var _timeouts := 0
var _durations: Array[float] = []
var _games: Dictionary = {}  # species id -> int
var _wins: Dictionary = {}  # species id -> int
var _damage: Dictionary = {}  # species id -> int
var _damage_taken: Dictionary = {}  # species id -> int
var _healing: Dictionary = {}  # species id -> int (HP restored by this beast's heals)
var _lead_battles := 0  # battles in which one team had the higher level
var _lead_wins := 0  # ... and that team won


## Every line-up of [param team_size] beasts out of [param ids] against every line-up
## sharing no beast with it. Each pairing appears twice, once from each side.
static func matchups(ids: Array, team_size: int) -> Array:
	var lineups := _combinations(ids, team_size, 0)
	var result := []
	for a: Array in lineups:
		for b: Array in lineups:
			if a != b and not a.any(func(id: Variant) -> bool: return b.has(id)):
				result.append([a, b])
	return result


static func _combinations(ids: Array, size: int, start: int) -> Array:
	if size == 0:
		return [[]]
	var result := []
	for i in range(start, ids.size() - size + 1):
		for rest: Array in _combinations(ids, size - 1, i + 1):
			result.append([ids[i]] + rest)
	return result


## [param winner]: team id, BattleRules.DRAW, or BattleRules.ONGOING for a battle that
## ran out of time (counted as timeout).
func record_battle(lineups: Array, winner: int, duration: float) -> void:
	_battles += 1
	_durations.append(duration)
	pairs.record(lineups, winner)
	if winner == BattleRules.ONGOING:
		_timeouts += 1
	for team in lineups.size():
		for id: StringName in lineups[team]:
			_games[id] = _games.get(id, 0) + 1
			_damage[id] = _damage.get(id, 0)
			if team == winner:
				_wins[id] = _wins.get(id, 0) + 1


func record_damage(id: StringName, amount: int) -> void:
	_damage[id] = _damage.get(id, 0) + amount


func record_damage_taken(id: StringName, amount: int) -> void:
	_damage_taken[id] = _damage_taken.get(id, 0) + amount


## HP that a heal of beast [param id] restored, to itself or an ally.
func record_healing(id: StringName, amount: int) -> void:
	_healing[id] = _healing.get(id, 0) + amount


func get_healing_per_battle(id: StringName) -> float:
	var games := get_games(id)
	return float(_healing.get(id, 0)) / games if games > 0 else 0.0


## A battle in which team [param leader] had the higher level, and its [param winner] (team id,
## BattleRules.DRAW or BattleRules.ONGOING). Draws and timeouts count as not won.
func record_level_lead(leader: int, winner: int) -> void:
	_lead_battles += 1
	if winner == leader:
		_lead_wins += 1


func get_level_lead_battles() -> int:
	return _lead_battles


## Share of the level-lead battles that the higher-level team won; 0 without such battles.
func get_level_lead_win_rate() -> float:
	return float(_lead_wins) / _lead_battles if _lead_battles > 0 else 0.0


func get_games(id: StringName) -> int:
	return _games.get(id, 0)


func get_win_rate(id: StringName) -> float:
	var games := get_games(id)
	return float(_wins.get(id, 0)) / games if games > 0 else 0.0


func get_damage_per_battle(id: StringName) -> float:
	var games := get_games(id)
	return float(_damage.get(id, 0)) / games if games > 0 else 0.0


func get_damage_taken_per_battle(id: StringName) -> float:
	var games := get_games(id)
	return float(_damage_taken.get(id, 0)) / games if games > 0 else 0.0


func get_average_duration() -> float:
	if _durations.is_empty():
		return 0.0
	var total := 0.0
	for duration in _durations:
		total += duration
	return total / _durations.size()


func get_timeouts() -> int:
	return _timeouts


func get_battle_count() -> int:
	return _battles


## Text tables: a summary line, one row per beast (best win rate first), then the ability table
## of [member abilities].
func report() -> String:
	var lines: Array[String] = []
	var shortest: float = _durations.min() if not _durations.is_empty() else 0.0
	var longest: float = _durations.max() if not _durations.is_empty() else 0.0
	lines.append(
		(
			"Battles: %d · timeouts: %d · duration avg %.1f s (min %.1f, max %.1f)"
			% [_battles, _timeouts, get_average_duration(), shortest, longest]
		)
	)
	if _lead_battles > 0:
		lines.append(
			(
				"Level lead: the higher-level team won %d of %d (%.1f %%)"
				% [_lead_wins, _lead_battles, get_level_lead_win_rate() * 100.0]
			)
		)
	for lead: TeamLead in [iv_lead, defect_lead, first_team]:
		var lead_line := lead.report_line()
		if not lead_line.is_empty():
			lines.append(lead_line)
	lines.append(
		(
			"%-16s %6s %6s %10s %10s %10s"
			% ["Beast", "Win %", "Games", "Dmg/battle", "Taken/btl", "Heal/btl"]
		)
	)
	var ids := _games.keys()
	ids.sort_custom(
		func(a: StringName, b: StringName) -> bool: return get_win_rate(a) > get_win_rate(b)
	)
	for id: StringName in ids:
		var row := [
			id,
			get_win_rate(id) * 100.0,
			get_games(id),
			get_damage_per_battle(id),
			get_damage_taken_per_battle(id),
			get_healing_per_battle(id),
		]
		lines.append("%-16s %6.1f %6d %10.0f %10.0f %10.0f" % row)
	lines.append("")
	var pair_table := pairs.report()
	if not pair_table.is_empty():
		lines.append_array([pair_table, ""])
	lines.append(abilities.report())
	return "\n".join(lines)
