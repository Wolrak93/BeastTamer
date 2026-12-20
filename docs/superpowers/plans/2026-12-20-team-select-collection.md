# Team Select from Collection Implementation Plan (Cycle 3.2, item 5)

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** The player's team is made of beasts from the save's collection (with their own level, IVs,
training and loadout), every enemy fights as a throw-away individual beast, and the enemy level
starts at the own team's average level.

**Architecture:** `TeamMember` gets a `beast` (not exported); for own members it is the collection's
object itself. `BattleSetup.individual_beasts` makes `resolved()` give every other member a throw-away
`BeastInstance`, and the line-ups take level, IVs, training and loadout from the beast.
`TeamSelection` takes the own beasts as an optional argument of `from_setup`, places beasts with
`put_beast`, and edits a beast's loadout in place. A small `CollectionTeam` translates between the
save's team (beast ids) and the selection. The team select screen shows the own beasts while an own
slot is selected and the species roster while an enemy slot is selected. It keeps only the enemy level
picker, previews the real stats, and saves after every team or loadout change.

**Tech Stack:** Godot 4.8 / GDScript, GUT 9.7.1, gdtoolkit.

**Spec:** `docs/superpowers/specs/2026-12-20-individual-beasts-design.md` §7.1, §8.3, §9 item 5.

---

## Conventions for every task

- Branch: `feature/team-select-collection`, created from `development` in Task 0.
- Tests run from the project root in PowerShell. The Bash tool cannot run `.ps1` files directly; it can
  call `powershell -NoProfile -ExecutionPolicy Bypass -File ./scripts/test.ps1 ...`.
  - one script: `./scripts/test.ps1 -gselect=<script name>`
  - all: `./scripts/test.ps1`. It runs `--import` first, which creates `.gd.uid` files next to new
    scripts; commit them. The full suite takes over 2 minutes: use a long timeout.
- Lint: `./scripts/lint.ps1` (`-Fix` auto-formats). Limits:
  - line length 100;
  - at most 20 public methods per file (test functions, `before_each` and `after_each` count);
  - at most 6 returns per function;
  - member order: signals, enums, consts, static vars, exports, public vars, private vars, onready
    vars, functions.
- TDD: run every new test and watch it fail before you write the production code. Report the failure
  you saw. Changed existing tests also run before and after.
- LF line endings, tabs, valid UTF-8. Doc comments contain `§`, `·`, `–`; when writing files with a
  script, write UTF-8 explicitly.
- Commit messages end with `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`. No push, no
  merge.
- **Tests never write to `user://saves`.** Screen tests set `GameSession.save_data` to a save built in
  memory and leave `GameSession.active_slot` at 0, so `GameSession.save()` writes nothing. Every such
  test resets `GameSession.save_data = null` in `after_each`.

## Design decisions (made while planning)

- **The own team comes from the save, the enemy from the setup.** The screen passes the save's team
  beasts to `TeamSelection.from_setup(setup, trainer, default_level, own_beasts)`. When `own_beasts`
  is not empty, the own slots hold these beasts; otherwise they come from the setup as before.
  Species members in the own team stay possible in core (tests, data battles), but the screen never
  offers them.
- **Slot count:** the own slot count is the size of the setup's own team: the last fight's setup, or
  `data/battles/default.tres`. Team size is never hard-coded.
- **`TeamSelection` is at 19 of 20 public methods.** It gains only `put_beast`. "Is this beast
  already in the team?" becomes an optional second argument of `is_used(species, instance)`. The
  save ↔ selection helpers (`beasts_of`, `ids_of`, `average_level`) live in the new static class
  `CollectionTeam` (`core/collection/`).
- **"The same beast"** is compared by object, not by id. Collection beasts are unique objects, and
  throw-away beasts all have id 0. Two beasts of one species may share a team (spec decision), so the
  validator's "same species twice" rule skips beast members and checks "same beast twice" instead.
- **Spelled-out loadouts.** Placing a beast with an empty loadout fills in the species' default
  loadout (when it has a pool), as `put_species` does for species. Its meaning is unchanged: empty
  means the default.
- **Enemy level.** On a fresh selection (no previous fight in the session), the enemy level is the
  rounded average level of the own beasts. When the screen restores the last fight's selection, the
  enemy keeps the level the player chose. Otherwise every return from a battle would reset a manual
  enemy level. The spec text is adjusted in Task 8.
- **Enemy stat preview.** The enemy preview keeps showing placeholder stats at the enemy level: the
  enemy's genomes are only rolled when the battle starts.
- **Autosave.** The screen writes the team ids into the save and calls `GameSession.save()` after a
  beast is placed, after a loadout change and before FIGHT (spec §6.5). Without an active slot this
  writes nothing.
- **Started without a save** (scene run from the editor): the screen uses an unsaved starter
  collection (`StarterCollection.create_save`). It is never saved.
- **`XpConfig.PATH`.** The battle scene needs the live XP config for enemy instances, so its path
  becomes `XpConfig.PATH` (next to `Roster.SPECIES_DIR`); `GameSession` uses it too.
- **Not in this branch:**
  - the "Collection" button: the collection screen comes in item 7;
  - XP after battles: item 6;
  - `balance.ps1 -RandomGenomes`: item 8.

## File map

| File | Change |
|---|---|
| `core/battle/team_member.gd` | `beast`, `of_beast`, `get_level`, `get_chosen_loadout`, `get_display_name`; `get_loadout` reads the beast |
| `core/progression/xp_config.gd` | `PATH` |
| `battle/session/game_session.gd` | uses `XpConfig.PATH` |
| `core/battle/battle_setup.gd` | `individual_beasts`; `resolved()` takes configs and gives instances; line-ups from the beast |
| `core/combat/data_validator.gd` | beast members: chosen loadout, same species allowed, same beast twice refused |
| `core/battle/team_selection.gd` | `own_beasts` in `from_setup`, `put_beast`, `is_used(species, instance)`, loadout edits in place, `individual_beasts` in `to_battle_setup` |
| `core/collection/collection_team.gd` | **new**: `CollectionTeam` |
| `battle/battle_scene.gd` | passes the configs to `resolved()` |
| `ui/team_select/roster_tile.gd`, `slot_card.gd`, `loadout_panel.gd` | beast tiles, beast cards, the beast's name |
| `ui/team_select/team_select_screen.gd` | save, beast list, enemy-only level picker, real stats, autosave |
| `tests/helpers/fixtures.gd` | `save_of` |
| Tests | listed per task |
| Spec, `ROADMAP.md` | Task 8 |

---

### Task 0: Branch and baseline

- [ ] **Step 1:** `git checkout development` then `git checkout -b feature/team-select-collection`.
- [ ] **Step 2:** Run `./scripts/test.ps1` → all pass (974). Run `./scripts/lint.ps1` → no problems.

---

### Task 1: `TeamMember` holds a beast; `XpConfig.PATH`

**Files:**
- Modify: `core/battle/team_member.gd`, `core/progression/xp_config.gd`, `battle/session/game_session.gd`
- Test: `tests/unit/battle/test_team_member.gd`

- [ ] **Step 1: Write the failing tests.** Append to `tests/unit/battle/test_team_member.gd`:

```gdscript


func _beast() -> BeastInstance:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var species := Fx.species_with_pool(&"glut", 6, 3)
	return BeastInstance.create(species, 12, rng, StatConfig.new(), XpConfig.new())


func test_a_beast_member_takes_species_level_and_name_from_the_beast() -> void:
	var beast := _beast()
	beast.nickname = "Ember"
	var member := TeamMember.of_beast(beast)
	assert_same(member.beast, beast)
	assert_same(member.species, beast.species)
	member.level = 99
	assert_eq(member.get_level(), 12, "the beast's level wins")
	assert_eq(member.get_display_name(), "Ember")


func test_a_beast_member_fights_with_the_beast_loadout() -> void:
	var beast := _beast()
	beast.loadout.assign([beast.species.ability_pool[5]])
	var member := TeamMember.of_beast(beast)
	assert_eq(Fx.ids(member.get_loadout()), [&"glut_5"])
	beast.loadout.clear()
	assert_eq(Fx.ids(member.get_loadout()), Fx.ids(beast.species.specials), "empty = default")


func test_the_chosen_loadout_is_the_array_to_edit() -> void:
	var beast := _beast()
	var member := TeamMember.of_beast(beast)
	member.get_chosen_loadout().clear()
	assert_true(beast.loadout.is_empty(), "edits reach the beast")
	var plain := TeamMember.of(beast.species)
	plain.get_chosen_loadout().append(beast.species.ability_pool[0])
	assert_eq(plain.loadout.size(), 1)


func test_a_species_member_keeps_its_own_level_and_name() -> void:
	var member := TeamMember.of(Fx.species_with_pool(&"glut", 6, 3))
	member.level = 40
	assert_eq(member.get_level(), 40)
	assert_eq(member.get_display_name(), "Test Beast")
```

- [ ] **Step 2:** Run `./scripts/test.ps1 -gselect=test_team_member`. Expect a FAIL (parse error: `of_beast` does not exist).

- [ ] **Step 3: Implement `TeamMember`.** In `core/battle/team_member.gd`:
  - Change the class doc's first line to: `## One slot of a team (Cycle 2 spec §3.2): a species and the abilities it takes into battle, an individual beast (Individual beasts spec §7.1), or a random species drawn when the battle starts.` Wrap it at 100 characters.
  - After the `level` export, add:

```gdscript

## The individual beast in this slot (Individual beasts spec §7.1); null for a species member.
## For own members it is the collection's beast itself, not a copy: level and loadout then come
## from it. Not exported: beasts live in a save, not in data/battles.
var beast: BeastInstance
```

  - After `random_pick()`, add:

```gdscript


## A member holding [param instance]; its species is the beast's.
static func of_beast(instance: BeastInstance) -> TeamMember:
	var member := TeamMember.new()
	member.species = instance.species
	member.beast = instance
	return member
```

  - Replace `get_loadout()` (with its doc) by:

```gdscript
## The abilities this member fights with: the beast's loadout, or [member loadout]; an empty
## loadout means the default loadout.
func get_loadout() -> Array[AbilityData]:
	if beast != null:
		return beast.get_loadout()
	return loadout if not loadout.is_empty() else species.specials


## The loadout as chosen, the array itself to edit in place: the beast's or [member loadout]
## (empty = the default loadout).
func get_chosen_loadout() -> Array[AbilityData]:
	return beast.loadout if beast != null else loadout


## The level this member fights at: the beast's, else [member level] (0 = default level).
func get_level() -> int:
	return beast.level if beast != null else level


## The beast's name (nickname or species name), else the species name.
func get_display_name() -> String:
	return beast.get_display_name() if beast != null else species.display_name
```

- [ ] **Step 4: Add `XpConfig.PATH`.** In `core/progression/xp_config.gd`, between the class doc and the first `@export_group`, add:

```gdscript

## The live values.
const PATH := "res://data/xp_config.tres"
```

  In `battle/session/game_session.gd`, delete the line `const XP_CONFIG_PATH := "res://data/xp_config.tres"`. In `_ready`, replace `load(XP_CONFIG_PATH) as XpConfig` with `load(XpConfig.PATH) as XpConfig`.

- [ ] **Step 5:** Run `./scripts/test.ps1 -gselect=test_team_member` (PASS, 9 tests), `-gselect=test_game_session_saves` (PASS) and `-gselect=test_xp_calibration` (PASS).

- [ ] **Step 6:** Run `./scripts/lint.ps1`, then commit:

```bash
git add core/battle/team_member.gd core/progression/xp_config.gd battle/session/game_session.gd tests/unit/battle/test_team_member.gd
git commit -m "feat: a team member can hold an individual beast

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 2: `BattleSetup` gives enemies throw-away instances

**Files:**
- Modify: `core/battle/battle_setup.gd`
- Test: `tests/unit/battle/test_battle_setup_instances.gd` (new; `test_battle_setup.gd` is near the
  method limit)

- [ ] **Step 1: Write the failing test.** Create `tests/unit/battle/test_battle_setup_instances.gd`:

```gdscript
extends GutTest
## Tests for BattleSetup with individual beasts (Individual beasts spec §7.1).

const Fx = preload("res://tests/helpers/fixtures.gd")

var _stats := StatConfig.new()
var _xp := XpConfig.new()


func _rng(seed_value: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	return rng


func _species(id: StringName) -> BeastSpeciesData:
	return Fx.species_with_pool(id, 6, 4)


func _beast(level: int) -> BeastInstance:
	return BeastInstance.create(_species(&"own"), level, _rng(1), _stats, _xp)


## [param own] against [param enemy] (TeamMembers), with individual beasts.
func _setup(own: Array, enemy: Array) -> BattleSetup:
	var own_team := TeamSetup.new()
	own_team.members.assign(own)
	var enemy_team := TeamSetup.new()
	enemy_team.members.assign(enemy)
	enemy_team.trainer = TrainerProfile.new()
	var setup := Fx.battle_setup([own_team, enemy_team])
	setup.individual_beasts = true
	return setup


func test_members_without_a_beast_get_a_throw_away_instance() -> void:
	var enemy := TeamMember.of(_species(&"foe"))
	enemy.level = 30
	var setup := _setup([TeamMember.of_beast(_beast(5))], [enemy])
	var resolved := setup.resolved([], _rng(2), _stats, _xp)
	var member: TeamMember = resolved.teams[1].members[0]
	assert_not_null(member.beast)
	assert_eq(member.beast.level, 30)
	assert_eq(member.beast.species.id, &"foe")
	assert_true(member.beast.genome.has_group(GeneGroups.stat_group(Stat.Type.HP)), "a genome")
	assert_null(enemy.beast, "the setup's member stays untouched")
	assert_true(resolved.individual_beasts)


func test_own_beasts_stay_the_collection_objects() -> void:
	var beast := _beast(5)
	var setup := _setup([TeamMember.of_beast(beast)], [TeamMember.of(_species(&"foe"))])
	var resolved := setup.resolved([], _rng(2), _stats, _xp)
	assert_same(resolved.teams[0].members[0].beast, beast)


func test_an_unset_level_becomes_the_default_level() -> void:
	var setup := _setup([TeamMember.of_beast(_beast(5))], [TeamMember.of(_species(&"foe"))])
	var resolved := setup.resolved([], _rng(2), _stats, _xp)
	assert_eq(resolved.teams[1].members[0].beast.level, _stats.default_level)


func test_a_chosen_enemy_loadout_is_kept() -> void:
	var foe := _species(&"foe")
	var chosen := foe.ability_pool.slice(2, 6)
	var setup := _setup([TeamMember.of_beast(_beast(5))], [TeamMember.of(foe, chosen)])
	var resolved := setup.resolved([], _rng(2), _stats, _xp)
	assert_eq(Fx.ids(resolved.teams[1].members[0].beast.loadout), Fx.ids(chosen))


func test_random_members_are_drawn_first_then_get_an_instance() -> void:
	var random := TeamMember.random_pick()
	random.level = 20
	var setup := _setup([TeamMember.of_beast(_beast(5))], [random])
	var roster := [_species(&"pick_0"), _species(&"pick_1")]
	var member: TeamMember = setup.resolved(roster, _rng(3), _stats, _xp).teams[1].members[0]
	assert_false(member.random)
	assert_not_null(member.beast)
	assert_eq(member.beast.level, 20)


func test_training_dummies_never_get_an_instance() -> void:
	var setup := _setup(
		[TeamMember.of_beast(_beast(5))], [Fx.dummy_member(Fx.creature_type())]
	)
	var resolved := setup.resolved([], _rng(2), _stats, _xp)
	assert_null(resolved.teams[1].members[0].beast)


func test_resolving_again_keeps_the_instances() -> void:
	var setup := _setup([TeamMember.of_beast(_beast(5))], [TeamMember.of(_species(&"foe"))])
	var first := setup.resolved([], _rng(2), _stats, _xp)
	var again := first.resolved([], _rng(9))
	assert_same(
		again.teams[1].members[0].beast,
		first.teams[1].members[0].beast,
		"a restart fights the same enemy"
	)


func test_without_the_flag_no_instances_are_made() -> void:
	var setup := _setup([TeamMember.of(_species(&"own"))], [TeamMember.of(_species(&"foe"))])
	setup.individual_beasts = false
	var resolved := setup.resolved([], _rng(2))
	assert_null(resolved.teams[0].members[0].beast)
	assert_null(resolved.teams[1].members[0].beast)


func test_lineups_take_level_ivs_training_and_loadout_from_the_beast() -> void:
	var beast := _beast(40)
	var setup := _setup([TeamMember.of_beast(beast)], [TeamMember.of(_species(&"foe"))])
	var combatant: Combatant = setup.resolved([], _rng(2), _stats, _xp).get_lineups()[0][0]
	assert_eq(combatant.level, 40)
	assert_eq(combatant.ivs, beast.get_ivs())
	assert_eq(combatant.training, beast.training)
	assert_eq(Fx.ids(combatant.species.specials), Fx.ids(beast.get_loadout()))
```

- [ ] **Step 2:** Run `./scripts/test.ps1 -gselect=test_battle_setup_instances`. Expect a FAIL (`individual_beasts` is not a member).

- [ ] **Step 3: Implement.** In `core/battle/battle_setup.gd`:
  - After `@export var teams ...`, add:

```gdscript
## Every member fights as an individual beast (Individual beasts spec §7.1): members without one
## get a throw-away BeastInstance in [method resolved]. Set by the team select; the setups in
## data/battles leave it unset and fight with placeholder IVs and training.
@export var individual_beasts := false
```

  - Replace `resolved()` and its doc with:

```gdscript
## A copy of this setup in which every random member is replaced by a drawn species with
## its default loadout: a roster species not yet in that team (see [method _draw]). With
## [member individual_beasts], every member without a beast (training dummies excluded) is then
## replaced by a copy holding a throw-away BeastInstance of its species, level (0 =
## StatConfig.default_level) and chosen loadout; that needs [param stat_config] and
## [param xp_config]. Other members and the trainers are shared, not copied. The battle scene
## fights the resolved setup and replays it on restart, so a restart keeps the drawn beasts and
## their genomes. A drawn beast keeps the level of the slot it fills.
func resolved(
	roster: Array = [],
	rng: RandomNumberGenerator = null,
	stat_config: StatConfig = null,
	xp_config: XpConfig = null,
) -> BattleSetup:
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()
	var copy := BattleSetup.new()
	copy.individual_beasts = individual_beasts
	for team in teams:
		var team_copy := _resolved_team(team, roster, rng)
		if individual_beasts:
			_give_instances(team_copy, rng, stat_config, xp_config)
		copy.teams.append(team_copy)
	return copy
```

  - After `_resolved_team`, add:

```gdscript


## Replaces every member of [param team] without a beast (training dummies excluded) by a copy
## holding a throw-away BeastInstance (Individual beasts spec §7.1).
static func _give_instances(
	team: TeamSetup, rng: RandomNumberGenerator, stat_config: StatConfig, xp_config: XpConfig
) -> void:
	for slot in team.members.size():
		var member := team.members[slot]
		if member.beast != null or member.species.training_dummy:
			continue
		assert(stat_config != null and xp_config != null, "Instances need StatConfig and XpConfig")
		var level := member.level if member.level > 0 else stat_config.default_level
		var instance := BeastInstance.create(member.species, level, rng, stat_config, xp_config)
		if not member.loadout.is_empty():
			instance.loadout.assign(member.loadout)
		var copy := TeamMember.of_beast(instance)
		copy.level = level
		team.members[slot] = copy
```

  - In `_team_lineup`, replace `lineup.append(Combatant.new(copy, member.level))` with:

```gdscript
		if member.beast != null:
			var beast := member.beast
			lineup.append(Combatant.new(copy, beast.level, beast.get_ivs(), beast.training))
		else:
			lineup.append(Combatant.new(copy, member.level))
```

  - In `get_lineups`' doc, after "and the member's level.", add: `A member with a beast fights at the beast's level with its IVs and training.`

- [ ] **Step 4:** Run `./scripts/test.ps1 -gselect=test_battle_setup_instances` (PASS, 9) and `-gselect=test_battle_setup` (PASS, unchanged).

- [ ] **Step 5:** Run `./scripts/lint.ps1`, then commit (include the new `.gd.uid`):

```bash
git add core/battle/battle_setup.gd tests/unit/battle/test_battle_setup_instances.gd tests/unit/battle/test_battle_setup_instances.gd.uid
git commit -m "feat: individual beasts in battle setups, throw-away enemy instances

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 3: The validator knows beast members

**Files:**
- Modify: `core/combat/data_validator.gd`
- Test: `tests/unit/battle/test_validate_beast_members.gd` (new; `test_validate_battle_setup.gd` is at
  the method limit)

- [ ] **Step 1: Write the failing test.** Create `tests/unit/battle/test_validate_beast_members.gd`:

```gdscript
extends GutTest
## Tests for DataValidator.validate_battle_setup with individual beasts (Individual beasts spec
## §7.1, §8.3): two beasts of one species may share a team, one beast cannot fill two slots.

const Fx = preload("res://tests/helpers/fixtures.gd")

var _twin: BeastSpeciesData


func before_each() -> void:
	_twin = Fx.species_with_pool(&"twin", 6, 4)


func _beast() -> BeastInstance:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	return BeastInstance.create(_twin, 10, rng, StatConfig.new(), XpConfig.new())


func _errors(own: Array) -> Array[String]:
	var team := TeamSetup.new()
	team.members.assign(own)
	var setup := Fx.battle_setup([team, Fx.team_setup(1, TrainerProfile.new())])
	return DataValidator.validate_battle_setup(setup)


func test_two_beasts_of_one_species_are_fine() -> void:
	var errors := _errors([TeamMember.of_beast(_beast()), TeamMember.of_beast(_beast())])
	assert_eq(errors, [] as Array[String])


func test_the_same_beast_twice_is_an_error() -> void:
	var beast := _beast()
	var errors := _errors([TeamMember.of_beast(beast), TeamMember.of_beast(beast)])
	assert_eq(errors.size(), 1)
	assert_string_contains(errors[0], "same beast twice")


func test_a_beast_loadout_outside_the_pool_is_an_error() -> void:
	var beast := _beast()
	beast.loadout.assign([Fx.ability(&"stranger")])
	var errors := _errors([TeamMember.of_beast(beast)])
	assert_eq(errors.size(), 1)
	assert_string_contains(errors[0], "stranger")
```

- [ ] **Step 2:** Run `./scripts/test.ps1 -gselect=test_validate_beast_members`. Expect a FAIL: the twins give "same species twice", the same beast gives the same message, and the stranger ability is not checked.

- [ ] **Step 3: Implement.** In `core/combat/data_validator.gd` `_validate_team`:
  - After `var species_ids: Array[StringName] = []`, add `var beasts: Array[BeastInstance] = []`.
  - Replace `species_ids.append(member.species.id)` with:

```gdscript
		# Individual beasts are told apart by object: two of one species may share a team.
		if member.beast == null:
			species_ids.append(member.species.id)
		elif beasts.has(member.beast):
			errors.append("%s has the same beast twice" % label)
		else:
			beasts.append(member.beast)
```

  - In `_validate_loadout`, replace `var loadout := member.loadout` with `var loadout := member.get_chosen_loadout()`.

- [ ] **Step 4:** Run `./scripts/test.ps1 -gselect=test_validate_beast_members` (PASS, 3) and `-gselect=test_validate_battle_setup` (PASS).

- [ ] **Step 5:** Run `./scripts/lint.ps1`, then commit (with the `.gd.uid`):

```bash
git add core/combat/data_validator.gd tests/unit/battle/test_validate_beast_members.gd tests/unit/battle/test_validate_beast_members.gd.uid
git commit -m "feat: validate battle setups with individual beasts

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 4: `TeamSelection` with beasts, `CollectionTeam`

**Files:**
- Modify: `core/battle/team_selection.gd`
- Create: `core/collection/collection_team.gd`
- Test: `tests/unit/battle/test_team_selection_beasts.gd`, `tests/unit/collection/test_collection_team.gd` (both new)

- [ ] **Step 1: Write the failing tests.** Create `tests/unit/battle/test_team_selection_beasts.gd`:

```gdscript
extends GutTest
## Tests for TeamSelection with collection beasts (Individual beasts spec §8.3).

const Fx = preload("res://tests/helpers/fixtures.gd")
const OWN := TeamSelection.OWN
const ENEMY := TeamSelection.ENEMY

var _twin: BeastSpeciesData
var _other: BeastSpeciesData
## Beasts 1 and 2 are twins (same species), beast 3 is another species; index = id - 1.
var _beasts: Array[BeastInstance] = []
var _normal := TrainerProfile.new()


func before_each() -> void:
	_twin = Fx.species_with_pool(&"twin", 6, 4)
	_other = Fx.species_with_pool(&"other", 6, 4)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	_beasts = []
	for species: BeastSpeciesData in [_twin, _twin, _other]:
		var beast := BeastInstance.create(species, 10, rng, StatConfig.new(), XpConfig.new())
		beast.id = _beasts.size() + 1
		_beasts.append(beast)


## Two own slots holding [param own] (BeastInstance or null; empty = the setup's species), two
## enemy slots.
func _selection(own: Array) -> TeamSelection:
	var setup := Fx.battle_setup(
		[TeamSetup.from_species([_other, _twin]), TeamSetup.from_species([_other, _twin], _normal)]
	)
	var selection := TeamSelection.from_setup(setup, _normal, 128, own)
	selection.select(OWN, 0)
	return selection


func test_own_slots_hold_the_given_beasts() -> void:
	var selection := _selection([_beasts[0], null])
	assert_same(selection.get_member(OWN, 0).beast, _beasts[0])
	assert_null(selection.get_member(OWN, 1), "an empty slot stays empty")
	assert_eq(selection.get_member(ENEMY, 0).species.id, &"other", "the enemy is the setup's")


func test_without_beasts_the_own_team_comes_from_the_setup() -> void:
	var selection := _selection([])
	assert_null(selection.get_member(OWN, 0).beast)
	assert_eq(selection.get_member(OWN, 0).species.id, &"other")


func test_put_beast_fills_the_selected_slot() -> void:
	var selection := _selection([_beasts[0], null])
	selection.select(OWN, 1)
	assert_true(selection.put_beast(_beasts[2]))
	assert_same(selection.get_member(OWN, 1).beast, _beasts[2])


func test_two_beasts_of_one_species_may_share_the_team() -> void:
	var selection := _selection([_beasts[0], null])
	selection.select(OWN, 1)
	assert_false(selection.is_used(_twin, _beasts[1]))
	assert_true(selection.put_beast(_beasts[1]))


func test_a_beast_appears_only_once_in_the_team() -> void:
	var selection := _selection([_beasts[0], null])
	selection.select(OWN, 1)
	assert_true(selection.is_used(_twin, _beasts[0]))
	assert_false(selection.put_beast(_beasts[0]))
	assert_null(selection.get_member(OWN, 1))
	selection.select(OWN, 0)
	assert_false(selection.is_used(_twin, _beasts[0]), "the selected slot's own beast")


func test_beasts_go_only_into_own_slots() -> void:
	var selection := _selection([_beasts[0], null])
	selection.select(ENEMY, 0)
	assert_false(selection.put_beast(_beasts[1]))


func test_an_empty_beast_loadout_is_spelled_out() -> void:
	_beasts[1].loadout.clear()
	var selection := _selection([null, null])
	selection.select(OWN, 1)
	selection.put_beast(_beasts[1])
	assert_eq(Fx.ids(_beasts[1].loadout), Fx.ids(_twin.specials))


func test_loadout_edits_write_to_the_beast() -> void:
	var selection := _selection([_beasts[0], _beasts[2]])
	assert_true(selection.toggle_ability(_twin.ability_pool[0]), "unequip")
	assert_eq(_beasts[0].loadout.size(), 3)
	assert_true(selection.toggle_ability(_twin.ability_pool[5]))
	assert_true(_beasts[0].loadout.has(_twin.ability_pool[5]))
	selection.reset_loadout()
	assert_eq(Fx.ids(_beasts[0].loadout), Fx.ids(_twin.specials))


func test_the_fight_problem_names_the_beast() -> void:
	_beasts[0].nickname = "Rocky"
	var selection := _selection([_beasts[0], _beasts[2]])
	selection.toggle_ability(_twin.ability_pool[0])
	assert_eq(selection.get_fight_problem(), "Rocky needs 4 abilities")


func test_the_battle_setup_shares_the_beasts_and_wants_instances() -> void:
	var selection := _selection([_beasts[0], _beasts[2]])
	var setup := selection.to_battle_setup()
	assert_true(setup.individual_beasts)
	assert_same(setup.teams[OWN].members[0].beast, _beasts[0])
	assert_same(setup.teams[OWN].members[1].beast, _beasts[2])
	assert_eq(DataValidator.validate_battle_setup(setup), [] as Array[String])


func test_a_team_of_two_twins_can_fight() -> void:
	var selection := _selection([_beasts[0], _beasts[1]])
	assert_true(selection.can_fight())
	var errors := DataValidator.validate_battle_setup(selection.to_battle_setup())
	assert_eq(errors, [] as Array[String])
```

Create `tests/unit/collection/test_collection_team.gd`:

```gdscript
extends GutTest
## Tests for CollectionTeam (Individual beasts spec §8.3).

const Fx = preload("res://tests/helpers/fixtures.gd")

var _save: SaveData


func before_each() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 6
	_save = SaveData.new()
	var species := Fx.species_with_pool(&"kin", 6, 4)
	for level in [4, 9, 30]:
		var beast := BeastInstance.create(species, level, rng, StatConfig.new(), XpConfig.new())
		_save.collection.add(beast)


## A selection whose own slots hold [param beasts] (BeastInstance or null).
func _selection(beasts: Array) -> TeamSelection:
	var setup := Fx.battle_setup(
		[Fx.team_setup(beasts.size()), Fx.team_setup(1, TrainerProfile.new())]
	)
	return TeamSelection.from_setup(setup, null, 128, beasts)


func test_beasts_of_follows_the_saved_team() -> void:
	_save.team.assign([3, 0, 1])
	var beasts := CollectionTeam.beasts_of(_save, 3)
	assert_same(beasts[0], _save.collection.find(3))
	assert_null(beasts[1])
	assert_same(beasts[2], _save.collection.find(1))


func test_beasts_of_pads_and_cuts_to_the_slot_count() -> void:
	_save.team.assign([2, 77])
	assert_eq(CollectionTeam.beasts_of(_save, 3), [_save.collection.find(2), null, null])
	assert_eq(CollectionTeam.beasts_of(_save, 1).size(), 1)


func test_ids_of_lists_the_own_slots() -> void:
	var selection := _selection([_save.collection.find(2), null])
	assert_eq(CollectionTeam.ids_of(selection), [2, 0] as Array[int])


func test_average_level_rounds() -> void:
	var selection := _selection([_save.collection.find(1), _save.collection.find(2)])
	assert_eq(CollectionTeam.average_level(selection), 7, "(4 + 9) / 2 = 6.5")
	assert_eq(CollectionTeam.average_level(_selection([null, null])), 0)
```

- [ ] **Step 2:** Run `./scripts/test.ps1 -gselect=test_team_selection_beasts` and `-gselect=test_collection_team`. Expect a FAIL (`from_setup` takes 3 arguments; `CollectionTeam` is not declared).

- [ ] **Step 3: Implement `TeamSelection`.** In `core/battle/team_selection.gd`:
  - Class doc: after "the own beasts' loadouts." add: `The own slots may hold collection beasts (Individual beasts spec §8.3).`
  - `from_setup`:
    - Add a fourth parameter, `own_beasts: Array = []`.
    - Add to its doc: `With [param own_beasts] (BeastInstance or null per own slot, see CollectionTeam.beasts_of) the own slots hold these beasts instead of the setup's own members; the slot count stays the setup's.`
    - Replace the loop that fills `own_slots` with:

```gdscript
	var own_slots := []
	for slot in setup.teams[own].members.size():
		if own_beasts.is_empty():
			own_slots.append(_own_copy(setup.teams[own].members[slot]))
		else:
			var instance: BeastInstance = own_beasts[slot] if slot < own_beasts.size() else null
			own_slots.append(_beast_member(instance))
```

  - Replace `is_used` with:

```gdscript
## Whether another slot of the selected slot's team already holds [param species] (greyed out
## in the roster) or, with [param instance], that very beast (greyed out in the beast list):
## beasts are told apart by object, so two beasts of one species may share a team. Random
## members and dummies never count.
func is_used(species: BeastSpeciesData, instance: BeastInstance = null) -> bool:
	var team: Array = _slots[_selected_team]
	for slot in team.size():
		var member: TeamMember = team[slot]
		if slot == _selected_slot or member == null or member.random:
			continue
		if instance != null:
			if member.beast == instance:
				return true
		elif member.beast == null and not member.species.training_dummy:
			if member.species.id == species.id:
				return true
	return false
```

  - After `put_species`, add:

```gdscript


## Puts the collection beast [param instance] into the selected own slot (its loadout spelled
## out) and selects the next empty slot. False (nothing changes) for an enemy slot or a beast
## already in another own slot.
func put_beast(instance: BeastInstance) -> bool:
	if _selected_team != OWN or is_used(instance.species, instance):
		return false
	_place(_beast_member(instance))
	return true
```

  - `toggle_ability`: in its doc, change "Equips [param ability] on the selected own beast" to "Equips [param ability] on the selected own beast (a collection beast's own loadout)". Replace its body after the `member == null` check with:

```gdscript
	var loadout := member.get_chosen_loadout()
	if loadout.has(ability):
		loadout.erase(ability)
		return true
	var full := loadout.size() >= BeastSpeciesData.MAX_SPECIALS
	if full or not member.species.ability_pool.has(ability):
		return false
	loadout.append(ability)
	return true
```

  - `reset_loadout`: replace `member.loadout = _default_loadout(member.species)` with `member.get_chosen_loadout().assign(_default_loadout(member.species))`.
  - `get_fight_problem`: replace the two lines inside the own-member loop's `if` with:

```gdscript
		if member.get_chosen_loadout().size() != needed:
			return "%s needs %d abilities" % [member.get_display_name(), needed]
```

  - `to_battle_setup`:
    - In its doc, after "Members are copied: later edits stay out of it.", add `Collection beasts are shared, not copied, and every other member fights as a throw-away individual beast (BattleSetup.individual_beasts).`
    - After `var setup := BattleSetup.new()`, add `setup.individual_beasts = true`.
  - `_copy`: after `copy.level = member.level`, add `copy.beast = member.beast`.
  - After `_own_copy`, add:

```gdscript


## A member holding [param instance], its empty loadout spelled out like a placed species'
## (see [method _default_loadout]); null for null.
static func _beast_member(instance: BeastInstance) -> TeamMember:
	if instance == null:
		return null
	if instance.loadout.is_empty():
		instance.loadout.assign(_default_loadout(instance.species))
	return TeamMember.of_beast(instance)
```

- [ ] **Step 4: Create `core/collection/collection_team.gd`:**

```gdscript
class_name CollectionTeam
extends RefCounted
## The own team between a save and the team select (Individual beasts spec §8.3): the save keeps
## beast ids in slot order (0 = empty slot), TeamSelection keeps members holding the beasts.


## The beasts of [param save]'s team for [param slot_count] slots, in slot order: null for an
## empty slot, an id not in the collection or a slot beyond the saved team.
static func beasts_of(save: SaveData, slot_count: int) -> Array:
	var beasts := []
	for slot in slot_count:
		var beast_id: int = save.team[slot] if slot < save.team.size() else 0
		beasts.append(save.collection.find(beast_id) if beast_id != 0 else null)
	return beasts


## The beast ids of [param selection]'s own slots; 0 for a slot without a beast.
static func ids_of(selection: TeamSelection) -> Array[int]:
	var ids: Array[int] = []
	for slot in selection.get_slot_count(TeamSelection.OWN):
		var member := selection.get_member(TeamSelection.OWN, slot)
		ids.append(member.beast.id if member != null and member.beast != null else 0)
	return ids


## The rounded average level of the beasts in [param selection]'s own slots; 0 when none holds
## a beast. A fresh enemy starts at this level (spec §8.3).
static func average_level(selection: TeamSelection) -> int:
	var total := 0
	var count := 0
	for slot in selection.get_slot_count(TeamSelection.OWN):
		var member := selection.get_member(TeamSelection.OWN, slot)
		if member != null and member.beast != null:
			total += member.beast.level
			count += 1
	return roundi(float(total) / count) if count > 0 else 0
```

- [ ] **Step 5:** Run `-gselect=test_team_selection_beasts` (PASS, 11), `-gselect=test_collection_team` (PASS, 4), and the existing `-gselect=test_team_selection` (this also matches `_level`, `_loadout` and `_beasts`; all PASS).

- [ ] **Step 6:** Run `./scripts/lint.ps1 -Fix` then `./scripts/lint.ps1`. Commit with the new `.gd.uid` files:

```bash
git add core/battle/team_selection.gd core/collection/collection_team.gd core/collection/collection_team.gd.uid tests/unit/battle/test_team_selection_beasts.gd tests/unit/battle/test_team_selection_beasts.gd.uid tests/unit/collection/test_collection_team.gd tests/unit/collection/test_collection_team.gd.uid
git commit -m "feat: team selection with collection beasts

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 5: The battle scene creates the instances

**Files:**
- Modify: `battle/battle_scene.gd`
- Test: `tests/battle/test_battle_scene.gd`

- [ ] **Step 1: Write the failing tests.** Append to `tests/battle/test_battle_scene.gd`:

```gdscript


## The player's [param beast] against a Felsbrecher, with individual beasts.
func _individual_setup(beast: BeastInstance) -> BattleSetup:
	var player := TeamSetup.new()
	player.members.append(TeamMember.of_beast(beast))
	var enemy := TeamSetup.from_species([FELSBRECHER], NORMAL_TRAINER)
	var setup := Fx.battle_setup([player, enemy])
	setup.individual_beasts = true
	return setup


func _felsbrecher(level: int) -> BeastInstance:
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	var config := load(BeastActor.STAT_CONFIG_PATH) as StatConfig
	return BeastInstance.create(FELSBRECHER, level, rng, config, load(XpConfig.PATH) as XpConfig)


func _first_actor(scene: BattleScene, team: int) -> BeastActor:
	for actor: BeastActor in scene.find_children("*", "BeastActor", true, false):
		if actor.state.team == team:
			return actor
	return null


## Individual beasts spec §7.1: own beasts fight with their level, IVs and training.
func test_own_beasts_fight_with_their_ivs_and_training() -> void:
	var beast := _felsbrecher(40)
	var scene := await _spawn(_individual_setup(beast))
	var config := load(BeastActor.STAT_CONFIG_PATH) as StatConfig
	var expected := StatBlock.compute(FELSBRECHER, 40, config, beast.get_ivs(), beast.training)
	var stats := _first_actor(scene, 0).state.stats
	for stat in Stat.all():
		assert_eq(stats.get_value(stat), expected.get_value(stat), str(Stat.Type.keys()[stat]))


## A restart fights the same enemy instance: same genome, same stats.
func test_restart_keeps_the_enemy_instances() -> void:
	var targets := _record_scene_changes()
	var first := await _spawn(_individual_setup(_felsbrecher(40)))
	var first_stats := _first_actor(first, 1).state.stats
	var hud: BattleHud = first.get_node("BattleHud")
	hud.get_restart_button().pressed.emit()
	assert_eq(targets, [GameSession.BATTLE_SCENE])
	assert_not_null(GameSession.replay_setup.teams[1].members[0].beast, "an enemy instance")
	var second := await _spawn()
	var second_stats := _first_actor(second, 1).state.stats
	for stat in Stat.all():
		assert_eq(second_stats.get_value(stat), first_stats.get_value(stat))
```

  (`_record_scene_changes()` is an existing helper in this file; it returns the recorded scene paths.)

- [ ] **Step 2:** Run `./scripts/test.ps1 -gselect=test_battle_scene`. The new tests FAIL: the battle scene resolves without configs, so the assert in `_give_instances` fires.

- [ ] **Step 3: Implement.** In `battle/battle_scene.gd` `_ready`, replace `_resolved = setup.resolved(Roster.load_species())` with:

```gdscript
	# Individual beasts (the team select's battles) need the configs for the enemy instances.
	_resolved = setup.resolved(
		Roster.load_species(),
		null,
		load(BeastActor.STAT_CONFIG_PATH) as StatConfig,
		load(XpConfig.PATH) as XpConfig
	)
```

- [ ] **Step 4:** Run `-gselect=test_battle_scene` → PASS (all tests).

- [ ] **Step 5:** Run `./scripts/lint.ps1`, then commit:

```bash
git add battle/battle_scene.gd tests/battle/test_battle_scene.gd
git commit -m "feat: battles create the enemy instances

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 6: Beast tiles, beast cards, the beast's name in the loadout panel

**Files:**
- Modify: `ui/team_select/roster_tile.gd`, `ui/team_select/slot_card.gd`, `ui/team_select/loadout_panel.gd`
- Test: `tests/ui/test_beast_tiles.gd` (new)

- [ ] **Step 1: Write the failing test.** Create `tests/ui/test_beast_tiles.gd`:

```gdscript
extends GutTest
## Tests for collection beasts on RosterTile and SlotCard (Individual beasts spec §8.3).

const GLUT := preload("res://data/species/glutschwinge.tres")


func _beast(nickname: String) -> BeastInstance:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2
	var beast := BeastInstance.create(GLUT, 17, rng, StatConfig.new(), XpConfig.new())
	beast.nickname = nickname
	return beast


func test_a_beast_tile_shows_name_species_and_level() -> void:
	var tile := RosterTile.new()
	add_child_autofree(tile)
	var beast := _beast("Ember")
	tile.setup_beast(beast)
	assert_eq(tile.get_title(), "Ember")
	assert_eq(tile.get_detail(), "Glutschwinge · Level 17")
	assert_same(tile.species, GLUT)
	assert_same(tile.beast, beast)


func test_a_slot_card_shows_the_beast_name() -> void:
	var card := SlotCard.new()
	add_child_autofree(card)
	var types: Array[CreatureTypeData] = []
	card.setup(Color.RED, true, types)
	card.show_member(TeamMember.of_beast(_beast("")))
	assert_eq(card.get_title(), "Glutschwinge", "no nickname: the species name")
	card.show_member(TeamMember.of_beast(_beast("Ember")))
	assert_eq(card.get_title(), "Ember")
```

- [ ] **Step 2:** Run `./scripts/test.ps1 -gselect=test_beast_tiles`. Expect a FAIL (`setup_beast` does not exist).

- [ ] **Step 3: Implement.**
  - `ui/team_select/roster_tile.gd`:
    - Class doc: change "a species (live portrait, name, creature types) or a text entry" to "a species (live portrait, name, creature types), a collection beast (portrait, name, species, level) or a text entry".
    - After `var species: BeastSpeciesData`, add:

```gdscript
## The collection beast of this tile; null for a species or text tile.
var beast: BeastInstance
```

    - After `setup_species`, add:

```gdscript


## A tile of the collection beast [param instance]: portrait, name, species and level.
func setup_beast(instance: BeastInstance) -> void:
	setup_species(instance.species)
	beast = instance
	_title.text = instance.get_display_name()
	_detail.text = "%s · Level %d" % [instance.species.display_name, instance.level]
```

  - `ui/team_select/slot_card.gd`:
    - Class doc: change "empty, a species (portrait and name)" to "empty, a species or a collection beast (portrait and name)".
    - In `show_member`, insert before the final `else:`:

```gdscript
	elif member.beast != null:
		_show(
			member.species,
			member.get_display_name(),
			(
				"Level %d · %s"
				% [member.beast.level, RosterTile.type_names(member.species.creature_types)]
			)
		)
```

  - `ui/team_select/loadout_panel.gd` `_show_pool`: in both `_title.text` assignments, replace `species.display_name` with `member.get_display_name()`.

- [ ] **Step 4:** Run `-gselect=test_beast_tiles` (PASS, 2) and `-gselect=test_team_select_screen` (PASS: species members still show the species name).

- [ ] **Step 5:** Run `./scripts/lint.ps1 -Fix` then `./scripts/lint.ps1`. Commit:

```bash
git add ui/team_select/roster_tile.gd ui/team_select/slot_card.gd ui/team_select/loadout_panel.gd tests/ui/test_beast_tiles.gd tests/ui/test_beast_tiles.gd.uid
git commit -m "feat: show collection beasts on tiles and slot cards

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 7: The team select screen picks from the collection

**Files:**
- Modify: `ui/team_select/team_select_screen.gd`, `tests/helpers/fixtures.gd`
- Modify tests: `tests/ui/test_team_select_screen.gd`, `tests/ui/test_team_select_levels.gd`, `tests/ui/test_team_select_flow.gd`
- Test: `tests/ui/test_team_select_collection.gd` (new)

- [ ] **Step 1: Add the fixture.** Append to `tests/helpers/fixtures.gd`:

```gdscript


## A save holding beasts of [param species_ids] (data/species; ids 1, 2, ... in that order) at
## [param level], with the own team [param team] (beast ids, 0 = empty slot). Seeded: the same
## call gives the same genomes.
static func save_of(species_ids: Array, team: Array, level: int = 5) -> SaveData:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var stat_config := load(BeastActor.STAT_CONFIG_PATH) as StatConfig
	var xp_config := load(XpConfig.PATH) as XpConfig
	var save := SaveData.new()
	for species_id in species_ids:
		var species := load("res://data/species/%s.tres" % species_id) as BeastSpeciesData
		save.collection.add(BeastInstance.create(species, level, rng, stat_config, xp_config))
	save.team.assign(team)
	return save
```

- [ ] **Step 2: Write the new screen tests.** Create `tests/ui/test_team_select_collection.gd`:

```gdscript
extends GutTest
## Tests for the own team from the collection on the team select screen (Individual beasts
## spec §8.3).

const Fx = preload("res://tests/helpers/fixtures.gd")
const SCENE := preload("res://ui/team_select/team_select_screen.tscn")
const OWN := TeamSelection.OWN
const ENEMY := TeamSelection.ENEMY


func before_each() -> void:
	# Beasts 1 and 2 are both Glutschwinge, beast 3 is a Felsbrecher; own team [1, empty].
	GameSession.save_data = Fx.save_of(["glutschwinge", "glutschwinge", "felsbrecher"], [1, 0])


func after_each() -> void:
	GameSession.save_data = null
	GameSession.battle_setup = null
	GameSession.replay_setup = null
	GameSession.scene_changer = Callable()


func _spawn() -> TeamSelectScreen:
	var screen: TeamSelectScreen = SCENE.instantiate()
	add_child_autofree(screen)
	await wait_process_frames(1)
	return screen


func _click(button: BaseButton) -> void:
	button.pressed.emit()


func test_own_slots_show_the_beasts_enemy_slots_the_roster() -> void:
	var screen := await _spawn()
	_click(screen.get_slot_card(OWN, 1))
	assert_true(screen.get_beast_tile(1).is_visible_in_tree())
	assert_false(screen.get_roster_tile(&"felsbrecher").is_visible_in_tree())
	assert_false(screen.get_random_tile().is_visible_in_tree())
	_click(screen.get_slot_card(ENEMY, 0))
	assert_false(screen.get_beast_tile(1).is_visible_in_tree())
	assert_true(screen.get_roster_tile(&"felsbrecher").is_visible_in_tree())
	_click(screen.get_random_tile())
	assert_eq(screen.get_slot_card(ENEMY, 0).get_title(), "Random")


func test_a_beast_tile_fills_the_selected_slot_and_saves_the_team() -> void:
	var screen := await _spawn()
	_click(screen.get_slot_card(OWN, 1))
	_click(screen.get_beast_tile(3))
	assert_eq(screen.get_slot_card(OWN, 1).get_title(), "Felsbrecher")
	assert_eq(GameSession.save_data.team, [1, 3] as Array[int])


func test_beasts_in_the_team_are_greyed_out_but_not_their_species() -> void:
	var screen := await _spawn()
	_click(screen.get_slot_card(OWN, 1))
	assert_true(screen.get_beast_tile(1).disabled, "in the own team")
	assert_eq(screen.get_beast_tile(1).modulate, RosterTile.UNAVAILABLE_MODULATE)
	assert_false(screen.get_beast_tile(2).disabled, "a second Glutschwinge is fine")
	_click(screen.get_beast_tile(2))
	assert_eq(GameSession.save_data.team, [1, 2] as Array[int])


func test_a_slot_without_a_beast_blocks_the_fight() -> void:
	var screen := await _spawn()
	assert_eq(screen.get_slot_card(OWN, 1).get_title(), "Empty")
	assert_true(screen.get_fight_button().disabled)
	assert_eq(screen.get_problem_text(), "Fill every slot")


func test_the_enemy_starts_at_the_own_average_level() -> void:
	GameSession.save_data = Fx.save_of(["glutschwinge", "felsbrecher"], [1, 2])
	GameSession.save_data.collection.find(2).level = 20
	var screen := await _spawn()
	assert_eq(screen.get_enemy_level_picker().value, 13.0, "(5 + 20) / 2 = 12.5")
	assert_eq(screen.get_selection().get_level(ENEMY), 13)


func test_a_restored_selection_keeps_its_enemy_level() -> void:
	var own := TeamSetup.new()
	own.members.assign([null, null])
	var enemy := TeamSetup.from_species(
		[load("res://data/species/felsbrecher.tres")], load("res://data/trainers/normal.tres")
	)
	enemy.members[0].level = 90
	var setup := BattleSetup.new()
	setup.teams.assign([own, enemy])
	GameSession.battle_setup = setup
	var screen := await _spawn()
	assert_eq(screen.get_selection().get_level(ENEMY), 90)


func test_without_a_save_the_screen_uses_an_unsaved_starter_collection() -> void:
	GameSession.save_data = null
	var screen := await _spawn()
	var first := screen.get_selection().get_member(OWN, 0)
	assert_not_null(first.beast)
	assert_eq(first.get_level(), (load(XpConfig.PATH) as XpConfig).starter_level)
	assert_not_null(screen.get_beast_tile(6), "one beast per species")
	assert_null(GameSession.save_data, "nothing is saved")
```

- [ ] **Step 3: Update the existing screen tests.**
  - `tests/ui/test_team_select_screen.gd` (it is at 20 public methods: it loses three tests and gains `before_each`):
    1. After the `const SCENE` line, add:

```gdscript
const Fx = preload("res://tests/helpers/fixtures.gd")
## The save's beasts: 1 Glutschwinge, 2 Dornranke (the own team), 3 Felsbrecher.
const SAVE_SPECIES := ["glutschwinge", "dornranke", "felsbrecher"]
```

    2. Add before `after_each`:

```gdscript
func before_each() -> void:
	GameSession.save_data = Fx.save_of(SAVE_SPECIES, [1, 2])


```

       Add `GameSession.save_data = null` as the first line of `after_each`.
    3. In `_half_empty_session()`, add `GameSession.save_data.team.assign([1, 0])` as its last line, and change its doc to `## A session setup with own [Glutschwinge, empty] (the save's team) and enemy [empty, empty].`
    4. Delete these three tests. The new file covers their topics for the beast list and roster:
       - `test_a_roster_click_fills_the_selected_slot_and_moves_on`
       - `test_species_in_the_selected_team_are_greyed_out`
       - `test_random_and_dummy_only_for_enemy_slots`
    5. In `test_fight_writes_the_session_and_opens_the_battle`, append:

```gdscript
	assert_same(setup.teams[0].members[0].beast, GameSession.save_data.collection.find(1))
	assert_true(setup.individual_beasts)
```

    6. In `test_loadout_clicks_change_the_own_beast`, replace both `screen.get_selection().get_member(OWN, 0).loadout` with `GameSession.save_data.collection.find(1).loadout`.
    7. In `test_putting_something_into_a_slot_replaces_the_ability_info`, replace `_click(screen.get_roster_tile(&"felsbrecher"))` with `_click(screen.get_beast_tile(3))` and the message `"roster tile"` with `"beast tile"`.
  - `tests/ui/test_team_select_levels.gd`: replace everything from `func _species` up to (not including) `func _press_enter` with the following. The `_press_enter` helper and the file head (consts, `_spawn`, `_window_size`) stay. Then add `GameSession.save_data = null` as the first line of `after_each`, and add `const Fx = preload("res://tests/helpers/fixtures.gd")` after `const SCENE`.

```gdscript
func before_each() -> void:
	GameSession.save_data = Fx.save_of(["glutschwinge", "dornranke"], [1, 2], 30)


func _click(button: BaseButton) -> void:
	button.pressed.emit()


func _stat_config() -> StatConfig:
	return load(BeastActor.STAT_CONFIG_PATH) as StatConfig


## The stats the info box should show for own beast [param beast_id]: its level, IVs, training.
func _own_stats(beast_id: int) -> StatBlock:
	var beast := GameSession.save_data.collection.find(beast_id)
	return StatBlock.compute(
		beast.species, beast.level, _stat_config(), beast.get_ivs(), beast.training
	)


func test_only_the_enemy_has_a_level_picker() -> void:
	var screen := await _spawn()
	assert_eq(screen.get_enemy_level_picker().value, 30.0, "the own average")
	var pickers := screen.find_children("*", "SpinBox", true, false)
	assert_eq(pickers.size(), 1, "own beasts have their own levels")


func test_the_level_picker_sets_the_enemy_level() -> void:
	var screen := await _spawn()
	screen.get_enemy_level_picker().value = 200
	assert_eq(screen.get_selection().get_level(ENEMY), 200)
	assert_eq(screen.get_selection().get_member(ENEMY, 0).level, 200)
	assert_eq(screen.get_selection().get_member(OWN, 0).get_level(), 30, "own beasts keep theirs")


func test_the_info_box_shows_an_own_beast_with_its_ivs_and_training() -> void:
	var screen := await _spawn()
	_click(screen.get_slot_card(OWN, 0))
	var species := GameSession.save_data.collection.find(1).species
	var expected := BeastInfo.describe(species, _own_stats(1))
	assert_eq(screen.get_info_box().get_text(), expected)


func test_the_info_box_shows_an_enemy_beast_at_the_enemy_level() -> void:
	var screen := await _spawn()
	screen.get_enemy_level_picker().value = 200
	_click(screen.get_slot_card(ENEMY, 1))
	var species := screen.get_selection().get_member(ENEMY, 1).species
	var text := screen.get_info_box().get_text()
	assert_true(text.begins_with("%s · Level 200" % species.display_name), text)


func test_a_hovered_ability_shows_the_cooldown_at_the_beast_speed() -> void:
	var screen := await _spawn()
	_click(screen.get_slot_card(OWN, 0))
	var ability: AbilityData = GameSession.save_data.collection.find(1).species.ability_pool[0]
	var stats := _own_stats(1)
	var cooldown := ("%.2f" % (ability.cooldown * stats.cooldown_factor)).rstrip("0").rstrip(".")
	screen.get_loadout_panel().get_ability_buttons()[0].mouse_entered.emit()
	assert_string_contains(screen.get_info_box().get_text(), "Cooldown %s s" % cooldown)


## Typing a level and pressing Enter applies it and gives the focus back, so that the next
## Enter starts the fight (every other control is FOCUS_NONE, so Enter is unhandled input).
func test_enter_after_typing_a_level_applies_it_and_the_next_enter_starts_the_fight() -> void:
	var targets := []
	GameSession.scene_changer = func(path: String) -> void: targets.append(path)
	var screen := await _spawn()
	var edit := screen.get_enemy_level_picker().get_line_edit()
	edit.grab_focus()
	await wait_process_frames(1)
	edit.text = "140"
	await _press_enter()
	assert_eq(screen.get_selection().get_level(ENEMY), 140)
	assert_eq(targets, [], "the first Enter only submits the level")
	await _press_enter()
	assert_eq(targets, [GameSession.BATTLE_SCENE], "the second Enter starts the fight")


```

  - `tests/ui/test_team_select_flow.gd`:
    - Add `const Fx = preload("res://tests/helpers/fixtures.gd")` after `const BATTLE`.
    - In `before_each`, add `GameSession.save_data = Fx.save_of(["glutschwinge", "dornranke", "felsbrecher"], [1, 2])`.
    - Add `GameSession.save_data = null` to `after_each`.
    - In `test_esc_from_battle_returns_to_the_last_selection`, replace `screen.get_roster_tile(&"felsbrecher").pressed.emit()` with `screen.get_beast_tile(3).pressed.emit()`.

- [ ] **Step 4:** Run `-gselect=test_team_select_collection`, `-gselect=test_team_select_screen`, `-gselect=test_team_select_levels` and `-gselect=test_team_select_flow`. Expect FAILs: `get_beast_tile` and `get_enemy_level_picker` do not exist yet, and there is no beast list.

- [ ] **Step 5: Implement the screen.** In `ui/team_select/team_select_screen.gd`:
  1. **Class doc:** replace "your team on the left, the roster in the middle" with "your team on the left, in the middle your beasts (while an own slot is selected) or the species roster (while an enemy slot is selected)". After the doc's last sentence add: `The own team is made of the active save's beasts (Individual beasts spec §8.3) and is saved after every change.`
  2. **Members:**
     - Add `var _save: SaveData` after `var _selection: TeamSelection`.
     - Add `var _beast_tiles := {}` after `var _tiles := {}`, with the doc `## Beast id -> RosterTile of the beast list.`
     - Replace `var _level_pickers: Array[SpinBox] = [null, null]` with `var _enemy_level: SpinBox`.
     - Add `var _beast_list: VBoxContainer` and `var _roster_list: VBoxContainer` after `var _dummy_tile: RosterTile`.
  3. **`_ready`:** replace the `_selection = TeamSelection.from_setup(...)` statement with:

```gdscript
	var setup := _start_setup()
	var own_size := setup.teams[maxi(setup.get_player_team(), 0)].members.size()
	_save = _load_save(own_size)
	_selection = TeamSelection.from_setup(
		setup,
		load(DEFAULT_TRAINER),
		_stat_config.default_level,
		CollectionTeam.beasts_of(_save, own_size)
	)
	if not _has_session_setup():
		# A fresh selection: the enemy starts at the own team's average level (spec §8.3).
		var average := CollectionTeam.average_level(_selection)
		if average > 0:
			_selection.set_level(TeamSelection.ENEMY, average)
```

  4. **Getters:** replace `get_level_picker` (and its doc) with:

```gdscript
## The enemy's beast level picker; own beasts have their own levels.
func get_enemy_level_picker() -> SpinBox:
	return _enemy_level


## The beast list's tile of the collection beast with [param beast_id].
func get_beast_tile(beast_id: int) -> RosterTile:
	return _beast_tiles[beast_id]
```

  5. **`_start_setup`, `_has_session_setup`, `_load_save`:** replace `_start_setup` with:

```gdscript
func _start_setup() -> BattleSetup:
	if _has_session_setup():
		return get_node(SESSION_PATH).battle_setup
	return load(DEFAULT_SETUP) as BattleSetup


## Whether the session holds the last fight's selection (then it is shown again).
func _has_session_setup() -> bool:
	var session := get_node_or_null(SESSION_PATH)
	return session != null and session.battle_setup != null


## The active save, or (started without one, e.g. from the editor) a starter collection with
## [param team_size] team slots that is never saved.
func _load_save(team_size: int) -> SaveData:
	var session := get_node_or_null(SESSION_PATH)
	if session != null and session.save_data != null:
		return session.save_data
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var xp_config := load(XpConfig.PATH) as XpConfig
	return StarterCollection.create_save(_roster, team_size, 0, rng, _stat_config, xp_config)
```

  6. **`_build`:** replace `teams.add_child(_build_roster())` with `teams.add_child(_build_middle())`.
  7. **`_build_team_column`:** replace `header.add_child(_build_level_picker(team))` with:

```gdscript
	if team == TeamSelection.ENEMY:
		header.add_child(_build_level_picker())
```

  8. **Middle column:** add before `_build_roster`:

```gdscript
## The middle column: the own beasts while an own slot is selected, the species roster (with
## Random and the training dummy) while an enemy slot is selected.
func _build_middle() -> VBoxContainer:
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_beast_list = _build_beast_list()
	column.add_child(_beast_list)
	_roster_list = _build_roster()
	column.add_child(_roster_list)
	return column


## The save's beasts as tiles; scrolls once the collection outgrows the column.
func _build_beast_list() -> VBoxContainer:
	var list := VBoxContainer.new()
	list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list.add_child(_make_label("Your beasts", 20))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var grid := GridContainer.new()
	grid.columns = ROSTER_COLUMNS
	for beast in _save.collection.get_beasts():
		var tile := RosterTile.new()
		tile.setup_beast(beast)
		tile.pressed.connect(_on_beast_tile_pressed.bind(beast))
		grid.add_child(tile)
		_beast_tiles[beast.id] = tile
	scroll.add_child(grid)
	list.add_child(scroll)
	return list
```

  9. **`_refresh`:** after the line `var enemy_selected := ...`, add:

```gdscript
	_beast_list.visible = not enemy_selected
	_roster_list.visible = enemy_selected
	for tile: RosterTile in _beast_tiles.values():
		tile.set_available(not _selection.is_used(tile.species, tile.beast))
```

  10. **Level picker:** replace `_build_level_picker(team)` and `_on_level_changed(value, team)`:
      - In the doc, "A level picker (1–256) in the title row: one beast level for the whole team." becomes "The enemy's level picker (1–256) in its title row: one beast level for the whole enemy team."
      - The signature becomes `func _build_level_picker() -> SpinBox:`.
      - `picker.value = _selection.get_level(team)` becomes `picker.value = _selection.get_level(TeamSelection.ENEMY)`.
      - `picker.value_changed.connect(_on_level_changed.bind(team))` becomes `picker.value_changed.connect(_on_level_changed)`.
      - `_level_pickers[team] = picker` becomes `_enemy_level = picker`.
      - The handler becomes:

```gdscript
func _on_level_changed(value: float) -> void:
	_selection.set_level(TeamSelection.ENEMY, roundi(value))
	_show_selected_beast()
```

  11. **`_show_selected_beast`:** change the doc to "Shows the stats of the selected beast (see [method _stats_of]), or the hint when the selected slot is empty, random or a training dummy." Replace `_stats_of` with:

```gdscript
## A collection beast's real stats (level, IVs, training); an enemy's placeholder stats at the
## enemy level (its genome is rolled when the battle starts).
func _stats_of(member: TeamMember, team: int) -> StatBlock:
	var beast := member.beast
	if beast != null:
		return StatBlock.compute(
			member.species, beast.level, _stat_config, beast.get_ivs(), beast.training
		)
	return StatBlock.compute(member.species, _selection.get_level(team), _stat_config)
```

  12. **Handlers:** add after `_on_tile_pressed`:

```gdscript


func _on_beast_tile_pressed(beast: BeastInstance) -> void:
	if _selection.put_beast(beast):
		_commit()
		_show_selected_beast()
		_refresh()
```

      - In `_on_ability_toggled`, call `_commit()` before `_refresh()` inside the `if`.
      - In `_on_reset`, call `_commit()` after `_selection.reset_loadout()`.
      - In `_on_fight`, call `_commit()` right before `session.start_battle(...)`.
      - Add after `_on_change_save`:

```gdscript


## Writes the own team into the active save and saves it (spec §6.5); does nothing for the
## unsaved starter collection of a screen started without a save.
func _commit() -> void:
	var session := get_node_or_null(SESSION_PATH)
	if session == null or session.save_data != _save:
		return
	_save.team = CollectionTeam.ids_of(_selection)
	session.save()
```

- [ ] **Step 6:** Run the four test scripts from Step 4 → PASS. If a layout test fails, report it with the sizes it printed: `test_the_layout_fits_with_the_longest_fight_hint`, `..._largest_ability_info` or `..._longest_beast_info`. The beast list's scroll container should keep the middle column's height at its previous size.

- [ ] **Step 7:** Run `./scripts/lint.ps1 -Fix` then `./scripts/lint.ps1`. Commit:

```bash
git add ui/team_select/team_select_screen.gd tests/helpers/fixtures.gd tests/ui/test_team_select_collection.gd tests/ui/test_team_select_collection.gd.uid tests/ui/test_team_select_screen.gd tests/ui/test_team_select_levels.gd tests/ui/test_team_select_flow.gd
git commit -m "feat: team select picks the own team from the collection

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 8: Spec, roadmap and full check

- [ ] **Step 1: Spec** (`docs/superpowers/specs/2026-12-20-individual-beasts-design.md`):
  - In §8.3, replace "The enemy keeps its level control, which starts at the rounded average level of the own team when the screen opens." with "The enemy keeps its level control. On a fresh selection it starts at the rounded average level of the own team; a selection restored after a battle keeps the enemy level the player chose."
  - In §8.3, after the bullet about the own side picking from the collection, add: `The middle column shows the own beasts while an own slot is selected and the species roster (with Random and the training dummy) while an enemy slot is selected. Two beasts of one species may share the team; the validator then refuses only the same beast twice.`
  - In §8.3, append to the stat preview bullet: "Enemies show placeholder stats at the enemy level: their genomes are rolled when the battle starts."
  - In §8.3, replace "New buttons: "Collection" and "Change save"" with "New buttons: "Collection" (with the collection screen, item 7) and "Change save"".
- [ ] **Step 2: Roadmap.** In `ROADMAP.md`, tick `* [x] Team select from collection — ...`.
- [ ] **Step 3:** Run `./scripts/test.ps1`. Expect all to pass: 974 + 4 + 9 + 3 + 11 + 4 + 2 + 2 − 3 + 7 = 1013. Run `./scripts/lint.ps1` → no problems.
- [ ] **Step 4: Manual check.** Start the game with `./scripts/editor.ps1`, then F5.
  1. New game, which opens the team select.
  2. Own slot 1: the middle column shows "Your beasts" with six level 5 beasts, two of them greyed out.
  3. Click an enemy slot: the roster appears; the enemy level is 5.
  4. Put a second beast into the own team, then FIGHT.
  5. Esc: the selection is still there.
  6. "Change save", then Continue: the team is kept.

  Report what you saw, or that you could not run the editor.
- [ ] **Step 5:** Commit:

```bash
git add ROADMAP.md docs/superpowers/specs/2026-12-20-individual-beasts-design.md
git commit -m "docs: tick team select from collection

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

- [ ] **Step 6:** Stop and hand over. Do not merge.
