# Trainer Effects Implementation Plan (Cycle 2, item 3)

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** The AI trainer (`TrainerBrain`) values the four new effects, so AI teams use heal, slow,
knockback and weaken abilities sensibly once they exist in data (item 4).

**Architecture:** `TrainerBrain` scores every usable special and orders the best one (with the profile's
decision quality). This plan adds effect values to that scoring: heals by the HP they would restore,
slow and weaken per second of duration with situational bonuses, knockback by the wind-up it cancels or
the room it gains. To know who is winding up, `Perception.BeastView` gets a `winding_up` flag that the
controller fills in. Like the existing scores, the weights are constants in `TrainerBrain` (AI tuning,
not game balance).

**Tech Stack:** Godot 4.8 / GDScript, GUT 9.7.1, gdtoolkit.

**Spec:** `docs/superpowers/specs/2026-12-18-team-building-design.md` §6 and §11 item 3.

---

## Conventions for every task

- Branch: `feature/trainer-effects` (already created from `development`).
- Tests from the project root (PowerShell, or `powershell -NoProfile -File ...` from Bash):
  - one script: `./scripts/test.ps1 -gselect=<script name>`
  - all: `./scripts/test.ps1` (runs `--import` first; commit new `.gd.uid` files)
- Lint: `./scripts/lint.ps1` (`-Fix` auto-formats). Limits: line length 100, at most 20 public methods
  per file (test functions and `before_each` count), at most 6 returns per function.
- TDD: run every new test and watch it fail before writing the production code.
- LF line endings, tabs, valid UTF-8. Commit messages end with
  `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`. No push, no merge.

## Design decisions (made while planning)

- **Who is winding up:** spec §6 says "the target is winding up (its threat is active)". Threats exist
  only for telegraphed CIRCLE/CONE wind-ups and do not name their caster, so the controller instead marks
  every beast that is casting (`BeastView.winding_up`). This covers all wind-ups a knockback cancels.
- **Fleeing target (slow):** the perception has no velocities. A target counts as getting away when it
  is ranged (basic reach > `RANGED_REACH`) or in a kiting stance (`keep_distance`, `evasive`).
- **Focus target (weaken):** the trainer's ordered focus of the caster, else the caster's current target.
- **No re-applying:** slow and weaken have no value on a target that already has that status.
- **Heal decay:** the brain gets `CombatConfig.heal_decay` from `EnemyCommander`, so it sees a heal fade
  and switches to attacks once heals are weak.

## File map

| File | Change |
|---|---|
| `core/ai/perception.gd` | `BeastView.winding_up` |
| `battle/ai/beast_ai_controller.gd` | `build_perception` fills `winding_up` (`_view_of`) |
| `core/ai/trainer_brain.gd` | heal score, slow / weaken / knockback values, `heal_decay` |
| `battle/ai/enemy_commander.gd` | passes `heal_decay` to the brain |
| `tests/battle/test_ability_effects.gd` | perception shows wind-ups |
| `tests/unit/ai/test_trainer_brain_effects.gd` | **new** |

---

### Task 1: Perception shows who is winding up

**Files:**
- Modify: `core/ai/perception.gd`, `battle/ai/beast_ai_controller.gd`
- Test: `tests/battle/test_ability_effects.gd`

- [ ] **Step 1: Write the failing test**

Append to `tests/battle/test_ability_effects.gd`:

```gdscript
func test_perception_shows_who_is_winding_up() -> void:
	var blast := Fx.ability(&"blast", [D.FIRE], 10.0, 10.0)
	blast.shape = Shape.CIRCLE
	blast.reach = 0.0
	blast.area_size = 3.0
	blast.wind_up = 1.0
	var a := _spawn(0, Vector3(0, 0, 4))
	var b := _spawn(1, Vector3(0, 0, -4), [blast])
	assert_false(_controller.build_perception(a).enemies[0].winding_up)
	assert_true(_controller.order_ability(b, 0))
	await wait_seconds(0.1)
	var seen_by_a := _controller.build_perception(a)
	assert_true(seen_by_a.enemies[0].winding_up)
	assert_false(seen_by_a.me.winding_up)
	assert_true(_controller.build_perception(b).me.winding_up)
```

- [ ] **Step 2: Run it to verify it fails**

Run: `./scripts/test.ps1 -gselect=test_ability_effects`
Expected: FAIL: `winding_up` does not exist on `BeastView`.

- [ ] **Step 3: Implement**

In `core/ai/perception.gd`, in `class BeastView`, below `var position: Vector3` add:

```gdscript
	## Whether this beast is winding up a special (a knockback would cancel it).
	var winding_up := false
```

In `battle/ai/beast_ai_controller.gd` replace `build_perception` with:

```gdscript
## Snapshot of the battle from [param actor]'s point of view.
func build_perception(actor: BeastActor) -> Perception:
	var p := Perception.new()
	p.arena_half_size = arena_half_size
	p.me = _view_of(actor)
	for other in _actors:
		if other == actor or not is_instance_valid(other):
			continue
		var view := _view_of(other)
		if other.state.team == actor.state.team:
			p.allies.append(view)
		else:
			p.enemies.append(view)
	p.threats.assign(threats)
	return p
```

and add directly below it:

```gdscript
func _view_of(actor: BeastActor) -> Perception.BeastView:
	var view := Perception.BeastView.new(actor.state, actor.global_position)
	view.winding_up = _abilities.is_casting(actor)
	return view
```

- [ ] **Step 4: Run the tests to verify they pass**

Run: `./scripts/test.ps1 -gselect=test_ability_effects` (15/15), `-gselect=test_beast_ai_controller`.

- [ ] **Step 5: Run all tests, lint, commit**

```bash
git add core/ai/perception.gd battle/ai/beast_ai_controller.gd tests/battle/test_ability_effects.gd
git commit -m "feat: perception shows which beasts are winding up"
```

---

### Task 2: The trainer heals when it is worth it

**Files:**
- Modify: `core/ai/trainer_brain.gd`, `battle/ai/enemy_commander.gd`
- Create: `tests/unit/ai/test_trainer_brain_effects.gd`

- [ ] **Step 1: Write the failing tests**

Create `tests/unit/ai/test_trainer_brain_effects.gd`:

```gdscript
extends GutTest
## Tests for TrainerBrain scores of the Cycle 2 effects (spec §6): heal, slow, weaken, knockback.

const Fx = preload("res://tests/helpers/fixtures.gd")
const D = DamageType.Type
const Shape = AbilityData.Shape
const Effect = AbilityData.Effect
const Kind = TrainerOrder.Kind
const DECAY := 0.95


## Always uses a special, always the best one; no dodges, stances or focus fire.
func _profile() -> TrainerProfile:
	var profile := TrainerProfile.new()
	profile.decision_quality = 1.0
	profile.special_chance = 1.0
	profile.dodge_chance = 0.0
	profile.focus_fire = false
	profile.manage_stances = false
	return profile


func _brain() -> TrainerBrain:
	var calculator := DamageCalculator.new(TypeChart.new(TypeConfig.new()))
	return TrainerBrain.new(_profile(), calculator, {}, 7, DECAY)


## A special with [param effect]; damaging (fire, power 10) unless [param power] is 0.
func _special(
	effect: Effect,
	magnitude: float,
	shape: Shape = Shape.SINGLE,
	reach: float = 8.0,
	power: float = 10.0,
) -> AbilityData:
	var a := Fx.ability(&"special", [D.FIRE] if power > 0.0 else [], power, 5.0)
	a.shape = shape
	a.reach = reach
	a.effect = effect
	a.effect_magnitude = magnitude
	if effect in [Effect.SLOW, Effect.WEAKEN]:
		a.effect_duration = 4.0
	return a


func _heal(shape: Shape = Shape.SELF, magnitude: float = 0.25) -> AbilityData:
	var a := _special(Effect.HEAL, magnitude, shape, 0.0, 0.0)
	a.area_size = 4.0
	return a


func _me(specials: Array) -> BeastState:
	var me := Fx.beast(null, 1)
	me.species.specials.assign(specials)
	return me


func _enemy() -> BeastState:
	return Fx.beast(Fx.species(), 0)


func _decide(p: Perception) -> Array[TrainerOrder]:
	var team: Array[Perception] = [p]
	var orders := _brain().decide(team, [] as Array[BeastState])
	return orders.filter(func(o: TrainerOrder) -> bool: return o.kind == Kind.ABILITY)


func _far_enemy() -> Array:
	return [[_enemy(), Vector3(0, 0, -20)]]


# --- heal ---------------------------------------------------------------------


func test_heal_waits_until_enough_hp_is_missing() -> void:
	var me := _me([_heal()])
	me.hp = 80.0
	assert_eq(_decide(Fx.perception(me, Vector3.ZERO, [], _far_enemy())).size(), 0)
	me.hp = 60.0
	var orders := _decide(Fx.perception(me, Vector3.ZERO, [], _far_enemy()))
	assert_eq(orders.size(), 1)
	assert_null(orders[0].target)


func test_area_heal_counts_hurt_allies_inside() -> void:
	var me := _me([_heal(Shape.CIRCLE)])
	var ally := Fx.beast(null, 1)
	ally.hp = 40.0
	var outside := Fx.perception(me, Vector3.ZERO, [[ally, Vector3(10, 0, 0)]], _far_enemy())
	assert_eq(_decide(outside).size(), 0, "the hurt ally is out of the area")
	var inside := Fx.perception(me, Vector3.ZERO, [[ally, Vector3(2, 0, 0)]], _far_enemy())
	assert_eq(_decide(inside).size(), 1)


func test_heal_beats_an_attack_when_badly_hurt() -> void:
	var me := _me([_special(Effect.NONE, 0.0), _heal(Shape.SELF, 0.5)])
	me.hp = 60.0
	var p := Fx.perception(me, Vector3.ZERO, [], [[_enemy(), Vector3(0, 0, -1.5)]])
	assert_eq(_decide(p)[0].slot, 1, "40 HP restored beats 10 damage")


func test_faded_heal_loses_to_an_attack() -> void:
	var me := _me([_special(Effect.NONE, 0.0), _heal(Shape.SELF, 0.5)])
	me.hp = 60.0
	me.heals_cast = 60  # 0.5 x 0.95^60 = 2 % of max HP left
	var p := Fx.perception(me, Vector3.ZERO, [], [[_enemy(), Vector3(0, 0, -1.5)]])
	assert_eq(_decide(p)[0].slot, 0)
```

- [ ] **Step 2: Run them to verify they fail**

Run: `./scripts/test.ps1 -gselect=test_trainer_brain_effects`
Expected: FAIL: `TrainerBrain.new` takes at most 4 arguments (the script does not load).

- [ ] **Step 3: Implement the heal score**

In `core/ai/trainer_brain.gd`:

In the class doc, replace point 4 with:

```gdscript
## 4. A special, unless the beast is busy with one: every useful option is scored
##    (expected damage on every enemy hit + value of its effect; heals by the HP they would
##    restore). The best one is taken with the profile's decision quality, otherwise a
##    random useful one.
```

Below `const FOCUS_SWITCH_MARGIN := 1.25` add:

```gdscript
## Heals are worth it only once the caster (or an ally in the area) misses at least this
## share of its max HP.
const HEAL_MISSING_FRACTION := 0.3
```

Below `var _stances: Dictionary  # StringName -> StanceData` add:

```gdscript
var _heal_decay: float
```

Replace `_init` with:

```gdscript
## [param stances]: StanceData by id, for the stance ids named in [param profile].
## [param heal_decay]: CombatConfig.heal_decay, so the brain sees heals fade (1 = no fading).
func _init(
	profile: TrainerProfile,
	calculator: DamageCalculator,
	stances: Dictionary,
	rng_seed: int = -1,
	heal_decay: float = 1.0,
) -> void:
	_profile = profile
	_calculator = calculator
	_stances = stances
	_heal_decay = heal_decay
	if rng_seed >= 0:
		_rng.seed = rng_seed
	else:
		_rng.randomize()
```

At the start of `_collect_options` add:

```gdscript
	if ability.effect == Effect.HEAL:
		_add_option(options, _heal_score(p, ability), slot, null)
		return
```

Below `_self_score` add:

```gdscript
## Heal: the HP it would restore (no more than is missing) on the caster and, for an area
## heal, on the living allies inside it. 0 unless one of them misses at least
## HEAL_MISSING_FRACTION of its max HP.
func _heal_score(p: Perception, ability: AbilityData) -> float:
	var me := p.me.state
	var targets: Array[BeastState] = [me]
	if ability.shape == Shape.CIRCLE:
		for ally in p.allies:
			var here := p.me.position
			var inside := AbilityRules.is_hit_by_area(ability, here, here, ally.position)
			if inside and ally.state.is_alive():
				targets.append(ally.state)
	var restored := 0.0
	var needed := false
	for target in targets:
		var missing := target.max_hp - target.hp
		needed = needed or missing >= target.max_hp * HEAL_MISSING_FRACTION
		restored += minf(AbilityRules.heal_amount(ability, me, target, _heal_decay), missing)
	return restored if needed else 0.0
```

- [ ] **Step 4: Pass the heal decay from the commander**

In `battle/ai/enemy_commander.gd` `set_profile`, replace the `_brain = ...` line with:

```gdscript
	var heal_decay := _controller.get_config().heal_decay
	_brain = TrainerBrain.new(
		profile, _controller.get_calculator(), _stances, _rng_seed, heal_decay
	)
```

- [ ] **Step 5: Run the tests to verify they pass**

Run: `./scripts/test.ps1 -gselect=test_trainer_brain_effects` (4/4), `-gselect=test_trainer_brain_specials`,
`-gselect=test_enemy_commander` (all pass).

- [ ] **Step 6: Run all tests, lint, commit**

```bash
git add core/ai/trainer_brain.gd battle/ai/enemy_commander.gd tests/unit/ai/test_trainer_brain_effects.gd tests/unit/ai/test_trainer_brain_effects.gd.uid
git commit -m "feat: AI trainer heals when enough HP is missing"
```

---

### Task 3: The trainer values slow, weaken and knockback

**Files:**
- Modify: `core/ai/trainer_brain.gd`
- Test: `tests/unit/ai/test_trainer_brain_effects.gd`

- [ ] **Step 1: Write the failing tests**

Append to `tests/unit/ai/test_trainer_brain_effects.gd`:

```gdscript
## Two identical enemies at the same distance; returns the one the brain targets.
func _pick(me: BeastState, first: BeastState, second: BeastState) -> BeastState:
	var enemies := [[first, Vector3(-3, 0, -3)], [second, Vector3(3, 0, -3)]]
	var orders := _decide(Fx.perception(me, Vector3.ZERO, [], enemies))
	return orders[0].target if not orders.is_empty() else null


# --- slow ---------------------------------------------------------------------


func test_slow_prefers_a_ranged_target() -> void:
	var me := _me([_special(Effect.SLOW, 0.4)])
	var ranged := _enemy()
	ranged.species.basic_attack.reach = 7.0
	assert_eq(_pick(me, _enemy(), ranged), ranged)


func test_slow_prefers_a_target_that_keeps_away() -> void:
	var me := _me([_special(Effect.SLOW, 0.4)])
	var kiting := _enemy()
	kiting.set_stance(Fx.stance(&"keep_distance"))
	assert_eq(_pick(me, _enemy(), kiting), kiting)


func test_pure_slow_and_weaken_are_not_reapplied() -> void:
	for effect: Effect in [Effect.SLOW, Effect.WEAKEN]:
		var me := _me([_special(effect, 0.3, Shape.SINGLE, 8.0, 0.0)])
		var enemy := _enemy()
		var p := Fx.perception(me, Vector3.ZERO, [], [[enemy, Vector3(0, 0, -3)]])
		assert_eq(_decide(p).size(), 1, "fresh target: %d" % effect)
		enemy.add_status(effect, 4.0, 0.3)
		assert_eq(_decide(p).size(), 0, "already affected: %d" % effect)


# --- weaken -------------------------------------------------------------------


func test_weaken_prefers_the_focus_target() -> void:
	var me := _me([_special(Effect.WEAKEN, 0.25)])
	var focus := _enemy()
	me.current_target = focus
	assert_eq(_pick(me, _enemy(), focus), focus)


# --- knockback ----------------------------------------------------------------


func test_knockback_goes_for_an_enemy_winding_up() -> void:
	var me := _me([_special(Effect.KNOCKBACK, 3.0)])
	var idle := _enemy()
	var casting := _enemy()
	var p := Fx.perception(
		me, Vector3.ZERO, [], [[idle, Vector3(-3, 0, -3)], [casting, Vector3(3, 0, -3)]]
	)
	p.enemies[1].winding_up = true
	assert_eq(_decide(p)[0].target, casting)


func test_ranged_beast_pushes_a_melee_attacker_away() -> void:
	var knockback := _special(Effect.KNOCKBACK, 3.0, Shape.SINGLE, 2.5, 0.0)
	var enemy := [[_enemy(), Vector3(0, 0, -1.5)]]
	var melee_me := _me([knockback])
	assert_eq(_decide(Fx.perception(melee_me, Vector3.ZERO, [], enemy)).size(), 0)
	var ranged_me := _me([knockback])
	ranged_me.species.basic_attack.reach = 7.0
	assert_eq(_decide(Fx.perception(ranged_me, Vector3.ZERO, [], enemy)).size(), 1)
```

- [ ] **Step 2: Run them to verify they fail**

Run: `./scripts/test.ps1 -gselect=test_trainer_brain_effects`
Expected: the 6 new tests fail (both enemies score the same, pure effects score 0).

- [ ] **Step 3: Implement the effect values**

In `core/ai/trainer_brain.gd`, below `HEAL_MISSING_FRACTION` add:

```gdscript
## Slow is valued like control per second, times its magnitude; this many times more
## against targets that try to get away (ranged or kiting), which a slow keeps close.
const SLOW_CHASE_BONUS := 2.0
## Stances in which a beast keeps away from its enemies.
const KITING_STANCES: Array[StringName] = [&"keep_distance", &"evasive"]
## Value of knocking back a beast that is winding up a special (the wind-up is cancelled).
const KNOCKBACK_INTERRUPT_SCORE := 30.0
## Value per meter of pushing a melee attacker away from a ranged caster.
const KNOCKBACK_SCORE_PER_METER := 3.0
## Value of weaken per second of duration and point of magnitude.
const WEAKEN_SCORE_SCALE := 10.0
## Weaken is worth this many times more on the caster's focus target.
const WEAKEN_FOCUS_BONUS := 2.0
```

In `_collect_options`, change `var score := _hit_value(p.me.state, enemy.state, ability)` to:

```gdscript
		var score := _hit_value(p, enemy, ability)
```

In `_area_score`, change `score += _hit_value(p.me.state, enemy.state, ability)` to:

```gdscript
			score += _hit_value(p, enemy, ability)
```

Replace `_hit_value` with:

```gdscript
## Expected damage (type matchup, stats, shields) plus the value of the ability's effect.
func _hit_value(p: Perception, enemy: Perception.BeastView, ability: AbilityData) -> float:
	var damage := float(_calculator.calculate(ability, p.me.state, enemy.state).amount)
	return damage + _effect_value(p, enemy, ability)


## What the effect of [param ability] is worth on [param enemy]. Slow and weaken are worth
## nothing on a target that already has them.
func _effect_value(p: Perception, enemy: Perception.BeastView, ability: AbilityData) -> float:
	var target := enemy.state
	var strength := ability.effect_duration * ability.effect_magnitude
	var value := 0.0
	match ability.effect:
		Effect.IMMOBILIZE, Effect.TAUNT:
			value = ability.effect_duration * CONTROL_SCORE_PER_SECOND
		Effect.SLOW:
			if not target.has_status(Effect.SLOW):
				value = strength * CONTROL_SCORE_PER_SECOND
				if _keeps_away(target):
					value *= SLOW_CHASE_BONUS
		Effect.WEAKEN:
			if not target.has_status(Effect.WEAKEN):
				value = strength * WEAKEN_SCORE_SCALE
				if target == _focus_target(p.me.state):
					value *= WEAKEN_FOCUS_BONUS
		Effect.KNOCKBACK:
			value = _knockback_value(p, enemy, ability)
	return value


## A knockback cancels a wind-up; a ranged caster also gains room by pushing a melee
## attacker away.
func _knockback_value(
	p: Perception, enemy: Perception.BeastView, ability: AbilityData
) -> float:
	var value := 0.0
	if enemy.winding_up:
		value += KNOCKBACK_INTERRUPT_SCORE
	var enemy_reach := enemy.state.species.basic_attack.reach
	var i_am_ranged := p.me.state.species.basic_attack.reach > RANGED_REACH
	var enemy_is_close := p.distance_to(enemy) <= enemy_reach + ENGAGE_SLACK
	if i_am_ranged and enemy_reach <= RANGED_REACH and enemy_is_close:
		value += ability.effect_magnitude * KNOCKBACK_SCORE_PER_METER
	return value


## Ranged beasts and beasts in a kiting stance try to keep their distance.
func _keeps_away(target: BeastState) -> bool:
	var ranged := target.species.basic_attack.reach > RANGED_REACH
	return ranged or target.stance.id in KITING_STANCES


## The caster's focus target: the trainer's ordered focus, else what it attacks now.
func _focus_target(me: BeastState) -> BeastState:
	var focus := _current_focus(me)
	return focus if focus != null else me.current_target
```

- [ ] **Step 4: Run the tests to verify they pass**

Run: `./scripts/test.ps1 -gselect=test_trainer_brain_effects` (10/10), `-gselect=test_trainer_brain_specials`
(all pass: immobilize / taunt keep their values).

- [ ] **Step 5: Run all tests, lint, commit**

```bash
git add core/ai/trainer_brain.gd tests/unit/ai/test_trainer_brain_effects.gd
git commit -m "feat: AI trainer values slow, weaken and knockback"
```

---

### Task 4: Docs, verification, hand-over

- [ ] **Step 1: Spec note**

In `docs/superpowers/specs/2026-12-18-team-building-design.md` §6, below the TrainerBrain list, add:

```
"Winding up" is every beast that is casting (`Perception.BeastView.winding_up`), not only
telegraphed ones. A target "gets away" when it is ranged or in a kiting stance (keep distance,
evasive). The focus target is the trainer's ordered focus, else the beast's current target. Slow
and weaken are worth nothing on a target that already has them. The brain gets `heal_decay`, so it
stops healing once heals have faded.
```

- [ ] **Step 2: Full verification**

Run: `./scripts/test.ps1` (all pass), `./scripts/lint.ps1` (clean), `./scripts/balance.ps1 -Runs 1`
(no data uses the new effects yet: 90 battles, 0 timeouts, results close to the last run).

- [ ] **Step 3: Tick item 3 in TODO.md and commit**

```bash
git add docs/superpowers/specs/2026-12-18-team-building-design.md TODO.md
git commit -m "docs: note trainer effect rules and tick trainer effects"
```

- [ ] **Step 4: Stop and hand over**

Do not merge. Merge only after the user says so.
