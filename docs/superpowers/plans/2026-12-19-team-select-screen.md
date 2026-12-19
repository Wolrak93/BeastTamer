# Team Select Screen Implementation Plan (Cycle 2, item 6)

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A team select screen becomes the main scene. It lets the player pick their own team and
loadouts, the enemy team (species, Random or training dummies) and the enemy trainer level, then
starts the battle. Esc in battle returns to the screen with the selection kept.

**Architecture:**
- The screen state lives in a pure `core/battle/TeamSelection` (RefCounted, unit-tested). It is built
  from a `BattleSetup` and turned back into one, so the data flow from spec §3 stays unchanged.
- Ability info text comes from a pure `core/combat/AbilityInfo`.
- The UI (`ui/team_select/`) is built in code like the battle HUD, with small widgets (`RosterTile`,
  `SlotCard`, `LoadoutPanel`, `AbilityInfoBox`) and a `TeamSelectScreen` that wires them to a
  `TeamSelection`.
- Restart keeps the drawn random beasts: `BattleSetup.resolved()` draws them once per battle, and
  `GameSession` hands that resolved setup to the next battle scene.

**Tech Stack:** Godot 4.8, GDScript, GUT 9.7.1, gdtoolkit.

**User decisions (2026-12-19):**
- **Restart (Enter) keeps the drawn random beasts.** A new draw happens only via the team select
  screen (FIGHT again).
- **An enemy team is either all training dummies or has none.** FIGHT stays disabled, with a hint,
  while the enemy mixes dummies with other beasts. The validator rejects mixed teams.

---

## Conventions (read once)

**Commands.** Run from the repo root in Bash through PowerShell:

| Task | Command |
|---|---|
| All tests | `powershell -NoProfile -File scripts/test.ps1` |
| One test script | `powershell -NoProfile -File scripts/test.ps1 -gselect=test_team_selection` |
| Lint and format check | `powershell -NoProfile -File scripts/lint.ps1` |
| Auto-format | `powershell -NoProfile -File scripts/lint.ps1 -Fix` |
| Balance run | `powershell -NoProfile -File scripts/balance.ps1 -Runs 1` |

**Test runs.**
- `test.ps1` imports first. New scripts get a `.gd.uid` file; commit it with the script.
- GUT 9.7 counts engine errors (`push_error`, script errors) as test failures.

**Lint limits:**
- Lines are at most 100 characters.
- At most 20 public methods per file. Test functions and `before_each` / `after_each` count; helpers starting with `_` do not.
- At most 6 `return` statements per function.
- Member order: signals, enums, consts, static vars, exports, public vars, private vars, onready vars, then functions.

**Project rules:**
- `core/` is pure logic: no `Node`, scene tree, `Engine` or `Input`.
- `ui/` and `battle/` may use `core/`, never the other way round.
- `Resource.duplicate()` shares arrays. Assign new arrays; never mutate a shared array in place.
- TDD: write the test, watch it fail (RED), implement, watch it pass (GREEN).
  - If a new test passes at once, prove it can fail: break the code on purpose, watch the test fail, then restore.
  - Report the RED/GREEN output.

**Commits.**
- Use conventional commits.
- End every commit message with this line:
  ```
  Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
  ```
- Never merge or push.

**Real data used in tests:**
- `data/battles/default.tres` has two teams:
  - team 0, the player: Glutschwinge and Dornranke
  - team 1, trainer `normal.tres`: Gezeitenschlund and Funkenwerk
- Species ids are the file names: `glutschwinge`, `dornranke`, `gezeitenschlund`, `funkenwerk`, `felsbrecher`, `aschmotte`.
- Every species has an `ability_pool` of 6 and `specials` (the default loadout) of 4.
- Trainers live in `data/trainers/easy|normal|hard.tres` and have `display_name` "Easy", "Normal" and "Hard".
- Creature types live in `data/creature_types/*.tres` (rock, aquatic, ...). Each has a `display_name`.
- The training dummy is `data/dummy/training_dummy.tres` (`training_dummy = true`).

**Test helpers** are in `tests/helpers/fixtures.gd`. Load it with `const Fx = preload("res://tests/helpers/fixtures.gd")`.
- `Fx.species_with_pool(id, pool_size, default_size)` builds a species with abilities named `<id>_0`, `<id>_1`, … The first `default_size` of them are its specials.
- `Fx.team_setup(size, trainer)`, `Fx.battle_setup(teams)`, `Fx.dummy_species()`, `Fx.dummy_member(type)`, `Fx.creature_type(id, …)` and `Fx.ability(id, types, power, cooldown)` build the rest.

## File structure

| File | Responsibility |
|---|---|
| `core/combat/data_validator.gd` (modify) | A team that mixes dummies with other beasts is invalid |
| `core/battle/battle_setup.gd` (modify) | `resolved()`: draws random members once; `get_lineups` builds on it |
| `battle/session/game_session.gd` (modify) | Scene paths, `start_battle`, `replay`, `take_replay_setup` |
| `battle/battle_scene.gd` (modify) | Fights the resolved setup; Restart replays it via the session |
| `core/combat/ability_info.gd` (new) | Info box text: ability values, effect, type matchup |
| `core/battle/team_selection.gd` (new) | Screen state: slots, selection, loadouts, FIGHT rules, setup conversion |
| `ui/team_select/roster_tile.gd` (new) | Roster tile: species portrait, name and types, or a text entry (Random, Dummy) |
| `ui/team_select/slot_card.gd` (new) | Team slot card: empty, species, Random, or dummy with a type picker |
| `ui/team_select/loadout_panel.gd` (new) | Ability pool buttons with Q/W/E/R keys, Reset |
| `ui/team_select/ability_info_box.gd` (new) | Shows `AbilityInfo` text |
| `ui/team_select/team_select_screen.gd` / `.tscn` (new) | Builds the layout, wires widgets to a `TeamSelection`, FIGHT |
| `project.godot` (modify) | `start_battle` input action (Enter), main scene |

---

### Task 1: A team is all dummies or none

**Files:**
- Modify: `core/combat/data_validator.gd` (`_validate_team`, around line 233)
- Test: `tests/unit/battle/test_validate_battle_setup.gd`
- Modify: `docs/superpowers/specs/2026-12-18-team-building-design.md` (§4 and §7)

- [ ] **Step 1: Write the failing tests.** Append to `tests/unit/battle/test_validate_battle_setup.gd`.
  - The file has helpers `_assert_error(errors, part)` and `_dummy_team(trainer)`; reuse them.
  - It has 17 tests now. With the 2 new ones it reaches 19, below the limit of 20.

```gdscript
## User decision 2026-12-19: an enemy team is all training dummies or has none.
func test_a_team_mixing_dummies_and_beasts_is_rejected() -> void:
	var enemy := Fx.team_setup(1, TrainerProfile.new())
	enemy.members.append(Fx.dummy_member(Fx.creature_type(&"fishy")))
	var setup := Fx.battle_setup([Fx.team_setup(1), enemy])
	_assert_error(DataValidator.validate_battle_setup(setup), "mixes training dummies")


func test_a_team_mixing_dummies_and_random_members_is_rejected() -> void:
	var enemy := _dummy_team()
	enemy.members.append(TeamMember.random_pick())
	var setup := Fx.battle_setup([Fx.team_setup(1), enemy])
	_assert_error(DataValidator.validate_battle_setup(setup), "mixes training dummies")
```

- [ ] **Step 2: Run and see both fail.**
  - Run: `powershell -NoProfile -File scripts/test.ps1 -gselect=test_validate_battle_setup`
  - Expected: 2 failures ("expected an error containing 'mixes training dummies'").

- [ ] **Step 3: Implement.** In `_validate_team`, add this just before `if _has_duplicates(species_ids):`.

```gdscript
	if _mixes_dummies(team):
		errors.append("%s mixes training dummies with other beasts" % label)
```

Add this helper below `_validate_team`:

```gdscript
## Whether [param team] has training dummies and other members (beasts or random ones):
## a team is either all dummies (practice) or has none (user decision 2026-12-19).
static func _mixes_dummies(team: TeamSetup) -> bool:
	var dummies := 0
	var others := 0
	for member in team.members:
		if member == null:
			continue
		if not member.random and member.species != null and member.species.training_dummy:
			dummies += 1
		else:
			others += 1
	return dummies > 0 and others > 0
```

- [ ] **Step 4: Run the file again.** Expect all 19 to pass. Then run the full suite.
  - Other tests may build a validated setup that mixes dummies with beasts in one team. Look for `validate_battle_setup` used together with `dummy_member`.
  - If one does, change it to an all-dummy team and say so in your report.
  - `tests/unit/battle/test_battle_rules.gd` tests `BattleRules` directly, not the validator. Leave it unchanged.

- [ ] **Step 5: Update the spec.** In `docs/superpowers/specs/2026-12-18-team-building-design.md`:
  - In §4, change the bullet `- **Enemy slot options:** any species, **Random**, or **Training Dummy (type ▾)**.` to:

```markdown
- **Enemy slot options:** any species, **Random**, or **Training Dummy (type ▾)**. The enemy team is
  either all training dummies (a practice battle) or has none: FIGHT stays disabled with a hint while
  it mixes them, and the validator rejects such a team.
```

  - In §7 under **Battle rules**, replace `- Otherwise dummies are ignored in the win check.` with:

```markdown
  - A team never mixes dummies with other beasts (validator). `BattleRules` still ignores dummies in
    the win check of a non-practice battle, as a safe default.
```

- [ ] **Step 6: Lint and commit.**

```bash
git add core/combat/data_validator.gd tests/unit/battle/test_validate_battle_setup.gd docs/superpowers/specs/2026-12-18-team-building-design.md
git commit -m "feat: a team is all training dummies or none"
```

---

### Task 2: `BattleSetup.resolved()`: draw random members once

**Files:**
- Modify: `core/battle/battle_setup.gd`
- Test: `tests/unit/battle/test_battle_setup.gd`

- [ ] **Step 1: Write the failing tests.** Append to `tests/unit/battle/test_battle_setup.gd`. It has 13 tests; it gets 3 more.
  - Use the file's existing roster helper if there is one. Otherwise build a roster from `Fx.species_with_pool` with distinct ids, as below.

```gdscript
func _roster_of(count: int) -> Array:
	var roster := []
	for i in count:
		roster.append(Fx.species_with_pool(StringName("pick_%d" % i), 6, 4))
	return roster


func _seeded(seed_value: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	return rng


func test_resolved_draws_every_random_member_and_keeps_the_rest() -> void:
	var team := Fx.team_setup(1)
	team.members.append(TeamMember.random_pick())
	team.members.append(TeamMember.random_pick())
	var setup := Fx.battle_setup([team, Fx.team_setup(1, TrainerProfile.new())])
	var resolved := setup.resolved(_roster_of(4), _seeded(7))
	var members := resolved.teams[0].members
	assert_eq(members.size(), 3)
	assert_eq(members[0], team.members[0], "chosen members are kept as they are")
	for member in members:
		assert_false(member.random, "nothing is left to draw")
	assert_ne(members[1].species.id, members[2].species.id, "no species twice in a team")
	assert_eq(resolved.teams[1].trainer, setup.teams[1].trainer)
	assert_true(team.members[1].random, "the setup itself stays untouched")


func test_a_drawn_member_fights_with_the_default_loadout() -> void:
	var team := TeamSetup.new()
	team.members.append(TeamMember.random_pick())
	var setup := Fx.battle_setup([team, Fx.team_setup(1, TrainerProfile.new())])
	var drawn: TeamMember = setup.resolved(_roster_of(2), _seeded(3)).teams[0].members[0]
	assert_true(drawn.loadout.is_empty(), "empty loadout = default loadout")


func test_lineups_of_a_resolved_setup_never_change() -> void:
	var team := TeamSetup.new()
	team.members.append(TeamMember.random_pick())
	team.members.append(TeamMember.random_pick())
	var setup := Fx.battle_setup([team, Fx.team_setup(1, TrainerProfile.new())])
	var resolved := setup.resolved(_roster_of(6), _seeded(11))
	var first := Fx.ids(resolved.get_lineups(_roster_of(6), _seeded(1))[0])
	var second := Fx.ids(resolved.get_lineups(_roster_of(6), _seeded(99))[0])
	assert_eq(first, second, "a resolved setup has nothing left to draw")
```

- [ ] **Step 2: Run and see the tests fail.**
  - Run: `powershell -NoProfile -File scripts/test.ps1 -gselect=test_battle_setup`
  - Expected: errors because `resolved` does not exist ("Nonexistent function 'resolved'"). The existing tests stay green.

- [ ] **Step 3: Implement.** In `core/battle/battle_setup.gd`, replace `get_lineups` and `_team_lineup` with the code below.
  - Keep `_draw`, `_make_dummy` and `_battle_copy` unchanged.
  - The draw order stays the same (teams in order, members in order), so seeded tests that already exist keep their results.

```gdscript
## A copy of this setup in which every random member is replaced by a drawn species with
## its default loadout: a roster species not yet in that team (see [method _draw]). Other
## members and the trainers are shared, not copied. The battle scene fights the resolved
## setup and replays it on restart, so a restart keeps the drawn beasts.
func resolved(roster: Array = [], rng: RandomNumberGenerator = null) -> BattleSetup:
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()
	var copy := BattleSetup.new()
	for team in teams:
		copy.teams.append(_resolved_team(team, roster, rng))
	return copy


## One Array of BeastSpeciesData per team, as BattleManager.setup takes it. Random members
## are drawn first (see [method resolved]). Every entry is a battle copy of the member's
## species whose specials are the member's loadout. A training dummy's copy gets the
## member's [member TeamMember.dummy_type] as its only creature type and no specials (a
## dummy never acts, and its loadout is not validated).
func get_lineups(roster: Array = [], rng: RandomNumberGenerator = null) -> Array:
	var lineups := []
	for team in resolved(roster, rng).teams:
		lineups.append(_team_lineup(team))
	return lineups


static func _resolved_team(
	team: TeamSetup, roster: Array, rng: RandomNumberGenerator
) -> TeamSetup:
	var used: Array[StringName] = []
	for member in team.members:
		if not member.random:
			used.append(member.species.id)
	var copy := TeamSetup.new()
	copy.trainer = team.trainer
	for member in team.members:
		if not member.random:
			copy.members.append(member)
			continue
		var drawn := _draw(roster, used, rng)
		if drawn == null:
			push_error("BattleSetup: no roster to draw a random beast from")
			continue
		used.append(drawn.id)
		copy.members.append(TeamMember.of(drawn))
	return copy


static func _team_lineup(team: TeamSetup) -> Array:
	var lineup := []
	for member in team.members:
		var copy := _battle_copy(member.species, member.get_loadout())
		if copy.training_dummy:
			_make_dummy(copy, member.dummy_type)
		lineup.append(copy)
	return lineup
```

- [ ] **Step 4: Run the file, then the full suite.** All tests pass, including the existing seeded draw tests and the "no roster" test.

- [ ] **Step 5: Lint and commit.**

```bash
git add core/battle/battle_setup.gd tests/unit/battle/test_battle_setup.gd
git commit -m "feat: resolve random team members once per battle"
```

---

### Task 3: Restart keeps the drawn beasts (GameSession replay)

**Files:**
- Modify: `battle/session/game_session.gd`, `battle/battle_scene.gd`
- Test: `tests/battle/test_battle_scene.gd`
- Modify: spec §3.3

- [ ] **Step 1: Write the failing test.** Append to `tests/battle/test_battle_scene.gd`. The file has 12 tests; it gets 1 more.
  - Extend `after_each` to also reset `GameSession.replay_setup = null`.
  - Use the existing `_record_scene_changes()` helper.

```gdscript
func _team_species(scene: BattleScene, team: int) -> Array:
	var ids := []
	for actor: BeastActor in scene.find_children("*", "BeastActor", true, false):
		if actor.state.team == team:
			ids.append(actor.state.species.id)
	return ids


## User decision 2026-12-19: Restart fights the same battle again, random beasts included.
func test_restart_replays_the_drawn_random_beasts() -> void:
	var targets := _record_scene_changes()
	var player := TeamSetup.new()
	player.members.append(TeamMember.random_pick())
	player.members.append(TeamMember.random_pick())
	var enemy := TeamSetup.from_species(
		[load("res://data/species/felsbrecher.tres")], NORMAL_TRAINER
	)
	var first := await _spawn(Fx.battle_setup([player, enemy]))
	var drawn := _team_species(first, 0)
	var hud: BattleHud = first.get_node("BattleHud")
	hud.get_restart_button().pressed.emit()
	assert_eq(targets, [GameSession.BATTLE_SCENE], "restart opens the battle scene again")
	assert_eq(Fx.ids(GameSession.replay_setup.get_lineups()[0]), drawn)
	var second := await _spawn()
	assert_eq(_team_species(second, 0), drawn, "the same beasts fight again")
	assert_null(GameSession.replay_setup, "a replay is taken once")
```

- [ ] **Step 2: Run and see it fail.**
  - Run: `powershell -NoProfile -File scripts/test.ps1 -gselect=test_battle_scene`
  - Expected: an error that `BATTLE_SCENE` or `replay_setup` does not exist.
  - Note: today `restart` calls `reload_current_scene()`. Do not let the test reach that line: it would reload the test runner. Seeing the missing member as the failure is enough.

- [ ] **Step 3: Implement GameSession.** Replace `battle/session/game_session.gd` with the code below.
  - `TEAM_SELECT_SCENE` still points to the battle scene. Task 10 switches it, once the screen exists.

```gdscript
extends Node
## Autoload "GameSession" (Cycle 2 spec §3.3): what the player picked for the next battle.
## Lives as long as the game runs; nothing is saved to disk.

## The battle scene (BattleScene).
const BATTLE_SCENE := "res://battle/battle_scene.tscn"
## Where "Team select (Esc)" leads.
## TODO(team-select-screen): res://ui/team_select/team_select_screen.tscn once it exists
## (plan Task 10); until then the battle scene simply starts again.
const TEAM_SELECT_SCENE := "res://battle/battle_scene.tscn"

## The battle the team select screen set up; null until the player picked one.
var battle_setup: BattleSetup
## The battle to fight again on restart: the last battle with its random members already
## drawn (BattleSetup.resolved). The battle scene takes it before anything else.
var replay_setup: BattleSetup
## Test seam: when valid, called with the scene path instead of changing the scene.
var scene_changer: Callable


## Leaves the current scene for the team select screen.
func go_to_team_select() -> void:
	replay_setup = null
	_change_scene(TEAM_SELECT_SCENE)


## Starts a new battle of [param setup] (random members are drawn anew).
func start_battle(setup: BattleSetup) -> void:
	battle_setup = setup
	replay_setup = null
	_change_scene(BATTLE_SCENE)


## Fights [param resolved] again: the same beasts, random ones included.
func replay(resolved: BattleSetup) -> void:
	replay_setup = resolved
	_change_scene(BATTLE_SCENE)


## The replay setup, once: later calls return null until the next [method replay].
func take_replay_setup() -> BattleSetup:
	var setup := replay_setup
	replay_setup = null
	return setup


func _change_scene(path: String) -> void:
	if scene_changer.is_valid():
		scene_changer.call(path)
	else:
		get_tree().change_scene_to_file(path)
```

- [ ] **Step 4: Implement BattleScene.** In `battle/battle_scene.gd`:
  - Add a private var below `_meter`:

```gdscript
## The battle being fought: [member setup] with its random members drawn. Restart replays it.
var _resolved: BattleSetup
```

  - In `_ready`, replace the first two lines (`if setup == null:` / `setup = _session_setup()`) with:

```gdscript
	var replay := _take_replay()
	if replay != null:
		setup = replay
	elif setup == null:
		setup = _session_setup()
```

  - Replace `_manager.setup(_arena, _controller, setup.get_lineups(Roster.load_species()))` with:

```gdscript
	_resolved = setup.resolved(Roster.load_species())
	_manager.setup(_arena, _controller, _resolved.get_lineups())
```

  - Replace `_hud.restart_requested.connect(_manager.restart)` with `_hud.restart_requested.connect(_restart)`.
  - In `_unhandled_input`, replace `_manager.restart()` with `_restart()`.
  - Add these functions after `_session_setup`:

```gdscript
func _take_replay() -> BattleSetup:
	var session := _session()
	return session.take_replay_setup() if session != null else null


## Fights the same battle again (same beasts). Without a session (headless tools) the
## scene simply reloads.
func _restart() -> void:
	var session := _session()
	if session == null:
		_manager.restart()
		return
	session.replay(_resolved)
```

  - In the class doc, change `Enter = restart` to `Enter = restart (same beasts)`.

- [ ] **Step 5: Run `test_battle_scene` three times, then the full suite.** All pass.

- [ ] **Step 6: Update the spec.** In §3.3, after the bullet `- Returning to the team select screen restores the last selection. Nothing is saved to disk.`, add:

```markdown
- **Restart (Enter)** fights the same battle again, including the beasts drawn for Random slots
  (user decision 2026-12-19). The battle scene fights `BattleSetup.resolved()` (random members
  drawn once) and hands it to `GameSession.replay()`. A new draw happens only via the team select
  screen.
```

- [ ] **Step 7: Lint and commit.**

```bash
git add battle/session/game_session.gd battle/battle_scene.gd tests/battle/test_battle_scene.gd docs/superpowers/specs/2026-12-18-team-building-design.md
git commit -m "feat: restart replays the same beasts"
```

---

### Task 4: `AbilityInfo`: info box text

**Files:**
- Create: `core/combat/ability_info.gd`
- Test: `tests/unit/combat/test_ability_info.gd`

- [ ] **Step 1: Write the failing tests.** Create `tests/unit/combat/test_ability_info.gd`.

```gdscript
extends GutTest
## Tests for AbilityInfo: the team select info box text (Cycle 2 spec §4).

const Fx = preload("res://tests/helpers/fixtures.gd")
const D = DamageType.Type
const A = AbilityData

var _chart := TypeChart.new(TypeConfig.new())


func _ability(shape: A.Shape, effect: A.Effect = A.Effect.NONE) -> AbilityData:
	var ability := Fx.ability(&"jab", [D.FIRE, D.SLASHING], 30.0, 8.0)
	ability.display_name = "Flame Jab"
	ability.shape = shape
	ability.effect = effect
	return ability


func test_describe_lists_name_types_shape_and_numbers() -> void:
	var ability := _ability(A.Shape.CONE)
	ability.area_size = 6.0
	ability.cone_angle = 60.0
	ability.wind_up = 0.6
	assert_eq(
		AbilityInfo.describe(ability, 0.95),
		"Flame Jab\nFire + Slashing\nCone 6 m, 60°\nPower 30 · Cooldown 8 s · Wind-up 0.6 s"
	)


func test_describe_instant_non_damaging_ability() -> void:
	var ability := _ability(A.Shape.SELF, A.Effect.SHIELD)
	ability.damage_types.assign([])
	ability.power = 0.0
	ability.effect_magnitude = 0.4
	ability.effect_duration = 4.0
	assert_eq(
		AbilityInfo.describe(ability, 0.95),
		"Flame Jab\nNo damage\nSelf\nPower 0 · Cooldown 8 s · Instant\n"
		+ "Shield: -40 % damage taken for 4 s"
	)


func test_describe_shapes() -> void:
	var ability := _ability(A.Shape.SINGLE)
	ability.reach = 2.5
	assert_string_contains(AbilityInfo.describe(ability, 0.95), "\nSingle target, reach 2.5 m\n")
	ability.shape = A.Shape.PROJECTILE
	ability.reach = 12.0
	assert_string_contains(AbilityInfo.describe(ability, 0.95), "\nProjectile, reach 12 m\n")
	ability.shape = A.Shape.CIRCLE
	ability.area_size = 3.0
	ability.reach = 0.0
	assert_string_contains(AbilityInfo.describe(ability, 0.95), "\nCircle 3 m around itself\n")
	ability.reach = 8.0
	assert_string_contains(AbilityInfo.describe(ability, 0.95), "\nCircle 3 m, reach 8 m\n")
	ability.shape = A.Shape.DASH
	ability.reach = 6.0
	assert_string_contains(AbilityInfo.describe(ability, 0.95), "\nDash 6 m\n")


func test_describe_effects() -> void:
	var cases := [
		[A.Effect.IMMOBILIZE, 0.0, "Immobilize for 2 s"],
		[A.Effect.TAUNT, 0.0, "Taunt for 2 s"],
		[A.Effect.BUFF, 0.25, "Buff: +25 % damage dealt for 2 s"],
		[A.Effect.SLOW, 0.4, "Slow: -40 % move speed for 2 s"],
		[A.Effect.WEAKEN, 0.2, "Weaken: +20 % damage taken for 2 s"],
	]
	for case: Array in cases:
		var ability := _ability(A.Shape.SINGLE, case[0])
		ability.effect_magnitude = case[1]
		ability.effect_duration = 2.0
		assert_true(AbilityInfo.describe(ability, 0.95).ends_with("\n" + case[2]), case[2])


func test_describe_heal_shows_the_decay_per_use() -> void:
	var ability := _ability(A.Shape.SELF, A.Effect.HEAL)
	ability.effect_magnitude = 0.25
	assert_true(
		AbilityInfo.describe(ability, 0.95).ends_with("\nHeal 25 % of max HP (-5 % per use)")
	)


func test_describe_knockback() -> void:
	var ability := _ability(A.Shape.SINGLE, A.Effect.KNOCKBACK)
	ability.effect_magnitude = 4.0
	assert_true(AbilityInfo.describe(ability, 0.95).ends_with("\nKnockback 4 m"))


func test_matchup_labels() -> void:
	var ability := _ability(A.Shape.SINGLE)
	ability.damage_types.assign([D.FIRE])
	var weak := Fx.creature_type(&"weak", [], [], [D.FIRE])
	var tough := Fx.creature_type(&"tough", [], [D.FIRE])
	var immune := Fx.creature_type(&"immune", [], [], [], [D.FIRE])
	var fiery := Fx.creature_type(&"fiery", [D.FIRE])
	assert_eq(AbilityInfo.matchup(ability, [], [weak], _chart), "×1.5 effective")
	assert_eq(AbilityInfo.matchup(ability, [], [tough], _chart), "×0.5 resisted")
	assert_eq(AbilityInfo.matchup(ability, [], [immune], _chart), "immune")
	assert_eq(AbilityInfo.matchup(ability, [], [Fx.creature_type()], _chart), "×1 neutral")
	assert_eq(AbilityInfo.matchup(ability, [fiery], [weak], _chart), "×1.88 effective")


func test_matchup_of_a_non_damaging_ability() -> void:
	var ability := _ability(A.Shape.SELF, A.Effect.SHIELD)
	ability.power = 0.0
	ability.damage_types.assign([])
	assert_eq(AbilityInfo.matchup(ability, [], [Fx.creature_type()], _chart), "no damage")


func test_against_names_the_enemy_slot() -> void:
	var ability := _ability(A.Shape.SINGLE)
	ability.damage_types.assign([D.FIRE])
	var weak := Fx.creature_type(&"weak", [], [], [D.FIRE])
	weak.display_name = "Weak"
	var species := Fx.species([weak])
	assert_eq(
		AbilityInfo.against(ability, [], TeamMember.of(species), _chart),
		"vs Test Beast: ×1.5 effective"
	)
	assert_eq(
		AbilityInfo.against(ability, [], Fx.dummy_member(weak), _chart),
		"vs Training Dummy (Weak): ×1.5 effective"
	)
	assert_eq(
		AbilityInfo.against(ability, [], TeamMember.random_pick(), _chart), "vs Random: unknown"
	)
	assert_eq(AbilityInfo.against(ability, [], null, _chart), "vs empty slot: unknown")
```

  Notes on the expected numbers:
  - `TypeConfig.new()` defaults: vulnerable 1.5, resist 0.5, immune 0, affinity 1.25.
  - 1.5 × 1.25 = 1.875. `"%.2f"` gives "1.88".
  - Check that `Fx.dummy_member` gives the dummy's `display_name` "Training Dummy" (from `Fx.dummy_species`). It does.

- [ ] **Step 2: Run and see it fail.**
  - Run: `powershell -NoProfile -File scripts/test.ps1 -gselect=test_ability_info`
  - Expected: a parse error, because `AbilityInfo` is not declared.

- [ ] **Step 3: Implement.** Create `core/combat/ability_info.gd`.
  - The file holds non-ASCII characters (`°`, `·`, `×`). Save it as UTF-8.

```gdscript
class_name AbilityInfo
extends RefCounted
## Text for the team select info box (Cycle 2 spec §4): an ability's values and effect,
## and its type multiplier against an enemy.


## Name, damage types, shape and reach, power / cooldown / wind-up, and the effect (if
## any), one per line. [param heal_decay]: CombatConfig.heal_decay, shown for heals.
static func describe(ability: AbilityData, heal_decay: float) -> String:
	var lines: Array[String] = [ability.display_name, _damage_types(ability), _shape(ability)]
	var timing := "Wind-up %s s" % _num(ability.wind_up) if ability.wind_up > 0.0 else "Instant"
	lines.append(
		"Power %s · Cooldown %s s · %s" % [_num(ability.power), _num(ability.cooldown), timing]
	)
	if ability.effect != AbilityData.Effect.NONE:
		lines.append(_effect(ability, heal_decay))
	return "\n".join(lines)


## The type multiplier of [param ability] used by a beast of [param attacker_types] against
## [param defender_types] (CreatureTypeData arrays): "×1.5 effective", "×0.5 resisted",
## "×1 neutral", "immune", or "no damage" for abilities without damage.
static func matchup(
	ability: AbilityData, attacker_types: Array, defender_types: Array, chart: TypeChart
) -> String:
	if not ability.is_damaging():
		return "no damage"
	var multiplier := chart.get_multiplier(ability.damage_types, attacker_types, defender_types)
	if is_zero_approx(multiplier):
		return "immune"
	if is_equal_approx(multiplier, 1.0):
		return "×1 neutral"
	var label := "effective" if multiplier > 1.0 else "resisted"
	return "×%s %s" % [_num(multiplier), label]


## "vs <enemy>: <matchup>" for the enemy in [param member] (a team slot; null = empty).
## Random and empty slots are "unknown"; a dummy is named with its creature type.
static func against(
	ability: AbilityData, attacker_types: Array, member: TeamMember, chart: TypeChart
) -> String:
	if member == null:
		return "vs empty slot: unknown"
	if member.random:
		return "vs Random: unknown"
	var defender_types: Array = member.species.creature_types
	var enemy_name := member.species.display_name
	if member.species.training_dummy and member.dummy_type != null:
		defender_types = [member.dummy_type]
		enemy_name = "%s (%s)" % [enemy_name, member.dummy_type.display_name]
	return "vs %s: %s" % [enemy_name, matchup(ability, attacker_types, defender_types, chart)]


static func _damage_types(ability: AbilityData) -> String:
	if ability.damage_types.is_empty():
		return "No damage"
	var names := PackedStringArray()
	for damage_type in ability.damage_types:
		names.append(DamageType.display_name(damage_type))
	return " + ".join(names)


static func _shape(ability: AbilityData) -> String:
	match ability.shape:
		AbilityData.Shape.SINGLE:
			return "Single target, reach %s m" % _num(ability.reach)
		AbilityData.Shape.PROJECTILE:
			return "Projectile, reach %s m" % _num(ability.reach)
		AbilityData.Shape.CONE:
			return "Cone %s m, %s°" % [_num(ability.area_size), _num(ability.cone_angle)]
		AbilityData.Shape.CIRCLE:
			if ability.reach > 0.0:
				return "Circle %s m, reach %s m" % [_num(ability.area_size), _num(ability.reach)]
			return "Circle %s m around itself" % _num(ability.area_size)
		AbilityData.Shape.DASH:
			return "Dash %s m" % _num(ability.reach)
	return "Self"


static func _effect(ability: AbilityData, heal_decay: float) -> String:
	var percent := roundi(ability.effect_magnitude * 100.0)
	var seconds := _num(ability.effect_duration)
	var texts := {
		AbilityData.Effect.IMMOBILIZE: "Immobilize for %s s" % seconds,
		AbilityData.Effect.TAUNT: "Taunt for %s s" % seconds,
		AbilityData.Effect.SHIELD: "Shield: -%d %% damage taken for %s s" % [percent, seconds],
		AbilityData.Effect.BUFF: "Buff: +%d %% damage dealt for %s s" % [percent, seconds],
		AbilityData.Effect.HEAL:
		"Heal %d %% of max HP (-%d %% per use)" % [percent, roundi((1.0 - heal_decay) * 100.0)],
		AbilityData.Effect.SLOW: "Slow: -%d %% move speed for %s s" % [percent, seconds],
		AbilityData.Effect.KNOCKBACK: "Knockback %s m" % _num(ability.effect_magnitude),
		AbilityData.Effect.WEAKEN: "Weaken: +%d %% damage taken for %s s" % [percent, seconds],
	}
	return texts.get(ability.effect, "")


## [param value] with up to 2 decimals and no trailing zeros: 2.0 → "2", 0.60 → "0.6".
static func _num(value: float) -> String:
	return ("%.2f" % value).rstrip("0").rstrip(".")
```

  - `_shape` returns 7 times, which is over the limit of 6. If gdlint complains, collapse the SINGLE and PROJECTILE branches into one:

```gdscript
		AbilityData.Shape.SINGLE, AbilityData.Shape.PROJECTILE:
			var kind := "Single target" if ability.shape == AbilityData.Shape.SINGLE else "Projectile"
			return "%s, reach %s m" % [kind, _num(ability.reach)]
```

  - gdformat may reformat the dictionary. That is fine as long as the lines stay at most 100 characters.

- [ ] **Step 4: Run the tests until all 9 pass.** Then lint (`-Fix`, then check).

- [ ] **Step 5: Commit.**

```bash
git add core/combat/ability_info.gd core/combat/ability_info.gd.uid tests/unit/combat/test_ability_info.gd tests/unit/combat/test_ability_info.gd.uid
git commit -m "feat: ability info text for the team select screen"
```

---

### Task 5: `TeamSelection`: slots

**Files:**
- Create: `core/battle/team_selection.gd`
- Test: `tests/unit/battle/test_team_selection.gd`

- [ ] **Step 1: Write the failing tests.** Create `tests/unit/battle/test_team_selection.gd`.

```gdscript
extends GutTest
## Tests for TeamSelection: team select slots (Cycle 2 spec §4).

const Fx = preload("res://tests/helpers/fixtures.gd")
const OWN := TeamSelection.OWN
const ENEMY := TeamSelection.ENEMY

var _a: BeastSpeciesData
var _b: BeastSpeciesData
var _c: BeastSpeciesData
var _normal := TrainerProfile.new()
var _hard := TrainerProfile.new()


func before_each() -> void:
	_a = Fx.species_with_pool(&"alpha", 6, 4)
	_b = Fx.species_with_pool(&"beta", 6, 4)
	_c = Fx.species_with_pool(&"gamma", 6, 4)


## Own team [param own] (species or null = empty slot), enemy [param enemy], led by _normal.
func _selection(own: Array, enemy: Array) -> TeamSelection:
	var setup := Fx.battle_setup([_team(own, null), _team(enemy, _normal)])
	return TeamSelection.from_setup(setup, _hard)


func _team(beasts: Array, trainer: TrainerProfile) -> TeamSetup:
	var team := TeamSetup.new()
	for beast: BeastSpeciesData in beasts:
		team.members.append(TeamMember.of(beast) if beast != null else null)
	team.trainer = trainer
	return team


func _species_at(selection: TeamSelection, team: int, slot: int) -> BeastSpeciesData:
	var member := selection.get_member(team, slot)
	return member.species if member != null else null


func test_from_setup_copies_the_teams_and_the_trainer() -> void:
	var selection := _selection([_a, _b], [_c, null])
	assert_eq(selection.get_slot_count(OWN), 2)
	assert_eq(_species_at(selection, OWN, 1), _b)
	assert_eq(_species_at(selection, ENEMY, 0), _c)
	assert_null(selection.get_member(ENEMY, 1))
	assert_eq(selection.trainer, _normal)


func test_the_enemy_gets_the_fallback_trainer_when_it_has_none() -> void:
	var setup := Fx.battle_setup([_team([_a], null), _team([_b], null)])
	assert_eq(TeamSelection.from_setup(setup, _hard).trainer, _hard)


func test_own_beasts_start_with_their_default_loadout_spelled_out() -> void:
	var selection := _selection([_a], [_b])
	assert_eq(selection.get_member(OWN, 0).loadout, _a.specials)
	assert_true(selection.get_member(ENEMY, 0).loadout.is_empty(), "enemy: default loadout")


func test_own_random_and_dummy_members_become_empty_slots() -> void:
	var own := _team([_a], null)
	own.members.append(TeamMember.random_pick())
	own.members.append(Fx.dummy_member(Fx.creature_type()))
	var setup := Fx.battle_setup([own, _team([_b], _normal)])
	var selection := TeamSelection.from_setup(setup, _hard)
	assert_null(selection.get_member(OWN, 1))
	assert_null(selection.get_member(OWN, 2))


func test_editing_never_changes_the_source_setup() -> void:
	var setup := Fx.battle_setup([_team([_a], null), _team([_b], _normal)])
	var selection := TeamSelection.from_setup(setup, _hard)
	selection.select(OWN, 0)
	selection.put_species(_c)
	assert_eq(setup.teams[0].members[0].species, _a)


func test_put_species_fills_the_selected_slot_and_moves_to_the_next_empty_one() -> void:
	var selection := _selection([_a, null], [null, null])
	selection.select(OWN, 1)
	assert_true(selection.put_species(_b))
	assert_eq(_species_at(selection, OWN, 1), _b)
	assert_eq([selection.get_selected_team(), selection.get_selected_slot()], [ENEMY, 0])


func test_the_selection_wraps_around_to_an_earlier_empty_slot() -> void:
	var selection := _selection([null, _a], [_b, null])
	selection.select(ENEMY, 1)
	selection.put_species(_c)
	assert_eq([selection.get_selected_team(), selection.get_selected_slot()], [OWN, 0])


func test_the_selection_stays_when_every_slot_is_filled() -> void:
	var selection := _selection([_a, _b], [_a, _b])
	selection.select(OWN, 1)
	selection.put_species(_c)
	assert_eq([selection.get_selected_team(), selection.get_selected_slot()], [OWN, 1])


func test_a_species_appears_only_once_per_team() -> void:
	var selection := _selection([_a, _b], [null, null])
	selection.select(OWN, 1)
	assert_false(selection.put_species(_a), "alpha is already in the own team")
	assert_eq(_species_at(selection, OWN, 1), _b)


func test_mirror_matches_across_teams_are_allowed() -> void:
	var selection := _selection([_a, _b], [null, null])
	selection.select(ENEMY, 0)
	assert_true(selection.put_species(_a))


func test_is_used_looks_at_the_selected_team_without_the_selected_slot() -> void:
	var selection := _selection([_a, _b], [_c, null])
	selection.select(OWN, 1)
	assert_true(selection.is_used(_a))
	assert_false(selection.is_used(_b), "the selected slot itself does not count")
	assert_false(selection.is_used(_c), "the enemy's beasts do not count")
	selection.select(ENEMY, 1)
	assert_true(selection.is_used(_c))
	assert_false(selection.is_used(_a))


func test_random_and_dummies_go_only_into_enemy_slots() -> void:
	var selection := _selection([null], [null, null])
	var rock := Fx.creature_type(&"rock")
	selection.select(OWN, 0)
	assert_false(selection.put_random())
	assert_false(selection.put_dummy(Fx.dummy_species(), rock))
	assert_false(selection.put_species(Fx.dummy_species()), "a dummy is no species pick")
	selection.select(ENEMY, 0)
	assert_true(selection.put_random())
	assert_true(selection.get_member(ENEMY, 0).random)
	assert_true(selection.put_dummy(Fx.dummy_species(), rock))
	assert_eq(selection.get_member(ENEMY, 1).dummy_type, rock)


func test_set_dummy_type_changes_only_dummies() -> void:
	var selection := _selection([_a], [null, _b])
	selection.select(ENEMY, 0)
	selection.put_dummy(Fx.dummy_species(), Fx.creature_type(&"rock"))
	var aquatic := Fx.creature_type(&"aquatic")
	selection.set_dummy_type(0, aquatic)
	selection.set_dummy_type(1, aquatic)
	assert_eq(selection.get_member(ENEMY, 0).dummy_type, aquatic)
	assert_null(selection.get_member(ENEMY, 1).dummy_type)


func test_enemy_species_keep_the_default_loadout() -> void:
	var selection := _selection([_a], [null])
	selection.select(ENEMY, 0)
	selection.put_species(_b)
	assert_true(selection.get_member(ENEMY, 0).loadout.is_empty())
	selection.select(OWN, 0)
	selection.put_species(_c)
	assert_eq(selection.get_member(OWN, 0).loadout, _c.specials)
```

- [ ] **Step 2: Run and see it fail.**
  - Run: `powershell -NoProfile -File scripts/test.ps1 -gselect=test_team_selection`
  - Expected: a parse error, because `TeamSelection` is not declared.

- [ ] **Step 3: Implement.** Create `core/battle/team_selection.gd` with the slot part.
  - Task 6 adds the loadout and FIGHT methods to this same file.

```gdscript
class_name TeamSelection
extends RefCounted
## What the team select screen edits (Cycle 2 spec §4): the player's team, the enemy team
## and its trainer, the selected slot, and the own beasts' loadouts. Built from a
## BattleSetup and turned back into one (GameSession.battle_setup), so returning from a
## battle shows the last selection again. Pure logic: the screen only shows it.

## Team indices of [method get_member] and [method select].
const OWN := 0
const ENEMY := 1

## The AI trainer leading the enemy team.
var trainer: TrainerProfile

## Per team (OWN, ENEMY): one TeamMember per slot; null = empty slot.
var _slots: Array = [[], []]
var _selected_team := OWN
var _selected_slot := 0


## A selection showing [param setup]: its player team (team 0 when it has none) is the own
## team, the other one the enemy. Members are copied, so editing never changes
## [param setup]. Own members get their loadout spelled out (empty = the default loadout);
## own random or dummy members become empty slots (only enemies can be those).
## [param fallback_trainer] leads the enemy when its team has no trainer.
static func from_setup(setup: BattleSetup, fallback_trainer: TrainerProfile) -> TeamSelection:
	var selection := TeamSelection.new()
	var own := maxi(setup.get_player_team(), 0)
	var enemy := 1 if own == 0 else 0
	var own_slots := []
	for member in setup.teams[own].members:
		own_slots.append(_own_copy(member))
	var enemy_slots := []
	for member in setup.teams[enemy].members:
		enemy_slots.append(_copy(member))
	selection._slots = [own_slots, enemy_slots]
	var leader := setup.teams[enemy].trainer
	selection.trainer = leader if leader != null else fallback_trainer
	return selection


func get_slot_count(team: int) -> int:
	return _slots[team].size()


## The member in [param slot] of [param team]; null = empty slot.
func get_member(team: int, slot: int) -> TeamMember:
	return _slots[team][slot]


func select(team: int, slot: int) -> void:
	_selected_team = team
	_selected_slot = slot


func get_selected_team() -> int:
	return _selected_team


func get_selected_slot() -> int:
	return _selected_slot


func get_selected_member() -> TeamMember:
	return get_member(_selected_team, _selected_slot)


## Whether another slot of the selected slot's team already holds [param species]
## (greyed out in the roster). Random members and dummies never count.
func is_used(species: BeastSpeciesData) -> bool:
	var team: Array = _slots[_selected_team]
	for slot in team.size():
		var member: TeamMember = team[slot]
		if slot == _selected_slot or member == null or member.random:
			continue
		if not member.species.training_dummy and member.species.id == species.id:
			return true
	return false


## Puts [param species] into the selected slot and selects the next empty slot. Own beasts
## start with their default loadout, enemies keep it. False (nothing changes) for a
## species already in that team or a training dummy (see [method put_dummy]).
func put_species(species: BeastSpeciesData) -> bool:
	if species.training_dummy or is_used(species):
		return false
	var member := TeamMember.of(species)
	if _selected_team == OWN:
		member.loadout = species.specials.duplicate()
	_place(member)
	return true


## Puts a random member into the selected enemy slot; false for an own slot.
func put_random() -> bool:
	if _selected_team != ENEMY:
		return false
	_place(TeamMember.random_pick())
	return true


## Puts the training dummy [param dummy] of [param dummy_type] into the selected enemy slot;
## false for an own slot.
func put_dummy(dummy: BeastSpeciesData, dummy_type: CreatureTypeData) -> bool:
	if _selected_team != ENEMY or not dummy.training_dummy:
		return false
	var member := TeamMember.of(dummy)
	member.dummy_type = dummy_type
	_place(member)
	return true


## Sets the creature type of the dummy in enemy [param slot]; ignored for other members.
func set_dummy_type(slot: int, dummy_type: CreatureTypeData) -> void:
	var member := get_member(ENEMY, slot)
	if member != null and not member.random and member.species.training_dummy:
		member.dummy_type = dummy_type


func _place(member: TeamMember) -> void:
	_slots[_selected_team][_selected_slot] = member
	_select_next_empty()


## Selects the first empty slot after the selected one (own slots, then enemy slots,
## wrapping around); keeps the selection when every slot is filled.
func _select_next_empty() -> void:
	var order := []
	for team in [OWN, ENEMY]:
		for slot in _slots[team].size():
			order.append([team, slot])
	var start := _selected_slot + (_slots[OWN].size() if _selected_team == ENEMY else 0)
	for step in range(1, order.size()):
		var pair: Array = order[(start + step) % order.size()]
		if _slots[pair[0]][pair[1]] == null:
			select(pair[0], pair[1])
			return


static func _copy(member: TeamMember) -> TeamMember:
	if member == null:
		return null
	var copy := TeamMember.new()
	copy.species = member.species
	copy.loadout = member.loadout.duplicate()
	copy.random = member.random
	copy.dummy_type = member.dummy_type
	return copy


static func _own_copy(member: TeamMember) -> TeamMember:
	if member == null or member.random or member.species.training_dummy:
		return null
	var copy := _copy(member)
	if copy.loadout.is_empty():
		copy.loadout = member.species.specials.duplicate()
	return copy
```

  - `TeamSetup.members` is typed `Array[TeamMember]`, and `null` is a valid element.
  - If `member.loadout.duplicate()` loses the type, use `copy.loadout.assign(member.loadout)` instead.

- [ ] **Step 4: Run until all 14 pass.** Lint.

- [ ] **Step 5: Commit.**

```bash
git add core/battle/team_selection.gd core/battle/team_selection.gd.uid tests/unit/battle/test_team_selection.gd tests/unit/battle/test_team_selection.gd.uid
git commit -m "feat: team selection slots"
```

---

### Task 6: `TeamSelection`: loadouts, FIGHT rules, back to a setup

**Files:**
- Modify: `core/battle/team_selection.gd`
- Test: `tests/unit/battle/test_team_selection_loadout.gd` (new file, because the first test file is near the limit)

- [ ] **Step 1: Write the failing tests.** Create `tests/unit/battle/test_team_selection_loadout.gd`.

```gdscript
extends GutTest
## Tests for TeamSelection: loadouts, the FIGHT rules and the battle setup it produces.

const Fx = preload("res://tests/helpers/fixtures.gd")
const OWN := TeamSelection.OWN
const ENEMY := TeamSelection.ENEMY

var _a: BeastSpeciesData
var _b: BeastSpeciesData
var _normal := TrainerProfile.new()


func before_each() -> void:
	_a = Fx.species_with_pool(&"alpha", 6, 4)
	_a.display_name = "Alpha"
	_b = Fx.species_with_pool(&"beta", 6, 4)


func _ready_selection() -> TeamSelection:
	var setup := Fx.battle_setup(
		[TeamSetup.from_species([_a, _b]), TeamSetup.from_species([_a, _b], _normal)]
	)
	var selection := TeamSelection.from_setup(setup, _normal)
	selection.select(OWN, 0)
	return selection


func test_toggle_unequips_and_equips_in_click_order() -> void:
	var selection := _ready_selection()
	var pool := _a.ability_pool
	assert_true(selection.toggle_ability(pool[1]), "unequip W")
	assert_true(selection.toggle_ability(pool[5]), "equip a pool ability")
	assert_eq(selection.get_member(OWN, 0).loadout, [pool[0], pool[2], pool[3], pool[5]])


func test_toggle_refuses_a_fifth_ability() -> void:
	var selection := _ready_selection()
	assert_false(selection.toggle_ability(_a.ability_pool[4]))
	assert_eq(selection.get_member(OWN, 0).loadout.size(), BeastSpeciesData.MAX_SPECIALS)


func test_toggle_refuses_abilities_outside_the_pool() -> void:
	var selection := _ready_selection()
	selection.toggle_ability(_a.ability_pool[0])
	assert_false(selection.toggle_ability(_b.ability_pool[0]))


func test_enemy_loadouts_cannot_be_changed() -> void:
	var selection := _ready_selection()
	selection.select(ENEMY, 0)
	assert_false(selection.toggle_ability(_a.ability_pool[0]))
	selection.reset_loadout()
	assert_true(selection.get_member(ENEMY, 0).loadout.is_empty())


func test_reset_restores_the_default_loadout() -> void:
	var selection := _ready_selection()
	selection.toggle_ability(_a.ability_pool[0])
	selection.toggle_ability(_a.ability_pool[4])
	selection.reset_loadout()
	assert_eq(selection.get_member(OWN, 0).loadout, _a.specials)
	selection.toggle_ability(_a.specials[0])
	assert_eq(_a.specials.size(), 4, "the reset loadout is a copy, never the species' array")


func test_a_ready_selection_can_fight() -> void:
	var selection := _ready_selection()
	assert_eq(selection.get_fight_problem(), "")
	assert_true(selection.can_fight())


func test_fight_needs_every_slot_filled() -> void:
	var setup := Fx.battle_setup(
		[TeamSetup.from_species([_a]), TeamSetup.from_species([_b], _normal)]
	)
	setup.teams[1].members.append(null)
	var selection := TeamSelection.from_setup(setup, _normal)
	assert_eq(selection.get_fight_problem(), "Fill every slot")
	assert_false(selection.can_fight())


func test_fight_needs_four_abilities_or_the_whole_pool() -> void:
	var selection := _ready_selection()
	selection.toggle_ability(_a.ability_pool[0])
	assert_eq(selection.get_fight_problem(), "Alpha needs 4 abilities")
	var small := Fx.species_with_pool(&"small", 3, 3)
	small.display_name = "Small"
	selection.select(OWN, 0)
	selection.put_species(small)
	assert_eq(selection.get_fight_problem(), "", "a pool of 3 needs all 3")
	selection.select(OWN, 0)
	selection.toggle_ability(small.ability_pool[2])
	assert_eq(selection.get_fight_problem(), "Small needs 3 abilities")


func test_fight_needs_all_or_no_enemy_dummies() -> void:
	var selection := _ready_selection()
	var rock := Fx.creature_type(&"rock")
	selection.select(ENEMY, 0)
	selection.put_dummy(Fx.dummy_species(), rock)
	assert_eq(selection.get_fight_problem(), "Training dummies: make every enemy a dummy")
	selection.select(ENEMY, 1)
	selection.put_dummy(Fx.dummy_species(), rock)
	assert_eq(selection.get_fight_problem(), "")


func test_to_battle_setup_is_valid_and_puts_the_player_first() -> void:
	var selection := _ready_selection()
	selection.select(ENEMY, 0)
	selection.put_random()
	var setup := selection.to_battle_setup()
	assert_eq(DataValidator.validate_battle_setup(setup), [] as Array[String])
	assert_eq(setup.get_player_team(), 0)
	assert_eq(setup.teams[1].trainer, _normal)
	assert_true(setup.teams[1].members[0].random)
	assert_eq(setup.teams[0].members[0].loadout, _a.specials)


func test_to_battle_setup_round_trips_and_stays_independent() -> void:
	var selection := _ready_selection()
	selection.toggle_ability(_a.ability_pool[0])
	selection.toggle_ability(_a.ability_pool[4])
	var setup := selection.to_battle_setup()
	selection.reset_loadout()
	var again := TeamSelection.from_setup(setup, TrainerProfile.new())
	assert_eq(again.get_member(OWN, 0).loadout, setup.teams[0].members[0].loadout)
	assert_has(setup.teams[0].members[0].loadout, _a.ability_pool[4], "later edits stay out")
	assert_eq(again.trainer, _normal)
```

  - `Fx.species_with_pool` gives every species the display name "Test Beast". The tests set `display_name` where a message names it.
  - All species in the pools have a basic attack and creature types from `Fx.species()`, so `validate_battle_setup` only checks the team rules here. If the validator also runs `validate_species` on members, check that these fixtures pass it. If they don't, report it.

- [ ] **Step 2: Run and see it fail.**
  - Run: `powershell -NoProfile -File scripts/test.ps1 -gselect=test_team_selection_loadout`
  - Expected: errors because `toggle_ability`, `reset_loadout`, `get_fight_problem`, `can_fight` and `to_battle_setup` do not exist.

- [ ] **Step 3: Implement.** Add these public methods to `core/battle/team_selection.gd`. Put them after `set_dummy_type`, before the private helpers.

```gdscript
## Equips [param ability] on the selected own beast (as its last slot), or unequips it if
## it is equipped. False (nothing changes) for enemies, a full loadout
## (BeastSpeciesData.MAX_SPECIALS) or an ability outside the beast's pool.
func toggle_ability(ability: AbilityData) -> bool:
	var member := _selected_own_beast()
	if member == null:
		return false
	if member.loadout.has(ability):
		member.loadout.erase(ability)
		return true
	var full := member.loadout.size() >= BeastSpeciesData.MAX_SPECIALS
	if full or not member.species.ability_pool.has(ability):
		return false
	member.loadout.append(ability)
	return true


## Gives the selected own beast its default loadout again; does nothing for enemies.
func reset_loadout() -> void:
	var member := _selected_own_beast()
	if member != null:
		member.loadout = member.species.specials.duplicate()


## Why FIGHT is not possible yet, or "" when it is: every slot filled, every own beast with
## 4 abilities (or its whole pool when that is smaller), and the enemy all training dummies
## or none (user decision 2026-12-19).
func get_fight_problem() -> String:
	for team in [OWN, ENEMY]:
		if _slots[team].has(null):
			return "Fill every slot"
	for member: TeamMember in _slots[OWN]:
		var needed := mini(BeastSpeciesData.MAX_SPECIALS, member.species.ability_pool.size())
		if member.loadout.size() != needed:
			return "%s needs %d abilities" % [member.species.display_name, needed]
	var dummies := _slots[ENEMY].filter(_is_dummy).size()
	if dummies > 0 and dummies < _slots[ENEMY].size():
		return "Training dummies: make every enemy a dummy"
	return ""


func can_fight() -> bool:
	return get_fight_problem() == ""


## The battle this selection describes: team 0 = the player's team (no trainer), team 1 =
## the enemy led by [member trainer]. Members are copied: later edits stay out of it.
func to_battle_setup() -> BattleSetup:
	var own := TeamSetup.new()
	var enemy := TeamSetup.new()
	for member: TeamMember in _slots[OWN]:
		own.members.append(_copy(member))
	for member: TeamMember in _slots[ENEMY]:
		enemy.members.append(_copy(member))
	enemy.trainer = trainer
	var setup := BattleSetup.new()
	setup.teams.assign([own, enemy])
	return setup
```

Add these private helpers next to `_place`:

```gdscript
## The selected member if it is an own beast (not empty, not random); else null.
func _selected_own_beast() -> TeamMember:
	var member := get_selected_member()
	if _selected_team != OWN or member == null or member.random:
		return null
	return member


static func _is_dummy(member: TeamMember) -> bool:
	return member != null and not member.random and member.species.training_dummy
```

  - Count the public methods afterwards. There should be 17, including the static `from_setup`, which is below 20.
  - In `get_fight_problem`, `_slots[ENEMY].filter(_is_dummy)` passes a static function as a Callable. If GDScript rejects that, use `func(m: TeamMember) -> bool: return _is_dummy(m)`.

- [ ] **Step 4: Run both team selection test files and the full suite.** All pass. Lint.

- [ ] **Step 5: Commit.**

```bash
git add core/battle/team_selection.gd tests/unit/battle/test_team_selection_loadout.gd tests/unit/battle/test_team_selection_loadout.gd.uid
git commit -m "feat: team selection loadouts and fight rules"
```

---

### Task 7: Widgets: `RosterTile` and `SlotCard`

**Files:**
- Create: `ui/team_select/roster_tile.gd`, `ui/team_select/slot_card.gd`
- Test: `tests/ui/test_slot_card.gd`

- [ ] **Step 1: Write the failing tests.** Create `tests/ui/test_slot_card.gd`.

```gdscript
extends GutTest
## Tests for SlotCard and RosterTile: the team select slot cards and roster tiles.

const Fx = preload("res://tests/helpers/fixtures.gd")

var _types: Array[CreatureTypeData] = []


func before_each() -> void:
	_types.assign([Fx.creature_type(&"rock"), Fx.creature_type(&"aquatic")])


func _card() -> SlotCard:
	var card := SlotCard.new()
	card.setup(Color.RED, _types)
	add_child_autofree(card)
	return card


func test_an_empty_slot_says_so() -> void:
	var card := _card()
	card.show_member(null)
	assert_eq(card.get_title(), "Empty")
	assert_false(card.get_type_picker().visible)


func test_a_species_shows_its_name() -> void:
	var card := _card()
	var species := Fx.species()
	card.show_member(TeamMember.of(species))
	assert_eq(card.get_title(), "Test Beast")


func test_a_random_slot_shows_random() -> void:
	var card := _card()
	card.show_member(TeamMember.random_pick())
	assert_eq(card.get_title(), "Random")


func test_a_dummy_shows_its_type_picker_with_its_type() -> void:
	var card := _card()
	card.show_member(Fx.dummy_member(_types[1]))
	assert_eq(card.get_title(), "Training Dummy")
	assert_true(card.get_type_picker().visible)
	assert_eq(card.get_type_picker().selected, 1)


func test_picking_a_type_reports_it() -> void:
	var card := _card()
	card.show_member(Fx.dummy_member(_types[0]))
	watch_signals(card)
	card.get_type_picker().select(1)
	card.get_type_picker().item_selected.emit(1)
	assert_signal_emitted_with_parameters(card, "dummy_type_picked", [_types[1]])


func test_selected_state() -> void:
	var card := _card()
	card.set_selected(true)
	assert_true(card.is_selected())
	card.set_selected(false)
	assert_false(card.is_selected())


func test_roster_tile_shows_the_species() -> void:
	var tile := RosterTile.new()
	add_child_autofree(tile)
	var species := Fx.species([Fx.creature_type(&"rock")])
	tile.setup_species(species)
	assert_eq(tile.species, species)
	assert_eq(tile.get_title(), "Test Beast")
	assert_eq(tile.get_detail(), "Rock")
```

- [ ] **Step 2: Run and see it fail.**
  - Run: `powershell -NoProfile -File scripts/test.ps1 -gselect=test_slot_card`
  - Expected: a parse error, because `SlotCard` is not declared.

- [ ] **Step 3: Implement `ui/team_select/roster_tile.gd`.**

```gdscript
class_name RosterTile
extends Button
## A tile of the team select roster: a species (live portrait, name, creature types) or a
## text entry (Random, Training Dummy). Disabled = greyed out.

const SIZE := Vector2(150, 160)
const PORTRAIT_SIZE := 96

## The species of this tile; null for a text entry.
var species: BeastSpeciesData

var _title: Label
var _detail: Label


func setup_species(beast: BeastSpeciesData) -> void:
	species = beast
	var box := _build()
	var portrait := BeastPortrait.new()
	portrait.custom_minimum_size = Vector2.ONE * PORTRAIT_SIZE
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait.setup(beast, true)
	box.add_child(portrait)
	box.move_child(portrait, 0)
	_title.text = beast.display_name
	_detail.text = type_names(beast.creature_types)


## A tile without species: [param title] and a small [param detail] line.
func setup_text(title: String, detail: String) -> void:
	_build()
	_title.text = title
	_detail.text = detail


func get_title() -> String:
	return _title.text


func get_detail() -> String:
	return _detail.text


## "Rock / Aquatic" for [param types] (CreatureTypeData).
static func type_names(types: Array) -> String:
	var names := PackedStringArray()
	for creature_type: CreatureTypeData in types:
		names.append(creature_type.display_name)
	return " / ".join(names)


func _build() -> VBoxContainer:
	custom_minimum_size = SIZE
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title = _make_label(16)
	_detail = _make_label(12)
	box.add_child(_title)
	box.add_child(_detail)
	add_child(box)
	return box


func _make_label(font_size: int) -> Label:
	var label := Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label
```

- [ ] **Step 4: Implement `ui/team_select/slot_card.gd`.**

```gdscript
class_name SlotCard
extends Button
## One team slot on the team select screen: empty, a species (portrait and name), Random,
## or a training dummy with a creature type picker. A white outline marks the selected slot.

signal dummy_type_picked(dummy_type: CreatureTypeData)

const SIZE := Vector2(240, 96)
const PORTRAIT_SIZE := 80
const BACKGROUND := Color(0.08, 0.09, 0.11, 0.85)
const SELECTED_BORDER := Color(1, 1, 1)
const BORDER_WIDTH := 2
const SELECTED_BORDER_WIDTH := 4

var _team_color: Color
var _types: Array[CreatureTypeData] = []
var _portrait_holder: Control
var _title: Label
var _detail: Label
var _type_picker: OptionButton
var _shown_species: BeastSpeciesData
var _selected := false


## [param dummy_types]: the creature types a dummy in this slot can take.
func setup(team_color: Color, dummy_types: Array[CreatureTypeData]) -> void:
	_team_color = team_color
	_types = dummy_types
	custom_minimum_size = SIZE
	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 8)
	_portrait_holder = Control.new()
	_portrait_holder.custom_minimum_size = Vector2.ONE * PORTRAIT_SIZE
	_portrait_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(_portrait_holder)
	var info := VBoxContainer.new()
	info.alignment = BoxContainer.ALIGNMENT_CENTER
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title = _make_label(17)
	_detail = _make_label(12)
	info.add_child(_title)
	info.add_child(_detail)
	_type_picker = OptionButton.new()
	for creature_type in _types:
		_type_picker.add_item(creature_type.display_name)
	_type_picker.item_selected.connect(_on_type_picked)
	info.add_child(_type_picker)
	row.add_child(info)
	add_child(row)
	_apply_style()


func show_member(member: TeamMember) -> void:
	_type_picker.visible = false
	if member == null:
		_show(null, "Empty", "click, then pick a beast")
	elif member.random:
		_show(null, "Random", "drawn when the battle starts")
	elif member.species.training_dummy:
		_show(null, member.species.display_name, "")
		_type_picker.visible = true
		_type_picker.select(_types.find(member.dummy_type))
	else:
		_show(member.species, member.species.display_name, RosterTile.type_names(
			member.species.creature_types
		))


func set_selected(selected: bool) -> void:
	_selected = selected
	_apply_style()


func is_selected() -> bool:
	return _selected


func get_title() -> String:
	return _title.text


func get_type_picker() -> OptionButton:
	return _type_picker


## Shows [param title] / [param detail] and the portrait of [param species] (none for
## null). The portrait is rebuilt only when the species changes.
func _show(species: BeastSpeciesData, title: String, detail: String) -> void:
	_title.text = title
	_detail.text = detail
	if species == _shown_species:
		return
	_shown_species = species
	for child in _portrait_holder.get_children():
		child.queue_free()
	if species == null:
		return
	var portrait := BeastPortrait.new()
	portrait.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait.setup(species, _team_color.b > _team_color.r)
	_portrait_holder.add_child(portrait)


func _on_type_picked(index: int) -> void:
	dummy_type_picked.emit(_types[index])


func _apply_style() -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = BACKGROUND
	style.border_color = SELECTED_BORDER if _selected else _team_color
	style.set_border_width_all(SELECTED_BORDER_WIDTH if _selected else BORDER_WIDTH)
	style.set_corner_radius_all(6)
	style.set_content_margin_all(6)
	for state in ["normal", "hover", "pressed", "focus"]:
		add_theme_stylebox_override(state, style)


func _make_label(font_size: int) -> Label:
	var label := Label.new()
	label.add_theme_font_size_override("font_size", font_size)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label
```

  - `_team_color.b > _team_color.r` makes portraits on the blue (left) side look right. If you prefer, pass a `look_right` flag into `setup` instead; then update the screen in Task 9 to match.

- [ ] **Step 5: Run until all 7 pass.** Run lint (`-Fix`, then check), then the full suite.

- [ ] **Step 6: Commit.**

```bash
git add ui/team_select tests/ui/test_slot_card.gd tests/ui/test_slot_card.gd.uid
git commit -m "feat: team select slot cards and roster tiles"
```

---

### Task 8: Widgets: `LoadoutPanel` and `AbilityInfoBox`

**Files:**
- Create: `ui/team_select/loadout_panel.gd`, `ui/team_select/ability_info_box.gd`
- Test: `tests/ui/test_loadout_panel.gd`

- [ ] **Step 1: Write the failing tests.** Create `tests/ui/test_loadout_panel.gd`.

```gdscript
extends GutTest
## Tests for LoadoutPanel and AbilityInfoBox (team select screen).

const Fx = preload("res://tests/helpers/fixtures.gd")


func _panel() -> LoadoutPanel:
	var panel := LoadoutPanel.new()
	add_child_autofree(panel)
	return panel


func _own_member() -> TeamMember:
	var species := Fx.species_with_pool(&"alpha", 6, 4)
	species.display_name = "Alpha"
	var member := TeamMember.of(species)
	member.loadout.assign([species.ability_pool[2], species.ability_pool[0]])
	return member


func test_it_shows_the_pool_with_keys_in_equip_order() -> void:
	var panel := _panel()
	panel.show_member(_own_member(), true)
	var buttons := panel.get_ability_buttons()
	assert_eq(buttons.size(), 6)
	assert_true(buttons[2].text.begins_with("Q "), buttons[2].text)
	assert_true(buttons[0].text.begins_with("W "), buttons[0].text)
	assert_true(buttons[1].text.begins_with("– "), buttons[1].text)
	assert_string_contains(buttons[1].text, "Alpha 1")
	assert_eq(panel.get_title(), "Alpha: 2 / 4 abilities")
	assert_true(panel.get_reset_button().visible)


func test_clicks_and_hovers_are_reported() -> void:
	var panel := _panel()
	var member := _own_member()
	panel.show_member(member, true)
	watch_signals(panel)
	panel.get_ability_buttons()[3].pressed.emit()
	panel.get_ability_buttons()[4].mouse_entered.emit()
	panel.get_reset_button().pressed.emit()
	assert_signal_emitted_with_parameters(panel, "ability_toggled", [member.species.ability_pool[3]])
	assert_signal_emitted_with_parameters(panel, "ability_hovered", [member.species.ability_pool[4]])
	assert_signal_emitted(panel, "reset_requested")


func test_a_read_only_member_reports_hovers_but_not_clicks() -> void:
	var panel := _panel()
	panel.show_member(_own_member(), false)
	watch_signals(panel)
	panel.get_ability_buttons()[3].pressed.emit()
	panel.get_ability_buttons()[3].mouse_entered.emit()
	assert_signal_not_emitted(panel, "ability_toggled")
	assert_signal_emitted(panel, "ability_hovered")
	assert_false(panel.get_reset_button().visible)
	assert_eq(panel.get_title(), "Alpha: default loadout")


func test_nothing_to_equip_for_empty_random_or_dummy_slots() -> void:
	var panel := _panel()
	panel.show_member(null, true)
	assert_eq(panel.get_ability_buttons().size(), 0)
	assert_eq(panel.get_title(), "Pick a beast")
	panel.show_member(TeamMember.random_pick(), false)
	assert_eq(panel.get_title(), "Random beast: default loadout")
	panel.show_member(Fx.dummy_member(Fx.creature_type()), false)
	assert_eq(panel.get_title(), "Training dummy: no abilities")


func test_info_box_shows_the_ability_and_the_matchups() -> void:
	var box := AbilityInfoBox.new()
	add_child_autofree(box)
	var ability := Fx.ability(&"jab")
	var chart := TypeChart.new(TypeConfig.new())
	box.show_ability(ability, [], [TeamMember.random_pick(), null], chart, 0.95)
	assert_string_contains(box.get_text(), AbilityInfo.describe(ability, 0.95))
	assert_string_contains(box.get_text(), "vs Random: unknown")
	assert_string_contains(box.get_text(), "vs empty slot: unknown")
	box.clear()
	assert_eq(box.get_text(), AbilityInfoBox.HINT)
```

- [ ] **Step 2: Run and see it fail.**
  - Run: `powershell -NoProfile -File scripts/test.ps1 -gselect=test_loadout_panel`
  - Expected: a parse error, because `LoadoutPanel` is not declared.

- [ ] **Step 3: Implement `ui/team_select/loadout_panel.gd`.**

```gdscript
class_name LoadoutPanel
extends PanelContainer
## The loadout of the selected beast on the team select screen: its ability pool as
## buttons. Equipped abilities are lit and show their key (Q W E R, in equip order). Own
## beasts toggle abilities by click; enemy beasts show their default loadout read-only.

signal ability_toggled(ability: AbilityData)
signal ability_hovered(ability: AbilityData)
signal reset_requested

const KEYS: Array[String] = ["Q", "W", "E", "R"]
const NO_KEY := "–"
const BUTTON_SIZE := Vector2(150, 52)
const BACKGROUND := Color(0.06, 0.07, 0.09, 0.9)
const EQUIPPED_COLOR := Color(0.2, 0.45, 0.85)
const IDLE_COLOR := Color(0.16, 0.17, 0.2)

var _title: Label
var _row: HBoxContainer
var _reset: Button
var _buttons: Array[Button] = []


func _init() -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = BACKGROUND
	style.set_corner_radius_all(6)
	style.set_content_margin_all(10)
	add_theme_stylebox_override("panel", style)
	var box := VBoxContainer.new()
	var header := HBoxContainer.new()
	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 17)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(_title)
	_reset = Button.new()
	_reset.text = "Reset to default"
	_reset.pressed.connect(func() -> void: reset_requested.emit())
	header.add_child(_reset)
	box.add_child(header)
	_row = HBoxContainer.new()
	_row.add_theme_constant_override("separation", 6)
	box.add_child(_row)
	add_child(box)


## Shows [param member] (null = empty slot). [param editable]: an own beast whose
## abilities can be toggled; otherwise its loadout is shown read-only.
func show_member(member: TeamMember, editable: bool) -> void:
	for button in _buttons:
		_row.remove_child(button)
		button.queue_free()
	_buttons.clear()
	_reset.visible = false
	if member == null:
		_title.text = "Pick a beast"
	elif member.random:
		_title.text = "Random beast: default loadout"
	elif member.species.training_dummy:
		_title.text = "Training dummy: no abilities"
	else:
		_show_pool(member, editable)


func get_ability_buttons() -> Array[Button]:
	return _buttons


func get_reset_button() -> Button:
	return _reset


func get_title() -> String:
	return _title.text


func _show_pool(member: TeamMember, editable: bool) -> void:
	var species := member.species
	var equipped := member.get_loadout()
	if editable:
		_title.text = (
			"%s: %d / %d abilities"
			% [species.display_name, equipped.size(), BeastSpeciesData.MAX_SPECIALS]
		)
	else:
		_title.text = "%s: default loadout" % species.display_name
	_reset.visible = editable
	var pool := species.ability_pool if not species.ability_pool.is_empty() else species.specials
	for ability in pool:
		var slot := equipped.find(ability)
		var button := _make_button(ability, KEYS[slot] if slot >= 0 else NO_KEY, slot >= 0)
		if editable:
			button.pressed.connect(func() -> void: ability_toggled.emit(ability))
		button.mouse_entered.connect(func() -> void: ability_hovered.emit(ability))
		_row.add_child(button)
		_buttons.append(button)


func _make_button(ability: AbilityData, key: String, equipped: bool) -> Button:
	var button := Button.new()
	button.text = "%s  %s" % [key, ability.display_name]
	button.custom_minimum_size = BUTTON_SIZE
	var style := StyleBoxFlat.new()
	style.bg_color = EQUIPPED_COLOR if equipped else IDLE_COLOR
	style.set_corner_radius_all(4)
	for state in ["normal", "hover", "pressed", "focus"]:
		button.add_theme_stylebox_override(state, style)
	return button
```

  - The test expects `"Q "` at the start and the text "Alpha 1". `Fx.species_with_pool` names its abilities `alpha_0`…, and `Fx.ability` sets `display_name = String(id).capitalize()`, which gives "Alpha 0"… Check this before relying on it.

- [ ] **Step 4: Implement `ui/team_select/ability_info_box.gd`.**

```gdscript
class_name AbilityInfoBox
extends PanelContainer
## Hover info for an ability on the team select screen: its values (AbilityInfo.describe)
## and its type multiplier against each slot of the other team.

const HINT := "Hover an ability for details"
const WIDTH := 340
const BACKGROUND := Color(0.06, 0.07, 0.09, 0.9)

var _label: Label


func _init() -> void:
	custom_minimum_size.x = WIDTH
	var style := StyleBoxFlat.new()
	style.bg_color = BACKGROUND
	style.set_corner_radius_all(6)
	style.set_content_margin_all(10)
	add_theme_stylebox_override("panel", style)
	_label = Label.new()
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.add_theme_font_size_override("font_size", 14)
	add_child(_label)
	clear()


## [param attacker_types]: the user's creature types; [param opponents]: the TeamMember (or
## null) of every slot of the other team.
func show_ability(
	ability: AbilityData,
	attacker_types: Array,
	opponents: Array,
	chart: TypeChart,
	heal_decay: float,
) -> void:
	var lines: Array[String] = [AbilityInfo.describe(ability, heal_decay), ""]
	for member: TeamMember in opponents:
		lines.append(AbilityInfo.against(ability, attacker_types, member, chart))
	_label.text = "\n".join(lines)


func clear() -> void:
	_label.text = HINT


func get_text() -> String:
	return _label.text
```

- [ ] **Step 5: Run until all 5 pass.** Run lint and the full suite.

- [ ] **Step 6: Commit.**

```bash
git add ui/team_select tests/ui/test_loadout_panel.gd tests/ui/test_loadout_panel.gd.uid
git commit -m "feat: team select loadout panel and ability info box"
```

---

### Task 9: The team select screen

**Files:**
- Create: `ui/team_select/team_select_screen.gd`, `ui/team_select/team_select_screen.tscn`
- Modify: `project.godot` (input action `start_battle`)
- Test: `tests/ui/test_team_select_screen.gd`

- [ ] **Step 1: Add the input action.** In `project.godot` under `[input]`, copy the whole `debug_restart={ ... }` entry (the Enter key, `"physical_keycode": 4194309`) verbatim and rename the copy to `start_battle`. Use this Python snippet; it keeps LF line endings:

```bash
python - <<'EOF'
import re
p = "project.godot"
s = open(p, encoding="utf-8").read()
block = re.search(r"^debug_restart=\{.*?^\}\n", s, re.S | re.M).group(0)
assert "start_battle=" not in s
s = s.replace(block, block + block.replace("debug_restart=", "start_battle=", 1), 1)
open(p, "w", encoding="utf-8", newline="").write(s)
EOF
```

- [ ] **Step 2: Write the failing tests.** Create `tests/ui/test_team_select_screen.gd`.

```gdscript
extends GutTest
## Tests for the team select screen (Cycle 2 spec §4).

const SCENE := preload("res://ui/team_select/team_select_screen.tscn")
const OWN := TeamSelection.OWN
const ENEMY := TeamSelection.ENEMY


func after_each() -> void:
	GameSession.battle_setup = null
	GameSession.replay_setup = null
	GameSession.scene_changer = Callable()


func _spawn() -> TeamSelectScreen:
	var screen: TeamSelectScreen = SCENE.instantiate()
	add_child_autofree(screen)
	await wait_process_frames(1)
	return screen


func _species(id: String) -> BeastSpeciesData:
	return load("res://data/species/%s.tres" % id) as BeastSpeciesData


## A session setup with own [Glutschwinge, empty] and enemy [empty, empty].
func _half_empty_session() -> void:
	var own := TeamSetup.new()
	own.members.append(TeamMember.of(_species("glutschwinge")))
	own.members.append(null)
	var enemy := TeamSetup.new()
	enemy.members.append(null)
	enemy.members.append(null)
	enemy.trainer = load("res://data/trainers/normal.tres")
	var setup := BattleSetup.new()
	setup.teams.assign([own, enemy])
	GameSession.battle_setup = setup


func _click(button: BaseButton) -> void:
	button.pressed.emit()


func test_it_starts_with_the_default_battle() -> void:
	var screen := await _spawn()
	assert_eq(screen.get_slot_card(OWN, 0).get_title(), "Glutschwinge")
	assert_eq(screen.get_slot_card(ENEMY, 1).get_title(), "Funkenwerk")
	assert_true(screen.get_slot_card(OWN, 0).is_selected())
	assert_false(screen.get_fight_button().disabled, "the default battle is ready")


func test_it_restores_the_session_selection() -> void:
	_half_empty_session()
	var screen := await _spawn()
	assert_eq(screen.get_slot_card(OWN, 0).get_title(), "Glutschwinge")
	assert_eq(screen.get_slot_card(OWN, 1).get_title(), "Empty")
	assert_true(screen.get_fight_button().disabled)
	assert_eq(screen.get_problem_text(), "Fill every slot")


func test_a_roster_click_fills_the_selected_slot_and_moves_on() -> void:
	_half_empty_session()
	var screen := await _spawn()
	_click(screen.get_slot_card(OWN, 1))
	_click(screen.get_roster_tile(&"felsbrecher"))
	assert_eq(screen.get_slot_card(OWN, 1).get_title(), "Felsbrecher")
	assert_true(screen.get_slot_card(ENEMY, 0).is_selected())


func test_species_in_the_selected_team_are_greyed_out() -> void:
	var screen := await _spawn()
	_click(screen.get_slot_card(OWN, 1))
	assert_true(screen.get_roster_tile(&"glutschwinge").disabled, "used in the own team")
	assert_false(screen.get_roster_tile(&"dornranke").disabled, "the selected slot's own")
	_click(screen.get_slot_card(ENEMY, 0))
	assert_false(screen.get_roster_tile(&"glutschwinge").disabled, "mirror matches are fine")


func test_random_and_dummy_only_for_enemy_slots() -> void:
	var screen := await _spawn()
	_click(screen.get_slot_card(OWN, 0))
	assert_true(screen.get_random_tile().disabled)
	assert_true(screen.get_dummy_tile().disabled)
	_click(screen.get_slot_card(ENEMY, 0))
	assert_false(screen.get_random_tile().disabled)
	_click(screen.get_random_tile())
	assert_eq(screen.get_slot_card(ENEMY, 0).get_title(), "Random")


func test_one_dummy_blocks_the_fight_until_every_enemy_is_one() -> void:
	var screen := await _spawn()
	_click(screen.get_slot_card(ENEMY, 0))
	_click(screen.get_dummy_tile())
	assert_true(screen.get_fight_button().disabled)
	assert_string_contains(screen.get_problem_text(), "dummy")
	_click(screen.get_slot_card(ENEMY, 1))
	_click(screen.get_dummy_tile())
	assert_false(screen.get_fight_button().disabled)


func test_the_dummy_type_picker_sets_the_type() -> void:
	var screen := await _spawn()
	_click(screen.get_slot_card(ENEMY, 0))
	_click(screen.get_dummy_tile())
	var picker := screen.get_slot_card(ENEMY, 0).get_type_picker()
	var rock := -1
	for i in picker.item_count:
		if picker.get_item_text(i) == "Rock":
			rock = i
	picker.select(rock)
	picker.item_selected.emit(rock)
	assert_eq(screen.get_selection().get_member(ENEMY, 0).dummy_type.id, &"rock")


func test_fight_writes_the_session_and_opens_the_battle() -> void:
	var targets := []
	GameSession.scene_changer = func(path: String) -> void: targets.append(path)
	var screen := await _spawn()
	var picker := screen.get_trainer_picker()
	picker.select(2)
	picker.item_selected.emit(2)
	_click(screen.get_fight_button())
	assert_eq(targets, [GameSession.BATTLE_SCENE])
	var setup := GameSession.battle_setup
	assert_eq(DataValidator.validate_battle_setup(setup), [] as Array[String])
	assert_eq(setup.teams[1].trainer.id, &"hard")
	assert_eq(setup.teams[0].members[0].species.id, &"glutschwinge")


func test_enter_starts_the_fight() -> void:
	var targets := []
	GameSession.scene_changer = func(path: String) -> void: targets.append(path)
	await _spawn()
	var enter := InputEventAction.new()
	enter.action = "start_battle"
	enter.pressed = true
	Input.parse_input_event(enter)
	await wait_process_frames(2)
	assert_eq(targets, [GameSession.BATTLE_SCENE])


func test_enter_does_nothing_while_the_fight_is_blocked() -> void:
	var targets := []
	GameSession.scene_changer = func(path: String) -> void: targets.append(path)
	_half_empty_session()
	await _spawn()
	var enter := InputEventAction.new()
	enter.action = "start_battle"
	enter.pressed = true
	Input.parse_input_event(enter)
	await wait_process_frames(2)
	assert_eq(targets, [])


func test_loadout_clicks_change_the_own_beast() -> void:
	var screen := await _spawn()
	var buttons := screen.get_loadout_panel().get_ability_buttons()
	assert_eq(buttons.size(), 6)
	var glut := _species("glutschwinge")
	var first_equipped := glut.ability_pool.find(glut.specials[0])
	_click(buttons[first_equipped])
	assert_eq(screen.get_selection().get_member(OWN, 0).loadout.size(), 3)
	assert_string_contains(screen.get_problem_text(), "needs 4 abilities")
	_click(screen.get_loadout_panel().get_reset_button())
	assert_eq(screen.get_selection().get_member(OWN, 0).loadout, glut.specials)


func test_hovering_an_ability_shows_its_matchups() -> void:
	var screen := await _spawn()
	screen.get_loadout_panel().get_ability_buttons()[0].mouse_entered.emit()
	var text := screen.get_info_box().get_text()
	assert_string_contains(text, "vs Gezeitenschlund: ")
	assert_string_contains(text, "vs Funkenwerk: ")
```

  - The trainer picker lists `TRAINER_PATHS` in order (Easy, Normal, Hard), so index 2 is Hard.
  - The roster button signals are `pressed` (`BaseButton`). Emitting them simulates a click.

- [ ] **Step 3: Run and see it fail.**
  - Run: `powershell -NoProfile -File scripts/test.ps1 -gselect=test_team_select_screen`
  - Expected: a load error, because the scene does not exist.

- [ ] **Step 4: Create the scene** `ui/team_select/team_select_screen.tscn`:

```
[gd_scene load_steps=2 format=3]

[ext_resource type="Script" path="res://ui/team_select/team_select_screen.gd" id="1_screen"]

[node name="TeamSelectScreen" type="Control"]
layout_mode = 3
anchors_preset = 15
anchor_right = 1.0
anchor_bottom = 1.0
grow_horizontal = 2
grow_vertical = 2
script = ExtResource("1_screen")
```

- [ ] **Step 5: Implement** `ui/team_select/team_select_screen.gd`.

```gdscript
class_name TeamSelectScreen
extends Control
## The team select screen, the main scene (Cycle 2 spec §4, layout A): your team on the
## left, the roster in the middle, the enemy and its trainer on the right, the loadout of
## the selected beast and the ability info below, FIGHT at the bottom right. The state is a
## TeamSelection; FIGHT (or Enter) hands its BattleSetup to GameSession.

const DEFAULT_SETUP := "res://data/battles/default.tres"
const DUMMY_PATH := "res://data/dummy/training_dummy.tres"
const CREATURE_TYPES_DIR := "res://data/creature_types"
## A new training dummy starts with this creature type (the dummy's own default).
const DEFAULT_DUMMY_TYPE := &"beast"
const TRAINER_PATHS: Array[String] = [
	"res://data/trainers/easy.tres",
	"res://data/trainers/normal.tres",
	"res://data/trainers/hard.tres",
]
const DEFAULT_TRAINER := "res://data/trainers/normal.tres"
const TYPE_CONFIG_PATH := "res://data/type_config.tres"
const COMBAT_CONFIG_PATH := "res://data/combat_config.tres"
## Node path of the GameSession autoload (see BattleScene.SESSION_PATH).
const SESSION_PATH := "/root/GameSession"
const FIGHT_ACTION := "start_battle"
const BACKGROUND := Color(0.1, 0.11, 0.14)
const ROSTER_COLUMNS := 3
const MARGIN := 16

var _selection: TeamSelection
var _roster: Array[BeastSpeciesData] = []
var _dummy: BeastSpeciesData
var _dummy_types: Array[CreatureTypeData] = []
var _trainers: Array[TrainerProfile] = []
var _chart: TypeChart
var _heal_decay := 0.0
## Per team (TeamSelection.OWN, ENEMY): its SlotCards in slot order.
var _cards: Array = [[], []]
var _tiles := {}
var _random_tile: RosterTile
var _dummy_tile: RosterTile
var _trainer_picker: OptionButton
var _loadout: LoadoutPanel
var _info: AbilityInfoBox
var _fight: Button
var _problem: Label


func _ready() -> void:
	_roster = Roster.load_species()
	_dummy = load(DUMMY_PATH) as BeastSpeciesData
	_dummy_types = _load_creature_types()
	for path in TRAINER_PATHS:
		_trainers.append(load(path) as TrainerProfile)
	_chart = TypeChart.new(load(TYPE_CONFIG_PATH) as TypeConfig)
	_heal_decay = (load(COMBAT_CONFIG_PATH) as CombatConfig).heal_decay
	_selection = TeamSelection.from_setup(_start_setup(), load(DEFAULT_TRAINER))
	_selection.select(TeamSelection.OWN, 0)
	_build()
	_refresh()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(FIGHT_ACTION):
		_on_fight()


func get_selection() -> TeamSelection:
	return _selection


func get_slot_card(team: int, slot: int) -> SlotCard:
	return _cards[team][slot]


func get_roster_tile(species_id: StringName) -> RosterTile:
	return _tiles[species_id]


func get_random_tile() -> RosterTile:
	return _random_tile


func get_dummy_tile() -> RosterTile:
	return _dummy_tile


func get_trainer_picker() -> OptionButton:
	return _trainer_picker


func get_loadout_panel() -> LoadoutPanel:
	return _loadout


func get_info_box() -> AbilityInfoBox:
	return _info


func get_fight_button() -> Button:
	return _fight


func get_problem_text() -> String:
	return _problem.text


func _start_setup() -> BattleSetup:
	var session := get_node_or_null(SESSION_PATH)
	if session != null and session.battle_setup != null:
		return session.battle_setup
	return load(DEFAULT_SETUP) as BattleSetup


func _load_creature_types() -> Array[CreatureTypeData]:
	var types: Array[CreatureTypeData] = []
	for file in DirAccess.get_files_at(CREATURE_TYPES_DIR):
		var path := CREATURE_TYPES_DIR.path_join(file.trim_suffix(".remap"))
		if path.ends_with(".tres"):
			types.append(load(path) as CreatureTypeData)
	types.sort_custom(
		func(a: CreatureTypeData, b: CreatureTypeData) -> bool: return a.display_name < b.display_name
	)
	return types


func _build() -> void:
	var background := ColorRect.new()
	background.color = BACKGROUND
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, MARGIN)
	add_child(margin)
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 12)
	margin.add_child(page)
	var teams := HBoxContainer.new()
	teams.size_flags_vertical = Control.SIZE_EXPAND_FILL
	teams.add_theme_constant_override("separation", 24)
	teams.add_child(_build_team_column(TeamSelection.OWN, "Your team"))
	teams.add_child(_build_roster())
	teams.add_child(_build_team_column(TeamSelection.ENEMY, "Enemy"))
	page.add_child(teams)
	page.add_child(_build_bottom())


func _build_team_column(team: int, title: String) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	column.add_child(_make_label(title, 20))
	if team == TeamSelection.ENEMY:
		_trainer_picker = OptionButton.new()
		for trainer in _trainers:
			_trainer_picker.add_item("Trainer: %s" % trainer.display_name)
		_trainer_picker.select(maxi(_trainers.find(_selection.trainer), 0))
		_trainer_picker.item_selected.connect(_on_trainer_picked)
		column.add_child(_trainer_picker)
	for slot in _selection.get_slot_count(team):
		var card := SlotCard.new()
		card.setup(BeastActor.TEAM_COLORS[team], _dummy_types)
		card.pressed.connect(_on_card_pressed.bind(team, slot))
		card.dummy_type_picked.connect(_on_dummy_type_picked.bind(slot))
		column.add_child(card)
		_cards[team].append(card)
	return column


func _build_roster() -> VBoxContainer:
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_child(_make_label("Roster", 20))
	var grid := GridContainer.new()
	grid.columns = ROSTER_COLUMNS
	for species in _roster:
		var tile := RosterTile.new()
		tile.setup_species(species)
		tile.pressed.connect(_on_tile_pressed.bind(species))
		grid.add_child(tile)
		_tiles[species.id] = tile
	column.add_child(grid)
	var extras := HBoxContainer.new()
	_random_tile = RosterTile.new()
	_random_tile.setup_text("Random", "enemy only: drawn at the start")
	_random_tile.pressed.connect(_on_random_pressed)
	extras.add_child(_random_tile)
	_dummy_tile = RosterTile.new()
	_dummy_tile.setup_text(_dummy.display_name, "enemy only: practice")
	_dummy_tile.pressed.connect(_on_dummy_pressed)
	extras.add_child(_dummy_tile)
	column.add_child(extras)
	return column


func _build_bottom() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	_loadout = LoadoutPanel.new()
	_loadout.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_loadout.ability_toggled.connect(_on_ability_toggled)
	_loadout.ability_hovered.connect(_on_ability_hovered)
	_loadout.reset_requested.connect(_on_reset)
	row.add_child(_loadout)
	_info = AbilityInfoBox.new()
	row.add_child(_info)
	var fight_box := VBoxContainer.new()
	fight_box.alignment = BoxContainer.ALIGNMENT_END
	_problem = _make_label("", 14)
	fight_box.add_child(_problem)
	_fight = Button.new()
	_fight.text = "FIGHT (Enter)"
	_fight.custom_minimum_size = Vector2(200, 64)
	_fight.add_theme_font_size_override("font_size", 24)
	_fight.pressed.connect(_on_fight)
	fight_box.add_child(_fight)
	row.add_child(fight_box)
	return row


func _refresh() -> void:
	for team in [TeamSelection.OWN, TeamSelection.ENEMY]:
		for slot in _cards[team].size():
			var card: SlotCard = _cards[team][slot]
			card.show_member(_selection.get_member(team, slot))
			card.set_selected(
				team == _selection.get_selected_team() and slot == _selection.get_selected_slot()
			)
	var enemy_selected := _selection.get_selected_team() == TeamSelection.ENEMY
	for tile: RosterTile in _tiles.values():
		tile.disabled = _selection.is_used(tile.species)
	_random_tile.disabled = not enemy_selected
	_dummy_tile.disabled = not enemy_selected
	_loadout.show_member(_selection.get_selected_member(), not enemy_selected)
	_problem.text = _selection.get_fight_problem()
	_fight.disabled = not _selection.can_fight()


func _on_card_pressed(team: int, slot: int) -> void:
	_selection.select(team, slot)
	_info.clear()
	_refresh()


func _on_tile_pressed(species: BeastSpeciesData) -> void:
	if _selection.put_species(species):
		_refresh()


func _on_random_pressed() -> void:
	if _selection.put_random():
		_refresh()


func _on_dummy_pressed() -> void:
	var start_type: CreatureTypeData = _dummy_types[0]
	for creature_type in _dummy_types:
		if creature_type.id == DEFAULT_DUMMY_TYPE:
			start_type = creature_type
	if _selection.put_dummy(_dummy, start_type):
		_refresh()


func _on_dummy_type_picked(dummy_type: CreatureTypeData, slot: int) -> void:
	_selection.set_dummy_type(slot, dummy_type)
	_refresh()


func _on_trainer_picked(index: int) -> void:
	_selection.trainer = _trainers[index]


func _on_ability_toggled(ability: AbilityData) -> void:
	if _selection.toggle_ability(ability):
		_refresh()


## Shows [param ability] of the selected beast against every slot of the other team.
func _on_ability_hovered(ability: AbilityData) -> void:
	var member := _selection.get_selected_member()
	if member == null or member.random:
		return
	var other := 1 - _selection.get_selected_team()
	var opponents := []
	for slot in _selection.get_slot_count(other):
		opponents.append(_selection.get_member(other, slot))
	_info.show_ability(ability, member.species.creature_types, opponents, _chart, _heal_decay)


func _on_reset() -> void:
	_selection.reset_loadout()
	_refresh()


func _on_fight() -> void:
	if not _selection.can_fight():
		return
	var session := get_node_or_null(SESSION_PATH)
	if session == null:
		push_error("TeamSelectScreen: no GameSession to start the battle")
		return
	session.start_battle(_selection.to_battle_setup())


func _make_label(text: String, font_size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	return label
```

  - Public methods: `get_*` (10). `_ready` and `_unhandled_input` are virtual (underscore), so they don't count.
  - `card.dummy_type_picked.connect(_on_dummy_type_picked.bind(slot))`: the signal argument comes first, then the bound slot. That is why `_on_dummy_type_picked(dummy_type, slot)` takes them in this order.
  - Two lines may run past 100 characters and need wrapping: the `sort_custom` lambda and the `_info.show_ability(...)` call. Wrap them (gdformat `-Fix` does this).
  - The screen is wide. That is fine at the default window size (check `display/window/size` in `project.godot`). If the layout overflows, reduce `RosterTile.SIZE` or `SlotCard.SIZE` and say so in your report.

- [ ] **Step 6: Run until all 12 pass.** Run them 3 times for stability, then lint and the full suite.

- [ ] **Step 7: Commit.**

```bash
git add project.godot ui/team_select tests/ui/test_team_select_screen.gd tests/ui/test_team_select_screen.gd.uid
git commit -m "feat: team select screen"
```

---

### Task 10: Make it the main scene; Esc returns to it

**Files:**
- Modify: `battle/session/game_session.gd` (`TEAM_SELECT_SCENE`), `project.godot` (`run/main_scene`)
- Test: `tests/ui/test_team_select_flow.gd`

- [ ] **Step 1: Write the failing tests.** Create `tests/ui/test_team_select_flow.gd`.

```gdscript
extends GutTest
## Flow tests: team select → battle → Esc → team select with the selection kept.

const SCREEN := preload("res://ui/team_select/team_select_screen.tscn")
const BATTLE := preload("res://battle/battle_scene.tscn")

var _targets := []


func before_each() -> void:
	_targets = []
	GameSession.scene_changer = func(path: String) -> void: _targets.append(path)


func after_each() -> void:
	GameSession.battle_setup = null
	GameSession.replay_setup = null
	GameSession.scene_changer = Callable()


func test_the_team_select_screen_is_the_main_scene() -> void:
	assert_eq(GameSession.TEAM_SELECT_SCENE, "res://ui/team_select/team_select_screen.tscn")
	assert_eq(
		ProjectSettings.get_setting("application/run/main_scene"), GameSession.TEAM_SELECT_SCENE
	)


func test_esc_from_battle_returns_to_the_last_selection() -> void:
	var screen: TeamSelectScreen = SCREEN.instantiate()
	add_child_autofree(screen)
	await wait_process_frames(1)
	screen.get_slot_card(TeamSelection.OWN, 1).pressed.emit()
	screen.get_roster_tile(&"felsbrecher").pressed.emit()
	screen.get_fight_button().pressed.emit()
	assert_eq(_targets, [GameSession.BATTLE_SCENE])
	screen.queue_free()

	var battle: BattleScene = BATTLE.instantiate()
	add_child_autofree(battle)
	await wait_physics_frames(2)
	var names := battle.find_children("*", "BeastActor", true, false).map(
		func(a: BeastActor) -> StringName: return a.state.species.id
	)
	assert_has(names, &"felsbrecher", "the battle fights the selection")
	var esc := InputEventAction.new()
	esc.action = "leave_battle"
	esc.pressed = true
	Input.parse_input_event(esc)
	await wait_process_frames(2)
	assert_eq(_targets, [GameSession.BATTLE_SCENE, GameSession.TEAM_SELECT_SCENE])
	battle.queue_free()

	var again: TeamSelectScreen = SCREEN.instantiate()
	add_child_autofree(again)
	await wait_process_frames(1)
	assert_eq(again.get_slot_card(TeamSelection.OWN, 1).get_title(), "Felsbrecher")
```

  - Felsbrecher appears only in the own team, because the default enemy is Gezeitenschlund and Funkenwerk.
  - Freeing the screen and the battle by hand keeps their `_unhandled_input` from catching the next input event. If GUT reports a double free with `add_child_autofree`, use `add_child` together with `queue_free` and `await wait_process_frames(1)`.

- [ ] **Step 2: Run and see it fail.**
  - Run: `powershell -NoProfile -File scripts/test.ps1 -gselect=test_team_select_flow`
  - Expected: the first test fails on the path, and the second fails on the targets list.

- [ ] **Step 3: Implement.**
  - In `battle/session/game_session.gd`, set `const TEAM_SELECT_SCENE := "res://ui/team_select/team_select_screen.tscn"` and remove the two `TODO(team-select-screen)` comment lines above it. Keep `## Where "Team select (Esc)" leads.`.
  - In `project.godot`, set `run/main_scene="res://ui/team_select/team_select_screen.tscn"`.
  - Test with uid-based main scenes: if Godot rewrote `run/main_scene` as a `uid://…` string, the settings test compares against the path and fails. In that case make the test compare `ResourceUID.get_id_path(ResourceUID.text_to_id(value))` when the value starts with `uid://`, and report it.

- [ ] **Step 4: Run both flow tests, `test_battle_scene`, then the full suite.** All pass.
  - The `test_battle_scene` Esc tests compare against `GameSession.TEAM_SELECT_SCENE`, so they follow the new path.

- [ ] **Step 5: Lint and commit.**

```bash
git add battle/session/game_session.gd project.godot tests/ui/test_team_select_flow.gd tests/ui/test_team_select_flow.gd.uid
git commit -m "feat: the team select screen is the main scene"
```

---

### Task 11: Verify, docs, hand-over

- [ ] **Step 1: Full verification.**
  - Run `powershell -NoProfile -File scripts/test.ps1`: all pass.
  - Run `powershell -NoProfile -File scripts/lint.ps1`: clean.
  - Run `powershell -NoProfile -File scripts/balance.ps1 -Runs 1`: 90 battles, no errors.
  - The balance sim sets `scene.setup` itself and never restarts, so `resolved()` changes nothing for it.

- [ ] **Step 2: Tick item 6 in TODO.md.**
  - Add `Plan: docs/superpowers/plans/2026-12-19-team-select-screen.md` under the heading.
  - Tick every box of item 6.
  - Rewrite the two "Decide:" lines as decisions:
    - Restart keeps the drawn random beasts (`BattleSetup.resolved`, `GameSession.replay`).
    - An enemy team is all dummies or none (validator + FIGHT hint).

```bash
git add TODO.md
git commit -m "docs: tick the team select screen"
```

- [ ] **Step 3: Stop and hand over.** Do not merge. Merge only after the user has tested and says so.
