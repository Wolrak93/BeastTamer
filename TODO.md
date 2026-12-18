# TODO — Cycle 1: Battle prototype

Spec: `docs/superpowers/specs/2026-12-17-battle-prototype-design.md`
Workflow: one `feature/<name>` branch per item, branched from `development`. Each item is done when:
code works, GUT tests pass, `./scripts/lint.ps1` is clean, user has tested and approved, branch merged.

## 1. `feature/type-system`
- [x] `core/types/damage_type.gd` — `DamageType` enum (12 types) + display names
- [x] `core/types/creature_type_data.gd` — Resource: id, display_name, affinities/resistances/vulnerabilities/immunities
- [x] `core/types/type_config.gd` — Resource: vulnerable/resist/immune/affinity multipliers, clamp min/max
- [x] `core/types/type_chart.gd` — `get_multiplier(attack_types, attacker_creature_types, defender_creature_types) -> float`
- [x] `data/creature_types/*.tres` — the 10 creature types from spec §2.2; `data/type_config.tres`
- [x] Tests: single type, dual attack type × dual creature type multiplication, immunity → 0, clamp,
      affinity applied once, neutral = 1.0, all 10 .tres load and match spec table

## 2. `feature/combat-core`
- [x] `AbilityData` Resource (damage types, power, reach, cooldown, wind_up, shape, effect)
- [x] `BeastSpeciesData` Resource (creature types, stats, basic attack, specials ≤ 4)
- [x] `BeastState` (HP, alive, cooldowns, status effects, external damage modifiers)
- [x] `CooldownTracker` (start, tick(delta), is_ready, remaining)
- [x] `DamageCalculator` (spec §2.4 incl. dealt/taken modifiers, rounding, min 1 if raw > 0)
- [x] `DataValidator` (spec §5.3 rules, clear error messages)
- [x] Tests for each

## 3. `feature/arena-and-actors`
- [x] Pick + import CC0 models (Quaternius "Ultimate Monsters", glTF), record in `assets/LICENSES.md`
      — 6 models chosen by user; `model_scale` per species, looping idle/move animations
- [x] Arena scene: floor, bounds, lighting, NavigationRegion3D (runtime bake, `navigation_ready`)
- [x] `BeastActor` scene: CharacterBody3D + NavigationAgent3D + model slot (placeholder fallback)
      + AnimationPlayer hookup (idle/walk by name), wraps BeastState
- [x] Arena camera: overview, orbit (`Alt`+drag / arrows), zoom (wheel / up / down)
- [x] Manual check scene `battle/sandbox/actor_sandbox.tscn` (main scene for now): 2v2 wander, click to move

## 4. `feature/beast-ai`
- [x] Perception snapshot struct (positions, HP, threats, telegraphs, cooldowns)
- [x] Stance definitions as data (weights + modifiers per spec §3.1); stance feeds
      `BeastState.set_external_modifiers()` (moved here from combat-core)
- [x] Attach stance + target priority to each beast's runtime state (moved here from combat-core)
- [x] Beast AI: rules → Intent (move_to / attack / dodge / idle; guarding via Protect Partner stance)
      — rule-based BeastBrain instead of a scored utility AI (see spec §5.2)
- [x] Target priority resolution incl. "assist partner"
- [x] Autonomous basic attacks + autonomous dodge (reflex × stance)
- [x] Tests: given snapshot + stance → expected intent (one case per stance at least)

## 5. `feature/abilities`
- [x] Ability execution by shape: single melee, projectile, cone, circle AoE, dash, self
- [x] Telegraph indicators (wind-up, ground decal) for big attacks
- [x] Effects: immobilize, taunt, shield, buff
- [x] Dodge dash with brief invulnerability
- [x] Tests for effect logic in core; manual check of visuals
- [x] Roster specials as data (`data/abilities/`, initial values; balancing in item 10)

## 6. `feature/player-commander`
- [x] Commander interface in `core/orders` (spec §5.2)
- [x] InputMap actions per spec §4
- [x] Beast selection (`1`/`2`/`Tab`), specials `Q`/`W`/`E`/`R` on hovered target
- [x] Right-click: enemy → top target priority, ground → move order
- [x] Stance radial menu (hold middle mouse)
- [x] "Dodge now!" (`Shift`) with cooldown
- [x] Ability bar (selected beast's specials + dodge with cooldowns), selected card highlight, stance on cards

## 7. `feature/focus`
- [x] Focus meter logic in core (drain on unscaled time, recharge, auto-off) + tests
- [x] `Space` tap toggles `Engine.time_scale` 1.0 ↔ 0.3
- [x] Focus gauge above the ability bar, faint screen tint while active; values in `CombatConfig`
      (plus a 0.5 s minimum to switch on, so it cannot flicker at the very end)

## 8. `feature/enemy-commander`
- [x] AI trainer using the Commander interface: picks stances, target priority, fires specials sensibly
- [x] Difficulty knob (reaction delay, decision quality) as data — `data/trainers/{easy,normal,hard}.tres`
- [x] Sandbox: red team led by the trainer; T cycles off / easy / normal / hard (replaces the auto-specials debug mode)

## 9. `feature/battle-flow-hud`
- [x] BattleManager: spawn teams (N per side), start countdown, win/lose detection, restart
- [x] HUD: HP bars, cooldowns per special, active stance, target markers, Focus meter, battle result
- [x] Orders locked during the countdown and after the end; Focus stops at the end

## 10. `feature/roster`
- [x] 6 beasts + their abilities as `.tres` (spec §6), validated by DataValidator
- [x] Battle line-ups as data (`BattleSetup` / `TeamSetup`, `data/battles/`); sandbox reads them, AI-vs-AI watch mode
- [x] Headless AI-vs-AI smoke test (battle completes, no errors) + simple win-rate stats per beast (`scripts/balance.ps1`)
- [x] First balancing pass (`docs/balance.md`)

## Cycle end
- [x] Full playtest + balance pass in `development`
- [x] Merge `development` → `master`, tag `v0.1`
