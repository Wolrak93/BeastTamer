class_name IvLead
extends RefCounted
## The IV lead of a balance run with random genomes (Individual beasts spec §9 item 8): the team
## whose beasts have the higher IV sum, and how often that team wins. Like the level lead in
## BalanceStats; a battle that times out counts as not won.

var _battles := 0
var _wins := 0


## The sum of all nine IVs of every member of [param team] that holds a beast; members without
## a beast (placeholders) and empty slots add 0.
static func team_iv_sum(team: TeamSetup) -> int:
	var total := 0
	for member in team.members:
		if member == null or member.beast == null:
			continue
		for iv in member.beast.get_ivs():
			total += iv
	return total


## The index of the team with the higher IV sum in [param setup] (two teams); -1 on a tie, which
## includes setups without beasts.
static func leader(setup: BattleSetup) -> int:
	assert(setup.teams.size() == 2, "The IV lead compares two teams")
	var first := team_iv_sum(setup.teams[0])
	var second := team_iv_sum(setup.teams[1])
	if first == second:
		return -1
	return 0 if first > second else 1


## One battle with an IV lead: [param leader_team] had more IVs, [param winner] won
## (BattleRules.ONGOING for a timeout).
func record(leader_team: int, winner: int) -> void:
	_battles += 1
	if winner == leader_team:
		_wins += 1


func get_battles() -> int:
	return _battles


## Share of the IV-lead battles that the team with more IVs won; 0 without such battles.
func get_win_rate() -> float:
	return float(_wins) / _battles if _battles > 0 else 0.0


## "IV lead: the team with more IVs won 3 of 5 (60.0 %)"; "" without IV-lead battles.
func report_line() -> String:
	if _battles == 0:
		return ""
	return (
		"IV lead: the team with more IVs won %d of %d (%.1f %%)"
		% [_wins, _battles, get_win_rate() * 100.0]
	)
