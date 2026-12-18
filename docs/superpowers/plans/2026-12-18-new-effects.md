# New Effects Implementation Plan (Cycle 2, item 2)

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Four new ability effects: HEAL (with 5 % decay per use), SLOW, KNOCKBACK (interrupts wind-ups) and
WEAKEN, with validation, battle execution and visuals.

**Architecture:** Rules live in `core/combat` (`AbilityData.Effect`, `BeastState`, `AbilityRules`,
`DataValidator`, `CombatConfig.heal_decay`). The battle layer only applies them: `BeastActor` reads the move
speed multiplier and gets a forced dash, `AbilityRunner` resolves heals and triggers knockbacks through
`BeastAIController.knock_back`, and the battle scene shows heal numbers. No ability data uses the new effects
yet (that is item 4), so tests build their own abilities.

**Tech Stack:** Godot 4.8 / GDScript, GUT 9.7.1, gdtoolkit.

**Spec:** `docs/superpowers/specs/2026-12-18-team-building-design.md` §5 and §11 item 2.

---

## Conventions for every task

- Branch: `feature/new-effects` (already created from `development`).
- Tests from the project root (PowerShell or `powershell -NoProfile -File ...` from Bash):
  - one script: `./scripts/test.ps1 -gselect=<script name>`
  - all: `./scripts/test.ps1` (runs `--import` first; commit new `.gd.uid` files)
- Lint: `./scripts/lint.ps1` (`-Fix` auto-formats). Limits: line length 100, **at most 20 public methods per
  file** (test functions count; `BeastActor` has 18 before this plan), at most 6 returns per function.
- TDD: run every new test and watch it fail before writing the production code.
- LF line endings, tabs, valid UTF-8. Commit messages end with
  `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`. No push, no merge.
- **Data files store `AbilityData.Effect` as a number.** New enum values are appended at the end so existing
  `.tres` files keep their meaning (IMMOBILIZE 1, TAUNT 2, SHIELD 3, BUFF 4).

## File map

| File | Change |
|---|---|
| `core/combat/ability_data.gd` | Effect HEAL, SLOW, KNOCKBACK, WEAKEN; `has_status_effect()` |
| `core/combat/data_validator.gd` | duration only for status effects; `_validate_effect_values`; `heal_decay` |
| `core/combat/combat_config.gd` | `heal_decay = 0.95` |
| `core/combat/beast_state.gd` | `heals_cast`, `heal()`, `get_move_speed_multiplier()`, WEAKEN in damage taken |
| `core/combat/ability_rules.gd` | `heal_amount()`, `resolve_heal()`, `knockback_point()` |
| `battle/beast_actor/beast_actor.gd` | slowed movement, `dash_to(point, forced)`, SLOW/WEAKEN fx, heal flash |
| `battle/abilities/ability_runner.gd` | heal resolution + `healed` signal, knockback on hit, no threat for heals, loop guard |
| `battle/ai/beast_ai_controller.gd` | `healed` relay, `knock_back()` |
| `battle/fx/damage_number.gd` | `spawn_heal()` (green "+N") |
| `battle/battle_scene.gd` | heal numbers + flash |
| `tests/unit/combat/test_validate_effects.gd` | **new** |
| `tests/unit/combat/test_validate_combat_config.gd` | heal_decay |
| `tests/unit/combat/test_effect_rules.gd` | **new** (state + rules of the new effects) |
| `tests/battle/test_beast_actor.gd` | slowed movement, forced dash |
| `tests/battle/test_ability_effects.gd` | **new** (heal and knockback in battle) |
| `tests/battle/test_beast_actor_hp_bar.gd`, `tests/battle/test_damage_number.gd`, `tests/battle/test_battle_scene.gd` | visuals |

---

### Task 1: The four effects and their validation

**Files:**
- Modify: `core/combat/ability_data.gd`, `core/combat/data_validator.gd`
- Create: `tests/unit/combat/test_validate_effects.gd`

- [ ] **Step 1: Write the failing tests**

Create `tests/unit/combat/test_validate_effects.gd`:

```gdscript
extends GutTest
## Tests for DataValidator rules of the Cycle 2 effects (spec §5): heal, slow, knockback, weaken.

const Fx = preload("res://tests/helpers/fixtures.gd")
const D = DamageType.Type
const Shape = AbilityData.Shape
const Effect = AbilityData.Effect


func _assert_error(errors: Array[String], fragment: String) -> void:
	var found := errors.any(func(e: String) -> bool: return e.containsn(fragment))
	assert_true(found, "expected an error containing '%s', got %s" % [fragment, errors])


func _heal(shape: Shape = Shape.SELF, magnitude: float = 0.25) -> AbilityData:
	var a := Fx.ability(&"mend", [], 0.0, 10.0)
	a.shape = shape
	a.reach = 0.0
	a.area_size = 5.0
	a.effect = Effect.HEAL
	a.effect_magnitude = magnitude
	return a


func _with_effect(effect: Effect, magnitude: float, duration: float = 0.0) -> AbilityData:
	var a := Fx.ability(&"special", [D.COLD], 10.0, 5.0)
	a.effect = effect
	a.effect_magnitude = magnitude
	a.effect_duration = duration
	return a


func test_self_heal_needs_no_duration() -> void:
	assert_eq(DataValidator.validate_ability(_heal()), [] as Array[String])


func test_area_heal_around_the_caster_is_valid() -> void:
	assert_eq(DataValidator.validate_ability(_heal(Shape.CIRCLE)), [] as Array[String])


func test_heal_magnitude_is_a_fraction_of_max_hp() -> void:
	_assert_error(DataValidator.validate_ability(_heal(Shape.SELF, 0.0)), "heal magnitude")
	_assert_error(DataValidator.validate_ability(_heal(Shape.SELF, 1.5)), "heal magnitude")


func test_heal_deals_no_damage() -> void:
	var a := _heal()
	a.power = 5.0
	a.damage_types.assign([D.RADIANT])
	_assert_error(DataValidator.validate_ability(a), "no damage")


func test_heal_is_self_or_a_circle_around_the_caster() -> void:
	var targeted := _heal(Shape.CIRCLE)
	targeted.reach = 6.0
	_assert_error(DataValidator.validate_ability(targeted), "around the caster")
	var single := _heal(Shape.SINGLE)
	single.reach = 2.0
	_assert_error(DataValidator.validate_ability(single), "around the caster")


func test_knockback_needs_no_duration() -> void:
	assert_eq(DataValidator.validate_ability(_with_effect(Effect.KNOCKBACK, 3.0)), [] as Array[String])


func test_knockback_distance_must_be_positive() -> void:
	_assert_error(DataValidator.validate_ability(_with_effect(Effect.KNOCKBACK, 0.0)), "knockback")


func test_slow_and_weaken_are_statuses_with_a_duration() -> void:
	_assert_error(DataValidator.validate_ability(_with_effect(Effect.SLOW, 0.4)), "effect_duration")
	_assert_error(DataValidator.validate_ability(_with_effect(Effect.WEAKEN, 0.3)), "effect_duration")
	assert_eq(DataValidator.validate_ability(_with_effect(Effect.SLOW, 0.4, 4.0)), [] as Array[String])
	assert_eq(DataValidator.validate_ability(_with_effect(Effect.WEAKEN, 0.3, 5.0)), [] as Array[String])


func test_slow_magnitude_is_below_one() -> void:
	_assert_error(DataValidator.validate_ability(_with_effect(Effect.SLOW, 1.0, 4.0)), "slow")
	_assert_error(DataValidator.validate_ability(_with_effect(Effect.SLOW, 0.0, 4.0)), "slow")


func test_weaken_magnitude_must_be_positive() -> void:
	_assert_error(DataValidator.validate_ability(_with_effect(Effect.WEAKEN, 0.0, 5.0)), "weaken")
```

(Run `./scripts/lint.ps1 -Fix` if gdformat wants to wrap the long assert lines.)

- [ ] **Step 2: Run them to verify they fail**

Run: `./scripts/test.ps1 -gselect=test_validate_effects`
Expected: FAIL, `Effect.HEAL` etc. do not exist (parse error).

- [ ] **Step 3: Add the effects**

In `core/combat/ability_data.gd` replace the `Effect` enum with:

```gdscript
## Secondary effect applied to whatever the ability hits (or the user for SELF).
## New values are appended at the end: data files store the effect as a number.
enum Effect {
	NONE,
	IMMOBILIZE,  ## target cannot move for the duration
	TAUNT,  ## target must attack the user for the duration
	SHIELD,  ## damage taken reduced by magnitude (0.4 = -40 %)
	BUFF,  ## damage dealt increased by magnitude (0.25 = +25 %)
	HEAL,  ## restores magnitude x max HP at once; weaker with every use (CombatConfig.heal_decay)
	SLOW,  ## move speed reduced by magnitude (0.4 = -40 %) for the duration; dashes unaffected
	KNOCKBACK,  ## pushes the target magnitude meters away from the user, interrupting its wind-up
	WEAKEN,  ## damage taken increased by magnitude (0.25 = +25 %) for the duration
}
```

and add below `is_damaging()`:

```gdscript
## HEAL and KNOCKBACK act at once; every other effect is a status with a duration.
func has_status_effect() -> bool:
	return effect not in [Effect.NONE, Effect.HEAL, Effect.KNOCKBACK]
```

- [ ] **Step 4: Validate them**

In `core/combat/data_validator.gd`, at the end of `validate_ability` replace

```gdscript
	if ability.effect != Effect.NONE and ability.effect_duration <= 0.0:
		errors.append("%s: effect_duration must be > 0 when an effect is set" % label)
	return errors
```

with

```gdscript
	if ability.has_status_effect() and ability.effect_duration <= 0.0:
		errors.append("%s: effect_duration must be > 0 for a status effect" % label)
	errors.append_array(_validate_effect_values(ability, label))
	return errors
```

and add above `static func _has_duplicates`:

```gdscript
## Value ranges of the Cycle 2 effects (spec §5). A heal deals no damage and is SELF or a
## CIRCLE around the caster (it heals the caster and the allies in the area).
static func _validate_effect_values(ability: AbilityData, label: String) -> Array[String]:
	var errors: Array[String] = []
	var magnitude := ability.effect_magnitude
	match ability.effect:
		Effect.HEAL:
			if magnitude <= 0.0 or magnitude > 1.0:
				errors.append("%s: heal magnitude must be in (0, 1] (share of max HP)" % label)
			if ability.is_damaging() or not ability.damage_types.is_empty():
				errors.append("%s: a heal deals no damage (power 0, no damage types)" % label)
			var around_caster := ability.shape == Shape.CIRCLE and ability.reach == 0.0
			if ability.shape != Shape.SELF and not around_caster:
				errors.append("%s: a heal is SELF or a CIRCLE around the caster (reach 0)" % label)
		Effect.SLOW:
			if magnitude <= 0.0 or magnitude >= 1.0:
				errors.append("%s: slow magnitude must be in (0, 1)" % label)
		Effect.KNOCKBACK:
			if magnitude <= 0.0:
				errors.append("%s: knockback distance (magnitude) must be > 0" % label)
		Effect.WEAKEN:
			if magnitude <= 0.0:
				errors.append("%s: weaken magnitude must be > 0" % label)
	return errors
```

- [ ] **Step 5: Run the tests to verify they pass**

Run: `./scripts/test.ps1 -gselect=test_validate_effects` (expected 10/10) and
`./scripts/test.ps1 -gselect=test_validate_ability` (expected all pass: its `test_effect_needs_duration`
uses a status effect and the fragment "effect_duration"; if it uses a non-status effect, switch it to SHIELD).

- [ ] **Step 6: Run all tests, lint, commit**

```bash
git add core/combat/ability_data.gd core/combat/data_validator.gd tests/unit/combat/test_validate_effects.gd tests/unit/combat/test_validate_effects.gd.uid
git commit -m "feat: add heal, slow, knockback and weaken effects with validation"
```

---

### Task 2: `heal_decay` in the combat config

**Files:**
- Modify: `core/combat/combat_config.gd`, `core/combat/data_validator.gd` (`validate_combat_config`)
- Test: `tests/unit/combat/test_validate_combat_config.gd`

- [ ] **Step 1: Write the failing tests**

Append to `tests/unit/combat/test_validate_combat_config.gd`:

```gdscript
func test_heal_decay_defaults_to_five_percent_per_use() -> void:
	assert_almost_eq(CombatConfig.new().heal_decay, 0.95, 0.0001)


func test_heal_decay_must_be_in_zero_to_one() -> void:
	for value: float in [0.0, -0.5, 1.01]:
		var config := CombatConfig.new()
		config.heal_decay = value
		assert_eq(DataValidator.validate_combat_config(config).size(), 1, str(value))


func test_heal_decay_of_one_means_no_decay_and_is_allowed() -> void:
	var config := CombatConfig.new()
	config.heal_decay = 1.0
	assert_eq(DataValidator.validate_combat_config(config), [] as Array[String])
```

- [ ] **Step 2: Run them to verify they fail**

Run: `./scripts/test.ps1 -gselect=test_validate_combat_config`
Expected: FAIL, `heal_decay` does not exist.

- [ ] **Step 3: Add and validate the value**

In `core/combat/combat_config.gd`, below `battle_countdown`, add:

```gdscript

## Each heal a beast casts is this share of its previous heal (0.95 = 5 % weaker per use).
## Bounds a beast's total healing, so battles always end (Cycle 2 spec §5).
@export_range(0.01, 1.0) var heal_decay: float = 0.95
```

In `validate_combat_config` add before `return errors`:

```gdscript
	if config.heal_decay <= 0.0 or config.heal_decay > 1.0:
		errors.append("CombatConfig: heal_decay must be in (0, 1]")
```

- [ ] **Step 4: Run the tests to verify they pass**

Run: `./scripts/test.ps1 -gselect=test_validate_combat_config` (expected 9/9).

- [ ] **Step 5: Run all tests, lint, commit**

```bash
git add core/combat/combat_config.gd core/combat/data_validator.gd tests/unit/combat/test_validate_combat_config.gd
git commit -m "feat: add heal decay to the combat config"
```

---

### Task 3: Slow, weaken and healing in `BeastState`

**Files:**
- Modify: `core/combat/beast_state.gd`
- Create: `tests/unit/combat/test_effect_rules.gd`

- [ ] **Step 1: Write the failing tests**

Create `tests/unit/combat/test_effect_rules.gd`:

```gdscript
extends GutTest
## Tests for the Cycle 2 effects in core (spec §5): slow, weaken, heal with decay, knockback.

const Fx = preload("res://tests/helpers/fixtures.gd")
const Effect = AbilityData.Effect
const DECAY := 0.95


func test_slow_reduces_move_speed_for_its_duration() -> void:
	var b := Fx.beast()
	assert_eq(b.get_move_speed_multiplier(), 1.0)
	b.add_status(Effect.SLOW, 3.0, 0.4)
	assert_almost_eq(b.get_move_speed_multiplier(), 0.6, 0.0001)
	b.tick(3.1)
	assert_eq(b.get_move_speed_multiplier(), 1.0)


func test_weaken_increases_damage_taken() -> void:
	var b := Fx.beast()
	b.add_status(Effect.WEAKEN, 5.0, 0.25)
	assert_almost_eq(b.get_damage_taken_multiplier(), 1.25, 0.0001)


func test_weaken_multiplies_with_stance_and_shield() -> void:
	var b := Fx.beast()
	b.set_external_modifiers(1.0, 1.2)
	b.add_status(Effect.SHIELD, 5.0, 0.5)
	b.add_status(Effect.WEAKEN, 5.0, 0.25)
	assert_almost_eq(b.get_damage_taken_multiplier(), 1.2 * 0.5 * 1.25, 0.0001)


func test_heal_restores_hp_up_to_max() -> void:
	var b := Fx.beast()
	b.apply_damage(30)
	assert_eq(b.heal(20), 20)
	assert_eq(b.heal(50), 10, "capped at max HP")
	assert_eq(b.hp, 100.0)


func test_dead_beast_is_not_healed() -> void:
	var b := Fx.beast()
	b.apply_damage(100)
	assert_eq(b.heal(20), 0)
	assert_false(b.is_alive())
```

- [ ] **Step 2: Run them to verify they fail**

Run: `./scripts/test.ps1 -gselect=test_effect_rules`
Expected: FAIL, `get_move_speed_multiplier` / `heal` do not exist.

- [ ] **Step 3: Implement**

In `core/combat/beast_state.gd`:

Below `var current_target: BeastState` add:

```gdscript
## Heals this beast has cast in this battle; each one is weaker (CombatConfig.heal_decay).
var heals_cast := 0
```

Below `apply_damage` add:

```gdscript
## Restores up to [param amount] HP (capped at max HP) and returns the HP actually restored.
## Dead beasts are not healed.
func heal(amount: int) -> int:
	if amount <= 0 or not is_alive():
		return 0
	var restored := mini(amount, floori(max_hp - hp))
	hp += restored
	return restored
```

Below `get_damage_dealt_multiplier` replace `get_damage_taken_multiplier` with:

```gdscript
func get_damage_taken_multiplier() -> float:
	var shield := 1.0 - _status_magnitude(Effect.SHIELD)
	var weaken := 1.0 + _status_magnitude(Effect.WEAKEN)
	return maxf(_external_taken * shield * weaken, 0.0)


## Move speed factor from SLOW (0.6 = 40 % slower). Dashes ignore it.
func get_move_speed_multiplier() -> float:
	return maxf(1.0 - _status_magnitude(Effect.SLOW), 0.0)
```

- [ ] **Step 4: Run the tests to verify they pass**

Run: `./scripts/test.ps1 -gselect=test_effect_rules` (expected 5/5) and `-gselect=test_beast_state` (all pass).

- [ ] **Step 5: Run all tests, lint, commit**

```bash
git add core/combat/beast_state.gd tests/unit/combat/test_effect_rules.gd tests/unit/combat/test_effect_rules.gd.uid
git commit -m "feat: slow, weaken and healing in beast state"
```

---

### Task 4: Heal decay and knockback point in `AbilityRules`

**Files:**
- Modify: `core/combat/ability_rules.gd`
- Test: `tests/unit/combat/test_effect_rules.gd`

- [ ] **Step 1: Write the failing tests**

Append to `tests/unit/combat/test_effect_rules.gd`:

```gdscript
func _heal(magnitude: float = 0.25) -> AbilityData:
	var a := Fx.ability(&"mend", [], 0.0, 10.0)
	a.shape = AbilityData.Shape.SELF
	a.effect = Effect.HEAL
	a.effect_magnitude = magnitude
	return a


func _states(beasts: Array) -> Array[BeastState]:
	var states: Array[BeastState] = []
	states.assign(beasts)
	return states


func test_heal_amount_is_a_share_of_the_targets_max_hp() -> void:
	var caster := Fx.beast()
	var target := Fx.beast(Fx.species([], 10.0, 10.0, 200.0))
	assert_eq(AbilityRules.heal_amount(_heal(0.25), caster, target, DECAY), 50)


func test_each_heal_of_a_caster_is_weaker() -> void:
	var caster := Fx.beast()
	var ability := _heal(0.25)
	var amounts := []
	for i in 3:
		caster.hp = 1.0
		amounts.append(AbilityRules.resolve_heal(ability, caster, _states([caster]), DECAY)[0])
	assert_eq(amounts, [25, 24, 23], "25, 23.75 and 22.56 rounded")
	assert_eq(caster.heals_cast, 3)


func test_one_area_heal_counts_as_one_use() -> void:
	var caster := Fx.beast()
	var ally := Fx.beast()
	caster.hp = 50.0
	ally.hp = 50.0
	var restored := AbilityRules.resolve_heal(_heal(0.2), caster, _states([caster, ally]), DECAY)
	assert_eq(restored[0], 20)
	assert_eq(restored[1], 20)
	assert_eq(caster.heals_cast, 1)
	assert_eq(ally.heals_cast, 0)


func test_total_healing_of_a_caster_is_bounded() -> void:
	var caster := Fx.beast()
	var ability := _heal(0.25)
	var total := 0
	for i in 300:
		caster.hp = 1.0
		total += AbilityRules.resolve_heal(ability, caster, _states([caster]), DECAY)[0]
	# Geometric bound: 0.25 / (1 - 0.95) = 5 x max HP (500), plus rounding.
	assert_lt(total, 550)
	caster.hp = 1.0
	var last := AbilityRules.resolve_heal(ability, caster, _states([caster]), DECAY)[0]
	assert_eq(last, 0, "the heal has faded out")


func test_knockback_pushes_straight_away_from_the_caster() -> void:
	var point := AbilityRules.knockback_point(Vector3.ZERO, Vector3(2, 0, 0), 3.0, 15.0)
	assert_almost_eq(point, Vector3(5, 0, 0), Vector3.ONE * 0.001)


func test_knockback_stays_inside_the_arena() -> void:
	var point := AbilityRules.knockback_point(Vector3(10, 0, 0), Vector3(13, 0, 0), 3.0, 15.0)
	assert_almost_eq(point.x, 15.0 - AbilityRules.ARENA_MARGIN, 0.001)


func test_knockback_on_the_same_spot_still_pushes() -> void:
	var point := AbilityRules.knockback_point(Vector3(1, 0, 1), Vector3(1, 0, 1), 3.0, 15.0)
	assert_almost_eq(point.distance_to(Vector3(1, 0, 1)), 3.0, 0.001)
```

- [ ] **Step 2: Run them to verify they fail**

Run: `./scripts/test.ps1 -gselect=test_effect_rules`
Expected: FAIL, `AbilityRules.heal_amount` etc. do not exist.

- [ ] **Step 3: Implement**

In `core/combat/ability_rules.gd`, below `const Effect = AbilityData.Effect` add:

```gdscript
## Pushes (knockback, dashes) stop this many meters inside the arena edge.
const ARENA_MARGIN := 1.0
```

and at the end of the file add:

```gdscript
## HP one HEAL cast restores to [param target]: magnitude x the target's max HP, times
## [param heal_decay] for every heal the caster cast before (rounded; 0 once it faded out).
static func heal_amount(
	ability: AbilityData, caster: BeastState, target: BeastState, heal_decay: float
) -> int:
	var share := ability.effect_magnitude * pow(heal_decay, caster.heals_cast)
	return roundi(share * target.max_hp)


## Resolves one HEAL cast on [param targets] and counts it as one heal of the caster, however
## many beasts it reaches. Returns the HP restored per target, in the same order.
static func resolve_heal(
	ability: AbilityData, caster: BeastState, targets: Array[BeastState], heal_decay: float
) -> Array[int]:
	var restored: Array[int] = []
	for target in targets:
		restored.append(target.heal(heal_amount(ability, caster, target, heal_decay)))
	caster.heals_cast += 1
	return restored


## Where a KNOCKBACK pushes a target at [param target_pos]: [param distance] meters straight
## away from [param caster_pos] on the ground plane, kept inside the arena.
static func knockback_point(
	caster_pos: Vector3, target_pos: Vector3, distance: float, arena_half_size: float
) -> Vector3:
	var away := Vector3(target_pos.x - caster_pos.x, 0.0, target_pos.z - caster_pos.z)
	if away.length_squared() < 0.0001:
		away = Vector3.BACK
	var point := target_pos + away.normalized() * distance
	var limit := arena_half_size - ARENA_MARGIN
	point.x = clampf(point.x, -limit, limit)
	point.z = clampf(point.z, -limit, limit)
	return point
```

- [ ] **Step 4: Run the tests to verify they pass**

Run: `./scripts/test.ps1 -gselect=test_effect_rules` (expected 12/12).

- [ ] **Step 5: Run all tests, lint, commit**

```bash
git add core/combat/ability_rules.gd tests/unit/combat/test_effect_rules.gd
git commit -m "feat: heal decay and knockback point in ability rules"
```

---

### Task 5: Slowed movement and the forced dash in `BeastActor`

**Files:**
- Modify: `battle/beast_actor/beast_actor.gd`
- Test: `tests/battle/test_beast_actor.gd`

`BeastActor` has 18 public methods and the lint limit is 20, so the forced dash is a parameter of `dash_to`,
not a new method (Task 8 adds `flash_heal`, the 19th).

- [ ] **Step 1: Write the failing tests**

Append to `tests/battle/test_beast_actor.gd`:

```gdscript
func test_slowed_beast_covers_less_distance() -> void:
	await _wait_for_navigation()
	var normal := _spawn(0, Vector3(-6, 0, -3))
	var slowed := _spawn(0, Vector3(-6, 0, 3))
	slowed.state.add_status(AbilityData.Effect.SLOW, 10.0, 0.5)
	normal.move_to(Vector3(6, 0, -3))
	slowed.move_to(Vector3(6, 0, 3))
	await wait_seconds(1.0)
	var normal_run := normal.global_position.x + 6.0
	var slowed_run := slowed.global_position.x + 6.0
	assert_gt(normal_run, 2.0, "the normal beast moved")
	assert_almost_eq(slowed_run / normal_run, 0.5, 0.15)


func test_forced_dash_moves_an_immobilized_beast() -> void:
	await _wait_for_navigation()
	var actor := _spawn(0, Vector3.ZERO)
	actor.state.add_status(AbilityData.Effect.IMMOBILIZE, 10.0)
	actor.dash_to(Vector3(3, 0, 0))
	assert_false(actor.is_dashing(), "an immobilized beast cannot dash on its own")
	actor.dash_to(Vector3(3, 0, 0), true)
	await wait_seconds(0.6)
	assert_lt(actor.global_position.distance_to(Vector3(3, 0, 0)), 0.5)
```

- [ ] **Step 2: Run them to verify they fail**

Run: `./scripts/test.ps1 -gselect=test_beast_actor`
Expected: the slow test fails (both run equally far), the forced dash test fails ("Too many arguments").

- [ ] **Step 3: Implement**

In `battle/beast_actor/beast_actor.gd` replace `dash_to` with:

```gdscript
## Quick straight-line dash to [param point] (dodging). Cancels the current move target.
## [param forced] (knockback) also moves an immobilized beast.
func dash_to(point: Vector3, forced: bool = false) -> void:
	if _dead or (state.is_immobilized() and not forced):
		return
	_has_target = false
	var offset := point - global_position
	offset.y = 0.0
	_dash_velocity = offset / DASH_DURATION
	_dash_time_left = DASH_DURATION
```

In `_compute_move_velocity` change the last line to:

```gdscript
	return direction.normalized() * state.species.move_speed * state.get_move_speed_multiplier()
```

- [ ] **Step 4: Run the tests to verify they pass**

Run: `./scripts/test.ps1 -gselect=test_beast_actor` (expected 19/19). If the slow test is flaky because of
navigation corners, move both start rows to `z = -2` / `z = 2` and report it.

- [ ] **Step 5: Run all tests, lint, commit**

```bash
git add battle/beast_actor/beast_actor.gd tests/battle/test_beast_actor.gd
git commit -m "feat: slowed movement and forced dash for beast actors"
```

---

### Task 6: Heals in battle

**Files:**
- Modify: `battle/abilities/ability_runner.gd`, `battle/ai/beast_ai_controller.gd`
- Create: `tests/battle/test_ability_effects.gd`

- [ ] **Step 1: Write the failing tests**

Create `tests/battle/test_ability_effects.gd`:

```gdscript
extends GutTest
## Tests for the Cycle 2 effects in battle (spec §5): heals and knockback, ordered through
## BeastAIController with the brains switched off.

const Fx = preload("res://tests/helpers/fixtures.gd")
const ARENA_SCENE := preload("res://battle/arena/arena.tscn")
const ACTOR_SCENE := preload("res://battle/beast_actor/beast_actor.tscn")
const D = DamageType.Type
const Shape = AbilityData.Shape
const Effect = AbilityData.Effect

var _arena: Arena
var _controller: BeastAIController


func before_each() -> void:
	_arena = ARENA_SCENE.instantiate()
	add_child_autofree(_arena)
	_controller = BeastAIController.new()
	_controller.arena_half_size = _arena.half_size
	_controller.autonomous = false
	_arena.add_child(_controller)
	await wait_until(func() -> bool: return _arena.is_navigation_ready, 3.0)


func _spawn(team: int, at: Vector3, specials: Array = []) -> BeastActor:
	var actor: BeastActor = ACTOR_SCENE.instantiate()
	var species := Fx.species()
	species.specials.assign(specials)
	actor.setup(species, team)
	_arena.add_child(actor)
	actor.global_position = at
	_controller.register(actor, 7 + team)
	return actor


func _heal(shape: Shape, magnitude: float, area: float = 0.0, wind_up: float = 0.0) -> AbilityData:
	var a := Fx.ability(&"mend", [], 0.0, 10.0)
	a.shape = shape
	a.reach = 0.0
	a.area_size = area
	a.wind_up = wind_up
	a.effect = Effect.HEAL
	a.effect_magnitude = magnitude
	return a


func test_self_heal_restores_the_caster() -> void:
	var a := _spawn(0, Vector3.ZERO, [_heal(Shape.SELF, 0.25)])
	a.state.apply_damage(50)
	watch_signals(_controller)
	assert_true(_controller.order_ability(a, 0))
	await wait_physics_frames(3)
	assert_eq(a.state.hp, 75.0)
	assert_signal_emitted_with_parameters(_controller, "healed", [a, a, 25])


func test_area_heal_reaches_only_allies_in_the_area() -> void:
	var a := _spawn(0, Vector3.ZERO, [_heal(Shape.CIRCLE, 0.2, 4.0)])
	var near := _spawn(0, Vector3(2, 0, 0))
	var far := _spawn(0, Vector3(8, 0, 0))
	var enemy := _spawn(1, Vector3(-2, 0, 0))
	for actor in [a, near, far, enemy]:
		(actor as BeastActor).state.apply_damage(50)
	assert_true(_controller.order_ability(a, 0))
	await wait_physics_frames(3)
	assert_eq(a.state.hp, 70.0)
	assert_eq(near.state.hp, 70.0)
	assert_eq(far.state.hp, 50.0, "outside the area")
	assert_eq(enemy.state.hp, 50.0, "heals never reach enemies")
	assert_eq(a.state.heals_cast, 1)


func test_heal_wind_up_is_no_dodgeable_threat() -> void:
	var a := _spawn(0, Vector3.ZERO, [_heal(Shape.CIRCLE, 0.2, 4.0, 0.5)])
	assert_true(_controller.order_ability(a, 0))
	await wait_seconds(0.2)
	assert_true(_controller.is_casting(a))
	assert_eq(_controller.threats.size(), 0, "enemies must not dodge a heal")
```

- [ ] **Step 2: Run them to verify they fail**

Run: `./scripts/test.ps1 -gselect=test_ability_effects`
Expected: FAIL: hp stays at 50 (heal not resolved), no `healed` signal, the heal circle registers a threat.

- [ ] **Step 3: Resolve heals in `AbilityRunner`**

In `battle/abilities/ability_runner.gd`:

Below the `hit` signal add:

```gdscript
## Emitted for every beast a HEAL restored HP to.
signal healed(healer: BeastActor, target: BeastActor, amount: int)
```

Below `const Shape = AbilityData.Shape` add `const Effect = AbilityData.Effect`.

In `_start_cast`, change the telegraph condition to:

```gdscript
	var dangerous := ability.effect != Effect.HEAL
	if dangerous and ability.wind_up > 0.0 and ability.shape in [Shape.CIRCLE, Shape.CONE]:
		_add_telegraph(actor, cast)
```

In `_resolve`, directly after `actor.play_attack()`, add:

```gdscript
	if ability.effect == Effect.HEAL:
		_resolve_heal(actor, cast)
		return
```

Add below `_resolve_single`:

```gdscript
## A heal restores the caster and, for a CIRCLE, every living ally in the area.
func _resolve_heal(actor: BeastActor, cast: Cast) -> void:
	var targets: Array[BeastActor] = [actor]
	if cast.ability.shape == Shape.CIRCLE:
		for ally in _living_allies_of(actor):
			if AbilityRules.is_hit_by_area(
				cast.ability, cast.origin, cast.aim, ally.global_position
			):
				targets.append(ally)
	var states: Array[BeastState] = []
	for target in targets:
		states.append(target.state)
	var decay := _controller.get_config().heal_decay
	var restored := AbilityRules.resolve_heal(cast.ability, actor.state, states, decay)
	for i in targets.size():
		if restored[i] > 0:
			healed.emit(actor, targets[i], restored[i])
```

Add below `_living_enemies_of`:

```gdscript
func _living_allies_of(actor: BeastActor) -> Array[BeastActor]:
	var allies: Array[BeastActor] = []
	for other in _controller.get_actors():
		if (
			is_instance_valid(other)
			and other != actor
			and other.state.team == actor.state.team
			and other.state.is_alive()
		):
			allies.append(other)
	return allies
```

- [ ] **Step 4: Relay the signal in `BeastAIController`**

In `battle/ai/beast_ai_controller.gd` add below the `hit` signal:

```gdscript
## Emitted for every beast a HEAL restored HP to.
signal healed(healer: BeastActor, target: BeastActor, amount: int)
```

and in `_init`, after the `hit` relay:

```gdscript
	_abilities.healed.connect(
		func(healer: BeastActor, target: BeastActor, amount: int) -> void:
			healed.emit(healer, target, amount)
	)
```

- [ ] **Step 5: Run the tests to verify they pass**

Run: `./scripts/test.ps1 -gselect=test_ability_effects` (expected 3/3) and `-gselect=test_ability_runner` (all pass).

- [ ] **Step 6: Run all tests, lint, commit**

```bash
git add battle/abilities/ability_runner.gd battle/ai/beast_ai_controller.gd tests/battle/test_ability_effects.gd tests/battle/test_ability_effects.gd.uid
git commit -m "feat: resolve heals in battle"
```

---

### Task 7: Knockback in battle

**Files:**
- Modify: `battle/ai/beast_ai_controller.gd` (`knock_back`), `battle/abilities/ability_runner.gd` (`_hit`, cast loop)
- Test: `tests/battle/test_ability_effects.gd`

- [ ] **Step 1: Write the failing tests**

Append to `tests/battle/test_ability_effects.gd`:

```gdscript
func _knockback(distance: float = 3.0) -> AbilityData:
	var a := Fx.ability(&"shove", [D.BLUDGEONING], 5.0, 10.0)
	a.reach = 2.5
	a.effect = Effect.KNOCKBACK
	a.effect_magnitude = distance
	return a


func test_knockback_pushes_the_target_away() -> void:
	var a := _spawn(0, Vector3(0, 0, 1), [_knockback(3.0)])
	var b := _spawn(1, Vector3(0, 0, -1))
	assert_true(_controller.order_ability(a, 0, b))
	await wait_seconds(0.6)
	assert_lt(b.global_position.z, -3.5, "pushed about 3 m away from the caster")


func test_knockback_interrupts_a_wind_up() -> void:
	var blast := Fx.ability(&"blast", [D.FIRE], 10.0, 10.0)
	blast.shape = Shape.CIRCLE
	blast.reach = 0.0
	blast.area_size = 3.0
	blast.wind_up = 1.0
	var a := _spawn(0, Vector3(0, 0, 1), [_knockback()])
	var b := _spawn(1, Vector3(0, 0, -1), [blast])
	assert_true(_controller.order_ability(b, 0))
	await wait_seconds(0.1)
	assert_true(_controller.is_casting(b))
	assert_true(_controller.order_ability(a, 0, b))
	await wait_seconds(0.2)
	assert_false(_controller.is_casting(b), "the wind-up was cancelled")
	await wait_seconds(1.2)
	assert_eq(a.state.hp, a.state.max_hp, "the cancelled blast never went off")
	assert_eq(_controller.threats.size(), 0)


func test_knockback_moves_an_immobilized_target() -> void:
	var a := _spawn(0, Vector3(0, 0, 1), [_knockback(3.0)])
	var b := _spawn(1, Vector3(0, 0, -1))
	b.state.add_status(Effect.IMMOBILIZE, 10.0)
	assert_true(_controller.order_ability(a, 0, b))
	await wait_seconds(0.6)
	assert_lt(b.global_position.z, -3.5)


func test_knockback_ends_a_move_order() -> void:
	var a := _spawn(0, Vector3(0, 0, 1), [_knockback(3.0)])
	var b := _spawn(1, Vector3(0, 0, -1))
	_controller.order_move(b, Vector3(10, 0, 10))
	assert_true(_controller.order_ability(a, 0, b))
	await wait_seconds(0.2)
	assert_false(_controller.has_manual_order(b), "else its brain would stay paused for good")
```

- [ ] **Step 2: Run them to verify they fail**

Run: `./scripts/test.ps1 -gselect=test_ability_effects`
Expected: the 4 new tests fail (no push; wind-up continues; move order stays).

- [ ] **Step 3: `knock_back` in the controller**

In `battle/ai/beast_ai_controller.gd` add below `order_dodge`:

```gdscript
## KNOCKBACK: pushes [param target] [param distance] meters away from [param source]. Cancels
## its ability order or wind-up and its move order, and moves it even when immobilized.
func knock_back(source: BeastActor, target: BeastActor, distance: float) -> void:
	var point := AbilityRules.knockback_point(
		source.global_position, target.global_position, distance, arena_half_size
	)
	_abilities.interrupt(target)
	_manual_orders.erase(target)
	target.dash_to(point, true)
```

- [ ] **Step 4: Trigger it on hits in `AbilityRunner`**

In `battle/abilities/ability_runner.gd` replace `_hit` with:

```gdscript
func _hit(attacker: BeastActor, target: BeastActor, ability: AbilityData) -> void:
	var result := AbilityRules.resolve_hit(
		ability, attacker.state, target.state, _controller.get_calculator()
	)
	hit.emit(attacker, target, result, ability)
	if ability.effect == Effect.KNOCKBACK and not result.evaded and target.state.is_alive():
		_controller.knock_back(attacker, target, ability.effect_magnitude)
```

In `_physics_process` replace the casts loop with:

```gdscript
	for actor: BeastActor in _casts.keys():
		if _casts.has(actor):  # a knockback earlier in this frame may have interrupted it
			_advance_cast(actor, _casts[actor], delta)
```

- [ ] **Step 5: Run the tests to verify they pass**

Run: `./scripts/test.ps1 -gselect=test_ability_effects` (expected 7/7) and `-gselect=test_ability_runner`,
`-gselect=test_controller_orders` (all pass).

- [ ] **Step 6: Run all tests, lint, commit**

```bash
git add battle/ai/beast_ai_controller.gd battle/abilities/ability_runner.gd tests/battle/test_ability_effects.gd
git commit -m "feat: knockback pushes targets and interrupts wind-ups"
```

---

### Task 8: Visuals: slow ring, weaken aura, heal flash and heal numbers

**Files:**
- Modify: `battle/beast_actor/beast_actor.gd`, `battle/fx/damage_number.gd`, `battle/battle_scene.gd`
- Test: `tests/battle/test_beast_actor_hp_bar.gd`, `tests/battle/test_damage_number.gd`, `tests/battle/test_battle_scene.gd`

- [ ] **Step 1: Write the failing tests**

In `tests/battle/test_beast_actor_hp_bar.gd`, in `test_status_effects_are_shown_on_the_beast`, add
`AbilityData.Effect.SLOW,` and `AbilityData.Effect.WEAKEN,` to the effect list, and append:

```gdscript
func test_heal_flashes_briefly() -> void:
	var actor := _spawn()
	assert_false(actor.is_status_shown(AbilityData.Effect.HEAL))
	actor.flash_heal()
	await wait_physics_frames(2)
	assert_true(actor.is_status_shown(AbilityData.Effect.HEAL))
	await wait_seconds(BeastActor.HEAL_FLASH_TIME + 0.2)
	assert_false(actor.is_status_shown(AbilityData.Effect.HEAL))
```

Append to `tests/battle/test_damage_number.gd`:

```gdscript
func test_heal_shows_a_green_plus() -> void:
	DamageNumber.spawn_heal(_parent, Vector3.ZERO, 12)
	assert_eq(_spawned().text, "+12")
	assert_eq(_spawned().modulate, DamageNumber.COLOR_HEAL)


func test_heal_number_keeps_constant_screen_size() -> void:
	DamageNumber.spawn_heal(_parent, Vector3.ZERO, 12)
	assert_true(_spawned().fixed_size)
```

Append to `tests/battle/test_battle_scene.gd`:

```gdscript
func test_heals_show_a_number_and_a_flash() -> void:
	var scene := await _spawn()
	var controller: BeastAIController = scene.find_children("*", "BeastAIController", true, false)[0]
	var actor: BeastActor = scene.find_children("*", "BeastActor", true, false)[0]
	controller.healed.emit(actor, actor, 12)
	await wait_physics_frames(2)
	var texts := scene.find_children("*", "DamageNumber", true, false).map(
		func(n: DamageNumber) -> String: return n.text
	)
	assert_has(texts, "+12")
	assert_true(actor.is_status_shown(AbilityData.Effect.HEAL))
```

- [ ] **Step 2: Run them to verify they fail**

Run: `./scripts/test.ps1 -gselect=test_beast_actor_hp_bar`, `-gselect=test_damage_number`, `-gselect=test_battle_scene`
Expected: FAIL (no SLOW / WEAKEN visuals, `flash_heal`, `spawn_heal`, `COLOR_HEAL` missing).

- [ ] **Step 3: Status visuals and the heal flash on `BeastActor`**

In `battle/beast_actor/beast_actor.gd`:

Below `const TAUNT_SPIN := 3.0` add:

```gdscript
## Seconds the green glow stays after a heal.
const HEAL_FLASH_TIME := 0.5
```

Below `var _status_fx: Dictionary = {}  # AbilityData.Effect -> Node3D` add:

```gdscript
var _heal_flash_left := 0.0
```

Below `is_status_shown` add:

```gdscript
## Shows a short green glow around the beast (a heal reached it).
func flash_heal() -> void:
	_heal_flash_left = HEAL_FLASH_TIME
```

Replace `_update_status_fx` with:

```gdscript
func _update_status_fx(delta: float) -> void:
	_heal_flash_left = maxf(_heal_flash_left - delta, 0.0)
	for effect: AbilityData.Effect in _status_fx:
		var active := (
			_heal_flash_left > 0.0
			if effect == AbilityData.Effect.HEAL
			else state.has_status(effect)
		)
		(_status_fx[effect] as Node3D).visible = not _dead and active
	var taunt: Node3D = _status_fx[AbilityData.Effect.TAUNT]
	if taunt.visible:
		taunt.rotate_y(TAUNT_SPIN * delta)
```

Update the doc comment of `is_status_shown` to
`## Whether the visual for a status effect (or the short heal flash for HEAL) is shown.` and the one of
`_build_status_fx` to
`## Simple shapes per status: shield bubble, buff ring, root ring, taunt marker, slow ring,`
`## weaken aura, and the green heal flash.`

At the end of `_build_status_fx` add:

```gdscript
	var frost := TorusMesh.new()
	frost.inner_radius = 0.55
	frost.outer_radius = 0.68
	var slow := _make_fx(frost, Color(0.45, 0.7, 1.0, 0.9), 1.2)
	slow.position.y = 0.1
	_add_fx(root, AbilityData.Effect.SLOW, slow)

	var haze := SphereMesh.new()
	haze.radius = maxf(height * 0.55, 0.85)
	haze.height = haze.radius * 2.0
	var weaken := _make_fx(haze, Color(0.6, 0.25, 0.9, 0.2), 0.6)
	weaken.position.y = height * 0.5
	_add_fx(root, AbilityData.Effect.WEAKEN, weaken)

	var glow := SphereMesh.new()
	glow.radius = maxf(height * 0.65, 0.95)
	glow.height = glow.radius * 2.0
	var heal := _make_fx(glow, Color(0.35, 1.0, 0.45, 0.3), 1.5)
	heal.position.y = height * 0.5
	_add_fx(root, AbilityData.Effect.HEAL, heal)
```

- [ ] **Step 4: Heal numbers in `DamageNumber`**

In `battle/fx/damage_number.gd`:
- Class doc: add a line `## Heals show a green "+N".`
- Add `const COLOR_HEAL := Color(0.4, 1.0, 0.45)` below `COLOR_DODGE`.
- Replace `spawn` with the version below and add `spawn_heal`, `_create` and `_place`:

```gdscript
## Creates a number for [param result] above [param world_position].
static func spawn(parent: Node, world_position: Vector3, result: DamageCalculator.Result) -> void:
	var number := _create()
	if result.evaded:
		number.text = "Dodge"
		number.modulate = COLOR_DODGE
	elif result.type_multiplier == 0.0:
		number.text = "Immune"
		number.modulate = COLOR_RESISTED
	else:
		number.text = str(result.amount)
		number.modulate = color_for(result.type_multiplier)
		if result.type_multiplier > 1.0:
			number.font_size = FONT_SIZE_EFFECTIVE
	_place(number, parent, world_position)


## Creates a green "+N" for [param amount] restored HP above [param world_position].
static func spawn_heal(parent: Node, world_position: Vector3, amount: int) -> void:
	var number := _create()
	number.text = "+%d" % amount
	number.modulate = COLOR_HEAL
	_place(number, parent, world_position)


static func _create() -> DamageNumber:
	var number := DamageNumber.new()
	number.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	number.no_depth_test = true
	number.fixed_size = true
	number.pixel_size = PIXEL_SIZE
	number.font_size = FONT_SIZE
	number.outline_size = 8
	return number


static func _place(number: DamageNumber, parent: Node, world_position: Vector3) -> void:
	parent.add_child(number)
	number.global_position = world_position + Vector3(randf_range(-0.3, 0.3), 2.6, 0)
	number._start_y = number.position.y
```

- [ ] **Step 5: Show heals in the battle scene**

In `battle/battle_scene.gd`, in `_ready` below `_controller.hit.connect(_on_hit)` add
`_controller.healed.connect(_on_healed)`, and below `_on_hit` add:

```gdscript
func _on_healed(_healer: BeastActor, target: BeastActor, amount: int) -> void:
	DamageNumber.spawn_heal(_arena, target.global_position, amount)
	target.flash_heal()
```

- [ ] **Step 6: Run the tests to verify they pass**

Run: `./scripts/test.ps1 -gselect=test_beast_actor_hp_bar` (10/10), `-gselect=test_damage_number` (9/9),
`-gselect=test_battle_scene` (10/10).

- [ ] **Step 7: Run all tests, lint, commit**

```bash
git add battle/beast_actor/beast_actor.gd battle/fx/damage_number.gd battle/battle_scene.gd tests/battle/test_beast_actor_hp_bar.gd tests/battle/test_damage_number.gd tests/battle/test_battle_scene.gd
git commit -m "feat: show slow, weaken and heals on beasts"
```

---

### Task 9: Docs, verification, hand-over

- [ ] **Step 1: Spec note**

In `docs/superpowers/specs/2026-12-18-team-building-design.md` §5, below the sentence "The validator still
requires a duration for status effects, ...", add:

```
A heal is SELF or a CIRCLE around the caster (reach 0); its wind-up registers no dodgeable threat.
Effects are appended to `AbilityData.Effect` (HEAL 5, SLOW 6, KNOCKBACK 7, WEAKEN 8), because data files
store the number.
```

- [ ] **Step 2: Full verification**

Run: `./scripts/test.ps1` (all pass, about 490 tests), `./scripts/lint.ps1` (clean), and
`./scripts/balance.ps1 -Runs 1` (no data uses the new effects yet: 90 battles, 0 timeouts, results close to
the last run).

- [ ] **Step 3: Tick item 2 in TODO.md and commit**

Tick the boxes of `## 2. \`feature/new-effects\`` in `TODO.md`.

```bash
git add docs/superpowers/specs/2026-12-18-team-building-design.md TODO.md
git commit -m "docs: note heal shape rules and tick new effects"
```

- [ ] **Step 4: Stop and hand over**

Do not merge. No ability data uses the new effects yet (item 4), so there is nothing new to see in a normal
battle; the user can check that battles still work as before. Merge only after the user says so.
