# New Abilities Implementation Plan (Cycle 3.1, item 4)

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Each species learns one new ability. The new abilities use the damage types Psychic and
Radiant, which so far appear nowhere in the pools. The ability pool grows from 6 to 7. Water Jet,
Tidal Slam and Gezeitenschlund's basic attack deal Water damage. Prism Beam replaces Arc Bolt in
Funkenwerk's default loadout, so that a Funkenwerk mirror match can end.

**Architecture:** Almost entirely data.
- New: six `AbilityData` files in `data/abilities/`.
- Changed: the seven species pools, Funkenwerk's default loadout, and the damage types of three
  existing abilities.
- Code: `BeastSpeciesData.MAX_POOL` changes from 6 to 7. Possibly `LoadoutPanel.COLUMNS` as well,
  if 7 buttons no longer fit the team select screen.
- Tests:
  - A data test pins the new abilities, the pools, Funkenwerk's loadout and the Water conversion
    to the spec.
  - A matchup test makes sure every species can damage every species, mirror included, with its
    default loadout.

**Tech Stack:** Godot 4.8 / GDScript, GUT 9.7.1, gdtoolkit.

**Spec:** `docs/superpowers/specs/2026-12-19-combat-model-v2-design.md` §5.2 (Water conversion), §5.3
(new abilities), §8.2 (`MAX_POOL` 7), §9 item 4. ROADMAP item "New abilities": Prism Beam joins
Funkenwerk's default loadout.

---

## Conventions for every task

- Branch: `feature/new-abilities`, created from `development` in Task 0.
- Running tests, from the project root (PowerShell, or `powershell -NoProfile -File ...` from Bash):
  - One script: `./scripts/test.ps1 -gselect=<script name>`.
  - All scripts: `./scripts/test.ps1`. It runs `--import` first. Commit new `.gd.uid` files.
  - Run tests in the foreground with a long timeout. Never leave Godot processes running.
- Lint: `./scripts/lint.ps1` (`-Fix` auto-formats). Limits:
  - Line length 100.
  - At most 20 public methods per file. Test functions and `before_each` count.
  - Member order: signals, enums, consts, static vars, exports, public vars, private vars,
    onready vars, functions.
- TDD: run every new or changed test and watch it fail before you change code or data.
- Files: LF line endings, tabs, UTF-8. Several files contain non-ASCII characters ("–", "§", "—",
  "·", "×"), so read and write them as UTF-8. Edit `.tres` files line by line and change only the
  lines named.
- Commit messages end with `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`. No push, no merge.
- Use exactly the numbers in this plan. They are first values; `feature/stat-balancing` tunes them.
  Do not change any other balancing value.

## Reference: numbers in `.tres` files

Godot leaves default values out of `.tres` files. Defaults: `shape` 0 (SINGLE), `reach` 2.0,
`cone_angle` 60.0, `effect` 0 (NONE), `category` 0 (NONE).

| Enum | Values |
|---|---|
| `DamageType.Type` | 0 Slashing, 1 Piercing, 2 Bludgeoning, 3 Fire, 4 Cold, 5 Lightning, 6 Acid, 7 Poison, 8 Sonic, 9 Necrotic, 10 Radiant, 11 Psychic, 12 Water |
| `AbilityData.Category` | 0 NONE, 1 MELEE, 2 RANGED, 3 MENTAL |
| `AbilityData.Shape` | 0 SINGLE, 1 PROJECTILE, 2 CONE, 3 CIRCLE, 4 DASH, 5 SELF |
| `AbilityData.Effect` | 0 NONE, 1 IMMOBILIZE, 2 TAUNT, 3 SHIELD, 4 BUFF, 5 HEAL, 6 SLOW, 7 KNOCKBACK, 8 WEAKEN |

## Design decisions (made while planning)

- **First values of the new abilities.** They are based on similar existing abilities:

  | Ability | Species | Based on | Power | Cooldown | Wind-up | Shape and size | Effect |
  |---|---|---|---|---|---|---|---|
  | Dread Whisper | Aschmotte | Withering Curse, Numbing Sting | 10 | 9 | 0.4 | SINGLE, reach 7 | Slow 40 % for 3 s |
  | Hypnotic Bloom | Dornranke | Frost Wave, Root Grip | 8 | 12 | 0.8 | CONE, length 5, 60° | Immobilize 1.5 s |
  | Crystal Flash | Felsbrecher | Tail Slam, Quake | 13 | 9 | 0.6 | CIRCLE around self, radius 3.5 | – |
  | Prism Beam | Funkenwerk | Arc Bolt | 12 | 5 | 0.3 | PROJECTILE, reach 9, speed 18 | – |
  | Abyssal Gaze | Gezeitenschlund | Withering Curse | 9 | 11 | 0.5 | SINGLE, reach 7 | Weaken +25 % for 5 s |
  | Solar Flare | Glutschwinge | Thunder Roar | 14 | 10 | 0.8 | CIRCLE around self, radius 4 | – |

  "Around self" means `reach = 0.0`, as with Tail Slam and Quake.
- **The new ability is the 7th pool entry of its species.** Default loadouts stay as they are, with
  one exception: Prism Beam replaces Arc Bolt at Q in Funkenwerk's default loadout. The user decided
  this on 2026-12-19. Charged is immune to Lightning, so without it two Funkenwerk cannot damage each
  other. Arc Bolt stays in the pool. Repulsor Pulse stays the ★ ability on R (Cycle 2 spec §8).
- **A regression test covers every default matchup.** For each pair of roster species (mirror
  included), the attacker's basic attack or default loadout must contain at least one damaging
  ability whose type multiplier against the defender is > 0.
- **The new data tests go in new files.** `tests/unit/data/test_game_data.gd` already has 19 of the
  20 public methods allowed. Only its `CATEGORIES` table grows.
- **Layout with 7 ability buttons.** `LoadoutPanel` shows the pool in a grid with
  `COLUMNS := 3`, so 7 buttons need a third row. If the team select layout tests still pass, nothing
  changes. If they fail, try `COLUMNS := 4`, which gives two rows. If that fails too, report it and
  do not change anything else in the UI.

## File map

| File | Change |
|---|---|
| `data/abilities/{dread_whisper,hypnotic_bloom,crystal_flash,prism_beam,abyssal_gaze,solar_flare}.tres` | New |
| `tests/unit/data/test_ability_data_v2.gd` | New: new abilities, pools, Funkenwerk loadout, Water conversion |
| `tests/unit/data/test_default_matchups.gd` | New: every default matchup can deal damage |
| `tests/unit/data/test_game_data.gd` | `CATEGORIES` gets 6 rows |
| `core/combat/beast_species_data.gd` | `MAX_POOL := 7` |
| `data/species/*.tres` (6) | 7th pool ability. Funkenwerk: Prism Beam instead of Arc Bolt in the default loadout. Gezeitenschlund: Water basic attack |
| `data/abilities/water_jet.tres`, `tidal_slam.tres` | Water |
| `tests/ui/test_team_select_screen.gd` | 6 → 7 ability buttons |
| `ui/team_select/loadout_panel.gd` | Only if needed: `COLUMNS` |
| `docs/superpowers/specs/2026-12-19-combat-model-v2-design.md` | §5.3: Funkenwerk loadout and first values |
| `docs/superpowers/specs/2026-12-18-team-building-design.md` | "Superseded" note on the pool of 6 |

---

### Task 0: Branch and baseline

- [ ] **Step 1: Branch**

```bash
git checkout development
git status --short        # expected: empty
git checkout -b feature/new-abilities
```

- [ ] **Step 2: Baseline**

Run: `./scripts/test.ps1`
Expected: `Passing Tests 737`, "All tests passed!".

The balance baseline is the type-system-v2 run from 2026-12-19:
- 90 battles, 0 timeouts, average 30.6 s (min 8.3, max 65.3)
- Win rates: Dornranke 65.0, Funkenwerk 60.0, Felsbrecher 58.3, Aschmotte 43.3,
  Gezeitenschlund 40.0, Glutschwinge 33.3 %

---

### Task 1: The six new abilities as data

**Files:**
- Create: `tests/unit/data/test_ability_data_v2.gd`
- Create: `data/abilities/{dread_whisper,hypnotic_bloom,crystal_flash,prism_beam,abyssal_gaze,solar_flare}.tres`
- Modify: `tests/unit/data/test_game_data.gd` (`CATEGORIES`)

- [ ] **Step 1: Write the test**

Create `tests/unit/data/test_ability_data_v2.gd`:

```gdscript
extends GutTest
## Abilities of Combat model v2 (spec §5.2, §5.3): the six new abilities, the pools of 7,
## Funkenwerk's default loadout and the Water conversion.

const D = DamageType.Type
const C = AbilityData.Category
const S = AbilityData.Shape
const E = AbilityData.Effect
const ABILITY_DIR := "res://data/abilities/"

## Spec §5.3: [display name, category, damage types, shape, effect, reach].
## Reach 0 means a circle around the user.
const NEW_ABILITIES := {
	&"dread_whisper": ["Dread Whisper", C.MENTAL, [D.PSYCHIC], S.SINGLE, E.SLOW, 7.0],
	&"hypnotic_bloom": ["Hypnotic Bloom", C.MENTAL, [D.PSYCHIC], S.CONE, E.IMMOBILIZE, 0.0],
	&"crystal_flash": ["Crystal Flash", C.RANGED, [D.RADIANT], S.CIRCLE, E.NONE, 0.0],
	&"prism_beam": ["Prism Beam", C.RANGED, [D.RADIANT], S.PROJECTILE, E.NONE, 9.0],
	&"abyssal_gaze": ["Abyssal Gaze", C.MENTAL, [D.PSYCHIC], S.SINGLE, E.WEAKEN, 7.0],
	&"solar_flare": ["Solar Flare", C.MENTAL, [D.RADIANT], S.CIRCLE, E.NONE, 0.0],
}


func _ability(id: StringName) -> AbilityData:
	return load(ABILITY_DIR + String(id) + ".tres") as AbilityData


func test_new_abilities_match_the_spec() -> void:
	for id: StringName in NEW_ABILITIES:
		var ability := _ability(id)
		assert_not_null(ability, "missing %s.tres" % id)
		if ability == null:
			continue
		var row: Array = NEW_ABILITIES[id]
		assert_eq(ability.id, id)
		assert_eq(ability.display_name, row[0], "%s display name" % id)
		assert_eq(int(ability.category), row[1], "%s category" % id)
		assert_eq(ability.damage_types, row[2], "%s damage types" % id)
		assert_eq(int(ability.shape), row[3], "%s shape" % id)
		assert_eq(int(ability.effect), row[4], "%s effect" % id)
		assert_eq(ability.reach, row[5], "%s reach" % id)


func test_new_abilities_are_valid_and_deal_damage() -> void:
	for id: StringName in NEW_ABILITIES:
		var ability := _ability(id)
		if ability == null:
			continue
		assert_true(ability.is_damaging(), "%s deals damage" % id)
		assert_eq(DataValidator.validate_ability(ability), [] as Array[String], str(id))
```

In `tests/unit/data/test_game_data.gd`, add the six new abilities to `CATEGORIES`, in alphabetical
order among the existing entries:

```gdscript
	&"abyssal_gaze": 3,
	&"crystal_flash": 2,
	&"dread_whisper": 3,
	&"hypnotic_bloom": 3,
	&"prism_beam": 2,
	&"solar_flare": 3,
```

- [ ] **Step 2: Run the tests and watch them fail**

Run: `./scripts/test.ps1 -gselect=test_ability_data_v2`
Expected: FAIL with "missing dread_whisper.tres" and so on. Godot also prints load errors.

Run: `./scripts/test.ps1 -gselect=test_game_data`
Expected: FAIL in `test_damaging_abilities_have_their_category`, because the count differs.

- [ ] **Step 3: Create the six files**

`data/abilities/dread_whisper.tres`:

```
[gd_resource type="Resource" script_class="AbilityData" format=3]

[ext_resource type="Script" path="res://core/combat/ability_data.gd" id="1_ability"]

[resource]
script = ExtResource("1_ability")
id = &"dread_whisper"
display_name = "Dread Whisper"
damage_types = Array[int]([11])
category = 3
power = 10.0
cooldown = 9.0
wind_up = 0.4
reach = 7.0
effect = 6
effect_duration = 3.0
effect_magnitude = 0.4
```

`data/abilities/hypnotic_bloom.tres`:

```
[gd_resource type="Resource" script_class="AbilityData" format=3]

[ext_resource type="Script" path="res://core/combat/ability_data.gd" id="1_ability"]

[resource]
script = ExtResource("1_ability")
id = &"hypnotic_bloom"
display_name = "Hypnotic Bloom"
damage_types = Array[int]([11])
category = 3
power = 8.0
cooldown = 12.0
wind_up = 0.8
shape = 2
reach = 0.0
area_size = 5.0
effect = 1
effect_duration = 1.5
```

`data/abilities/crystal_flash.tres`:

```
[gd_resource type="Resource" script_class="AbilityData" format=3]

[ext_resource type="Script" path="res://core/combat/ability_data.gd" id="1_ability"]

[resource]
script = ExtResource("1_ability")
id = &"crystal_flash"
display_name = "Crystal Flash"
damage_types = Array[int]([10])
category = 2
power = 13.0
cooldown = 9.0
wind_up = 0.6
shape = 3
reach = 0.0
area_size = 3.5
```

`data/abilities/prism_beam.tres`:

```
[gd_resource type="Resource" script_class="AbilityData" format=3]

[ext_resource type="Script" path="res://core/combat/ability_data.gd" id="1_ability"]

[resource]
script = ExtResource("1_ability")
id = &"prism_beam"
display_name = "Prism Beam"
damage_types = Array[int]([10])
category = 2
power = 12.0
cooldown = 5.0
wind_up = 0.3
shape = 1
reach = 9.0
projectile_speed = 18.0
```

`data/abilities/abyssal_gaze.tres`:

```
[gd_resource type="Resource" script_class="AbilityData" format=3]

[ext_resource type="Script" path="res://core/combat/ability_data.gd" id="1_ability"]

[resource]
script = ExtResource("1_ability")
id = &"abyssal_gaze"
display_name = "Abyssal Gaze"
damage_types = Array[int]([11])
category = 3
power = 9.0
cooldown = 11.0
wind_up = 0.5
reach = 7.0
effect = 8
effect_duration = 5.0
effect_magnitude = 0.25
```

`data/abilities/solar_flare.tres`:

```
[gd_resource type="Resource" script_class="AbilityData" format=3]

[ext_resource type="Script" path="res://core/combat/ability_data.gd" id="1_ability"]

[resource]
script = ExtResource("1_ability")
id = &"solar_flare"
display_name = "Solar Flare"
damage_types = Array[int]([10])
category = 3
power = 14.0
cooldown = 10.0
wind_up = 0.8
shape = 3
reach = 0.0
area_size = 4.0
```

- [ ] **Step 4: Run the tests**

Run: `./scripts/test.ps1 -gselect=test_ability_data_v2`, then `-gselect=test_game_data`.
Expected: PASS. `test_abilities_are_valid` and `test_ability_ids_are_unique_and_match_file_names`
in `test_game_data` cover the new files.

Run: `./scripts/test.ps1`
Expected: all pass, 737 + 2 = 739. No species uses the new abilities yet.

- [ ] **Step 5: Lint and commit**

```bash
./scripts/lint.ps1 -Fix
./scripts/lint.ps1
git add data/abilities tests/unit/data/test_ability_data_v2.gd tests/unit/data/test_ability_data_v2.gd.uid tests/unit/data/test_game_data.gd
git commit -m "feat: six new abilities using Psychic and Radiant

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 2: Pools of 7

**Files:**
- Modify: `core/combat/beast_species_data.gd`
- Modify: `data/species/{aschmotte,dornranke,felsbrecher,funkenwerk,gezeitenschlund,glutschwinge}.tres`
- Modify: `tests/unit/data/test_ability_data_v2.gd`
- Modify: `tests/ui/test_team_select_screen.gd`
- Maybe: `ui/team_select/loadout_panel.gd`

- [ ] **Step 1: Write the tests**

In `tests/unit/data/test_ability_data_v2.gd`, add this below `NEW_ABILITIES`:

```gdscript
## Spec §5.3: the new ability of each species, the 7th entry of its pool.
const NEW_BY_SPECIES := {
	&"aschmotte": &"dread_whisper",
	&"dornranke": &"hypnotic_bloom",
	&"felsbrecher": &"crystal_flash",
	&"funkenwerk": &"prism_beam",
	&"gezeitenschlund": &"abyssal_gaze",
	&"glutschwinge": &"solar_flare",
}
```

Add these tests:

```gdscript
func test_a_pool_holds_seven_abilities() -> void:
	assert_eq(BeastSpeciesData.MAX_POOL, 7)


func test_every_pool_ends_with_its_new_ability() -> void:
	var roster := Roster.load_species()
	assert_eq(roster.size(), NEW_BY_SPECIES.size())
	for species in roster:
		assert_eq(species.ability_pool.size(), 7, "%s pool size" % species.id)
		assert_eq(species.ability_pool[-1].id, NEW_BY_SPECIES[species.id], str(species.id))
```

In `tests/ui/test_team_select_screen.gd`, change the two asserts `assert_eq(buttons.size(), 6)` in
`test_loadout_clicks_change_the_own_beast` and
`assert_eq(screen.get_loadout_panel().get_ability_buttons().size(), 6)` in
`test_the_layout_fits_with_the_longest_fight_hint` to `7`. The own beast there is a real
Glutschwinge. `tests/ui/test_loadout_panel.gd` builds its own species with a pool of 6 and stays
unchanged.

- [ ] **Step 2: Run the tests and watch them fail**

Run: `./scripts/test.ps1 -gselect=test_ability_data_v2`
Expected: FAIL in `test_a_pool_holds_seven_abilities` (6 ≠ 7) and
`test_every_pool_ends_with_its_new_ability`.

- [ ] **Step 3: `MAX_POOL` and the pools**

In `core/combat/beast_species_data.gd`:

```gdscript
## Most abilities a species can know (its ability pool); loadouts are picked from it
## (Combat model v2 spec §5.3).
const MAX_POOL := 7
```

In each species file, add an `ext_resource` line after the last `ext_resource` line, then append
the new id at the end of the `ability_pool` array. Leave `specials` unchanged. Before you edit,
check the existing lines with `grep -n "ext_resource\|^ability_pool" data/species/*.tres`.

| File | New ext_resource line | Append to `ability_pool` |
|---|---|---|
| `aschmotte.tres` | `[ext_resource type="Resource" path="res://data/abilities/dread_whisper.tres" id="13_dread_whisper"]` | `, ExtResource("13_dread_whisper")` |
| `dornranke.tres` | `[ext_resource type="Resource" path="res://data/abilities/hypnotic_bloom.tres" id="13_hypnotic_bloom"]` | `, ExtResource("13_hypnotic_bloom")` |
| `felsbrecher.tres` | `[ext_resource type="Resource" path="res://data/abilities/crystal_flash.tres" id="13_crystal_flash"]` | `, ExtResource("13_crystal_flash")` |
| `funkenwerk.tres` | `[ext_resource type="Resource" path="res://data/abilities/prism_beam.tres" id="13_prism_beam"]` | `, ExtResource("13_prism_beam")` |
| `gezeitenschlund.tres` | `[ext_resource type="Resource" path="res://data/abilities/abyssal_gaze.tres" id="13_abyssal_gaze"]` | `, ExtResource("13_abyssal_gaze")` |
| `glutschwinge.tres` | `[ext_resource type="Resource" path="res://data/abilities/solar_flare.tres" id="13_solar_flare"]` | `, ExtResource("13_solar_flare")` |

Insert the appended text inside the array, before the closing `])`. For example, the
`aschmotte.tres` pool line afterwards:

```
ability_pool = Array[ExtResource("1_p036d")]([ExtResource("7_is4ee"), ExtResource("8_7f2kj"), ExtResource("9_vjhgk"), ExtResource("10_withering_curse"), ExtResource("11_numbing_sting"), ExtResource("12_chill_touch"), ExtResource("13_dread_whisper")])
```

If an id `13_...` is already used in a file, pick the next free number.

- [ ] **Step 4: Run the tests**

Run: `./scripts/test.ps1 -gselect=test_ability_data_v2`, then `-gselect=test_game_data`.
Expected: PASS. `test_roster_species_are_valid_and_complete` now expects 7 abilities per pool.

Run: `./scripts/test.ps1 -gselect=test_team_select_screen`
- If it passes, go to Step 5.
- If `test_the_layout_fits_with_the_longest_fight_hint` (or another `_assert_fits` test) fails on
  the layout height, change this in `ui/team_select/loadout_panel.gd`:

  ```gdscript
  ## Buttons per row: two rows of 4 fit the pool of 7 (Combat model v2 spec §5.3).
  const COLUMNS := 4
  ```

  Run the test again. If it fails now on the width, revert `COLUMNS` to 3 and report the failing
  asserts with the measured values (status DONE_WITH_CONCERNS). Do not change anything else in
  the UI.

Run: `./scripts/test.ps1`
Expected: all pass, 739 + 2 = 741.

- [ ] **Step 5: Lint and commit**

```bash
./scripts/lint.ps1 -Fix
./scripts/lint.ps1
git add core/combat/beast_species_data.gd data/species tests/unit/data/test_ability_data_v2.gd tests/ui/test_team_select_screen.gd
git add ui/team_select/loadout_panel.gd   # only if changed
git commit -m "feat: pools of 7 with each species' new ability

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 3: Prism Beam in Funkenwerk's default loadout, and every matchup can deal damage

**Files:**
- Create: `tests/unit/data/test_default_matchups.gd`
- Modify: `tests/unit/data/test_ability_data_v2.gd`
- Modify: `data/species/funkenwerk.tres`

- [ ] **Step 1: Write the tests**

Create `tests/unit/data/test_default_matchups.gd`:

```gdscript
extends GutTest
## Every default matchup can end: each roster species can damage each roster species, mirror
## included, with its basic attack or its default loadout. Immunities must never make a fight
## unwinnable for both sides (Charged is immune to Lightning, Combat model v2 spec §6.2).

const TYPE_CONFIG_PATH := "res://data/type_config.tres"


func test_every_species_can_damage_every_species_with_its_default_loadout() -> void:
	var chart := TypeChart.new(load(TYPE_CONFIG_PATH) as TypeConfig)
	var roster := Roster.load_species()
	assert_gt(roster.size(), 0)
	for attacker in roster:
		var attacks: Array[AbilityData] = [attacker.basic_attack]
		attacks.append_array(attacker.specials)
		for defender in roster:
			var best := 0.0
			for ability in attacks:
				if not ability.is_damaging():
					continue
				var mult := chart.get_multiplier(
					ability.damage_types, attacker.creature_types, defender.creature_types
				)
				best = maxf(best, mult)
			assert_gt(best, 0.0, "%s cannot damage %s" % [attacker.id, defender.id])
```

In `tests/unit/data/test_ability_data_v2.gd`, add:

```gdscript
## ROADMAP item 4: Prism Beam replaces Arc Bolt at Q; Repulsor Pulse stays the ★ ability on R.
func test_funkenwerk_default_loadout_has_prism_beam() -> void:
	var funkenwerk := load("res://data/species/funkenwerk.tres") as BeastSpeciesData
	var ids: Array = funkenwerk.specials.map(func(a: AbilityData) -> StringName: return a.id)
	assert_eq(ids, [&"prism_beam", &"shock_field", &"overcharge", &"repulsor_pulse"])
	assert_true(
		funkenwerk.ability_pool.any(func(a: AbilityData) -> bool: return a.id == &"arc_bolt"),
		"Arc Bolt stays in the pool"
	)
```

- [ ] **Step 2: Run the tests and watch them fail**

Run: `./scripts/test.ps1 -gselect=test_default_matchups`
Expected: FAIL with "funkenwerk cannot damage funkenwerk", and only that pair.

Run: `./scripts/test.ps1 -gselect=test_ability_data_v2`
Expected: FAIL in `test_funkenwerk_default_loadout_has_prism_beam`.

- [ ] **Step 3: Change the default loadout**

In `data/species/funkenwerk.tres`, replace Arc Bolt's ext_resource id with the Prism Beam id from
Task 2 as the first entry of the `specials` line. Before the change:

```
specials = Array[ExtResource("1_gwbq6")]([ExtResource("6_r0vw7"), ExtResource("7_tkbc0"), ExtResource("8_8w5p6"), ExtResource("9_repulsor_pulse")])
```

After the change:

```
specials = Array[ExtResource("1_gwbq6")]([ExtResource("13_prism_beam"), ExtResource("7_tkbc0"), ExtResource("8_8w5p6"), ExtResource("9_repulsor_pulse")])
```

Check the real ids with grep first, and use the ones in the file if they differ.

- [ ] **Step 4: Run the tests**

Run: `./scripts/test.ps1 -gselect=test_default_matchups`, then `-gselect=test_ability_data_v2` and
`-gselect=test_game_data`.
Expected: PASS. `test_default_loadouts_end_with_the_starred_ability` still sees Repulsor Pulse
on R.

Run: `./scripts/test.ps1`
Expected: all pass, 741 + 2 = 743.

- [ ] **Step 5: Lint and commit**

```bash
./scripts/lint.ps1 -Fix
./scripts/lint.ps1
git add data/species/funkenwerk.tres tests/unit/data/test_default_matchups.gd tests/unit/data/test_default_matchups.gd.uid tests/unit/data/test_ability_data_v2.gd
git commit -m "feat: Prism Beam in Funkenwerk's default loadout, so its mirror match can end

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 4: Water conversion

**Files:**
- Modify: `tests/unit/data/test_ability_data_v2.gd`
- Modify: `data/abilities/water_jet.tres`, `data/abilities/tidal_slam.tres`
- Modify: `data/species/gezeitenschlund.tres`

- [ ] **Step 1: Write the test**

In `tests/unit/data/test_ability_data_v2.gd`, add:

```gdscript
## Spec §5.2: Water Jet, Tidal Slam and Gezeitenschlund's basic attack deal Water damage.
func test_water_conversion() -> void:
	assert_eq(_ability(&"water_jet").damage_types, [D.WATER])
	assert_eq(_ability(&"tidal_slam").damage_types, [D.WATER, D.BLUDGEONING])
	var gezeitenschlund := load("res://data/species/gezeitenschlund.tres") as BeastSpeciesData
	assert_eq(gezeitenschlund.basic_attack.damage_types, [D.WATER])
```

- [ ] **Step 2: Run the test and watch it fail**

Run: `./scripts/test.ps1 -gselect=test_ability_data_v2`
Expected: FAIL in `test_water_conversion`, with `[2]`, `[2, 4]` and `[2]` instead of the Water lists.

- [ ] **Step 3: Change the data**

Change only the `damage_types` line in each file:

| File | Before | After |
|---|---|---|
| `data/abilities/water_jet.tres` | `damage_types = Array[int]([2])` | `damage_types = Array[int]([12])` |
| `data/abilities/tidal_slam.tres` | `damage_types = Array[int]([2, 4])` | `damage_types = Array[int]([12, 2])` |
| `data/species/gezeitenschlund.tres` (sub-resource `gezeitenschlund_basic`) | `damage_types = Array[int]([2])` | `damage_types = Array[int]([12])` |

Categories stay as they are: Water Jet RANGED, Tidal Slam MELEE, basic attack MELEE.

- [ ] **Step 4: Run the tests**

Run: `./scripts/test.ps1 -gselect=test_ability_data_v2`, then `-gselect=test_default_matchups`.
Expected: PASS.

Run: `./scripts/test.ps1`
Expected: all pass, 743 + 1 = 744.

- [ ] **Step 5: Lint and commit**

```bash
./scripts/lint.ps1
git add data/abilities/water_jet.tres data/abilities/tidal_slam.tres data/species/gezeitenschlund.tres tests/unit/data/test_ability_data_v2.gd
git commit -m "feat: Water Jet, Tidal Slam and Gezeitenschlund's basic attack deal Water damage

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 5: Docs

**Files:**
- Modify: `docs/superpowers/specs/2026-12-19-combat-model-v2-design.md`
- Modify: `docs/superpowers/specs/2026-12-18-team-building-design.md`

- [ ] **Step 1: Combat model v2 spec §5.3**

Replace the sentence "`BeastSpeciesData.MAX_POOL` grows from 6 to 7. Default loadouts keep 4
abilities. Power, cooldown and reach start close to comparable existing abilities and are tuned in
the balancing pass." with:

```markdown
`BeastSpeciesData.MAX_POOL` grows from 6 to 7; the new ability is the 7th pool entry of its species.
Default loadouts keep 4 abilities and stay unchanged, except one: Prism Beam replaces Arc Bolt in
Funkenwerk's default loadout. Charged is immune to Lightning, so without it two Funkenwerk could not
damage each other. A data test checks that every species can damage every species with its default
loadout. Power, cooldown and reach start close to comparable existing abilities (see the data files)
and are tuned in the balancing pass.
```

- [ ] **Step 2: Cycle 2 spec**

In `docs/superpowers/specs/2026-12-18-team-building-design.md`, add this after the table in §2
(the one with the row "Slots | 4 equipped (Q/W/E/R) out of a pool of 6 per beast"), with a blank
line before and after:

```markdown
> Superseded by Combat model v2 (`2026-12-19-combat-model-v2-design.md` §5.3): the pool holds 7 abilities.
```

- [ ] **Step 3: Commit**

```bash
git add docs/superpowers/specs/2026-12-19-combat-model-v2-design.md docs/superpowers/specs/2026-12-18-team-building-design.md
git commit -m "docs: pool of 7 and Funkenwerk's loadout in the specs

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 6: Verification

- [ ] **Step 1: Full suite and lint**

Run: `./scripts/test.ps1`
Expected: 744 passing, "All tests passed!".
Run: `./scripts/lint.ps1`
Expected: no problems.

- [ ] **Step 2: Balance comparison**

Run `./scripts/balance.ps1 -Runs 1` and `./scripts/balance.ps1 -Runs 1 -Loadouts random`. Save the
full output of both to files. The summary is at the top.
- Compare the default run with the Task 0 baseline.
- The random run is the first one in which the new abilities fight. Its ability table shows their
  win rates and damage.

Large deviations are input for `feature/stat-balancing` and are not fixed here.

- [ ] **Step 3: Stop and report**

Summarize for the user:
- what was done
- the test count
- the balance numbers before and after
- the new abilities' figures from the random run

Ask the user to test in the game:
- The loadout panel shows 7 abilities and still fits.
- Each new ability works: wind-up, area, effect, damage numbers.
- A Funkenwerk mirror match ends.
- Water Jet shows the Water colour.

Do not merge.
