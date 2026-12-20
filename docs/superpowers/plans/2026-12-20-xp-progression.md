# XP & Progression Implementation Plan (Cycle 3.2, item 3)

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Beasts have XP on a curve over levels 1–256, a battle yields XP per defeated enemy, and
awarding XP raises the level (with its training points) and reports what happened.

**Architecture:** A new pure-logic package `core/progression/`. `XpConfig` (Resource,
`data/xp_config.tres`) holds the tunable values. `XpRules` has the pure formulas: the XP curve, the
level for an XP total and the XP of a battle. `Progression.award` applies XP to a `BeastInstance`,
calls its `level_up` once per level reached and returns a `LevelUpResult` for the result panel
(item 6). `BeastInstance.create` gets the `XpConfig` and starts a beast with the XP of its level.

**Tech Stack:** Godot 4.8 / GDScript, GUT 9.7.1, gdtoolkit.

**Spec:** `docs/superpowers/specs/2026-12-20-individual-beasts-design.md` §5, §6.1, §9 item 3, §10 (XP).

---

## Conventions for every task

- Branch: `feature/xp-progression`, created from `development` in Task 0.
- Tests from the project root in PowerShell (the Bash tool cannot run `.ps1` files):
  - one script: `./scripts/test.ps1 -gselect=<script name>`
  - all: `./scripts/test.ps1` (runs `--import` first and creates `.gd.uid` files next to new
    scripts; commit them). The full suite takes more than 2 minutes: use a long timeout.
- Lint: `./scripts/lint.ps1` (`-Fix` auto-formats). Limits: line length 100, at most 20 public methods
  per file (test functions and `before_each` count), at most 6 returns per function, member order
  (signals, enums, consts, static vars, exports, public vars, private vars, onready vars, functions).
- TDD: run every new test and watch it fail before you write the production code. Report the failure
  you saw.
- LF line endings, tabs, valid UTF-8 (doc comments contain `§` and `·`; write files as UTF-8
  explicitly when using scripts). Commit messages end with
  `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`. No push, no merge.
- Do not call `push_error` in code paths that tests exercise on purpose: GUT reports it as an error.

## Design decisions (made while planning)

- **New start values (calibration fix).** The spec's start values (`curve_scale = 10`,
  `curve_exponent = 2.55`, `xp_per_level = 72`) were derived from a continuous approximation. A
  simulation of whole battles shows they give about 417 battles from level 1 to 256 (on target) but
  only **2.4** level-ups per win at level 5 (target 3–4). Both targets need a steeper curve:

  | Values | Battles 1→256 | Level-ups per win at 5 / 50 / 150 / 250 |
  |---|---|---|
  | spec: scale 10, exponent 2.55, 72 per level | 417 | 2.44 / 0.97 / 0.54 / 0.41 |
  | **new: scale 3, exponent 2.7, 50 per level** | **399** | **3.51 / 1.17 / 0.55 / 0.39** |

  (Won 2v2 at equal level; fractional level-ups count the progress into the next level.) The new
  values are used here, and Task 6 updates spec §5. A level 5 beast that beats two level 50 enemies
  now reaches level 23 (spec said "about 20").
- **Reference values** of the new curve (`total_xp(L) = floor(3 · L^2.7) − 3`, checked with Python,
  whose `**` uses the same C `pow` as Godot): level 1 → 0, 2 → 16, 5 → 228, 8 → 820, 9 → 1128,
  10 → 1500, 50 → 115965, 255 → 9435819, 256 → 9536061. Avoid level 128 in tests: its raw value
  1467534.0032 lies very close to an integer.
- **XP are integers**, the battle total is rounded once (`roundi`) after the win bonus.
- **`Progression.award` never lowers a level or XP.** Negative XP count as 0. XP stop at
  `total_xp(256)`. A beast whose XP are below its level's threshold (old data) keeps its level until
  its XP pass the next threshold. `xp_gained` is what was really credited.
- **`LevelUpResult.training`** counts the points per `Stat.Type` (nine values); `banked` counts the
  banked ones. Levels above 200 give neither.
- **`XpRules.level_for_xp`** walks up from level 1 (at most 255 `pow` calls); simple and fast enough
  for a handful of beasts after a battle.
- **`BeastInstance.create(species, level, rng, stat_config, xp_config)`**: the new parameter is
  required (spec §6.1), and `xp = total_xp(level)`. Only tests call `create` so far.
- **Validation:** `DataValidator.validate_xp_config` checks positive values, `ratio_min ≤ ratio_max`,
  `win_bonus ≥ 1`, `starter_level` 1–256, and that the curve is strictly increasing over levels
  1–256 (so every level needs more XP than the one before).

## File map

| File | Change |
|---|---|
| `core/progression/xp_config.gd` | **new**: `XpConfig` resource |
| `data/xp_config.tres` | **new**: live config (script defaults) |
| `core/combat/data_validator.gd` | `validate_xp_config` |
| `core/progression/xp_rules.gd` | **new**: `XpRules` (curve, level for XP, battle XP) |
| `core/progression/level_up_result.gd` | **new**: `LevelUpResult` |
| `core/progression/progression.gd` | **new**: `Progression.award` |
| `core/collection/beast_instance.gd` | `create` takes `xp_config`, sets `xp` |
| `tests/unit/progression/*` | **new** tests |
| `tests/unit/data/test_game_data.gd` | the live XP config is valid |
| `tests/unit/collection/test_beast_instance.gd` | `create` calls pass an `XpConfig` |
| `docs/superpowers/specs/2026-12-20-individual-beasts-design.md` | §5 values, §6.1 note |
| `ROADMAP.md` | tick item 3 of Cycle 3.2 |

---

### Task 0: Branch and baseline

**Files:** none

- [ ] **Step 1: Create the branch**

```bash
git checkout development
git checkout -b feature/xp-progression
```

- [ ] **Step 2: Record the baseline**

Run: `./scripts/test.ps1` → all pass (852). Run: `./scripts/lint.ps1` → no problems.

---

### Task 1: `XpConfig`, its validation and the live file

**Files:**
- Create: `core/progression/xp_config.gd`, `data/xp_config.tres`
- Modify: `core/combat/data_validator.gd` (new `validate_xp_config`, placed after `validate_stat_config`)
- Test: `tests/unit/progression/test_validate_xp_config.gd` (new), `tests/unit/data/test_game_data.gd`

`validate_xp_config` uses `XpRules.total_xp` for the curve check, so this task also creates a minimal
`XpRules` with only `total_xp` (Task 2 adds the rest and its tests).

- [ ] **Step 1: Write the failing tests**

`tests/unit/progression/test_validate_xp_config.gd`:

```gdscript
extends GutTest
## Tests for XpConfig and DataValidator.validate_xp_config (Individual beasts spec §5).


func _errors(property: String, value: Variant) -> Array[String]:
	var config := XpConfig.new()
	config.set(property, value)
	return DataValidator.validate_xp_config(config)


func test_defaults_are_valid() -> void:
	assert_eq(DataValidator.validate_xp_config(XpConfig.new()), [] as Array[String])


func test_default_values() -> void:
	var config := XpConfig.new()
	assert_almost_eq(config.curve_scale, 3.0, 0.0001)
	assert_almost_eq(config.curve_exponent, 2.7, 0.0001)
	assert_almost_eq(config.xp_per_level, 50.0, 0.0001)
	assert_almost_eq(config.ratio_exponent, 1.0, 0.0001)
	assert_almost_eq(config.ratio_min, 0.25, 0.0001)
	assert_almost_eq(config.ratio_max, 2.0, 0.0001)
	assert_almost_eq(config.win_bonus, 1.5, 0.0001)
	assert_eq(config.starter_level, 5)


func test_curve_scale_must_be_positive() -> void:
	assert_gt(_errors("curve_scale", 0.0).size(), 0)


func test_curve_must_rise_with_every_level() -> void:
	assert_gt(_errors("curve_exponent", 0.0).size(), 0, "a flat curve")
	assert_gt(_errors("curve_exponent", 0.1).size(), 0, "floored steps of 0 XP")


func test_xp_per_level_must_be_positive() -> void:
	assert_eq(_errors("xp_per_level", 0.0).size(), 1)


func test_ratio_exponent_must_not_be_negative() -> void:
	assert_eq(_errors("ratio_exponent", -0.5).size(), 1)


func test_ratio_bounds_must_be_ordered_and_positive() -> void:
	assert_eq(_errors("ratio_min", 0.0).size(), 1)
	assert_eq(_errors("ratio_min", 3.0).size(), 1)


func test_win_bonus_must_be_at_least_1() -> void:
	assert_eq(_errors("win_bonus", 0.9).size(), 1)


func test_starter_level_must_be_a_valid_level() -> void:
	assert_eq(_errors("starter_level", 0).size(), 1)
	assert_eq(_errors("starter_level", 257).size(), 1)
```

Append to `tests/unit/data/test_game_data.gd` (after `test_stat_config_is_valid`):

```gdscript
func test_xp_config_is_valid() -> void:
	var config: XpConfig = load("res://data/xp_config.tres")
	assert_not_null(config)
	assert_eq(DataValidator.validate_xp_config(config), [] as Array[String])
```

- [ ] **Step 2: Run them to verify they fail**

Run: `./scripts/test.ps1 -gselect=test_validate_xp_config`
Expected: FAIL (parse error: `XpConfig` is not declared).

- [ ] **Step 3: Create `XpConfig`**

`core/progression/xp_config.gd`:

```gdscript
class_name XpConfig
extends Resource
## Tunable XP values (Individual beasts spec §5). Live values: data/xp_config.tres.

@export_group("Curve")
## total_xp(level) = floor(curve_scale · level ^ curve_exponent) − floor(curve_scale) (spec §5.1).
@export var curve_scale: float = 3.0
@export var curve_exponent: float = 2.7

@export_group("Battle")
## XP per level of a defeated enemy at equal level (spec §5.2).
@export var xp_per_level: float = 50.0
## The ratio enemy level / own level is raised to this power, then clamped to
## ratio_min..ratio_max: stronger enemies give more XP, much weaker ones little.
@export var ratio_exponent: float = 1.0
@export var ratio_min: float = 0.25
@export var ratio_max: float = 2.0
## Multiplies the XP of a won battle.
@export var win_bonus: float = 1.5

@export_group("Collection")
## Level of the beasts of a new game (spec §6.6).
@export_range(1, 256) var starter_level: int = 5
```

- [ ] **Step 4: Create a minimal `XpRules`**

`core/progression/xp_rules.gd`:

```gdscript
class_name XpRules
extends RefCounted
## XP rules (Individual beasts spec §5): the XP curve, the level of an XP total and the XP of a
## battle. Pure functions; the values come from an XpConfig.


## Total XP a beast needs for [param level]: floor(curve_scale · level ^ curve_exponent) −
## floor(curve_scale), so 0 at level 1 (spec §5.1).
static func total_xp(level: int, config: XpConfig) -> int:
	var raw := config.curve_scale * pow(float(level), config.curve_exponent)
	return floori(raw) - floori(config.curve_scale)
```

- [ ] **Step 5: Add `validate_xp_config`**

In `core/combat/data_validator.gd`, insert after the end of `validate_stat_config`:

```gdscript


static func validate_xp_config(config: XpConfig) -> Array[String]:
	var errors: Array[String] = []
	if config.curve_scale <= 0.0:
		errors.append("XpConfig: curve_scale must be > 0")
	elif not _xp_curve_rises(config):
		errors.append("XpConfig: every level must need more XP than the one before")
	if config.xp_per_level <= 0.0:
		errors.append("XpConfig: xp_per_level must be > 0")
	if config.ratio_exponent < 0.0:
		errors.append("XpConfig: ratio_exponent must not be negative")
	if config.ratio_min <= 0.0 or config.ratio_min > config.ratio_max:
		errors.append("XpConfig: need 0 < ratio_min <= ratio_max")
	if config.win_bonus < 1.0:
		errors.append("XpConfig: win_bonus must be >= 1")
	var level := config.starter_level
	if level < StatFormula.MIN_LEVEL or level > StatFormula.MAX_LEVEL:
		errors.append(
			(
				"XpConfig: starter_level must be %d-%d"
				% [StatFormula.MIN_LEVEL, StatFormula.MAX_LEVEL]
			)
		)
	return errors
```

and, next to the other private helpers at the end of the file:

```gdscript


## Whether every level needs more XP than the level before it.
static func _xp_curve_rises(config: XpConfig) -> bool:
	for level in range(StatFormula.MIN_LEVEL + 1, StatFormula.MAX_LEVEL + 1):
		if XpRules.total_xp(level, config) <= XpRules.total_xp(level - 1, config):
			return false
	return true
```

- [ ] **Step 6: Create the live file**

`data/xp_config.tres` (script defaults only, like `data/stat_config.tres`):

```
[gd_resource type="Resource" script_class="XpConfig" format=3]

[ext_resource type="Script" path="res://core/progression/xp_config.gd" id="1_xpcfg"]

[resource]
script = ExtResource("1_xpcfg")
```

- [ ] **Step 7: Run them to verify they pass**

Run: `./scripts/test.ps1 -gselect=test_validate_xp_config` → PASS (9 tests).
Run: `./scripts/test.ps1 -gselect=test_game_data` → PASS (20 tests).

- [ ] **Step 8: Lint and commit**

Run: `./scripts/lint.ps1` (`-Fix` if only formatting) → no problems.

```bash
git add core/progression/xp_config.gd core/progression/xp_config.gd.uid core/progression/xp_rules.gd core/progression/xp_rules.gd.uid data/xp_config.tres core/combat/data_validator.gd tests/unit/progression/test_validate_xp_config.gd tests/unit/progression/test_validate_xp_config.gd.uid tests/unit/data/test_game_data.gd
git commit -m "feat: add XpConfig with validation and the live XP config

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 2: `XpRules` — curve, level for XP, battle XP

**Files:**
- Modify: `core/progression/xp_rules.gd`
- Test: `tests/unit/progression/test_xp_rules.gd` (new)

- [ ] **Step 1: Write the failing tests**

`tests/unit/progression/test_xp_rules.gd`:

```gdscript
extends GutTest
## Tests for XpRules (Individual beasts spec §5.1, §5.2). Curve values: floor(3 · L^2.7) − 3.


func _levels(values: Array) -> Array[int]:
	var levels: Array[int] = []
	levels.assign(values)
	return levels


func test_total_xp_follows_the_curve() -> void:
	var config := XpConfig.new()
	assert_eq(XpRules.total_xp(1, config), 0)
	assert_eq(XpRules.total_xp(2, config), 16)
	assert_eq(XpRules.total_xp(5, config), 228)
	assert_eq(XpRules.total_xp(10, config), 1500)
	assert_eq(XpRules.total_xp(50, config), 115965)
	assert_eq(XpRules.total_xp(256, config), 9536061)


func test_total_xp_rises_with_every_level() -> void:
	var config := XpConfig.new()
	var flat := 0
	for level in range(2, 257):
		if XpRules.total_xp(level, config) <= XpRules.total_xp(level - 1, config):
			flat += 1
	assert_eq(flat, 0)


func test_level_for_xp_is_the_highest_level_reached() -> void:
	var config := XpConfig.new()
	assert_eq(XpRules.level_for_xp(0, config), 1)
	assert_eq(XpRules.level_for_xp(15, config), 1)
	assert_eq(XpRules.level_for_xp(16, config), 2)
	assert_eq(XpRules.level_for_xp(227, config), 4)
	assert_eq(XpRules.level_for_xp(228, config), 5)
	assert_eq(XpRules.level_for_xp(978, config), 8)


func test_level_for_xp_stays_within_1_to_256() -> void:
	var config := XpConfig.new()
	assert_eq(XpRules.level_for_xp(-5, config), 1)
	assert_eq(XpRules.level_for_xp(9536061, config), 256)
	assert_eq(XpRules.level_for_xp(99999999, config), 256)


func test_battle_xp_for_an_equal_enemy() -> void:
	var config := XpConfig.new()
	assert_eq(XpRules.battle_xp(50, _levels([50]), false, config), 2500)


func test_battle_xp_win_bonus_applies_to_the_total() -> void:
	var config := XpConfig.new()
	assert_eq(XpRules.battle_xp(50, _levels([50, 50]), true, config), 7500)
	assert_eq(XpRules.battle_xp(5, _levels([5, 5]), true, config), 750)


func test_battle_xp_grows_with_the_level_ratio() -> void:
	var config := XpConfig.new()
	assert_eq(XpRules.battle_xp(40, _levels([50]), false, config), 3125, "ratio 1.25")


func test_battle_xp_ratio_is_clamped() -> void:
	var config := XpConfig.new()
	assert_eq(XpRules.battle_xp(10, _levels([50]), false, config), 5000, "ratio 5 -> 2")
	assert_eq(XpRules.battle_xp(100, _levels([10]), false, config), 125, "ratio 0.1 -> 0.25")


func test_battle_xp_without_defeated_enemies_is_zero() -> void:
	var config := XpConfig.new()
	assert_eq(XpRules.battle_xp(30, _levels([]), true, config), 0)
	assert_eq(XpRules.battle_xp(30, _levels([]), false, config), 0)
```

- [ ] **Step 2: Run them to verify they fail**

Run: `./scripts/test.ps1 -gselect=test_xp_rules`
Expected: FAIL (`level_for_xp` / `battle_xp` not found).

- [ ] **Step 3: Implement the rest of `XpRules`**

Append to `core/progression/xp_rules.gd`:

```gdscript


## The highest level (1–256) whose total XP is at most [param xp].
static func level_for_xp(xp: int, config: XpConfig) -> int:
	var level := StatFormula.MIN_LEVEL
	while level < StatFormula.MAX_LEVEL and total_xp(level + 1, config) <= xp:
		level += 1
	return level


## XP one own beast at [param own_level] gets from a battle (spec §5.2): per defeated enemy
## xp_per_level · enemy level · clamp((enemy level / own level) ^ ratio_exponent, ratio_min,
## ratio_max); a win multiplies the sum by win_bonus. Rounded once at the end.
static func battle_xp(
	own_level: int, defeated_levels: Array[int], won: bool, config: XpConfig
) -> int:
	var total := 0.0
	for enemy_level in defeated_levels:
		var ratio := float(enemy_level) / float(own_level)
		var factor := clampf(pow(ratio, config.ratio_exponent), config.ratio_min, config.ratio_max)
		total += config.xp_per_level * enemy_level * factor
	if won:
		total *= config.win_bonus
	return roundi(total)
```

- [ ] **Step 4: Run them to verify they pass**

Run: `./scripts/test.ps1 -gselect=test_xp_rules` → PASS (9 tests).

- [ ] **Step 5: Lint and commit**

Run: `./scripts/lint.ps1` → no problems.

```bash
git add core/progression/xp_rules.gd tests/unit/progression/test_xp_rules.gd tests/unit/progression/test_xp_rules.gd.uid
git commit -m "feat: add XP curve, level for XP and battle XP

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 3: `BeastInstance.create` starts with the XP of its level

**Files:**
- Modify: `core/collection/beast_instance.gd` (`create`, doc comment of `xp`)
- Test: `tests/unit/collection/test_beast_instance.gd`

- [ ] **Step 1: Change the tests**

In `tests/unit/collection/test_beast_instance.gd`, every `BeastInstance.create(...)` call gets
`XpConfig.new()` as fifth argument, e.g.
`BeastInstance.create(species, 64, _rng(1), config, XpConfig.new())`. There are calls in
`test_create_builds_a_beast_at_the_level`, `test_create_uses_the_automatic_training`,
`test_create_spells_out_the_default_loadout_as_a_copy`,
`test_create_leaves_the_loadout_empty_without_a_pool`, `test_create_is_reproducible_with_the_same_seed`
(two) and `test_training_invariant_holds_over_every_level_up`. Search the whole `tests/` folder for
other `BeastInstance.create(` calls and update them too.

In `test_create_builds_a_beast_at_the_level`, replace

```gdscript
	assert_eq(beast.xp, 0, "XP come with Progression (item 3)")
```

with

```gdscript
	assert_eq(beast.xp, XpRules.total_xp(64, XpConfig.new()), "the XP of its level")
```

- [ ] **Step 2: Run them to verify they fail**

Run: `./scripts/test.ps1 -gselect=test_beast_instance`
Expected: FAIL (too many arguments for `create`).

- [ ] **Step 3: Change `create`**

In `core/collection/beast_instance.gd`, replace the doc comment and signature of `create` and set the
XP:

```gdscript
## A new beast of [param beast_species] at [param beast_level] (spec §6.1): a random genome (§3.3),
## the XP of its level (§5.1), the automatic training of its level (§4.3) and the species' default
## loadout, spelled out when the species has an ability pool. Training dummies are never individual
## beasts.
static func create(
	beast_species: BeastSpeciesData,
	beast_level: int,
	rng: RandomNumberGenerator,
	config: StatConfig,
	xp_config: XpConfig,
) -> BeastInstance:
```

and after `beast.level = beast_level` add:

```gdscript
	beast.xp = XpRules.total_xp(beast_level, xp_config)
```

Change the doc comment of the `xp` member to:

```gdscript
## Total XP (spec §5.1); Progression keeps the level in step with it.
```

- [ ] **Step 4: Run them to verify they pass**

Run: `./scripts/test.ps1 -gselect=test_beast_instance` → PASS (17 tests).
Run: `./scripts/test.ps1 -gselect=test_training_rules` → PASS (10 tests).

- [ ] **Step 5: Lint and commit**

Run: `./scripts/lint.ps1` → no problems.

```bash
git add core/collection/beast_instance.gd tests/unit/collection/test_beast_instance.gd
git commit -m "feat: new beasts start with the XP of their level

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 4: `LevelUpResult` and `Progression.award`

**Files:**
- Create: `core/progression/level_up_result.gd`, `core/progression/progression.gd`
- Test: `tests/unit/progression/test_progression.gd` (new)

Facts used below: `Fx.species()` has every base value 100, so its focus order is HP, Strength,
Toughness, Precision; a level 5 beast from `create` has 4 points in HP and HP as focus. A level 5 beast
with 228 XP that gets 750 XP reaches 978 XP = level 8 (three level-ups).

- [ ] **Step 1: Write the failing tests**

`tests/unit/progression/test_progression.gd`:

```gdscript
extends GutTest
## Tests for Progression.award and LevelUpResult (Individual beasts spec §5.4).

const Fx = preload("res://tests/helpers/fixtures.gd")

var _stats: StatConfig
var _xp: XpConfig


func before_each() -> void:
	_stats = StatConfig.new()
	_xp = XpConfig.new()


func _beast(level: int) -> BeastInstance:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	return BeastInstance.create(Fx.species(), level, rng, _stats, _xp)


func test_a_new_result_has_no_changes() -> void:
	var result := LevelUpResult.new(7)
	assert_eq(result.old_level, 7)
	assert_eq(result.new_level, 7)
	assert_eq(result.get_levels_gained(), 0)
	assert_eq(result.xp_gained, 0)
	assert_eq(result.training, [0, 0, 0, 0, 0, 0, 0, 0, 0] as Array[int])
	assert_eq(result.banked, 0)


func test_award_raises_the_level_and_hands_out_training() -> void:
	var beast := _beast(5)
	var result := Progression.award(beast, 750, _stats, _xp)
	assert_eq(beast.xp, 978)
	assert_eq(beast.level, 8)
	assert_eq(result.old_level, 5)
	assert_eq(result.new_level, 8)
	assert_eq(result.get_levels_gained(), 3)
	assert_eq(result.xp_gained, 750)
	assert_eq(result.training[Stat.Type.HP], 3)
	assert_eq(result.banked, 0)
	assert_eq(beast.training[Stat.Type.HP], 7)


func test_award_below_the_next_level_only_adds_xp() -> void:
	var beast := _beast(5)
	var result := Progression.award(beast, 100, _stats, _xp)
	assert_eq(beast.xp, 328)
	assert_eq(beast.level, 5)
	assert_eq(result.get_levels_gained(), 0)
	assert_eq(result.xp_gained, 100)


func test_zero_or_negative_xp_change_nothing() -> void:
	var beast := _beast(5)
	assert_eq(Progression.award(beast, 0, _stats, _xp).xp_gained, 0)
	assert_eq(Progression.award(beast, -500, _stats, _xp).xp_gained, 0)
	assert_eq(beast.xp, 228)
	assert_eq(beast.level, 5)


func test_xp_stop_at_level_256() -> void:
	var beast := _beast(255)
	var result := Progression.award(beast, 99999999, _stats, _xp)
	assert_eq(beast.level, 256)
	assert_eq(beast.xp, XpRules.total_xp(256, _xp))
	assert_eq(result.xp_gained, XpRules.total_xp(256, _xp) - XpRules.total_xp(255, _xp))
	var again := Progression.award(beast, 5000, _stats, _xp)
	assert_eq(again.xp_gained, 0)
	assert_eq(beast.level, 256)


func test_levels_above_200_give_no_training() -> void:
	var beast := _beast(200)
	var target := XpRules.total_xp(203, _xp)
	var result := Progression.award(beast, target - beast.xp, _stats, _xp)
	assert_eq(result.new_level, 203)
	assert_eq(result.training, [0, 0, 0, 0, 0, 0, 0, 0, 0] as Array[int])
	assert_eq(result.banked, 0)


func test_points_for_a_full_focus_are_counted_as_banked() -> void:
	var beast := _beast(5)
	beast.training[beast.focus] = _stats.training_max
	var result := Progression.award(beast, 750, _stats, _xp)
	assert_eq(result.banked, 3)
	assert_eq(beast.banked_points, 3)


func test_a_beast_with_too_few_xp_keeps_its_level() -> void:
	var beast := _beast(10)
	beast.xp = 0
	var result := Progression.award(beast, 500, _stats, _xp)
	assert_eq(beast.level, 10, "never lowered")
	assert_eq(result.get_levels_gained(), 0)
	assert_eq(beast.xp, 500)
```

- [ ] **Step 2: Run them to verify they fail**

Run: `./scripts/test.ps1 -gselect=test_progression`
Expected: FAIL (parse error: `LevelUpResult` / `Progression` are not declared).

- [ ] **Step 3: Write `LevelUpResult`**

`core/progression/level_up_result.gd`:

```gdscript
class_name LevelUpResult
extends RefCounted
## What Progression.award did to one beast (Individual beasts spec §5.4), for the battle result
## panel.

var old_level: int
var new_level: int
## XP actually credited: less than awarded when the beast reached the XP of level 256.
var xp_gained := 0
## Training points handed out, one count per Stat.Type.
var training: Array[int] = []
## Training points that went to the banked points (the focus stat was full).
var banked := 0


func _init(level: int = 1) -> void:
	old_level = level
	new_level = level
	training.resize(Stat.Type.size())
	training.fill(0)


func get_levels_gained() -> int:
	return new_level - old_level
```

- [ ] **Step 4: Write `Progression`**

`core/progression/progression.gd`:

```gdscript
class_name Progression
extends RefCounted
## Applies XP to a beast (Individual beasts spec §5.4): the XP grow up to the XP of level 256, then
## BeastInstance.level_up runs once per level reached, each handing out its training point. Never
## lowers a level or XP.


## Credits [param xp] (negative counts as 0) to [param beast] and raises its level to match.
static func award(
	beast: BeastInstance, xp: int, stat_config: StatConfig, xp_config: XpConfig
) -> LevelUpResult:
	var result := LevelUpResult.new(beast.level)
	var cap := XpRules.total_xp(StatFormula.MAX_LEVEL, xp_config)
	var before := beast.xp
	beast.xp = maxi(before, mini(before + maxi(xp, 0), cap))
	result.xp_gained = beast.xp - before
	var target := XpRules.level_for_xp(beast.xp, xp_config)
	while beast.level < target:
		var outcome := beast.level_up(stat_config)
		if outcome >= 0:
			result.training[outcome] += 1
		elif outcome == BeastInstance.TRAINING_BANKED:
			result.banked += 1
	result.new_level = beast.level
	return result
```

- [ ] **Step 5: Run them to verify they pass**

Run: `./scripts/test.ps1 -gselect=test_progression` → PASS (8 tests).

- [ ] **Step 6: Lint and commit**

Run: `./scripts/lint.ps1` (`-Fix` if only formatting) → no problems.

```bash
git add core/progression/level_up_result.gd core/progression/level_up_result.gd.uid core/progression/progression.gd core/progression/progression.gd.uid tests/unit/progression/test_progression.gd tests/unit/progression/test_progression.gd.uid
git commit -m "feat: award XP with level-ups and a level-up result

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 5: Calibration test

**Files:**
- Test: `tests/unit/progression/test_xp_calibration.gd` (new)

This test pins the pace chosen in brainstorming (spec §5.3), so a change to `XpConfig` that breaks it
is noticed. It uses the script defaults, which `data/xp_config.tres` does not override.

- [ ] **Step 1: Write the test**

`tests/unit/progression/test_xp_calibration.gd`:

```gdscript
extends GutTest
## Calibration of the XP pace (Individual beasts spec §5.3): won 2v2 battles at equal level take
## about 400 battles from level 1 to 256 and give 3–4 level-ups per win at level 5.

const Fx = preload("res://tests/helpers/fixtures.gd")


func _won_2v2_xp(level: int, config: XpConfig) -> int:
	var enemies: Array[int] = [level, level]
	return XpRules.battle_xp(level, enemies, true, config)


func test_three_to_four_level_ups_per_win_at_level_5() -> void:
	var stats := StatConfig.new()
	var xp := XpConfig.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var beast := BeastInstance.create(Fx.species(), 5, rng, stats, xp)
	var result := Progression.award(beast, _won_2v2_xp(5, xp), stats, xp)
	assert_between(result.get_levels_gained(), 3, 4)


func test_about_400_won_battles_from_level_1_to_256() -> void:
	var stats := StatConfig.new()
	var xp := XpConfig.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var beast := BeastInstance.create(Fx.species(), 1, rng, stats, xp)
	var battles := 0
	while beast.level < StatFormula.MAX_LEVEL and battles < 2000:
		Progression.award(beast, _won_2v2_xp(beast.level, xp), stats, xp)
		battles += 1
	assert_eq(beast.level, StatFormula.MAX_LEVEL)
	assert_between(battles, 350, 450)


func test_about_one_level_up_per_win_at_level_50() -> void:
	var stats := StatConfig.new()
	var xp := XpConfig.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var beast := BeastInstance.create(Fx.species(), 50, rng, stats, xp)
	var result := Progression.award(beast, _won_2v2_xp(50, xp), stats, xp)
	assert_between(result.get_levels_gained(), 1, 2)
```

- [ ] **Step 2: Run it**

Run: `./scripts/test.ps1 -gselect=test_xp_calibration`
Expected: PASS (3 tests; the simulation gives 3 level-ups at level 5, 399 battles and 1 level-up at
level 50). This test checks values that already exist, so it passes right away; to see it can fail,
temporarily set `curve_exponent` to 2.55 in `XpConfig`, run, then revert. Report what you saw.
*Result in implementation:* with 2.55 (and the new scale 3) the battle-count test fails (182
battles); the level-5 test still passes, so the original guess "drops to 2" was wrong.

- [ ] **Step 3: Lint and commit**

Run: `./scripts/lint.ps1` → no problems.

```bash
git add tests/unit/progression/test_xp_calibration.gd tests/unit/progression/test_xp_calibration.gd.uid
git commit -m "test: pin the XP pace

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 6: Spec, roadmap and full check

**Files:**
- Modify: `docs/superpowers/specs/2026-12-20-individual-beasts-design.md`
- Modify: `ROADMAP.md`

- [ ] **Step 1: Update the spec**

In §5.1 replace the start values line with:

```markdown
`XpConfig` start values: `curve_scale = 3`, `curve_exponent = 2.7`. `XpConfig` also holds
`starter_level = 5` (§6.6). The first draft (scale 10, exponent 2.55, 72 XP per level) came from a
continuous approximation; a simulation of whole battles showed only 2.4 level-ups per win at level 5,
so the curve was made steeper in `feature/xp-progression`.
```

In §5.2 change `xp_per_level = 72` to `xp_per_level = 50`.

In §5.3 replace the table and the following paragraph with:

```markdown
| Level | Level-ups per win |
|---|---|
| 5 | ~3.5 |
| 50 | ~1.2 |
| 150 | ~0.55 |
| 250 | ~0.4 |

From level 1 to 256 this takes about 400 won battles (399 in the simulation). A calibration test
checks it (§10). A win against a much stronger enemy is rewarded strongly (a level 5 beast beating two
level 50 enemies jumps to level 23). There is no cap per battle.
```

In §6.1 delete the two lines starting "`feature/beast-instance` (item 2) builds `create` without
`xp_config`" (the split is done).

In §10 (XP bullet) change "~3.5 level-ups per win at level 5 and 350–450 won battles" to
"3–4 level-ups per win at level 5, 1–2 at level 50 and 350–450 won battles".

- [ ] **Step 2: Tick the roadmap item**

In `ROADMAP.md`, Cycle 3.2, change `* [ ] XP & progression — ...` to `* [x] XP & progression — ...`.

- [ ] **Step 3: Run everything**

Run: `./scripts/test.ps1` → all pass: 852 + 9 (validate) + 1 (game data) + 9 (rules) + 8
(progression) + 3 (calibration) = 882.
Run: `./scripts/lint.ps1` → no problems.

- [ ] **Step 4: Commit**

```bash
git add ROADMAP.md docs/superpowers/specs/2026-12-20-individual-beasts-design.md
git commit -m "docs: tick XP & progression, steeper XP curve in the spec

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

- [ ] **Step 5: Stop and hand over**

Summarize the branch for the user and ask them to review it. Do not merge: merging into
`development` needs the user's explicit approval.
