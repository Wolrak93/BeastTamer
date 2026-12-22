class_name TeamLead
extends RefCounted
## How often the team with some advantage wins the battles of a balance run. A battle that times
## out counts as not won.

var _label: String
var _who: String
var _battles := 0
var _wins := 0


## [param label] and [param who] name the lead in the report, e.g. "IV lead" and "the team with
## more IVs".
func _init(label: String, who: String) -> void:
	_label = label
	_who = who


## One battle: [param leader_team] had the advantage (-1 = nobody, not counted), [param winner] won
## (BattleRules.ONGOING for a timeout).
func record(leader_team: int, winner: int) -> void:
	if leader_team < 0:
		return
	_battles += 1
	if winner == leader_team:
		_wins += 1


func get_battles() -> int:
	return _battles


## Share of the counted battles that the leading team won; 0 without such battles.
func get_win_rate() -> float:
	return float(_wins) / _battles if _battles > 0 else 0.0


## "IV lead: the team with more IVs won 3 of 5 (60.0 %)"; "" without counted battles.
func report_line() -> String:
	if _battles == 0:
		return ""
	return "%s: %s won %d of %d (%.1f %%)" % [_label, _who, _wins, _battles, get_win_rate() * 100.0]
