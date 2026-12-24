class_name PairStats
extends RefCounted
## Win rates per pairing of an AI-vs-AI balance run with one beast per team (Starter beasts
## spec §8). Bigger teams are ignored: a team's win says nothing about a single pairing.

var _games: Dictionary = {}  # [beast, opponent] -> int
var _wins: Dictionary = {}  # [beast, opponent] -> int


## [param winner]: team id; any other value (draw, timeout) is a game without a win.
func record(lineups: Array, winner: int) -> void:
	if lineups.size() != 2 or lineups[0].size() != 1 or lineups[1].size() != 1:
		return
	_add([lineups[0][0], lineups[1][0]], winner == 0)
	_add([lineups[1][0], lineups[0][0]], winner == 1)


## Share of the battles against [param opponent] that [param beast] won; 0 without battles.
func get_win_rate(beast: StringName, opponent: StringName) -> float:
	var key := [beast, opponent]
	return float(_wins.get(key, 0)) / _games[key] if _games.has(key) else 0.0


## A table with one row and one column per beast, or "" without 1v1 battles.
func report() -> String:
	if _games.is_empty():
		return ""
	var ids := []
	for key: Array in _games:
		if not ids.has(key[0]):
			ids.append(key[0])
	ids.sort_custom(func(a: StringName, b: StringName) -> bool: return String(a) < String(b))
	var header := "%-16s" % ""
	for id: StringName in ids:
		header += " %14s" % id
	var lines: Array[String] = ["Win % of the row against the column:", header]
	for row: StringName in ids:
		var line := "%-16s" % row
		for column: StringName in ids:
			var known := _games.has([row, column])
			line += " %14s" % ("%.1f" % (get_win_rate(row, column) * 100.0) if known else "-")
		lines.append(line)
	return "\n".join(lines)


func _add(key: Array, won: bool) -> void:
	_games[key] = _games.get(key, 0) + 1
	_wins[key] = _wins.get(key, 0) + int(won)
