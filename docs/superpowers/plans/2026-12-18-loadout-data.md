# Loadout Data Implementation Plan (Cycle 2, item 1)

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Species learn an ability pool, teams are made of members with their own loadouts (or random
picks), every battle fights with per-battle species copies, and the sandbox becomes the real battle scene
with a `GameSession` autoload and a "Team select (Esc)" exit.

**Architecture:** All rules stay in `core/` (`BeastSpeciesData`, `TeamMember`, `TeamSetup`, `BattleSetup`,
`Roster`, `DataValidator`). `BattleSetup.get_lineups(roster, rng)` turns members into
`BeastSpeciesData` copies whose `specials` are the loadout, so every battle consumer (BattleManager,
BeastActor, PlayerCommander, TrainerBrain, HUD) stays unchanged. `GameSession` (autoload, `battle/session/`)
carries the chosen setup between scenes.

**Tech Stack:** Godot 4.8 / GDScript, GUT 9.7.1, gdtoolkit.

**Spec:** `docs/superpowers/specs/2026-12-18-team-building-design.md` §3 and §11 item 1.

---

## Conventions for every task

- Branch: `feature/loadout-data`, created from `development` before Task 1:
  `git checkout development && git checkout -b feature/loadout-data`
- Run tests from the project root in PowerShell:
  - one script: `./scripts/test.ps1 -gselect=<test_file_name_without_.gd>`
  - all: `./scripts/test.ps1`
  - The script runs `--import` first, so new `class_name` scripts resolve. New `.gd` files get a
    `.gd.uid` file from Godot; commit it together with the script.
- Lint: `./scripts/lint.ps1` (auto-format with `./scripts/lint.ps1 -Fix`). Limits: line length 100,
  at most 20 public methods per file (test functions count), at most 6 returns per function.
- Write files with LF line endings, tabs for indentation in `.gd`.
- Commit messages end with:

  ```
  Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
  ```
- No pushes (no GitHub remote yet). No merge into `development` without the user's approval.

## File map

| File | Change |
|---|---|
| `core/combat/beast_species_data.gd` | `MAX_POOL`, `ability_pool` |
| `core/combat/data_validator.gd` | pool rules; team/member/loadout rules |
| `core/battle/team_member.gd` | **new** `TeamMember` |
| `core/battle/team_setup.gd` | `beasts` → `members`, `from_species()` |
| `core/battle/battle_setup.gd` | `get_lineups(roster, rng)` with copies and random draws |
| `core/battle/roster.gd` | **new** `Roster.load_species()` |
| `data/species/*.tres` | `ability_pool` (= current specials) |
| `data/battles/sandbox.tres` → `data/battles/default.tres` | members format |
| `data/battles/ai_vs_ai.tres` | members format |
| `battle/sandbox/actor_sandbox.*` → `battle/battle_scene.*` | `BattleScene`, setup fallback, Esc |
| `battle/session/game_session.gd` | **new** autoload `GameSession` |
| `ui/hud/battle_result_panel.gd`, `ui/hud/battle_hud.gd` | "Team select" button + signal |
| `project.godot` | main scene, autoload, `leave_battle` action (Esc) |
| `tools/balance_sim.gd` | members, `Roster`, new scene path |
| `tests/helpers/fixtures.gd` | `species_with_pool`, `team_setup`, `battle_setup`, `ids` |
| `tests/unit/combat/test_validate_species.gd` | pool tests |
| `tests/unit/battle/test_team_member.gd` | **new** |
| `tests/unit/battle/test_battle_setup.gd` | lineup tests (validator tests move out) |
| `tests/unit/battle/test_validate_battle_setup.gd` | **new** (moved + new validator tests) |
| `tests/unit/battle/test_roster.gd` | **new** |
| `tests/unit/data/test_game_data.gd` | pools, members |
| `tests/battle/test_actor_sandbox.gd` → `tests/battle/test_battle_scene.gd` | rename + session tests |
| `tests/battle/test_ai_battle_smoke.gd` | scene path |
| `tests/ui/test_battle_hud_flow.gd` | team select button |

---

### Task 1: Ability pool on species

**Files:**
- Modify: `core/combat/beast_species_data.gd`
- Modify: `core/combat/data_validator.gd` (`validate_species`, new `_validate_pool`)
- Modify: `tests/helpers/fixtures.gd` (new `species_with_pool`, `ids`)
- Test: `tests/unit/combat/test_validate_species.gd`

- [ ] **Step 1: Add the fixtures**

Append to `tests/helpers/fixtures.gd`:

```gdscript
## A species with [param pool_size] pool abilities (<id>_0, <id>_1, ...); the first
## [param default_size] of them form its default loadout (specials).
static func species_with_pool(
	id: StringName, pool_size: int, default_size: int = 0
) -> BeastSpeciesData:
	var s := species()
	s.id = id
	for i in pool_size:
		s.ability_pool.append(ability(StringName("%s_%d" % [id, i])))
	s.specials.assign(s.ability_pool.slice(0, default_size))
	return s


## The ids of [param resources] (abilities, species, ...) in order.
static func ids(resources: Array) -> Array:
	return resources.map(func(r: Resource) -> StringName: return r.get("id"))
```

- [ ] **Step 2: Write the failing tests**

Append to `tests/unit/combat/test_validate_species.gd`:

```gdscript
func test_pool_may_hold_six_abilities() -> void:
	var s := Fx.species_with_pool(&"test_beast", BeastSpeciesData.MAX_POOL, 4)
	assert_eq(DataValidator.validate_species(s), [] as Array[String])


func test_pool_holds_at_most_six_abilities() -> void:
	var s := Fx.species_with_pool(&"test_beast", BeastSpeciesData.MAX_POOL + 1)
	_assert_error(DataValidator.validate_species(s), "ability_pool")


func test_specials_must_come_from_the_pool() -> void:
	var s := Fx.species_with_pool(&"test_beast", 2)
	s.specials.append(Fx.ability(&"outsider"))
	_assert_error(DataValidator.validate_species(s), "outsider")


func test_pool_abilities_are_distinct() -> void:
	var s := Fx.species_with_pool(&"test_beast", 1)
	s.ability_pool.append(s.ability_pool[0])
	_assert_error(DataValidator.validate_species(s), "duplicate")


func test_pool_rejects_empty_slots() -> void:
	var s := Fx.species_with_pool(&"test_beast", 1)
	s.ability_pool.append(null)
	_assert_error(DataValidator.validate_species(s), "empty slot")


func test_pool_abilities_are_validated() -> void:
	var s := Fx.species_with_pool(&"test_beast", 1)
	s.ability_pool[0].cooldown = 0.0
	_assert_error(DataValidator.validate_species(s), "cooldown")
```

- [ ] **Step 3: Run the tests to verify they fail**

Run: `./scripts/test.ps1 -gselect=test_validate_species`
Expected: the 6 new tests fail with "Invalid access to property or key 'ability_pool'" (or a parse error
on the fixtures); the 12 existing tests may fail with them because the fixture script does not compile.

- [ ] **Step 4: Add the pool to `BeastSpeciesData`**

In `core/combat/beast_species_data.gd`, below `const MAX_SPECIALS := 4` add:

```gdscript
## Most abilities a species can know (its ability pool); loadouts are picked from the pool.
const MAX_POOL := 6
```

Replace the `Abilities` group with:

```gdscript
@export_group("Abilities")
## Used autonomously by the beast.
@export var basic_attack: AbilityData
## Every special the species knows (up to MAX_POOL); loadouts are picked from it.
@export var ability_pool: Array[AbilityData] = []
## Up to 4 specials, fired only on player order (slots Q/W/E/R). In data files this is the
## default loadout (taken from the pool); in battle it is the equipped loadout, because
## BattleSetup.get_lineups hands out a copy of the species per battle.
@export var specials: Array[AbilityData] = []
```

- [ ] **Step 5: Validate the pool**

In `core/combat/data_validator.gd`, at the end of `validate_species` replace

```gdscript
	if _has_duplicates(ability_ids):
		errors.append("%s: duplicate ability ids" % label)
	return errors
```

with

```gdscript
	if _has_duplicates(ability_ids):
		errors.append("%s: duplicate ability ids" % label)
	errors.append_array(_validate_pool(species, label))
	return errors
```

and add above `static func _has_duplicates`:

```gdscript
## Pool rules (Cycle 2 spec §3.1): at most MAX_POOL distinct abilities, every special comes
## from the pool. An empty pool is allowed (test species, beasts without a choice).
static func _validate_pool(species: BeastSpeciesData, label: String) -> Array[String]:
	var errors: Array[String] = []
	var pool := species.ability_pool
	if pool.size() > BeastSpeciesData.MAX_POOL:
		errors.append(
			(
				"%s: ability_pool holds at most %d abilities, has %d"
				% [label, BeastSpeciesData.MAX_POOL, pool.size()]
			)
		)
	if pool.has(null):
		errors.append("%s: ability_pool contains an empty slot" % label)
		return errors
	if _has_duplicates(pool.map(func(a: AbilityData) -> StringName: return a.id)):
		errors.append("%s: duplicate abilities in ability_pool" % label)
	if pool.is_empty():
		return errors
	for special in species.specials:
		if special != null and not pool.has(special):
			errors.append("%s: special '%s' is not in ability_pool" % [label, special.id])
	for ability in pool:
		if not species.specials.has(ability):
			errors.append_array(validate_ability(ability))
	return errors
```

- [ ] **Step 6: Run the tests to verify they pass**

Run: `./scripts/test.ps1 -gselect=test_validate_species`
Expected: 18/18 pass.

- [ ] **Step 7: Run all tests and lint**

Run: `./scripts/test.ps1` then `./scripts/lint.ps1`
Expected: all pass (the roster data has empty pools, which is still valid); lint clean.

- [ ] **Step 8: Commit**

```bash
git add core/combat/beast_species_data.gd core/combat/data_validator.gd tests/helpers/fixtures.gd tests/unit/combat/test_validate_species.gd
git commit -m "feat: add ability pool to species data"
```

---

### Task 2: Pools in the roster data

**Files:**
- Modify: `data/species/*.tres` (6 files)
- Test: `tests/unit/data/test_game_data.gd`

- [ ] **Step 1: Write the failing test**

Add to `tests/unit/data/test_game_data.gd` after `test_roster_species_are_valid_and_complete`:

```gdscript
func test_roster_pools_contain_the_default_loadout() -> void:
	for species: BeastSpeciesData in _load_all("res://data/species"):
		assert_between(
			species.ability_pool.size(),
			species.specials.size(),
			BeastSpeciesData.MAX_POOL,
			"%s pool size" % species.id
		)
		for special in species.specials:
			assert_has(species.ability_pool, special, "%s pool has %s" % [species.id, special.id])
```

- [ ] **Step 2: Run it to verify it fails**

Run: `./scripts/test.ps1 -gselect=test_game_data`
Expected: FAIL, pool size 0 is not between 3 and 6.

- [ ] **Step 3: Give every species a pool (its current 3 specials)**

Run from the project root (Bash):

```bash
python - <<'EOF'
import pathlib, re
for path in sorted(pathlib.Path("data/species").glob("*.tres")):
    text = path.read_text(encoding="utf-8")
    match = re.search(r"^specials = (.*)$", text, re.M)
    assert match and "ability_pool" not in text, path
    text = text.replace(match.group(0), f"ability_pool = {match.group(1)}\n{match.group(0)}")
    path.write_bytes(text.encode("utf-8"))
    print("pool added:", path)
EOF
git diff --stat data/species
```

Expected: 6 files, one added line each, for example in `dornranke.tres`:

```
ability_pool = Array[ExtResource("1_25xb7")]([ExtResource("6_fwlv5"), ExtResource("7_7odca"), ExtResource("8_c05qm")])
specials = Array[ExtResource("1_25xb7")]([ExtResource("6_fwlv5"), ExtResource("7_7odca"), ExtResource("8_c05qm")])
```

(The new abilities join the pools in item 4, `feature/new-abilities`.)

- [ ] **Step 4: Run the tests to verify they pass**

Run: `./scripts/test.ps1 -gselect=test_game_data`
Expected: all pass.

- [ ] **Step 5: Commit**

```bash
git add data/species tests/unit/data/test_game_data.gd
git commit -m "feat: give every roster species its ability pool"
```

---

### Task 3: `TeamMember`

**Files:**
- Create: `core/battle/team_member.gd`
- Test: `tests/unit/battle/test_team_member.gd`

- [ ] **Step 1: Write the failing tests**

Create `tests/unit/battle/test_team_member.gd`:

```gdscript
extends GutTest
## Tests for TeamMember: one team slot with its loadout (Cycle 2 spec §3.2).

const Fx = preload("res://tests/helpers/fixtures.gd")


func test_empty_loadout_means_the_default_loadout() -> void:
	var beast := Fx.species_with_pool(&"glut", 6, 3)
	assert_eq(Fx.ids(TeamMember.of(beast).get_loadout()), Fx.ids(beast.specials))


func test_chosen_loadout_is_used() -> void:
	var beast := Fx.species_with_pool(&"glut", 6, 3)
	var chosen := beast.ability_pool.slice(2, 6)
	assert_eq(Fx.ids(TeamMember.of(beast, chosen).get_loadout()), Fx.ids(chosen))


func test_random_pick_has_no_species() -> void:
	var member := TeamMember.random_pick()
	assert_true(member.random)
	assert_null(member.species)
```

- [ ] **Step 2: Run them to verify they fail**

Run: `./scripts/test.ps1 -gselect=test_team_member`
Expected: FAIL, identifier "TeamMember" not declared.

- [ ] **Step 3: Create `core/battle/team_member.gd`**

```gdscript
class_name TeamMember
extends Resource
## One slot of a team (Cycle 2 spec §3.2): a species and the abilities it takes into battle,
## or a random species drawn when the battle starts.

## The species in this slot; unused when [member random] is set.
@export var species: BeastSpeciesData
## Equipped abilities in slot order (Q, W, E, R), picked from the species' ability pool.
## Empty = the species' default loadout ([member BeastSpeciesData.specials]).
@export var loadout: Array[AbilityData] = []
## The species is drawn from the roster when the battle starts (with its default loadout).
@export var random := false


## A member with [param beast] and [param abilities] (empty = default loadout).
static func of(beast: BeastSpeciesData, abilities: Array = []) -> TeamMember:
	var member := TeamMember.new()
	member.species = beast
	member.loadout.assign(abilities)
	return member


## A member whose species is drawn when the battle starts.
static func random_pick() -> TeamMember:
	var member := TeamMember.new()
	member.random = true
	return member


## The abilities this member fights with: [member loadout], or the default loadout if empty.
func get_loadout() -> Array[AbilityData]:
	return loadout if not loadout.is_empty() else species.specials
```

- [ ] **Step 4: Run the tests to verify they pass**

Run: `./scripts/test.ps1 -gselect=test_team_member`
Expected: 3/3 pass.

- [ ] **Step 5: Lint and commit**

Run: `./scripts/lint.ps1` (expected clean)

```bash
git add core/battle/team_member.gd core/battle/team_member.gd.uid tests/unit/battle/test_team_member.gd tests/unit/battle/test_team_member.gd.uid
git commit -m "feat: add TeamMember with loadout and random pick"
```

---

### Task 4: Teams are made of members (migration)

`TeamSetup.beasts` becomes `TeamSetup.members`. This breaks every caller at once, so they all change in
this task: validator, `BattleSetup.get_lineups`, battle data, balance sim and tests.

**Files:**
- Modify: `core/battle/team_setup.gd`, `core/battle/battle_setup.gd`, `core/combat/data_validator.gd`
- Rename + rewrite: `data/battles/sandbox.tres` → `data/battles/default.tres`; rewrite `data/battles/ai_vs_ai.tres`
- Modify: `battle/sandbox/actor_sandbox.gd` (preload path only), `tools/balance_sim.gd`
- Modify: `tests/helpers/fixtures.gd`, `tests/unit/battle/test_battle_setup.gd`, `tests/unit/data/test_game_data.gd`
- Create: `tests/unit/battle/test_validate_battle_setup.gd` (validator tests move here)

- [ ] **Step 1: Add team fixtures**

Append to `tests/helpers/fixtures.gd`:

```gdscript
## A team of [param size] test beasts with distinct species ids (beast_0, beast_1, ...)
## and default loadouts; [param trainer] null = the player's team.
static func team_setup(size: int, trainer: TrainerProfile = null) -> TeamSetup:
	var beasts := []
	for i in size:
		var s := species()
		s.id = StringName("beast_%d" % i)
		beasts.append(s)
	return TeamSetup.from_species(beasts, trainer)


static func battle_setup(teams: Array) -> BattleSetup:
	var setup := BattleSetup.new()
	setup.teams.assign(teams)
	return setup
```

- [ ] **Step 2: Rewrite the setup tests against members**

Replace `tests/unit/battle/test_battle_setup.gd` with (the validator tests move to their own file):

```gdscript
extends GutTest
## Tests for BattleSetup: who commands each team and the line-ups handed to BattleManager.

const Fx = preload("res://tests/helpers/fixtures.gd")


func test_player_team_is_the_team_without_trainer() -> void:
	var setup := Fx.battle_setup([Fx.team_setup(2, TrainerProfile.new()), Fx.team_setup(2)])
	assert_eq(setup.get_player_team(), 1)


func test_no_player_team_when_every_team_has_a_trainer() -> void:
	var setup := Fx.battle_setup(
		[Fx.team_setup(2, TrainerProfile.new()), Fx.team_setup(2, TrainerProfile.new())]
	)
	assert_eq(setup.get_player_team(), -1)


func test_lineups_list_the_species_per_team() -> void:
	var setup := Fx.battle_setup([Fx.team_setup(1), Fx.team_setup(3, TrainerProfile.new())])
	var lineups := setup.get_lineups()
	assert_eq(lineups.size(), 2)
	assert_eq(Fx.ids(lineups[1]), [&"beast_0", &"beast_1", &"beast_2"])
```

Create `tests/unit/battle/test_validate_battle_setup.gd`:

```gdscript
extends GutTest
## Tests for DataValidator.validate_battle_setup: teams, members and loadouts.

const Fx = preload("res://tests/helpers/fixtures.gd")


func _assert_error(errors: Array[String], fragment: String) -> void:
	var found := errors.any(func(e: String) -> bool: return e.containsn(fragment))
	assert_true(found, "expected an error containing '%s', got %s" % [fragment, errors])


func _enemy() -> TeamSetup:
	return Fx.team_setup(1, TrainerProfile.new())


func test_valid_setup() -> void:
	var setup := Fx.battle_setup([Fx.team_setup(2), Fx.team_setup(2, TrainerProfile.new())])
	assert_eq(DataValidator.validate_battle_setup(setup), [] as Array[String])


func test_needs_at_least_two_teams() -> void:
	var setup := Fx.battle_setup([Fx.team_setup(2)])
	assert_eq(DataValidator.validate_battle_setup(setup).size(), 1)


func test_every_team_needs_a_beast() -> void:
	var setup := Fx.battle_setup([Fx.team_setup(0), _enemy()])
	assert_eq(DataValidator.validate_battle_setup(setup).size(), 1)


func test_rejects_empty_member_slots() -> void:
	var team := _enemy()
	team.members.append(null)
	var setup := Fx.battle_setup([Fx.team_setup(1), team])
	_assert_error(DataValidator.validate_battle_setup(setup), "empty beast slot")


func test_rejects_members_without_species() -> void:
	var team := _enemy()
	team.members.append(TeamMember.new())
	var setup := Fx.battle_setup([Fx.team_setup(1), team])
	_assert_error(DataValidator.validate_battle_setup(setup), "empty beast slot")


func test_at_most_one_player_team() -> void:
	var setup := Fx.battle_setup([Fx.team_setup(1), Fx.team_setup(1)])
	assert_eq(DataValidator.validate_battle_setup(setup).size(), 1)
```

In `tests/unit/data/test_game_data.gd`, replace the inner loop of `test_battle_setups_are_valid`

```gdscript
		for team in setup.teams:
			for species in team.beasts:
				assert_eq(DataValidator.validate_species(species), [] as Array[String])
```

with

```gdscript
		for team in setup.teams:
			for member in team.members:
				if not member.random:
					assert_eq(DataValidator.validate_species(member.species), [] as Array[String])
```

and add:

```gdscript
func test_default_battle_setup_exists() -> void:
	var setup: BattleSetup = load("res://data/battles/default.tres")
	assert_not_null(setup)
	assert_eq(setup.get_player_team(), 0)
```

- [ ] **Step 3: Run the tests to verify they fail**

Run: `./scripts/test.ps1 -gselect=test_battle_setup` and `./scripts/test.ps1 -gselect=test_validate_battle_setup`
Expected: FAIL, `TeamSetup.from_species` / `members` do not exist.

- [ ] **Step 4: Switch `TeamSetup` to members**

Replace `core/battle/team_setup.gd` with:

```gdscript
class_name TeamSetup
extends Resource
## One team of a battle: its members and who commands it.

## The line-up (any size). Spawn order = list order.
@export var members: Array[TeamMember] = []
## The AI trainer leading this team; empty = the player commands it.
@export var trainer: TrainerProfile


## A team of [param beasts] (BeastSpeciesData) with their default loadouts.
static func from_species(beasts: Array, leader: TrainerProfile = null) -> TeamSetup:
	var team := TeamSetup.new()
	for beast: BeastSpeciesData in beasts:
		team.members.append(TeamMember.of(beast))
	team.trainer = leader
	return team
```

In `core/battle/battle_setup.gd` replace `get_lineups` with:

```gdscript
## One Array of BeastSpeciesData per team, as BattleManager.setup takes it.
func get_lineups() -> Array:
	var lineups := []
	for team in teams:
		lineups.append(team.members.map(func(m: TeamMember) -> BeastSpeciesData: return m.species))
	return lineups
```

In `core/combat/data_validator.gd` replace `validate_battle_setup` with:

```gdscript
static func validate_battle_setup(setup: BattleSetup) -> Array[String]:
	var errors: Array[String] = []
	if setup.teams.size() < 2:
		errors.append("BattleSetup: needs at least 2 teams, has %d" % setup.teams.size())
	var player_teams := 0
	for i in setup.teams.size():
		var team := setup.teams[i]
		if team == null:
			errors.append("BattleSetup: team %d is empty" % i)
			continue
		errors.append_array(_validate_team(team, "BattleSetup: team %d" % i))
		if team.trainer == null:
			player_teams += 1
	if player_teams > 1:
		errors.append(
			"BattleSetup: at most one team without trainer (player), has %d" % player_teams
		)
	return errors
```

and add above `static func _has_duplicates`:

```gdscript
static func _validate_team(team: TeamSetup, label: String) -> Array[String]:
	var errors: Array[String] = []
	if team.members.is_empty():
		errors.append("%s needs at least one beast" % label)
	for member in team.members:
		if member == null or member.species == null:
			errors.append("%s has an empty beast slot" % label)
	return errors
```

- [ ] **Step 5: Migrate the battle data**

```bash
git mv data/battles/sandbox.tres data/battles/default.tres
```

Replace the whole content of `data/battles/default.tres` with:

```
[gd_resource type="Resource" script_class="BattleSetup" format=3]

[ext_resource type="Script" path="res://core/battle/battle_setup.gd" id="1_setup"]
[ext_resource type="Script" path="res://core/battle/team_setup.gd" id="2_team"]
[ext_resource type="Script" path="res://core/battle/team_member.gd" id="3_member"]
[ext_resource type="Resource" path="res://data/species/glutschwinge.tres" id="4_glutschwinge"]
[ext_resource type="Resource" path="res://data/species/dornranke.tres" id="5_dornranke"]
[ext_resource type="Resource" path="res://data/species/gezeitenschlund.tres" id="6_gezeitenschlund"]
[ext_resource type="Resource" path="res://data/species/funkenwerk.tres" id="7_funkenwerk"]
[ext_resource type="Resource" path="res://data/trainers/normal.tres" id="8_normal"]

[sub_resource type="Resource" id="TeamMember_glutschwinge"]
script = ExtResource("3_member")
species = ExtResource("4_glutschwinge")

[sub_resource type="Resource" id="TeamMember_dornranke"]
script = ExtResource("3_member")
species = ExtResource("5_dornranke")

[sub_resource type="Resource" id="TeamMember_gezeitenschlund"]
script = ExtResource("3_member")
species = ExtResource("6_gezeitenschlund")

[sub_resource type="Resource" id="TeamMember_funkenwerk"]
script = ExtResource("3_member")
species = ExtResource("7_funkenwerk")

[sub_resource type="Resource" id="TeamSetup_blue"]
script = ExtResource("2_team")
members = Array[ExtResource("3_member")]([SubResource("TeamMember_glutschwinge"), SubResource("TeamMember_dornranke")])

[sub_resource type="Resource" id="TeamSetup_red"]
script = ExtResource("2_team")
members = Array[ExtResource("3_member")]([SubResource("TeamMember_gezeitenschlund"), SubResource("TeamMember_funkenwerk")])
trainer = ExtResource("8_normal")

[resource]
script = ExtResource("1_setup")
teams = Array[ExtResource("2_team")]([SubResource("TeamSetup_blue"), SubResource("TeamSetup_red")])
```

Replace the whole content of `data/battles/ai_vs_ai.tres` with the same text, except that
`TeamSetup_blue` also gets a trainer:

```
[sub_resource type="Resource" id="TeamSetup_blue"]
script = ExtResource("2_team")
members = Array[ExtResource("3_member")]([SubResource("TeamMember_glutschwinge"), SubResource("TeamMember_dornranke")])
trainer = ExtResource("8_normal")
```

In `battle/sandbox/actor_sandbox.gd` change the export default:

```gdscript
@export var setup: BattleSetup = preload("res://data/battles/default.tres")
```

- [ ] **Step 6: Update the balance sim**

In `tools/balance_sim.gd`, replace the team-building loop in `_play`

```gdscript
	for lineup: Array in lineups:
		var team := TeamSetup.new()
		for id: StringName in lineup:
			team.beasts.append(roster[id])
		team.trainer = trainer
		setup.teams.append(team)
```

with

```gdscript
	for lineup: Array in lineups:
		var beasts := lineup.map(func(id: StringName) -> BeastSpeciesData: return roster[id])
		setup.teams.append(TeamSetup.from_species(beasts, trainer))
```

- [ ] **Step 7: Check that no caller of the old field is left**

Run: `git grep -n "\.beasts\b\|sandbox\.tres" -- core battle ui tools tests data`
Expected: no output.

- [ ] **Step 8: Run all tests and lint**

Run: `./scripts/test.ps1` then `./scripts/lint.ps1`
Expected: all pass (the sandbox scene, smoke test and game data tests run on the migrated data);
lint clean.

- [ ] **Step 9: Commit**

```bash
git add -A core data tools tests battle
git commit -m "feat: build teams from members and migrate battle setups"
```

---

### Task 5: Battle copies with the member's loadout

**Files:**
- Modify: `core/battle/battle_setup.gd`
- Test: `tests/unit/battle/test_battle_setup.gd`

- [ ] **Step 1: Write the failing tests**

Append to `tests/unit/battle/test_battle_setup.gd`:

```gdscript
func _player_team(members: Array) -> BattleSetup:
	var team := TeamSetup.new()
	team.members.assign(members)
	return Fx.battle_setup([team, Fx.team_setup(1, TrainerProfile.new())])


func test_lineup_copy_takes_the_member_loadout() -> void:
	var beast := Fx.species_with_pool(&"glut", 6, 3)
	var chosen := beast.ability_pool.slice(2, 6)
	var copy: BeastSpeciesData = _player_team([TeamMember.of(beast, chosen)]).get_lineups()[0][0]
	assert_eq(copy.id, &"glut")
	assert_eq(Fx.ids(copy.specials), Fx.ids(chosen))


func test_lineup_copy_without_loadout_takes_the_default_loadout() -> void:
	var beast := Fx.species_with_pool(&"glut", 6, 3)
	var copy: BeastSpeciesData = _player_team([TeamMember.of(beast)]).get_lineups()[0][0]
	assert_eq(Fx.ids(copy.specials), Fx.ids(beast.specials))


func test_lineup_copies_leave_the_species_untouched() -> void:
	var beast := Fx.species_with_pool(&"glut", 6, 3)
	var default_ids := Fx.ids(beast.specials)
	var member := TeamMember.of(beast, beast.ability_pool.slice(3, 6))
	var copy: BeastSpeciesData = _player_team([member]).get_lineups()[0][0]
	assert_ne(copy, beast, "a copy, not the species resource itself")
	assert_eq(copy.max_hp, beast.max_hp)
	assert_eq(Fx.ids(beast.specials), default_ids)
```

- [ ] **Step 2: Run them to verify they fail**

Run: `./scripts/test.ps1 -gselect=test_battle_setup`
Expected: `test_lineup_copy_takes_the_member_loadout` fails (specials are the default 3) and
`test_lineup_copies_leave_the_species_untouched` fails (`copy` is `beast`).

- [ ] **Step 3: Return battle copies**

In `core/battle/battle_setup.gd` replace `get_lineups` with:

```gdscript
## One Array of BeastSpeciesData per team, as BattleManager.setup takes it. Every entry is a
## battle copy of the member's species whose specials are the member's loadout.
func get_lineups() -> Array:
	var lineups := []
	for team in teams:
		var lineup := []
		for member in team.members:
			lineup.append(_battle_copy(member.species, member.get_loadout()))
		lineups.append(lineup)
	return lineups


## A copy of [param beast] for one battle; the species resource itself stays untouched.
static func _battle_copy(
	beast: BeastSpeciesData, loadout: Array[AbilityData]
) -> BeastSpeciesData:
	var copy: BeastSpeciesData = beast.duplicate()
	copy.specials = loadout.duplicate()
	return copy
```

- [ ] **Step 4: Run the tests to verify they pass**

Run: `./scripts/test.ps1 -gselect=test_battle_setup`
Expected: 6/6 pass.

- [ ] **Step 5: Run all tests, lint, commit**

Run: `./scripts/test.ps1` then `./scripts/lint.ps1` (expected: all pass, clean)

```bash
git add core/battle/battle_setup.gd tests/unit/battle/test_battle_setup.gd
git commit -m "feat: fight with per-battle species copies carrying the loadout"
```

---

### Task 6: Random members

**Files:**
- Modify: `core/battle/battle_setup.gd`
- Test: `tests/unit/battle/test_battle_setup.gd`

- [ ] **Step 1: Write the failing tests**

Append to `tests/unit/battle/test_battle_setup.gd`:

```gdscript
func _rng(seed_value: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	return rng


func _roster() -> Array:
	return [Fx.species_with_pool(&"a", 4, 3), Fx.species_with_pool(&"b", 4, 3)]


func test_random_member_is_drawn_from_the_roster() -> void:
	var setup := _player_team([TeamMember.random_pick()])
	for seed_value in 10:
		var copy: BeastSpeciesData = setup.get_lineups(_roster(), _rng(seed_value))[0][0]
		assert_has([&"a", &"b"], copy.id)


func test_random_member_skips_species_already_in_the_team() -> void:
	var roster := _roster()
	var setup := _player_team([TeamMember.of(roster[0]), TeamMember.random_pick()])
	for seed_value in 10:
		var lineup: Array = setup.get_lineups(roster, _rng(seed_value))[0]
		assert_eq(Fx.ids(lineup), [&"a", &"b"])


func test_random_members_differ_from_each_other() -> void:
	var setup := _player_team([TeamMember.random_pick(), TeamMember.random_pick()])
	for seed_value in 10:
		var ids := Fx.ids(setup.get_lineups(_roster(), _rng(seed_value))[0])
		assert_ne(ids[0], ids[1])


func test_random_member_takes_the_default_loadout() -> void:
	var roster := [Fx.species_with_pool(&"a", 6, 3)]
	var setup := _player_team([TeamMember.random_pick()])
	var copy: BeastSpeciesData = setup.get_lineups(roster, _rng(1))[0][0]
	assert_eq(Fx.ids(copy.specials), Fx.ids((roster[0] as BeastSpeciesData).specials))
```

- [ ] **Step 2: Run them to verify they fail**

Run: `./scripts/test.ps1 -gselect=test_battle_setup`
Expected: FAIL, `get_lineups` takes no arguments ("Too many arguments").

- [ ] **Step 3: Resolve random members**

In `core/battle/battle_setup.gd` replace `get_lineups` (keep `_battle_copy`) with:

```gdscript
## One Array of BeastSpeciesData per team, as BattleManager.setup takes it. Every entry is a
## battle copy of the member's species whose specials are the member's loadout. Random
## members are drawn from [param roster] with [param rng]: a species not yet in their team,
## with its default loadout.
func get_lineups(roster: Array = [], rng: RandomNumberGenerator = null) -> Array:
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()
	var lineups := []
	for team in teams:
		lineups.append(_team_lineup(team, roster, rng))
	return lineups


func _team_lineup(team: TeamSetup, roster: Array, rng: RandomNumberGenerator) -> Array:
	var used: Array[StringName] = []
	for member in team.members:
		if not member.random:
			used.append(member.species.id)
	var lineup := []
	for member in team.members:
		if not member.random:
			lineup.append(_battle_copy(member.species, member.get_loadout()))
			continue
		var drawn := _draw(roster, used, rng)
		if drawn == null:
			push_error("BattleSetup: no roster to draw a random beast from")
			continue
		used.append(drawn.id)
		lineup.append(_battle_copy(drawn, drawn.specials))
	return lineup


## A random roster species whose id is not in [param used]; any roster species when all are
## used (team larger than the roster). Null for an empty roster.
static func _draw(
	roster: Array, used: Array[StringName], rng: RandomNumberGenerator
) -> BeastSpeciesData:
	if roster.is_empty():
		return null
	var candidates := roster.filter(
		func(beast: BeastSpeciesData) -> bool: return not used.has(beast.id)
	)
	if candidates.is_empty():
		candidates = roster
	return candidates[rng.randi_range(0, candidates.size() - 1)]
```

- [ ] **Step 4: Run the tests to verify they pass**

Run: `./scripts/test.ps1 -gselect=test_battle_setup`
Expected: 10/10 pass.

- [ ] **Step 5: Run all tests, lint, commit**

Run: `./scripts/test.ps1` then `./scripts/lint.ps1` (expected: all pass, clean)

```bash
git add core/battle/battle_setup.gd tests/unit/battle/test_battle_setup.gd
git commit -m "feat: draw random team members from the roster"
```

---

### Task 7: Loadout and team validation

**Files:**
- Modify: `core/combat/data_validator.gd` (`_validate_team`, new `_validate_loadout`)
- Test: `tests/unit/battle/test_validate_battle_setup.gd`

- [ ] **Step 1: Write the failing tests**

Append to `tests/unit/battle/test_validate_battle_setup.gd`:

```gdscript
func _with_player_member(member: TeamMember) -> BattleSetup:
	var player := TeamSetup.new()
	player.members.append(member)
	return Fx.battle_setup([player, _enemy()])


func test_loadout_from_the_pool_is_valid() -> void:
	var beast := Fx.species_with_pool(&"glut", 6, 4)
	var setup := _with_player_member(TeamMember.of(beast, beast.ability_pool.slice(2, 6)))
	assert_eq(DataValidator.validate_battle_setup(setup), [] as Array[String])


func test_loadout_holds_at_most_four_abilities() -> void:
	var beast := Fx.species_with_pool(&"glut", 6, 4)
	var setup := _with_player_member(TeamMember.of(beast, beast.ability_pool))
	_assert_error(DataValidator.validate_battle_setup(setup), "at most 4")


func test_loadout_abilities_come_from_the_pool() -> void:
	var beast := Fx.species_with_pool(&"glut", 6, 4)
	var setup := _with_player_member(TeamMember.of(beast, [Fx.ability(&"stolen")]))
	_assert_error(DataValidator.validate_battle_setup(setup), "stolen")


func test_loadout_abilities_are_distinct() -> void:
	var beast := Fx.species_with_pool(&"glut", 6, 4)
	var twice := [beast.ability_pool[0], beast.ability_pool[0]]
	var setup := _with_player_member(TeamMember.of(beast, twice))
	_assert_error(DataValidator.validate_battle_setup(setup), "duplicate")


func test_same_species_twice_in_a_team_is_rejected() -> void:
	var beast := Fx.species_with_pool(&"glut", 6, 4)
	var setup := Fx.battle_setup([TeamSetup.from_species([beast, beast]), _enemy()])
	_assert_error(DataValidator.validate_battle_setup(setup), "twice")


func test_mirror_match_across_teams_is_allowed() -> void:
	var beast := Fx.species_with_pool(&"glut", 6, 4)
	var setup := Fx.battle_setup(
		[TeamSetup.from_species([beast]), TeamSetup.from_species([beast], TrainerProfile.new())]
	)
	assert_eq(DataValidator.validate_battle_setup(setup), [] as Array[String])


func test_random_member_needs_no_species() -> void:
	var setup := _with_player_member(TeamMember.random_pick())
	assert_eq(DataValidator.validate_battle_setup(setup), [] as Array[String])
```

- [ ] **Step 2: Run them to verify they fail**

Run: `./scripts/test.ps1 -gselect=test_validate_battle_setup`
Expected: `at most 4`, `stolen`, `duplicate`, `twice` find no error; the random member reports
"empty beast slot". The other two pass already.

- [ ] **Step 3: Validate members and loadouts**

In `core/combat/data_validator.gd` replace `_validate_team` with:

```gdscript
static func _validate_team(team: TeamSetup, label: String) -> Array[String]:
	var errors: Array[String] = []
	if team.members.is_empty():
		errors.append("%s needs at least one beast" % label)
	var species_ids: Array[StringName] = []
	for member in team.members:
		if member != null and member.random:
			continue
		if member == null or member.species == null:
			errors.append("%s has an empty beast slot" % label)
			continue
		species_ids.append(member.species.id)
		errors.append_array(_validate_loadout(member, "%s, %s" % [label, member.species.id]))
	if _has_duplicates(species_ids):
		errors.append("%s has the same species twice" % label)
	return errors


## A chosen loadout: at most MAX_SPECIALS distinct abilities from the species' pool.
## An empty loadout means the default loadout, which validate_species checks.
static func _validate_loadout(member: TeamMember, label: String) -> Array[String]:
	var errors: Array[String] = []
	var loadout := member.loadout
	if loadout.size() > BeastSpeciesData.MAX_SPECIALS:
		errors.append(
			(
				"%s: at most %d abilities in the loadout, has %d"
				% [label, BeastSpeciesData.MAX_SPECIALS, loadout.size()]
			)
		)
	if _has_duplicates(loadout):
		errors.append("%s: duplicate abilities in the loadout" % label)
	for ability in loadout:
		if ability == null or not member.species.ability_pool.has(ability):
			var ability_id: StringName = ability.id if ability != null else &"<empty>"
			errors.append("%s: loadout ability '%s' is not in the pool" % [label, ability_id])
	return errors
```

- [ ] **Step 4: Run the tests to verify they pass**

Run: `./scripts/test.ps1 -gselect=test_validate_battle_setup`
Expected: 13/13 pass.

- [ ] **Step 5: Run all tests, lint, commit**

Run: `./scripts/test.ps1` then `./scripts/lint.ps1` (expected: all pass, clean)

```bash
git add core/combat/data_validator.gd tests/unit/battle/test_validate_battle_setup.gd
git commit -m "feat: validate loadouts and unique species per team"
```

---

### Task 8: `Roster`

**Files:**
- Create: `core/battle/roster.gd`
- Modify: `tools/balance_sim.gd` (`_load_roster`, drop `SPECIES_DIR`)
- Test: `tests/unit/battle/test_roster.gd`

- [ ] **Step 1: Write the failing test**

Create `tests/unit/battle/test_roster.gd`:

```gdscript
extends GutTest
## Tests for Roster: the playable species from data/species.

const Fx = preload("res://tests/helpers/fixtures.gd")


func test_loads_every_species_sorted_by_id() -> void:
	assert_eq(
		Fx.ids(Roster.load_species()),
		[&"aschmotte", &"dornranke", &"felsbrecher", &"funkenwerk", &"gezeitenschlund", &"glutschwinge"]
	)
```

(If the expected-ids line is over 100 characters after formatting, `./scripts/lint.ps1 -Fix` wraps it.)

- [ ] **Step 2: Run it to verify it fails**

Run: `./scripts/test.ps1 -gselect=test_roster`
Expected: FAIL, identifier "Roster" not declared.

- [ ] **Step 3: Create `core/battle/roster.gd`**

```gdscript
class_name Roster
extends RefCounted
## The playable species: every BeastSpeciesData in data/species, sorted by id.
## Random team members are drawn from it.

const SPECIES_DIR := "res://data/species"


static func load_species(dir: String = SPECIES_DIR) -> Array[BeastSpeciesData]:
	var roster: Array[BeastSpeciesData] = []
	for file in DirAccess.get_files_at(dir):
		var path := dir.path_join(file.trim_suffix(".remap"))
		if path.ends_with(".tres"):
			roster.append(load(path) as BeastSpeciesData)
	roster.sort_custom(
		func(a: BeastSpeciesData, b: BeastSpeciesData) -> bool: return String(a.id) < String(b.id)
	)
	return roster
```

- [ ] **Step 4: Run the test to verify it passes**

Run: `./scripts/test.ps1 -gselect=test_roster`
Expected: 1/1 pass.

- [ ] **Step 5: Let the balance sim use it**

In `tools/balance_sim.gd` delete `const SPECIES_DIR := "res://data/species"` and replace `_load_roster` with:

```gdscript
func _load_roster() -> Dictionary:
	var roster := {}
	for species in Roster.load_species():
		roster[species.id] = species
	return roster
```

- [ ] **Step 6: Lint and commit**

Run: `./scripts/lint.ps1` (expected clean)

```bash
git add core/battle/roster.gd core/battle/roster.gd.uid tests/unit/battle/test_roster.gd tests/unit/battle/test_roster.gd.uid tools/balance_sim.gd
git commit -m "feat: add Roster loader for the playable species"
```

---

### Task 9: The sandbox becomes the battle scene

**Files:**
- Rename: `battle/sandbox/actor_sandbox.{gd,gd.uid,tscn}` → `battle/battle_scene.{gd,gd.uid,tscn}`
- Rename: `tests/battle/test_actor_sandbox.{gd,gd.uid}` → `tests/battle/test_battle_scene.{gd,gd.uid}`
- Modify: `project.godot`, `tests/battle/test_ai_battle_smoke.gd`, `tools/balance_sim.gd`, `ui/hud/battle_hud.gd` (comment)

- [ ] **Step 1: Move the test and point it to the new scene (fails first)**

```bash
git mv tests/battle/test_actor_sandbox.gd tests/battle/test_battle_scene.gd
git mv tests/battle/test_actor_sandbox.gd.uid tests/battle/test_battle_scene.gd.uid
```

Replace `tests/battle/test_battle_scene.gd` with:

```gdscript
extends GutTest
## Tests for the battle scene: line-ups, commanders and the battle start.

const SCENE := preload("res://battle/battle_scene.tscn")


func _spawn(setup: BattleSetup = null) -> BattleScene:
	var scene: BattleScene = SCENE.instantiate()
	if setup != null:
		scene.setup = setup
	add_child_autofree(scene)
	await wait_physics_frames(2)
	return scene


func test_spawns_two_teams_of_two() -> void:
	var scene := await _spawn()
	var actors := scene.find_children("*", "BeastActor", true, false)
	assert_eq(actors.size(), 4)
	var teams := {}
	for actor: BeastActor in actors:
		teams[actor.state.team] = true
	assert_eq(teams.size(), 2)
	for team: int in teams:
		assert_eq(actors.filter(func(a: BeastActor) -> bool: return a.state.team == team).size(), 2)


func test_red_team_is_led_by_a_normal_enemy_trainer() -> void:
	var scene := await _spawn()
	var trainers := scene.find_children("*", "EnemyCommander", true, false)
	assert_eq(trainers.size(), 1)
	var trainer: EnemyCommander = trainers[0]
	assert_eq(trainer.get_team(), 1)
	assert_eq(trainer.get_profile().id, &"normal")


func test_battle_starts_with_a_countdown_and_locked_orders() -> void:
	var scene := await _spawn()
	var manager: BattleManager = scene.find_children("*", "BattleManager", true, false)[0]
	assert_ne(manager.get_phase(), BattleManager.Phase.FIGHTING)
	var player: PlayerCommander = scene.find_children("*", "PlayerCommander", true, false)[0]
	assert_false(player.enabled, "no orders before the fight")
	await wait_until(
		func() -> bool: return manager.get_phase() == BattleManager.Phase.FIGHTING, 6.0
	)
	assert_true(player.enabled)


func test_ai_vs_ai_setup_has_two_trainers_and_no_player() -> void:
	var scene := await _spawn(load("res://data/battles/ai_vs_ai.tres"))
	assert_eq(scene.find_children("*", "EnemyCommander", true, false).size(), 2)
	assert_eq(scene.find_children("*", "PlayerCommander", true, false).size(), 0)
```

In `tests/battle/test_ai_battle_smoke.gd` replace

```gdscript
const SANDBOX_SCENE := preload("res://battle/sandbox/actor_sandbox.tscn")
```

with

```gdscript
const SCENE := preload("res://battle/battle_scene.tscn")
```

and in `test_ai_vs_ai_battle_ends_with_a_result` rename `SANDBOX_SCENE` → `SCENE` and the local
variable `sandbox` → `scene` (4 occurrences).

- [ ] **Step 2: Run them to verify they fail**

Run: `./scripts/test.ps1 -gselect=test_battle_scene`
Expected: FAIL, `res://battle/battle_scene.tscn` cannot be loaded.

- [ ] **Step 3: Move the scene**

```bash
git mv battle/sandbox/actor_sandbox.gd battle/battle_scene.gd
git mv battle/sandbox/actor_sandbox.gd.uid battle/battle_scene.gd.uid
git mv battle/sandbox/actor_sandbox.tscn battle/battle_scene.tscn
```

In `battle/battle_scene.tscn`:
- `path="res://battle/sandbox/actor_sandbox.gd" id="1_sandbox"` → `path="res://battle/battle_scene.gd" id="1_scene"`
- `script = ExtResource("1_sandbox")` → `script = ExtResource("1_scene")`
- `[node name="ActorSandbox" type="Node3D"]` → `[node name="BattleScene" type="Node3D"]`

In `battle/battle_scene.gd` replace the first lines up to (not including) `## Trainer difficulties` with:

```gdscript
class_name BattleScene
extends Node3D
## The battle scene: runs the battle described by [member setup] (data/battles/*.tres).
## A BattleManager runs the battle (countdown, win detection); the team without trainer is
## commanded by the player (PlayerCommander), every other team by its AI trainer
## (EnemyCommander). With a trainer on every team it is an AI-vs-AI battle to watch.
##
## Debug controls: T = cycle all trainers' difficulty (off / easy / normal / hard),
## Enter = restart.

```

In `project.godot`:

```
run/main_scene="res://battle/battle_scene.tscn"
```

In `tools/balance_sim.gd`:

```gdscript
const SCENE_PATH := "res://battle/battle_scene.tscn"
```

In `ui/hud/battle_hud.gd` change the comment `## Room below the ability bar (help line of the sandbox).`
to `## Room below the ability bar (help line of the battle scene).`

Remove the empty folder if git left it: `rmdir battle/sandbox` (ignore an error if it is already gone).

- [ ] **Step 4: Check for leftovers**

Run: `git grep -n "sandbox" -- battle core ui tools tests project.godot`
Expected: no output.

- [ ] **Step 5: Run all tests and lint**

Run: `./scripts/test.ps1` then `./scripts/lint.ps1`
Expected: all pass, clean.

- [ ] **Step 6: Commit**

```bash
git add -A battle tests tools ui project.godot
git commit -m "refactor: turn the actor sandbox into the battle scene"
```

---

### Task 10: `GameSession` and the setup fallback

**Files:**
- Create: `battle/session/game_session.gd`
- Modify: `project.godot` (`[autoload]`), `battle/battle_scene.gd`
- Test: `tests/battle/test_battle_scene.gd`

- [ ] **Step 1: Write the failing tests**

In `tests/battle/test_battle_scene.gd` add below `const SCENE`:

```gdscript
const Fx = preload("res://tests/helpers/fixtures.gd")
```

and below `_spawn`:

```gdscript
func after_each() -> void:
	GameSession.battle_setup = null
	GameSession.scene_changer = Callable()


func test_without_setup_it_runs_the_session_battle() -> void:
	GameSession.battle_setup = load("res://data/battles/ai_vs_ai.tres")
	var scene := await _spawn()
	assert_eq(scene.find_children("*", "EnemyCommander", true, false).size(), 2)


func test_without_any_setup_it_runs_the_default_battle() -> void:
	var scene := await _spawn()
	assert_eq(scene.setup.resource_path, BattleScene.DEFAULT_SETUP)


func test_random_members_are_drawn_from_the_roster() -> void:
	var player := TeamSetup.new()
	player.members.append(TeamMember.random_pick())
	player.members.append(TeamMember.random_pick())
	var enemy := TeamSetup.from_species(
		[load("res://data/species/felsbrecher.tres")], load("res://data/trainers/normal.tres")
	)
	var scene := await _spawn(Fx.battle_setup([player, enemy]))
	var roster_ids := Fx.ids(Roster.load_species())
	var blue := scene.find_children("*", "BeastActor", true, false).filter(
		func(a: BeastActor) -> bool: return a.state.team == 0
	)
	assert_eq(blue.size(), 2)
	for actor: BeastActor in blue:
		assert_has(roster_ids, actor.state.species.id)
```

- [ ] **Step 2: Run them to verify they fail**

Run: `./scripts/test.ps1 -gselect=test_battle_scene`
Expected: FAIL, identifier "GameSession" not declared (whole script fails to compile).

- [ ] **Step 3: Create the autoload**

Create `battle/session/game_session.gd`:

```gdscript
extends Node
## Autoload "GameSession" (Cycle 2 spec §3.3): what the player picked for the next battle.
## Lives as long as the game runs; nothing is saved to disk.

## Where "Team select (Esc)" leads.
## TODO(team-select-screen): res://ui/team_select/team_select_screen.tscn once it exists
## (TODO.md Cycle 2 item 6); until then the battle scene simply starts again.
const TEAM_SELECT_SCENE := "res://battle/battle_scene.tscn"

## The battle the team select screen set up; null until the player picked one.
var battle_setup: BattleSetup
## Test seam: when valid, called with the scene path instead of changing the scene.
var scene_changer: Callable


## Leaves the current scene for the team select screen.
func go_to_team_select() -> void:
	if scene_changer.is_valid():
		scene_changer.call(TEAM_SELECT_SCENE)
	else:
		get_tree().change_scene_to_file(TEAM_SELECT_SCENE)
```

In `project.godot` add this section between `[application]` and `[editor_plugins]`:

```
[autoload]

GameSession="*res://battle/session/game_session.gd"

```

- [ ] **Step 4: Read the setup from the session, draw from the roster**

In `battle/battle_scene.gd` replace

```gdscript
@export var setup: BattleSetup = preload("res://data/battles/default.tres")
```

with

```gdscript
## The battle when neither the scene nor GameSession sets one (e.g. started from the editor).
const DEFAULT_SETUP := "res://data/battles/default.tres"
```

placed directly below `const TRAINER_LEVELS ...`, and below the constants:

```gdscript
## The battle to run. Empty = GameSession.battle_setup, or DEFAULT_SETUP if that is empty too.
@export var setup: BattleSetup
```

At the start of `_ready` insert:

```gdscript
	if setup == null:
		setup = _session_setup()
```

and change the line that sets up the manager to:

```gdscript
	_manager.setup(_arena, _controller, setup.get_lineups(Roster.load_species()))
```

Add below `_ready`:

```gdscript
func _session_setup() -> BattleSetup:
	if GameSession.battle_setup != null:
		return GameSession.battle_setup
	return load(DEFAULT_SETUP) as BattleSetup
```

- [ ] **Step 5: Run the tests to verify they pass**

Run: `./scripts/test.ps1 -gselect=test_battle_scene`
Expected: 7/7 pass.

- [ ] **Step 6: Run all tests, lint, commit**

Run: `./scripts/test.ps1` then `./scripts/lint.ps1` (expected: all pass, clean)

```bash
git add battle/session battle/battle_scene.gd project.godot tests/battle/test_battle_scene.gd
git commit -m "feat: add GameSession autoload as the battle scene's setup source"
```

---

### Task 11: Esc and the "Team select" button

**Files:**
- Modify: `project.godot` (input action `leave_battle`)
- Modify: `ui/hud/battle_result_panel.gd`, `ui/hud/battle_hud.gd`
- Modify: `battle/battle_scene.gd`, `battle/battle_scene.tscn` (help text)
- Test: `tests/ui/test_battle_hud_flow.gd`, `tests/battle/test_battle_scene.gd`

- [ ] **Step 1: Write the failing tests**

Append to `tests/ui/test_battle_hud_flow.gd`:

```gdscript
func test_team_select_button_requests_the_team_select() -> void:
	watch_signals(_hud)
	_hud.show_result(1, PLAYER_TEAM, 10.0)
	_hud.get_team_select_button().pressed.emit()
	assert_signal_emitted(_hud, "team_select_requested")
	assert_string_contains(_hud.get_team_select_button().text, "Team select")
```

Append to `tests/battle/test_battle_scene.gd`:

```gdscript
func _record_scene_changes() -> Array:
	var targets := []
	GameSession.scene_changer = func(path: String) -> void: targets.append(path)
	return targets


func test_esc_leaves_for_the_team_select() -> void:
	var targets := _record_scene_changes()
	await _spawn()
	var esc := InputEventAction.new()
	esc.action = "leave_battle"
	esc.pressed = true
	Input.parse_input_event(esc)
	await wait_process_frames(2)
	assert_eq(targets, [GameSession.TEAM_SELECT_SCENE])


func test_result_button_leaves_for_the_team_select() -> void:
	var targets := _record_scene_changes()
	var scene := await _spawn()
	var hud: BattleHud = scene.get_node("BattleHud")
	hud.get_team_select_button().pressed.emit()
	assert_eq(targets, [GameSession.TEAM_SELECT_SCENE])
```

- [ ] **Step 2: Run them to verify they fail**

Run: `./scripts/test.ps1 -gselect=test_battle_hud_flow` and `./scripts/test.ps1 -gselect=test_battle_scene`
Expected: FAIL, `get_team_select_button` does not exist; the Esc test records nothing.

- [ ] **Step 3: Add the `leave_battle` action (Esc)**

In `project.godot`, in `[input]` directly after the `debug_trainer_level={...}` block, add:

```
leave_battle={
"deadzone": 0.2,
"events": [Object(InputEventKey,
"resource_local_to_scene": false,
"resource_name": "",
"device": 16,
"window_id": 0,
"alt_pressed": false,
"shift_pressed": false,
"ctrl_pressed": false,
"meta_pressed": false,
"pressed": false,
"keycode": 0,
"physical_keycode": 4194305,
"key_label": 0,
"unicode": 0,
"location": 0,
"echo": false,
"script": null
)]
}
```

- [ ] **Step 4: Second button on the result panel**

In `ui/hud/battle_result_panel.gd`:

Update the class doc comment's last line to `## a restart and a team select button.` and add the signal and constant:

```gdscript
signal restart_requested
signal team_select_requested

const RESTART_ACTION := "debug_restart"
const TEAM_SELECT_ACTION := "leave_battle"
```

Add `var _team_select: Button` below `var _restart: Button`.

In `_init`, replace everything from `_restart = Button.new()` to `column.add_child(_restart)` with:

```gdscript
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 12)
	column.add_child(buttons)
	_restart = _make_button("Restart (%s)" % AbilityBar.key_text(RESTART_ACTION, "Enter"))
	_restart.pressed.connect(func() -> void: restart_requested.emit())
	buttons.add_child(_restart)
	_team_select = _make_button(
		"Team select (%s)" % AbilityBar.key_text(TEAM_SELECT_ACTION, "Esc")
	)
	_team_select.pressed.connect(func() -> void: team_select_requested.emit())
	buttons.add_child(_team_select)
```

Add below `get_restart_button`:

```gdscript
func get_team_select_button() -> Button:
	return _team_select
```

Add above `_button_style`:

```gdscript
func _make_button(text: String) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE  # Enter / Esc work through their own actions
	button.add_theme_font_size_override("font_size", 18)
	button.add_theme_stylebox_override("normal", _button_style(BUTTON_COLOR))
	button.add_theme_stylebox_override("hover", _button_style(BUTTON_HOVER_COLOR))
	button.add_theme_stylebox_override("pressed", _button_style(BUTTON_COLOR.darkened(0.2)))
	return button
```

(The key name comes from the input map, so the button reads "Team select (Escape)".)

- [ ] **Step 5: Relay it through the HUD**

In `ui/hud/battle_hud.gd` add `signal team_select_requested` below `signal restart_requested`; in
`setup`, below the `restart_requested` connection, add:

```gdscript
	_result.team_select_requested.connect(func() -> void: team_select_requested.emit())
```

and below `get_restart_button`:

```gdscript
func get_team_select_button() -> Button:
	return _result.get_team_select_button()
```

- [ ] **Step 6: Leave the battle scene**

In `battle/battle_scene.gd`:
- In `_ready`, below `_hud.restart_requested.connect(_manager.restart)`, add
  `_hud.team_select_requested.connect(_leave)`.
- At the start of `_unhandled_input`, add:

  ```gdscript
  	if event.is_action_pressed("leave_battle"):
  		_leave()
  		return
  ```
- Add below `_on_battle_ended`:

  ```gdscript
  ## Focus slow-motion resets itself when the scene leaves the tree (FocusController).
  func _leave() -> void:
  	GameSession.go_to_team_select()
  ```
- In the class doc comment, change `## Enter = restart.` to `## Enter = restart, Esc = team select.`

In `battle/battle_scene.tscn`, in the `HelpLabel` text, change `· Enter: restart"` to
`· Enter: restart · Esc: team select"`.

- [ ] **Step 7: Run the tests to verify they pass**

Run: `./scripts/test.ps1 -gselect=test_battle_hud_flow` and `./scripts/test.ps1 -gselect=test_battle_scene`
Expected: 11/11 and 9/9 pass.

- [ ] **Step 8: Run all tests, lint, commit**

Run: `./scripts/test.ps1` then `./scripts/lint.ps1` (expected: all pass, clean)

```bash
git add project.godot ui/hud battle/battle_scene.gd battle/battle_scene.tscn tests/ui/test_battle_hud_flow.gd tests/battle/test_battle_scene.gd
git commit -m "feat: leave a battle for the team select with Esc or the result button"
```

---

### Task 12: Docs, full verification, hand-over

**Files:**
- Modify: `CLAUDE.md` (spec line), `TODO.md` (tick item 1)

- [ ] **Step 1: Point CLAUDE.md to both specs**

In `CLAUDE.md` under `## ARCHITECTURE RULES` replace

```
- Design spec: `docs/superpowers/specs/2026-12-17-battle-prototype-design.md` — read before changing game rules.
```

with

```
- Design specs: `docs/superpowers/specs/2026-12-17-battle-prototype-design.md` (Cycle 1) and
  `docs/superpowers/specs/2026-12-18-team-building-design.md` (Cycle 2) — read before changing game rules.
```

- [ ] **Step 2: Full verification**

Run: `./scripts/test.ps1` (expected: all pass, about 450 tests, 0 failing)
Run: `./scripts/lint.ps1` (expected: clean)
Run: `./scripts/balance.ps1 -Runs 1` in the background (expected: ends with the report, 0 timeouts,
win rates close to the Cycle 1 numbers in `docs/balance.md`, because the default loadouts did not change)

- [ ] **Step 3: Tick item 1 in TODO.md and commit**

Tick all boxes under `## 1. \`feature/loadout-data\`` in `TODO.md`.

```bash
git add CLAUDE.md TODO.md
git commit -m "docs: point to the Cycle 2 spec and tick loadout data"
```

- [ ] **Step 4: Stop and hand over to the user**

Do not merge. Summarize for the user (in German) and ask them to test in the Godot editor:
- F5 starts the battle scene (`battle/battle_scene.tscn`) with the default line-up as before.
- Esc during the battle and "Team select (Escape)" on the result screen start the battle anew (the team
  select screen follows in item 6).
- Enter still restarts; T still cycles the trainer level.

Merge into `development` only after the user says so.
