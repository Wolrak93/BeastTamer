# Training Dummy Implementation Plan (Cycle 2, item 5)

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A training dummy the player can fight to learn their beasts' abilities: it has a creature
type chosen per slot, never dies, never acts; a battle against a team of only dummies is a practice
battle that never ends and shows a damage meter (total damage, DPS over the last 5 s).

**Architecture:** The dummy is a species flagged `training_dummy` (`data/dummy/training_dummy.tres`,
outside the roster folder, so it is never drawn or balanced). `TeamMember.dummy_type` sets its creature
type in the battle copy. Rules live in core: `BeastState` refills a dummy's HP instead of letting it
die, `BattleRules` ignores dummies in the win check and never ends a practice battle, `DamageMeter`
sums damage. The battle layer only applies them: the controller never lets a dummy act, the battle
scene feeds the meter from `hit` signals and the HUD shows it.

**Tech Stack:** Godot 4.8 / GDScript, GUT 9.7.1, gdtoolkit.

**Spec:** `docs/superpowers/specs/2026-12-18-team-building-design.md` §3.2 and §7, §11 item 5.

---

## Conventions for every task

- Branch: `feature/training-dummy` (already created from `development`).
- Tests from the project root (PowerShell, or `powershell -NoProfile -File ...` from Bash):
  - one script: `./scripts/test.ps1 -gselect=<script name>`
  - all: `./scripts/test.ps1` (runs `--import` first; commit new `.gd.uid` files)
- Lint: `./scripts/lint.ps1` (`-Fix` auto-formats). Limits: line length 100, at most 20 public methods
  per file (test functions and `before_each` count), at most 6 returns per function, member order
  (signals, enums, consts, static vars, exports, public vars, private vars, onready vars, functions).
- TDD: run every new test and watch it fail before writing the production code.
- LF line endings, tabs, valid UTF-8. Commit messages end with
  `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`. No push, no merge.
- `Resource.duplicate()` shares arrays: assign a new array, never mutate a copied one in place.

## Design decisions (made while planning)

- A dummy's `apply_damage` returns the full amount (it has no HP limit in practice); when HP would
  reach 0 it is set back to max HP.
- A battle is a practice battle when some team has beasts and all of them are dummies.
- The controller rejects every order for a dummy (move, dodge, ability) and skips its brain, so a
  trainer on the dummy team can do nothing either. Knockback still pushes a dummy (it is an effect on
  the target, useful to see while practising).
- DPS = damage of the last 5 s ÷ 5 (a plain rolling window). The 5 s are a display setting, a constant
  in `DamageMeter`, not balancing data.
- The meter uses the battle's fight time (game time), like the result screen.
- The dummy data: default creature type `beast` (replaced per slot), 1000 HP, defense 10 (neutral), no
  model (the actor's placeholder capsule), a token basic attack (the validator requires one; it is
  never used).

## File map

| File | Change |
|---|---|
| `core/combat/beast_species_data.gd` | `training_dummy` flag |
| `core/battle/team_member.gd` | `dummy_type` |
| `core/battle/battle_setup.gd` | dummy copies get `[dummy_type]`; random draws skip dummies |
| `core/combat/data_validator.gd` | dummy needs a `dummy_type`; dummies don't count as duplicates |
| `core/combat/beast_state.gd` | a dummy never dies |
| `core/battle/battle_rules.gd` | `is_practice`; dummies ignored in `winner` |
| `core/battle/damage_meter.gd` | **new** |
| `data/dummy/training_dummy.tres` | **new** |
| `battle/ai/beast_ai_controller.gd` | dummies are passive |
| `battle/battle_manager.gd` | `is_practice()` |
| `ui/hud/damage_meter_panel.gd` | **new** |
| `ui/hud/battle_hud.gd` | `show_damage_meter`, `get_damage_meter_panel` |
| `battle/battle_scene.gd` | practice battle: meter fed by hits |
| `tests/helpers/fixtures.gd` | `dummy_species`, `dummy_member` |
| tests | see each task |

---

### Task 1: Dummy species, member type and line-ups

**Files:**
- Modify: `core/combat/beast_species_data.gd`, `core/battle/team_member.gd`, `core/battle/battle_setup.gd`,
  `core/combat/data_validator.gd`, `tests/helpers/fixtures.gd`
- Test: `tests/unit/battle/test_battle_setup.gd`, `tests/unit/battle/test_validate_battle_setup.gd`

- [ ] **Step 1: Fixtures**

Append to `tests/helpers/fixtures.gd`:

```gdscript
## A training dummy species (passive, never dies) for tests.
static func dummy_species() -> BeastSpeciesData:
	var s := species()
	s.id = &"training_dummy"
	s.display_name = "Training Dummy"
	s.training_dummy = true
	return s


## A team member that is a training dummy of [param dummy_type].
static func dummy_member(dummy_type: CreatureTypeData) -> TeamMember:
	var member := TeamMember.of(dummy_species())
	member.dummy_type = dummy_type
	return member
```

- [ ] **Step 2: Write the failing tests**

Append to `tests/unit/battle/test_battle_setup.gd`:

```gdscript
func test_dummy_copy_takes_the_chosen_creature_type() -> void:
	var fishy := Fx.creature_type(&"fishy")
	var member := Fx.dummy_member(fishy)
	var original_types := member.species.creature_types.duplicate()
	var copy: BeastSpeciesData = _player_team([member]).get_lineups()[0][0]
	assert_true(copy.training_dummy)
	assert_eq(copy.creature_types.size(), 1)
	assert_eq(copy.creature_types[0], fishy)
	assert_eq(member.species.creature_types, original_types, "the species stays untouched")


func test_random_draws_never_pick_a_dummy() -> void:
	var roster := [Fx.dummy_species(), Fx.species_with_pool(&"real", 3, 3)]
	var rng := RandomNumberGenerator.new()
	for i in 20:
		rng.seed = i
		var copy: BeastSpeciesData = (
			_player_team([TeamMember.random_pick()]).get_lineups(roster, rng)[0][0]
		)
		assert_eq(copy.id, &"real")
```

Append to `tests/unit/battle/test_validate_battle_setup.gd`:

```gdscript
func test_dummy_needs_a_creature_type() -> void:
	var team := TeamSetup.new()
	team.members.assign([Fx.dummy_member(null)])
	team.trainer = TrainerProfile.new()
	var setup := Fx.battle_setup([Fx.team_setup(1), team])
	_assert_error(DataValidator.validate_battle_setup(setup), "dummy_type")


func test_several_dummies_in_one_team_are_fine() -> void:
	var team := TeamSetup.new()
	var fishy := Fx.creature_type(&"fishy")
	team.members.assign([Fx.dummy_member(fishy), Fx.dummy_member(fishy)])
	team.trainer = TrainerProfile.new()
	var setup := Fx.battle_setup([Fx.team_setup(1), team])
	assert_eq(DataValidator.validate_battle_setup(setup), [] as Array[String])
```

(Check `Fx.creature_type`'s signature in `tests/helpers/fixtures.gd`; it takes an id first.)

- [ ] **Step 3: Run them to verify they fail**

Run: `./scripts/test.ps1 -gselect=test_battle_setup` and `-gselect=test_validate_battle_setup`
Expected: FAIL (parse errors: `training_dummy` / `dummy_type` do not exist).

- [ ] **Step 4: Implement**

`core/combat/beast_species_data.gd`, below `@export var creature_types ...`:

```gdscript
## A training dummy (Cycle 2 spec §7): never dies, never acts. Its creature type is set per
## team slot (TeamMember.dummy_type). Lives in data/dummy, so it is never in the roster.
@export var training_dummy := false
```

`core/battle/team_member.gd`, below `@export var random := false`:

```gdscript
## The creature type of a training dummy in this slot; used only when [member species] is a
## training dummy.
@export var dummy_type: CreatureTypeData
```

`core/battle/battle_setup.gd`: in `_team_lineup`, replace
`lineup.append(_battle_copy(member.species, member.get_loadout()))` with:

```gdscript
			var copy := _battle_copy(member.species, member.get_loadout())
			if copy.training_dummy and member.dummy_type != null:
				var types: Array[CreatureTypeData] = [member.dummy_type]
				copy.creature_types = types
			lineup.append(copy)
```

and in `_draw`, change the filter to skip dummies, and keep dummies out of the fallback too:

```gdscript
	var playable := roster.filter(
		func(beast: BeastSpeciesData) -> bool: return not beast.training_dummy
	)
	if playable.is_empty():
		return null
	var candidates := playable.filter(
		func(beast: BeastSpeciesData) -> bool: return not used.has(beast.id)
	)
	if candidates.is_empty():
		candidates = playable
	return candidates[rng.randi_range(0, candidates.size() - 1)]
```

(replacing the body after the doc comment; keep `if roster.is_empty(): return null` out — `playable`
covers it. Update the doc comment: "Training dummies are never drawn.")

Also update the `get_lineups` doc comment: "... A training dummy's copy gets the member's
[member TeamMember.dummy_type] as its only creature type."

`core/combat/data_validator.gd` `_validate_team`: after the `member == null or member.species == null`
check, replace `species_ids.append(member.species.id)` with:

```gdscript
		if member.species.training_dummy:
			if member.dummy_type == null:
				errors.append("%s: a training dummy needs a dummy_type" % label)
			continue
		species_ids.append(member.species.id)
```

(so dummies are not checked for duplicates or loadouts.)

- [ ] **Step 5: Run the tests to verify they pass**

Run both scripts again (all pass), then `-gselect=test_team_member`, `-gselect=test_roster`.

- [ ] **Step 6: Run all tests, lint, commit**

```bash
git add core/combat/beast_species_data.gd core/battle/team_member.gd core/battle/battle_setup.gd core/combat/data_validator.gd tests/helpers/fixtures.gd tests/unit/battle/test_battle_setup.gd tests/unit/battle/test_validate_battle_setup.gd
git commit -m "feat: training dummy species, dummy type per slot and line-ups"
```

---

### Task 2: A dummy never dies; practice battles never end

**Files:**
- Modify: `core/combat/beast_state.gd`, `core/battle/battle_rules.gd`
- Test: `tests/unit/battle/test_battle_rules.gd`

- [ ] **Step 1: Write the failing tests**

Append to `tests/unit/battle/test_battle_rules.gd`:

```gdscript
func _dummy(team: int) -> BeastState:
	return Fx.beast(Fx.dummy_species(), team)


func test_dummy_refills_instead_of_dying() -> void:
	var dummy := _dummy(1)
	assert_eq(dummy.apply_damage(30), 30)
	assert_eq(dummy.hp, dummy.max_hp - 30.0)
	assert_eq(dummy.apply_damage(9999), 9999, "a dummy takes every point of damage")
	assert_true(dummy.is_alive())
	assert_eq(dummy.hp, dummy.max_hp)


func test_battle_against_only_dummies_is_practice_and_never_ends() -> void:
	var beasts := [Fx.beast(null, 0), _dummy(1), _dummy(1)]
	assert_true(BattleRules.is_practice(beasts))
	assert_eq(BattleRules.winner(beasts), BattleRules.ONGOING)
	_kill(beasts[0])
	assert_eq(BattleRules.winner(beasts), BattleRules.ONGOING, "not even when the player is down")


func test_dummies_are_ignored_in_a_real_battle() -> void:
	var beasts := [Fx.beast(null, 0), Fx.beast(null, 1), _dummy(1)]
	assert_false(BattleRules.is_practice(beasts))
	_kill(beasts[1])
	assert_eq(BattleRules.winner(beasts), 0, "the dummy does not keep team 1 in the battle")
```

- [ ] **Step 2: Run them to verify they fail**

Run: `./scripts/test.ps1 -gselect=test_battle_rules`
Expected: FAIL (dummy dies; `is_practice` missing).

- [ ] **Step 3: Implement**

`core/combat/beast_state.gd`: replace `apply_damage` with:

```gdscript
## Lowers HP by [param amount] and returns the damage applied (capped at the remaining HP).
## A training dummy takes all of it and refills to max HP instead of dying.
func apply_damage(amount: int) -> int:
	if amount <= 0 or not is_alive():
		return 0
	if species.training_dummy:
		hp -= amount
		if hp <= 0.0:
			hp = max_hp
		return amount
	var applied := mini(amount, ceili(hp))
	hp = maxf(hp - amount, 0.0)
	return applied
```

(keep any existing doc comment wording if it says more.)

`core/battle/battle_rules.gd`: update the class doc ("... Training dummies are ignored; a battle
against a team of only dummies is a practice battle and never ends (Cycle 2 spec §7).") and replace
`winner` with:

```gdscript
## The winning team id, [constant ONGOING] or [constant DRAW]. [param beasts]: BeastStates
## of all teams. Always [constant ONGOING] in a practice battle.
static func winner(beasts: Array) -> int:
	if is_practice(beasts):
		return ONGOING
	var living_teams := {}
	for beast: BeastState in beasts:
		if beast.is_alive() and not beast.species.training_dummy:
			living_teams[beast.team] = true
	if living_teams.size() > 1:
		return ONGOING
	if living_teams.is_empty():
		return DRAW
	return living_teams.keys()[0]


## Whether some team consists only of training dummies (a practice battle).
static func is_practice(beasts: Array) -> bool:
	var real_teams := {}
	var teams := {}
	for beast: BeastState in beasts:
		teams[beast.team] = true
		if not beast.species.training_dummy:
			real_teams[beast.team] = true
	return real_teams.size() < teams.size()
```

- [ ] **Step 4: Run the tests to verify they pass**

Run: `./scripts/test.ps1 -gselect=test_battle_rules` (8/8), `-gselect=test_beast_state`.

- [ ] **Step 5: Run all tests, lint, commit**

```bash
git add core/combat/beast_state.gd core/battle/battle_rules.gd tests/unit/battle/test_battle_rules.gd
git commit -m "feat: dummies never die and practice battles never end"
```

---

### Task 3: Damage meter

**Files:**
- Create: `core/battle/damage_meter.gd`, `tests/unit/battle/test_damage_meter.gd`

- [ ] **Step 1: Write the failing tests**

Create `tests/unit/battle/test_damage_meter.gd`:

```gdscript
extends GutTest
## Tests for DamageMeter: total damage and DPS over the last seconds (Cycle 2 spec §7).


func test_starts_empty() -> void:
	var meter := DamageMeter.new()
	assert_eq(meter.get_total(), 0)
	assert_eq(meter.get_dps(10.0), 0.0)


func test_sums_all_damage() -> void:
	var meter := DamageMeter.new()
	meter.record(1.0, 30)
	meter.record(2.0, 20)
	assert_eq(meter.get_total(), 50)


func test_dps_counts_only_the_last_window() -> void:
	var meter := DamageMeter.new()
	meter.record(1.0, 100)
	meter.record(7.0, 20)
	meter.record(9.0, 30)
	# At 10 s the window is (5 s, 10 s]: 20 + 30 = 50 over 5 s.
	assert_almost_eq(meter.get_dps(10.0), 50.0 / DamageMeter.WINDOW, 0.001)
	assert_eq(meter.get_total(), 150, "the total keeps old hits")


func test_dps_drops_to_zero_after_the_window() -> void:
	var meter := DamageMeter.new()
	meter.record(1.0, 100)
	assert_eq(meter.get_dps(1.0 + DamageMeter.WINDOW + 0.1), 0.0)


func test_reset_clears_everything() -> void:
	var meter := DamageMeter.new()
	meter.record(1.0, 100)
	meter.reset()
	assert_eq(meter.get_total(), 0)
	assert_eq(meter.get_dps(2.0), 0.0)
```

- [ ] **Step 2: Run them to verify they fail**

Run: `./scripts/test.ps1 -gselect=test_damage_meter` — Expected: FAIL (`DamageMeter` unknown).

- [ ] **Step 3: Implement**

Create `core/battle/damage_meter.gd`:

```gdscript
class_name DamageMeter
extends RefCounted
## Damage dealt to training dummies (Cycle 2 spec §7): the total and the damage per second
## over the last [constant WINDOW] seconds. Times are battle seconds.

## Seconds the DPS looks back (a display setting, not balancing).
const WINDOW := 5.0

var _total := 0
var _hits: Array[Vector2] = []  # x = time, y = amount


## Records [param amount] damage dealt at battle time [param time].
func record(time: float, amount: int) -> void:
	_total += amount
	_hits.append(Vector2(time, amount))


func get_total() -> int:
	return _total


## Damage of the last WINDOW seconds before [param now], per second.
func get_dps(now: float) -> float:
	while not _hits.is_empty() and _hits[0].x <= now - WINDOW:
		_hits.pop_front()
	var recent := 0.0
	for hit in _hits:
		recent += hit.y
	return recent / WINDOW


func reset() -> void:
	_total = 0
	_hits.clear()
```

- [ ] **Step 4: Run the tests to verify they pass**

Run: `./scripts/test.ps1 -gselect=test_damage_meter` (5/5).

- [ ] **Step 5: Run all tests, lint, commit**

```bash
git add core/battle/damage_meter.gd core/battle/damage_meter.gd.uid tests/unit/battle/test_damage_meter.gd tests/unit/battle/test_damage_meter.gd.uid
git commit -m "feat: damage meter for practice battles"
```

---

### Task 4: The dummy data file

**Files:**
- Create: `data/dummy/training_dummy.tres`
- Test: `tests/unit/data/test_game_data.gd`

- [ ] **Step 1: Write the failing test**

Append to `tests/unit/data/test_game_data.gd`:

```gdscript
func test_training_dummy_is_valid_and_not_in_the_roster() -> void:
	var dummy: BeastSpeciesData = load("res://data/dummy/training_dummy.tres")
	assert_not_null(dummy)
	assert_eq(DataValidator.validate_species(dummy), [] as Array[String])
	assert_true(dummy.training_dummy)
	assert_eq(dummy.id, &"training_dummy")
	assert_eq(dummy.specials.size(), 0, "a dummy has no specials")
	for species in Roster.load_species():
		assert_false(species.training_dummy, "%s is no dummy" % species.id)
```

- [ ] **Step 2: Run it to verify it fails**

Run: `./scripts/test.ps1 -gselect=test_game_data` — Expected: FAIL (file missing).

- [ ] **Step 3: Write the data file**

Create `data/dummy/training_dummy.tres` (format of the species files; no model, so the actor builds its
placeholder capsule):

```
[gd_resource type="Resource" script_class="BeastSpeciesData" format=3]

[ext_resource type="Script" path="res://core/combat/ability_data.gd" id="1_ability"]
[ext_resource type="Script" path="res://core/types/creature_type_data.gd" id="2_type"]
[ext_resource type="Resource" path="res://data/creature_types/beast.tres" id="3_beast"]
[ext_resource type="Script" path="res://core/combat/beast_species_data.gd" id="4_species"]

[sub_resource type="Resource" id="Resource_basic"]
script = ExtResource("1_ability")
id = &"training_dummy_basic"
display_name = "Basic attack"
damage_types = Array[int]([2])
power = 1.0
cooldown = 1.0

[resource]
script = ExtResource("4_species")
id = &"training_dummy"
display_name = "Training Dummy"
creature_types = Array[ExtResource("2_type")]([ExtResource("3_beast")])
training_dummy = true
max_hp = 1000.0
attack = 1.0
defense = 10.0
move_speed = 1.0
reflex = 0.0
basic_attack = SubResource("Resource_basic")
```

- [ ] **Step 4: Run the test to verify it passes**

Run: `./scripts/test.ps1 -gselect=test_game_data` (all pass).

- [ ] **Step 5: Run all tests, lint, commit**

```bash
git add data/dummy tests/unit/data/test_game_data.gd
git commit -m "feat: add the training dummy data"
```

---

### Task 5: Dummies are passive in battle

**Files:**
- Modify: `battle/ai/beast_ai_controller.gd`, `battle/battle_manager.gd`
- Test: `tests/battle/test_beast_ai_controller.gd`, `tests/battle/test_battle_manager.gd`

- [ ] **Step 1: Write the failing tests**

Append to `tests/battle/test_beast_ai_controller.gd` (its `_spawn(team, at, reach)` builds an actor
from `Fx.species()`; add a dummy variant):

```gdscript
func _spawn_dummy(team: int, at: Vector3) -> BeastActor:
	var actor: BeastActor = ACTOR_SCENE.instantiate()
	actor.setup(Fx.dummy_species(), team)
	_arena.add_child(actor)
	actor.global_position = at
	_controller.register(actor, 42 + team)
	return actor


func test_dummy_never_moves_or_attacks() -> void:
	var beast := _spawn(0, Vector3(0, 0, 3))
	var dummy := _spawn_dummy(1, Vector3(0, 0, -3))
	await wait_seconds(2.0)
	assert_lt(dummy.global_position.distance_to(Vector3(0, 0, -3)), 0.1, "it stays put")
	assert_eq(beast.state.hp, beast.state.max_hp, "it never attacks")
	assert_lt(dummy.state.hp, dummy.state.max_hp, "the beast walked over and hit it")


func test_dummy_takes_no_orders() -> void:
	var dummy := _spawn_dummy(1, Vector3(0, 0, -3))
	_controller.order_move(dummy, Vector3(5, 0, 5))
	assert_false(_controller.has_manual_order(dummy))
	assert_false(_controller.order_dodge(dummy))
```

Append to `tests/battle/test_battle_manager.gd` (read its existing `_start` helper first; it builds
teams from `Fx.species()`):

```gdscript
func test_battle_against_dummies_is_practice_and_does_not_end() -> void:
	var config := CombatConfig.new()
	config.battle_countdown = 0.1
	_manager = BattleManager.new()
	add_child_autofree(_manager)
	watch_signals(_manager)
	_manager.setup(_arena, _controller, [[Fx.species()], [Fx.dummy_species()]], config)
	assert_true(_manager.is_practice())
	await wait_seconds(0.3)
	_manager.get_actors()[1].state.apply_damage(99999)
	await wait_physics_frames(3)
	assert_eq(_manager.get_phase(), BattleManager.Phase.FIGHTING)
	assert_signal_not_emitted(_manager, "battle_ended")
```

- [ ] **Step 2: Run them to verify they fail**

Run: `./scripts/test.ps1 -gselect=test_beast_ai_controller`, `-gselect=test_battle_manager`
Expected: FAIL (the dummy walks and attacks / takes orders; `is_practice` missing).

- [ ] **Step 3: Implement**

`battle/ai/beast_ai_controller.gd`:
- In `order_move`, change the guard to `if not actor.state.is_alive() or _is_dummy(actor): return`.
- In `order_dodge`, add `_is_dummy(actor)` to the first `return false` condition.
- In `order_ability`, add `or _is_dummy(actor)` to the first guard.
- In `_physics_process`'s actor loop, add `_is_dummy(actor)` to the `continue` condition with the other
  skips (dashing, manual order, busy).
- Add near the end of the file:

```gdscript
## Training dummies (Cycle 2 spec §7) never act: no brain, no orders. Effects such as a
## knockback still move them.
func _is_dummy(actor: BeastActor) -> bool:
	return actor.state.species.training_dummy
```

`battle/battle_manager.gd`, below `get_focus`:

```gdscript
## Whether this is a practice battle against training dummies (it never ends on its own).
func is_practice() -> bool:
	var states: Array[BeastState] = []
	for actor in _actors:
		states.append(actor.state)
	return BattleRules.is_practice(states)
```

and use the same list in `_check_winner` (it already builds `states`; no change needed there, because
`BattleRules.winner` now handles practice battles). Update the class doc: "... ends the battle when at
most one team is left (BattleRules); a practice battle against training dummies never ends."

- [ ] **Step 4: Run the tests to verify they pass**

Run both scripts again (all pass).

- [ ] **Step 5: Run all tests, lint, commit**

```bash
git add battle/ai/beast_ai_controller.gd battle/battle_manager.gd tests/battle/test_beast_ai_controller.gd tests/battle/test_battle_manager.gd
git commit -m "feat: training dummies stay passive and practice battles run on"
```

---

### Task 6: Damage meter on screen

**Files:**
- Create: `ui/hud/damage_meter_panel.gd`, `tests/ui/test_damage_meter_panel.gd`
- Modify: `ui/hud/battle_hud.gd`, `battle/battle_scene.gd`
- Test: `tests/battle/test_battle_scene.gd`

- [ ] **Step 1: Write the failing tests**

Create `tests/ui/test_damage_meter_panel.gd`:

```gdscript
extends GutTest
## Tests for DamageMeterPanel: the practice battle's damage readout.


func test_shows_total_and_dps() -> void:
	var panel := DamageMeterPanel.new()
	add_child_autofree(panel)
	panel.set_values(1234, 45.25)
	assert_string_contains(panel.get_text(), "1234")
	assert_string_contains(panel.get_text(), "45.3")
	assert_string_contains(panel.get_text(), "Esc")
```

Append to `tests/battle/test_battle_scene.gd` (read its `_spawn(setup)` helper and `after_each` first):

```gdscript
func _practice_setup() -> BattleSetup:
	var dummies := TeamSetup.new()
	dummies.members.assign([Fx.dummy_member(Fx.creature_type(&"fishy"))])
	dummies.trainer = load("res://data/trainers/normal.tres")
	return Fx.battle_setup([Fx.team_setup(1), dummies])


func test_practice_battle_shows_the_damage_meter() -> void:
	var scene := await _spawn(_practice_setup())
	var hud: BattleHud = scene.find_children("*", "BattleHud", true, false)[0]
	assert_true(hud.get_damage_meter_panel().visible)
	var controller: BeastAIController = scene.find_children("*", "BeastAIController", true, false)[0]
	var actors: Array = controller.get_actors()
	var beast: BeastActor = actors[0]
	var dummy: BeastActor = actors[1]
	var result := DamageCalculator.Result.new()
	result.amount = 40
	result.type_multiplier = 1.0
	controller.hit.emit(beast, dummy, result, beast.state.species.basic_attack)
	controller.hit.emit(dummy, beast, result, beast.state.species.basic_attack)
	await wait_process_frames(2)
	assert_string_contains(hud.get_damage_meter_panel().get_text(), "40")
	assert_false(hud.get_damage_meter_panel().get_text().contains("80"), "only damage on dummies")


func test_normal_battle_has_no_damage_meter() -> void:
	var scene := await _spawn()
	var hud: BattleHud = scene.find_children("*", "BattleHud", true, false)[0]
	assert_false(hud.get_damage_meter_panel().visible)
```

(If `Fx.team_setup(1)` and the dummy member are spawned in a different order, find the dummy by
`state.species.training_dummy` instead of by index.)

- [ ] **Step 2: Run them to verify they fail**

Run: `./scripts/test.ps1 -gselect=test_damage_meter_panel`, `-gselect=test_battle_scene`
Expected: FAIL (`DamageMeterPanel`, `get_damage_meter_panel` missing).

- [ ] **Step 3: The panel**

Create `ui/hud/damage_meter_panel.gd`:

```gdscript
class_name DamageMeterPanel
extends PanelContainer
## Practice battle readout (Cycle 2 spec §7): damage dealt to training dummies in total and
## per second over the last DamageMeter.WINDOW seconds.

const FONT_SIZE := 18

var _label: Label


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label = Label.new()
	_label.add_theme_font_size_override("font_size", FONT_SIZE)
	add_child(_label)
	set_values(0, 0.0)


func set_values(total: int, dps: float) -> void:
	_label.text = (
		"Training dummy\nDamage: %d\nDPS (last %d s): %.1f\nEsc: leave"
		% [total, int(DamageMeter.WINDOW), dps]
	)


func get_text() -> String:
	return _label.text
```

- [ ] **Step 4: The HUD**

In `ui/hud/battle_hud.gd`:
- Class doc: add "In practice battles a damage meter sits at the top centre."
- Add `var _damage_meter: DamageMeterPanel` with the other private vars.
- At the end of `setup`, add:

```gdscript
	_damage_meter = DamageMeterPanel.new()
	_damage_meter.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_damage_meter.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_damage_meter.offset_top = EDGE_MARGIN
	_damage_meter.visible = false
	add_child(_damage_meter)
```

- Add public methods (below `get_focus_gauge`):

```gdscript
## Shows the practice battle's damage meter with [param total] and [param dps].
func show_damage_meter(total: int, dps: float) -> void:
	_damage_meter.set_values(total, dps)
	_damage_meter.visible = true


func get_damage_meter_panel() -> DamageMeterPanel:
	return _damage_meter
```

- [ ] **Step 5: The battle scene**

In `battle/battle_scene.gd`:
- Add `var _meter: DamageMeter` with the other private vars (null outside practice battles).
- In `_ready`, after `_hud.setup(_manager.get_actors())`:

```gdscript
	if _manager.is_practice():
		_meter = DamageMeter.new()
		_hud.show_damage_meter(0, 0.0)
```

- In `_on_hit`, add at the end:

```gdscript
	if _meter != null and target.state.species.training_dummy:
		_meter.record(_manager.get_fight_time(), result.amount)
```

- In `_process`, add:

```gdscript
	if _meter != null:
		var now := _manager.get_fight_time()
		_hud.show_damage_meter(_meter.get_total(), _meter.get_dps(now))
```

- Update the class doc: "A battle against a team of training dummies is a practice battle: it never
  ends, and the HUD shows a damage meter."

- [ ] **Step 6: Run the tests to verify they pass**

Run: `./scripts/test.ps1 -gselect=test_damage_meter_panel` (1/1), `-gselect=test_battle_scene`,
`-gselect=test_battle_hud`, `-gselect=test_battle_hud_flow` (all pass).

- [ ] **Step 7: Run all tests, lint, commit**

```bash
git add ui/hud/damage_meter_panel.gd ui/hud/damage_meter_panel.gd.uid ui/hud/battle_hud.gd battle/battle_scene.gd tests/ui/test_damage_meter_panel.gd tests/ui/test_damage_meter_panel.gd.uid tests/battle/test_battle_scene.gd
git commit -m "feat: show a damage meter in practice battles"
```

---

### Task 7: Try it, docs, hand-over

- [ ] **Step 1: A practice setup to try**

Create `data/battles/practice.tres`: team 0 = the player (no trainer) with Glutschwinge and Dornranke
(default loadouts), team 1 = two training dummies (`dummy_type` = `rock.tres` and `aquatic.tres`),
trainer `normal.tres`. Follow the format of `data/battles/default.tres` (TeamMember sub-resources; set
`dummy_type = ExtResource(...)` on the dummy members). `test_game_data`'s battle setup test validates it.

Until the team select screen exists (item 6), the user can start it by setting
`DEFAULT_SETUP` temporarily or via `GameSession.battle_setup`; tell the user the simplest way (e.g.
open `battle/battle_scene.tscn`, set its `setup` property to `practice.tres` in the inspector, run the
scene with F6). Do not change `DEFAULT_SETUP` in the commit.

- [ ] **Step 2: Full verification**

Run: `./scripts/test.ps1` (all pass), `./scripts/lint.ps1` (clean), `./scripts/balance.ps1 -Runs 1`
(dummies never appear: 90 battles, 6 beasts).

- [ ] **Step 3: Tick item 5 in TODO.md and commit**

```bash
git add data/battles/practice.tres TODO.md
git commit -m "docs: add a practice battle setup and tick the training dummy"
```

- [ ] **Step 4: Stop and hand over**

Do not merge. Merge only after the user has tested and says so.
