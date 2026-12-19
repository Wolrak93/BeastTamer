class_name AbilityStats
extends RefCounted
## Per-ability results of an AI-vs-AI balance run (Cycle 2 spec §9):
## - how often an ability was equipped, and how often its team won then
## - its damage and healing per battle equipped
## - how many of its knockback hits interrupted a wind-up
## Basic attacks count as equipped by every beast that has them. Abilities are keyed by id,
## so an ability that two species share adds up over both. Games are counted per beast that has
## the ability: one on both sides of a battle counts one win and one loss. (With the current data
## the pools share no ids.)

## Target band for the win rate when equipped (spec §9): no must-pick, no never-pick.
const TARGET_MIN := 0.4
const TARGET_MAX := 0.6

var _games: Dictionary = {}  # ability id -> int
var _wins: Dictionary = {}  # ability id -> int
var _damage: Dictionary = {}  # ability id -> int
var _hits: Dictionary = {}  # ability id -> int
var _healing: Dictionary = {}  # ability id -> int
var _interrupts: Dictionary = {}  # ability id -> int


## The ability ids every beast of a battle fights with. Per team (index = team id) there is
## one Array per member: its basic attack first, then its loadout (the default loadout when
## none was chosen). [param setup] must be resolved, so it has no Random members. Training
## dummies are not expected (the balance run has none): their listed loadout would be the
## species' specials, which a dummy does not use in battle.
static func team_loadouts(setup: BattleSetup) -> Array:
	var result := []
	for team in setup.teams:
		var members := []
		for member in team.members:
			var ids := []
			if member.species.basic_attack != null:
				ids.append(member.species.basic_attack.id)
			for ability in member.get_loadout():
				ids.append(ability.id)
			members.append(ids)
		result.append(members)
	return result


## [param loadouts]: as [method team_loadouts] gives them. [param winner]: a team id, or
## BattleRules.DRAW or BattleRules.ONGOING when no team won.
func record_loadouts(loadouts: Array, winner: int) -> void:
	for team in loadouts.size():
		for beast_ids: Array in loadouts[team]:
			for id: StringName in beast_ids:
				_games[id] = _games.get(id, 0) + 1
				if team == winner:
					_wins[id] = _wins.get(id, 0) + 1


## One hit of [param id] (evaded hits included, with 0 damage).
func record_damage(id: StringName, amount: int) -> void:
	_damage[id] = _damage.get(id, 0) + amount
	_hits[id] = _hits.get(id, 0) + 1


## HP that a heal of [param id] restored (all targets).
func record_healing(id: StringName, amount: int) -> void:
	_healing[id] = _healing.get(id, 0) + amount


## One knockback hit of [param id] that cancelled a wind-up.
func record_interrupt(id: StringName) -> void:
	_interrupts[id] = _interrupts.get(id, 0) + 1


func get_games(id: StringName) -> int:
	return _games.get(id, 0)


## Share of the battles with [param id] equipped that its team won; 0 when never equipped.
func get_win_rate(id: StringName) -> float:
	var games := get_games(id)
	return float(_wins.get(id, 0)) / games if games > 0 else 0.0


func get_damage(id: StringName) -> int:
	return _damage.get(id, 0)


func get_hits(id: StringName) -> int:
	return _hits.get(id, 0)


func get_damage_per_battle(id: StringName) -> float:
	var games := get_games(id)
	return float(get_damage(id)) / games if games > 0 else 0.0


func get_healing_per_battle(id: StringName) -> float:
	var games := get_games(id)
	return float(_healing.get(id, 0)) / games if games > 0 else 0.0


func get_interrupts(id: StringName) -> int:
	return _interrupts.get(id, 0)


## Whether [param id] was equipped and its win rate lies within TARGET_MIN–TARGET_MAX.
func is_on_target(id: StringName) -> bool:
	if get_games(id) == 0:
		return false
	var rate := get_win_rate(id)
	return rate >= TARGET_MIN and rate <= TARGET_MAX


## A text table, best win rate first. Rows outside the target band end in " *".
func report() -> String:
	var lines: Array[String] = [
		(
			"Abilities (win rate when equipped; * = outside %d–%d %%)"
			% [roundi(TARGET_MIN * 100.0), roundi(TARGET_MAX * 100.0)]
		),
		(
			"%-22s %6s %6s %8s %8s %6s %5s"
			% ["Ability", "Games", "Win %", "Dmg/btl", "Heal/btl", "Hits", "Intr"]
		),
	]
	for id: StringName in _ids_by_win_rate():
		var games := get_games(id)
		var win: String = "%.1f" % (get_win_rate(id) * 100.0) if games > 0 else "-"
		var mark: String = " *" if games > 0 and not is_on_target(id) else ""
		var row := [
			id,
			games,
			win,
			get_damage_per_battle(id),
			get_healing_per_battle(id),
			get_hits(id),
			get_interrupts(id),
		]
		lines.append(("%-22s %6d %6s %8.1f %8.1f %6d %5d" % row) + mark)
	return "\n".join(lines)


func _ids_by_win_rate() -> Array:
	var seen := {}
	for source: Dictionary in [_games, _damage, _healing, _interrupts]:
		for id: StringName in source:
			seen[id] = true
	var ids := seen.keys()
	ids.sort_custom(
		func(a: StringName, b: StringName) -> bool:
			var rate_a := get_win_rate(a)
			var rate_b := get_win_rate(b)
			if rate_a != rate_b:
				return rate_a > rate_b
			return String(a) < String(b)
	)
	return ids
