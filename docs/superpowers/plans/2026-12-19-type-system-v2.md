# Type System v2 Implementation Plan (Cycle 3.1, item 3)

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** The type system grows to 13 damage types (new: Water) and 16 creature types (new: Blaze,
Frost, Charged, Avian, Ooze, Fiend). The existing ten types get the revised matrix, and two species get
a second type: Glutschwinge becomes Dragon + Blaze, Funkenwerk becomes Construct + Charged.

**Architecture:** This is almost entirely data.
- `DamageType.Type` gets `WATER` appended, plus a display name and a projectile colour.
- The creature types are `CreatureTypeData` resources in `data/creature_types/`. Ten files change and
  six are new.
- `TypeChart`, `DataValidator` and the team select UI already work with any number of types. The UI
  loads the dummy type picker from the folder, so these need no code changes.
- A data test pins every type row to the spec table, and a second test pins the species' types.

**Tech Stack:** Godot 4.8 / GDScript, GUT 9.7.1, gdtoolkit.

**Spec:** `docs/superpowers/specs/2026-12-19-combat-model-v2-design.md` §6 (type system v2), §7.1
(species types), §9 item 3.

---

## Conventions for every task

- Branch: `feature/type-system-v2`, created from `development` in Task 0.
- Running tests (from the project root, in PowerShell or via `powershell -NoProfile -File ...` from Bash):
  - One script: `./scripts/test.ps1 -gselect=<script name>`.
  - All scripts: `./scripts/test.ps1`. It runs `--import` first. Commit any new `.gd.uid` files.
  - Run tests in the foreground with a long timeout. Never leave Godot processes running.
- Lint: `./scripts/lint.ps1` (`-Fix` auto-formats). Limits:
  - line length 100
  - at most 20 public methods per file (test functions and `before_each` count)
  - member order: signals, enums, consts, static vars, exports, public vars, private vars,
    onready vars, functions
- TDD: run every new or changed test and watch it fail before you change the code or data.
- Files use LF line endings, tabs and UTF-8. Several files contain non-ASCII characters ("–", "§",
  "—", "·", "×"), so read and write them as UTF-8.
- Commit messages end with `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`. No push, no merge.
- Do not tune balancing values (base values, `TypeConfig`, `StatConfig`, ability numbers). This
  branch only moves the type data to the spec.

## Reference: damage type numbers

`.tres` files store damage types as ints. Never reorder them.

| 0 | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 | 9 | 10 | 11 | 12 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| Slashing | Piercing | Bludgeoning | Fire | Cold | Lightning | Acid | Poison | Sonic | Necrotic | Radiant | Psychic | **Water** |

## Design decisions (made while planning)

- **Water only becomes a damage type here.** Which abilities deal Water damage (spec §5.2) is
  decided in item 4 (`feature/new-abilities`). Until then no ability uses Water. The creature types
  still relate to it, so the matrix is complete.
- **No validator changes.** `DataValidator.validate_creature_type` already loops over
  `DamageType.all()`, so it covers Water by itself.
- **The species-type test lives in `tests/unit/types/test_creature_type_data_files.gd`.**
  `test_game_data.gd` already has 19 of the 20 allowed public methods, and item 4 will need room
  there.
- **I checked the spec matrix (§6.2) while planning.** No type lists a damage type in two of
  resist / vulnerable / immune, and the spread matches §6.4: damage types range from −2 (Poison) to
  +2 (Sonic), creature types from −1 to +1.

## File map

| File | Change |
|---|---|
| `core/types/damage_type.gd` | `WATER` appended, display name "Water" |
| `battle/fx/damage_type_colors.gd` | Colour for Water |
| `tests/unit/types/test_damage_type.gd` | 13 types, Water's display name |
| `tests/battle/test_damage_type_colors.gd` | New: every damage type has its own colour |
| `data/creature_types/*.tres` (10) | Revised matrix (spec §6.2) |
| `data/creature_types/{blaze,frost,charged,avian,ooze,fiend}.tres` | New |
| `tests/unit/types/test_creature_type_data_files.gd` | Spec table with 16 rows, file count 16, species types, updated end-to-end example |
| `data/species/glutschwinge.tres`, `data/species/funkenwerk.tres` | Second creature type |
| `docs/superpowers/specs/2026-12-17-battle-prototype-design.md` | "Superseded" notes on §2.1 and §2.2 |

---

### Task 0: Branch and baseline

- [ ] **Step 1: Branch**

```bash
git checkout development
git status --short        # expected: empty
git checkout -b feature/type-system-v2
```

- [ ] **Step 2: Baseline**

Run: `./scripts/test.ps1`
Expected: `Passing Tests 730`, "All tests passed!".

The balance baseline is the attack-categories run from 2026-12-19:
- 90 battles, 0 timeouts, average 23.8 s (min 8.0, max 68.6)
- win rates: Funkenwerk 70.0, Gezeitenschlund 56.7, Felsbrecher 51.7, Dornranke 41.7,
  Aschmotte 41.7, Glutschwinge 38.3 %

---

### Task 1: Water damage type

**Files:**
- Modify: `core/types/damage_type.gd`
- Modify: `battle/fx/damage_type_colors.gd`
- Modify: `tests/unit/types/test_damage_type.gd`
- Create: `tests/battle/test_damage_type_colors.gd`

- [ ] **Step 1: Change the damage type tests**

In `tests/unit/types/test_damage_type.gd`, replace the header comment and the first two tests:

```gdscript
extends GutTest
## Tests for DamageType (design spec §2.1, Combat model v2 spec §6.1).


func test_there_are_exactly_thirteen_damage_types() -> void:
	assert_eq(DamageType.Type.size(), 13)


func test_all_types_lists_every_type_once() -> void:
	var all := DamageType.all()
	assert_eq(all.size(), 13)
	for t in DamageType.Type.values():
		assert_has(all, t)


func test_water_is_appended_at_the_end() -> void:
	# Stored as int in .tres files: the existing indices must not move (spec §6.1).
	assert_eq(DamageType.Type.PSYCHIC, 11)
	assert_eq(DamageType.Type.WATER, 12)
```

Add Water to `test_display_name_is_human_readable`:

```gdscript
func test_display_name_is_human_readable() -> void:
	assert_eq(DamageType.display_name(DamageType.Type.SLASHING), "Slashing")
	assert_eq(DamageType.display_name(DamageType.Type.NECROTIC), "Necrotic")
	assert_eq(DamageType.display_name(DamageType.Type.WATER), "Water")
```

Leave `test_every_type_has_a_display_name` as it is.

- [ ] **Step 2: Write the colour test**

Create `tests/battle/test_damage_type_colors.gd`:

```gdscript
extends GutTest
## Tests for DamageTypeColors: every damage type gets its own projectile colour.

const Fx = preload("res://tests/helpers/fixtures.gd")


func test_every_damage_type_has_a_color() -> void:
	for t in DamageType.all():
		assert_true(
			DamageTypeColors.COLORS.has(t), "no color for %s" % DamageType.display_name(t)
		)


func test_damage_type_colors_are_distinct() -> void:
	var seen: Array[Color] = []
	for t in DamageType.all():
		var color: Color = DamageTypeColors.COLORS.get(t, Color.WHITE)
		assert_false(seen.has(color), "%s reuses a color" % DamageType.display_name(t))
		seen.append(color)


func test_an_ability_takes_the_color_of_its_first_damage_type() -> void:
	var ability := Fx.ability(&"strike", [DamageType.Type.FIRE, DamageType.Type.SLASHING])
	var fire: Color = DamageTypeColors.COLORS[DamageType.Type.FIRE]
	assert_eq(DamageTypeColors.for_ability(ability), fire)
```

`Fx.ability(id, damage_types, power, cooldown)` lives in `tests/helpers/fixtures.gd`.

- [ ] **Step 3: Run the tests and watch them fail**

Run: `./scripts/test.ps1 -gselect=test_damage_type`
Expected: FAIL. `WATER` is unknown (parse error), or the count is 12 instead of 13.

- [ ] **Step 4: Add Water**

In `core/types/damage_type.gd`, append the type after `PSYCHIC` and add its name:

```gdscript
	RADIANT,
	PSYCHIC,
	WATER,
}
```

```gdscript
	Type.PSYCHIC: "Psychic",
	Type.WATER: "Water",
}
```

Change the header line `## Damage types carried by attacks — never by beasts (design spec §2.1).` to:

```gdscript
## Damage types carried by attacks — never by beasts (design spec §2.1, Combat model v2 spec §6.1).
```

In `battle/fx/damage_type_colors.gd`, add a deep blue, distinct from Cold's ice blue:

```gdscript
	D.PSYCHIC: Color(1.0, 0.4, 0.8),
	D.WATER: Color(0.15, 0.45, 0.95),
}
```

- [ ] **Step 5: Run the tests**

Run: `./scripts/test.ps1 -gselect=test_damage_type` (this also selects `test_damage_type_colors`)
Expected: PASS.

Run: `./scripts/test.ps1`
Expected: all pass. The count is 730 + 1 + 3 = 734. The creature-type validators loop over
`DamageType.all()`, and Water is in no list yet, so nothing else changes.

- [ ] **Step 6: Lint and commit**

```bash
./scripts/lint.ps1 -Fix
./scripts/lint.ps1
git add core/types/damage_type.gd battle/fx/damage_type_colors.gd tests/unit/types/test_damage_type.gd tests/battle/test_damage_type_colors.gd tests/battle/test_damage_type_colors.gd.uid
git commit -m "feat: Water damage type

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 2: Revised matrix for the ten existing creature types

**Files:**
- Modify: `tests/unit/types/test_creature_type_data_files.gd`
- Modify: `data/creature_types/{beast,dragon,rock,plant,insect,aquatic,undead,fey,construct,aberration}.tres`

- [ ] **Step 1: Pin the spec table in the test**

In `tests/unit/types/test_creature_type_data_files.gd`, replace the header comment and `EXPECTED`
with the ten revised rows from spec §6.2. Each row is [affinities, resistances, vulnerabilities,
immunities].

```gdscript
extends GutTest
## Verifies the shipped creature type data matches the approved spec table
## (Combat model v2 spec §6.2). Rows: [affinities, resistances, vulnerabilities, immunities].
## When balancing changes the data on purpose, update this table AND the spec together.

const D = DamageType.Type
const DIR := "res://data/creature_types/"
const TYPE_CONFIG_PATH := "res://data/type_config.tres"

const EXPECTED := {
	&"beast": [[D.SLASHING, D.PIERCING], [D.BLUDGEONING, D.NECROTIC], [D.PSYCHIC, D.POISON], []],
	&"dragon": [[D.FIRE, D.SLASHING], [D.FIRE, D.SLASHING], [D.COLD, D.PIERCING], []],
	&"rock":
	[
		[D.BLUDGEONING, D.PIERCING],
		[D.SLASHING, D.POISON, D.LIGHTNING],
		[D.BLUDGEONING, D.SONIC, D.WATER],
		[],
	],
	&"plant":
	[[D.POISON, D.PIERCING], [D.BLUDGEONING, D.WATER, D.LIGHTNING], [D.FIRE, D.COLD, D.NECROTIC], []],
	&"insect": [[D.PIERCING, D.ACID], [D.PIERCING, D.ACID], [D.FIRE, D.PSYCHIC], []],
	&"aquatic": [[D.WATER, D.COLD], [D.FIRE, D.COLD, D.WATER], [D.LIGHTNING, D.POISON], []],
	&"undead":
	[[D.NECROTIC, D.COLD], [D.NECROTIC, D.COLD], [D.RADIANT, D.BLUDGEONING, D.FIRE], [D.POISON]],
	&"fey": [[D.PSYCHIC, D.RADIANT], [D.PSYCHIC, D.RADIANT], [D.NECROTIC, D.POISON, D.SLASHING], []],
	&"construct":
	[
		[D.BLUDGEONING, D.LIGHTNING],
		[D.PIERCING, D.PSYCHIC],
		[D.ACID, D.LIGHTNING, D.WATER],
		[D.POISON],
	],
	&"aberration": [[D.PSYCHIC, D.ACID], [D.PSYCHIC, D.ACID], [D.RADIANT, D.SONIC], []],
}
```

The layout of the wrapped rows does not matter: `./scripts/lint.ps1 -Fix` formats them.

Update the end-to-end example at the bottom of the file. Plant is no longer vulnerable to Slashing,
only to Fire:

```gdscript
func test_dragon_flame_blade_vs_plant_end_to_end() -> void:
	# Flame Blade (Slashing + Fire) by a Dragon vs a Plant (Combat model v2 spec §6.2).
	# Plant is vulnerable to Fire (1.5) and neutral to Slashing (1.0): 1.5, Dragon affinity
	# x1.25 = 1.875.
	var chart := TypeChart.new(load(TYPE_CONFIG_PATH) as TypeConfig)
	var mult := chart.get_multiplier([D.SLASHING, D.FIRE], [_load(&"dragon")], [_load(&"plant")])
	assert_almost_eq(mult, 1.875, 0.0001)
```

Add a second example that needs Water and an immunity that no longer exists:

```gdscript
func test_water_against_rock_end_to_end() -> void:
	# Rock lost its Poison immunity and gained a Water weakness (Combat model v2 spec §6.3).
	var chart := TypeChart.new(load(TYPE_CONFIG_PATH) as TypeConfig)
	var neutral: Array = []
	assert_almost_eq(chart.get_multiplier([D.WATER], neutral, [_load(&"rock")]), 1.5, 0.0001)
	assert_almost_eq(chart.get_multiplier([D.POISON], neutral, [_load(&"rock")]), 0.5, 0.0001)
```

- [ ] **Step 2: Run the test and watch it fail**

Run: `./scripts/test.ps1 -gselect=test_creature_type_data_files`
Expected: FAIL in `test_every_creature_type_matches_spec`, `test_dragon_flame_blade_vs_plant_end_to_end`
and `test_water_against_rock_end_to_end`.

- [ ] **Step 3: Rewrite the ten data files**

Change only the four list lines of each file. Keep the header, the `ext_resource` line (its `id`
differs per file), `script`, `id` and `display_name` as they are. Godot leaves empty lists out of
`.tres` files, so delete an `immunities` line when the list becomes empty and add one when it gets
entries.

The lists below use the damage type numbers from the reference table:

| File | affinities | resistances | vulnerabilities | immunities |
|---|---|---|---|---|
| `beast.tres` | `[0, 1]` | `[2, 9]` | `[11, 7]` | – |
| `dragon.tres` | `[3, 0]` | `[3, 0]` | `[4, 1]` | – |
| `rock.tres` | `[2, 1]` | `[0, 7, 5]` | `[2, 8, 12]` | – (delete the line) |
| `plant.tres` | `[7, 1]` | `[2, 12, 5]` | `[3, 4, 9]` | – |
| `insect.tres` | `[1, 6]` | `[1, 6]` | `[3, 11]` | – |
| `aquatic.tres` | `[12, 4]` | `[3, 4, 12]` | `[5, 7]` | – |
| `undead.tres` | `[9, 4]` | `[9, 4]` | `[10, 2, 3]` | `[7]` |
| `fey.tres` | `[11, 10]` | `[11, 10]` | `[9, 7, 0]` | – |
| `construct.tres` | `[2, 5]` | `[1, 11]` | `[6, 5, 12]` | `[7]` |
| `aberration.tres` | `[11, 6]` | `[11, 6]` | `[10, 8]` | – |

Dragon and Aberration do not change. Do not touch them. Each line is written like this:

```
affinities = Array[int]([2, 1])
resistances = Array[int]([0, 7, 5])
vulnerabilities = Array[int]([2, 8, 12])
```

For example, the complete `rock.tres` afterwards:

```
[gd_resource type="Resource" script_class="CreatureTypeData" format=3]

[ext_resource type="Script" path="res://core/types/creature_type_data.gd" id="1_hukqr"]

[resource]
script = ExtResource("1_hukqr")
id = &"rock"
display_name = "Rock"
affinities = Array[int]([2, 1])
resistances = Array[int]([0, 7, 5])
vulnerabilities = Array[int]([2, 8, 12])
```

- [ ] **Step 4: Run the tests**

Run: `./scripts/test.ps1 -gselect=test_creature_type_data_files`
Expected: PASS.

Run: `./scripts/test.ps1`
Expected: all pass, 734 + 1 = 735.
- `test_validate_creature_type.test_shipped_creature_types_are_valid` and
  `test_game_data.test_creature_types_are_valid` confirm there are no contradicting relations.
- If a test outside this file fails because it relied on the old real matrix (for example, a UI
  test that reads a real type's multiplier), check why. Then update its expected value to the spec
  matrix and name the test in your report. Do not change the data back.

- [ ] **Step 5: Lint and commit**

```bash
./scripts/lint.ps1 -Fix
./scripts/lint.ps1
git add data/creature_types tests/unit/types/test_creature_type_data_files.gd
git commit -m "feat: revised type matrix for the ten creature types

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 3: Six new creature types

**Files:**
- Modify: `tests/unit/types/test_creature_type_data_files.gd`
- Create: `data/creature_types/{blaze,frost,charged,avian,ooze,fiend}.tres`

- [ ] **Step 1: Extend the test**

Add the six rows to the end of `EXPECTED` (spec §6.2):

```gdscript
	&"blaze": [[D.FIRE, D.RADIANT], [D.RADIANT], [D.WATER, D.COLD], [D.FIRE]],
	&"frost": [[D.COLD, D.PIERCING], [D.WATER], [D.FIRE, D.BLUDGEONING], [D.COLD]],
	&"charged": [[D.LIGHTNING, D.SONIC], [D.SONIC], [D.WATER, D.ACID], [D.LIGHTNING]],
	&"avian":
	[[D.SLASHING, D.SONIC], [D.BLUDGEONING, D.COLD], [D.PIERCING, D.LIGHTNING, D.SLASHING], []],
	&"ooze": [[D.ACID, D.POISON], [D.SLASHING, D.PIERCING, D.ACID], [D.LIGHTNING, D.SONIC], []],
	&"fiend": [[D.FIRE, D.NECROTIC], [D.FIRE, D.NECROTIC], [D.RADIANT, D.COLD], []],
```

Replace the file-count test:

```gdscript
func test_there_are_exactly_sixteen_creature_type_files() -> void:
	var files := Array(DirAccess.get_files_at(DIR)).filter(
		func(f: String) -> bool: return f.ends_with(".tres")
	)
	assert_eq(files.size(), 16, "files: %s" % [files])
	assert_eq(files.size(), EXPECTED.size(), "every file has a row in EXPECTED")
```

Add a test for the display names of the new types. They are shown in the dummy type picker and on
the roster tiles:

```gdscript
func test_new_creature_types_have_their_display_names() -> void:
	var names := {
		&"blaze": "Blaze",
		&"frost": "Frost",
		&"charged": "Charged",
		&"avian": "Avian",
		&"ooze": "Ooze",
		&"fiend": "Fiend",
	}
	for id: StringName in names:
		var data := _load(id)
		assert_not_null(data, "missing %s.tres" % id)
		if data != null:
			assert_eq(data.display_name, names[id])
```

- [ ] **Step 2: Run the test and watch it fail**

Run: `./scripts/test.ps1 -gselect=test_creature_type_data_files`
Expected: FAIL. The new files are missing and there are 10 files instead of 16. Godot also prints
load errors for the missing files. That is expected.

- [ ] **Step 3: Create the six files**

Each file has the same structure as the existing ones. The `ext_resource` id only has to be unique
within its own file.

`data/creature_types/blaze.tres`:

```
[gd_resource type="Resource" script_class="CreatureTypeData" format=3]

[ext_resource type="Script" path="res://core/types/creature_type_data.gd" id="1_blaze"]

[resource]
script = ExtResource("1_blaze")
id = &"blaze"
display_name = "Blaze"
affinities = Array[int]([3, 10])
resistances = Array[int]([10])
vulnerabilities = Array[int]([12, 4])
immunities = Array[int]([3])
```

`data/creature_types/frost.tres`:

```
[gd_resource type="Resource" script_class="CreatureTypeData" format=3]

[ext_resource type="Script" path="res://core/types/creature_type_data.gd" id="1_frost"]

[resource]
script = ExtResource("1_frost")
id = &"frost"
display_name = "Frost"
affinities = Array[int]([4, 1])
resistances = Array[int]([12])
vulnerabilities = Array[int]([3, 2])
immunities = Array[int]([4])
```

`data/creature_types/charged.tres`:

```
[gd_resource type="Resource" script_class="CreatureTypeData" format=3]

[ext_resource type="Script" path="res://core/types/creature_type_data.gd" id="1_charged"]

[resource]
script = ExtResource("1_charged")
id = &"charged"
display_name = "Charged"
affinities = Array[int]([5, 8])
resistances = Array[int]([8])
vulnerabilities = Array[int]([12, 6])
immunities = Array[int]([5])
```

`data/creature_types/avian.tres`:

```
[gd_resource type="Resource" script_class="CreatureTypeData" format=3]

[ext_resource type="Script" path="res://core/types/creature_type_data.gd" id="1_avian"]

[resource]
script = ExtResource("1_avian")
id = &"avian"
display_name = "Avian"
affinities = Array[int]([0, 8])
resistances = Array[int]([2, 4])
vulnerabilities = Array[int]([1, 5, 0])
```

`data/creature_types/ooze.tres`:

```
[gd_resource type="Resource" script_class="CreatureTypeData" format=3]

[ext_resource type="Script" path="res://core/types/creature_type_data.gd" id="1_ooze"]

[resource]
script = ExtResource("1_ooze")
id = &"ooze"
display_name = "Ooze"
affinities = Array[int]([6, 7])
resistances = Array[int]([0, 1, 6])
vulnerabilities = Array[int]([5, 8])
```

`data/creature_types/fiend.tres`:

```
[gd_resource type="Resource" script_class="CreatureTypeData" format=3]

[ext_resource type="Script" path="res://core/types/creature_type_data.gd" id="1_fiend"]

[resource]
script = ExtResource("1_fiend")
id = &"fiend"
display_name = "Fiend"
affinities = Array[int]([3, 9])
resistances = Array[int]([3, 9])
vulnerabilities = Array[int]([10, 4])
```

- [ ] **Step 4: Run the tests**

Run: `./scripts/test.ps1 -gselect=test_creature_type_data_files`
Expected: PASS.

Run: `./scripts/test.ps1`
Expected: all pass, 735 + 1 = 736.
- The team select screen loads every file in the folder into the dummy type picker. The UI tests
  (`test_team_select_screen`, `test_slot_card`) therefore now run with 16 types.
- `test_the_layout_fits_with_the_largest_ability_info` uses the type with the longest display name.
  That is still "Aberration".
- If a layout test fails, do not change the UI. Report it with the failing assert (status
  DONE_WITH_CONCERNS).

- [ ] **Step 5: Lint and commit**

```bash
./scripts/lint.ps1 -Fix
./scripts/lint.ps1
git add data/creature_types tests/unit/types/test_creature_type_data_files.gd
git commit -m "feat: creature types Blaze, Frost, Charged, Avian, Ooze and Fiend

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 4: Glutschwinge and Funkenwerk get a second type

**Files:**
- Modify: `tests/unit/types/test_creature_type_data_files.gd`
- Modify: `data/species/glutschwinge.tres`, `data/species/funkenwerk.tres`

- [ ] **Step 1: Write the species-type test**

Add the following to `tests/unit/types/test_creature_type_data_files.gd`, below `EXPECTED`:

```gdscript
const SPECIES_DIR := "res://data/species/"

## Combat model v2 spec §7.1: creature types of every roster species, in data order.
const SPECIES_TYPES := {
	&"aschmotte": [&"insect", &"undead"],
	&"dornranke": [&"plant"],
	&"felsbrecher": [&"rock"],
	&"funkenwerk": [&"construct", &"charged"],
	&"gezeitenschlund": [&"aquatic"],
	&"glutschwinge": [&"dragon", &"blaze"],
}
```

Add this test after `test_every_creature_type_matches_spec`:

```gdscript
func test_species_have_their_creature_types() -> void:
	for species_id: StringName in SPECIES_TYPES:
		var species := load(SPECIES_DIR + String(species_id) + ".tres") as BeastSpeciesData
		assert_not_null(species, "missing %s.tres" % species_id)
		if species == null:
			continue
		var ids: Array = species.creature_types.map(
			func(t: CreatureTypeData) -> StringName: return t.id
		)
		assert_eq(ids, SPECIES_TYPES[species_id], "creature types of %s" % species_id)
```

- [ ] **Step 2: Run the test and watch it fail**

Run: `./scripts/test.ps1 -gselect=test_creature_type_data_files`
Expected: FAIL for funkenwerk (`[&"construct"]`) and glutschwinge (`[&"dragon"]`).

- [ ] **Step 3: Add the second type in the data**

`data/species/glutschwinge.tres`:
- Add a new line after the last `ext_resource` line
  (`[ext_resource type="Resource" path="res://data/abilities/cauterize.tres" id="11_cauterize"]`):

  ```
  [ext_resource type="Resource" path="res://data/creature_types/blaze.tres" id="12_blaze"]
  ```

- Change the `creature_types` line to:

  ```
  creature_types = Array[ExtResource("2_h7pj1")]([ExtResource("3_k4uev"), ExtResource("12_blaze")])
  ```

`data/species/funkenwerk.tres`:
- Add a new line after the last `ext_resource` line
  (`[ext_resource type="Resource" path="res://data/abilities/self_repair.tres" id="11_self_repair"]`):

  ```
  [ext_resource type="Resource" path="res://data/creature_types/charged.tres" id="12_charged"]
  ```

- Change the `creature_types` line to:

  ```
  creature_types = Array[ExtResource("2_a2jg4")]([ExtResource("3_j507s"), ExtResource("12_charged")])
  ```

Before you edit, check the exact existing lines with `grep -n "ext_resource\|creature_types"` on both
files. If the ids or the last line differ from the text above, use the real ids. Only the new entry is
added. Nothing else in these files changes.

- [ ] **Step 4: Run the tests**

Run: `./scripts/test.ps1 -gselect=test_creature_type_data_files`
Expected: PASS.

Run: `./scripts/test.ps1`
Expected: all pass, 736 + 1 = 737.
- The roster tiles now read "Dragon / Blaze" and "Construct / Charged". The layout tests in
  `test_team_select_screen` must still pass. If one fails, report it and do not change the UI.
- `validate_species` already allows two distinct types.

- [ ] **Step 5: Commit**

```bash
git add data/species/glutschwinge.tres data/species/funkenwerk.tres tests/unit/types/test_creature_type_data_files.gd
git commit -m "feat: Glutschwinge is Dragon + Blaze, Funkenwerk is Construct + Charged

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 5: Mark the Cycle 1 type tables as superseded

**Files:**
- Modify: `docs/superpowers/specs/2026-12-17-battle-prototype-design.md`

- [ ] **Step 1: Add the notes**

In the Cycle 1 spec, directly under the heading `### 2.1 Damage types (attacks only) — 12`, add:

```markdown
> Superseded by Combat model v2 (`2026-12-19-combat-model-v2-design.md` §6.1): 13 damage types, Water appended.
```

Directly under the heading `### 2.2 Creature types (beasts only) — 10`, add:

```markdown
> Superseded by Combat model v2 (`2026-12-19-combat-model-v2-design.md` §6.2): 16 creature types and a revised matrix.
```

Follow the style of the existing note at the damage formula (§2.4). Leave a blank line before and
after each note.

- [ ] **Step 2: Commit**

```bash
git add docs/superpowers/specs/2026-12-17-battle-prototype-design.md
git commit -m "docs: point the Cycle 1 type tables to Combat model v2

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 6: Verification

- [ ] **Step 1: Full suite and lint**

Run: `./scripts/test.ps1`
Expected: 737 passing, "All tests passed!".
Run: `./scripts/lint.ps1`
Expected: no problems.

- [ ] **Step 2: Balance comparison**

Run `./scripts/balance.ps1 -Runs 1` and save the full output to a file, not just the tail. The
summary (duration, timeouts, win rates per species) is at the top.

Compare it with the Task 0 baseline. Expect some shift: Glutschwinge and Funkenwerk now take damage
through two types each, and the matrix changed. Large deviations are input for
`feature/stat-balancing` and are not fixed here.

- [ ] **Step 3: Stop and report**

Summarize for the user:
- what was done
- the test count
- the balance numbers, before and after

Ask the user to test in the game:
- The roster tiles show "Dragon / Blaze" and "Construct / Charged", and the layout still fits.
- The dummy type picker lists all 16 types.
- The info box shows the new matchups. For example, Arc Bolt (Lightning) against a Charged dummy shows
  "immune", and Fire Breath against an Aquatic dummy shows "resisted".

Do not merge.
