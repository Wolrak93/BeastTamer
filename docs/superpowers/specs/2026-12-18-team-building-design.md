# BeastTamer — Team Building Design (Cycle 2)

Date: 2026-12-18 · Status: approved by user in brainstorming, written spec awaiting review ·
Builds on: `2026-12-17-battle-prototype-design.md` (Cycle 1, released as v0.1)

## 1. Goal

Before a battle, the player picks a team and equips each beast with abilities. The player also picks
the opponent: specific beasts, random ones, or training dummies for practice. Loadouts should be a real
tactical decision. To get there, every beast learns 6 abilities, of which it takes 4 into battle. Four new
effects give the abilities distinct roles.

The following are out of scope for this cycle:
- saving teams between game sessions (Cycle 3, with collecting and training)
- an AI that builds its own team
- abilities that target an ally directly
- summons and ground effects

## 2. Decisions

| Topic | Decision |
|---|---|
| Depth | Team selection and ability loadouts from a pool |
| Slots | 4 equipped (Q/W/E/R) out of a pool of 6 per beast; 18 new abilities |
| Opponent | The player picks the enemy beasts (or "Random" or a training dummy) and the trainer level. Enemy beasts use their default loadout. |
| Screen | One screen: your team on the left, the roster in the middle, the enemy on the right, the loadout panel below |
| New effects | Heal, Slow, Knockback, Weaken |
| Loadout data flow | Each battle uses a copy of the species with `specials` = the chosen loadout. All existing consumers stay unchanged. |
| Training dummy | Selectable creature type, damage meter, never dies, passive |
| Heal limit | Each heal a beast casts is 5 % weaker than its previous one (`heal_decay` = 0.95) |

> Superseded by Combat model v2 (`2026-12-19-combat-model-v2-design.md` §5.3): the pool holds 7 abilities.

## 3. Data and flow

### 3.1 Species, pool and loadout

- `BeastSpeciesData.ability_pool: Array[AbilityData]` holds every ability the species knows (0–6).
- `BeastSpeciesData.specials` keeps its type and meaning for battle code. In data files it is the
  **default loadout**: the enemy always uses it, and the player starts with it pre-selected.
- `DataValidator.validate_species` adds these checks:
  - the pool has at most `MAX_POOL` (6) abilities
  - `specials` has at most `MAX_SPECIALS` (4) abilities
  - every special is in the pool (when the pool is non-empty)
  - no duplicates
- `MAX_POOL` is a constant next to `MAX_SPECIALS`.

### 3.2 Team members and battle setup

- New resource `TeamMember` (`core/battle`):
  - `species: BeastSpeciesData`
  - `loadout: Array[AbilityData]` (empty = the species' default loadout)
  - `random: bool` (the species is drawn when the battle starts)
  - `dummy_type: CreatureTypeData`: the creature type of a training dummy. It is used only when
    `species` is the training dummy (§7).
- `TeamSetup.beasts: Array[BeastSpeciesData]` becomes `TeamSetup.members: Array[TeamMember]`.
  The existing `data/battles/*.tres` files are migrated. `sandbox.tres` becomes `default.tres`,
  the default setup of the battle scene and the team select screen.
- `BattleSetup.get_lineups(roster, rng)` returns, per team, the species copies used in battle
  (`roster` = `Roster.load_species()`, the species random members are drawn from):
  - `species.duplicate()` with `specials` = the member's loadout, or the default loadout if the loadout is empty.
  - Random members are resolved here. The draw is uniform over the roster and excludes species
    already in that team. Training dummies are never drawn.
  - A dummy member's copy gets `creature_types = [dummy_type]`.
- `DataValidator.validate_battle_setup` adds these checks:
  - a chosen loadout has at most 4 abilities (an empty loadout means the default loadout)
  - every loadout ability is in the species pool
  - no duplicate species within a team (random and dummy members excluded)
  - at most one team without a trainer (unchanged)
- `TeamSetup.team_size` is not added. The number of slots on the screen comes from the default setup
  (`data/battles/default.tres`). Team size stays data, never code.

### 3.3 Scenes and session

- `battle/sandbox/actor_sandbox.*` is renamed to `battle/battle_scene.*` and becomes the real battle scene.
- New main scene: `ui/team_select/team_select_screen.tscn`.
- New autoload `GameSession` (`battle/session/game_session.gd`) holds `battle_setup: BattleSetup`:
  - The team select screen writes it before switching to the battle scene.
  - The battle scene reads it. When it is empty, because the battle scene was started directly from
    the editor, it falls back to `data/battles/default.tres`.
  - Returning to the team select screen restores the last selection. Nothing is saved to disk.
- **Restart (Enter)** fights the same battle again, including the beasts drawn for Random slots
  (user decision 2026-12-19). The battle scene fights `BattleSetup.resolved()` (random members
  drawn once) and hands it to `GameSession.replay()`. A new draw happens only via the team select
  screen.
- The result screen gets a second button: **Team select (Esc)**, next to **Restart (Enter)**.
  Esc also works during a battle.

## 4. Team select screen (layout A)

- **Layout:**
  - your team on the left (blue cards)
  - the roster of 6 in the middle (live 3D portraits, name, creature types)
  - the enemy on the right (red cards, trainer dropdown Easy / Normal / Hard)
  - the loadout panel below
  - the FIGHT button at the bottom right
- **Filling slots:**
  - Clicking a slot selects it (white outline). Clicking a roster tile puts that species into the
    selected slot, then the selection moves to the next empty slot.
  - A species can appear only once per team. Mirror matches across the two teams are allowed.
  - Species already used in the selected slot's team are greyed out in the roster.
- **Enemy slot options:** any species, **Random**, or **Training Dummy (type ▾)**. The enemy team is
  either all training dummies (a practice battle) or has none: FIGHT stays disabled with a hint while
  it mixes them, and the validator rejects such a team.
- **Loadout panel:**
  - It shows the 6 pool abilities of the selected own beast. Clicking one equips or unequips it.
  - Slot order Q → R is the order in which abilities were equipped.
  - **Reset to default** restores the default loadout.
- **Info box:** on hover over an ability it shows:
  - name, damage types, shape and reach, power, cooldown, wind-up
  - the effect with its values, including "−5 % per use" for heals
  - the type multiplier against each selected enemy species or dummy type ("×1.5 effective",
    "×0.5 resisted", "immune"); "unknown" for random slots
- **FIGHT:**
  - The button (and Enter) is enabled only when every slot is filled and every own beast has exactly
    4 abilities. If a species has fewer than 4 in its pool, it needs all of them.
  - It writes `GameSession.battle_setup` and changes to the battle scene.

## 5. New effects

All four are additions to `AbilityData.Effect` and are resolved in `core/combat` (`AbilityRules`, `BeastState`).

| Effect | Rule | Values used |
|---|---|---|
| **HEAL** | Instant heal of `effect_magnitude` × the target's max HP, multiplied by `heal_decay^n`, where n is how many heals this caster has cast before in this battle. HP is capped at max HP. A SELF shape heals the caster. A CIRCLE heals the caster and all living allies in the area (it targets its own team instead of enemies). One cast counts as one use, however many beasts it heals. | magnitude (fraction), no duration |
| **SLOW** | Status: move speed × (1 − magnitude) for the duration. Dashes (dodge, DASH ability, knockback) are not affected. Re-applying keeps the longer duration (existing status rule). | magnitude, duration |
| **KNOCKBACK** | Pushes the target `effect_magnitude` meters straight away from the caster, clamped to the arena and done as a short forced dash. If the target is winding up a special, **the wind-up is cancelled** (`AbilityRunner.interrupt`). Pushes even an immobilized target. | magnitude (meters), no duration |
| **WEAKEN** | Status: damage taken × (1 + magnitude) for the duration. Stacks multiplicatively with the stance's damage-taken modifier. | magnitude, duration |

The validator still requires a duration for status effects; HEAL and KNOCKBACK are instant and must
have none. A HEAL ability has no damage types and power 0, and is SELF or a CIRCLE around the caster
(reach 0). Its wind-up registers no dodgeable threat, and the area is centred where the caster stands
when the heal resolves. A knockback by a projectile pushes along the shot's path. New effects are
appended to `AbilityData.Effect` (HEAL 5, SLOW 6, KNOCKBACK 7, WEAKEN 8), because data files store the
number.

**Visuals:**
- Heal: a green flash and a green "+N" number. `DamageNumber` gets a heal style.
- Slow: a bluish ring at the feet.
- Weaken: a violet aura.
- Knockback: the push movement itself.

All visuals reuse the `StatusFx` setup of `BeastActor`.

**`CombatConfig`:** new value `heal_decay = 0.95`, validated to (0, 1) (1 would switch the heal bound off).

**Why heals cannot stall a battle:** one beast's total healing is bounded by
`magnitude / (1 − heal_decay)` × max HP. With 25 % and 0.95 that is 5 × max HP. Any battle with
damage therefore ends.

## 6. AI

- **TrainerBrain** scores the new effects:
  - Heal: the value grows with the missing HP of the caster and, for area heals, of allies inside the
    area. Below a threshold of missing HP the score is 0.
  - Slow: valued like the existing control effects (per second of duration), with a bonus against
    ranged targets and fleeing targets.
  - Knockback: a large bonus when the target is winding up (its threat is active) and the push can
    land in time, i.e. `wind_up_left > reaction_delay + the knockback's own wind_up` (walking and
    projectile flight are not counted); otherwise valued when the caster is ranged and the target
    is in melee distance.
  - Weaken: per second of duration, with a bonus when the target is the team's focus target.
- **BeastBrain** needs no change. Slow acts through the actor's move speed.

"Winding up" is every beast that is casting (`Perception.BeastView.wind_up_left`: seconds until the wind-up
resolves, 0 = not winding up), not only telegraphed
ones. A target "gets away" when it is ranged or in a kiting stance (keep distance, evasive). The focus
target is the trainer's ordered focus, else the beast's current target. Slow and weaken are worth
nothing on a target that already has them. The brain gets `heal_decay`, so it stops healing once heals
have faded.

## 7. Training dummy

- `data/dummy/training_dummy.tres` is a species with the new flag `BeastSpeciesData.training_dummy = true`.
  Its creature type is set per slot (`TeamMember.dummy_type`). Its model is the existing placeholder mesh until a CC0 dummy model is chosen
  (record it in `assets/LICENSES.md` if one is added).
- A dummy's `BeastState`:
  - **Never dies:** when HP would reach 0, it is set back to max HP.
  - **Is passive:** the controller skips its brain, so it does not move, attack or dodge.
- **Battle rules:**
  - If a team consists only of dummies, the battle is a **practice battle**. It never ends on its own,
    shows no result screen, and is left with Esc.
  - A team never mixes dummies with other beasts (validator). `BattleRules` still ignores dummies in
    the win check of a non-practice battle, as a safe default.
- **Damage meter:** a HUD panel shown only in practice battles. It shows the total damage on dummies
  and the damage per second over the last 5 s.
- Dummies never appear in the roster, in Random draws or in the balance run.

## 8. The 18 new abilities (first draft; values are tuned by the balance run)

★ = joins the default loadout (the existing 3 + ★).

| Beast | Ability | Shape | Damage type | Power | CD | Effect |
|---|---|---|---|---|---|---|
| Glutschwinge | Wing Gust | Cone 5 m | Bludgeoning | 8 | 9 s | Knockback 3 m |
| | Thunder Roar ★ | Circle 4 m around itself | Sonic | 12 | 11 s | Weaken +25 % / 5 s |
| | Cauterize | Self | – | – | 16 s | Heal 25 % |
| Felsbrecher | Boulder Toss | Projectile 9 m | Bludgeoning | 14 | 7 s | – |
| | Shoulder Charge | Dash 7 m | Bludgeoning | 12 | 9 s | Knockback 3 m |
| | Rallying Stomp ★ | Circle 5 m around itself | – | – | 15 s | Heal 15 % (allies) |
| Dornranke | Bramble Snare ★ | Circle 2.5 m at target, reach 8 m | Piercing | 8 | 10 s | Slow 40 % / 4 s |
| | Caustic Seed | Projectile 9 m | Acid | 13 | 7 s | – |
| | Sap Mend | Circle 5 m around itself | – | – | 14 s | Heal 20 % (allies) |
| Aschmotte | Withering Curse ★ | Single, 7 m | Necrotic | 6 | 11 s | Weaken +30 % / 5 s |
| | Numbing Sting | Single, melee | Poison | 12 | 7 s | Slow 40 % / 3 s |
| | Chill Touch | Single, melee | Cold | 15 | 6 s | – |
| Gezeitenschlund | Water Jet ★ | Projectile 9 m | Bludgeoning | 12 | 9 s | Knockback 2.5 m |
| | Chilling Mist | Circle 3 m at target, reach 7 m | Cold | 8 | 10 s | Slow 40 % / 4 s |
| | Crushing Pressure | Single, melee | Bludgeoning | 10 | 9 s | Weaken +25 % / 4 s |
| Funkenwerk | Repulsor Pulse ★ | Circle 3 m around itself | Lightning | 8 | 10 s | Knockback 3.5 m |
| | Sonic Screech | Cone 5 m, 60° | Sonic | 12 | 10 s | Slow 30 % / 3 s |
| | Self-Repair | Self | – | – | 16 s | Heal 25 % |

Wind-up times follow the Cycle 1 conventions:
- 0.2–0.5 s for single targets, projectiles and dashes
- 0.6–1.0 s for telegraphed cones and circles

## 9. Balancing

- `./scripts/balance.ps1 -Loadouts default` (the default) works as in Cycle 1. Target: every beast
  wins 40–60 %.
- `./scripts/balance.ps1 -Loadouts random` gives every beast 4 random pool abilities per battle.
  `BalanceStats` reports:
  - per ability: games equipped, **win rate when equipped**, damage and healing per battle
  - healing per beast
  - Target: every ability wins 40–60 % when equipped. This means no must-pick and no never-pick abilities.
- Both modes have to finish with **0 timeouts**. This is the practical check against stalled heal
  battles.
- Results and the tuning history go to `docs/balance.md`.

## 10. Testing

TDD as in Cycle 1.

- **core (unit tests):**
  - the HEAL decay and its bound over many casts
  - SLOW and WEAKEN statuses
  - the knockback point (away from the caster, clamped to the arena)
  - the pool and loadout validation
  - `BattleSetup.get_lineups` (loadout copies, Random resolution, no dummies drawn)
  - `BattleRules` with dummies and practice battles
  - TrainerBrain scores for each new effect
  - `BalanceStats` per-ability statistics
- **battle:**
  - knockback cancels a wind-up and moves the target
  - a slowed beast covers less distance
  - an area heal reaches only allies
  - the dummy never dies and stays still
  - a practice battle does not end
  - a battle with two heal-heavy teams still ends (heal decay)
- **ui:**
  - slot assignment and per-team uniqueness
  - Random and dummy slots
  - equipping and unequipping abilities, and Reset to default
  - the FIGHT enabled state
  - the type-multiplier text in the info box
  - the damage meter
- **flow:** team select → battle → Esc back → the selection is still there. An AI-vs-AI smoke test
  with random loadouts.

## 11. Work breakdown (feature branches, in order)

1. `feature/loadout-data`
   - pool and default loadout in species data, `MAX_POOL`, validator
   - `TeamMember`, `BattleSetup.get_lineups`, migration of the battle setups (`sandbox.tres` → `default.tres`)
   - `GameSession` autoload; sandbox → `battle/battle_scene`
   - Esc and the "Team select" button (pointing to the battle scene until the screen exists)
2. `feature/new-effects`
   - HEAL with decay (and `heal_decay` in config), SLOW, KNOCKBACK, WEAKEN
   - validator changes, area heal targeting allies, knockback interrupt
   - visuals and heal numbers
3. `feature/trainer-effects`: TrainerBrain scoring for the new effects.
4. `feature/new-abilities`: the 18 abilities as data, the pools, the new default loadouts; the
   ability bar shows R.
5. `feature/training-dummy`: dummy species, immortal and passive, practice battles, damage meter.
6. `feature/team-select-screen`: the screen of §4 as the new main scene.
7. `feature/loadout-balancing`
   - random-loadout mode and per-ability and healing stats
   - a balancing pass until both targets of §9 are met with 0 timeouts

Cycle end: a full playtest in `development`, then merge to `master` and tag `v0.2`.
