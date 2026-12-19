# Stat Model Implementation Plan (Cycle 3.1, item 1)

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Beasts fight with nine level-based stats computed from species base values (1–255), and damage
scales with the attacker's level, so same-level fights last equally long at every level.

**Architecture:** A new pure-logic package `core/stats/` holds the `Stat` enum, the tunable `StatConfig`
(`data/stat_config.tres`), the `StatFormula` functions and the `StatBlock` value object (nine values, the
level and the level factor of one beast). `BeastSpeciesData` gets nine base values. `BeastState` receives
a `StatBlock` when it is created: the battle layer computes it from the species at
`StatConfig.default_level`, and tests pass explicit values through a fixture. `DamageCalculator` uses
Strength vs Toughness and the attacker's level factor.

**Tech Stack:** Godot 4.8 / GDScript, GUT 9.7.1, gdtoolkit.

**Spec:** `docs/superpowers/specs/2026-12-19-combat-model-v2-design.md` §3.1–§3.3, §4, §7.2, §8.

---

## Conventions for every task

- Branch: `feature/stat-model`, created from `development` in Task 0.
- Tests from the project root (PowerShell, or `powershell -NoProfile -File ...` from Bash):
  - one script: `./scripts/test.ps1 -gselect=<script name>`
  - all: `./scripts/test.ps1` (runs `--import` first; commit the new `.gd.uid` files)
- Lint: `./scripts/lint.ps1` (`-Fix` auto-formats). Limits: line length 100, at most 20 public methods
  per file (test functions and `before_each` count), at most 6 returns per function, member order
  (signals, enums, consts, static vars, exports, public vars, private vars, onready vars, functions).
- TDD: run every new test and watch it fail before you write the production code.
- LF line endings, tabs, valid UTF-8. Commit messages end with
  `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`. No push, no merge.
- Avoid integer division warnings: compute with floats and round with `floori`.

## Design decisions (made while planning)

- **Interim damage pair.** Attack categories arrive in `feature/attack-categories`. Until then every
  damaging ability uses **Strength vs Toughness**. The level factor is applied already.
- **Speed and Reflex stay inactive here.** The species keep `move_speed` and `reflex`, and movement
  and dodging still read them. `feature/attack-categories` replaces both with the Speed and Reflex
  stats, adds the speed and dodge constants to `StatConfig`, and removes the old fields. The base
  values `base_speed` and `base_reflex` are already filled in here.
- **Level per team member moves to `feature/beast-level-ui`.** Spec §9 lists "level in `TeamMember`"
  under this branch. The level only becomes selectable in the UI branch, so `TeamMember.level` and the
  lineup plumbing are done there. In this branch every battle beast gets `StatConfig.default_level`
  (128).
- **Stats are passed in, never looked up by core.** `BeastState.new(species, team, stats)` takes a
  `StatBlock`. Core never loads `data/stat_config.tres`. The battle layer (`BeastActor.setup`) loads it
  and computes the block when none is given.
- **Test stats.** `Fx.stats()` builds a `StatBlock` with HP 100, every other stat 10 and level factor
  1.0, so a neutral hit still deals exactly its power. Existing tests keep their numbers this way.
- The formula's structural constants (256 levels, +5 stat bonus, +10 HP bonus, ranges) are `const` in
  `StatFormula`. Balancing values (reference base, placeholders, damage scale, default level) are in
  `StatConfig`.

## File map

| File | Change |
|---|---|
| `core/stats/stat.gd` | **new**: `Stat` enum, `all()`, `display_name()` |
| `core/stats/stat_config.gd` | **new**: `StatConfig` resource |
| `core/stats/stat_formula.gd` | **new**: `StatFormula` static formulas |
| `core/stats/stat_block.gd` | **new**: `StatBlock` (values, level, level factor, `compute`) |
| `data/stat_config.tres` | **new**: live config (script defaults) |
| `core/combat/beast_species_data.gd` | nine `base_*` values and `get_base()`; remove `max_hp`, `attack`, `defense` |
| `core/combat/beast_state.gd` | takes a `StatBlock`; `max_hp` from it |
| `core/combat/damage_calculator.gd` | Strength / Toughness × level factor |
| `core/combat/data_validator.gd` | `validate_stat_config`; base values 1–255; drop old stat checks |
| `battle/beast_actor/beast_actor.gd` | `setup(species, team, stats = null)` computes stats |
| `data/species/*.tres`, `data/dummy/training_dummy.tres` | base values in, `max_hp`/`attack`/`defense` out |
| `tests/helpers/fixtures.gd` | `Fx.stats()`, `Fx.beast(..., stats)`, `Fx.species(creature_types)` |
| `tests/unit/stats/*` | **new** tests |
| existing tests | follow the fixture and constructor changes (listed in Task 7) |

---

### Task 0: Branch and baseline

**Files:** none

- [ ] **Step 1: Create the branch**

```bash
git checkout development
git checkout -b feature/stat-model
```

- [ ] **Step 2: Record the baseline**

Run: `./scripts/test.ps1`
Expected: all tests pass. Note the total count.

Run: `./scripts/balance.ps1 -Runs 1`
Expected: a report. Note the average battle duration and the number of timeouts. Task 9 compares
against them.

---

### Task 1: `Stat` enum

**Files:**
- Create: `core/stats/stat.gd`
- Test: `tests/unit/stats/test_stat.gd`

- [ ] **Step 1: Write the failing test**

`tests/unit/stats/test_stat.gd`:

```gdscript
extends GutTest
## Tests for Stat (Combat model v2 spec §3.1).


func test_there_are_exactly_nine_stats_in_spec_order() -> void:
	assert_eq(Stat.Type.size(), 9)
	assert_eq(Stat.Type.HP, 0)
	assert_eq(Stat.Type.STRENGTH, 1)
	assert_eq(Stat.Type.TOUGHNESS, 2)
	assert_eq(Stat.Type.PRECISION, 3)
	assert_eq(Stat.Type.AGILITY, 4)
	assert_eq(Stat.Type.WILLPOWER, 5)
	assert_eq(Stat.Type.RESOLVE, 6)
	assert_eq(Stat.Type.SPEED, 7)
	assert_eq(Stat.Type.REFLEX, 8)


func test_all_lists_every_stat_once_in_order() -> void:
	assert_eq(Stat.all(), [0, 1, 2, 3, 4, 5, 6, 7, 8])


func test_display_names() -> void:
	assert_eq(Stat.display_name(Stat.Type.HP), "HP")
	assert_eq(Stat.display_name(Stat.Type.WILLPOWER), "Willpower")
	assert_eq(Stat.display_name(Stat.Type.REFLEX), "Reflex")


func test_every_stat_has_a_display_name() -> void:
	for stat in Stat.all():
		assert_ne(Stat.display_name(stat), "", "missing display name for %d" % stat)


func test_unknown_stat_has_no_display_name() -> void:
	assert_eq(Stat.display_name(99), "")
```

- [ ] **Step 2: Run the test to see it fail**

Run: `./scripts/test.ps1 -gselect=test_stat`
Expected: FAIL. The script does not parse because `Stat` is not declared.

- [ ] **Step 3: Implement**

`core/stats/stat.gd`:

```gdscript
class_name Stat
extends RefCounted
## The nine stats of a beast (Combat model v2 spec §3.1).
##
## Stored as int in resources; append new stats at the end only, never reorder,
## otherwise existing data silently changes meaning.

enum Type {
	HP,
	STRENGTH,  ## melee attack
	TOUGHNESS,  ## melee defence
	PRECISION,  ## ranged attack
	AGILITY,  ## ranged defence
	WILLPOWER,  ## mental attack
	RESOLVE,  ## mental defence
	SPEED,  ## move speed and action tempo
	REFLEX,  ## chance to dodge telegraphed attacks
}

const _DISPLAY_NAMES := {
	Type.HP: "HP",
	Type.STRENGTH: "Strength",
	Type.TOUGHNESS: "Toughness",
	Type.PRECISION: "Precision",
	Type.AGILITY: "Agility",
	Type.WILLPOWER: "Willpower",
	Type.RESOLVE: "Resolve",
	Type.SPEED: "Speed",
	Type.REFLEX: "Reflex",
}


## Returns every stat in declaration order.
static func all() -> Array[int]:
	var result: Array[int] = []
	result.assign(Type.values())
	return result


## Human-readable name of a stat, or "" if unknown.
static func display_name(stat: int) -> String:
	return _DISPLAY_NAMES.get(stat, "")
```

- [ ] **Step 4: Run the test to see it pass**

Run: `./scripts/test.ps1 -gselect=test_stat`
Expected: PASS (5 tests).

- [ ] **Step 5: Commit**

```bash
git add core/stats/stat.gd core/stats/stat.gd.uid tests/unit/stats/test_stat.gd tests/unit/stats/test_stat.gd.uid
git commit -m "feat: stat enum with the nine beast stats

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 2: `StatConfig`, its validation and the data file

**Files:**
- Create: `core/stats/stat_config.gd`, `data/stat_config.tres`
- Modify: `core/combat/data_validator.gd` (new `validate_stat_config` after `validate_combat_config`)
- Test: `tests/unit/stats/test_validate_stat_config.gd`, `tests/unit/data/test_game_data.gd`

- [ ] **Step 1: Write the failing tests**

`tests/unit/stats/test_validate_stat_config.gd`:

```gdscript
extends GutTest
## Tests for DataValidator.validate_stat_config (Combat model v2 spec §3, §4.2).


func _errors(property: String, value: Variant) -> Array[String]:
	var config := StatConfig.new()
	config.set(property, value)
	return DataValidator.validate_stat_config(config)


func test_defaults_are_valid() -> void:
	assert_eq(DataValidator.validate_stat_config(StatConfig.new()), [] as Array[String])


func test_default_values_match_the_spec() -> void:
	var config := StatConfig.new()
	assert_eq(config.reference_base, 100)
	assert_eq(config.iv_placeholder, 15)
	assert_eq(config.training_placeholder, 0)
	assert_almost_eq(config.damage_scale, 0.67, 0.0001)
	assert_eq(config.default_level, 128)


func test_reference_base_must_be_a_valid_base_value() -> void:
	assert_eq(_errors("reference_base", 0).size(), 1)
	assert_eq(_errors("reference_base", 256).size(), 1)


func test_iv_placeholder_must_be_a_valid_iv() -> void:
	assert_eq(_errors("iv_placeholder", -1).size(), 1)
	assert_eq(_errors("iv_placeholder", 32).size(), 1)


func test_training_placeholder_must_be_a_valid_training_value() -> void:
	assert_eq(_errors("training_placeholder", -1).size(), 1)
	assert_eq(_errors("training_placeholder", 64).size(), 1)


func test_damage_scale_must_be_positive() -> void:
	assert_eq(_errors("damage_scale", 0.0).size(), 1)


func test_default_level_must_be_a_valid_level() -> void:
	assert_eq(_errors("default_level", 0).size(), 1)
	assert_eq(_errors("default_level", 257).size(), 1)
```

Append to `tests/unit/data/test_game_data.gd`, after `test_combat_config_is_valid`:

```gdscript
func test_stat_config_is_valid() -> void:
	var config: StatConfig = load("res://data/stat_config.tres")
	assert_eq(DataValidator.validate_stat_config(config), [] as Array[String])
```

- [ ] **Step 2: Run the tests to see them fail**

Run: `./scripts/test.ps1 -gselect=test_validate_stat_config`
Expected: FAIL. `StatConfig` is not declared.

- [ ] **Step 3: Implement `StatConfig`**

`core/stats/stat_config.gd`:

```gdscript
class_name StatConfig
extends Resource
## Tunable stat values (Combat model v2 spec §3.2–§4.2). Live values: data/stat_config.tres.

## Base value of an average beast: the reference that Speed, Reflex and the level factor
## compare against.
@export_range(1, 255) var reference_base: int = 100
## IV every beast uses until genes provide real ones (sub-project 2).
@export_range(0, 31) var iv_placeholder: int = 15
## Training value every beast uses until training exists (sub-project 2).
@export_range(0, 63) var training_placeholder: int = 0
## Damage multiplier at reference HP 100; scales the level factor (spec §4.2).
@export var damage_scale: float = 0.67
## Level of every battle beast until levels are chosen per team member.
@export_range(1, 256) var default_level: int = 128
```

`data/stat_config.tres` (script defaults are the live values, as in `data/combat_config.tres`):

```
[gd_resource type="Resource" script_class="StatConfig" format=3]

[ext_resource type="Script" path="res://core/stats/stat_config.gd" id="1_statcfg"]

[resource]
script = ExtResource("1_statcfg")
```

- [ ] **Step 4: Implement `StatFormula` constants needed by the validator**

The validator uses the range constants. Create `core/stats/stat_formula.gd` with only the constants for
now. Task 3 adds the functions:

```gdscript
class_name StatFormula
extends RefCounted
## Stat formulas of Combat model v2 (spec §3.2–§4.2). Pure functions; balancing values come
## from a StatConfig.

const MIN_LEVEL := 1
const MAX_LEVEL := 256
const MIN_BASE := 1
const MAX_BASE := 255
const MAX_IV := 31
const MAX_TRAINING := 63
```

- [ ] **Step 5: Implement `validate_stat_config`**

In `core/combat/data_validator.gd`, insert after the end of `validate_combat_config`:

```gdscript
static func validate_stat_config(config: StatConfig) -> Array[String]:
	var errors: Array[String] = []
	if config.reference_base < StatFormula.MIN_BASE or config.reference_base > StatFormula.MAX_BASE:
		errors.append(
			"StatConfig: reference_base must be %d-%d" % [StatFormula.MIN_BASE, StatFormula.MAX_BASE]
		)
	if config.iv_placeholder < 0 or config.iv_placeholder > StatFormula.MAX_IV:
		errors.append("StatConfig: iv_placeholder must be 0-%d" % StatFormula.MAX_IV)
	if config.training_placeholder < 0 or config.training_placeholder > StatFormula.MAX_TRAINING:
		errors.append("StatConfig: training_placeholder must be 0-%d" % StatFormula.MAX_TRAINING)
	if config.damage_scale <= 0.0:
		errors.append("StatConfig: damage_scale must be > 0")
	if config.default_level < StatFormula.MIN_LEVEL or config.default_level > StatFormula.MAX_LEVEL:
		errors.append(
			"StatConfig: default_level must be %d-%d" % [StatFormula.MIN_LEVEL, StatFormula.MAX_LEVEL]
		)
	return errors
```

- [ ] **Step 6: Run the tests to see them pass**

Run: `./scripts/test.ps1 -gselect=test_validate_stat_config`
Expected: PASS (7 tests).
Run: `./scripts/test.ps1 -gselect=test_game_data`
Expected: PASS, including `test_stat_config_is_valid`.

- [ ] **Step 7: Lint and commit**

Run: `./scripts/lint.ps1`
Expected: no errors.

```bash
git add core/stats/stat_config.gd core/stats/stat_config.gd.uid core/stats/stat_formula.gd core/stats/stat_formula.gd.uid data/stat_config.tres core/combat/data_validator.gd tests/unit/stats/test_validate_stat_config.gd tests/unit/stats/test_validate_stat_config.gd.uid tests/unit/data/test_game_data.gd
git commit -m "feat: stat config with validation

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 3: `StatFormula`

**Files:**
- Modify: `core/stats/stat_formula.gd`
- Test: `tests/unit/stats/test_stat_formula.gd`

Expected values (default config: reference base 100, IV 15):
- `stat(100, 15, 0, 128)` = floor(215 · 128 / 256) + 5 = 107 + 5 = **112**
- `hp(100, 15, 0, 128)` = 107 + 128 + 10 = **245**
- `stat(255, 31, 63, 256)` = 604 + 5 = **609**; `hp(255, 31, 63, 256)` = 604 + 256 + 10 = **870**
- `stat(1, 0, 0, 1)` = 0 + 5 = **5**; `hp(1, 0, 0, 1)` = 0 + 1 + 10 = **11**
- `level_factor(128)` = 0.67 · 245 / 100 = **1.6415**; `reference_hp(256)` = 215 + 256 + 10 = **481**

- [ ] **Step 1: Write the failing test**

`tests/unit/stats/test_stat_formula.gd`:

```gdscript
extends GutTest
## Tests for StatFormula (Combat model v2 spec §3.2–§4.2).

var _config := StatConfig.new()


func test_stat_at_level_128() -> void:
	assert_eq(StatFormula.stat(100, 15, 0, 128), 112)


func test_stat_bounds() -> void:
	assert_eq(StatFormula.stat(1, 0, 0, 1), 5)
	assert_eq(StatFormula.stat(255, 31, 63, 256), 609)


func test_hp_adds_level_and_bonus() -> void:
	assert_eq(StatFormula.hp(100, 15, 0, 128), 245)
	assert_eq(StatFormula.hp(1, 0, 0, 1), 11)
	assert_eq(StatFormula.hp(255, 31, 63, 256), 870)


func test_iv_and_training_raise_the_stat() -> void:
	assert_gt(StatFormula.stat(100, 31, 0, 128), StatFormula.stat(100, 0, 0, 128))
	assert_gt(StatFormula.stat(100, 15, 63, 128), StatFormula.stat(100, 15, 0, 128))


func test_stat_rounds_down() -> void:
	# (2 * 100 + 15) * 1 / 256 = 0.84 -> 0
	assert_eq(StatFormula.stat(100, 15, 0, 1), 5)


func test_reference_is_the_stat_of_an_average_beast() -> void:
	assert_eq(StatFormula.reference_stat(128, _config), 112)
	assert_eq(StatFormula.reference_hp(128, _config), 245)
	assert_eq(StatFormula.reference_hp(256, _config), 481)


func test_reference_ignores_the_training_placeholder() -> void:
	var config := StatConfig.new()
	config.training_placeholder = 63
	assert_eq(StatFormula.reference_stat(128, config), 112)


func test_level_factor_at_level_128() -> void:
	assert_almost_eq(StatFormula.level_factor(128, _config), 1.6415, 0.0001)


func test_level_factor_grows_like_reference_hp() -> void:
	var ratio := StatFormula.level_factor(256, _config) / StatFormula.level_factor(128, _config)
	assert_almost_eq(ratio, 481.0 / 245.0, 0.0001)


func test_level_factor_follows_damage_scale() -> void:
	var config := StatConfig.new()
	config.damage_scale = 1.0
	assert_almost_eq(StatFormula.level_factor(128, config), 2.45, 0.0001)
```

- [ ] **Step 2: Run the test to see it fail**

Run: `./scripts/test.ps1 -gselect=test_stat_formula`
Expected: FAIL. `StatFormula.stat` and the other functions do not exist.

- [ ] **Step 3: Implement**

Replace `core/stats/stat_formula.gd` with:

```gdscript
class_name StatFormula
extends RefCounted
## Stat formulas of Combat model v2 (spec §3.2–§4.2). Pure functions; balancing values come
## from a StatConfig.
##
##   stat = floor((2 * base + iv + training) * level / 256) + 5
##   hp   = floor((2 * base + iv + training) * level / 256) + level + 10
##   level_factor = damage_scale * reference_hp(level) / 100

const MIN_LEVEL := 1
const MAX_LEVEL := 256
const MIN_BASE := 1
const MAX_BASE := 255
const MAX_IV := 31
const MAX_TRAINING := 63
## Flat bonus of every stat except HP.
const STAT_BONUS := 5
## Flat bonus of HP (on top of the level).
const HP_BONUS := 10
## Reference HP at which the level factor equals StatConfig.damage_scale.
const LEVEL_FACTOR_HP := 100.0


static func stat(base: int, iv: int, training: int, level: int) -> int:
	return _scaled(base, iv, training, level) + STAT_BONUS


static func hp(base: int, iv: int, training: int, level: int) -> int:
	return _scaled(base, iv, training, level) + level + HP_BONUS


## A non-HP stat of an average beast (base = reference_base, IV placeholder, no training).
static func reference_stat(level: int, config: StatConfig) -> int:
	return stat(config.reference_base, config.iv_placeholder, 0, level)


## HP of an average beast at [param level].
static func reference_hp(level: int, config: StatConfig) -> int:
	return hp(config.reference_base, config.iv_placeholder, 0, level)


## Damage multiplier of an attacker at [param level]; grows like HP, so same-level fights
## last equally long at every level.
static func level_factor(level: int, config: StatConfig) -> float:
	return config.damage_scale * reference_hp(level, config) / LEVEL_FACTOR_HP


static func _scaled(base: int, iv: int, training: int, level: int) -> int:
	return floori(float(2 * base + iv + training) * level / MAX_LEVEL)
```

- [ ] **Step 4: Run the test to see it pass**

Run: `./scripts/test.ps1 -gselect=test_stat_formula`
Expected: PASS (10 tests).

- [ ] **Step 5: Lint and commit**

Run: `./scripts/lint.ps1`

```bash
git add core/stats/stat_formula.gd tests/unit/stats/test_stat_formula.gd tests/unit/stats/test_stat_formula.gd.uid
git commit -m "feat: level-based stat formulas and level factor

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 4: Base values on `BeastSpeciesData`

The old fields stay in this task. Task 7 removes them.

**Files:**
- Modify: `core/combat/beast_species_data.gd`, `core/combat/data_validator.gd` (`validate_species`)
- Test: `tests/unit/combat/test_beast_species_base.gd` (new), `tests/unit/combat/test_validate_species.gd`

- [ ] **Step 1: Write the failing tests**

`tests/unit/combat/test_beast_species_base.gd`:

```gdscript
extends GutTest
## Tests for the base values of BeastSpeciesData (Combat model v2 spec §3.2).


func test_base_values_default_to_average() -> void:
	var s := BeastSpeciesData.new()
	for stat in Stat.all():
		assert_eq(s.get_base(stat), 100, Stat.display_name(stat))


func test_get_base_returns_the_matching_field() -> void:
	var s := BeastSpeciesData.new()
	s.base_hp = 1
	s.base_strength = 2
	s.base_toughness = 3
	s.base_precision = 4
	s.base_agility = 5
	s.base_willpower = 6
	s.base_resolve = 7
	s.base_speed = 8
	s.base_reflex = 9
	var bases := []
	for stat in Stat.all():
		bases.append(s.get_base(stat))
	assert_eq(bases, [1, 2, 3, 4, 5, 6, 7, 8, 9])
```

Append to `tests/unit/combat/test_validate_species.gd`:

```gdscript
func test_species_base_values_between_1_and_255() -> void:
	var s := Fx.species()
	s.base_strength = 0
	_assert_error(DataValidator.validate_species(s), "Strength")
	s = Fx.species()
	s.base_hp = 256
	_assert_error(DataValidator.validate_species(s), "HP")
```

- [ ] **Step 2: Run the tests to see them fail**

Run: `./scripts/test.ps1 -gselect=test_beast_species_base`
Expected: FAIL. `get_base` and `base_hp` do not exist.

- [ ] **Step 3: Implement the fields**

In `core/combat/beast_species_data.gd`, insert a new group directly before `@export_group("Stats")`:

```gdscript
@export_group("Base stats")
## Base values 1–255 (Combat model v2 spec §3.2); 100 is an average beast.
@export_range(1, 255) var base_hp: int = 100
@export_range(1, 255) var base_strength: int = 100
@export_range(1, 255) var base_toughness: int = 100
@export_range(1, 255) var base_precision: int = 100
@export_range(1, 255) var base_agility: int = 100
@export_range(1, 255) var base_willpower: int = 100
@export_range(1, 255) var base_resolve: int = 100
@export_range(1, 255) var base_speed: int = 100
@export_range(1, 255) var base_reflex: int = 100
```

Add a public function after the variables, before any existing function (if there is none, at the
end of the file):

```gdscript
## Base value of [param stat] (a Stat.Type).
func get_base(stat: int) -> int:
	# Same order as Stat.Type.
	var bases: Array[int] = [
		base_hp,
		base_strength,
		base_toughness,
		base_precision,
		base_agility,
		base_willpower,
		base_resolve,
		base_speed,
		base_reflex,
	]
	return bases[stat]
```

- [ ] **Step 4: Implement the validation**

In `DataValidator.validate_species`, directly after the `for stat in ["max_hp", ...]` loop, add:

```gdscript
	for stat in Stat.all():
		var base := species.get_base(stat)
		if base < StatFormula.MIN_BASE or base > StatFormula.MAX_BASE:
			errors.append(
				(
					"%s: base %s must be %d-%d"
					% [label, Stat.display_name(stat), StatFormula.MIN_BASE, StatFormula.MAX_BASE]
				)
			)
```

- [ ] **Step 5: Run the tests to see them pass**

Run: `./scripts/test.ps1 -gselect=test_beast_species_base`
Run: `./scripts/test.ps1 -gselect=test_validate_species`
Expected: PASS.

- [ ] **Step 6: Lint and commit**

```bash
git add core/combat/beast_species_data.gd core/combat/data_validator.gd tests/unit/combat/test_beast_species_base.gd tests/unit/combat/test_beast_species_base.gd.uid tests/unit/combat/test_validate_species.gd
git commit -m "feat: nine base values per species

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 5: Base values in the data files

**Files:**
- Modify: `data/species/felsbrecher.tres`, `glutschwinge.tres`, `gezeitenschlund.tres`, `dornranke.tres`,
  `funkenwerk.tres`, `aschmotte.tres`; `data/dummy/training_dummy.tres` stays at the defaults (all 100)
- Test: `tests/unit/data/test_game_data.gd`

- [ ] **Step 1: Write the failing test**

Append to `tests/unit/data/test_game_data.gd`:

```gdscript
## Combat model v2 spec §7.2: initial base values, 900 in total per species.
const BASE_VALUES := {
	&"felsbrecher": [130, 130, 140, 80, 120, 60, 120, 60, 60],
	&"glutschwinge": [120, 125, 110, 95, 95, 115, 100, 90, 50],
	&"gezeitenschlund": [135, 100, 120, 100, 100, 90, 120, 80, 55],
	&"dornranke": [105, 80, 75, 125, 100, 110, 125, 80, 100],
	&"funkenwerk": [100, 85, 100, 130, 125, 75, 75, 100, 110],
	&"aschmotte": [85, 105, 75, 90, 105, 120, 85, 115, 120],
}


func test_roster_species_have_their_base_values() -> void:
	for species: BeastSpeciesData in _load_all("res://data/species"):
		var bases := []
		for stat in Stat.all():
			bases.append(species.get_base(stat))
		assert_eq(bases, BASE_VALUES[species.id], str(species.id))


func test_training_dummy_is_average() -> void:
	var dummy: BeastSpeciesData = load("res://data/dummy/training_dummy.tres")
	for stat in Stat.all():
		assert_eq(dummy.get_base(stat), 100, Stat.display_name(stat))
```

Move the `const BASE_VALUES` to the top of the file, below `extends GutTest` and the doc comment. The
lint member order requires it.

- [ ] **Step 2: Run the test to see it fail**

Run: `./scripts/test.ps1 -gselect=test_game_data`
Expected: `test_roster_species_have_their_base_values` FAILS, because all values are 100.
`test_training_dummy_is_average` passes already.

- [ ] **Step 3: Add the values to each species file**

In each `data/species/<id>.tres`, add these lines inside the `[resource]` section, directly after the
`creature_types = ...` line:

`felsbrecher.tres`:
```
base_hp = 130
base_strength = 130
base_toughness = 140
base_precision = 80
base_agility = 120
base_willpower = 60
base_resolve = 120
base_speed = 60
base_reflex = 60
```

`glutschwinge.tres`:
```
base_hp = 120
base_strength = 125
base_toughness = 110
base_precision = 95
base_agility = 95
base_willpower = 115
base_resolve = 100
base_speed = 90
base_reflex = 50
```

`gezeitenschlund.tres`:
```
base_hp = 135
base_strength = 100
base_toughness = 120
base_precision = 100
base_agility = 100
base_willpower = 90
base_resolve = 120
base_speed = 80
base_reflex = 55
```

`dornranke.tres`:
```
base_hp = 105
base_strength = 80
base_toughness = 75
base_precision = 125
base_agility = 100
base_willpower = 110
base_resolve = 125
base_speed = 80
base_reflex = 100
```

`funkenwerk.tres`:
```
base_hp = 100
base_strength = 85
base_toughness = 100
base_precision = 130
base_agility = 125
base_willpower = 75
base_resolve = 75
base_speed = 100
base_reflex = 110
```

`aschmotte.tres`:
```
base_hp = 85
base_strength = 105
base_toughness = 75
base_precision = 90
base_agility = 105
base_willpower = 120
base_resolve = 85
base_speed = 115
base_reflex = 120
```

- [ ] **Step 4: Run the test to see it pass**

Run: `./scripts/test.ps1 -gselect=test_game_data`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add data/species tests/unit/data/test_game_data.gd
git commit -m "feat: initial base values for the six species

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 6: `StatBlock`

**Files:**
- Create: `core/stats/stat_block.gd`
- Test: `tests/unit/stats/test_stat_block.gd`

Expected: base Strength 130 at level 128 with IV 15 is floor(275 · 0.5) + 5 = **142**. With training
placeholder 63 it is floor(338 · 0.5) + 5 = **174**.

- [ ] **Step 1: Write the failing test**

`tests/unit/stats/test_stat_block.gd`:

```gdscript
extends GutTest
## Tests for StatBlock (Combat model v2 spec §3.2, §4.2).


func _values(value: int) -> Array[int]:
	var values: Array[int] = []
	values.resize(Stat.Type.size())
	values.fill(value)
	return values


func test_holds_given_values_level_and_factor() -> void:
	var values := _values(10)
	values[Stat.Type.REFLEX] = 42
	var block := StatBlock.new(50, values, 1.5)
	assert_eq(block.level, 50)
	assert_eq(block.level_factor, 1.5)
	assert_eq(block.get_value(Stat.Type.REFLEX), 42)
	assert_eq(block.get_value(Stat.Type.HP), 10)


func test_keeps_its_own_copy_of_the_values() -> void:
	var values := _values(10)
	var block := StatBlock.new(1, values, 1.0)
	values[Stat.Type.HP] = 99
	assert_eq(block.get_value(Stat.Type.HP), 10)


func test_compute_uses_the_formula_per_stat() -> void:
	var species := BeastSpeciesData.new()
	species.base_strength = 130
	var config := StatConfig.new()
	var block := StatBlock.compute(species, 128, config)
	assert_eq(block.level, 128)
	assert_eq(block.get_value(Stat.Type.STRENGTH), 142)
	assert_eq(block.get_value(Stat.Type.TOUGHNESS), 112)
	assert_eq(block.get_value(Stat.Type.HP), 245)
	assert_almost_eq(block.level_factor, StatFormula.level_factor(128, config), 0.0001)


func test_compute_uses_the_placeholders() -> void:
	var species := BeastSpeciesData.new()
	species.base_strength = 130
	var config := StatConfig.new()
	config.training_placeholder = 63
	assert_eq(StatBlock.compute(species, 128, config).get_value(Stat.Type.STRENGTH), 174)
```

- [ ] **Step 2: Run the test to see it fail**

Run: `./scripts/test.ps1 -gselect=test_stat_block`
Expected: FAIL. `StatBlock` is not declared.

- [ ] **Step 3: Implement**

`core/stats/stat_block.gd`:

```gdscript
class_name StatBlock
extends RefCounted
## The nine computed stats of one beast in battle, with its level and the damage multiplier
## of its level (Combat model v2 spec §3.2, §4.2).

var level: int
## Multiplies the damage of this beast's attacks (StatFormula.level_factor).
var level_factor: float
var _values: Array[int] = []


## [param values]: one value per Stat.Type, in Stat.Type order.
func _init(beast_level: int, values: Array[int], factor: float) -> void:
	assert(values.size() == Stat.Type.size(), "StatBlock needs one value per stat")
	level = beast_level
	_values = values.duplicate()
	level_factor = factor


## The stats of [param species] at [param beast_level], with the IV and training
## placeholders of [param config].
static func compute(species: BeastSpeciesData, beast_level: int, config: StatConfig) -> StatBlock:
	var iv := config.iv_placeholder
	var training := config.training_placeholder
	var values: Array[int] = []
	for stat in Stat.all():
		var base := species.get_base(stat)
		if stat == Stat.Type.HP:
			values.append(StatFormula.hp(base, iv, training, beast_level))
		else:
			values.append(StatFormula.stat(base, iv, training, beast_level))
	return StatBlock.new(beast_level, values, StatFormula.level_factor(beast_level, config))


## The value of [param stat] (a Stat.Type).
func get_value(stat: int) -> int:
	return _values[stat]
```

- [ ] **Step 4: Run the test to see it pass**

Run: `./scripts/test.ps1 -gselect=test_stat_block`
Expected: PASS (4 tests).

- [ ] **Step 5: Lint and commit**

```bash
git add core/stats/stat_block.gd core/stats/stat_block.gd.uid tests/unit/stats/test_stat_block.gd tests/unit/stats/test_stat_block.gd.uid
git commit -m "feat: stat block computed from species, level and config

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 7: Beasts fight with their stat block

This is one atomic switch. `BeastState` takes a `StatBlock`, damage uses Strength / Toughness and the
level factor, and the old `max_hp` / `attack` / `defense` fields disappear. The suite only passes again
at the end of the task.

**Files:**
- Modify: `core/combat/beast_state.gd`, `core/combat/damage_calculator.gd`,
  `core/combat/beast_species_data.gd`, `core/combat/data_validator.gd`,
  `battle/beast_actor/beast_actor.gd`, `data/species/*.tres`, `data/dummy/training_dummy.tres`
- Modify tests: `tests/helpers/fixtures.gd`, `tests/unit/combat/test_beast_state.gd`,
  `tests/unit/combat/test_damage_calculator.gd`, `tests/unit/combat/test_effect_rules.gd`,
  `tests/unit/combat/test_validate_species.gd`, `tests/battle/test_beast_actor.gd`,
  `tests/battle/test_beast_actor_hp_bar.gd`, `tests/battle/test_ability_effects.gd`,
  `tests/battle/test_ability_runner.gd`, `tests/ui/test_battle_hud.gd`,
  `tests/ui/test_team_select_screen.gd`

- [ ] **Step 1: Update the fixtures**

In `tests/helpers/fixtures.gd`, replace `species(...)`, `beast(...)` and `beast_with_reach(...)` with:

```gdscript
## A test species with default base values (all 100). Battle numbers in tests come from
## [method stats], not from the base values.
static func species(creature_types: Array = []) -> BeastSpeciesData:
	var s := BeastSpeciesData.new()
	s.id = &"test_beast"
	s.display_name = "Test Beast"
	if creature_types.is_empty():
		creature_types = [creature_type()]
	s.creature_types.assign(creature_types)
	s.move_speed = 4.0
	s.reflex = 0.5
	s.basic_attack = ability(&"basic", [D.BLUDGEONING], 5.0, 1.0)
	return s


## Explicit battle stats: HP [param hp], Strength [param strength], Toughness [param toughness],
## every other stat 10, level 128 and level factor [param level_factor]. With the defaults a
## neutral hit deals exactly its power.
static func stats(
	hp: int = 100, strength: int = 10, toughness: int = 10, level_factor: float = 1.0
) -> StatBlock:
	var values: Array[int] = []
	values.resize(Stat.Type.size())
	values.fill(10)
	values[Stat.Type.HP] = hp
	values[Stat.Type.STRENGTH] = strength
	values[Stat.Type.TOUGHNESS] = toughness
	return StatBlock.new(128, values, level_factor)


static func beast(
	species_data: BeastSpeciesData = null, team: int = 0, stat_block: StatBlock = null
) -> BeastState:
	if species_data == null:
		species_data = species()
	return BeastState.new(species_data, team, stat_block if stat_block != null else stats())


## A beast whose basic attack reaches [param reach] meters (2 = melee, 7 = ranged).
static func beast_with_reach(reach: float, team: int = 0, reflex: float = 0.5) -> BeastState:
	var s := species()
	s.basic_attack.reach = reach
	s.reflex = reflex
	return BeastState.new(s, team, stats())
```

- [ ] **Step 2: Update the unit tests**

`tests/unit/combat/test_beast_state.gd`. Replace the first two tests and add two new ones:

```gdscript
func test_starts_alive_at_full_hp() -> void:
	var b := Fx.beast(Fx.species(), 0, Fx.stats(80))
	assert_eq(b.hp, 80.0)
	assert_eq(b.max_hp, 80.0)
	assert_true(b.is_alive())


func test_keeps_species_and_team() -> void:
	var s := Fx.species()
	var b := BeastState.new(s, 1, Fx.stats())
	assert_eq(b.species, s)
	assert_eq(b.team, 1)


func test_keeps_its_stats() -> void:
	var stats := Fx.stats(80, 20, 30)
	var b := BeastState.new(Fx.species(), 0, stats)
	assert_eq(b.stats, stats)


func test_max_hp_comes_from_the_hp_stat() -> void:
	var stats := StatBlock.compute(Fx.species(), 128, StatConfig.new())
	var b := BeastState.new(Fx.species(), 0, stats)
	assert_eq(b.max_hp, 245.0)
```

`tests/unit/combat/test_damage_calculator.gd`. Replace the `_beast` helper and the tests that pass stat
numbers. Add the two new tests:

```gdscript
func _beast(types: Array = [], strength: int = 10, toughness: int = 10) -> BeastState:
	return Fx.beast(Fx.species(types), 0, Fx.stats(100, strength, toughness))


func test_strength_toughness_ratio_scales_damage() -> void:
	var result := _calc.calculate(Fx.ability(&"a", [D.FIRE], 10.0), _beast([], 20), _beast())
	assert_eq(result.amount, 20)


func test_minimum_damage_is_one() -> void:
	var defender := _beast([Fx.creature_type(&"r", [], [D.FIRE])], 10, 100)
	var result := _calc.calculate(Fx.ability(&"a", [D.FIRE], 1.0), _beast([], 1), defender)
	assert_eq(result.amount, 1)


func test_damage_is_rounded_to_nearest() -> void:
	# 10 * 10 / 30 = 3.33 -> 3 ; 10 * 10 / 6 = 16.67 -> 17
	var weak := _calc.calculate(Fx.ability(&"a", [D.FIRE], 10.0), _beast(), _beast([], 10, 30))
	var strong := _calc.calculate(Fx.ability(&"a", [D.FIRE], 10.0), _beast(), _beast([], 10, 6))
	assert_eq(weak.amount, 3)
	assert_eq(strong.amount, 17)


func test_level_factor_of_the_attacker_scales_damage() -> void:
	var attacker := Fx.beast(Fx.species(), 0, Fx.stats(100, 10, 10, 2.0))
	var defender := Fx.beast(Fx.species(), 1, Fx.stats(100, 10, 10, 5.0))
	var result := _calc.calculate(Fx.ability(&"a", [D.FIRE], 10.0), attacker, defender)
	assert_eq(result.amount, 20, "only the attacker's level factor counts")


func test_other_stats_do_not_change_melee_damage() -> void:
	var values: Array[int] = []
	values.resize(Stat.Type.size())
	values.fill(200)
	values[Stat.Type.STRENGTH] = 10
	values[Stat.Type.TOUGHNESS] = 10
	var attacker := Fx.beast(Fx.species(), 0, StatBlock.new(128, values, 1.0))
	var result := _calc.calculate(Fx.ability(&"a", [D.FIRE], 10.0), attacker, _beast())
	assert_eq(result.amount, 10)
```

The old `test_attack_defense_ratio_scales_damage` is replaced by
`test_strength_toughness_ratio_scales_damage`. Remove the old one.

`tests/unit/combat/test_effect_rules.gd`, in `test_heal_amount_is_a_share_of_the_targets_max_hp`:

```gdscript
	var target := Fx.beast(Fx.species(), 0, Fx.stats(200))
```

`tests/unit/combat/test_validate_species.gd`. Replace `test_species_stats_must_be_positive` with:

```gdscript
func test_species_move_speed_must_be_positive() -> void:
	var s := Fx.species()
	s.move_speed = 0.0
	_assert_error(DataValidator.validate_species(s), "move_speed")
```

- [ ] **Step 3: Update the battle and UI tests**

`tests/battle/test_beast_actor.gd`. Replace `_spawn` and `test_setup_creates_runtime_state`, and add a
test for the computed path:

```gdscript
func _spawn(
	team: int = 0,
	at: Vector3 = Vector3.ZERO,
	species: BeastSpeciesData = null,
	stats: StatBlock = null,
) -> BeastActor:
	var actor: BeastActor = ACTOR_SCENE.instantiate()
	actor.setup(species if species else Fx.species(), team, stats)
	_arena.add_child(actor)
	actor.global_position = at
	return actor


func test_setup_creates_runtime_state() -> void:
	var species := Fx.species()
	var actor := _spawn(1, Vector3.ZERO, species, Fx.stats(120))
	assert_not_null(actor.state)
	assert_eq(actor.state.species, species)
	assert_eq(actor.state.team, 1)
	assert_eq(actor.state.hp, 120.0)


func test_setup_without_stats_computes_them_at_the_default_level() -> void:
	var species := Fx.species()
	species.base_hp = 130
	var config: StatConfig = load(BeastActor.STAT_CONFIG_PATH)
	var expected := StatBlock.compute(species, config.default_level, config)
	var actor := _spawn(0, Vector3.ZERO, species)
	assert_eq(actor.state.stats.level, config.default_level)
	assert_eq(actor.state.max_hp, float(expected.get_value(Stat.Type.HP)))
```

`tests/battle/test_beast_actor_hp_bar.gd`. Replace `_spawn` and the HP line of
`test_hp_bar_shows_hp_fraction`:

```gdscript
func _spawn(
	team: int = 0,
	at: Vector3 = Vector3.ZERO,
	species: BeastSpeciesData = null,
	stats: StatBlock = null,
) -> BeastActor:
	var actor: BeastActor = ACTOR_SCENE.instantiate()
	actor.setup(species if species else Fx.species(), team, stats)
	_world.add_child(actor)
	actor.position = at
	return actor
```

```gdscript
	var actor := _spawn(0, Vector3.ZERO, null, Fx.stats(80))
```

`tests/ui/test_battle_hud.gd`. Replace `_actor` and the two `Fx.species([], 10.0, 10.0, 80.0)` uses:

```gdscript
func _actor(team: int, species: BeastSpeciesData = null, stats: StatBlock = null) -> BeastActor:
	var actor: BeastActor = ACTOR_SCENE.instantiate()
	actor.setup(species if species else Fx.species(), team, stats)
	_world.add_child(actor)
	return actor
```

```gdscript
	var hud := _hud([_actor(0, null, Fx.stats(80))])
```

```gdscript
	var actor := _actor(0, null, Fx.stats(80))
```

`tests/battle/test_ability_effects.gd` and `tests/battle/test_ability_runner.gd`. In each `_spawn`,
change `actor.setup(species, team)` to:

```gdscript
	actor.setup(species, team, Fx.stats())
```

`tests/ui/test_team_select_screen.gd`, around line 300. This file has no `Fx`:

```gdscript
			beasts.append(BeastState.new(species, team, StatBlock.compute(species, 128, StatConfig.new())))
```

If the line exceeds 100 characters, split it:

```gdscript
			var stats := StatBlock.compute(species, 128, StatConfig.new())
			beasts.append(BeastState.new(species, team, stats))
```

- [ ] **Step 4: Run the changed tests to see them fail**

Run: `./scripts/test.ps1 -gselect=test_beast_state`
Expected: FAIL. `BeastState._init` takes 2 arguments, and `stats` does not exist.

- [ ] **Step 5: Implement `BeastState`**

In `core/combat/beast_state.gd`, add the variable after `var species: BeastSpeciesData` and the
`team` / `max_hp` / `hp` declarations (keep the public-variable block together):

```gdscript
## Computed battle stats (level, nine values, level factor).
var stats: StatBlock
```

Replace `_init`:

```gdscript
## [param stat_block]: the beast's battle stats, e.g. StatBlock.compute(species, level, config).
func _init(species_data: BeastSpeciesData, team_id: int, stat_block: StatBlock) -> void:
	species = species_data
	team = team_id
	stats = stat_block
	max_hp = stat_block.get_value(Stat.Type.HP)
	hp = max_hp
```

- [ ] **Step 6: Implement `DamageCalculator`**

In `core/combat/damage_calculator.gd`, replace the header formula comment:

```gdscript
## Computes damage of an ability hit (Combat model v2 spec §4.1):
##
##   raw = power * (attacker Strength / defender Toughness) * attacker level factor
##         * type_multiplier * attacker damage-dealt multiplier * defender damage-taken multiplier
##   amount = 0 if raw <= 0, else max(1, round(raw)); 0 and evaded if the defender is invulnerable
##
## Until attack categories exist, every hit uses Strength vs Toughness.
```

Replace the `raw` computation in `calculate`:

```gdscript
	var raw := (
		ability.power
		* _stat_ratio(attacker, defender)
		* attacker.stats.level_factor
		* result.type_multiplier
		* attacker.get_damage_dealt_multiplier()
		* defender.get_damage_taken_multiplier()
	)
```

Add at the end of the file:

```gdscript
static func _stat_ratio(attacker: BeastState, defender: BeastState) -> float:
	var attack := float(attacker.stats.get_value(Stat.Type.STRENGTH))
	return attack / defender.stats.get_value(Stat.Type.TOUGHNESS)
```

- [ ] **Step 7: Implement `BeastActor.setup`**

In `battle/beast_actor/beast_actor.gd`, add to the constants:

```gdscript
const STAT_CONFIG_PATH := "res://data/stat_config.tres"
```

Replace `setup`:

```gdscript
## [param stats] null = computed from the species' base values at StatConfig.default_level.
func setup(species: BeastSpeciesData, team: int, stats: StatBlock = null) -> void:
	if stats == null:
		var config := load(STAT_CONFIG_PATH) as StatConfig
		stats = StatBlock.compute(species, config.default_level, config)
	state = BeastState.new(species, team, stats)
```

- [ ] **Step 8: Remove the old stats**

In `core/combat/beast_species_data.gd`, delete `max_hp`, `attack` and `defense` from the `Stats`
group. The group keeps `move_speed` and `reflex`. Update the group's comment:

```gdscript
@export_group("Stats")
## Meters per second. Replaced by the Speed stat with attack categories (spec §3.4).
@export var move_speed: float = 4.0
## 0..1 — how well the beast dodges autonomously. Replaced by the Reflex stat (spec §3.5).
@export_range(0.0, 1.0) var reflex: float = 0.5
```

In `DataValidator.validate_species`, replace the loop
`for stat in ["max_hp", "attack", "defense", "move_speed"]:` and its body with:

```gdscript
	if species.move_speed <= 0.0:
		errors.append("%s: move_speed must be > 0" % label)
```

In every `data/species/*.tres` and in `data/dummy/training_dummy.tres`, delete the lines that start
with `max_hp = `, `attack = ` and `defense = ` in the `[resource]` section. Basic attacks have none of
these, so only the species lines go. Check that nothing remains:

Run (Bash): `grep -nE "^(max_hp|attack|defense) = " data/species/*.tres data/dummy/*.tres`
Expected: no output.

Search for leftover uses:

Run (Bash): `grep -rnE "species\.(max_hp|attack|defense)\b|\.attack / |Fx\.species\(\[[^]]*\], [0-9]" --include=*.gd core battle ui tests tools`
Expected: no output.

- [ ] **Step 9: Run all tests**

Run: `./scripts/test.ps1`
Expected: all tests pass. The count is the baseline plus the new tests.

If `test_ai_battle_smoke` times out, the computed stats make fights too long. Report the battle times
to the user and **do not** tune `damage_scale` silently. Tuning belongs to `feature/stat-balancing`.

- [ ] **Step 10: Lint and commit**

Run: `./scripts/lint.ps1`

```bash
git add -A core battle data tests
git commit -m "feat: beasts fight with level-based stats

Battle beasts get a StatBlock computed from their species' base values at
the default level. Damage uses Strength vs Toughness and the attacker's
level factor; max_hp, attack and defense leave the species data.

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 8: Spec note on the interim state

**Files:**
- Modify: `docs/superpowers/specs/2026-12-19-combat-model-v2-design.md` §9

- [ ] **Step 1: Update item 1 and item 5 of §9**

Replace item 1 with:

```markdown
1. `feature/stat-model`: `Stat`, `StatConfig`, `StatFormula`, `StatBlock`, base values for the 6 species
   and the dummy, stats and level in `BeastState` (every battle beast at `StatConfig.default_level`).
   Until item 2, every hit uses Strength vs Toughness; `move_speed` and `reflex` stay on the species.
```

Replace item 5 with:

```markdown
5. `feature/beast-level-ui`: `TeamMember.level` and the lineup plumbing, level selection and stat
   display in team select
```

- [ ] **Step 2: Commit**

```bash
git add docs/superpowers/specs/2026-12-19-combat-model-v2-design.md
git commit -m "docs: record the stat-model interim state in the spec

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 9: Verification

**Files:** none

- [ ] **Step 1: Full suite and lint**

Run: `./scripts/test.ps1`
Expected: all pass.
Run: `./scripts/lint.ps1`
Expected: no errors.

- [ ] **Step 2: Balance comparison**

Run: `./scripts/balance.ps1 -Runs 1`
Expected: a report. Compare the average battle duration and the timeouts with the Task 0 baseline.
Note both in the summary for the user. Large deviations are expected input for
`feature/stat-balancing` and are not fixed here.

- [ ] **Step 3: Manual check**

Run: `./scripts/editor.ps1`, start the game (F5) and fight a default battle.
Expected: HP bars show the new values (roughly 230–290 HP). Fights run and end. Nothing errors in the
output panel.

- [ ] **Step 4: Stop and report**

Summarize for the user what was done, the test count and the balance numbers (before and after).
Ask them to test. Do not merge.
