# BeastTamer — Combat Model v2 Design (Cycle 3, sub-project 1)

Date: 2026-12-19 · Status: approved by user in brainstorming, written spec awaiting review ·
Builds on: `2026-12-17-battle-prototype-design.md` (Cycle 1) and `2026-12-18-team-building-design.md` (Cycle 2)

## 1. Goal

Cycle 3 ("Collecting & training") is split into four sub-projects, each with its own spec, plan and
feature branches. Each one builds on the one before it:

1. **Combat model v2** (this spec): nine stats, attack categories, a level-based stat formula, and a
   reviewed and extended type system.
2. **Individual beasts**: beast instances instead of species copies, a genome from which IVs are
   computed, levels 1–256 with XP, a training focus instead of EVs, and a saved collection.
3. **Breeding**: gene inheritance and recombination, size, colour tone / shininess, and gene defects
   when relatives are bred.
4. **Obtaining beasts**: wild encounters, defeating a wild beast and binding it with seal stones.

This sub-project sets the final shape of the stat and damage formulas, so the game is balanced once
against them. Sub-project 2 later fills in the IV and training values, which this spec keeps at neutral
placeholders.

Out of scope for this sub-project:
- new species (they come with sub-project 4; the 6 existing species are re-typed instead)
- IVs from genes, training, XP, saving (sub-project 2)
- an AI that scores abilities by the target's weakest defence (possible later extra)

## 2. Decisions

| Topic | Decision |
|---|---|
| Stats | Nine: HP, Strength, Toughness, Precision, Agility, Willpower, Resolve, Speed, Reflex |
| Attack category | Own field on each damaging ability (MELEE, RANGED, MENTAL), independent of damage type |
| Category → stats | Melee: Strength vs Toughness · Ranged: Precision vs Agility · Mental: Willpower vs Resolve |
| Speed | Affects move speed and action tempo (cooldowns), the cooldown effect damped to ±20 % |
| Reflex | A full stat; dodge chance compares it with a reference value for the attacker's level |
| Stat formula | Pokémon-like, levels 1–256, base values 1–255; IV and training are neutral placeholders for now |
| Damage and level | A level factor makes same-level fights last equally long at every level; a level lead is strong |
| Battle level | One beast level per team in team select (default 128), stored per team member |
| Type balance | No strict symmetry; only the outliers are fixed |
| Creature types | 10 → 16: new Blaze, Frost, Charged (elements), Avian, Ooze, Fiend |
| Damage types | 12 → 13: new Water |
| Species | No new species; Glutschwinge and Funkenwerk get a second type |
| New abilities | One per species (6), using Mental, Radiant and Psychic; ability pool grows from 6 to 7 |

## 3. Stats

### 3.1 The nine stats

| Stat | Role |
|---|---|
| HP | Hit points |
| Strength | Melee attack |
| Toughness | Melee defence |
| Precision | Ranged attack |
| Agility | Ranged defence |
| Willpower | Mental attack |
| Resolve | Mental defence |
| Speed | Move speed and action tempo |
| Reflex | Chance to dodge telegraphed attacks on its own |

`Stat` is an enum in `core/stats/stat.gd`. As with `DamageType`, new values are appended at the end
only, because data files store them as numbers.

### 3.2 Stat formula

Every species has a **base value of 1–255** for each of the nine stats. For a beast at level `L`
(1–256):

```
Stat = floor((2 · base + IV + training) · L / 256) + 5
HP   = floor((2 · base + IV + training) · L / 256) + L + 10
```

- `IV` ranges from 0 to 31 and `training` from 0 to 63 per stat. Both get real values in sub-project 2.
- In this sub-project every beast uses the placeholders from `StatConfig`: `iv_placeholder = 15` and
  `training_placeholder = 0`.

### 3.3 Reference value

Several rules compare a stat with what an average beast has at a given level:

```
reference(L) = Stat formula with base = StatConfig.reference_base (100), IV = placeholder, training = 0
```

### 3.4 Speed

Speed is judged against the reference for the beast's **own** level, so a high level alone does not
make a beast faster. Only its speed for its level counts:

```
r = speed / reference(L_own)
move_speed (m/s)  = clamp(StatConfig.base_move_speed · r ^ move_exponent, move_min, move_max)
cooldown_factor   = clamp(1 / r ^ cooldown_exponent, cooldown_min (0.8), cooldown_max (1.2))
```

- `cooldown_factor` multiplies every ability cooldown the beast starts, both specials and the
  basic-attack rate. The dodge cooldowns (autonomous and "Dodge now!") are not affected.
  The flat curve keeps Speed from becoming a straight damage-per-second multiplier.
- Initial values are chosen so that today's move speeds (3.2–5.0 m/s) are reproduced by the new base
  values. The stat balancing pass kept them unchanged.
- Dashes keep their fixed length. Slow and other move-speed multipliers still apply on top.

### 3.5 Reflex

```
dodge_chance = clamp(reflex / (reflex + attacker.dodge_reference) · stance.dodge_chance_multiplier,
                     0, MAX_DODGE_CHANCE)
```

- At equal level, average reflex gives about 50 %, the same as today's default `reflex = 0.5`.
- A much stronger attacker is harder to dodge, and a weaker one is easier.
- `dodge_reference` is `reference(L)` of the attacker, precomputed in its `StatBlock`. Every
  telegraphed threat carries it as `source_dodge_reference`, so the brain needs no `StatConfig`.
- `MAX_DODGE_CHANCE` (0.95) and the stance multipliers stay as they are.

## 4. Damage

### 4.1 Formula

```
damage = power · (attack_stat / defence_stat) · level_factor(L_attacker) · type_mult · other_mods
```

- `attack_stat` and `defence_stat` come from the ability's category (§2).
- `type_mult` is unchanged (Cycle 1 spec §2.3).
- `other_mods` (stance, Buff, Shield, Weaken) are unchanged.
- Rounding is unchanged: minimum 1 whenever the raw value is above 0.

### 4.2 Level factor

HP grows roughly linearly with level. The level factor grows the same way, so same-level fights last
equally long at every level:

```
level_factor(L) = StatConfig.damage_scale · reference_hp(L) / 100
```

`reference_hp(L)` is the HP formula with base = `reference_base`. The initial `damage_scale` is
calibrated so that at level 128 the ratio between HP and damage matches today's. For example,
`reference_hp(128) = 245` against today's ~150 HP gives `damage_scale ≈ 0.67`. The stat balancing
pass set it to 0.70 (`docs/balance.md`).

Consequence (accepted): a level lead is strong, as in Pokémon. The attacker has a higher attack stat
and a higher level factor, and the defender has more HP and defence.

### 4.3 Effects that do not use stats

Heal (share of max HP), Shield, Buff, Slow, Knockback, Weaken, Immobilize and Taunt keep their current
rules. Heal now scales with the new, level-based max HP automatically.

## 5. Abilities

### 5.1 Category field

`AbilityData` gets a `Category` enum (MELEE, RANGED, MENTAL) and a `category` field. Every damaging
ability needs one. Non-damaging abilities ignore it.

The `DataValidator` checks:
- a PROJECTILE ability is never MELEE
- a DASH ability is always MELEE

Categories of the existing abilities:

| Category | Abilities |
|---|---|
| MELEE | basic attacks with 2.2 m reach, Acid Bite, Chill Touch, Crushing Pressure, Dash, Flame Blade, Numbing Sting, Rock Smash, Shoulder Charge, Tidal Slam, Tail Slam, Quake |
| RANGED | basic attacks with 7 m reach, Arc Bolt, Boulder Toss, Bramble Snare, Caustic Seed, Chilling Mist, Fire Breath, Frost Wave, Shock Field, Spore Cloud, Thorn Volley, Water Jet, Wing Gust, Repulsor Pulse, Sonic Screech, Necrotic Dust |
| MENTAL | Withering Curse, Thunder Roar |

### 5.2 Water conversion

| Ability | Before | After |
|---|---|---|
| Water Jet | Bludgeoning | Water |
| Tidal Slam | Bludgeoning + Cold | Water + Bludgeoning |
| Gezeitenschlund basic attack | Bludgeoning | Water |

### 5.3 New abilities

`BeastSpeciesData.MAX_POOL` grows from 6 to 7; the new ability is the 7th pool entry of its species.
Default loadouts keep 4 abilities and stay unchanged, except one: Prism Beam replaces Arc Bolt in
Funkenwerk's default loadout. Charged is immune to Lightning, so without it two Funkenwerk could not
damage each other. A data test checks that every species can damage every species with its default
loadout. Power, cooldown and reach start close to comparable existing abilities (see the data files)
and are tuned in the balancing pass. The team select shows the pool of 7 in three rows of flatter
buttons.

| Species | Ability | Category | Damage type | Shape | Effect |
|---|---|---|---|---|---|
| Aschmotte | Dread Whisper | MENTAL | Psychic | SINGLE, ~7 m | Slow (fear) |
| Dornranke | Hypnotic Bloom | MENTAL | Psychic | CONE | Immobilize, short |
| Felsbrecher | Crystal Flash | RANGED | Radiant | CIRCLE around self | – |
| Funkenwerk | Prism Beam | RANGED | Radiant | PROJECTILE | – |
| Gezeitenschlund | Abyssal Gaze | MENTAL | Psychic | SINGLE, ~7 m | Weaken |
| Glutschwinge | Solar Flare | MENTAL | Radiant | CIRCLE around self | – |

## 6. Type system v2

### 6.1 Damage types

`DamageType.Type` gets `WATER` appended at the end (index 12). The existing indices stay unchanged.

Groups for documentation:

| Group | Damage types |
|---|---|
| Physical | Slashing, Piercing, Bludgeoning |
| Elemental | Fire, Cold, Lightning, Acid, Poison, Sonic, Water |
| Supernatural | Necrotic, Radiant, Psychic |

### 6.2 Creature types

The multipliers are unchanged: vulnerable ×1.5, resist ×0.5, immune ×0, affinity ×1.25, clamp 0.25–3.0.

| Creature type | Affinity | Resist | Vulnerable | Immune |
|---|---|---|---|---|
| Beast | Slashing, Piercing | Bludgeoning, Necrotic | Psychic, Poison | – |
| Dragon | Fire, Slashing | Fire, Slashing | Cold, Piercing | – |
| Rock | Bludgeoning, Piercing | Slashing, Poison, Lightning | Bludgeoning, Sonic, Water | – |
| Plant | Poison, Piercing | Bludgeoning, Water, Lightning | Fire, Cold, Necrotic | – |
| Insect | Piercing, Acid | Piercing, Acid | Fire, Psychic | – |
| Aquatic | Water, Cold | Fire, Cold, Water | Lightning, Poison | – |
| Undead | Necrotic, Cold | Necrotic, Cold | Radiant, Bludgeoning, Fire | Poison |
| Fey | Psychic, Radiant | Psychic, Radiant | Necrotic, Poison, Slashing | – |
| Construct | Bludgeoning, Lightning | Piercing, Psychic | Acid, Lightning, Water | Poison |
| Aberration | Psychic, Acid | Psychic, Acid | Radiant, Sonic | – |
| Blaze | Fire, Radiant | Radiant | Water, Cold | Fire |
| Frost | Cold, Piercing | Water | Fire, Bludgeoning | Cold |
| Charged | Lightning, Sonic | Sonic | Water, Acid | Lightning |
| Avian | Slashing, Sonic | Bludgeoning, Cold | Piercing, Lightning, Slashing | – |
| Ooze | Acid, Poison | Slashing, Piercing, Acid | Lightning, Sonic | – |
| Fiend | Fire, Necrotic | Fire, Necrotic | Radiant, Cold | – |

The six new types are: Blaze (fire beings), Frost (ice beings), Charged (electrically charged beings),
Avian (fliers), Ooze (slimes) and Fiend (hellish beings). A "pure" elemental is a beast with a single
element type; a fire dragon is *Dragon + Blaze*.

### 6.3 Outliers fixed

| Problem before | Fix |
|---|---|
| Psychic: resisted by 4, effective against none | Effective against Beast and Insect; resisted by Fey, Construct, Aberration |
| Poison: 3 immunities | Immunities only Undead and Construct; effective against Beast, Aquatic, Fey |
| Rock and Undead too sturdy | Rock loses its Poison immunity and Piercing resistance and gains a Water weakness; Undead loses its Piercing resistance and gains a Fire weakness |
| Insect and Fey too fragile | Each gets an extra resistance |
| Bludgeoning overloaded, Radiant/Psychic unused | Water conversion (§5.2) and new abilities (§5.3) |

### 6.4 Resulting spread

The spread is counted as (vulnerable − resist − 2 · immune) per damage type, and as
(resist + 2 · immune − vulnerable) per creature type:

- Damage types range from −2 to +2. Sonic is strongest (+2), Water and Radiant follow (+1), and Poison
  is weakest (−2), which suits a type that brings side effects.
- Creature types range from −1 to +1. Fey and Avian are slightly fragile, and Aquatic, Undead,
  Construct, Ooze and the three elements are slightly sturdy.

This asymmetry is intended. There is no automated balance test on the matrix. A tally script is part
of the balancing branch.

## 7. Species

### 7.1 Types

| Species | Creature types |
|---|---|
| Aschmotte | Insect + Undead (unchanged) |
| Dornranke | Plant (unchanged) |
| Felsbrecher | Rock (unchanged) |
| Funkenwerk | **Construct + Charged** |
| Gezeitenschlund | Aquatic (unchanged) |
| Glutschwinge | **Dragon + Blaze** |

### 7.2 Base values

All species have the same base total (900, so 100 per stat on average). The first values were derived
from the Cycle 2 stats and each species' role. The values below are the result of the stat balancing
pass (`docs/balance.md`), which only moved points between the stats of a species.

| Species | HP | Str | Tou | Pre | Agi | Wil | Res | Spd | Ref |
|---|---|---|---|---|---|---|---|---|---|
| Felsbrecher | 130 | 130 | 140 | 80 | 120 | 60 | 120 | 60 | 60 |
| Glutschwinge | 80 | 135 | 125 | 85 | 120 | 110 | 70 | 115 | 60 |
| Gezeitenschlund | 105 | 110 | 120 | 110 | 110 | 90 | 120 | 80 | 55 |
| Dornranke | 130 | 100 | 75 | 100 | 100 | 110 | 115 | 80 | 90 |
| Funkenwerk | 110 | 85 | 100 | 115 | 125 | 80 | 75 | 100 | 110 |
| Aschmotte | 85 | 105 | 75 | 90 | 105 | 120 | 85 | 115 | 120 |
| Training dummy | 100 | 100 | 100 | 100 | 100 | 100 | 100 | 100 | 100 |

The training dummy has Reflex 100 in its data, but it never acts or dodges (Cycle 2 spec §7).

## 8. Architecture

### 8.1 New: `core/stats/` (pure logic, unit-tested)

| Unit | Purpose |
|---|---|
| `Stat` | Enum of the nine stats, plus display names |
| `StatConfig` (Resource, `data/stat_config.tres`) | `reference_base`, `iv_placeholder`, `training_placeholder`, `damage_scale`, `base_move_speed`, `move_exponent`, `move_min`, `move_max`, `cooldown_exponent`, `cooldown_min`, `cooldown_max` |
| `StatFormula` | Static functions: `stat(base, iv, training, level)`, `hp(...)`, `reference_stat(level)` (not `reference`: that name is taken by `RefCounted`), `reference_hp(level)`, `level_factor(level)`, `move_speed(speed, level)`, `cooldown_factor(speed, level)`, `dodge_chance(reflex, attacker_reference)`. `stat`, `hp` and `dodge_chance` need no `StatConfig`; the others take one. |
| `StatBlock` | The nine computed values of one beast, built from species base values, level and config, and the precomputed `level_factor`, `move_speed`, `cooldown_factor`, `dodge_reference` |

### 8.2 Changes to existing code

| Unit | Change |
|---|---|
| `BeastSpeciesData` | Nine base values replace `max_hp`, `attack`, `defense`, `move_speed`, `reflex` |
| `BeastState` | Gets `level` and `stats: StatBlock`; `max_hp` comes from the stat block |
| `AbilityData` | `Category` enum and `category` field |
| `DamageType` | `WATER` appended |
| `DamageCalculator` | Picks the stat pair by category and applies the level factor |
| `AbilityRules`, `CombatRules` | Cooldowns and the basic-attack rate are multiplied by the cooldown factor |
| `BeastActor` | Move speed comes from the Speed stat |
| `BeastBrain` | Dodge chance from Reflex against the threat's `source_dodge_reference` (the caster's `StatBlock.dodge_reference`) |
| `DataValidator` | Category rules (§5.1); base values 1–255; level 1–256; `MAX_POOL` 7 |
| `TeamMember`, `BattleSetup` | `level` per member (1–256; 0 = `StatConfig.default_level`, so battle files need no level). `BattleSetup.get_lineups` returns a `Combatant` (battle copy of the species + level) per beast; `BattleManager` builds its `StatBlock` at that level and takes an optional `StatConfig` |
| Team select | Beast level per team (default 128) in each team's title row, separate from the trainer level. The info box shows the selected beast's nine stats at that level (`BeastInfo`), and hovered abilities show their cooldown scaled by the beast's Speed |
| `AbilityInfo` | Shows the category |
| `data/` | 6 new creature-type files, updated existing ones, new and re-typed abilities, migrated species |

The trainer AI keeps scoring abilities by type multiplier. Its melee/ranged role still comes from the
basic attack's reach.

## 9. Delivery (feature branches)

1. `feature/stat-model`: `Stat`, `StatConfig`, `StatFormula`, `StatBlock`, base values for the 6 species
   and the dummy, stats and level in `BeastState` (every battle beast at `StatConfig.default_level`).
   Until item 2, every hit uses Strength vs Toughness; `move_speed` and `reflex` stay on the species.
2. `feature/attack-categories`: category field, new damage formula, Speed and Reflex effects
3. `feature/type-system-v2`: Water, 6 new creature types, revised matrix, re-typed Glutschwinge and
   Funkenwerk
4. `feature/new-abilities`: 6 new abilities, pool of 7, Water conversion
5. `feature/beast-level-ui`: `TeamMember.level` and the lineup plumbing, level selection and stat
   display in team select
6. `feature/stat-balancing`: balance runs at level 128 and with a level gap (e.g. 128 vs 140), type
   tally script, tuning of base values and `StatConfig`

## 10. Testing

- GUT unit tests for every `core/stats/` unit and for the changed damage, cooldown and dodge rules.
- Validator tests for the category rules, base-value range and level range.
- A data test checks that every species has valid base values and every damaging ability has a category.
- Type-chart tests for the new types and Water.
- Balance runs with `./scripts/balance.ps1` at level 128 and with a level gap. Target: average fight
  length close to today's, and no species with a clearly dominant or hopeless win rate.
