# Starter beasts — design

Status: draft, waiting for user review. Date: 2026-12-22.

## 1. Goal

Five starter beasts that form a balanced pentagon: each one has a type advantage against exactly two
of the others and a disadvantage against the remaining two. They are small, unimposing first stages
that leave room for a later evolution.

**In scope:** species data, new abilities, models, data tests and a balance run for the five starters.

**Out of scope:**

- The start of a new game. Decided so far: the player picks **one** of the five. Screen, save format
  and the replacement of today's starter collection get their own design.
- Evolution. The game has no such system yet; §6 only notes models that could serve later stages.
- Weak wild beasts for the early game (§8).

## 2. The pentagon

Order: **Wirrauge → Zweihornwespe → Knisterklotz → Zeterling → Irrwisch → (Wirrauge)**. Each beast beats
the next two in the circle.

| Beast | Creature types | Beats | With |
|---|---|---|---|
| Wirrauge | Aberration | Zweihornwespe / Knisterklotz | Psychic / Acid |
| Zweihornwespe | Insect | Knisterklotz / Zeterling | Acid / Piercing |
| Knisterklotz | Construct | Zeterling / Irrwisch | Lightning / Bludgeoning |
| Zeterling | Avian | Irrwisch / Wirrauge | Slashing / Sonic |
| Irrwisch | Fey + Undead | Wirrauge / Zweihornwespe | Radiant / Psychic |

With the live type data, the best affinity attack deals ×1.875 in all ten winning directions and ×1.25
in all ten losing directions. The type matrix does not change. Five single types are not possible
today: Fey alone is not vulnerable to any affinity of Construct, hence Fey + Undead.

**Rule for ability pools:** no starter has an attack in its pool that deals more than ×1.25 to one of the
two beasts that beat it.

## 3. Concepts

| Beast | Look | Role |
|---|---|---|
| Wirrauge | small, curious eye with stubby tentacles | mental attacker at range, slows and weakens |
| Zweihornwespe | young wasp with two little horns, no armour | fast melee attacker |
| Knisterklotz | small lump of metal that throws sparks | sturdy through HP and shield, knocks back |
| Zeterling | scruffy chick that never stops scolding | all-rounder, claws in melee and sound at range |
| Irrwisch | small, flickering ghost light | caster and supporter, heals and curses |

Knisterklotz is `genderless`, like the existing Construct species. The others are not.

## 4. Base values

The target is about 300 points per beast (the six test beasts have 900). Balance matters more than an
equal sum: Knisterklotz gets fewer points because shield and knockback made it too strong.

| Beast | HP | Str | Tou | Pre | Agi | Wil | Res | Spd | Ref | Sum |
|---|---|---|---|---|---|---|---|---|---|---|
| Wirrauge | 28 | 15 | 31 | 37 | 30 | 55 | 43 | 35 | 31 | 305 |
| Zweihornwespe | 30 | 45 | 27 | 25 | 38 | 15 | 25 | 50 | 48 | 303 |
| Knisterklotz | 46 | 36 | 34 | 36 | 18 | 20 | 18 | 22 | 30 | 260 |
| Zeterling | 34 | 40 | 32 | 40 | 34 | 16 | 30 | 40 | 36 | 302 |
| Irrwisch | 35 | 15 | 28 | 40 | 34 | 44 | 44 | 30 | 32 | 302 |

## 5. Abilities

### 5.1 Basic attacks

All are `SINGLE` without wind-up.

| Beast | Damage type | Category | Power | Cooldown | Reach |
|---|---|---|---|---|---|
| Wirrauge | Psychic | MENTAL | 8 | 1.5 s | 7 m |
| Zweihornwespe | Piercing | MELEE | 4.5 | 1.0 s | 2 m |
| Knisterklotz | Lightning | MELEE | 4.5 | 1.5 s | 2.2 m |
| Zeterling | Slashing | MELEE | 7 | 1.2 s | 2 m |
| Irrwisch | Psychic | MENTAL | 7 | 1.5 s | 7 m |

### 5.2 Pools

Seven abilities each; the first four are the default loadout. \* = new.

| Beast | Default loadout | Rest of the pool |
|---|---|---|
| Wirrauge | Acid Drop\*, Abyssal Gaze, Dread Whisper, Fixating Stare\* | Water Jet, Chilling Mist, Rest\* |
| Zweihornwespe | Acid Bite, Dash, Twin Horn Jab\*, Numbing Sting | Acid Drop\*, Buzzing Frenzy\*, Rest\* |
| Knisterklotz | Arc Bolt, Shoulder Charge, Shell Guard, Shock Field | Taunt, Repulsor Pulse, Self-Repair |
| Zeterling | Talon Scratch\*, Sonic Screech, Wing Gust, Shrill Peep\* | Dash, Taunt, Rest\* |
| Irrwisch | Prism Beam, Dread Whisper, Withering Curse, Soothing Glow\* | Chill Touch, Necrotic Dust, Flicker\* |

Existing abilities keep their values, because other species use them.

### 5.3 New abilities

| Ability | Damage type | Category | Shape | Power | CD | Wind-up | Effect |
|---|---|---|---|---|---|---|---|
| Acid Drop | Acid | RANGED | PROJECTILE, 9 m, 14 m/s | 14 | 7 s | 0.3 s | – |
| Twin Horn Jab | Piercing | MELEE | SINGLE, 2.2 m | 14 | 6 s | 0.3 s | – |
| Talon Scratch | Slashing | MELEE | SINGLE, 2.2 m | 15 | 5 s | 0.2 s | – |
| Shrill Peep | Sonic | RANGED | PROJECTILE, 9 m, 18 m/s | 12 | 6 s | 0.3 s | – |
| Fixating Stare | – | – | SINGLE, 7 m | – | 12 s | 0.4 s | Immobilize 2 s |
| Buzzing Frenzy | – | – | SELF | – | 14 s | 0 s | Buff +30 % / 5 s |
| Flicker | – | – | SELF | – | 14 s | 0 s | Shield −40 % / 3 s |
| Soothing Glow | – | – | CIRCLE 5 m around itself | – | 16 s | 0.5 s | Heal 15 % (allies) |
| Rest | – | – | SELF | – | 18 s | 0.5 s | Heal 20 % |

## 6. Models

All come from the Ultimate Monsters pack (Quaternius, CC0) that the game already uses. Every model has
the idle, move, attack and death animations that `BeastActor` looks for.

| Beast | Model | Possible later stage |
|---|---|---|
| Wirrauge | Blob/Alien (one eye, curled horns) | Big/Alien |
| Zweihornwespe | Flying/Armabee (two antennae as horns) | Flying/Armabee_Evolved |
| Knisterklotz | Flying/Alpaking (one eye, stone hat) | Flying/Alpaking_Evolved (used by Funkenwerk) |
| Zeterling | Blob/Pigeon | Flying/Pigeon |
| Irrwisch | Flying/Ghost (dark violet) | Flying/Ghost_Skull (used by Aschmotte) |

The starters stand clearly smaller in the arena than the six test beasts; `model_scale` is set by eye.
New model files are recorded in `assets/LICENSES.md`.

## 7. Files and tests

- Species go to **`data/starters/`**, not `data/species/`. Everything in `data/species/` joins the
  roster at once: random teams, new saves and balance runs. `Roster.load_species(dir)` already takes a
  directory, so no game code changes. The starters move or get connected with the new-game design.
- New abilities go to `data/abilities/`, models to `assets/models/quaternius_ultimate_monsters/`.
- Work happens on `feature/starter-beasts` in its own Git worktree.

Data tests:

- The five species and their abilities pass `DataValidator`; pool size 7, default loadout 4.
- The pentagon holds with the live type data: with its default loadout and basic attack, each starter
  reaches at least ×1.8 against its two victims.
- No pool attack or basic attack deals more than ×1.25 to the two beasts that beat the starter.
- Every starter can damage every starter with its default loadout.

## 8. Balance

The values come from a rough duel simulation (1v1, IVs random, no movement, reach, dodging, slow,
taunt or immobilize; 60 duels per pairing). Share of duels won by the beast with the advantage:

| Pairing | Level 5 | Level 20 | Level 50 | Level 100 |
|---|---|---|---|---|
| Wirrauge > Zweihornwespe | 98 % | 87 % | 67 % | 70 % |
| Wirrauge > Knisterklotz | 42 % | 58 % | 60 % | 50 % |
| Zweihornwespe > Knisterklotz | 98 % | 67 % | 43 % | 55 % |
| Zweihornwespe > Zeterling | 100 % | 98 % | 98 % | 95 % |
| Knisterklotz > Zeterling | 48 % | 52 % | 65 % | 37 % |
| Knisterklotz > Irrwisch | 77 % | 70 % | 72 % | 45 % |
| Zeterling > Irrwisch | 100 % | 100 % | 100 % | 98 % |
| Zeterling > Wirrauge | 65 % | 85 % | 73 % | 73 % |
| Irrwisch > Wirrauge | 100 % | 97 % | 100 % | 98 % |
| Irrwisch > Zweihornwespe | 85 % | 82 % | 75 % | 58 % |

These are starting values. The balance run in the game decides, with levels 5 and 20 as the main
targets: every advantage should win at least 60 % of the 1v1 battles, and no starter should be clearly
best or worst overall.

Known consequences of the low base values:

- **Level 5:** rounding puts almost every stat at 5–7, so types and abilities make the difference.
- **Speed** is measured against a base value of 100. The starters are slow, and at higher levels most of
  them move at the minimum speed. Accepted for first stages.
- **Opponents:** the six test beasts (900 points) clearly outclass a starter of the same level. The early
  game needs wild beasts with similar totals.
