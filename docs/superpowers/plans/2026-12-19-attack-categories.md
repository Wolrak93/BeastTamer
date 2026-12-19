# Attack Categories Implementation Plan (Cycle 3.1, item 2)

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Every damaging ability has a category (melee, ranged or mental) that picks the stat pair for its
damage. Speed sets move speed and cooldown tempo, and Reflex sets the dodge chance. The old species
fields `move_speed` and `reflex` disappear.

**Architecture:**
- `AbilityData` gets a `Category` enum and field. `DamageCalculator` maps each category to its
  attack and defence stat.
- `StatFormula` gets the Speed and Reflex formulas, with constants in `StatConfig`.
- `StatBlock` precomputes three values per beast: move speed, cooldown factor and dodge reference.
  Battle code therefore never needs the config.
- Cooldowns are multiplied by the cooldown factor.
- A telegraphed threat carries its caster's dodge reference. The defender's brain compares its Reflex
  with that reference.

**Tech Stack:** Godot 4.8 / GDScript, GUT 9.7.1, gdtoolkit.

**Spec:** `docs/superpowers/specs/2026-12-19-combat-model-v2-design.md` §2, §3.4, §3.5, §4.1, §5.1,
§8, §9 item 2.

---

## Conventions for every task

- Branch: `feature/attack-categories`, created from `development` in Task 0.
- Tests from the project root (PowerShell, or `powershell -NoProfile -File ...` from Bash):
  - one script: `./scripts/test.ps1 -gselect=<script name>`
  - all: `./scripts/test.ps1` (runs `--import` first; commit new `.gd.uid` files)
  - Run tests in the foreground with a long timeout. Never leave Godot processes running.
- Lint: `./scripts/lint.ps1` (`-Fix` auto-formats). Limits: line length 100, at most 20 public methods
  per file (test functions and `before_each` count), at most 6 returns per function, member order
  (signals, enums, consts, static vars, exports, public vars, private vars, onready vars, functions).
  If a test file would exceed 20 public methods, move the new tests into a new file next to it, named
  after the topic, and say so in the report.
- TDD: run every new test and watch it fail before you write the production code.
- LF line endings, tabs, UTF-8. Several files contain non-ASCII characters ("–", "§", "—", "·", "×"),
  so read and write them as UTF-8.
- Commit messages end with `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`. No push, no merge.
- GDScript: a name that a parent class already declares cannot be redeclared. For example,
  `RefCounted.reference()` forced `StatFormula.reference_stat`.

## Design decisions (made while planning)

- **`Category.NONE` is the default (0).** Godot does not write default values into `.tres` files.
  With NONE as the default, every damaging ability must store its category explicitly, and the
  validator can tell when one is missing. Numbers: NONE 0, MELEE 1, RANGED 2, MENTAL 3.
- **An uncategorised damaging ability counts as melee in `DamageCalculator`.** Such an ability is
  invalid data, and `DataValidator` rejects it. The fallback only keeps hand-built test abilities from
  crashing. `Fx.ability()` sets MELEE.
- **Dodge reference instead of the attacker's level (deviation from spec §3.5 and §8.2).** The spec
  says a threat carries `source_level`, and the brain computes `reference(L_attacker)`. That would
  require the brain to have a `StatConfig`. Instead, `StatBlock.dodge_reference` holds
  `StatFormula.reference_stat(level)` of its beast, and the threat carries that number as
  `source_dodge_reference`. The result is the same, and core never needs the config at battle time.
  Task 10 updates the spec.
- **`StatBlock` precomputes `move_speed`, `cooldown_factor` and `dodge_reference`** in `compute()`,
  like `level_factor`. Its constructor takes them explicitly. Tests build blocks through `Fx.stats()`
  with neutral values: 4 m/s (the old fixture speed), cooldown factor 1, dodge reference 10 (= every
  test stat).
- **Calibrated `StatConfig` speed defaults.** These reproduce today's move speeds roughly at level 128:
  - `base_move_speed` 4.4, `move_exponent` 0.8, clamp 2.5–6.5 m/s
  - `cooldown_exponent` 0.5, clamp 0.8–1.2

  | Species | Speed base | Speed | m/s (today) | cooldown factor |
  |---|---|---|---|---|
  | Felsbrecher | 60 | 72 | 3.09 (3.2) | 1.20 |
  | Gezeitenschlund, Dornranke | 80 | 92 | 3.76 (4.0) | 1.10 |
  | Glutschwinge | 90 | 102 | 4.08 (4.5) | 1.05 |
  | Funkenwerk | 100 | 112 | 4.40 (4.2) | 1.00 |
  | Aschmotte | 115 | 127 | 4.86 (5.0) | 0.94 |

  Fine-tuning belongs to `feature/stat-balancing`.
- **Water conversion and new abilities are not part of this branch** (item 4). Their categories come
  with them.

## File map

| File | Change |
|---|---|
| `core/combat/ability_data.gd` | `Category` enum, `category` field |
| `data/abilities/*.tres`, basic attacks in `data/species/*.tres` | `category = N` on every damaging ability |
| `core/combat/data_validator.gd` | category rules; StatConfig speed values; drop species `move_speed`/`reflex` checks |
| `core/combat/damage_calculator.gd` | stat pair by category |
| `core/combat/ability_info.gd` | names the category |
| `core/stats/stat_config.gd` | speed constants |
| `core/stats/stat_formula.gd` | `move_speed`, `cooldown_factor`, `dodge_chance` |
| `core/stats/stat_block.gd` | `move_speed`, `cooldown_factor`, `dodge_reference` |
| `core/combat/ability_rules.gd`, `core/combat/combat_rules.gd` | cooldown × cooldown factor |
| `core/ai/perception.gd` (`ThreatView`) | `source_dodge_reference` |
| `core/ai/beast_brain.gd` | dodge chance from Reflex |
| `battle/abilities/ability_runner.gd` | threats carry the caster's dodge reference |
| `battle/beast_actor/beast_actor.gd` | move speed from stats |
| `core/combat/beast_species_data.gd`, species and dummy data | remove `move_speed`, `reflex` |
| `tests/helpers/fixtures.gd` | category in `ability()`, `stats(..., others)`, `stats_with_cooldown_factor()`, reflex in `beast_with_reach()` |

---

### Task 0: Branch and baseline

- [ ] **Step 1: Create the branch**

```bash
git checkout development
git checkout -b feature/attack-categories
```

- [ ] **Step 2: Baseline**

Run: `./scripts/test.ps1`
Expected: 706 tests pass.

The balance baseline is already known from `feature/stat-model`: 90 battles, 0 timeouts, average
duration 26.7 s (6.7–111.0). Win rates:

| Species | Win % |
|---|---|
| Felsbrecher | 71.7 |
| Gezeitenschlund | 70.0 |
| Glutschwinge | 50.0 |
| Funkenwerk | 50.0 |
| Dornranke | 33.3 |
| Aschmotte | 25.0 |

---

### Task 1: `Category` on `AbilityData`

**Files:**
- Modify: `core/combat/ability_data.gd`, `tests/helpers/fixtures.gd`
- Test: `tests/unit/combat/test_ability_category.gd` (new)

- [ ] **Step 1: Write the failing test**

`tests/unit/combat/test_ability_category.gd`:

```gdscript
extends GutTest
## Tests for AbilityData.Category (Combat model v2 spec §5.1).

const Fx = preload("res://tests/helpers/fixtures.gd")
const Category = AbilityData.Category


func test_categories_in_data_order() -> void:
	assert_eq(Category.NONE, 0)
	assert_eq(Category.MELEE, 1)
	assert_eq(Category.RANGED, 2)
	assert_eq(Category.MENTAL, 3)


func test_new_ability_has_no_category() -> void:
	assert_eq(AbilityData.new().category, Category.NONE)


func test_fixture_ability_is_melee() -> void:
	assert_eq(Fx.ability().category, Category.MELEE)
```

- [ ] **Step 2: Run the test to see it fail**

Run: `./scripts/test.ps1 -gselect=test_ability_category`
Expected: FAIL. `Category` does not exist.

- [ ] **Step 3: Implement**

In `core/combat/ability_data.gd`, add after the `Effect` enum:

```gdscript
## Which attack and defence stats a damaging ability uses (Combat model v2 spec §2, §5.1).
## New values are appended at the end: data files store the category as a number.
enum Category {
	NONE,  ## non-damaging abilities
	MELEE,  ## Strength vs Toughness
	RANGED,  ## Precision vs Agility
	MENTAL,  ## Willpower vs Resolve
}
```

Add directly after `@export var damage_types ...`:

```gdscript
## Required for damaging abilities; ignored by non-damaging ones.
@export var category: Category = Category.NONE
```

In `tests/helpers/fixtures.gd`, in `ability(...)`, add after `a.power = power`:

```gdscript
	a.category = AbilityData.Category.MELEE
```

- [ ] **Step 4: Run the tests to see them pass**

Run: `./scripts/test.ps1 -gselect=test_ability_category`
Expected: PASS (3 tests).

- [ ] **Step 5: Lint and commit**

```bash
git add core/combat/ability_data.gd tests/helpers/fixtures.gd tests/unit/combat/test_ability_category.gd tests/unit/combat/test_ability_category.gd.uid
git commit -m "feat: attack category on abilities

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 2: Categories in the data

**Files:**
- Modify: the 28 damaging files in `data/abilities/`, the basic attack of each of the 6
  `data/species/*.tres`
- Test: `tests/unit/data/test_game_data.gd`

- [ ] **Step 1: Write the failing test**

In `tests/unit/data/test_game_data.gd`, add this const below the existing consts at the top of the file:

```gdscript
## Combat model v2 spec §5.1: category of every damaging ability (1 melee, 2 ranged, 3 mental).
const CATEGORIES := {
	&"acid_bite": 1,
	&"arc_bolt": 2,
	&"boulder_toss": 2,
	&"bramble_snare": 2,
	&"caustic_seed": 2,
	&"chill_touch": 1,
	&"chilling_mist": 2,
	&"crushing_pressure": 1,
	&"dash": 1,
	&"fire_breath": 2,
	&"flame_blade": 1,
	&"frost_wave": 2,
	&"necrotic_dust": 2,
	&"numbing_sting": 1,
	&"quake": 1,
	&"repulsor_pulse": 2,
	&"rock_smash": 1,
	&"shock_field": 2,
	&"shoulder_charge": 1,
	&"sonic_screech": 2,
	&"spore_cloud": 2,
	&"tail_slam": 1,
	&"thorn_volley": 2,
	&"thunder_roar": 3,
	&"tidal_slam": 1,
	&"water_jet": 2,
	&"wing_gust": 2,
	&"withering_curse": 3,
	&"aschmotte_basic": 1,
	&"dornranke_basic": 2,
	&"felsbrecher_basic": 1,
	&"funkenwerk_basic": 2,
	&"gezeitenschlund_basic": 1,
	&"glutschwinge_basic": 1,
}
```

Append the test:

```gdscript
func test_damaging_abilities_have_their_category() -> void:
	var damaging: Array[AbilityData] = []
	for ability: AbilityData in _load_all("res://data/abilities"):
		if ability.is_damaging():
			damaging.append(ability)
	for species: BeastSpeciesData in _load_all("res://data/species"):
		damaging.append(species.basic_attack)
	assert_eq(damaging.size(), CATEGORIES.size())
	for ability in damaging:
		assert_true(CATEGORIES.has(ability.id), "%s has no expected category" % ability.id)
		if CATEGORIES.has(ability.id):
			assert_eq(int(ability.category), CATEGORIES[ability.id], str(ability.id))
```

- [ ] **Step 2: Run the test to see it fail**

Run: `./scripts/test.ps1 -gselect=test_game_data`
Expected: `test_damaging_abilities_have_their_category` FAILS, because every category is 0.

- [ ] **Step 3: Add the categories**

In each file below, add one line `category = N` directly after its `damage_types = ...` line. For the
species, this is the `damage_types` line inside the basic attack's `[sub_resource]`, which is the only
`damage_types` line in a species file. Change nothing else.

- `category = 1` (melee): `acid_bite`, `chill_touch`, `crushing_pressure`, `dash`, `flame_blade`,
  `numbing_sting`, `quake`, `rock_smash`, `shoulder_charge`, `tail_slam`, `tidal_slam`; species
  `aschmotte`, `felsbrecher`, `gezeitenschlund`, `glutschwinge`
- `category = 2` (ranged): `arc_bolt`, `boulder_toss`, `bramble_snare`, `caustic_seed`,
  `chilling_mist`, `fire_breath`, `frost_wave`, `necrotic_dust`, `repulsor_pulse`, `shock_field`,
  `sonic_screech`, `spore_cloud`, `thorn_volley`, `water_jet`, `wing_gust`; species `dornranke`,
  `funkenwerk`
- `category = 3` (mental): `thunder_roar`, `withering_curse`

The non-damaging abilities get no line: `cauterize`, `overcharge`, `rallying_stomp`, `root_grip`,
`sap_mend`, `self_repair`, `shell_guard`, `taunt`.

Check (Bash): `grep -L "^category = " $(grep -l "^damage_types" data/abilities/*.tres) data/species/*.tres`
Expected: no output.

- [ ] **Step 4: Run the test to see it pass**

Run: `./scripts/test.ps1 -gselect=test_game_data`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add data tests/unit/data/test_game_data.gd
git commit -m "feat: categories for all damaging abilities

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 3: Category validation

**Files:**
- Modify: `core/combat/data_validator.gd`
- Test: `tests/unit/combat/test_ability_category.gd`

- [ ] **Step 1: Write the failing tests**

Append to `tests/unit/combat/test_ability_category.gd`:

```gdscript
func _assert_error(errors: Array[String], fragment: String) -> void:
	var found := errors.any(func(e: String) -> bool: return e.containsn(fragment))
	assert_true(found, "expected an error containing '%s', got %s" % [fragment, errors])


func test_damaging_ability_needs_a_category() -> void:
	var a := Fx.ability()
	a.category = Category.NONE
	_assert_error(DataValidator.validate_ability(a), "category")


func test_non_damaging_ability_needs_no_category() -> void:
	var a := Fx.ability(&"taunt", [], 0.0)
	a.category = Category.NONE
	assert_eq(DataValidator.validate_ability(a), [] as Array[String])


func test_projectile_is_never_melee() -> void:
	var a := Fx.ability()
	a.shape = AbilityData.Shape.PROJECTILE
	a.projectile_speed = 10.0
	_assert_error(DataValidator.validate_ability(a), "projectile")
	a.category = Category.RANGED
	assert_eq(DataValidator.validate_ability(a), [] as Array[String])


func test_damaging_dash_is_always_melee() -> void:
	var a := Fx.ability()
	a.shape = AbilityData.Shape.DASH
	a.category = Category.MENTAL
	_assert_error(DataValidator.validate_ability(a), "dash")
	a.category = Category.MELEE
	assert_eq(DataValidator.validate_ability(a), [] as Array[String])
```

Move `_assert_error` above the first test function if lint requires it. Private helpers may sit
anywhere among the functions.

- [ ] **Step 2: Run the tests to see them fail**

Run: `./scripts/test.ps1 -gselect=test_ability_category`
Expected: the new tests FAIL, except `test_non_damaging_ability_needs_no_category`.

- [ ] **Step 3: Implement**

In `core/combat/data_validator.gd`, add to the consts at the top:

```gdscript
const Category = AbilityData.Category
```

In `validate_ability`, directly after the `_has_duplicates(ability.damage_types)` check, add:

```gdscript
	if ability.is_damaging():
		errors.append_array(_validate_category(ability, label))
```

Add the private helper next to `_validate_effect_values`:

```gdscript
## Combat model v2 spec §5.1: a damaging ability needs a category; a projectile is never
## melee, a damaging dash always is.
static func _validate_category(ability: AbilityData, label: String) -> Array[String]:
	var errors: Array[String] = []
	if ability.category == Category.NONE:
		errors.append("%s: damaging ability needs a category" % label)
	elif ability.shape == Shape.PROJECTILE and ability.category == Category.MELEE:
		errors.append("%s: a projectile cannot be a melee attack" % label)
	elif ability.shape == Shape.DASH and ability.category != Category.MELEE:
		errors.append("%s: a damaging dash must be a melee attack" % label)
	return errors
```

- [ ] **Step 4: Run the tests to see them pass**

Run: `./scripts/test.ps1 -gselect=test_ability_category`, then `-gselect=test_validate_ability`,
then `-gselect=test_game_data`
Expected: all pass.

- [ ] **Step 5: Lint and commit**

```bash
git add core/combat/data_validator.gd tests/unit/combat/test_ability_category.gd
git commit -m "feat: validate attack categories

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 4: Damage uses the category's stat pair

**Files:**
- Modify: `core/combat/damage_calculator.gd`, `tests/helpers/fixtures.gd`
- Test: `tests/unit/combat/test_damage_calculator.gd`

- [ ] **Step 1: Extend `Fx.stats`**

In `tests/helpers/fixtures.gd`, replace `stats(...)` with:

```gdscript
## Explicit battle stats: HP [param hp], Strength [param strength], Toughness [param toughness],
## every other stat 10, level 128 and level factor [param level_factor]. [param others] maps
## further Stat.Type values to values and wins over the other arguments. With the defaults a
## neutral hit deals exactly its power.
static func stats(
	hp: int = 100,
	strength: int = 10,
	toughness: int = 10,
	level_factor: float = 1.0,
	others: Dictionary = {},
) -> StatBlock:
	var values: Array[int] = []
	values.resize(Stat.Type.size())
	values.fill(10)
	values[Stat.Type.HP] = hp
	values[Stat.Type.STRENGTH] = strength
	values[Stat.Type.TOUGHNESS] = toughness
	for stat: int in others:
		values[stat] = others[stat]
	return StatBlock.new(128, values, level_factor)
```

- [ ] **Step 2: Write the failing tests**

Append to `tests/unit/combat/test_damage_calculator.gd`:

```gdscript
func test_category_picks_the_stat_pair() -> void:
	var cases := [
		[AbilityData.Category.MELEE, Stat.Type.STRENGTH, Stat.Type.TOUGHNESS],
		[AbilityData.Category.RANGED, Stat.Type.PRECISION, Stat.Type.AGILITY],
		[AbilityData.Category.MENTAL, Stat.Type.WILLPOWER, Stat.Type.RESOLVE],
	]
	for case: Array in cases:
		var ability := Fx.ability(&"a", [D.FIRE], 10.0)
		ability.category = case[0]
		var attacker := Fx.beast(Fx.species(), 0, Fx.stats(100, 10, 10, 1.0, {case[1]: 30}))
		var defender := Fx.beast(Fx.species(), 1, Fx.stats(100, 10, 10, 1.0, {case[2]: 15}))
		assert_eq(_calc.calculate(ability, attacker, defender).amount, 20, str(case[0]))


func test_stats_of_other_categories_do_not_count() -> void:
	var ability := Fx.ability(&"a", [D.FIRE], 10.0)
	ability.category = AbilityData.Category.RANGED
	var others := {Stat.Type.WILLPOWER: 50, Stat.Type.RESOLVE: 50}
	var attacker := Fx.beast(Fx.species(), 0, Fx.stats(100, 50, 10, 1.0, others))
	var defender := Fx.beast(Fx.species(), 1, Fx.stats(100, 10, 50, 1.0, others))
	assert_eq(_calc.calculate(ability, attacker, defender).amount, 10)
```

- [ ] **Step 3: Run the tests to see them fail**

Run: `./scripts/test.ps1 -gselect=test_damage_calculator`
Expected: `test_category_picks_the_stat_pair` FAILS for RANGED and MENTAL, and
`test_stats_of_other_categories_do_not_count` FAILS.

- [ ] **Step 4: Implement**

In `core/combat/damage_calculator.gd`, replace the header formula comment:

```gdscript
## Computes damage of an ability hit (Combat model v2 spec §4.1):
##
##   raw = power * (attacker attack stat / defender defence stat of the ability's category)
##         * attacker level factor * type_multiplier
##         * attacker damage-dealt multiplier * defender damage-taken multiplier
##   amount = 0 if raw <= 0, else max(1, round(raw)); 0 and evaded if the defender is invulnerable
```

Add a const after the `Result` class:

```gdscript
## Attack and defence stat of each category (Combat model v2 spec §2).
const STAT_PAIRS := {
	AbilityData.Category.MELEE: [Stat.Type.STRENGTH, Stat.Type.TOUGHNESS],
	AbilityData.Category.RANGED: [Stat.Type.PRECISION, Stat.Type.AGILITY],
	AbilityData.Category.MENTAL: [Stat.Type.WILLPOWER, Stat.Type.RESOLVE],
}
```

If gdlint's member order rejects a const after the inner class, put it before `class Result:` instead.

In `calculate`, change `_stat_ratio(attacker, defender)` to `_stat_ratio(ability, attacker, defender)`.
Replace `_stat_ratio`:

```gdscript
## An uncategorised damaging ability is invalid data (DataValidator); it counts as melee.
static func _stat_ratio(ability: AbilityData, attacker: BeastState, defender: BeastState) -> float:
	var pair: Array = STAT_PAIRS.get(ability.category, STAT_PAIRS[AbilityData.Category.MELEE])
	var attack := float(attacker.stats.get_value(pair[0]))
	return attack / defender.stats.get_value(pair[1])
```

- [ ] **Step 5: Run the tests to see them pass**

Run: `./scripts/test.ps1 -gselect=test_damage_calculator`
Expected: PASS (16 tests).

- [ ] **Step 6: Lint and commit**

```bash
git add core/combat/damage_calculator.gd tests/helpers/fixtures.gd tests/unit/combat/test_damage_calculator.gd
git commit -m "feat: damage uses the stat pair of the attack category

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 5: The info box names the category

**Files:**
- Modify: `core/combat/ability_info.gd`
- Test: `tests/unit/combat/test_ability_info.gd`

- [ ] **Step 1: Update and add tests**

In `test_describe_lists_name_types_shape_and_numbers`, change the expected string to:

```gdscript
		"Flame Jab\nFire + Slashing · Melee\nCone 6 m, 60°\nPower 30 · Cooldown 8 s · Wind-up 0.6 s"
```

If the line exceeds 100 characters, split it with `+` inside parentheses, as the second test does.

Append:

```gdscript
func test_describe_names_the_category() -> void:
	var ability := _ability(A.Shape.SINGLE)
	var cases := [
		[A.Category.MELEE, "Melee"], [A.Category.RANGED, "Ranged"], [A.Category.MENTAL, "Mental"]
	]
	for case: Array in cases:
		ability.category = case[0]
		var expected := "\nFire + Slashing · %s\n" % case[1]
		assert_string_contains(AbilityInfo.describe(ability, 0.95), expected)
```

`test_describe_instant_non_damaging_ability` stays as it is ("No damage", no category).

- [ ] **Step 2: Run the tests to see them fail**

Run: `./scripts/test.ps1 -gselect=test_ability_info`
Expected: the two tests above FAIL.

- [ ] **Step 3: Implement**

In `core/combat/ability_info.gd`, add a const below the class doc comment:

```gdscript
const _CATEGORY_NAMES := {
	AbilityData.Category.MELEE: "Melee",
	AbilityData.Category.RANGED: "Ranged",
	AbilityData.Category.MENTAL: "Mental",
}
```

Replace `_damage_types`:

```gdscript
## "Fire + Slashing · Melee"; "No damage" for abilities without damage.
static func _damage_types(ability: AbilityData) -> String:
	if ability.damage_types.is_empty():
		return "No damage"
	var names := PackedStringArray()
	for damage_type in ability.damage_types:
		names.append(DamageType.display_name(damage_type))
	var types := " + ".join(names)
	if not _CATEGORY_NAMES.has(ability.category):
		return types
	return "%s · %s" % [types, _CATEGORY_NAMES[ability.category]]
```

Update the doc comment of `describe` from "Name, damage types, shape ..." to
"Name, damage types and category, shape ...".

- [ ] **Step 4: Run the tests to see them pass**

Run: `./scripts/test.ps1 -gselect=test_ability_info`, then `-gselect=test_loadout_panel`
Expected: PASS.

- [ ] **Step 5: Lint and commit**

```bash
git add core/combat/ability_info.gd tests/unit/combat/test_ability_info.gd
git commit -m "feat: ability info names the attack category

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 6: Speed and Reflex formulas

**Files:**
- Modify: `core/stats/stat_config.gd`, `core/stats/stat_formula.gd`, `core/combat/data_validator.gd`
- Test: `tests/unit/stats/test_stat_formula.gd`, `tests/unit/stats/test_validate_stat_config.gd`

Expected values (default config, level 128, reference stat 112):
- `move_speed(112)` = 4.4
- `move_speed(72)` = 4.4 · (72/112)^0.8 = **3.0900** (±0.001)
- `move_speed(5)` clamps to 2.5; `move_speed(609)` clamps to 6.5
- `cooldown_factor(112)` = 1.0
- `cooldown_factor(92)` = (92/112)^-0.5 = **1.1034**; `cooldown_factor(127)` = **0.9391**
- `cooldown_factor(72)` clamps to 1.2; `cooldown_factor(609)` clamps to 0.8
- `dodge_chance(10, 10)` = 0.5; `dodge_chance(30, 10)` = 0.75

- [ ] **Step 1: Write the failing tests**

Append to `tests/unit/stats/test_stat_formula.gd`:

```gdscript
func test_move_speed_of_an_average_beast_is_the_base() -> void:
	assert_almost_eq(StatFormula.move_speed(112, 128, _config), 4.4, 0.0001)


func test_move_speed_follows_the_speed_ratio() -> void:
	assert_almost_eq(StatFormula.move_speed(72, 128, _config), 3.0900, 0.001)


func test_move_speed_is_clamped() -> void:
	assert_almost_eq(StatFormula.move_speed(5, 128, _config), 2.5, 0.0001)
	assert_almost_eq(StatFormula.move_speed(609, 128, _config), 6.5, 0.0001)


func test_move_speed_compares_with_the_own_level() -> void:
	for level in [1, 64, 256]:
		var average := StatFormula.reference_stat(level, _config)
		assert_almost_eq(StatFormula.move_speed(average, level, _config), 4.4, 0.0001, str(level))


func test_cooldown_factor_follows_the_speed_ratio_within_bounds() -> void:
	assert_almost_eq(StatFormula.cooldown_factor(112, 128, _config), 1.0, 0.0001)
	assert_almost_eq(StatFormula.cooldown_factor(92, 128, _config), 1.1034, 0.0005)
	assert_almost_eq(StatFormula.cooldown_factor(127, 128, _config), 0.9391, 0.0005)
	assert_almost_eq(StatFormula.cooldown_factor(72, 128, _config), 1.2, 0.0001)
	assert_almost_eq(StatFormula.cooldown_factor(609, 128, _config), 0.8, 0.0001)


func test_dodge_chance_compares_reflex_with_the_attacker_reference() -> void:
	assert_almost_eq(StatFormula.dodge_chance(10, 10), 0.5, 0.0001)
	assert_almost_eq(StatFormula.dodge_chance(30, 10), 0.75, 0.0001)
	assert_lt(StatFormula.dodge_chance(1, 1000000), 0.0001)
```

Append to `tests/unit/stats/test_validate_stat_config.gd`:

```gdscript
func test_speed_defaults_match_the_plan() -> void:
	var config := StatConfig.new()
	assert_almost_eq(config.base_move_speed, 4.4, 0.0001)
	assert_almost_eq(config.move_exponent, 0.8, 0.0001)
	assert_almost_eq(config.move_min, 2.5, 0.0001)
	assert_almost_eq(config.move_max, 6.5, 0.0001)
	assert_almost_eq(config.cooldown_exponent, 0.5, 0.0001)
	assert_almost_eq(config.cooldown_min, 0.8, 0.0001)
	assert_almost_eq(config.cooldown_max, 1.2, 0.0001)


func test_move_values_must_make_sense() -> void:
	assert_eq(_errors("base_move_speed", 0.0).size(), 1)
	assert_eq(_errors("move_exponent", -0.1).size(), 1)
	assert_eq(_errors("move_min", 0.0).size(), 1)
	assert_eq(_errors("move_min", 7.0).size(), 1, "min above max")


func test_cooldown_values_must_make_sense() -> void:
	assert_eq(_errors("cooldown_exponent", -0.1).size(), 1)
	assert_eq(_errors("cooldown_min", 0.0).size(), 1)
	assert_eq(_errors("cooldown_min", 1.3).size(), 1, "min above max")
```

- [ ] **Step 2: Run the tests to see them fail**

Run: `./scripts/test.ps1 -gselect=test_stat_formula`
Expected: the script fails to parse, because the functions are missing.

- [ ] **Step 3: Implement `StatConfig`**

Append to `core/stats/stat_config.gd`:

```gdscript

@export_group("Speed")
## Move speed (m/s) of a beast whose Speed equals the reference for its level (spec §3.4).
@export var base_move_speed: float = 4.4
## move speed = base_move_speed * (Speed / reference) ^ move_exponent, clamped.
@export var move_exponent: float = 0.8
@export var move_min: float = 2.5
@export var move_max: float = 6.5
## cooldown factor = 1 / (Speed / reference) ^ cooldown_exponent, clamped.
@export var cooldown_exponent: float = 0.5
@export var cooldown_min: float = 0.8
@export var cooldown_max: float = 1.2
```

- [ ] **Step 4: Implement the validation**

In `DataValidator.validate_stat_config`, add before `return errors`:

```gdscript
	if config.base_move_speed <= 0.0:
		errors.append("StatConfig: base_move_speed must be > 0")
	if config.move_exponent < 0.0:
		errors.append("StatConfig: move_exponent must not be negative")
	if config.move_min <= 0.0 or config.move_min > config.move_max:
		errors.append("StatConfig: need 0 < move_min <= move_max")
	if config.cooldown_exponent < 0.0:
		errors.append("StatConfig: cooldown_exponent must not be negative")
	if config.cooldown_min <= 0.0 or config.cooldown_min > config.cooldown_max:
		errors.append("StatConfig: need 0 < cooldown_min <= cooldown_max")
```

- [ ] **Step 5: Implement `StatFormula`**

In `core/stats/stat_formula.gd`, extend the header comment block with:

```gdscript
##   move_speed      = clamp(base_move_speed * ratio ^ move_exponent, move_min, move_max)
##   cooldown_factor = clamp(1 / ratio ^ cooldown_exponent, cooldown_min, cooldown_max)
##     with ratio = Speed / reference_stat(own level)
##   dodge_chance    = Reflex / (Reflex + attacker's reference_stat), before stance and cap
```

Add after `level_factor`:

```gdscript
## Move speed in m/s for [param speed] at [param level]. Speed is judged against the
## reference of the beast's own level, so a higher level alone does not make it faster.
static func move_speed(speed: int, level: int, config: StatConfig) -> float:
	var scaled := config.base_move_speed * pow(_speed_ratio(speed, level, config), config.move_exponent)
	return clampf(scaled, config.move_min, config.move_max)


## Multiplier for every cooldown of a beast with [param speed] at [param level].
static func cooldown_factor(speed: int, level: int, config: StatConfig) -> float:
	var factor := 1.0 / pow(_speed_ratio(speed, level, config), config.cooldown_exponent)
	return clampf(factor, config.cooldown_min, config.cooldown_max)


## Chance to dodge a telegraphed attack, before the stance multiplier and the cap:
## [param reflex] against the attacker's reference stat ([member StatBlock.dodge_reference]).
static func dodge_chance(reflex: int, attacker_reference: int) -> float:
	return float(reflex) / (reflex + attacker_reference)
```

Add next to `_scaled`:

```gdscript
static func _speed_ratio(speed: int, level: int, config: StatConfig) -> float:
	return float(speed) / reference_stat(level, config)
```

Wrap the `move_speed` line at 100 characters if needed. For example, compute
`var ratio := _speed_ratio(...)` first.

- [ ] **Step 6: Run the tests to see them pass**

Run: `./scripts/test.ps1 -gselect=test_stat_formula`, then `-gselect=test_validate_stat_config`,
then `-gselect=test_game_data`
Expected: PASS.

- [ ] **Step 7: Lint and commit**

```bash
git add core/stats/stat_config.gd core/stats/stat_formula.gd core/combat/data_validator.gd tests/unit/stats/test_stat_formula.gd tests/unit/stats/test_validate_stat_config.gd
git commit -m "feat: speed and reflex formulas

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 7: `StatBlock` precomputes move speed, cooldown factor and dodge reference

**Files:**
- Modify: `core/stats/stat_block.gd`, `tests/helpers/fixtures.gd`
- Test: `tests/unit/stats/test_stat_block.gd`, `tests/unit/combat/test_damage_calculator.gd`

- [ ] **Step 1: Update and add tests**

In `tests/unit/stats/test_stat_block.gd`, replace the first two tests and add two new ones:

```gdscript
func test_holds_given_values() -> void:
	var values := _values(10)
	values[Stat.Type.REFLEX] = 42
	var block := StatBlock.new(50, values, 1.5, 3.0, 0.9, 77)
	assert_eq(block.level, 50)
	assert_eq(block.level_factor, 1.5)
	assert_eq(block.move_speed, 3.0)
	assert_eq(block.cooldown_factor, 0.9)
	assert_eq(block.dodge_reference, 77)
	assert_eq(block.get_value(Stat.Type.REFLEX), 42)
	assert_eq(block.get_value(Stat.Type.HP), 10)


func test_keeps_its_own_copy_of_the_values() -> void:
	var values := _values(10)
	var block := StatBlock.new(1, values, 1.0, 4.0, 1.0, 10)
	values[Stat.Type.HP] = 99
	assert_eq(block.get_value(Stat.Type.HP), 10)


func test_compute_derives_speed_values_and_dodge_reference() -> void:
	var config := StatConfig.new()
	var block := StatBlock.compute(BeastSpeciesData.new(), 128, config)
	assert_almost_eq(block.move_speed, 4.4, 0.0001)
	assert_almost_eq(block.cooldown_factor, 1.0, 0.0001)
	assert_eq(block.dodge_reference, 112)


func test_compute_uses_the_species_speed() -> void:
	var species := BeastSpeciesData.new()
	species.base_speed = 60
	var block := StatBlock.compute(species, 128, StatConfig.new())
	assert_almost_eq(block.move_speed, 3.0900, 0.001)
	assert_almost_eq(block.cooldown_factor, 1.2, 0.0001)
```

In `tests/unit/combat/test_damage_calculator.gd`, in `test_other_stats_do_not_change_melee_damage`,
change `StatBlock.new(128, values, 1.0)` to `StatBlock.new(128, values, 1.0, 4.0, 1.0, 10)`.

- [ ] **Step 2: Run the tests to see them fail**

Run: `./scripts/test.ps1 -gselect=test_stat_block`
Expected: FAIL. The constructor takes 3 arguments.

- [ ] **Step 3: Implement**

In `core/stats/stat_block.gd`, add after `level_factor`:

```gdscript
## Meters per second from Speed (StatFormula.move_speed).
var move_speed: float
## Multiplies every cooldown this beast starts (StatFormula.cooldown_factor).
var cooldown_factor: float
## The reference stat of this beast's level: a defender whose Reflex equals it dodges this
## beast's telegraphed attacks half of the time before stance (Combat model v2 spec §3.5).
var dodge_reference: int
```

Replace `_init` and `compute`:

```gdscript
## [param values]: one value per Stat.Type, in Stat.Type order. The other arguments are the
## precomputed values of [method compute].
func _init(
	beast_level: int,
	values: Array[int],
	factor: float,
	move: float,
	cooldown: float,
	reference: int,
) -> void:
	assert(values.size() == Stat.Type.size(), "StatBlock needs one value per stat")
	assert(values.all(func(v: int) -> bool: return v >= 1), "StatBlock values must be >= 1")
	level = beast_level
	_values = values.duplicate()
	level_factor = factor
	move_speed = move
	cooldown_factor = cooldown
	dodge_reference = reference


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
	var speed := values[Stat.Type.SPEED]
	return StatBlock.new(
		beast_level,
		values,
		StatFormula.level_factor(beast_level, config),
		StatFormula.move_speed(speed, beast_level, config),
		StatFormula.cooldown_factor(speed, beast_level, config),
		StatFormula.reference_stat(beast_level, config),
	)
```

Keep the existing asserts and `get_value` as they are. Merge carefully: the current file already has
the `values.all` assert.

In `tests/helpers/fixtures.gd`, add consts at the top (below `const D = ...`):

```gdscript
## Every non-HP stat of Fx.stats(), and its dodge reference: a neutral matchup.
const NEUTRAL_STAT := 10
## Move speed of Fx.stats() beasts (m/s).
const MOVE_SPEED := 4.0
```

In `stats(...)`, use `values.fill(NEUTRAL_STAT)`, and change the return to:

```gdscript
	return StatBlock.new(128, values, level_factor, MOVE_SPEED, 1.0, NEUTRAL_STAT)
```

Update its doc comment to mention "move speed 4 m/s, cooldown factor 1, dodge reference 10".

- [ ] **Step 4: Run the tests to see them pass**

Run: `./scripts/test.ps1 -gselect=test_stat_block`, then `-gselect=test_damage_calculator`, then the
full suite `./scripts/test.ps1`
Expected: all pass.

- [ ] **Step 5: Lint and commit**

```bash
git add core/stats/stat_block.gd tests/helpers/fixtures.gd tests/unit/stats/test_stat_block.gd tests/unit/combat/test_damage_calculator.gd
git commit -m "feat: stat block derives move speed, cooldown factor and dodge reference

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 8: Cooldowns follow Speed

**Files:**
- Modify: `core/combat/ability_rules.gd`, `core/combat/combat_rules.gd`, `tests/helpers/fixtures.gd`
- Test: `tests/unit/combat/test_ability_rules.gd`, `tests/unit/combat/test_combat_rules.gd`

- [ ] **Step 1: Add a fixture**

In `tests/helpers/fixtures.gd`, after `stats(...)`:

```gdscript
## Fx.stats() with cooldown factor [param factor] (Speed effect, Combat model v2 spec §3.4).
static func stats_with_cooldown_factor(factor: float) -> StatBlock:
	var neutral := stats()
	var values: Array[int] = []
	for stat in Stat.all():
		values.append(neutral.get_value(stat))
	return StatBlock.new(128, values, 1.0, MOVE_SPEED, factor, NEUTRAL_STAT)
```

- [ ] **Step 2: Write the failing tests**

Append to `tests/unit/combat/test_ability_rules.gd` (its `_ability(Shape.SINGLE)` has cooldown 5):

```gdscript
func test_cooldown_scales_with_the_casters_cooldown_factor() -> void:
	var caster := Fx.beast(Fx.species(), 0, Fx.stats_with_cooldown_factor(1.2))
	var ability := _ability(Shape.SINGLE)
	AbilityRules.start_cooldown(caster, ability)
	assert_almost_eq(caster.cooldowns.remaining(ability.id), 6.0, 0.001)
```

Append to `tests/unit/combat/test_combat_rules.gd`:

```gdscript
func test_basic_attack_cooldown_scales_with_the_cooldown_factor() -> void:
	var fast := Fx.beast(Fx.species(), 0, Fx.stats_with_cooldown_factor(0.8))
	assert_almost_eq(CombatRules.basic_attack_cooldown(fast), 0.8, 0.0001)
	fast.set_stance(Fx.stance(&"reckless"))
	assert_almost_eq(CombatRules.basic_attack_cooldown(fast), 0.8 / 1.3, 0.0001)
```

- [ ] **Step 3: Run the tests to see them fail**

Run: `./scripts/test.ps1 -gselect=test_ability_rules`, then `-gselect=test_combat_rules`
Expected: the new tests FAIL.

- [ ] **Step 4: Implement**

`core/combat/ability_rules.gd`, replace `start_cooldown`:

```gdscript
## Starts the cooldown of [param ability], scaled by the caster's Speed (cooldown factor).
static func start_cooldown(caster: BeastState, ability: AbilityData) -> void:
	caster.cooldowns.start(ability.id, ability.cooldown * caster.stats.cooldown_factor)
```

`core/combat/combat_rules.gd`, replace `basic_attack_cooldown` (and its doc comment):

```gdscript
## Basic attack cooldown, scaled by the attacker's Speed (cooldown factor) and the stance's
## attack rate (Reckless shorter, Evasive longer).
static func basic_attack_cooldown(attacker: BeastState) -> float:
	var rate := maxf(attacker.stance.attack_rate_multiplier, 0.01)
	return attacker.species.basic_attack.cooldown * attacker.stats.cooldown_factor / rate
```

- [ ] **Step 5: Run the tests to see them pass**

Run: `./scripts/test.ps1 -gselect=test_ability_rules`, then `-gselect=test_combat_rules`
Expected: PASS.

- [ ] **Step 6: Lint and commit**

```bash
git add core/combat/ability_rules.gd core/combat/combat_rules.gd tests/helpers/fixtures.gd tests/unit/combat/test_ability_rules.gd tests/unit/combat/test_combat_rules.gd
git commit -m "feat: cooldowns follow the Speed stat

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 9: Movement and dodging use the stats; old species fields go

This is one atomic switch. The suite only passes again at the end.

**Files:**
- Modify: `core/ai/perception.gd`, `core/ai/beast_brain.gd`, `battle/abilities/ability_runner.gd`,
  `battle/beast_actor/beast_actor.gd`, `core/combat/beast_species_data.gd`,
  `core/combat/data_validator.gd`, `data/species/*.tres`, `data/dummy/training_dummy.tres`,
  `tests/helpers/fixtures.gd`
- Modify tests: `tests/unit/ai/test_beast_brain.gd`, `tests/unit/ai/test_manual_dodge.gd`,
  `tests/unit/ai/test_threat_view.gd`, `tests/unit/ai/test_trainer_brain_tactics.gd`,
  `tests/battle/test_beast_ai_controller.gd`, `tests/battle/test_ability_runner.gd`,
  `tests/unit/combat/test_validate_species.gd`

- [ ] **Step 1: `ThreatView` carries the caster's dodge reference**

In `core/ai/perception.gd`, `ThreatView`:
- add a field after `var source_team: int`:

  ```gdscript
  ## The caster's StatBlock.dodge_reference: what a defender's Reflex is compared with.
  var source_dodge_reference: int
  ```

- add a constructor parameter `source_reference: int` directly after `team: int`, before
  `cone_direction`, and assign `source_dodge_reference = source_reference`.

- [ ] **Step 2: Update every `ThreatView.new` call**

The new argument comes right after the team.

`battle/abilities/ability_runner.gd`, both calls in `_add_telegraph`. Pass
`actor.state.stats.dodge_reference` after `team`:

```gdscript
		cast.threat = Perception.ThreatView.new(
			_next_threat_id,
			cast.origin,
			ability.area_size,
			cast.time_left,
			team,
			actor.state.stats.dodge_reference,
			direction,
			ability.cone_angle
		)
```

```gdscript
		cast.threat = Perception.ThreatView.new(
			_next_threat_id,
			center,
			ability.area_size,
			cast.time_left,
			team,
			actor.state.stats.dodge_reference
		)
```

In the tests, pass `Fx.NEUTRAL_STAT` (10). Add
`const Fx = preload("res://tests/helpers/fixtures.gd")` where the file lacks it:
- `tests/unit/ai/test_manual_dodge.gd` (2 calls)
- `tests/unit/ai/test_threat_view.gd` (2 calls; the cone call becomes
  `(1, Vector3.ZERO, 5.0, 1.0, 1, Fx.NEUTRAL_STAT, Vector3(1, 0, 0), 60.0)`)
- `tests/unit/ai/test_trainer_brain_tactics.gd` (1 call)
- `tests/battle/test_beast_ai_controller.gd` (1 call)

`tests/unit/ai/test_beast_brain.gd`, replace `_threat`:

```gdscript
func _threat(
	id: int, center: Vector3, radius: float = 2.0, source_reference: int = Fx.NEUTRAL_STAT
) -> Perception.ThreatView:
	return Perception.ThreatView.new(id, center, radius, 0.8, 1, source_reference)
```

- [ ] **Step 3: Fixtures**

In `tests/helpers/fixtures.gd`:
- in `species(...)`, delete `s.move_speed = 4.0` and `s.reflex = 0.5`.
- replace `beast_with_reach`:

```gdscript
## A beast whose basic attack reaches [param reach] meters (2 = melee, 7 = ranged), with
## Reflex [param reflex] (NEUTRAL_STAT: dodges a neutral attacker half of the time).
static func beast_with_reach(reach: float, team: int = 0, reflex: int = NEUTRAL_STAT) -> BeastState:
	var s := species()
	s.basic_attack.reach = reach
	return BeastState.new(s, team, stats(100, 10, 10, 1.0, {Stat.Type.REFLEX: reflex}))
```

- [ ] **Step 4: Beast brain tests**

In `tests/unit/ai/test_beast_brain.gd`:
- add `const SURE_REFLEX := 1000000` below the other consts. It means "always dodges"; the brain caps
  the chance at 0.95, as before with reflex 1.0.
- replace every `Fx.beast_with_reach(2.0, 0, 1.0)` with `Fx.beast_with_reach(2.0, 0, SURE_REFLEX)`.
- replace `test_dodge_roll_is_made_once_per_threat`:

```gdscript
func test_dodge_roll_is_made_once_per_threat() -> void:
	var me := Fx.beast_with_reach(2.0, 0, 1)
	var p := Fx.perception(me, Vector3.ZERO, [], [[Fx.beast(null, 1), Vector3(0, 0, -1.5)]])
	p.threats.append(_threat(7, Vector3.ZERO, 2.0, SURE_REFLEX))  # chance ~0: the roll fails
	assert_ne(_brain.decide(p).kind, Kind.DODGE)
	me.stats = Fx.stats(100, 10, 10, 1.0, {Stat.Type.REFLEX: SURE_REFLEX * 10})
	assert_ne(_brain.decide(p).kind, Kind.DODGE, "the first roll is cached")
```

- in `test_evasive_dodges_far_more_often_than_reckless`, change the messages to
  `"evasive: 10 / (10 + 10) x 1.8 = 0.9"` and `"reckless: 0.5 x 0.3 = 0.15"`.
- in `_count_dodges`, change `Fx.beast_with_reach(2.0, 0, 0.5)` to `Fx.beast_with_reach(2.0)`.
- add:

```gdscript
func test_dodge_chance_compares_reflex_with_the_attacker() -> void:
	var weak := _count_dodges_against(10, 30, 400)  # 10 / 40 = 0.25
	var strong := _count_dodges_against(30, 10, 400)  # 30 / 40 = 0.75
	assert_between(weak, 60, 140)
	assert_between(strong, 260, 340)


func _count_dodges_against(reflex: int, source_reference: int, trials: int) -> int:
	var dodges := 0
	for i in trials:
		var me := Fx.beast_with_reach(2.0, 0, reflex)
		var p := Fx.perception(me, Vector3.ZERO, [], [[Fx.beast(null, 1), Vector3(0, 0, -1.5)]])
		p.threats.append(_threat(i, Vector3.ZERO, 2.0, source_reference))
		if _brain.decide(p).kind == Kind.DODGE:
			dodges += 1
	return dodges
```

  Each trial uses a fresh beast. The brain caches rolls per threat id, so every trial uses a new id.
  The same `_brain` is reused, as `_count_dodges` does. Read `_count_dodges` first and copy its setup
  if it differs, for example if it resets the dodge cooldown.

- [ ] **Step 5: Battle tests that set `species.reflex`**

`tests/battle/test_ability_runner.gd`, `test_reflexive_beast_dodges_telegraph_without_damage`, replace
`b.state.species.reflex = 1.0` with:

```gdscript
	b.state.stats = Fx.stats(100, 10, 10, 1.0, {Stat.Type.REFLEX: 1000000})
```

`tests/battle/test_beast_ai_controller.gd`, `test_threat_makes_reflexive_beast_dodge`, replace
`a.state.species.reflex = 1.0` with the same line (with `a`).

- [ ] **Step 6: Species validation tests**

In `tests/unit/combat/test_validate_species.gd`, delete `test_species_move_speed_must_be_positive` and
`test_species_reflex_between_zero_and_one`.

- [ ] **Step 7: Implement `BeastBrain`**

In `core/ai/beast_brain.gd`, replace the chance computation in the dodge loop:

```gdscript
		if not _dodge_rolls.has(threat.id):
			var reflex := me.stats.get_value(Stat.Type.REFLEX)
			var base_chance := StatFormula.dodge_chance(reflex, threat.source_dodge_reference)
			var chance := clampf(
				base_chance * me.stance.dodge_chance_multiplier, 0.0, MAX_DODGE_CHANCE
			)
			_dodge_rolls[threat.id] = _rng.randf() < chance
```

In the class doc comment, change "(one reflex roll per threat)" to
"(one Reflex roll per threat, Combat model v2 spec §3.5)".

- [ ] **Step 8: Implement movement**

`battle/beast_actor/beast_actor.gd`, `_compute_move_velocity`, last line:

```gdscript
	return direction.normalized() * state.stats.move_speed * state.get_move_speed_multiplier()
```

- [ ] **Step 9: Remove the old species fields**

`core/combat/beast_species_data.gd`: delete the whole `@export_group("Stats")` block, including
`move_speed`, `reflex` and their comments.

`core/combat/data_validator.gd`, `validate_species`: delete the `move_speed <= 0.0` check and the
`reflex` range check.

Data: delete every line starting with `move_speed = ` or `reflex = ` in `data/species/*.tres` and
`data/dummy/training_dummy.tres`.

Checks (Bash):
- `grep -rnE "^(move_speed|reflex) = " data`
  Expected: no output.
- `grep -rnE "species\.(move_speed|reflex)\b|\.reflex = |s\.move_speed" --include=*.gd core battle ui tools tests`
  Expected: no output.

- [ ] **Step 10: Run all tests**

Run: `./scripts/test.ps1`
Expected: all pass.

If `test_ai_battle_smoke` times out, or a battle test about movement fails, report the numbers. Do not
tune `StatConfig` or the base values.

- [ ] **Step 11: Lint and commit**

```bash
git add -A core battle data tests
git commit -m "feat: speed and reflex stats drive movement and dodging

Move speed comes from the Speed stat, the dodge chance from Reflex against
the caster's dodge reference carried by each telegraphed threat. The
species fields move_speed and reflex are gone.

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 10: Spec update

**Files:**
- Modify: `docs/superpowers/specs/2026-12-19-combat-model-v2-design.md`

- [ ] **Step 1: §3.5**

Replace the formula and the bullet "The telegraphed threat must therefore carry its caster's level
next to its `source_team`." with:

```markdown
dodge_chance = clamp(reflex / (reflex + attacker.dodge_reference) · stance.dodge_chance_multiplier,
                     0, MAX_DODGE_CHANCE)
```

```markdown
- `dodge_reference` is `reference(L)` of the attacker, precomputed in its `StatBlock`. Every
  telegraphed threat carries it as `source_dodge_reference`, so the brain needs no `StatConfig`.
```

- [ ] **Step 2: §8.1 and §8.2**

In §8.1:
- `StatFormula` row: change `dodge_chance(reflex, attacker_level, stance_multiplier)` to
  `dodge_chance(reflex, attacker_reference)`.
- `StatBlock` row: append "and the precomputed `level_factor`, `move_speed`, `cooldown_factor`,
  `dodge_reference`".

In §8.2, `BeastBrain` row: change to "Dodge chance from Reflex against the threat's
`source_dodge_reference` (the caster's `StatBlock.dodge_reference`)".

- [ ] **Step 3: Commit**

```bash
git add docs/superpowers/specs/2026-12-19-combat-model-v2-design.md
git commit -m "docs: dodge reference instead of attacker level in the spec

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 11: Verification

- [ ] **Step 1: Full suite and lint**

Run: `./scripts/test.ps1`
Expected: all pass.
Run: `./scripts/lint.ps1`
Expected: no errors.

- [ ] **Step 2: Balance comparison**

Run: `./scripts/balance.ps1 -Runs 1`
Compare with the Task 0 baseline: average duration, timeouts, win rates. Record both in the summary.
Large deviations are input for `feature/stat-balancing`, not fixed here.

- [ ] **Step 3: Stop and report**

Summarize for the user what was done, the test count and the balance numbers (before and after).
Ask them to test in the game: movement speeds per species, dodging, and the category in the team-select
info box. Do not merge.
