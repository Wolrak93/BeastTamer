# TODO

Workflow: one `feature/<name>` branch per item, branched from `development`. Each item is done when:
code works, GUT tests pass, `./scripts/lint.ps1` is clean, user has tested and approved, branch merged.

# Cycle 2: Team building

Spec: `docs/superpowers/specs/2026-12-18-team-building-design.md`
Plans: `docs/superpowers/plans/` (one per item, written when the item starts)

## 1. `feature/loadout-data`
Plan: `docs/superpowers/plans/2026-12-18-loadout-data.md`
- [x] `BeastSpeciesData.ability_pool` + `MAX_POOL` (6); `specials` = default loadout; validator:
      pool size, empty slots, duplicates, specials must come from the pool
- [x] Pools in `data/species/*.tres` (for now = the 3 existing specials)
- [x] `TeamMember` (species, loadout, random); `TeamSetup.beasts` → `TeamSetup.members`;
      `data/battles/sandbox.tres` → `default.tres`, `ai_vs_ai.tres` migrated
- [x] `BattleSetup.get_lineups(roster, rng)`: species copies with `specials` = loadout,
      random members drawn from the roster (no species twice in a team)
- [x] Validator: loadout ≤ 4, loadout abilities from the pool, no species twice in a team
- [x] `Roster.load_species()` (data/species, sorted by id); balance sim uses it
- [x] `battle/sandbox/actor_sandbox.*` → `battle/battle_scene.*` (`BattleScene`, main scene)
- [x] `GameSession` autoload (`battle/session/game_session.gd`): `battle_setup`; battle scene falls
      back to `data/battles/default.tres`
- [x] Esc + "Team select (Esc)" button on the result screen (target: the battle scene until item 6)

## 2. `feature/new-effects`
- [x] `AbilityData.Effect` HEAL, SLOW, KNOCKBACK, WEAKEN; validator: HEAL/KNOCKBACK need no duration,
      HEAL has no damage types and power 0
- [x] HEAL: fraction of the target's max HP × `heal_decay^n` (n = earlier heals of this caster),
      capped at max HP; SELF heals the caster, CIRCLE heals caster + living allies in the area;
      `CombatConfig.heal_decay = 0.95` validated to (0, 1)
- [x] SLOW status: move speed × (1 − magnitude); dashes unaffected
- [x] WEAKEN status: damage taken × (1 + magnitude), multiplied with the stance modifier
- [x] KNOCKBACK: push away from the caster (clamped to the arena) as a forced dash, interrupts a
      wind-up, works on immobilized targets
- [x] Visuals: green heal flash + "+N" heal number, bluish slow ring, violet weaken aura
- [x] Tests: heal decay and its bound, statuses, knockback point, area heal reaches only allies,
      knockback cancels a wind-up, slowed beast covers less distance ("heal-heavy battle still ends"
      moved to item 4: it needs heal abilities in data)

## 3. `feature/trainer-effects`
- [x] TrainerBrain scores heal (missing HP of caster / allies in the area, threshold),
      slow (per second, bonus vs ranged / fleeing targets), knockback (big bonus vs wind-up,
      ranged caster vs melee target), weaken (per second, bonus on the focus target)
- [x] Tests per effect score

## 4. `feature/new-abilities`
- [x] The 18 abilities of spec §8 as `data/abilities/*.tres` (wind-ups per Cycle 1 conventions)
- [x] Pools of 6 per species; ★ abilities join the default loadouts (4 specials each)
- [x] Ability bar shows the R slot; game data tests: pool size 6, default loadout 4
- [x] Test: a heal-heavy AI-vs-AI battle still ends (moved here from item 2)

## 5. `feature/training-dummy`
Plan: `docs/superpowers/plans/2026-12-19-training-dummy.md`
- [x] `BeastSpeciesData.training_dummy` flag, `data/dummy/training_dummy.tres` (placeholder mesh)
- [x] `TeamMember.dummy_type`; `get_lineups` gives the dummy copy `creature_types = [dummy_type]`;
      random draws and `Roster.load_species()` never include the dummy
- [x] Dummy `BeastState` never dies (HP refills), controller skips its brain (passive)
- [x] `BattleRules`: all-dummy team = practice battle (never ends, no result, Esc leaves);
      otherwise dummies are ignored in the win check
- [x] Damage meter HUD panel in practice battles: total damage + DPS over the last 5 s
- [x] `data/battles/practice.tres` (player vs. a rock and an aquatic dummy) to try it

## 6. `feature/team-select-screen`
Plan: `docs/superpowers/plans/2026-12-19-team-select-screen.md`
- [x] `ui/team_select/team_select_screen.tscn` as main scene (layout A): own team (blue),
      roster with live 3D portraits, enemy (red) + trainer dropdown, loadout panel, FIGHT
- [x] Slot selection, roster click fills the slot and moves on, species once per team (greyed out),
      enemy options Random / Training Dummy (type ▾)
- [x] Loadout panel: equip / unequip in click order (Q → R), Reset to default
- [x] Info box: ability values, effect text ("−5 % per use" for heals), type multiplier against each
      enemy slot ("unknown" for Random)
- [x] FIGHT (+ Enter) only when all slots are filled and every own beast has 4 abilities (or its whole
      pool); writes `GameSession.battle_setup`, opens the battle scene; Esc returns with the
      selection kept; `GameSession` team select target switches to this screen
- [x] Decided (2026-12-19): Restart (Enter) keeps the drawn random beasts
      (`BattleSetup.resolved`, `GameSession.replay`); a new draw only via FIGHT
- [x] Decided (2026-12-19): an enemy team is all training dummies or none (validator + FIGHT
      hint)
- [x] Note: the screen fits the default 1152×648 window with little vertical headroom (645 px
      for the tallest ability info); `test_the_layout_fits_the_default_window` guards it

## 7. `feature/loadout-balancing`
- Plan: `docs/superpowers/plans/2026-12-19-loadout-balancing.md`
- [x] `balance.ps1 -Loadouts default|random`; random mode equips 4 random pool abilities per battle
- [x] `BalanceStats`: per ability games equipped, win rate when equipped, damage / healing per battle;
      healing per beast (`AbilityStats`, `RandomLoadout`; the `healed` signal names the ability)
- [x] Balancing pass (data only), log in `docs/balance.md`. Ended early by user decision (proof of
      concept) after round 5 of 8, without the final -Runs 3 / -Runs 5 check. Default loadouts
      (2 runs): every beast 46–54 %; random loadouts (3 runs): beasts 43–57 %, only Water Jet out
      of band (60.5 %); Funkenwerk and Aschmotte abilities near the 40 % edge
- [x] AI-vs-AI smoke test with random loadouts
- [x] Knockback check: `Perception.BeastView.wind_up_left` replaces `winding_up`; the interrupt bonus
      now counts only when `wind_up_left > reaction_delay + own wind-up`. Interrupt share of
      knockback hits rose from 16 % to 20 % (Water Jet) and 20 % to 25 % (Repulsor Pulse)
- [x] Timeouts fixed: 0 in both modes from round 2 on (Felsbrecher max_hp 195 → 160 and defense
      14 → 12, Dornranke basic attack 7 → 8)
- [x] Starting point after item 4: Felsbrecher 68 %, Gezeitenschlund 61 %, Funkenwerk 46 %,
      Dornranke 43 %, Glutschwinge 40 %, Aschmotte 39 %; avg 28.8 s
- [x] Note: balance runs vary from run to run (Glutschwinge moved 13 points between two rounds with
      no change); compare several runs before drawing conclusions
- [ ] Open: average battle now 23.6 s (default), a bit below the Cycle 1 goal of about 25 s

## Cycle 2 end
- [ ] Full playtest in `development`
- [ ] Merge `development` → `master`, tag `v0.2`

# Cycle 1: Battle prototype (done, released as v0.1)

Spec: `docs/superpowers/specs/2026-12-17-battle-prototype-design.md`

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
