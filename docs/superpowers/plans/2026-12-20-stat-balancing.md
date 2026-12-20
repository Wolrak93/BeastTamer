# Stat Balancing Implementation Plan (Cycle 3.1, item 6)

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Measure and tune the combat model v2. Balance runs can now set a beast level and a level gap,
and a type tally script prints the spread of the type matrix. A data-only tuning pass of base values,
`StatConfig` and the new abilities brings the roster back into its targets at level 128.

**Architecture:**
- `BalanceStats` counts battles with a level lead and how often the higher-level team won.
- `tools/balance_sim.gd` gets `--level` and `--level-gap`. Team 0 is the team that is ahead. Every
  pairing is played from both sides, so every line-up is ahead once and behind once.
- A new pure `core/types/TypeTally` computes the spread of spec §6.4 and the number of abilities per
  damage type. `tools/type_tally.gd` prints it for the data files.
- The tuning itself changes only `data/` (and the base-value table in the game data test and the
  spec), and every round is logged in `docs/balance.md`.

**Tech Stack:** Godot 4.8 / GDScript, GUT 9.7.1, gdtoolkit.

**Spec:** `docs/superpowers/specs/2026-12-19-combat-model-v2-design.md`: §3.4 (Speed), §4.2 (level
factor), §5.3 (new abilities are tuned here), §6.4 (spread), §7.2 (base values), §9 item 6 and §10.

---

## Conventions for every task

- Branch: `feature/stat-balancing` (already created from `development`).
- Running tests, from the project root in PowerShell (or via `powershell -NoProfile -File ...` from Bash):
  - one script: `./scripts/test.ps1 -gselect=<script name>`
  - all scripts: `./scripts/test.ps1`. It runs `--import` first, so commit any new `.gd.uid` files.
  - Run tests in the foreground with a long timeout. Never leave Godot processes running.
- Balance runs can take longer than the 10-minute foreground limit. Start them in the background and
  wait for the notification, and redirect the output to a file in the scratchpad.
- Lint: `./scripts/lint.ps1` (`-Fix` auto-formats). Limits:
  - Line length 100.
  - At most 20 public methods per file. Test functions and `before_each`/`after_each` count.
  - At most 6 `return`s per function.
  - Member order: signals, enums, consts, static vars, exports, public vars, private vars, onready
    vars, functions.
- A ternary result is a Variant: declare the type (`var x: int = a if c else b`), never `:=`.
- GUT counts engine errors, including `push_error`, as failures.
- TDD: run every new or changed test and watch it fail before you change the code.
- Files use LF line endings, tabs and UTF-8. Several files contain non-ASCII characters ("–", "§",
  "—", "·", "×", "−"), so read and write them as UTF-8.
- Commit messages: conventional commits, ending with an empty line and
  `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`. No push, no merge.
- `core/` is pure logic and never loads data files. Tools in `tools/` may load data.
- Balancing numbers live in `data/*.tres` only.

## Decisions (made with the user on 2026-12-20)

- **Level gap: measure only.** The win rate of the higher-level team is measured and logged, but not
  tuned towards a target. A level lead is meant to be strong (spec §4.2). The gap runs must still end
  without timeouts.
- **Base total stays 900.** Tuning moves points between the stats of a species. The game data test
  keeps checking the 900 total.
- **Scope: up to 5 tuning rounds**, each with default loadouts (`-Runs 2`) and random loadouts
  (`-Runs 3`), then one confirming check (`-Runs 3` default, `-Runs 5` random).
- **Level samples:** one default run each at level 32 and level 256 checks that same-level fights last
  about equally long at every level (spec §4.2).

## Targets

| Check | Target |
|---|---|
| Level 128, default loadouts | every beast 40–60 % (aim 45–55 %) |
| Level 128, random loadouts | every beast 40–60 %; abilities 40–60 %, acting only on repeated outliers (noise ±10 points) |
| Timeouts | 0 in every mode, including the level-gap and level-sample runs |
| Average battle, level 128 default | 23–28 s (Cycle 2 ended at 23.6 s; the Cycle 1 goal is about 25 s) |
| Average battle, level 32 and 256 | within ±20 % of the level 128 average |
| Level gap 128 vs 140 | measured and logged only |

## File map

| File | Change | Responsibility |
|---|---|---|
| `core/balance/balance_stats.gd` | modify | level-lead battles and wins, report line |
| `tests/unit/balance/test_balance_stats.gd` | modify | tests for the level lead |
| `tools/balance_sim.gd` | modify | `--level`, `--level-gap`, member levels, level-lead recording |
| `scripts/balance.ps1` | modify | `-Level`, `-LevelGap` |
| `core/types/type_tally.gd` | create | spread per damage type and creature type, abilities per damage type, report |
| `tests/unit/types/test_type_tally.gd` | create | tests for TypeTally |
| `tools/type_tally.gd` | create | loads creature types and the roster's abilities, prints the tally |
| `scripts/type_tally.ps1` | create | runs the tally headless |
| `data/species/*.tres`, `data/stat_config.tres`, `data/abilities/*.tres` | modify (Tasks 6–7) | tuning values |
| `tests/unit/data/test_game_data.gd` | modify (Task 6) | `BASE_VALUES` follows the tuned values |
| `docs/balance.md` | modify | measuring how-to, baseline, rounds, final check |
| spec, `ROADMAP.md`, `CLAUDE.md` | modify (Task 8) | tuned values, tick, commands |

---

### Task 1: `BalanceStats` counts the level lead

**Files:**
- Modify: `core/balance/balance_stats.gd`
- Test: `tests/unit/balance/test_balance_stats.gd`

- [ ] **Step 1: Write the failing tests**

Append to `tests/unit/balance/test_balance_stats.gd`:

```gdscript
func test_level_lead_win_rate() -> void:
	var stats := BalanceStats.new()
	stats.record_level_lead(0, 0)
	stats.record_level_lead(0, 1)
	stats.record_level_lead(1, 1)
	stats.record_level_lead(0, BattleRules.ONGOING)
	assert_eq(stats.get_level_lead_battles(), 4)
	assert_almost_eq(stats.get_level_lead_win_rate(), 0.5, 0.001, "2 of 4 won by the team ahead")


func test_no_level_lead_means_no_rate_and_no_report_line() -> void:
	var stats := BalanceStats.new()
	stats.record_battle([[&"a"], [&"b"]], 0, 10.0)
	assert_eq(stats.get_level_lead_battles(), 0)
	assert_eq(stats.get_level_lead_win_rate(), 0.0)
	assert_false(stats.report().contains("Level lead"))


func test_report_names_the_level_lead() -> void:
	var stats := BalanceStats.new()
	stats.record_battle([[&"a"], [&"b"]], 0, 10.0)
	stats.record_level_lead(0, 0)
	assert_string_contains(stats.report(), "Level lead: the higher-level team won 1 of 1 (100.0 %)")
```

- [ ] **Step 2: Run the tests and watch them fail**

Run: `./scripts/test.ps1 -gselect=test_balance_stats`
Expected: FAIL, `record_level_lead` does not exist (parse error in the test script).

- [ ] **Step 3: Implement**

In `core/balance/balance_stats.gd`, add two private vars after `_healing`:

```gdscript
var _lead_battles := 0  # battles in which one team had the higher level
var _lead_wins := 0  # ... and that team won
```

Add these functions after `get_healing_per_battle`:

```gdscript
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
```

In `report()`, right after the first `lines.append(...)` (the "Battles: ..." summary line), add:

```gdscript
	if _lead_battles > 0:
		lines.append(
			(
				"Level lead: the higher-level team won %d of %d (%.1f %%)"
				% [_lead_wins, _lead_battles, get_level_lead_win_rate() * 100.0]
			)
		)
```

Update the class doc comment: add a line `## - battles with a level lead: how often the higher-level team wins`
to the list.

- [ ] **Step 4: Run the tests and watch them pass**

Run: `./scripts/test.ps1 -gselect=test_balance_stats`
Expected: PASS (12 tests).

- [ ] **Step 5: Lint and commit**

Run: `./scripts/lint.ps1` (clean).

```bash
git add core/balance/balance_stats.gd tests/unit/balance/test_balance_stats.gd
git commit -m "feat: balance stats count how often the higher-level team wins"
```

---

### Task 2: Balance runs at a level and with a level gap

**Files:**
- Modify: `tools/balance_sim.gd`
- Modify: `scripts/balance.ps1`

The tool is a thin driver without unit tests (as before). It is checked by a short run in Step 4.

- [ ] **Step 1: Arguments**

In `tools/balance_sim.gd`, extend the doc comment's argument list:

```gdscript
## - --level=<1–256> (default 0 = StatConfig.default_level): level of every beast
## - --level-gap=<n> (default 0): team 0 is n levels above --level. Every pairing is played from
##   both sides, so every line-up is ahead once and behind once. The report gives the win rate of
##   the team that is ahead.
```

Add a const after `LOADOUT_MODES`:

```gdscript
const MAX_LEVEL := 256
```

In `_parse_args`, add `"level": 0, "level_gap": 0` to `options` (keep the dictionary formatted by
`lint.ps1 -Fix`), and two `match` branches:

```gdscript
			"level":
				options.level = int(parts[1])
			"level-gap":
				options.level_gap = int(parts[1])
```

- [ ] **Step 2: Levels in `_init`, `_setup_for` and `_play`**

Replace `_init` with:

```gdscript
func _init() -> void:
	var options := _parse_args()
	if not LOADOUT_MODES.has(options.loadouts):
		push_error("Unknown --loadouts=%s (use default or random)" % options.loadouts)
		quit(1)
		return
	var config: StatConfig = load(BeastActor.STAT_CONFIG_PATH)
	var level: int = options.level if options.level > 0 else config.default_level
	var gap: int = options.level_gap
	if level < 1 or gap < 0 or level + gap > MAX_LEVEL:
		push_error("Levels out of range: --level=%d --level-gap=%d (1–%d)" % [level, gap, MAX_LEVEL])
		quit(1)
		return
	var levels: Array[int] = [level + gap, level]
	_rng.randomize()
	var roster := _load_roster()
	var ids: Array = roster.keys()
	ids.sort()
	var trainer: TrainerProfile = load("res://data/trainers/%s.tres" % options.trainer)
	var matchups := BalanceStats.matchups(ids, options.team_size)
	print(
		(
			"Balance run: %d beasts, %d match-ups x %d run(s), trainer %s, %s loadouts, levels %s"
			% [ids.size(), matchups.size(), options.runs, options.trainer, options.loadouts, levels]
		)
	)
	var random: bool = options.loadouts == "random"
	var leader: int = 0 if gap > 0 else -1
	for run in options.runs:
		for matchup: Array in matchups:
			var setup := _setup_for(matchup, roster, trainer, random, levels)
			await _play(matchup, setup, options.timeout, leader)
	print(_stats.report())
	quit(1 if _stats.get_battle_count() == 0 else 0)
```

If the `print` line exceeds 100 characters after formatting, split the format arguments over two
lines.

Change `_setup_for` to take the levels and set them on every member:

```gdscript
## One team per line-up. Each beast gets its default loadout, or a random one when
## [param random] is set, and the level of its team from [param levels].
func _setup_for(
	lineups: Array, roster: Dictionary, trainer: TrainerProfile, random: bool, levels: Array[int]
) -> BattleSetup:
	var setup := BattleSetup.new()
	for team_index in lineups.size():
		var team := TeamSetup.new()
		for id: StringName in lineups[team_index]:
			var species: BeastSpeciesData = roster[id]
			var loadout: Array = RandomLoadout.draw(species, _rng) if random else []
			var member := TeamMember.of(species, loadout)
			member.level = levels[team_index]
			team.members.append(member)
		team.trainer = trainer
		setup.teams.append(team)
	return setup
```

Change `_play`'s signature and record the lead after `record_loadouts`:

```gdscript
## [param leader]: the team with the higher level, or -1 when both teams have the same level.
func _play(lineups: Array, setup: BattleSetup, timeout: float, leader: int) -> void:
```

```gdscript
	if leader >= 0:
		_stats.record_level_lead(leader, winner)
```

- [ ] **Step 3: `scripts/balance.ps1`**

Replace the usage line and the `param` block, and pass the two new arguments:

```powershell
# Usage: ./scripts/balance.ps1 [-Trainer normal] [-Runs 1] [-TeamSize 2] [-Loadouts default|random]
#                              [-Level 0] [-LevelGap 0]
# -Level 0 = StatConfig.default_level; -LevelGap n puts team 0 n levels above -Level.
param(
    [string]$Trainer = "normal",
    [int]$Runs = 1,
    [int]$TeamSize = 2,
    [ValidateSet("default", "random")][string]$Loadouts = "default",
    [int]$Level = 0,
    [int]$LevelGap = 0
)
```

```powershell
    & $godot --headless --fixed-fps 60 --path . -s res://tools/balance_sim.gd -- `
        "--trainer=$Trainer" "--runs=$Runs" "--team-size=$TeamSize" "--loadouts=$Loadouts" `
        "--level=$Level" "--level-gap=$LevelGap"
```

- [ ] **Step 4: Check with short runs**

Run (1v1 has 30 match-ups, so it is quick):
- `./scripts/balance.ps1 -TeamSize 1 -LevelGap 12`
  Expected: header ends with `levels [140, 128]`, the report has a `Level lead: ...` line, exit 0.
- `./scripts/balance.ps1 -TeamSize 1 -Level 32`
  Expected: header ends with `levels [32, 32]`, no `Level lead` line, exit 0.
- `./scripts/balance.ps1 -TeamSize 1 -Level 250 -LevelGap 12`
  Expected: `Levels out of range` error, exit 1.

Also note how long a 1v1 run took; it helps to estimate the 2v2 runs in Task 5.

- [ ] **Step 5: Lint, full tests and commit**

Run: `./scripts/lint.ps1` (clean) and `./scripts/test.ps1` (all pass).

```bash
git add tools/balance_sim.gd scripts/balance.ps1
git commit -m "feat: balance runs at a chosen level and with a level gap"
```

---

### Task 3: `TypeTally`

**Files:**
- Create: `core/types/type_tally.gd`
- Test: `tests/unit/types/test_type_tally.gd`

Spread as in spec §6.4: per damage type (vulnerable − resist − 2 · immune) over all creature types,
per creature type (resist + 2 · immune − vulnerable) over all damage types. Relations come from
`CreatureTypeData.get_relation`, so the precedence rule (immune, then vulnerable, then resist) holds.

- [ ] **Step 1: Write the failing tests**

Create `tests/unit/types/test_type_tally.gd`:

```gdscript
extends GutTest
## Tests for TypeTally: the spread of the type matrix (Combat model v2 spec §6.4).

const D = DamageType.Type


func _type(
	id: StringName, resist: Array = [], vulnerable: Array = [], immune: Array = []
) -> CreatureTypeData:
	var creature_type := CreatureTypeData.new()
	creature_type.id = id
	creature_type.resistances.assign(resist)
	creature_type.vulnerabilities.assign(vulnerable)
	creature_type.immunities.assign(immune)
	return creature_type


func _ability(id: StringName, damage_types: Array) -> AbilityData:
	var ability := AbilityData.new()
	ability.id = id
	ability.damage_types.assign(damage_types)
	return ability


func test_damage_type_score_counts_vulnerable_minus_resist_minus_twice_immune() -> void:
	var types := [
		_type(&"a", [D.FIRE]),
		_type(&"b", [], [D.FIRE]),
		_type(&"c", [], [D.FIRE]),
		_type(&"d", [], [], [D.FIRE]),
	]
	assert_eq(TypeTally.damage_type_score(D.FIRE, types), 2 - 1 - 2)
	assert_eq(TypeTally.damage_type_score(D.COLD, types), 0)


func test_creature_type_score_counts_resist_plus_twice_immune_minus_vulnerable() -> void:
	var sturdy := _type(&"sturdy", [D.FIRE, D.COLD], [D.SONIC], [D.POISON])
	assert_eq(TypeTally.creature_type_score(sturdy), 2 + 2 - 1)


func test_immunity_wins_over_a_listed_resistance() -> void:
	var odd := _type(&"odd", [D.POISON], [], [D.POISON])
	assert_eq(TypeTally.creature_type_score(odd), 2, "counted once, as immune")


func test_ability_counts_per_damage_type() -> void:
	var counts := TypeTally.ability_counts(
		[
			_ability(&"slam", [D.BLUDGEONING, D.WATER]),
			_ability(&"jet", [D.WATER]),
			_ability(&"jet", [D.WATER]),
			_ability(&"taunt", []),
		]
	)
	assert_eq(counts, {D.BLUDGEONING: 1, D.WATER: 2}, "same id counts once, no type no count")


func test_report_lists_every_damage_type_and_creature_type() -> void:
	var report := TypeTally.report(
		[_type(&"rock", [D.SLASHING], [D.WATER])], [_ability(&"jet", [D.WATER])]
	)
	for damage_type in DamageType.all():
		assert_string_contains(report, DamageType.display_name(damage_type))
	assert_string_contains(report, "rock")
	assert_string_contains(report, "Abilities")
```

- [ ] **Step 2: Run the tests and watch them fail**

Run: `./scripts/test.ps1 -gselect=test_type_tally`
Expected: FAIL, `TypeTally` is not declared.

- [ ] **Step 3: Implement**

Create `core/types/type_tally.gd`:

```gdscript
class_name TypeTally
extends RefCounted
## Spread of the type matrix (Combat model v2 spec §6.4) and how many abilities deal each damage
## type. tools/type_tally.gd prints it for the data files (./scripts/type_tally.ps1).


## vulnerable − resist − 2 · immune over [param creature_types]: how good [param damage_type] is
## as an attack. Arrays hold CreatureTypeData.
static func damage_type_score(damage_type: int, creature_types: Array) -> int:
	var score := 0
	for creature_type: CreatureTypeData in creature_types:
		match creature_type.get_relation(damage_type):
			CreatureTypeData.Relation.VULNERABLE:
				score += 1
			CreatureTypeData.Relation.RESIST:
				score -= 1
			CreatureTypeData.Relation.IMMUNE:
				score -= 2
	return score


## resist + 2 · immune − vulnerable over every damage type: how sturdy [param creature_type] is.
static func creature_type_score(creature_type: CreatureTypeData) -> int:
	var score := 0
	for damage_type in DamageType.all():
		score -= damage_type_score(damage_type, [creature_type])
	return score


## Damage type -> number of [param abilities] (AbilityData) that deal it. An ability with two damage
## types counts for both; abilities with the same id count once.
static func ability_counts(abilities: Array) -> Dictionary:
	var counts := {}
	var seen := {}
	for ability: AbilityData in abilities:
		if seen.has(ability.id):
			continue
		seen[ability.id] = true
		for damage_type in ability.damage_types:
			counts[damage_type] = counts.get(damage_type, 0) + 1
	return counts


## Two text tables, best score first: damage types (score, abilities) and creature types (score).
static func report(creature_types: Array, abilities: Array) -> String:
	var lines: Array[String] = ["%-14s %6s %10s" % ["Damage type", "Score", "Abilities"]]
	var counts := ability_counts(abilities)
	var damage_types := DamageType.all()
	damage_types.sort_custom(
		func(a: int, b: int) -> bool:
			return damage_type_score(a, creature_types) > damage_type_score(b, creature_types)
	)
	for damage_type in damage_types:
		var row := [
			DamageType.display_name(damage_type),
			damage_type_score(damage_type, creature_types),
			counts.get(damage_type, 0),
		]
		lines.append("%-14s %+6d %10d" % row)
	lines.append("")
	lines.append("%-14s %6s" % ["Creature type", "Score"])
	var sorted := creature_types.duplicate()
	sorted.sort_custom(
		func(a: CreatureTypeData, b: CreatureTypeData) -> bool:
			return creature_type_score(a) > creature_type_score(b)
	)
	for creature_type: CreatureTypeData in sorted:
		lines.append("%-14s %+6d" % [creature_type.id, creature_type_score(creature_type)])
	return "\n".join(lines)
```

Note: `sort_custom` is not stable. The order of equal scores does not matter for the report.
`%+6d` prints the sign of positive numbers too (GDScript format flag `+`).

- [ ] **Step 4: Run the tests and watch them pass**

Run: `./scripts/test.ps1 -gselect=test_type_tally`
Expected: PASS (5 tests).

- [ ] **Step 5: Lint and commit**

Run: `./scripts/lint.ps1` (clean).

```bash
git add core/types/type_tally.gd core/types/type_tally.gd.uid tests/unit/types/test_type_tally.gd tests/unit/types/test_type_tally.gd.uid
git commit -m "feat: type tally of the damage and creature type spread"
```

---

### Task 4: Type tally script

**Files:**
- Create: `tools/type_tally.gd`
- Create: `scripts/type_tally.ps1`

- [ ] **Step 1: The tool**

Create `tools/type_tally.gd`:

```gdscript
extends SceneTree
## Prints the type tally (Combat model v2 spec §6.4): the spread per damage type and creature type
## from data/creature_types, and how many of the roster's abilities (basic attacks and pools) deal
## each damage type. Run via ./scripts/type_tally.ps1.

const CREATURE_TYPE_DIR := "res://data/creature_types"


func _init() -> void:
	var creature_types: Array[CreatureTypeData] = []
	for file in DirAccess.get_files_at(CREATURE_TYPE_DIR):
		var path := CREATURE_TYPE_DIR.path_join(file.trim_suffix(".remap"))
		if path.ends_with(".tres"):
			creature_types.append(load(path) as CreatureTypeData)
	var abilities: Array[AbilityData] = []
	for species in Roster.load_species():
		abilities.append(species.basic_attack)
		abilities.append_array(species.ability_pool)
	print(TypeTally.report(creature_types, abilities))
	quit()
```

- [ ] **Step 2: The script**

Create `scripts/type_tally.ps1`:

```powershell
# Prints the type tally (tools/type_tally.gd): spread per damage type and creature type
# (Combat model v2 spec §6.4) and how many roster abilities deal each damage type.
# Usage: ./scripts/type_tally.ps1
. (Join-Path $PSScriptRoot "tools.ps1")

$godot = Get-GodotBin
Push-Location $ProjectRoot
try {
    & $godot --headless --path . --import 2>&1 | Out-Null
    & $godot --headless --path . -s res://tools/type_tally.gd
    exit $LASTEXITCODE
} finally {
    Pop-Location
}
```

- [ ] **Step 3: Run it and compare with the spec**

Run: `./scripts/type_tally.ps1`
Expected per spec §6.4: damage types from −2 to +2, Sonic +2, Water and Radiant +1, Poison −2;
creature types from −1 to +1. A difference is not a failure of this task, but write it down for the
log in Task 5.

- [ ] **Step 4: Lint and commit**

Run: `./scripts/lint.ps1` (clean).

```bash
git add tools/type_tally.gd tools/type_tally.gd.uid scripts/type_tally.ps1
git commit -m "feat: type tally script"
```

---

### Task 5: Baseline

No code changes. All runs use the `normal` trainer and 2v2 (90 match-ups per run).

- [ ] **Step 1: Run the baseline**

Run each one in the background, output to a scratchpad file:
1. `./scripts/balance.ps1 -Runs 2` (level 128, default loadouts)
2. `./scripts/balance.ps1 -Loadouts random -Runs 3`
3. `./scripts/balance.ps1 -Runs 2 -LevelGap 12` (128 vs 140)
4. `./scripts/balance.ps1 -Level 32`
5. `./scripts/balance.ps1 -Level 256`

Godot runs are CPU-bound: run them one after another, not in parallel.

- [ ] **Step 2: Log the baseline**

In `docs/balance.md`:
- In the how-to at the top, add the new options: `-Level n` (default `StatConfig.default_level`,
  128) and `-LevelGap n` (team 0 is n levels higher, every pairing from both sides, the report line
  `Level lead` gives the win rate of the team that is ahead), and `./scripts/type_tally.ps1`.
- Add a section `## 2026-12-20 — Combat model v2 (feature/stat-balancing)` with:
  - the targets table from this plan
  - the type tally output and the differences from spec §6.4
  - a `### Baseline` subsection: beast tables of runs 1 and 2, ability outliers of run 2 (outside
    40–60 %), battle durations and timeouts of all five runs, and the level-lead line of run 3
  - a short diagnosis: which beasts and abilities are out of band, and which lever is likely
    (base values per species, `damage_scale` for battle length, Speed parameters in `StatConfig`,
    power / cooldown of the six new abilities)

- [ ] **Step 3: Commit**

```bash
git add docs/balance.md
git commit -m "docs: balance baseline for combat model v2"
```

- [ ] **Step 4: Report to the user**

Summarize the baseline in a few lines (German, as per the global rules), with the planned first
tuning change. Continue with Task 6 unless the user objects.

---

### Task 6: Tuning rounds (at most 5)

Data only. Each round is one commit. Allowed levers, in this order of preference:
1. Battle length: `StatConfig.damage_scale` in `data/stat_config.tres` (set it explicitly in the
   file, e.g. `damage_scale = 0.62`). Lower = longer battles.
2. A beast that is out of band: move points between its base values. The total stays 900, and every
   value stays in 1–255.
3. Speed effects for all beasts: `move_exponent`, `cooldown_exponent`, `cooldown_min/max` in
   `data/stat_config.tres`.
4. An ability that is out of band in random runs: `power` or `cooldown` in its
   `data/abilities/*.tres`. The six new abilities (spec §5.3) are explicitly meant to be tuned here.

Rules:
- Change at most two or three things per round, so the effect can still be read.
- Act only on outliers that appear in at least two runs (noise is ±4 points per beast at `-Runs 2`
  and ±10 points per ability at `-Runs 3`).
- Never touch `TypeConfig` multipliers or the creature type lists: the spec fixes them, and type
  values stay playtest-driven (ROADMAP open question).

For each round:

- [ ] **Step 1: Change the data**

Edit the `.tres` files. When base values change, update the same row in `BASE_VALUES` at the top of
`tests/unit/data/test_game_data.gd`, so the test pins the tuned values, and fix its doc comment
to say "tuned base values (docs/balance.md)".

- [ ] **Step 2: Run the tests**

Run: `./scripts/test.ps1` (all pass; the 900 total is checked there).

- [ ] **Step 3: Measure**

In the background, one after another:
- `./scripts/balance.ps1 -Runs 2`
- `./scripts/balance.ps1 -Loadouts random -Runs 3`

When `damage_scale` or Speed parameters changed, also run `-Level 32` and `-Level 256` once.

- [ ] **Step 4: Log and commit**

Add `### Round N` to the section in `docs/balance.md`: what changed and why, the beast table of both
runs, ability outliers, durations, timeouts, and whether each target is met.

```bash
git add data docs/balance.md tests/unit/data/test_game_data.gd
git commit -m "balance: round N, <short description>"
```

Use the type `chore:` if `balance:` is rejected by any hook (conventional commits).

Stop after the round in which all targets are met, or after round 5. If a target is still missed
after round 5, stop and report to the user with the options, as the global rules require.

---

### Task 7: Final check

- [ ] **Step 1: Run the confirming check**

In the background, one after another:
1. `./scripts/balance.ps1 -Runs 3`
2. `./scripts/balance.ps1 -Loadouts random -Runs 5`
3. `./scripts/balance.ps1 -Runs 2 -LevelGap 12`
4. `./scripts/balance.ps1 -Level 32`
5. `./scripts/balance.ps1 -Level 256`

- [ ] **Step 2: Log and commit**

Add `### Final check` with all five results, a table of the targets with met / missed, and
`### Open points for the playtest` (for example: how the level lead feels, abilities near the
40 % edge, Speed and Reflex effects that only a player notices).

```bash
git add docs/balance.md
git commit -m "docs: final balance check for combat model v2"
```

---

### Task 8: Docs

**Files:**
- Modify: `docs/superpowers/specs/2026-12-19-combat-model-v2-design.md`
- Modify: `CLAUDE.md`
- Modify: `ROADMAP.md`

- [ ] **Step 1: Spec**

- §7.2: replace the base-value table with the tuned values, and change the sentence before it to say
  that the values were tuned in the stat balancing pass (`docs/balance.md`), still 900 per species.
- §4.2: if `damage_scale` changed, state the tuned value.
- §3.4: if Speed parameters changed, state the tuned values.
- §5.3: if a new ability's numbers changed, nothing to do (the spec points to the data files).

- [ ] **Step 2: `CLAUDE.md` command table**

Change the balance row and add the tally row:

```markdown
| AI-vs-AI balance run (whole roster) | `./scripts/balance.ps1 [-Runs 3] [-Loadouts default\|random] [-Level 128] [-LevelGap 12]` |
| Type matrix tally (spread per type) | `./scripts/type_tally.ps1` |
```

- [ ] **Step 3: `ROADMAP.md`**

Tick `Stat balancing` under 3.1. Tick it in a separate commit only after the user has tested and
approved (as in item 5: `docs: tick stat balancing`).

- [ ] **Step 4: Lint, full tests and commit**

Run: `./scripts/lint.ps1` (clean) and `./scripts/test.ps1` (all pass).

```bash
git add docs/superpowers/specs/2026-12-19-combat-model-v2-design.md CLAUDE.md
git commit -m "docs: tuned stat values in the spec, balance commands in CLAUDE.md"
```

- [ ] **Step 5: Hand over**

Stop. Summarize for the user what changed and the final numbers, and ask them to playtest
(including a level gap in team select) before the merge into `development`.
