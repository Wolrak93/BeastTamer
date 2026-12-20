# Beast Instance Implementation Plan (Cycle 3.2, item 2)

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** An individual beast exists as data: species, genome, level, training (focus, 1 point per
level-up up to level 200, banked overflow), loadout and nickname, created at any level with an
automatic training distribution, and kept in a collection that hands out unique ids.

**Architecture:** A new pure-logic package `core/collection/`. `TrainingRules` holds the static
training rules (budget of a level, the stats the automatic distribution fills, the distribution
itself). `BeastInstance` is the individual beast (RefCounted) with `level_up` and `set_focus`, and
`create` builds a fresh beast from species, level and an RNG. `Collection` holds the beasts of one save
slot and hands out ids that are never reused. Nothing in the game uses these yet; saving (item 4) and
the team select (item 5) do.

**Tech Stack:** Godot 4.8 / GDScript, GUT 9.7.1, gdtoolkit.

**Spec:** `docs/superpowers/specs/2026-12-20-individual-beasts-design.md` §4, §6.1, §6.2, §9 item 2,
§10 (Training).

---

## Conventions for every task

- Branch: `feature/beast-instance`, created from `development` in Task 0.
- Tests from the project root in PowerShell (the Bash tool cannot run `.ps1` files):
  - one script: `./scripts/test.ps1 -gselect=<script name>`
  - all: `./scripts/test.ps1` (runs `--import` first and creates `.gd.uid` files next to new
    scripts; commit them). The full suite takes more than 2 minutes: use a long timeout.
- Lint: `./scripts/lint.ps1` (`-Fix` auto-formats). Limits: line length 100, at most 20 public methods
  per file (test functions and `before_each` count), at most 6 returns per function, member order
  (signals, enums, consts, static vars, exports, public vars, private vars, onready vars, functions).
- TDD: run every new test and watch it fail before you write the production code. Report the failure
  you saw.
- LF line endings, tabs, valid UTF-8 (doc comments contain `§`; write files as UTF-8 explicitly when
  using scripts). Commit messages end with `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.
  No push, no merge.
- Do not call `push_error` in code paths that tests exercise on purpose: GUT reports it as an error.

## Design decisions (made while planning)

- **XP stay 0 in this branch.** Spec §6.1 says `create` sets `xp = total_xp(level)`. The XP curve
  arrives with `feature/xp-progression` (item 3), which adds an `XpConfig` parameter to `create` and
  sets the XP there. The spec gets a note in Task 5.
- **`TrainingRules` instead of training code in `BeastInstance`.** The budget and the automatic
  distribution are pure rules on species, level and config; `BeastInstance` only changes its own
  state (`level_up`, `set_focus`). `TrainingRules.apply_automatic(beast, config)` writes training,
  focus and banked points of a beast.
- **Automatic distribution (spec §4.3), exact rule:** take the 4 stats with the highest base values
  (ties: lower `Stat.Type` first). Fill them in that order, each up to `training_max`, until the
  budget is used. Points that fit nowhere are banked (only possible with a `training_max` below 50).
  The focus is the first of the 4 stats below `training_max`, or the fourth when all are full.
  With the default config the fourth stat gets at most 10 points (199 − 3 · 63).
- **`level_up(config)` returns what happened** to the training point: the `Stat.Type` that got it,
  `BeastInstance.TRAINING_BANKED` (−1) or `BeastInstance.NO_TRAINING` (−2, level above
  `training_last_level`). `Progression` (item 3) builds its per-stat summary from it. It asserts
  that the level is below 256; capping at 256 is `Progression`'s job.
- **`set_focus(stat, config)`** moves banked points into the new focus up to `training_max`.
- **Loadout** follows `TeamMember`: empty = the species' default loadout (`get_loadout()`).
  `create` spells out a copy of `species.specials` when the species has an ability pool (the team
  select edits loadouts that come from the pool, see `TeamSelection._default_loadout`).
- **Training dummies are not beasts:** `create` asserts `not species.training_dummy`.
- **Ids are never reused.** `Collection` starts at a given next id (a save stores it) and only counts
  up, also after a release, so later references such as breeding parents stay unique. `add` keeps an
  id a beast already has (loaded from a save) and refuses one that is taken.
- **Godot's `sort_custom` is not stable**, so the tie-break in `focus_order` is part of the
  comparator.

## File map

| File | Change |
|---|---|
| `core/collection/training_rules.gd` | **new**: `TrainingRules` (budget, focus order, automatic distribution) |
| `core/collection/beast_instance.gd` | **new**: `BeastInstance` |
| `core/collection/collection.gd` | **new**: `Collection` |
| `tests/unit/collection/test_training_rules.gd` | **new** |
| `tests/unit/collection/test_beast_instance.gd` | **new** |
| `tests/unit/collection/test_collection.gd` | **new** |
| `docs/superpowers/specs/2026-12-20-individual-beasts-design.md` | note: XP of `create` come with item 3 |
| `ROADMAP.md` | tick item 2 of Cycle 3.2 |

Test species used below ("rock" profile, the Felsbrecher base values): HP 130, Strength 130,
Toughness 140, Precision 80, Agility 120, Willpower 60, Resolve 120, Speed 60, Reflex 60. Its focus
order is Toughness (140), HP (130, before Strength by `Stat.Type` order), Strength (130), Agility
(120, before Resolve).

---

### Task 0: Branch and baseline

**Files:** none

- [ ] **Step 1: Create the branch**

```bash
git checkout development
git checkout -b feature/beast-instance
```

- [ ] **Step 2: Record the baseline**

Run: `./scripts/test.ps1`
Expected: all tests pass (815). Run: `./scripts/lint.ps1`. Expected: no problems.

---

### Task 1: `TrainingRules.budget` and `focus_order`

**Files:**
- Create: `core/collection/training_rules.gd`
- Test: `tests/unit/collection/test_training_rules.gd`

- [ ] **Step 1: Write the failing test**

`tests/unit/collection/test_training_rules.gd`:

```gdscript
extends GutTest
## Tests for TrainingRules (Individual beasts spec §4.2, §4.3).


## Felsbrecher's base values: focus order Toughness, HP, Strength, Agility.
func _rock() -> BeastSpeciesData:
	var species := BeastSpeciesData.new()
	species.base_hp = 130
	species.base_strength = 130
	species.base_toughness = 140
	species.base_precision = 80
	species.base_agility = 120
	species.base_willpower = 60
	species.base_resolve = 120
	species.base_speed = 60
	species.base_reflex = 60
	return species


func test_budget_is_one_point_per_level_up_up_to_level_200() -> void:
	var config := StatConfig.new()
	assert_eq(TrainingRules.budget(1, config), 0)
	assert_eq(TrainingRules.budget(5, config), 4)
	assert_eq(TrainingRules.budget(200, config), 199)
	assert_eq(TrainingRules.budget(201, config), 199)
	assert_eq(TrainingRules.budget(256, config), 199)


func test_budget_follows_the_config() -> void:
	var config := StatConfig.new()
	config.training_last_level = 50
	assert_eq(TrainingRules.budget(40, config), 39)
	assert_eq(TrainingRules.budget(120, config), 49)


func test_focus_order_takes_the_four_highest_base_values() -> void:
	var order := TrainingRules.focus_order(_rock())
	assert_eq(order, [Stat.Type.TOUGHNESS, Stat.Type.HP, Stat.Type.STRENGTH, Stat.Type.AGILITY])


func test_focus_order_breaks_ties_by_stat_order() -> void:
	var species := BeastSpeciesData.new()
	species.base_reflex = 150
	assert_eq(
		TrainingRules.focus_order(species),
		[Stat.Type.REFLEX, Stat.Type.HP, Stat.Type.STRENGTH, Stat.Type.TOUGHNESS]
	)
```

- [ ] **Step 2: Run the test to verify it fails**

Run: `./scripts/test.ps1 -gselect=test_training_rules`
Expected: FAIL (parse error: `TrainingRules` is not declared).

- [ ] **Step 3: Write the implementation**

`core/collection/training_rules.gd`:

```gdscript
class_name TrainingRules
extends RefCounted
## Training rules (Individual beasts spec §4): the training budget of a level and the automatic
## distribution that enemies, starters and generated beasts get. Pure functions; the limits come
## from a StatConfig.

## Stats the automatic distribution fills: the species' highest base values.
const AUTO_STATS := 4


## Training points a beast has earned at [param level]: one per level-up up to
## StatConfig.training_last_level, so 0 at level 1 and 199 from level 200 on (spec §4.2).
static func budget(level: int, config: StatConfig) -> int:
	return maxi(mini(level, config.training_last_level) - 1, 0)


## The AUTO_STATS stats (Stat.Type) with the highest base values of [param species], highest
## first; on a tie the lower Stat.Type comes first.
static func focus_order(species: BeastSpeciesData) -> Array[int]:
	var stats := Stat.all()
	stats.sort_custom(
		func(a: int, b: int) -> bool:
			var base_a := species.get_base(a)
			var base_b := species.get_base(b)
			return base_a > base_b or (base_a == base_b and a < b)
	)
	var order: Array[int] = []
	order.assign(stats.slice(0, AUTO_STATS))
	return order
```

- [ ] **Step 4: Run the test to verify it passes**

Run: `./scripts/test.ps1 -gselect=test_training_rules`
Expected: PASS (4 tests).

- [ ] **Step 5: Lint and commit**

Run: `./scripts/lint.ps1` (use `-Fix` if only formatting is reported).
Expected: no problems.

```bash
git add core/collection/training_rules.gd core/collection/training_rules.gd.uid tests/unit/collection/test_training_rules.gd tests/unit/collection/test_training_rules.gd.uid
git commit -m "feat: add TrainingRules with budget and focus order

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 2: `BeastInstance` (state, level-up, focus)

**Files:**
- Create: `core/collection/beast_instance.gd`
- Test: `tests/unit/collection/test_beast_instance.gd`

- [ ] **Step 1: Write the failing test**

`tests/unit/collection/test_beast_instance.gd`:

```gdscript
extends GutTest
## Tests for BeastInstance (Individual beasts spec §4.2, §6.1).

const Fx = preload("res://tests/helpers/fixtures.gd")


## A level-1 beast of [param species] with no training.
func _beast(species: BeastSpeciesData = null) -> BeastInstance:
	var beast := BeastInstance.new()
	beast.species = species if species != null else Fx.species()
	return beast


func _sum(values: Array[int]) -> int:
	var total := 0
	for value in values:
		total += value
	return total


func test_a_new_beast_starts_empty() -> void:
	var beast := BeastInstance.new()
	assert_eq(beast.id, 0)
	assert_eq(beast.level, 1)
	assert_eq(beast.xp, 0)
	assert_eq(beast.nickname, "")
	assert_eq(beast.training.size(), Stat.Type.size())
	assert_eq(_sum(beast.training), 0)
	assert_eq(beast.focus, Stat.Type.HP)
	assert_eq(beast.banked_points, 0)
	assert_true(beast.loadout.is_empty())
	assert_eq(beast.get_ivs(), [0, 0, 0, 0, 0, 0, 0, 0, 0] as Array[int], "empty genome")


func test_display_name_falls_back_to_the_species() -> void:
	var beast := _beast()
	assert_eq(beast.get_display_name(), "Test Beast")
	beast.nickname = "Rocky"
	assert_eq(beast.get_display_name(), "Rocky")


func test_ivs_come_from_the_genome() -> void:
	var beast := _beast()
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	beast.genome = Genome.random(rng)
	assert_eq(beast.get_ivs(), beast.genome.get_ivs())


func test_empty_loadout_means_the_default_loadout() -> void:
	var species := Fx.species_with_pool(&"pooled", 6, 4)
	var beast := _beast(species)
	assert_eq(beast.get_loadout(), species.specials)
	beast.loadout.assign([species.ability_pool[5]])
	assert_eq(beast.get_loadout(), [species.ability_pool[5]] as Array[AbilityData])


func test_level_up_gives_the_point_to_the_focus() -> void:
	var config := StatConfig.new()
	var beast := _beast()
	beast.focus = Stat.Type.SPEED
	assert_eq(beast.level_up(config), Stat.Type.SPEED)
	assert_eq(beast.level, 2)
	assert_eq(beast.training[Stat.Type.SPEED], 1)
	assert_eq(beast.banked_points, 0)


func test_level_up_banks_the_point_when_the_focus_is_full() -> void:
	var config := StatConfig.new()
	var beast := _beast()
	beast.focus = Stat.Type.SPEED
	beast.training[Stat.Type.SPEED] = 63
	assert_eq(beast.level_up(config), BeastInstance.TRAINING_BANKED)
	assert_eq(beast.training[Stat.Type.SPEED], 63)
	assert_eq(beast.banked_points, 1)


func test_level_up_above_the_last_training_level_gives_no_point() -> void:
	var config := StatConfig.new()
	var beast := _beast()
	beast.level = 200
	assert_eq(beast.level_up(config), BeastInstance.NO_TRAINING)
	assert_eq(beast.level, 201)
	assert_eq(_sum(beast.training) + beast.banked_points, 0)


func test_level_up_to_the_last_training_level_still_gives_a_point() -> void:
	var config := StatConfig.new()
	var beast := _beast()
	beast.level = 199
	assert_eq(beast.level_up(config), Stat.Type.HP)
	assert_eq(beast.level, 200)


func test_set_focus_moves_banked_points_into_the_new_focus() -> void:
	var config := StatConfig.new()
	var beast := _beast()
	beast.banked_points = 10
	beast.training[Stat.Type.REFLEX] = 58
	beast.set_focus(Stat.Type.REFLEX, config)
	assert_eq(beast.focus, Stat.Type.REFLEX)
	assert_eq(beast.training[Stat.Type.REFLEX], 63)
	assert_eq(beast.banked_points, 5)


func test_set_focus_on_a_full_stat_keeps_the_points_banked() -> void:
	var config := StatConfig.new()
	var beast := _beast()
	beast.banked_points = 4
	beast.training[Stat.Type.AGILITY] = 63
	beast.set_focus(Stat.Type.AGILITY, config)
	assert_eq(beast.focus, Stat.Type.AGILITY)
	assert_eq(beast.training[Stat.Type.AGILITY], 63)
	assert_eq(beast.banked_points, 4)


func test_set_focus_without_banked_points_changes_only_the_focus() -> void:
	var config := StatConfig.new()
	var beast := _beast()
	beast.set_focus(Stat.Type.WILLPOWER, config)
	assert_eq(beast.focus, Stat.Type.WILLPOWER)
	assert_eq(_sum(beast.training), 0)
```

- [ ] **Step 2: Run the test to verify it fails**

Run: `./scripts/test.ps1 -gselect=test_beast_instance`
Expected: FAIL (parse error: `BeastInstance` is not declared).

- [ ] **Step 3: Write the implementation**

`core/collection/beast_instance.gd`:

```gdscript
class_name BeastInstance
extends RefCounted
## One individual beast (Individual beasts spec §6.1): species, genome, level, XP, training and
## loadout. Beasts of a collection have an id > 0; enemy instances keep id 0 and are thrown away
## after the battle.

## [method level_up] result: the training point was banked (the focus stat is full).
const TRAINING_BANKED := -1
## [method level_up] result: no training point (level above StatConfig.training_last_level).
const NO_TRAINING := -2

## Unique within a save slot, handed out by Collection.add; 0 = not in a collection.
var id := 0
var species: BeastSpeciesData
## Empty = show the species' display name.
var nickname := ""
var genome := Genome.new()
## 1–256.
var level := 1
## Total XP (spec §5); always matches [member level] once Progression exists (Cycle 3.2 item 3).
var xp := 0
## One value per Stat.Type, each 0..StatConfig.training_max (spec §4.1).
var training: Array[int] = []
## The Stat.Type that receives new training points.
var focus: int = Stat.Type.HP
## Training points that did not fit into the focus stat (spec §4.2).
var banked_points := 0
## Equipped abilities in slot order, from the species' pool; empty = the species' default loadout.
var loadout: Array[AbilityData] = []


func _init() -> void:
	training.resize(Stat.Type.size())
	training.fill(0)


## The nine IVs from the genome, in Stat.Type order.
func get_ivs() -> Array[int]:
	return genome.get_ivs()


func get_display_name() -> String:
	return nickname if not nickname.is_empty() else species.display_name


## The abilities this beast fights with: [member loadout], or the default loadout if empty.
func get_loadout() -> Array[AbilityData]:
	return loadout if not loadout.is_empty() else species.specials


## Makes [param stat] (a Stat.Type) the focus; banked points flow into it up to
## StatConfig.training_max (spec §4.2).
func set_focus(stat: int, config: StatConfig) -> void:
	assert(stat >= 0 and stat < Stat.Type.size(), "Unknown stat %d" % stat)
	focus = stat
	var moved := clampi(config.training_max - training[stat], 0, banked_points)
	training[stat] += moved
	banked_points -= moved


## Raises the level by one and hands out its training point (spec §4.2): to the focus stat, or to
## the banked points when the focus is full; none above StatConfig.training_last_level. Returns the
## Stat.Type that got the point, [constant TRAINING_BANKED] or [constant NO_TRAINING]. The caller
## keeps the level below StatFormula.MAX_LEVEL.
func level_up(config: StatConfig) -> int:
	assert(level < StatFormula.MAX_LEVEL, "Already at the highest level")
	level += 1
	if level > config.training_last_level:
		return NO_TRAINING
	if training[focus] < config.training_max:
		training[focus] += 1
		return focus
	banked_points += 1
	return TRAINING_BANKED
```

- [ ] **Step 4: Run the test to verify it passes**

Run: `./scripts/test.ps1 -gselect=test_beast_instance`
Expected: PASS (11 tests).

- [ ] **Step 5: Lint and commit**

Run: `./scripts/lint.ps1`
Expected: no problems.

```bash
git add core/collection/beast_instance.gd core/collection/beast_instance.gd.uid tests/unit/collection/test_beast_instance.gd tests/unit/collection/test_beast_instance.gd.uid
git commit -m "feat: add BeastInstance with level-up training and focus

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 3: Automatic distribution and `BeastInstance.create`

**Files:**
- Modify: `core/collection/training_rules.gd` (add `apply_automatic`)
- Modify: `core/collection/beast_instance.gd` (add `create`)
- Test: `tests/unit/collection/test_training_rules.gd`, `tests/unit/collection/test_beast_instance.gd`

Expected distributions for the rock species (default config: max 63, last level 200):

| Level | Budget | Toughness | HP | Strength | Agility | Banked | Focus |
|---|---|---|---|---|---|---|---|
| 1 | 0 | 0 | 0 | 0 | 0 | 0 | Toughness |
| 5 | 4 | 4 | 0 | 0 | 0 | 0 | Toughness |
| 64 | 63 | 63 | 0 | 0 | 0 | 0 | HP |
| 100 | 99 | 63 | 36 | 0 | 0 | 0 | HP |
| 200 | 199 | 63 | 63 | 63 | 10 | 0 | Agility |
| 256 | 199 | 63 | 63 | 63 | 10 | 0 | Agility |
| 100, `training_max = 10` | 99 | 10 | 10 | 10 | 10 | 59 | Agility |

- [ ] **Step 1: Write the failing tests for `apply_automatic`**

Append to `tests/unit/collection/test_training_rules.gd`:

```gdscript
## [Toughness, HP, Strength, Agility, banked, focus] after the automatic distribution at
## [param level].
func _auto(level: int, config: StatConfig) -> Array:
	var beast := BeastInstance.new()
	beast.species = _rock()
	beast.level = level
	TrainingRules.apply_automatic(beast, config)
	var spent := 0
	for value in beast.training:
		spent += value
	var expected_spent := (
		beast.training[Stat.Type.TOUGHNESS]
		+ beast.training[Stat.Type.HP]
		+ beast.training[Stat.Type.STRENGTH]
		+ beast.training[Stat.Type.AGILITY]
	)
	assert_eq(spent, expected_spent, "only the four focus-order stats get points")
	return [
		beast.training[Stat.Type.TOUGHNESS],
		beast.training[Stat.Type.HP],
		beast.training[Stat.Type.STRENGTH],
		beast.training[Stat.Type.AGILITY],
		beast.banked_points,
		beast.focus,
	]


func test_automatic_training_at_low_levels() -> void:
	var config := StatConfig.new()
	assert_eq(_auto(1, config), [0, 0, 0, 0, 0, Stat.Type.TOUGHNESS])
	assert_eq(_auto(5, config), [4, 0, 0, 0, 0, Stat.Type.TOUGHNESS])


func test_automatic_training_fills_the_stats_one_after_another() -> void:
	var config := StatConfig.new()
	assert_eq(_auto(64, config), [63, 0, 0, 0, 0, Stat.Type.HP])
	assert_eq(_auto(100, config), [63, 36, 0, 0, 0, Stat.Type.HP])


func test_automatic_training_puts_the_rest_into_the_fourth_stat() -> void:
	var config := StatConfig.new()
	assert_eq(_auto(200, config), [63, 63, 63, 10, 0, Stat.Type.AGILITY])
	assert_eq(_auto(256, config), [63, 63, 63, 10, 0, Stat.Type.AGILITY])


func test_automatic_training_banks_what_fits_nowhere() -> void:
	var config := StatConfig.new()
	config.training_max = 10
	assert_eq(_auto(100, config), [10, 10, 10, 10, 59, Stat.Type.AGILITY])


func test_automatic_training_replaces_earlier_training() -> void:
	var beast := BeastInstance.new()
	beast.species = _rock()
	beast.level = 5
	beast.training[Stat.Type.SPEED] = 20
	beast.banked_points = 3
	TrainingRules.apply_automatic(beast, StatConfig.new())
	assert_eq(beast.training[Stat.Type.SPEED], 0)
	assert_eq(beast.training[Stat.Type.TOUGHNESS], 4)
	assert_eq(beast.banked_points, 0)
```

- [ ] **Step 2: Run them to verify they fail**

Run: `./scripts/test.ps1 -gselect=test_training_rules`
Expected: FAIL (`apply_automatic` not found).

- [ ] **Step 3: Implement `apply_automatic`**

Append to `core/collection/training_rules.gd`:

```gdscript


## Gives [param beast] the automatic training of its level (spec §4.3): the budget fills the
## stats of [method focus_order] one after another, each up to StatConfig.training_max (with the
## default config the fourth gets the last 10 points); points that fit nowhere are banked. The
## focus becomes the first of these stats below training_max, or the last one when all are full.
## Replaces the beast's training, focus and banked points.
static func apply_automatic(beast: BeastInstance, config: StatConfig) -> void:
	var training: Array[int] = []
	training.resize(Stat.Type.size())
	training.fill(0)
	var order := focus_order(beast.species)
	var left := budget(beast.level, config)
	for stat in order:
		var points := mini(left, config.training_max)
		training[stat] = points
		left -= points
	beast.training = training
	beast.banked_points = left
	beast.focus = order[-1]
	for stat in order:
		if training[stat] < config.training_max:
			beast.focus = stat
			break
```

- [ ] **Step 4: Run them to verify they pass**

Run: `./scripts/test.ps1 -gselect=test_training_rules`
Expected: PASS (9 tests).

- [ ] **Step 5: Write the failing tests for `create`**

Append to `tests/unit/collection/test_beast_instance.gd`:

```gdscript
func _rng(seed_value: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	return rng


func test_create_builds_a_beast_at_the_level() -> void:
	var config := StatConfig.new()
	var species := Fx.species_with_pool(&"pooled", 6, 4)
	var beast := BeastInstance.create(species, 64, _rng(1), config)
	assert_eq(beast.id, 0)
	assert_same(beast.species, species)
	assert_eq(beast.level, 64)
	assert_eq(beast.xp, 0, "XP come with Progression (item 3)")
	assert_eq(beast.genome.get_group_ids().size(), GeneGroups.layout().size())
	assert_eq(_sum(beast.training) + beast.banked_points, 63)


func test_create_uses_the_automatic_training() -> void:
	var config := StatConfig.new()
	var beast := BeastInstance.create(Fx.species(), 100, _rng(1), config)
	var expected := BeastInstance.new()
	expected.species = beast.species
	expected.level = 100
	TrainingRules.apply_automatic(expected, config)
	assert_eq(beast.training, expected.training)
	assert_eq(beast.focus, expected.focus)
	assert_eq(beast.banked_points, expected.banked_points)


func test_create_spells_out_the_default_loadout_as_a_copy() -> void:
	var species := Fx.species_with_pool(&"pooled", 6, 4)
	var beast := BeastInstance.create(species, 5, _rng(1), StatConfig.new())
	assert_eq(beast.loadout, species.specials)
	beast.loadout.clear()
	assert_eq(species.specials.size(), 4, "the species keeps its default loadout")


func test_create_leaves_the_loadout_empty_without_a_pool() -> void:
	var beast := BeastInstance.create(Fx.species(), 5, _rng(1), StatConfig.new())
	assert_true(beast.loadout.is_empty())


func test_create_is_reproducible_with_the_same_seed() -> void:
	var config := StatConfig.new()
	var first := BeastInstance.create(Fx.species(), 30, _rng(9), config)
	var second := BeastInstance.create(Fx.species(), 30, _rng(9), config)
	assert_eq(first.get_ivs(), second.get_ivs())


func test_training_invariant_holds_over_every_level_up() -> void:
	var config := StatConfig.new()
	var rng := _rng(99)
	var beast := BeastInstance.create(Fx.species(), 1, rng, config)
	var broken := 0
	while beast.level < StatFormula.MAX_LEVEL:
		if rng.randf() < 0.1:
			beast.set_focus(rng.randi_range(0, Stat.Type.size() - 1), config)
		beast.level_up(config)
		var expected := TrainingRules.budget(beast.level, config)
		var over_max := beast.training.any(func(v: int) -> bool: return v > config.training_max)
		if _sum(beast.training) + beast.banked_points != expected or over_max:
			broken += 1
	assert_eq(broken, 0, "levels where the training invariant was broken")
	assert_eq(_sum(beast.training) + beast.banked_points, 199)
```

- [ ] **Step 6: Run them to verify they fail**

Run: `./scripts/test.ps1 -gselect=test_beast_instance`
Expected: FAIL (`create` not found).

- [ ] **Step 7: Implement `create`**

In `core/collection/beast_instance.gd`, insert after `_init` (static functions before the other
methods, as in `TeamMember`):

```gdscript


## A new beast of [param species] at [param beast_level] (spec §6.1): a random genome (§3.3), the
## automatic training of its level (§4.3) and the species' default loadout, spelled out when the
## species has an ability pool. Its XP stay 0 until Progression exists (Cycle 3.2 item 3).
## Training dummies are never individual beasts.
static func create(
	beast_species: BeastSpeciesData,
	beast_level: int,
	rng: RandomNumberGenerator,
	config: StatConfig,
) -> BeastInstance:
	assert(not beast_species.training_dummy, "A training dummy is not an individual beast")
	assert(
		beast_level >= StatFormula.MIN_LEVEL and beast_level <= StatFormula.MAX_LEVEL, "level 1-256"
	)
	var beast := BeastInstance.new()
	beast.species = beast_species
	beast.level = beast_level
	beast.genome = Genome.random(rng)
	if not beast_species.ability_pool.is_empty():
		beast.loadout.assign(beast_species.specials)
	TrainingRules.apply_automatic(beast, config)
	return beast
```

- [ ] **Step 8: Run all three scripts to verify they pass**

Run: `./scripts/test.ps1 -gselect=test_beast_instance` → PASS (17 tests).
Run: `./scripts/test.ps1 -gselect=test_training_rules` → PASS (9 tests).

- [ ] **Step 9: Lint and commit**

Run: `./scripts/lint.ps1 -Fix`, then `./scripts/lint.ps1`
Expected: no problems.

```bash
git add core/collection/training_rules.gd core/collection/beast_instance.gd tests/unit/collection/test_training_rules.gd tests/unit/collection/test_beast_instance.gd
git commit -m "feat: create beasts with automatic training

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 4: `Collection`

**Files:**
- Create: `core/collection/collection.gd`
- Test: `tests/unit/collection/test_collection.gd`

- [ ] **Step 1: Write the failing test**

`tests/unit/collection/test_collection.gd`:

```gdscript
extends GutTest
## Tests for Collection (Individual beasts spec §6.2).

const Fx = preload("res://tests/helpers/fixtures.gd")


func _beast(beast_id: int = 0) -> BeastInstance:
	var beast := BeastInstance.new()
	beast.species = Fx.species()
	beast.id = beast_id
	return beast


func test_starts_empty_with_id_1() -> void:
	var collection := Collection.new()
	assert_eq(collection.size(), 0)
	assert_eq(collection.get_next_id(), 1)
	assert_true(collection.get_beasts().is_empty())


func test_add_hands_out_increasing_ids() -> void:
	var collection := Collection.new()
	var first := _beast()
	var second := _beast()
	assert_eq(collection.add(first), 1)
	assert_eq(collection.add(second), 2)
	assert_eq(first.id, 1)
	assert_eq(second.id, 2)
	assert_eq(collection.size(), 2)
	assert_eq(collection.get_next_id(), 3)


func test_ids_are_never_reused_after_a_release() -> void:
	var collection := Collection.new()
	collection.add(_beast())
	var second := _beast()
	collection.add(second)
	assert_true(collection.remove(second.id))
	assert_eq(collection.add(_beast()), 3)


func test_starts_at_a_given_next_id() -> void:
	var collection := Collection.new(17)
	assert_eq(collection.add(_beast()), 17)


func test_a_beast_with_an_id_keeps_it_and_later_ids_start_above() -> void:
	var collection := Collection.new()
	assert_eq(collection.add(_beast(8)), 8)
	assert_eq(collection.add(_beast()), 9)


func test_a_taken_id_is_refused() -> void:
	var collection := Collection.new()
	collection.add(_beast(4))
	assert_eq(collection.add(_beast(4)), 0)
	assert_eq(collection.size(), 1)


func test_the_same_beast_is_not_added_twice() -> void:
	var collection := Collection.new()
	var beast := _beast()
	collection.add(beast)
	assert_eq(collection.add(beast), 0)
	assert_eq(collection.size(), 1)


func test_find_and_remove() -> void:
	var collection := Collection.new()
	var beast := _beast()
	collection.add(beast)
	assert_same(collection.find(beast.id), beast)
	assert_null(collection.find(99))
	assert_true(collection.remove(beast.id))
	assert_false(collection.remove(beast.id))
	assert_null(collection.find(beast.id))


func test_get_beasts_returns_a_copy_in_adding_order() -> void:
	var collection := Collection.new()
	var first := _beast()
	var second := _beast()
	collection.add(first)
	collection.add(second)
	var beasts := collection.get_beasts()
	assert_eq(beasts, [first, second] as Array[BeastInstance])
	beasts.clear()
	assert_eq(collection.size(), 2)
```

- [ ] **Step 2: Run the test to verify it fails**

Run: `./scripts/test.ps1 -gselect=test_collection`
Expected: FAIL (parse error: `Collection` is not declared).

- [ ] **Step 3: Write the implementation**

`core/collection/collection.gd`:

```gdscript
class_name Collection
extends RefCounted
## The beasts of one save slot (Individual beasts spec §6.2) and the next free id. Ids only count
## up, also after a release, so references to a beast (e.g. breeding parents) stay unique.

var _beasts: Array[BeastInstance] = []
var _next_id := 1


## [param next_id]: the first id to hand out (a loaded save passes its stored value).
func _init(next_id: int = 1) -> void:
	_next_id = maxi(next_id, 1)


## Adds [param beast] and returns its id. A beast with id 0 gets the next free id; one that
## already has an id (loaded from a save) keeps it, and later ids start above it. Returns 0 and adds
## nothing when the id is already in the collection.
func add(beast: BeastInstance) -> int:
	assert(beast.id >= 0, "Beast ids are never negative")
	if beast.id == 0:
		beast.id = _next_id
	elif find(beast.id) != null:
		return 0
	_next_id = maxi(_next_id, beast.id + 1)
	_beasts.append(beast)
	return beast.id


## Removes the beast with [param beast_id]; false when there is none.
func remove(beast_id: int) -> bool:
	var beast := find(beast_id)
	if beast == null:
		return false
	_beasts.erase(beast)
	return true


## The beast with [param beast_id], or null.
func find(beast_id: int) -> BeastInstance:
	for beast in _beasts:
		if beast.id == beast_id:
			return beast
	return null


## A copy of the list, in the order the beasts were added.
func get_beasts() -> Array[BeastInstance]:
	return _beasts.duplicate()


func size() -> int:
	return _beasts.size()


## The id the next new beast gets (stored in the save).
func get_next_id() -> int:
	return _next_id
```

- [ ] **Step 4: Run the test to verify it passes**

Run: `./scripts/test.ps1 -gselect=test_collection`
Expected: PASS (9 tests).

- [ ] **Step 5: Lint and commit**

Run: `./scripts/lint.ps1`
Expected: no problems.

```bash
git add core/collection/collection.gd core/collection/collection.gd.uid tests/unit/collection/test_collection.gd tests/unit/collection/test_collection.gd.uid
git commit -m "feat: add Collection with ids that are never reused

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 5: Full check, spec note and roadmap

**Files:**
- Modify: `docs/superpowers/specs/2026-12-20-individual-beasts-design.md` (§6.1)
- Modify: `ROADMAP.md`

- [ ] **Step 1: Run everything**

Run: `./scripts/test.ps1`
Expected: all tests pass; 815 + 9 (TrainingRules) + 17 (BeastInstance) + 9 (Collection) = 850.

Run: `./scripts/lint.ps1`
Expected: no problems.

- [ ] **Step 2: Note the XP split in the spec**

In spec §6.1, after the bullet that starts with "`BeastInstance.create(species, level, rng,
stat_config, xp_config)`", add:

```markdown
  `feature/beast-instance` (item 2) builds `create` without `xp_config` and leaves `xp` at 0;
  `feature/xp-progression` (item 3) adds the parameter and sets `xp = total_xp(level)`.
```

- [ ] **Step 3: Tick the roadmap item**

In `ROADMAP.md`, Cycle 3.2, change `* [ ] Beast instance — ...` to `* [x] Beast instance — ...`.

- [ ] **Step 4: Commit**

```bash
git add ROADMAP.md docs/superpowers/specs/2026-12-20-individual-beasts-design.md
git commit -m "docs: tick beast instance, note the XP split in the spec

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

- [ ] **Step 5: Stop and hand over**

Summarize the branch for the user and ask them to review it. Do not merge: merging into
`development` needs the user's explicit approval.
