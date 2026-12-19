# Loadout Balancing Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Measure and tune Cycle 2 balance. The balance run gains a random-loadout mode and per-ability and healing statistics. The AI's knockback interrupt only counts wind-ups it can reach in time. A data-only tuning pass brings beasts and abilities into 40–60 % win rates with 0 timeouts.

**Architecture:** Per-ability numbers move from `BalanceStats` into a new pure `core/balance/AbilityStats`. `BalanceStats` owns an `AbilityStats` and adds healing per beast. A new pure `core/balance/RandomLoadout` draws loadouts. `tools/balance_sim.gd` stays a thin driver that wires signals into these classes. The `healed` signal now carries the ability, so healing can be attributed. `Perception.BeastView.winding_up` (bool) becomes `wind_up_left` (seconds), which feeds the TrainerBrain timing rule.

**Tech Stack:** Godot 4.8, GDScript, GUT 9.7.1, gdtoolkit (gdlint + gdformat).

**Spec:** `docs/superpowers/specs/2026-12-18-team-building-design.md` §9 (Balancing) and §10 (Testing). Also `TODO.md` item 7.

---

## Conventions (read first)

- **Commands.** Run them from the project root in PowerShell, or from Bash as `powershell -NoProfile -File scripts/...`:
  - all tests: `./scripts/test.ps1`
  - one script: `./scripts/test.ps1 -gselect=test_ability_stats`
  - lint: `./scripts/lint.ps1`; auto-format: `./scripts/lint.ps1 -Fix`
  - balance: `./scripts/balance.ps1 [-Runs n] [-Loadouts default|random]`
- **New `.gd` files.** `test.ps1` imports first and creates `.gd.uid` files. Commit them together with the script.
- **Lint limits:**
  - lines at most 100 characters
  - at most 20 public methods per file (in tests, `before_each`/`after_each` count too)
  - at most 6 `return`s per function
  - member order: consts, then exports, then public vars, then private vars
- **Typing.** A ternary result is a Variant. Declare the type explicitly (`var x: String = a if c else b`), never with `:=`.
- **Engine errors.** GUT counts engine errors, including `push_error`, as failures.
- **TDD.** Write the test, run it and watch it fail (RED), implement, then run it and watch it pass (GREEN). If a new test passes at once, break the code briefly, show the failure, then restore it.
- **Commits.** Use conventional commits. Every message ends with an empty line and then:
  `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`
- **Layers.** `core/` is pure logic: Resource/RefCounted only, no Node, Engine or Input. `battle/` may use `core/`, never the reverse.
- **Data.** Balancing numbers live in `data/*.tres` only.
- **Pitfall.** `Resource.duplicate()` shares arrays.

## File map

| File | Change | Responsibility |
|---|---|---|
| `battle/abilities/ability_runner.gd` | modify | `healed` carries the ability; `get_wind_up_left(actor)` |
| `battle/ai/beast_ai_controller.gd` | modify | re-emits `healed` with the ability; fills `BeastView.wind_up_left` |
| `battle/battle_scene.gd` | modify | `_on_healed` takes the new parameter |
| `core/balance/ability_stats.gd` | create | per-ability games, win rate when equipped, damage, healing, interrupts, report |
| `core/balance/balance_stats.gd` | modify | owns `abilities: AbilityStats`; healing per beast; report |
| `core/balance/random_loadout.gd` | create | draws MAX_SPECIALS random pool abilities |
| `tools/balance_sim.gd` | modify | `--loadouts=default\|random`, healing, interrupts, timeout lines |
| `scripts/balance.ps1` | modify | `-Loadouts` parameter |
| `core/ai/perception.gd` | modify | `BeastView.wind_up_left` replaces `winding_up` |
| `core/ai/trainer_brain.gd` | modify | knockback interrupt only when it can land in time |
| `data/**/*.tres` | modify (Task 7) | tuning values |
| `docs/balance.md`, `TODO.md`, `CLAUDE.md` | modify | log, ticks, command table |
| tests | see each task | |

---

### Task 1: The `healed` signal carries the ability

Per-ability healing (spec §9) needs to know which ability healed. Today
`healed(healer, target, amount)` has no ability.

**Files:**
- Modify: `battle/abilities/ability_runner.gd` (signal at about line 16, emit in `_resolve_heal` at about line 256)
- Modify: `battle/ai/beast_ai_controller.gd` (signal at about line 18, relay in `_init` at about lines 48–51)
- Modify: `battle/battle_scene.gd` (`_on_healed` at about line 138)
- Test: `tests/battle/test_ability_effects.gd`, `tests/battle/test_battle_scene.gd`

- [ ] **Step 1: Write the failing tests**

In `tests/battle/test_ability_effects.gd`, replace `test_self_heal_restores_the_caster` and the
signal assertions at the end of `test_area_heal_reaches_only_allies_in_the_area`:

```gdscript
func test_self_heal_restores_the_caster() -> void:
	var a := _spawn(0, Vector3.ZERO, [_heal(Shape.SELF, 0.25)])
	a.state.apply_damage(50)
	watch_signals(_controller)
	assert_true(_controller.order_ability(a, 0))
	await wait_physics_frames(3)
	assert_eq(a.state.hp, 75.0)
	var params: Array = get_signal_parameters(_controller, "healed", 0)
	assert_eq(params.slice(0, 3), [a, a, 25])
	assert_eq((params[3] as AbilityData).effect, AbilityData.Effect.HEAL, "the heal is named")
```

In `test_area_heal_reaches_only_allies_in_the_area`, replace the last two
`assert_signal_emitted_with_parameters` lines with:

```gdscript
	var first: Array = get_signal_parameters(_controller, "healed", 0)
	var second: Array = get_signal_parameters(_controller, "healed", 1)
	assert_eq(first.slice(0, 3), [a, a, 20])
	assert_eq(second.slice(0, 3), [a, near, 20])
	assert_eq(first[3], second[3], "both heals come from the same ability")
	assert_eq((first[3] as AbilityData).effect, AbilityData.Effect.HEAL)
```

In `tests/battle/test_battle_scene.gd`, `test_heals_show_a_number_and_a_flash`, change the emit to
pass an ability:

```gdscript
	controller.healed.emit(actor, actor, 12, AbilityData.new())
```

- [ ] **Step 2: Run the tests and watch them fail**

Run: `./scripts/test.ps1 -gselect=test_ability_effects` and `./scripts/test.ps1 -gselect=test_battle_scene`
Expected: FAIL. `params[3]` is out of range (the signal has 3 parameters), and the emit with 4
arguments raises an engine error.

- [ ] **Step 3: Implement**

`battle/abilities/ability_runner.gd`:

```gdscript
## Emitted for every beast a HEAL restored HP to; [param ability] is the heal.
signal healed(healer: BeastActor, target: BeastActor, amount: int, ability: AbilityData)
```

In `_resolve_heal`:

```gdscript
	for i in targets.size():
		if restored[i] > 0:
			healed.emit(actor, targets[i], restored[i], cast.ability)
```

`battle/ai/beast_ai_controller.gd`:

```gdscript
## Emitted for every beast a HEAL restored HP to; [param ability] is the heal.
signal healed(healer: BeastActor, target: BeastActor, amount: int, ability: AbilityData)
```

In `_init`:

```gdscript
	_abilities.healed.connect(
		func(healer: BeastActor, target: BeastActor, amount: int, ability: AbilityData) -> void:
			healed.emit(healer, target, amount, ability)
	)
```

`battle/battle_scene.gd`:

```gdscript
func _on_healed(
	_healer: BeastActor, target: BeastActor, amount: int, _ability: AbilityData
) -> void:
	DamageNumber.spawn_heal(_arena, target.global_position, amount)
	target.flash_heal()
```

Search for other listeners: `grep -rn "healed" --include=*.gd . | grep -v addons`. At the time of
writing there are none besides these three files and the tests above.

- [ ] **Step 4: Run the tests and watch them pass**

Run both scripts again, then the full suite `./scripts/test.ps1`. Expected: all pass.

- [ ] **Step 5: Lint and commit**

```bash
./scripts/lint.ps1
git add battle/abilities/ability_runner.gd battle/ai/beast_ai_controller.gd battle/battle_scene.gd tests/battle/test_ability_effects.gd tests/battle/test_battle_scene.gd
git commit -m "feat: heal signals name the healing ability"
```

---

### Task 2: `AbilityStats` and healing per beast

Spec §9 asks for these numbers:
- per ability: games equipped, **win rate when equipped**, damage and healing per battle
- healing per beast

The target is 40–60 % for every ability. The TODO's knockback check also needs a count of how many
knockback hits interrupted a wind-up.

`BalanceStats` has 15 public methods; adding 6 would exceed the lint limit of 20. So the
per-ability part moves into its own class, `AbilityStats`. `BalanceStats.record_ability_damage`,
`get_ability_damage` and `get_ability_hits` move there as `record_damage`, `get_damage` and
`get_hits`.

**Files:**
- Create: `core/balance/ability_stats.gd`
- Modify: `core/balance/balance_stats.gd`
- Test: create `tests/unit/balance/test_ability_stats.gd`; modify `tests/unit/balance/test_balance_stats.gd`

- [ ] **Step 1: Write the failing tests for `AbilityStats`**

Create `tests/unit/balance/test_ability_stats.gd`:

```gdscript
extends GutTest
## Tests for AbilityStats: per-ability results of a balance run (Cycle 2 spec §9).

const Fx = preload("res://tests/helpers/fixtures.gd")


func test_win_rate_when_equipped() -> void:
	var stats := AbilityStats.new()
	stats.record_loadouts([[[&"a", &"b"], [&"c"]], [[&"d"]]], 0)
	stats.record_loadouts([[[&"a"]], [[&"b"]]], 1)
	assert_eq(stats.get_games(&"a"), 2)
	assert_almost_eq(stats.get_win_rate(&"a"), 0.5, 0.001)
	assert_almost_eq(stats.get_win_rate(&"b"), 1.0, 0.001)
	assert_almost_eq(stats.get_win_rate(&"c"), 1.0, 0.001)
	assert_eq(stats.get_games(&"d"), 1)
	assert_eq(stats.get_win_rate(&"d"), 0.0)


func test_draws_and_timeouts_count_as_games_without_win() -> void:
	var stats := AbilityStats.new()
	stats.record_loadouts([[[&"a"]], [[&"b"]]], BattleRules.DRAW)
	stats.record_loadouts([[[&"a"]], [[&"b"]]], BattleRules.ONGOING)
	assert_eq(stats.get_games(&"a"), 2)
	assert_eq(stats.get_win_rate(&"a"), 0.0)
	assert_eq(stats.get_win_rate(&"b"), 0.0)


func test_damage_per_battle_counts_battles_equipped() -> void:
	var stats := AbilityStats.new()
	stats.record_loadouts([[[&"a"]], [[&"b"]]], 0)
	stats.record_loadouts([[[&"a"]], [[&"b"]]], 0)
	stats.record_damage(&"a", 30)
	stats.record_damage(&"a", 50)
	assert_eq(stats.get_damage(&"a"), 80)
	assert_eq(stats.get_hits(&"a"), 2)
	assert_almost_eq(stats.get_damage_per_battle(&"a"), 40.0, 0.001)
	assert_eq(stats.get_damage_per_battle(&"b"), 0.0)


func test_healing_per_battle() -> void:
	var stats := AbilityStats.new()
	stats.record_loadouts([[[&"mend"]], [[&"b"]]], 0)
	stats.record_loadouts([[[&"mend"]], [[&"b"]]], 1)
	stats.record_healing(&"mend", 25)
	stats.record_healing(&"mend", 15)
	assert_almost_eq(stats.get_healing_per_battle(&"mend"), 20.0, 0.001)


func test_an_ability_never_equipped_has_no_rates() -> void:
	var stats := AbilityStats.new()
	stats.record_damage(&"stray", 10)
	assert_eq(stats.get_games(&"stray"), 0)
	assert_eq(stats.get_win_rate(&"stray"), 0.0)
	assert_eq(stats.get_damage_per_battle(&"stray"), 0.0)
	assert_eq(stats.get_healing_per_battle(&"stray"), 0.0)
	assert_false(stats.is_on_target(&"stray"))


func test_interrupts_are_counted() -> void:
	var stats := AbilityStats.new()
	stats.record_interrupt(&"water_jet")
	stats.record_interrupt(&"water_jet")
	assert_eq(stats.get_interrupts(&"water_jet"), 2)
	assert_eq(stats.get_interrupts(&"other"), 0)


func test_target_band_is_40_to_60_percent_inclusive() -> void:
	var stats := AbilityStats.new()
	_play(stats, &"low_edge", 2, 5)
	_play(stats, &"high_edge", 3, 5)
	_play(stats, &"too_weak", 1, 3)
	_play(stats, &"too_strong", 2, 3)
	assert_true(stats.is_on_target(&"low_edge"))
	assert_true(stats.is_on_target(&"high_edge"))
	assert_false(stats.is_on_target(&"too_weak"))
	assert_false(stats.is_on_target(&"too_strong"))


func test_report_sorts_by_win_rate_and_marks_outliers() -> void:
	var stats := AbilityStats.new()
	_play(stats, &"middle", 1, 2)
	_play(stats, &"best", 2, 2)
	stats.record_damage(&"stray", 5)
	var report := stats.report()
	assert_string_contains(report, "Win %")
	assert_lt(report.find("best"), report.find("middle"), "best win rate first")
	var best_line := _line_of(report, "best")
	var middle_line := _line_of(report, "middle")
	assert_true(best_line.ends_with("*"), "100 % is outside the band")
	assert_false(middle_line.ends_with("*"), "50 % is inside the band")
	assert_string_contains(_line_of(report, "stray"), "-", "no win rate without games")


func test_team_loadouts_list_basic_attack_then_loadout() -> void:
	var alpha := Fx.species_with_pool(&"alpha", 4, 2)
	var beta := Fx.species_with_pool(&"beta", 4, 2)
	var own := TeamSetup.new()
	own.members.assign([TeamMember.of(alpha, [alpha.ability_pool[3]])])
	var enemy := TeamSetup.new()
	enemy.members.assign([TeamMember.of(beta)])
	var setup := BattleSetup.new()
	setup.teams.assign([own, enemy])
	var expected := [
		[[alpha.basic_attack.id, &"alpha_3"]],
		[[beta.basic_attack.id, &"beta_0", &"beta_1"]],
	]
	assert_eq(AbilityStats.team_loadouts(setup), expected, "empty loadout = default loadout")


## [param games] battles with [param id] equipped on team 0, team 0 winning [param wins].
func _play(stats: AbilityStats, id: StringName, wins: int, games: int) -> void:
	for i in games:
		stats.record_loadouts([[[id]], [[]]], 0 if i < wins else 1)


func _line_of(report: String, id: String) -> String:
	for line in report.split("\n"):
		if line.begins_with(id + " "):
			return line
	return ""
```

- [ ] **Step 2: Run and watch it fail**

Run: `./scripts/test.ps1 -gselect=test_ability_stats`
Expected: FAIL. The parser reports that the identifier `AbilityStats` is not declared.

- [ ] **Step 3: Implement `AbilityStats`**

Create `core/balance/ability_stats.gd`:

```gdscript
class_name AbilityStats
extends RefCounted
## Per-ability results of an AI-vs-AI balance run (Cycle 2 spec §9):
## - how often an ability was equipped, and how often its team won then
## - its damage and healing per battle equipped
## - how many of its knockback hits interrupted a wind-up
## Basic attacks count as equipped by every beast that has them. Abilities are keyed by id,
## so an ability that two species share adds up over both.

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
## none was chosen). [param setup] must be resolved, so it has no Random members.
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
	for source: Dictionary in [_games, _damage, _healing]:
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
```

- [ ] **Step 4: Run `test_ability_stats` and watch it pass**

Run: `./scripts/test.ps1 -gselect=test_ability_stats`. Expected: 9 passing.

- [ ] **Step 5: Write the failing tests for `BalanceStats`**

In `tests/unit/balance/test_balance_stats.gd`, replace
`test_ability_damage_is_listed_in_the_report` with these two tests:

```gdscript
func test_report_includes_the_ability_table() -> void:
	var stats := BalanceStats.new()
	stats.record_battle([[&"a"], [&"b"]], 0, 10.0)
	stats.abilities.record_loadouts([[[&"fire_breath"]], [[&"bite"]]], 0)
	stats.abilities.record_damage(&"fire_breath", 25)
	var report := stats.report()
	assert_string_contains(report, "fire_breath")
	assert_string_contains(report, "win rate when equipped")


func test_healing_per_battle_per_beast() -> void:
	var stats := BalanceStats.new()
	stats.record_battle([[&"a"], [&"b"]], 0, 10.0)
	stats.record_battle([[&"a"], [&"b"]], 1, 10.0)
	stats.record_healing(&"a", 30)
	stats.record_healing(&"a", 10)
	assert_almost_eq(stats.get_healing_per_battle(&"a"), 20.0, 0.001)
	assert_eq(stats.get_healing_per_battle(&"b"), 0.0)
	assert_string_contains(stats.report(), "Heal/btl")
```

Run: `./scripts/test.ps1 -gselect=test_balance_stats`
Expected: FAIL. `abilities` and `record_healing` do not exist.

- [ ] **Step 6: Change `BalanceStats`**

In `core/balance/balance_stats.gd`, make these changes:
- the class doc
- the new `abilities` var and `_healing` dictionary
- remove `_ability_damage`, `_ability_hits`, `record_ability_damage`, `get_ability_damage` and `get_ability_hits`
- add `record_healing` and `get_healing_per_battle`
- rewrite `report()`

The top of the file becomes:

```gdscript
class_name BalanceStats
extends RefCounted
## Results of an AI-vs-AI balance run (Cycle 1 item 10, Cycle 2 spec §9):
## - which line-ups play
## - per beast: how often it wins, how much damage it deals and takes, how much it heals
## Per-ability numbers are in [member abilities]. Line-ups are Arrays of species ids;
## team index = team id.

## Per-ability results: games equipped, win rate when equipped, damage, healing, interrupts.
var abilities := AbilityStats.new()

var _battles := 0
var _timeouts := 0
var _durations: Array[float] = []
var _games: Dictionary = {}  # species id -> int
var _wins: Dictionary = {}  # species id -> int
var _damage: Dictionary = {}  # species id -> int
var _damage_taken: Dictionary = {}  # species id -> int
var _healing: Dictionary = {}  # species id -> int (HP restored by this beast's heals)
```

Replace `record_ability_damage`, `get_ability_damage` and `get_ability_hits` with:

```gdscript
## HP that a heal of beast [param id] restored, to itself or an ally.
func record_healing(id: StringName, amount: int) -> void:
	_healing[id] = _healing.get(id, 0) + amount


func get_healing_per_battle(id: StringName) -> float:
	var games := get_games(id)
	return float(_healing.get(id, 0)) / games if games > 0 else 0.0
```

Replace `report()` with:

```gdscript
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
	lines.append(abilities.report())
	return "\n".join(lines)
```

`tools/balance_sim.gd` still calls `_stats.record_ability_damage`. Change it in the same commit, or
the script fails to parse. In `_on_hit`, replace
`_stats.record_ability_damage(ability.id, result.amount)` with:

```gdscript
	_stats.abilities.record_damage(ability.id, result.amount)
```

Check that nothing else uses the removed methods:
`grep -rn "record_ability_damage\|get_ability_damage\|get_ability_hits" --include=*.gd . | grep -v addons`
The expected result is no hits.

- [ ] **Step 7: Run and watch it pass**

Run: `./scripts/test.ps1 -gselect=test_balance_stats`, then `./scripts/test.ps1`. Expected: all pass.

- [ ] **Step 8: Lint and commit**

```bash
./scripts/lint.ps1
git add core/balance/ tests/unit/balance/ tools/balance_sim.gd
git commit -m "feat: per-ability and healing balance statistics"
```

(`core/balance/ability_stats.gd.uid` and `tests/unit/balance/test_ability_stats.gd.uid` are included
by the directory adds.)

---

### Task 3: `RandomLoadout`

In spec §9's random mode, every beast gets 4 (MAX_SPECIALS) random abilities from its pool, drawn
anew for every battle.

**Files:**
- Create: `core/balance/random_loadout.gd`
- Test: create `tests/unit/balance/test_random_loadout.gd`

- [ ] **Step 1: Write the failing test**

Create `tests/unit/balance/test_random_loadout.gd`:

```gdscript
extends GutTest
## Tests for RandomLoadout: random loadouts for the balance run (Cycle 2 spec §9).

const Fx = preload("res://tests/helpers/fixtures.gd")


func _rng(rng_seed: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	return rng


func test_draws_max_specials_distinct_pool_abilities() -> void:
	var species := Fx.species_with_pool(&"alpha", 6, 4)
	var loadout := RandomLoadout.draw(species, _rng(1))
	assert_eq(loadout.size(), BeastSpeciesData.MAX_SPECIALS)
	for ability in loadout:
		assert_has(species.ability_pool, ability)
		assert_eq(loadout.count(ability), 1, "no ability twice")


func test_a_small_pool_is_taken_whole() -> void:
	var species := Fx.species_with_pool(&"alpha", 3, 3)
	var loadout := RandomLoadout.draw(species, _rng(1))
	assert_eq(loadout.size(), 3)
	for ability in species.ability_pool:
		assert_has(loadout, ability)


func test_without_a_pool_the_default_loadout_is_copied() -> void:
	var species := Fx.species()
	species.specials.assign([Fx.ability(&"one"), Fx.ability(&"two")])
	var loadout := RandomLoadout.draw(species, _rng(1))
	assert_eq(loadout, species.specials)
	loadout.clear()
	assert_eq(species.specials.size(), 2, "the species keeps its default loadout")


func test_the_pool_is_left_unchanged() -> void:
	var species := Fx.species_with_pool(&"alpha", 6, 4)
	var before := species.ability_pool.duplicate()
	RandomLoadout.draw(species, _rng(3))
	assert_eq(species.ability_pool, before)


func test_every_pool_ability_gets_drawn_sometimes() -> void:
	var species := Fx.species_with_pool(&"alpha", 6, 4)
	var rng := _rng(7)
	var counts := {}
	for i in 60:
		for ability in RandomLoadout.draw(species, rng):
			counts[ability.id] = counts.get(ability.id, 0) + 1
	assert_eq(counts.size(), 6, "every ability appears")
	for id: StringName in counts:
		assert_lt(counts[id], 60, "%s is not always drawn" % id)


func test_the_same_seed_draws_the_same_loadout() -> void:
	var species := Fx.species_with_pool(&"alpha", 6, 4)
	assert_eq(RandomLoadout.draw(species, _rng(5)), RandomLoadout.draw(species, _rng(5)))
```

- [ ] **Step 2: Run and watch it fail**

Run: `./scripts/test.ps1 -gselect=test_random_loadout`
Expected: FAIL. The parser reports that the identifier `RandomLoadout` is not declared.

- [ ] **Step 3: Implement**

Create `core/balance/random_loadout.gd`:

```gdscript
class_name RandomLoadout
extends RefCounted
## Random loadouts for the balance run (Cycle 2 spec §9): MAX_SPECIALS distinct abilities drawn
## from a species' pool.


## A copy of [param species]' pool shuffled with [param rng] and cut to MAX_SPECIALS abilities.
## A species without a pool gets a copy of its default loadout.
static func draw(species: BeastSpeciesData, rng: RandomNumberGenerator) -> Array[AbilityData]:
	var pool: Array[AbilityData] = species.ability_pool.duplicate()
	if pool.is_empty():
		return species.specials.duplicate()
	for i in range(pool.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var swap := pool[i]
		pool[i] = pool[j]
		pool[j] = swap
	return pool.slice(0, BeastSpeciesData.MAX_SPECIALS)
```

- [ ] **Step 4: Run and watch it pass**

Run: `./scripts/test.ps1 -gselect=test_random_loadout`. Expected: 6 passing.

Two tests may pass on purpose before the shuffle is right: `test_the_pool_is_left_unchanged` and
`test_the_same_seed_draws_the_same_loadout`. Show a break proof for them:
- Temporarily shuffle `species.ability_pool` in place (drop `.duplicate()`). The pool test must fail.
- Restore the code.

- [ ] **Step 5: Lint and commit**

```bash
./scripts/lint.ps1
git add core/balance/ tests/unit/balance/
git commit -m "feat: random loadouts for the balance run"
```

---

### Task 4: Balance run with `-Loadouts`, healing, interrupts and timeout details

`tools/` is a thin driver that is not unit-tested. All logic it uses is tested in Tasks 1–3. This task
is checked by running it.

**Files:**
- Modify: `tools/balance_sim.gd`
- Modify: `scripts/balance.ps1`

- [ ] **Step 1: Replace `tools/balance_sim.gd`**

Replace the whole file with:

```gdscript
extends SceneTree
## Headless AI-vs-AI balance run (Cycle 1 item 10, Cycle 2 spec §9). Plays every line-up of the
## roster (data/species) against every other line-up, from both sides, with an AI trainer on
## each team. It prints:
## - per beast: win rate, damage dealt and taken, healing
## - per ability: the win rate when equipped
## - battle durations, and one line per timeout (to find stalemates)
##
## Run via ./scripts/balance.ps1 (fixed frame rate: game time runs as fast as the CPU allows).
## Arguments after "--":
## - --trainer=<id> (default normal)
## - --runs=<n> (default 1)
## - --team-size=<n> (default 2)
## - --timeout=<game seconds> (default 120)
## - --loadouts=default|random (default: default loadouts; random: every beast gets
##   MAX_SPECIALS random pool abilities, drawn anew for every battle)

const SCENE_PATH := "res://battle/battle_scene.tscn"
const LOADOUT_MODES: Array[String] = ["default", "random"]

var _stats := BalanceStats.new()
var _rng := RandomNumberGenerator.new()
var _controller: BeastAIController


func _init() -> void:
	var options := _parse_args()
	if not LOADOUT_MODES.has(options.loadouts):
		push_error("Unknown --loadouts=%s (use default or random)" % options.loadouts)
		quit(1)
		return
	_rng.randomize()
	var roster := _load_roster()
	var ids: Array = roster.keys()
	ids.sort()
	var trainer: TrainerProfile = load("res://data/trainers/%s.tres" % options.trainer)
	var matchups := BalanceStats.matchups(ids, options.team_size)
	print(
		(
			"Balance run: %d beasts, %d match-ups x %d run(s), trainer %s, %s loadouts"
			% [ids.size(), matchups.size(), options.runs, options.trainer, options.loadouts]
		)
	)
	var random: bool = options.loadouts == "random"
	for run in options.runs:
		for matchup: Array in matchups:
			await _play(matchup, _setup_for(matchup, roster, trainer, random), options.timeout)
	print(_stats.report())
	quit(1 if _stats.get_battle_count() == 0 else 0)


## One team per line-up. Each beast gets its default loadout, or a random one when
## [param random] is set.
func _setup_for(
	lineups: Array, roster: Dictionary, trainer: TrainerProfile, random: bool
) -> BattleSetup:
	var setup := BattleSetup.new()
	for lineup: Array in lineups:
		var team := TeamSetup.new()
		for id: StringName in lineup:
			var species: BeastSpeciesData = roster[id]
			var loadout: Array = RandomLoadout.draw(species, _rng) if random else []
			team.members.append(TeamMember.of(species, loadout))
		team.trainer = trainer
		setup.teams.append(team)
	return setup


func _play(lineups: Array, setup: BattleSetup, timeout: float) -> void:
	var scene: Node = (load(SCENE_PATH) as PackedScene).instantiate()
	scene.setup = setup
	root.add_child(scene)
	await process_frame  # let the scene run _ready
	var manager: BattleManager = scene.find_children("*", "BattleManager", true, false)[0]
	_controller = scene.find_children("*", "BeastAIController", true, false)[0]
	_controller.hit.connect(_on_hit)
	_controller.healed.connect(_on_healed)
	while manager.get_phase() != BattleManager.Phase.OVER and manager.get_fight_time() < timeout:
		await physics_frame
	var winner := manager.get_winner()
	_stats.record_battle(lineups, winner, manager.get_fight_time())
	_stats.abilities.record_loadouts(AbilityStats.team_loadouts(setup), winner)
	if winner == BattleRules.ONGOING:
		print(_timeout_line(setup))
	scene.queue_free()
	await process_frame


func _on_hit(
	attacker: BeastActor, target: BeastActor, result: DamageCalculator.Result, ability: AbilityData
) -> void:
	_stats.record_damage(attacker.state.species.id, result.amount)
	_stats.record_damage_taken(target.state.species.id, result.amount)
	_stats.abilities.record_damage(ability.id, result.amount)
	# The hit signal comes before the knockback, so a target that is still casting now is
	# interrupted by this hit.
	var knocks_back := ability.effect == AbilityData.Effect.KNOCKBACK and not result.evaded
	if knocks_back and target.state.is_alive() and _controller.is_casting(target):
		_stats.abilities.record_interrupt(ability.id)


func _on_healed(
	healer: BeastActor, _target: BeastActor, amount: int, ability: AbilityData
) -> void:
	_stats.record_healing(healer.state.species.id, amount)
	_stats.abilities.record_healing(ability.id, amount)


## A battle that ran out of time: every beast with its team and HP, and the loadouts.
func _timeout_line(setup: BattleSetup) -> String:
	var beasts: Array[String] = []
	for actor in _controller.get_actors():
		var state := actor.state
		beasts.append(
			(
				"%s (team %d) %d/%d HP"
				% [state.species.id, state.team, roundi(state.hp), roundi(state.max_hp)]
			)
		)
	return "Timeout: %s · loadouts %s" % [", ".join(beasts), AbilityStats.team_loadouts(setup)]


func _load_roster() -> Dictionary:
	var roster := {}
	for species in Roster.load_species():
		roster[species.id] = species
	return roster


func _parse_args() -> Dictionary:
	var options := {
		"trainer": "normal", "runs": 1, "team_size": 2, "timeout": 120.0, "loadouts": "default"
	}
	for arg in OS.get_cmdline_user_args():
		var parts := arg.trim_prefix("--").split("=")
		if parts.size() != 2:
			continue
		match parts[0]:
			"trainer":
				options.trainer = parts[1]
			"runs":
				options.runs = int(parts[1])
			"team-size":
				options.team_size = int(parts[1])
			"timeout":
				options.timeout = float(parts[1])
			"loadouts":
				options.loadouts = parts[1]
	return options
```

- [ ] **Step 2: Add `-Loadouts` to `scripts/balance.ps1`**

Replace the header, `param` line and the second `& $godot` call:

```powershell
# Headless AI-vs-AI balance run over the whole roster (tools/balance_sim.gd).
# Usage: ./scripts/balance.ps1 [-Trainer normal] [-Runs 1] [-TeamSize 2] [-Loadouts default|random]
param(
    [string]$Trainer = "normal",
    [int]$Runs = 1,
    [int]$TeamSize = 2,
    [ValidateSet("default", "random")][string]$Loadouts = "default"
)
```

```powershell
    & $godot --headless --fixed-fps 60 --path . -s res://tools/balance_sim.gd -- `
        "--trainer=$Trainer" "--runs=$Runs" "--team-size=$TeamSize" "--loadouts=$Loadouts"
```

- [ ] **Step 3: Lint, run the tests, and run both modes**

```bash
./scripts/lint.ps1
./scripts/test.ps1
./scripts/balance.ps1 -Runs 1
./scripts/balance.ps1 -Runs 1 -Loadouts random
```

Each balance run takes about 4–5 minutes; run them with a long timeout or in the background.
For each run, the expected output is:
- the header line with "default loadouts" or "random loadouts"
- 90 battles
- the beast table with a `Heal/btl` column
- the ability table with `Games`, `Win %`, `Dmg/btl`, `Heal/btl`, `Hits` and `Intr`
- no `ERROR` or `SCRIPT ERROR` lines

In the random run, pool abilities that are not in a default loadout must show `Games` > 0.
Examples are `cauterize`, `boulder_toss` and `chill_touch`; check the ids in `data/abilities/`.
Timeouts, if any, print a `Timeout:` line.

Save both outputs in the session scratchpad folder and report the numbers in your summary. They are
the starting point for Task 7.

- [ ] **Step 4: Commit**

```bash
git add tools/balance_sim.gd scripts/balance.ps1
git commit -m "feat: balance run with random loadouts, healing and interrupt stats"
```

---

### Task 5: AI-vs-AI smoke test with random loadouts

Spec §10 asks for an AI-vs-AI smoke test with random loadouts.

**Files:**
- Modify: `tests/battle/test_ai_battle_smoke.gd`

- [ ] **Step 1: Write the test and extract the shared run helper**

In `tests/battle/test_ai_battle_smoke.gd`, add a `_run` helper and use it in all battles. Add the new
test. The file after `after_each` becomes:

```gdscript
func test_ai_vs_ai_battle_ends_with_a_result() -> void:
	var manager := await _run(load("res://data/battles/ai_vs_ai.tres"))
	assert_eq(manager.get_phase(), BattleManager.Phase.OVER)
	assert_ne(manager.get_winner(), BattleRules.ONGOING)
	gut.p("AI vs AI: winner %d after %.1f s" % [manager.get_winner(), manager.get_fight_time()])


## Spec §5/§9: heals fade (heal_decay), so even two teams that all heal reach a result.
func test_heal_heavy_ai_battle_still_ends() -> void:
	var trainer: TrainerProfile = load("res://data/trainers/normal.tres")
	var blue := TeamSetup.new()
	blue.members.assign([_healer(&"felsbrecher"), _healer(&"dornranke")])
	blue.trainer = trainer
	var red := TeamSetup.new()
	red.members.assign([_healer(&"glutschwinge"), _healer(&"funkenwerk")])
	red.trainer = trainer
	var setup := BattleSetup.new()
	setup.teams.assign([blue, red])
	var manager := await _run(setup)
	assert_eq(manager.get_phase(), BattleManager.Phase.OVER)
	gut.p("Heal-heavy: winner %d after %.1f s" % [manager.get_winner(), manager.get_fight_time()])


## Spec §10: a battle where every beast has a random loadout also ends.
func test_random_loadout_ai_battle_ends() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var trainer: TrainerProfile = load("res://data/trainers/normal.tres")
	var roster := Roster.load_species()
	var setup := BattleSetup.new()
	for team in 2:
		var team_setup := TeamSetup.new()
		for species in roster.slice(team * 2, team * 2 + 2):
			team_setup.members.append(TeamMember.of(species, RandomLoadout.draw(species, rng)))
		team_setup.trainer = trainer
		setup.teams.append(team_setup)
	assert_eq(DataValidator.validate_battle_setup(setup), [] as Array[String])
	var manager := await _run(setup)
	assert_eq(manager.get_phase(), BattleManager.Phase.OVER)
	assert_ne(manager.get_winner(), BattleRules.ONGOING)
	gut.p("Random loadouts: winner %d after %.1f s" % [manager.get_winner(), manager.get_fight_time()])


## Plays [param setup] until the battle is over or TIMEOUT game seconds have passed.
func _run(setup: BattleSetup) -> BattleManager:
	var scene: Node = SCENE.instantiate()
	scene.setup = setup
	add_child_autofree(scene)
	await wait_physics_frames(1)
	var manager: BattleManager = scene.find_children("*", "BattleManager", true, false)[0]
	await wait_until(
		func() -> bool: return manager.get_phase() == BattleManager.Phase.OVER, TIMEOUT
	)
	return manager
```

Keep `_healer` unchanged at the end of the file.
- `DataValidator.validate_battle_setup(setup: BattleSetup) -> Array[String]`
- `Roster.load_species() -> Array[BeastSpeciesData]`, sorted by id

The new `gut.p` line is longer than 100 characters. Wrap it the way `./scripts/lint.ps1 -Fix` does,
or split the message into a local variable.

- [ ] **Step 2: Run it**

Run: `./scripts/test.ps1 -gselect=test_ai_battle_smoke`. Expected: 3 passing.

The new test drives existing code, so it passes at once. As a break proof:
- Temporarily make `RandomLoadout.draw` return `[species.ability_pool[0], species.ability_pool[0]]`
  (a duplicate). The validator assertion must fail.
- Restore the code.

- [ ] **Step 3: Lint and commit**

```bash
./scripts/lint.ps1
git add tests/battle/test_ai_battle_smoke.gd
git commit -m "test: AI-vs-AI smoke test with random loadouts"
```

---

### Task 6: Knockback interrupts only count wind-ups they can reach

This is the TODO item 7 check. The TrainerBrain adds `KNOCKBACK_INTERRUPT_SCORE` (+30) whenever an
enemy is winding up, however little of the wind-up is left. An order takes effect after the trainer's
`reaction_delay` (normal: 0.4 s), and then the caster winds up itself:
- 0.2–0.7 s for the knockback abilities
- enemy wind-ups are 0.2–1.0 s

So most knockbacks chosen for the bonus land after the wind-up has resolved. From now on the bonus
counts only when `wind_up_left > reaction_delay + ability.wind_up`. Walking into reach and projectile
flight are not counted, so the rule is still slightly optimistic.

`Perception.BeastView.winding_up` (bool) becomes `wind_up_left` (seconds, 0 = not winding up). It has
one production reader (TrainerBrain) and one writer (BeastAIController).

**Files:**
- Modify: `battle/abilities/ability_runner.gd` (new `get_wind_up_left`, next to `is_casting` at about line 92)
- Modify: `battle/ai/beast_ai_controller.gd` (`_view_of` at about line 178)
- Modify: `core/ai/perception.gd` (`BeastView`)
- Modify: `core/ai/trainer_brain.gd` (`KNOCKBACK_INTERRUPT_SCORE` doc at about line 42, `_knockback_value` at about line 276)
- Test: `tests/battle/test_ability_effects.gd`, `tests/unit/ai/test_trainer_brain_effects.gd`

- [ ] **Step 1: Write the failing tests**

In `tests/battle/test_ability_effects.gd`, replace `test_perception_shows_who_is_winding_up` with:

```gdscript
func test_perception_shows_how_long_a_wind_up_lasts() -> void:
	var blast := Fx.ability(&"blast", [D.FIRE], 10.0, 10.0)
	blast.shape = Shape.CIRCLE
	blast.reach = 0.0
	blast.area_size = 3.0
	blast.wind_up = 1.0
	var a := _spawn(0, Vector3(0, 0, 4))
	var b := _spawn(1, Vector3(0, 0, -4), [blast])
	assert_eq(_controller.build_perception(a).enemies[0].wind_up_left, 0.0)
	assert_true(_controller.order_ability(b, 0))
	await wait_seconds(0.1)
	var seen_by_a := _controller.build_perception(a)
	assert_between(seen_by_a.enemies[0].wind_up_left, 0.5, 0.95, "about 0.9 s of 1 s left")
	assert_eq(seen_by_a.me.wind_up_left, 0.0)
	assert_gt(_controller.build_perception(b).me.wind_up_left, 0.0)
```

In `tests/unit/ai/test_trainer_brain_effects.gd`, make these changes:
- `test_knockback_goes_for_an_enemy_winding_up`: replace `p.enemies[1].winding_up = true` with
  `p.enemies[1].wind_up_left = 2.0`
- `test_area_knockback_counts_every_enemy_inside`: replace `enemy.winding_up = true` with
  `enemy.wind_up_left = 2.0`
- add this test after `test_area_knockback_counts_every_enemy_inside`:

```gdscript
func test_knockback_skips_a_wind_up_it_cannot_reach_in_time() -> void:
	# Reaction delay 0.4 s (profile default) + own wind-up 0.3 s = 0.7 s until it lands.
	var push := _special(Effect.KNOCKBACK, 3.0, Shape.SINGLE, 8.0, 0.0)
	push.wind_up = 0.3
	var enemy := [[_enemy(), Vector3(0, 0, -3)]]
	var late := Fx.perception(_me([push]), Vector3.ZERO, [], enemy)
	late.enemies[0].wind_up_left = 0.5
	assert_eq(_decide(late).size(), 0, "the wind-up resolves before the push lands")
	var early := Fx.perception(_me([push]), Vector3.ZERO, [], enemy)
	early.enemies[0].wind_up_left = 0.9
	assert_eq(_decide(early).size(), 1, "the push lands while the enemy still winds up")
```

- [ ] **Step 2: Run and watch it fail**

Run: `./scripts/test.ps1 -gselect=test_ability_effects` and `./scripts/test.ps1 -gselect=test_trainer_brain_effects`
Expected: FAIL. `wind_up_left` does not exist on `BeastView`.

- [ ] **Step 3: Implement**

`core/ai/perception.gd`, in `BeastView`, replace the `winding_up` var and its doc with:

```gdscript
	## Seconds until this beast's special wind-up resolves; 0 when it is not winding up.
	## A knockback that lands before then cancels the wind-up.
	var wind_up_left := 0.0
```

`battle/abilities/ability_runner.gd`, after `is_casting`:

```gdscript
## Seconds until the actor's wind-up resolves; 0 when it is not winding up.
func get_wind_up_left(actor: BeastActor) -> float:
	return (_casts[actor] as Cast).time_left if _casts.has(actor) else 0.0
```

`battle/ai/beast_ai_controller.gd`, `_view_of`:

```gdscript
func _view_of(actor: BeastActor) -> Perception.BeastView:
	var view := Perception.BeastView.new(actor.state, actor.global_position)
	view.wind_up_left = _abilities.get_wind_up_left(actor)
	return view
```

`core/ai/trainer_brain.gd`, replace the doc of `KNOCKBACK_INTERRUPT_SCORE` and the start of
`_knockback_value`:

```gdscript
## Value of knocking back a beast that is winding up a special (the wind-up is cancelled), if
## the knockback can land before the wind-up resolves.
const KNOCKBACK_INTERRUPT_SCORE := 30.0
```

```gdscript
## A knockback cancels a wind-up, but only if it can land in time. The order takes effect after
## the trainer's reaction delay, then the caster winds up itself. Walking into reach and
## projectile flight are not counted. A ranged caster also gains room by pushing a melee
## attacker away.
func _knockback_value(p: Perception, enemy: Perception.BeastView, ability: AbilityData) -> float:
	var value := 0.0
	if enemy.wind_up_left > _profile.reaction_delay + ability.wind_up:
		value += KNOCKBACK_INTERRUPT_SCORE
```

The rest of `_knockback_value` stays unchanged. Check that no reader is left:
`grep -rn "winding_up" --include=*.gd . | grep -v addons`. The expected result is no hits.

- [ ] **Step 4: Run and watch it pass**

Run both scripts again, then `./scripts/test.ps1`. Expected: all pass.

- [ ] **Step 5: Lint and commit**

```bash
./scripts/lint.ps1
git add battle/abilities/ability_runner.gd battle/ai/beast_ai_controller.gd core/ai/perception.gd core/ai/trainer_brain.gd tests/battle/test_ability_effects.gd tests/unit/ai/test_trainer_brain_effects.gd
git commit -m "feat: knockback interrupts only count wind-ups they can reach in time"
```

---

### Task 7: Balancing pass (data only)

This task meets spec §9 with the tools from Tasks 1–6. It is iterative tuning, not TDD. **Change only
`.tres` files in `data/`** (abilities, species, `combat_config.tres`). Do not change code, AI
constants or trainers. If a target seems to need a code or mechanics change, stop and report back
with a proposal. An example is the kiting stalemate: a ranged keep-distance beast against a slow
healing tank.

**Targets (all three at the same time, on the final runs):**
1. Default loadouts (`./scripts/balance.ps1 -Runs 3`): every beast wins 40–60 %.
2. Random loadouts (`./scripts/balance.ps1 -Loadouts random -Runs 5`): every ability wins 40–60 %
   when equipped. These are the rows without `*` in the ability table. Basic attacks are listed too.
   They mirror their beast's win rate, which is fine.
3. Both runs: 0 timeouts.

**Noise.** With `-Runs 5`, each pool ability is equipped in about 100 games, so its win rate is
accurate to about ±10 points. Each beast gets 180 games in `-Runs 3` (±7 points). Only act on an
outlier that shows up in two runs in a row, or that is far outside the band (under 30 % or over
70 %).

**Speed.** A `-Runs 1` round takes about 4–5 minutes. The two modes are separate Godot processes and
can run in parallel (start both in the background). Write each output to a file in the session
scratchpad folder, for example `balance_r2_default.txt`. For tuning rounds, use `-Runs 2` (default)
and `-Runs 3` (random). Use the full `-Runs 3` / `-Runs 5` only for the final check.

**Levers, from the gentlest to the strongest:**
- `power`
- `cooldown`
- `wind_up`
- `effect_magnitude` / `effect_duration`
- `reach` / `area_size`
- species `max_hp`, `attack`, `defense`, `move_speed`
- `combat_config.tres` `heal_decay`
- which pool abilities are in a default loadout (`specials`)

Never change a species' creature types or the type chart; they are design, not balance. Change 1–3
values per round and keep a list of every change with its old and new value.

**Known problems to look at first:**
- The kiting stalemate from TODO item 7: Dornranke against a low-HP Felsbrecher that heals with
  Rallying Stomp. The `Timeout:` lines show the beasts, their HP and loadouts.
  Data-only levers:
  - Rallying Stomp's heal or cooldown
  - Felsbrecher's `move_speed`
  - Dornranke's damage against rock (Felsbrecher resists piercing)
- The starting numbers after item 4 were Felsbrecher 68 % and Gezeitenschlund 61 %, against
  Aschmotte 39 % and Glutschwinge 40 %.

**Stop rule:**
- At most 8 tuning rounds.
- If the targets are not met after round 8, stop. Report back with:
  - the remaining outliers
  - your best explanation
  - the options, as DONE_WITH_CONCERNS

- [ ] **Step 1: Starting point.** Use the outputs of Task 4 Step 3. If they are missing, run
  `-Runs 2` (default) and `-Runs 3` (random). Note the out-of-band beasts and abilities and every
  `Timeout:` line.

- [ ] **Step 2: Tuning rounds.** Repeat these steps:
  1. Change 1–3 values.
  2. Run both modes.
  3. Compare against the previous round.
  4. Revert a change that made things worse.

  Stop when the targets are met or after round 8.

- [ ] **Step 3: Final check.** Run `./scripts/balance.ps1 -Runs 3` and
  `./scripts/balance.ps1 -Loadouts random -Runs 5`. Both must meet all three targets.

- [ ] **Step 4: Tests still pass.** Run `./scripts/test.ps1`. Some tests may pin a data value of an
  ability or species. If such a test asserts the data value itself, update the expected value. If it
  checks a behavior that the new value breaks, stop and report.

- [ ] **Step 5: Log in `docs/balance.md`.**

  1. Update the "How to measure" paragraph at the top: describe `-Loadouts random` and the
     per-ability table (win rate when equipped, Intr = knockback hits that interrupted a wind-up).
  2. Append a section in the style of the existing one:

```markdown
## 2026-12-19 — loadout pass (feature/loadout-balancing)

Targets (Cycle 2 spec §9): beasts 40–60 % with default loadouts, every ability 40–60 % when
equipped with random loadouts, 0 timeouts in both modes.

### Starting point

<default-loadout beast table: Beast | Win % | Dmg / battle | Taken / battle | Heal / battle>
<random-loadout: the out-of-band abilities with their win rate; the number of timeouts and the
Timeout lines in short>

### Changes

| Ability / species | Change |
|---|---|
| <name> | <field old → new>, one row per change, with a short reason where it is not obvious |

### Result (default: 3 runs, 270 battles; random: 5 runs, 450 battles)

<default-loadout beast table>
<random-loadout ability table: Ability | Games | Win % | Dmg / battle | Heal / battle | Interrupts>

Average battle: <x> s (min <y>, max <z>) default; <x> s random. Timeouts: 0 / 0.

### Knockback interrupts

<interrupt hits / knockback hits per knockback ability, and one sentence on whether the timing
rule of Task 6 makes knockbacks land in time>

### Open points for the playtest

<anything the numbers cannot show, e.g. control effects without damage>
```

  Fill every `<...>` with the real numbers. No placeholder may remain.

- [ ] **Step 6: Lint and commit**

```bash
./scripts/lint.ps1
git add data/ docs/balance.md tests/
git commit -m "feat: loadout balancing pass"
```

(`tests/` only if Step 4 changed a test.)

---

### Task 8: Verify and update the docs

**Files:**
- Modify: `TODO.md` (item 7)
- Modify: `CLAUDE.md` (commands table)

- [ ] **Step 1: Full verification**

```bash
./scripts/test.ps1
./scripts/lint.ps1
```

Expected:
- `All tests passed` (the only orphans are the pre-existing ones from `test_ability_bar`)
- lint: `Success: no problems found`

- [ ] **Step 2: `CLAUDE.md` commands table**

Replace the balance row with:

```markdown
| AI-vs-AI balance run (whole roster) | `./scripts/balance.ps1 [-Runs 3] [-Loadouts default\|random]` |
```

- [ ] **Step 3: Tick `TODO.md` item 7**

Under `## 7. \`feature/loadout-balancing\``:
- Add the line `- Plan: \`docs/superpowers/plans/2026-12-19-loadout-balancing.md\``.
- Tick every box (`- [x]`).
- Update the knockback check line: add that the rule is now `wind_up_left > reaction_delay +
  own wind-up`, with the interrupt numbers from `docs/balance.md`.
- Update the timeout line: say how it was fixed (which data values).
- Change the starting-point line to a result line with the final default win rates.

- [ ] **Step 4: Commit**

```bash
git add TODO.md CLAUDE.md
git commit -m "docs: tick loadout balancing"
```

- [ ] **Step 5: Stop and hand over.** Do not merge. Merge only after the user has tested and says so.
