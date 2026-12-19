# Beast Level UI Implementation Plan (Cycle 3.1, item 5)

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** In team select, each team gets a beast level (1–256, default 128), and the battle uses it. The
info box shows the selected beast's nine stats at that level. Hovered abilities show their cooldown
already scaled by the beast's Speed.

**Architecture:**
- `TeamMember` gets a `level` field. `TeamSelection` keeps one level per team and writes it into every
  member of that team.
- `BattleSetup.get_lineups` returns `Combatant` objects instead of bare species copies. A
  `Combatant` holds the battle copy of the species and its level.
- `BattleManager` builds each beast's `StatBlock` at that level. It also accepts a `StatConfig`, which
  the stat-balancing item needs for level-gap runs.
- A new `BeastInfo` turns a species and its `StatBlock` into text. The team select screen gets a
  level picker in each team's title row and shows that text in the info box.

**Tech Stack:** Godot 4.8 / GDScript, GUT 9.7.1, gdtoolkit.

**Spec:** `docs/superpowers/specs/2026-12-19-combat-model-v2-design.md`, sections §2 (battle level),
§8.2 (`TeamMember`, `BattleSetup`, team select) and §9 item 5.

---

## Conventions for every task

- Branch: `feature/beast-level-ui`, created from `development` in Task 0.
- Running tests, from the project root in PowerShell (or via `powershell -NoProfile -File ...` from Bash):
  - one script: `./scripts/test.ps1 -gselect=<script name>`
  - all scripts: `./scripts/test.ps1`. It runs `--import` first, so commit any new `.gd.uid` files.
  - Run tests in the foreground with a long timeout. Never leave Godot processes running.
- Lint: `./scripts/lint.ps1` (`-Fix` auto-formats). Limits:
  - Line length 100.
  - At most 20 public methods per file. Test functions and `before_each`/`after_each` count.
  - Member order: signals, enums, consts, static vars, exports, public vars, private vars, onready
    vars, functions.
- TDD: run every new or changed test and watch it fail before you change the code.
- Files use LF line endings, tabs and UTF-8. Several files contain non-ASCII characters ("–", "§",
  "—", "·", "×"), so read and write them as UTF-8.
- Commit messages end with `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`. No push, no merge.
- `core/` is pure logic. It never loads data files. `ui/` and `battle/` load `data/stat_config.tres`
  (`BeastActor.STAT_CONFIG_PATH`).

## Design decisions (made while planning)

- **`TeamMember.level = 0` means "the default level".** Godot does not write default values into
  `.tres` files, and hard-coding 128 in code would duplicate `StatConfig.default_level`. With 0 as
  the default, the existing battle files need no change. Everything that builds stats resolves 0 to
  `StatConfig.default_level`. The validator accepts 0 or 1–256. This deviates slightly from spec §8.2
  ("1–256"); Task 6 notes it in the spec.
- **Line-ups hold `Combatant`s.**
  - A level is not a property of a species. So `get_lineups` returns, per team, an
    `Array[Combatant]` of `{species (battle copy), level}`, and `BattleManager.setup` takes them.
  - The existing test call sites change mechanically: `.species`, and `Combatant.new(...)` around
    fixtures.
  - A random member's drawn beast keeps the level of its slot.
- **`BattleManager.setup` gets an optional `stat_config` argument.** It defaults to
  `data/stat_config.tres`. This lets item 6 run battles with its own config, a point from the
  stat-model review.
- **One level per team, stored in every member.**
  - `TeamSelection` holds `_levels` for OWN and ENEMY.
  - `set_level` writes the level into every member of the team.
  - A member placed into a team takes the team's level.
  - `from_setup(setup, trainer, default_level)` reads the level of a team's first member, or uses
    `default_level` when that level is 0.
  - The screen passes `StatConfig.default_level`, so the screen always works with explicit levels.
- **The level picker sits in the team column's title row:** "Your team [Level 128]" and
  "Enemy [Level 128]". It adds no height, because the screen is close to its height limit.
- **The info box shows the selected beast's stats instead of the hint.** This replaces the cleared
  hint when an own or enemy slot holds a real beast (not random, not a dummy). Everything that used
  to call `_info.clear()` calls `_show_selected_beast()` instead. Hovering an ability still shows the
  ability. Changing the level refreshes the stats. The text is six lines, grouped by attack category:

  ```
  Glutschwinge · Level 128
  HP 393
  Melee: Strength 145 / Toughness 129
  Ranged: Precision 112 / Agility 112
  Mental: Willpower 134 / Resolve 117
  Speed 107 (4.2 m/s, cooldowns ×0.98) · Reflex 62
  ```

- **Hovered abilities show the cooldown the beast really has.** That is the cooldown × the
  beast's cooldown factor, at its team's level. This was a point from the attack-categories review.
- **New tests go into new files** wherever an existing file would exceed 20 public methods:
  - `test_team_select_screen` has 18 tests.
  - `test_validate_battle_setup` has 20.
  - `test_team_selection` has 17.

## File map

| File | Change |
|---|---|
| `core/battle/team_member.gd` | `level` (0 = default) |
| `core/combat/data_validator.gd` | Member level 0 or 1–256 |
| `core/battle/combatant.gd` | New: species copy + level |
| `core/battle/battle_setup.gd` | `get_lineups` returns `Combatant`s. Random draws keep the level. |
| `battle/battle_manager.gd` | Takes `Combatant`s, builds stats at their level, optional `stat_config` |
| `core/battle/team_selection.gd` | Team levels: `get_level`, `set_level`, `from_setup(..., default_level)` |
| `core/combat/beast_info.gd` | New: stats text |
| `core/combat/ability_info.gd` | `describe(..., cooldown_factor)` |
| `ui/team_select/ability_info_box.gd` | `show_beast`; `show_ability(..., cooldown_factor)` |
| `ui/team_select/team_select_screen.gd` | Level pickers, stats in the info box, scaled cooldowns |
| Tests | see each task |
| `docs/superpowers/specs/2026-12-19-combat-model-v2-design.md` | §8.2 notes |

---

### Task 0: Branch and baseline

- [ ] **Step 1: Branch**

```bash
git checkout development
git status --short        # expected: empty
git checkout -b feature/beast-level-ui
```

- [ ] **Step 2: Baseline**

Run: `./scripts/test.ps1`
Expected: `Passing Tests 744`, "All tests passed!".

---

### Task 1: `TeamMember.level` and its validation

**Files:**
- Modify: `core/battle/team_member.gd`
- Modify: `core/combat/data_validator.gd`
- Modify: `tests/unit/battle/test_team_member.gd`

- [ ] **Step 1: Write the tests**

Append to `tests/unit/battle/test_team_member.gd`. Check its `Fx` preload and helpers first:

```gdscript
func test_level_defaults_to_the_default_level_marker() -> void:
	assert_eq(TeamMember.new().level, 0, "0 = StatConfig.default_level")


## Combat model v2 spec §2: a beast level is 1–256; 0 stands for the default level.
func test_validator_checks_the_member_level() -> void:
	for level in [0, 1, 256]:
		var setup := Fx.battle_setup([Fx.team_setup(1), Fx.team_setup(1, TrainerProfile.new())])
		setup.teams[0].members[0].level = level
		assert_eq(DataValidator.validate_battle_setup(setup), [] as Array[String], str(level))
	for level in [-1, 257]:
		var setup := Fx.battle_setup([Fx.team_setup(1), Fx.team_setup(1, TrainerProfile.new())])
		setup.teams[0].members[0].level = level
		var errors := DataValidator.validate_battle_setup(setup)
		assert_eq(errors.size(), 1, str(level))
		if errors.size() == 1:
			assert_string_contains(errors[0], "level")
```

If the file has no `const Fx = preload("res://tests/helpers/fixtures.gd")`, add it.

- [ ] **Step 2: Run the tests and watch them fail**

Run: `./scripts/test.ps1 -gselect=test_team_member`
Expected: FAIL, because `level` does not exist yet.

- [ ] **Step 3: Add the field and the check**

In `core/battle/team_member.gd`, add this after `dummy_type`:

```gdscript
## Beast level 1–256 (Combat model v2 spec §2); 0 = StatConfig.default_level. The team select
## screen sets one level per team.
@export_range(0, 256) var level := 0
```

In `core/combat/data_validator.gd`, in `_validate_team`, check the level of every non-null member,
including random members and dummies. Put the check first in the loop, before the
`if member != null and member.random: continue`:

```gdscript
	for member in team.members:
		if member != null and member.level != 0:
			if member.level < StatFormula.MIN_LEVEL or member.level > StatFormula.MAX_LEVEL:
				errors.append(
					(
						"%s: level must be 0 (default) or %d-%d, is %d"
						% [label, StatFormula.MIN_LEVEL, StatFormula.MAX_LEVEL, member.level]
					)
				)
		if member != null and member.random:
			continue
```

Keep the rest of the loop unchanged.

- [ ] **Step 4: Run the tests**

Run: `./scripts/test.ps1 -gselect=test_team_member`, then `-gselect=test_validate_battle_setup`.
Expected: PASS.

- [ ] **Step 5: Lint and commit**

```bash
./scripts/lint.ps1 -Fix
./scripts/lint.ps1
git add core/battle/team_member.gd core/combat/data_validator.gd tests/unit/battle/test_team_member.gd
git commit -m "feat: beast level per team member

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 2: Line-ups of `Combatant`s, and battles at their level

This task is one atomic switch. `battle_scene.gd` passes `get_lineups()` straight to
`BattleManager.setup`, so both change together. Commit once, at the end.

**Files:**
- Create: `core/battle/combatant.gd`
- Modify: `core/battle/battle_setup.gd`
- Modify: `battle/battle_manager.gd`
- Modify: `tests/helpers/fixtures.gd` (`ids`)
- Modify: `tests/unit/battle/test_battle_setup.gd`, `tests/battle/test_battle_manager.gd`,
  `tests/ui/test_team_select_screen.gd` (the practice test)

- [ ] **Step 1: Create `Combatant`**

`core/battle/combatant.gd`:

```gdscript
class_name Combatant
extends RefCounted
## One beast of a battle line-up (BattleSetup.get_lineups, BattleManager.setup): the battle
## copy of its species and its level (Combat model v2 spec §8.2).

var species: BeastSpeciesData
## 1–256; 0 = StatConfig.default_level.
var level: int


func _init(beast: BeastSpeciesData, beast_level: int = 0) -> void:
	species = beast
	level = beast_level
```

- [ ] **Step 2: Write the new tests**

In `tests/unit/battle/test_battle_setup.gd`, add:

```gdscript
func test_lineups_carry_the_member_level() -> void:
	var team := Fx.team_setup(2)
	team.members[0].level = 140
	var combatants: Array = Fx.battle_setup([team, Fx.team_setup(1, TrainerProfile.new())]).get_lineups()[0]
	assert_true(combatants[0] is Combatant)
	assert_eq(combatants[0].level, 140)
	assert_eq(combatants[1].level, 0, "default level")


func test_a_drawn_random_member_keeps_its_slot_level() -> void:
	var member := TeamMember.random_pick()
	member.level = 77
	var setup := _player_team([member])
	var combatant: Combatant = setup.get_lineups(_roster(), _rng(1))[0][0]
	assert_eq(combatant.level, 77)
```

`./scripts/lint.ps1 -Fix` wraps the long line.

In `tests/battle/test_battle_manager.gd`:
- `_start` wraps each fixture: `team.append(Combatant.new(Fx.species()))`.
- The setup call near line 120 becomes
  `[[Combatant.new(Fx.species())], [Combatant.new(Fx.dummy_species())]]`.
- Add:

```gdscript
func test_spawns_each_beast_at_its_level() -> void:
	var stat_config := StatConfig.new()
	stat_config.default_level = 90
	_manager = BattleManager.new()
	add_child_autofree(_manager)
	var teams := [[Combatant.new(Fx.species(), 140)], [Combatant.new(Fx.species())]]
	_manager.setup(_arena, _controller, teams, CombatConfig.new(), stat_config)
	var actors := _manager.get_actors()
	assert_eq(actors[0].state.stats.level, 140)
	assert_eq(actors[1].state.stats.level, 90, "level 0 = the config's default level")
```

- [ ] **Step 3: Run the tests and watch them fail**

Run: `./scripts/test.ps1 -gselect=test_battle_setup`, then `-gselect=test_battle_manager`.
Expected: FAIL. The line-ups still hold species, and `setup` does not take a `stat_config`.

- [ ] **Step 4: `BattleSetup`**

In `core/battle/battle_setup.gd`:
- In the `get_lineups` doc comment, replace "Every entry is a battle copy of the member's species
  whose specials are the member's loadout." with: "Every entry is a Combatant: a battle copy of the
  member's species, whose specials are the member's loadout, and the member's level."
- Change "One Array of BeastSpeciesData per team" to "One Array of Combatant per team".
- In `_resolved_team`, keep the slot's level for a drawn beast:

```gdscript
		used.append(drawn.id)
		var drawn_member := TeamMember.of(drawn)
		drawn_member.level = member.level
		copy.members.append(drawn_member)
```

- In `_team_lineup`:

```gdscript
static func _team_lineup(team: TeamSetup) -> Array:
	var lineup: Array[Combatant] = []
	for member in team.members:
		var copy := _battle_copy(member.species, member.get_loadout())
		if copy.training_dummy:
			_make_dummy(copy, member.dummy_type)
		lineup.append(Combatant.new(copy, member.level))
	return lineup
```

- [ ] **Step 5: `BattleManager`**

In `battle/battle_manager.gd`:
- Add the field `var _stat_config: StatConfig` after `var _config: CombatConfig`.
- Change `setup`:

```gdscript
## [param teams]: one Array of Combatant per team (index = team id), see
## BattleSetup.get_lineups. [param config] defaults to data/combat_config.tres,
## [param stat_config] to data/stat_config.tres.
func setup(
	arena: Arena,
	controller: BeastAIController,
	teams: Array,
	config: CombatConfig = null,
	stat_config: StatConfig = null,
) -> void:
	_arena = arena
	_controller = controller
	_config = config if config != null else load(COMBAT_CONFIG_PATH) as CombatConfig
	_stat_config = (
		stat_config if stat_config != null else load(BeastActor.STAT_CONFIG_PATH) as StatConfig
	)
```

  Keep the rest of `setup` as it is.
- Change `_spawn`:

```gdscript
func _spawn(combatant: Combatant, team: int, index: int, count: int) -> void:
	var level := combatant.level if combatant.level > 0 else _stat_config.default_level
	var actor: BeastActor = ACTOR_SCENE.instantiate()
	actor.setup(
		combatant.species, team, StatBlock.compute(combatant.species, level, _stat_config)
	)
```

  The rest of `_spawn` stays the same.

- [ ] **Step 6: Update the remaining call sites**

`tests/helpers/fixtures.gd`: `ids` must accept `Combatant`s too:

```gdscript
## The ids of [param items]: resources with an id, or Combatants (their species' id).
static func ids(items: Array) -> Array:
	return items.map(
		func(item: Object) -> StringName:
			return (item as Combatant).species.id if item is Combatant else item.get("id")
	)
```

`tests/unit/battle/test_battle_setup.gd`: every `get_lineups()[i][j]` that is used as a species
becomes `.species`. For example:

```gdscript
	var copy: BeastSpeciesData = _player_team([TeamMember.of(beast, chosen)]).get_lineups()[0][0].species
```

Use `grep -n "get_lineups" tests/unit/battle/test_battle_setup.gd` to find them all. `Fx.ids(...)`
calls need no change.

`tests/ui/test_team_select_screen.gd`, `test_fight_against_two_dummies_is_a_practice_battle`:

```gdscript
	for team in lineups.size():
		for combatant: Combatant in lineups[team]:
			var stats := StatBlock.compute(combatant.species, config.default_level, config)
			beasts.append(BeastState.new(combatant.species, team, stats))
```

Then run `grep -rn "get_lineups\|_manager.setup\|manager.setup" --include=*.gd battle ui tools tests`
and check every hit. `battle/battle_scene.gd` passes `get_lineups()` straight through and needs no
change.

- [ ] **Step 7: Run the tests**

Run `-gselect=test_battle_setup`, `-gselect=test_battle_manager` and `-gselect=test_battle_scene`.
Expected: PASS.

Run: `./scripts/test.ps1`
Expected: all pass, 744 + 2 (Task 1) + 3 = 749.

- [ ] **Step 8: Lint and commit**

```bash
./scripts/lint.ps1 -Fix
./scripts/lint.ps1
git add core/battle/combatant.gd core/battle/combatant.gd.uid core/battle/battle_setup.gd battle/battle_manager.gd tests
git commit -m "feat: battles spawn every beast at its team member's level

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 3: Team levels in `TeamSelection`

**Files:**
- Modify: `core/battle/team_selection.gd`
- Create: `tests/unit/battle/test_team_selection_level.gd`

- [ ] **Step 1: Write the tests**

Before writing them, read `tests/unit/battle/test_team_selection.gd` for its helpers. Then create
`tests/unit/battle/test_team_selection_level.gd`:

```gdscript
extends GutTest
## Tests for the beast level per team in TeamSelection (Combat model v2 spec §2, §8.2).

const Fx = preload("res://tests/helpers/fixtures.gd")
const OWN := TeamSelection.OWN
const ENEMY := TeamSelection.ENEMY


func _setup(own_level: int, enemy_level: int) -> BattleSetup:
	var own := Fx.team_setup(2)
	var enemy := Fx.team_setup(2, TrainerProfile.new())
	for member in own.members:
		member.level = own_level
	for member in enemy.members:
		member.level = enemy_level
	return Fx.battle_setup([own, enemy])


func test_team_levels_come_from_the_setup() -> void:
	var selection := TeamSelection.from_setup(_setup(140, 90), TrainerProfile.new(), 128)
	assert_eq(selection.get_level(OWN), 140)
	assert_eq(selection.get_level(ENEMY), 90)


func test_an_unset_level_becomes_the_default_level() -> void:
	var selection := TeamSelection.from_setup(_setup(0, 0), TrainerProfile.new(), 128)
	assert_eq(selection.get_level(OWN), 128)
	assert_eq(selection.get_member(OWN, 0).level, 128, "members get it spelled out")


func test_setting_a_level_changes_every_member_of_the_team() -> void:
	var selection := TeamSelection.from_setup(_setup(0, 0), TrainerProfile.new(), 128)
	selection.set_level(ENEMY, 200)
	assert_eq(selection.get_level(ENEMY), 200)
	for slot in selection.get_slot_count(ENEMY):
		assert_eq(selection.get_member(ENEMY, slot).level, 200)
	assert_eq(selection.get_member(OWN, 0).level, 128, "the other team keeps its level")


func test_a_placed_beast_takes_its_team_level() -> void:
	var selection := TeamSelection.from_setup(_setup(0, 0), TrainerProfile.new(), 128)
	selection.set_level(ENEMY, 60)
	selection.select(ENEMY, 1)
	assert_true(selection.put_random())
	assert_eq(selection.get_member(ENEMY, 1).level, 60)


func test_the_battle_setup_carries_the_levels() -> void:
	var selection := TeamSelection.from_setup(_setup(0, 0), TrainerProfile.new(), 128)
	selection.set_level(OWN, 150)
	var setup := selection.to_battle_setup()
	for member in setup.teams[OWN].members:
		assert_eq(member.level, 150)
	for member in setup.teams[ENEMY].members:
		assert_eq(member.level, 128)
```

Check that `Fx.team_setup(size, trainer)` gives members a non-empty pool, so `put_random` and
`_own_copy` behave as they do in `test_team_selection.gd`. If `put_random` needs something else
there (for example an enemy slot), follow that file's pattern.

- [ ] **Step 2: Run the tests and watch them fail**

Run: `./scripts/test.ps1 -gselect=test_team_selection_level`
Expected: FAIL. `from_setup` does not take 3 arguments, and `get_level` does not exist.

- [ ] **Step 3: Implement**

In `core/battle/team_selection.gd`:
- Add a field after `_slots`:

```gdscript
## Beast level per team (OWN, ENEMY), written into every member of the team; 0 = unset
## (only when from_setup got no default level).
var _levels: Array[int] = [0, 0]
```

- `from_setup` takes `default_level: int = 0` as a third parameter. Document it: "[param
  default_level] is used for a team whose first member has level 0 (StatConfig.default_level)".
  After `selection._slots = [own_slots, enemy_slots]`, add:

```gdscript
	selection._levels = [
		_team_level(setup.teams[own], default_level),
		_team_level(setup.teams[enemy], default_level),
	]
	for team in [OWN, ENEMY]:
		selection._apply_level(team)
```

- New public functions, placed after `get_member`:

```gdscript
## Beast level of [param team].
func get_level(team: int) -> int:
	return _levels[team]


## Sets the beast level of [param team] (1–256): every member now, and members placed later.
func set_level(team: int, level: int) -> void:
	assert(level >= StatFormula.MIN_LEVEL and level <= StatFormula.MAX_LEVEL, "level 1-256")
	_levels[team] = level
	_apply_level(team)
```

- In `_place`, set the level before storing the member:

```gdscript
func _place(member: TeamMember) -> void:
	member.level = _levels[_selected_team]
	_slots[_selected_team][_selected_slot] = member
	_select_next_empty()
```

- New private functions, placed with the other private functions:

```gdscript
func _apply_level(team: int) -> void:
	for member: TeamMember in _slots[team]:
		if member != null:
			member.level = _levels[team]


## The level of the first member of [param team] that has one; else [param default_level].
static func _team_level(team: TeamSetup, default_level: int) -> int:
	for member in team.members:
		if member != null and member.level > 0:
			return member.level
	return default_level
```

- In `_copy`, add `copy.level = member.level`.

Check whether other methods create members without `_place`, such as `put_species`, `put_random`
or `put_dummy`. If one of them stores a member some other way, give it the team level too.

- [ ] **Step 4: Run the tests**

Run `-gselect=test_team_selection` (this also matches `_level` and `_loadout`).
Expected: PASS.

Run: `./scripts/test.ps1`
Expected: all pass, 749 + 5 = 754.

- [ ] **Step 5: Lint and commit**

```bash
./scripts/lint.ps1 -Fix
./scripts/lint.ps1
git add core/battle/team_selection.gd tests/unit/battle/test_team_selection_level.gd tests/unit/battle/test_team_selection_level.gd.uid
git commit -m "feat: one beast level per team in the team selection

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 4: Stats text and scaled cooldowns

**Files:**
- Create: `core/combat/beast_info.gd`
- Create: `tests/unit/combat/test_beast_info.gd`
- Modify: `core/combat/ability_info.gd`
- Modify: `tests/unit/combat/test_ability_info.gd`

- [ ] **Step 1: Write the tests**

`tests/unit/combat/test_beast_info.gd`:

```gdscript
extends GutTest
## Tests for BeastInfo: the stats text of the team select info box (Combat model v2 spec §8.2).

const Fx = preload("res://tests/helpers/fixtures.gd")


func _stats() -> StatBlock:
	var values: Array[int] = [393, 145, 129, 112, 112, 134, 117, 107, 62]
	return StatBlock.new(128, values, 1.0, 4.2, 0.98, 112)


func test_describe_lists_the_stats_by_category() -> void:
	var species := Fx.species()
	species.display_name = "Glutschwinge"
	var expected := "\n".join(
		[
			"Glutschwinge · Level 128",
			"HP 393",
			"Melee: Strength 145 / Toughness 129",
			"Ranged: Precision 112 / Agility 112",
			"Mental: Willpower 134 / Resolve 117",
			"Speed 107 (4.2 m/s, cooldowns ×0.98) · Reflex 62",
		]
	)
	assert_eq(BeastInfo.describe(species, _stats()), expected)
```

Append to `tests/unit/combat/test_ability_info.gd`. Use the file's existing helpers or `Fx` to
build an ability:

```gdscript
func test_describe_scales_the_cooldown_by_the_cooldown_factor() -> void:
	var ability := Fx.ability(&"strike", [DamageType.Type.SLASHING], 10.0, 7.0)
	assert_string_contains(AbilityInfo.describe(ability, 0.95), "Cooldown 7 s")
	assert_string_contains(AbilityInfo.describe(ability, 0.95, 1.2), "Cooldown 8.4 s")
```

If `test_ability_info.gd` has no `Fx` preload, add `const Fx = preload("res://tests/helpers/fixtures.gd")`.

- [ ] **Step 2: Run the tests and watch them fail**

Run `-gselect=test_beast_info`, then `-gselect=test_ability_info`.
Expected: FAIL. `BeastInfo` is unknown, and `describe` takes 2 arguments.

- [ ] **Step 3: Implement**

`core/combat/beast_info.gd`:

```gdscript
class_name BeastInfo
extends RefCounted
## Text for the team select info box (Combat model v2 spec §8.2): a beast's nine stats at its
## level, grouped by attack category, with what Speed means in battle.


## Six lines: name and level, HP, the three attack / defence pairs, Speed (move speed and
## cooldown factor) and Reflex.
static func describe(species: BeastSpeciesData, stats: StatBlock) -> String:
	var lines: Array[String] = [
		"%s · Level %d" % [species.display_name, stats.level],
		"HP %d" % stats.get_value(Stat.Type.HP),
		_pair("Melee", stats, Stat.Type.STRENGTH, Stat.Type.TOUGHNESS),
		_pair("Ranged", stats, Stat.Type.PRECISION, Stat.Type.AGILITY),
		_pair("Mental", stats, Stat.Type.WILLPOWER, Stat.Type.RESOLVE),
		(
			"Speed %d (%s m/s, cooldowns ×%s) · Reflex %d"
			% [
				stats.get_value(Stat.Type.SPEED),
				_num(stats.move_speed),
				_num(stats.cooldown_factor),
				stats.get_value(Stat.Type.REFLEX),
			]
		),
	]
	return "\n".join(lines)


static func _pair(category: String, stats: StatBlock, attack: int, defence: int) -> String:
	return (
		"%s: %s %d / %s %d"
		% [
			category,
			Stat.display_name(attack),
			stats.get_value(attack),
			Stat.display_name(defence),
			stats.get_value(defence),
		]
	)


## [param value] with up to 2 decimals and no trailing zeros: 4.20 → "4.2".
static func _num(value: float) -> String:
	return ("%.2f" % value).rstrip("0").rstrip(".")
```

In `core/combat/ability_info.gd`, `describe` takes a third parameter. In its doc comment, add
"[param cooldown_factor]: the user's StatBlock.cooldown_factor (1 = the base cooldown)."

```gdscript
static func describe(ability: AbilityData, heal_decay: float, cooldown_factor := 1.0) -> String:
```

Show `_num(ability.cooldown * cooldown_factor)` instead of `_num(ability.cooldown)`.

- [ ] **Step 4: Run the tests**

Run `-gselect=test_beast_info` and `-gselect=test_ability_info`. Expected: PASS.
Run: `./scripts/test.ps1`. Expected: all pass, 754 + 2 = 756.

- [ ] **Step 5: Lint and commit**

```bash
./scripts/lint.ps1 -Fix
./scripts/lint.ps1
git add core/combat/beast_info.gd core/combat/beast_info.gd.uid core/combat/ability_info.gd tests/unit/combat/test_beast_info.gd tests/unit/combat/test_beast_info.gd.uid tests/unit/combat/test_ability_info.gd
git commit -m "feat: stats text per beast and cooldowns scaled by Speed in the ability info

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 5: Team select: level pickers and stats in the info box

**Files:**
- Modify: `ui/team_select/ability_info_box.gd`
- Modify: `ui/team_select/team_select_screen.gd`
- Create: `tests/ui/test_team_select_levels.gd`
- Modify: `tests/ui/test_team_select_screen.gd` (`test_putting_something_into_a_slot_clears_the_ability_info`)

- [ ] **Step 1: Write the tests**

Create `tests/ui/test_team_select_levels.gd`. Copy `after_each`, `_spawn`, `_window_size`, `_click`
and `_species` from `tests/ui/test_team_select_screen.gd`.

```gdscript
extends GutTest
## Tests for the beast level per team on the team select screen (Combat model v2 spec §8.2).

const SCENE := preload("res://ui/team_select/team_select_screen.tscn")
const OWN := TeamSelection.OWN
const ENEMY := TeamSelection.ENEMY

# after_each, _spawn, _window_size, _click, _species: copied from test_team_select_screen.gd


func _stat_config() -> StatConfig:
	return load(BeastActor.STAT_CONFIG_PATH) as StatConfig


func test_both_teams_start_at_the_default_level() -> void:
	var screen := await _spawn()
	var default_level := _stat_config().default_level
	for team in [OWN, ENEMY]:
		assert_eq(screen.get_level_picker(team).value, float(default_level))
		assert_eq(screen.get_selection().get_level(team), default_level)


func test_the_level_picker_sets_the_team_level() -> void:
	var screen := await _spawn()
	screen.get_level_picker(ENEMY).value = 200
	assert_eq(screen.get_selection().get_level(ENEMY), 200)
	assert_eq(screen.get_selection().get_member(ENEMY, 0).level, 200)
	assert_eq(screen.get_selection().get_level(OWN), _stat_config().default_level)


func test_the_info_box_shows_the_selected_beast_at_its_level() -> void:
	var screen := await _spawn()
	_click(screen.get_slot_card(OWN, 0))
	var text := screen.get_info_box().get_text()
	assert_true(text.begins_with("Glutschwinge · Level %d" % _stat_config().default_level), text)
	screen.get_level_picker(OWN).value = 200
	assert_true(screen.get_info_box().get_text().begins_with("Glutschwinge · Level 200"))


func test_a_hovered_ability_shows_the_cooldown_at_the_beast_speed() -> void:
	var screen := await _spawn()
	_click(screen.get_slot_card(OWN, 0))
	var glut := _species("glutschwinge")
	var ability: AbilityData = glut.ability_pool[0]
	var config := _stat_config()
	var stats := StatBlock.compute(glut, config.default_level, config)
	var cooldown := ("%.2f" % (ability.cooldown * stats.cooldown_factor)).rstrip("0").rstrip(".")
	screen.get_loadout_panel().get_ability_buttons()[0].mouse_entered.emit()
	assert_string_contains(screen.get_info_box().get_text(), "Cooldown %s s" % cooldown)
```

The default battle (`data/battles/default.tres`) puts Glutschwinge in OWN 0, so
`test_it_starts_with_the_default_battle` asserts it. `ability_pool[0]` is the first loadout button.

In `tests/ui/test_team_select_screen.gd`, rename `test_putting_something_into_a_slot_clears_the_ability_info`
to `test_putting_something_into_a_slot_replaces_the_ability_info` and change its four assertions to
the new rule. The info box shows the selected slot's beast stats, or the hint for random, dummy and
empty slots:
- "roster tile": `assert_true(info.get_text().begins_with("Felsbrecher · Level"), "roster tile")`.
  The selection stays on OWN 1 because every slot is full.
- "random": stays `AbilityInfoBox.HINT`.
- "dummy": stays `AbilityInfoBox.HINT`.
- "dummy type": OWN 0 (Glutschwinge) is selected, so
  `assert_true(info.get_text().begins_with("Glutschwinge · Level"), "dummy type")`.

Check these expectations against what the test does before the assertions. If a selection lands
somewhere else, follow the rule above and say so in your report.

- [ ] **Step 2: Run the tests and watch them fail**

Run: `./scripts/test.ps1 -gselect=test_team_select_levels`
Expected: FAIL, because `get_level_picker` does not exist.

- [ ] **Step 3: `AbilityInfoBox`**

In `ui/team_select/ability_info_box.gd`:
- Update the class doc. It shows "Hover info for an ability ... or the stats of the selected beast
  (BeastInfo.describe)."
- `show_ability` gets a last parameter `cooldown_factor := 1.0` and passes it to
  `AbilityInfo.describe(ability, heal_decay, cooldown_factor)`.
- New:

```gdscript
## Shows the nine stats of [param species] at [param stats]' level.
func show_beast(species: BeastSpeciesData, stats: StatBlock) -> void:
	_label.text = BeastInfo.describe(species, stats)
```

- [ ] **Step 4: `TeamSelectScreen`**

In `ui/team_select/team_select_screen.gd`:
- Add fields `var _stat_config: StatConfig` and `var _level_pickers: Array[SpinBox] = [null, null]`.
- In `_ready`, load the config before the selection is built, and pass the default level:

```gdscript
	_stat_config = load(BeastActor.STAT_CONFIG_PATH) as StatConfig
	...
	_selection = TeamSelection.from_setup(
		_start_setup(), load(DEFAULT_TRAINER), _stat_config.default_level
	)
	...
	_build()
	_refresh()
	_show_selected_beast()
```

- New public getter, next to the others:

```gdscript
## The beast level picker of [param team] (TeamSelection.OWN or ENEMY).
func get_level_picker(team: int) -> SpinBox:
	return _level_pickers[team]
```

- In `_build_team_column`, replace `column.add_child(_make_label(title, 20))` with a title row:

```gdscript
	var header := HBoxContainer.new()
	var label := _make_label(title, 20)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(label)
	header.add_child(_build_level_picker(team))
	column.add_child(header)
```

```gdscript
## A level picker (1–256) in the title row: one beast level for the whole team.
func _build_level_picker(team: int) -> SpinBox:
	var picker := SpinBox.new()
	picker.min_value = StatFormula.MIN_LEVEL
	picker.max_value = StatFormula.MAX_LEVEL
	picker.step = 1
	picker.prefix = "Level"
	picker.value = _selection.get_level(team)
	picker.value_changed.connect(_on_level_changed.bind(team))
	_level_pickers[team] = picker
	return picker


func _on_level_changed(value: float, team: int) -> void:
	_selection.set_level(team, roundi(value))
	_show_selected_beast()
```

- Replace every `_info.clear()` in the handlers (`_on_card_pressed`, `_on_tile_pressed`,
  `_on_random_pressed`, `_on_dummy_pressed`, `_on_dummy_type_picked`) with `_show_selected_beast()`.
  Keep the order: the call comes before `_refresh()`, as `_info.clear()` did.
- New:

```gdscript
## Shows the stats of the selected beast at its team's level, or the hint when the selected
## slot is empty, random or a training dummy.
func _show_selected_beast() -> void:
	var member := _selection.get_selected_member()
	if member == null or member.random or member.species.training_dummy:
		_info.clear()
		return
	_info.show_beast(member.species, _stats_of(member, _selection.get_selected_team()))


func _stats_of(member: TeamMember, team: int) -> StatBlock:
	return StatBlock.compute(member.species, _selection.get_level(team), _stat_config)
```

- In `_on_ability_hovered`, pass the cooldown factor as the last argument:

```gdscript
	var stats := _stats_of(member, _selection.get_selected_team())
	_info.show_ability(
		ability, member.species.creature_types, opponents, _chart, _heal_decay, stats.cooldown_factor
	)
```

- [ ] **Step 5: Run the tests**

Run `-gselect=test_team_select` (this matches the screen and level files) and `-gselect=test_loadout_panel`.
Expected: PASS, including the layout tests `test_the_layout_fits_with_...`.

If a layout test fails on the width because of the title row, set
`picker.custom_minimum_size.x = 0` and shorten the prefix to "Lv". Run again. If it still fails,
report the measured values (DONE_WITH_CONCERNS). Do not rebuild the layout.

Run: `./scripts/test.ps1`
Expected: all pass, 756 + 4 = 760.

- [ ] **Step 6: Lint and commit**

```bash
./scripts/lint.ps1 -Fix
./scripts/lint.ps1
git add ui/team_select tests/ui
git commit -m "feat: beast level per team and the selected beast's stats in team select

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 6: Spec notes

**Files:**
- Modify: `docs/superpowers/specs/2026-12-19-combat-model-v2-design.md`

- [ ] **Step 1: §8.2**

Replace the `TeamMember`, `BattleSetup` row with:

```markdown
| `TeamMember`, `BattleSetup` | `level` per member (1–256; 0 = `StatConfig.default_level`, so battle files need no level). `BattleSetup.get_lineups` returns a `Combatant` (battle copy of the species + level) per beast; `BattleManager` builds its `StatBlock` at that level and takes an optional `StatConfig` |
```

Replace the "Team select" row with:

```markdown
| Team select | Beast level per team (default 128) in each team's title row, separate from the trainer level. The info box shows the selected beast's nine stats at that level (`BeastInfo`), and hovered abilities show their cooldown scaled by the beast's Speed |
```

- [ ] **Step 2: Commit**

```bash
git add docs/superpowers/specs/2026-12-19-combat-model-v2-design.md
git commit -m "docs: level plumbing and team select stats in the spec

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 7: Verification

- [ ] **Step 1: Full suite and lint**

Run: `./scripts/test.ps1`
Expected: 760 passing, "All tests passed!".
Run: `./scripts/lint.ps1`
Expected: no problems.

- [ ] **Step 2: Balance run**

Run `./scripts/balance.ps1 -Runs 1` and save the full output. Every battle still runs at the default
level, so the numbers should match the new-abilities run within the usual noise:
- average 25.8 s, 0 timeouts
- Dornranke 71.7, Funkenwerk 56.7, Felsbrecher 50.0, Aschmotte 45.0, Gezeitenschlund 43.3,
  Glutschwinge 33.3 %

A large shift points to a plumbing bug, for example a wrong level.

- [ ] **Step 3: Stop and report**

Summarize for the user what was done, the test count and the balance numbers. Ask them to test in
the game:
- the level pickers next to "Your team" and "Enemy"
- the stats in the info box when a beast is selected, and how they change with the level
- a battle with a level gap, e.g. own 140 vs enemy 128: the higher team should clearly win
- the hovered cooldowns

Do not merge.
