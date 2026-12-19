# BeastTamer — Battle Prototype Design (Cycle 1)

Date: 2026-12-17 · Status: approved by user · Engine: Godot 4.8 (GDScript)

## 1. Vision

A real-time 3D beast battler. The player collects and trains beasts (later cycles) and lets them fight.
The player is a **conductor**: beasts are never controlled directly. The player shapes their behaviour with
tactical orders and decides *when* special abilities fire. Not a Pokémon clone:

- real-time instead of turn-based,
- tactical orders instead of pure attack selection,
- a DnD-style type system: **damage types** belong to attacks, **creature types** belong to beasts.

Cycle 1 delivers only the **battle prototype**: one arena, a roster of 6 fixed beasts, 2v2 against an AI trainer.
No collecting, training, world, menus beyond the battle.

## 2. Type system

### 2.1 Damage types (attacks only) — 12

> Superseded by Combat model v2 (`2026-12-19-combat-model-v2-design.md` §6.1): 13 damage types, Water appended.

| Group | Damage types |
|---|---|
| Physical | Slashing, Piercing, Bludgeoning |
| Elemental | Fire, Cold, Lightning, Acid, Poison, Sonic |
| Supernatural | Necrotic, Radiant, Psychic |

An attack has **1–2 damage types** (e.g. Flame Blade = Slashing + Fire).

### 2.2 Creature types (beasts only) — 10

> Superseded by Combat model v2 (`2026-12-19-combat-model-v2-design.md` §6.2): 16 creature types and a revised matrix.

A beast has **1–2 creature types**. Each creature type defines, per damage type, one relation:
affinity (attacker side), and resist / vulnerable / immune (defender side).

| Creature type | Affinity | Resist | Vulnerable | Immune |
|---|---|---|---|---|
| Beast | Slashing, Piercing | Psychic | Poison | – |
| Dragon | Fire, Slashing | Fire, Slashing | Cold, Piercing | – |
| Rock | Bludgeoning | Slashing, Piercing, Fire | Bludgeoning, Sonic | Poison |
| Plant | Poison, Piercing | Bludgeoning, Poison | Fire, Slashing | – |
| Insect | Piercing, Acid | Slashing | Bludgeoning, Cold | – |
| Aquatic | Cold, Bludgeoning | Fire, Cold | Lightning | – |
| Undead | Necrotic, Cold | Necrotic, Piercing, Cold | Radiant, Bludgeoning | Poison |
| Fey | Psychic, Radiant | Psychic | Necrotic, Poison | – |
| Construct | Bludgeoning, Lightning | Piercing, Psychic | Acid, Lightning | Poison |
| Aberration | Psychic, Acid | Psychic, Acid | Radiant, Sonic | – |

These values are an initial draft stored in data (`data/creature_types/*.tres`) and tuned during playtesting.

### 2.3 Type multiplier

Configurable constants (`data/type_config.tres`):

| Constant | Default |
|---|---|
| vulnerable | ×1.5 |
| resist | ×0.5 |
| immune | ×0 |
| affinity | ×1.25 |
| clamp min / max | 0.25 / 3.0 |

```
defense_mult = Π_{d ∈ attack.damage_types} Π_{c ∈ defender.creature_types} mod(d, c)
               where mod = vulnerable | resist | immune | 1.0
affinity_mult = affinity if ∃ c ∈ attacker.creature_types, d ∈ attack.damage_types : c has affinity to d
                else 1.0   (applied at most once)
type_mult = 0                                   if defense_mult == 0 (any immunity)
          = clamp(defense_mult × affinity_mult, clamp_min, clamp_max)   otherwise
```

Consequence (accepted): immunity against either damage type of a dual-type attack nullifies the whole attack.

### 2.4 Damage formula

> Superseded by Combat model v2 (`2026-12-19-combat-model-v2-design.md` §4.1): stats are level-based and chosen by attack category.

```
damage = ability.power × (attacker.attack / defender.defense) × type_mult × stance_mult × other_mods
```
`stance_mult` comes from the attacker's stance (dealt) and defender's stance (taken), see §3.1;
`other_mods` are status effects (Buff raises damage dealt, Shield lowers damage taken).
Damage is rounded to the nearest integer, minimum 1 whenever the raw value is above 0.
Immunity, a full shield or a non-damaging ability yield exactly 0.

## 3. Orders

Three layers; all orders go through the **Commander interface** (§5.2).

### 3.1 Stances (persistent, exactly one per beast)

Stances select the beast AI's movement mode and set a few modifiers (values in data, tunable):

| Stance | Behaviour | Modifiers (initial) |
|---|---|---|
| Balanced (default) | mix of everything | — |
| Keep Distance | prefers ranged range, backs off from melee threats | prefers max ability range |
| Seek Melee | closes in on target aggressively | prefers melee range |
| Evasive | attacks less, dodges much more reliably | attack rate −40 %, dodge chance high |
| Reckless | counterpart to Evasive: attacks more and harder, barely dodges | attack rate +30 %, damage dealt +20 %, damage taken +15 %, dodge chance very low |
| Protect Partner | stays near an ally, body-blocks, draws aggro | taunt weight up, stays within leash radius of ally |

### 3.2 Target priority (persistent)

- Ordered list of enemy targets ("first X, then Y"); AI attacks the highest-priority living target,
  unless the stance overrides (e.g. Protect Partner engages whoever attacks the ally).
- Or "assist partner": copy the partner's current target.

### 3.3 Instant orders

- **Special ability 1–4** on a target (cooldown per ability; cooldowns are the *only* ability limiter).
  Specials fire **only** on player order; basic attacks are autonomous.
- **Dodge now!** — forces an immediate dodge (own cooldown, initial 8 s).
- **Move** to a ground position (beast returns to autonomous behaviour on arrival).

### 3.4 Telegraphs and dodging

Big attacks (AoE, cones, heavy hits) show a ground indicator before resolving (wind-up, initial 0.6–1.2 s).
Beasts may dodge autonomously (chance from `reflex` stat × stance factor; autonomous dodge cooldown ~3 s).
A dodge is a short dash with a brief invulnerability window. Both the window (initial 0.35 s) and the
autonomous dodge cooldown live in `data/combat_config.tres` (`CombatConfig`).

Ability shapes (implemented in `AbilityRules` / `AbilityRunner`):
- **SINGLE / PROJECTILE / DASH** need an enemy target within `reach`; the beast walks into reach first.
  A SINGLE hit still lands if the target moved up to 1 m beyond reach during the wind-up.
  Projectiles fly straight at the target's position at release and hit the first enemy on their path.
  A dash runs through its target (up to `reach`) and hits every enemy along the way.
- **CONE**: from the caster towards the target, `area_size` long and `cone_angle` wide.
- **CIRCLE**: radius `area_size` around the target (`reach` > 0) or around the caster (`reach` 0, no target).
- **SELF**: the effect applies to the caster.
- Area attacks (CONE / CIRCLE) with a wind-up show a ground telegraph in the caster's team colour and
  register a threat the beasts' AI can dodge. Areas are fixed when the wind-up starts. No friendly fire.
- Effects apply to everything hit (taunt source = caster); an evading (invulnerable) beast takes neither
  damage nor effect.

## 4. Controls (PC, mouse + keyboard)

All bindings defined as Godot InputMap actions (rebinding/controller later).

| Input | Action |
|---|---|
| `1` / `2`, `Tab`, left-click own beast | select own beast / cycle |
| `Q` `W` `E` `R` | special 1–4 of selected beast; target = enemy under cursor, else current target, else nearest enemy |
| hold middle mouse | stance radial menu for selected beast |
| right-click enemy | set as top target priority |
| right-click ground | move order |
| `Space` (tap) | toggle **Focus** slow-motion on/off |
| `Shift` | Dodge now! (out of an enemy telegraph, else away from the nearest enemy; interrupts own wind-up) |
| camera | arena overview; orbit with `Alt` + mouse drag or arrow keys, zoom with mouse wheel |

### 4.1 Focus slow-motion

- Per-battle meter (initial: full = 6 s of real time, starts full).
- Tap Space: on → `Engine.time_scale = 0.3`; tap again: off. Auto-off when empty.
- Drains on **unscaled** real time while active; recharges slowly while inactive (initial: 1 s per 15 s).
- Switching on needs at least 0.5 s left (no flicker when nearly empty). Values live in `CombatConfig`.

## 5. Architecture

### 5.1 Folder layout

```
res://
├─ core/      pure GDScript (RefCounted / Resource), no scene tree access, fully unit-tested
│  ├─ types/    DamageType (enum), CreatureTypeData (Resource), TypeConfig (Resource), TypeChart
│  ├─ combat/   AbilityData, BeastSpeciesData (Resources), BeastState (runtime HP/cooldowns),
│  │            DamageCalculator, CooldownTracker, DataValidator
│  ├─ orders/   Stance, TargetPriority, Order types, Commander interface
│  └─ ai/       Perception snapshot, BeastBrain (rule-based) → Intent,
│               TrainerBrain + TrainerProfile (AI trainer) → TrainerOrder
├─ battle/    Godot nodes: Arena, BeastActor, projectiles, telegraphs, BattleManager, EnemyCommander
├─ ui/        PlayerCommander, RadialMenu, HUD
├─ data/      species/, abilities/, creature_types/, stances/, trainers/, battles/, type_config.tres
├─ assets/    CC0 models + LICENSES.md
├─ addons/    gut/ (vendored)
└─ tests/     unit/ (core) + battle smoke test (headless AI vs AI)
```

### 5.2 Key components

- **Commander interface** (`core/orders`): `set_stance(beast, stance)`, `set_target_priority(beast, targets)`,
  `use_ability(beast, slot, target)`, `dodge_now(beast)`, `move_to(beast, position)`.
  Implemented by PlayerCommander (input) and EnemyCommander (AI trainer). Enables later PvP and
  headless AI-vs-AI balancing runs.
- **BeastState** (`core/combat`): runtime HP, cooldowns, status effects (immobilized, taunted, shielded,
  buffed) and external damage modifiers (set by the active stance). Stance and target priority are
  attached with the beast AI. Emits no signals itself; BeastActor wraps it and emits signals.
- **BeastBrain** (`core/ai`): runs at a decision tick (~5–10 Hz). Input: a perception snapshot (positions,
  HP, threats, telegraphs, cooldowns) + stance + target priority. Output: an `Intent`
  (idle / move_to / attack / dodge). Pure function of its input (plus a seedable RNG for dodge rolls)
  → unit-testable.
  *Decision (beast-ai):* the brain is **rule-based** — fixed priority rules (dead → dodge threat →
  pick target → guard leash → attack if in reach → reposition into the stance's distance band),
  parameterised by the stance's movement mode (attack range / close in / keep away / guard) —
  instead of a scored utility AI. Easier to reason about and test; can be replaced by a utility
  scorer later behind the same `decide(perception) → Intent` interface if behaviour needs more nuance.
- **BeastAIController** (`battle/ai`): builds each beast's perception from the scene, runs its brain
  at the decision tick and executes the intents on the actors (movement, basic attacks through
  `CombatRules` + DamageCalculator, dodge dashes). Manual move orders pause the brain until arrival.
- **EnemyCommander** (`battle/ai`) + **TrainerBrain** (`core/ai`): the AI trainer. Every
  `decision_interval` the brain gets one perception per own beast and returns `TrainerOrder`s;
  EnemyCommander carries them out through a `Commander` after `reaction_delay` (orders are checked
  again then). Per beast, in order: "Dodge now!" when standing in an enemy telegraph (rolled once per
  telegraph with `dodge_chance`) → stance by role (basic reach > 4 m = ranged) and HP → focus target
  (basic-attack type matchup × (2 − HP fraction), switches only to a clearly better target) → a special
  if not busy (with `special_chance`): every useful option is scored (expected damage on each enemy hit,
  control effects, shield when hurt or attacked, buff when engaged); the best is taken with
  `decision_quality`, else a random useful one. Difficulty = `TrainerProfile` resources in
  `data/trainers/` (easy / normal / hard). Runs in game time, so Focus also slows the trainer.
- **BeastActor** (`battle`): `CharacterBody3D` + `NavigationAgent3D` + model/AnimationPlayer.
  Carries out movement, dashes, facing and animations; shows name + HP. Takes no decisions itself.
- **BattleManager** (`battle`): owns teams (arrays of N actors — team size never hard-coded),
  win condition (one team fully defeated), Focus meter and time scale.
  *Flow:* spawn → countdown (`CombatConfig.battle_countdown`, initial 3 s; beasts and trainers wait,
  player orders are locked) → fight → end when at most one team has living beasts
  (`BattleRules.winner`: team id, or draw if the last beasts fall together) → Focus stops, orders lock,
  result screen (Victory / Defeat / Draw, battle time, restart). The HUD marks the enemy the player's
  selected beast is attacking with a red arrow.

### 5.3 Data model (Resources)

- `CreatureTypeData`: id, display_name, affinities[], resistances[], vulnerabilities[], immunities[] (DamageType lists).
- `AbilityData`: id, display_name, damage_types[1..2] (0 for non-damaging abilities), power, reach, cooldown, wind_up (telegraph),
  area_size, cone_angle, projectile_speed,
  shape (single / projectile / cone / circle / dash / self), effect (none / immobilize / taunt / shield / buff), effect params.
- `BeastSpeciesData`: id, display_name, creature_types[1..2], stats (max_hp, attack, defense, move_speed, reflex)
  — superseded by Combat model v2 §8.2 (nine base values),
  basic_attack: AbilityData, specials[0..4]: AbilityData, model scene.
- `DataValidator` checks on load: 1–2 creature types, 1–2 damage types, cooldown > 0, power ≥ 0, ≤ 4 specials,
  no contradictory relations within one creature type. Fails loudly with a clear message.

### 5.4 Data flow (per beast)

```
Commander (player/AI) → orders → BeastState
decision tick: perception snapshot + BeastState → BeastBrain → Intent (BeastAIController)
BeastActor: Intent / queued instant order → movement + ability → hit
hit → DamageCalculator (TypeChart) → BeastState.hp → signals → HUD / BattleManager
```

## 6. Prototype roster

Data: `data/species/<id>.tres` (stats, basic attack, specials), line-ups in `data/battles/*.tres`
(`BattleSetup`: teams of species + trainer per team; a team without trainer is the player's).
Original names. Each beast: autonomous basic attack + 3 specials on Q/W/E (R slot reserved).
Models chosen from CC0 packs (Quaternius / Kenney) during implementation.

> Superseded for the types by Combat model v2 (`2026-12-19-combat-model-v2-design.md` §7.1): Glutschwinge is Dragon + Blaze, Funkenwerk is Construct + Charged.

| Beast | Types | Role | Specials (damage types) |
|---|---|---|---|
| Glutschwinge | Dragon | bruiser | Flame Blade (Slashing+Fire), Fire Breath cone (Fire, telegraphed), Tail Slam (Bludgeoning) |
| Felsbrecher | Rock | tank | Rock Smash (Bludgeoning), Quake AoE (Bludgeoning+Sonic, telegraphed), Taunt |
| Dornranke | Plant | ranged | Thorn Volley (Piercing, projectile), Spore Cloud (Poison AoE), Root Grip (immobilize) |
| Aschmotte | Insect + Undead | debuffer | Acid Bite (Acid), Necrotic Dust (Necrotic AoE), Dash |
| Gezeitenschlund | Aquatic | bruiser | Frost Wave (Cold), Tidal Slam (Bludgeoning+Cold), Shell Guard |
| Funkenwerk | Construct | ranged | Arc Bolt (Lightning, projectile), Shock Field (Lightning AoE), Overcharge |

## 7. Testing

- GUT unit tests for everything in `core/`: type chart (single/dual types, immunity, clamp, affinity),
  damage formula, cooldowns, data validation, brain decisions for given snapshots per stance.
- Headless smoke test (`tests/battle/test_ai_battle_smoke.gd`): an AI-vs-AI battle with the real roster runs
  to its end without errors.
- Balance run (`./scripts/balance.ps1 [-Runs n] [-Trainer id]`, `tools/balance_sim.gd` + `BalanceStats`):
  every 2v2 line-up of the roster against every disjoint line-up, from both sides, AI trainers on both
  teams, at a fixed frame rate (as fast as the CPU allows). Prints win rate, damage dealt / taken per
  beast, battle durations and damage per ability. Target for Cycle 1: every beast 40–60 % win rate.
  Results and tuning history: `docs/balance.md`.
- Manual playtest per feature branch before merge.
- Commands: `./scripts/test.ps1`, `./scripts/lint.ps1`, `./scripts/balance.ps1`.

## 8. Out of scope for Cycle 1

Collecting, training, progression, team-building menus, world/campaign, PvP, controller support,
custom 3D models, audio beyond placeholders.
