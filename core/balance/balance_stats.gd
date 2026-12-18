class_name BalanceStats
extends RefCounted
## Results of an AI-vs-AI balance run (TODO item 10): which line-ups play, and per beast
## how often it wins and how much damage it deals. Line-ups are Arrays of species ids;
## team index = team id.

var _battles := 0
var _timeouts := 0
var _durations: Array[float] = []
var _games: Dictionary = {}  # species id -> int
var _wins: Dictionary = {}  # species id -> int
var _damage: Dictionary = {}  # species id -> int
var _damage_taken: Dictionary = {}  # species id -> int
var _ability_damage: Dictionary = {}  # ability id -> int
var _ability_hits: Dictionary = {}  # ability id -> int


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


## One hit of [param ability_id] (basic attacks included).
func record_ability_damage(ability_id: StringName, amount: int) -> void:
	_ability_damage[ability_id] = _ability_damage.get(ability_id, 0) + amount
	_ability_hits[ability_id] = _ability_hits.get(ability_id, 0) + 1


func get_ability_damage(ability_id: StringName) -> int:
	return _ability_damage.get(ability_id, 0)


func get_ability_hits(ability_id: StringName) -> int:
	return _ability_hits.get(ability_id, 0)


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


## Text tables: summary line, one row per beast (best win rate first), then damage per
## ability (most damage first).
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
	lines.append("%-16s %6s %6s %10s %10s" % ["Beast", "Win %", "Games", "Dmg/battle", "Taken/btl"])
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
		]
		lines.append("%-16s %6.1f %6d %10.0f %10.0f" % row)
	lines.append("")
	lines.append("%-22s %8s %6s %8s" % ["Ability", "Damage", "Hits", "Dmg/hit"])
	var abilities := _ability_damage.keys()
	abilities.sort_custom(
		func(a: StringName, b: StringName) -> bool: return _ability_damage[a] > _ability_damage[b]
	)
	for ability_id: StringName in abilities:
		var hits := get_ability_hits(ability_id)
		var total := get_ability_damage(ability_id)
		lines.append("%-22s %8d %6d %8.1f" % [ability_id, total, hits, float(total) / hits])
	return "\n".join(lines)
