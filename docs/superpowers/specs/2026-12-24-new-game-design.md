# New game and early area — design

Status: approved, implemented; values after four rounds of balancing. Date: 2026-12-24.

## 1. Goal

A new game starts with **one of the five starters** instead of six strong test beasts, and there is a first
wild area with beasts that a single starter can beat and bind.

**In scope:** starter choice screen, save of a new game, four weak wild species, the area Sunny Meadow and new
level ranges, trainer battles with small and weak teams, tests and balance runs.

**Out of scope:** evolution (its own design, directly afterwards), a story or tutorial, more species for later
areas, prices and pay (`feature/wild-balancing`).

## 2. Decisions

| Question | Decision |
|---|---|
| Starters per new game | The player picks one of five |
| How starters keep up later | Evolution, first step around level 20 |
| First opponents | Four new weak species; starters are not found in the wild |
| First screen of a new game | The wild areas: the first goal is a partner |
| Existing saves | Unchanged, they keep all their beasts |

From level 5 to 20 it takes about 11 won solo battles, or 6 in a team of two (calculated from `XpConfig`
against enemies of the same level). The early area is short.

## 3. New game

### 3.1 Flow

1. "New game" on an empty slot opens the starter choice (`ui/new_game/`). Nothing is saved yet.
2. The player picks a starter, may type a nickname, and confirms with "Start with …".
3. `GameSession` writes the save and opens the wild areas. "Continue" still opens the team select.

"Back (Esc)" returns to the save select and leaves the slot empty. If the save cannot be written, the
screen stays open and says so. A slot that holds a file is never overwritten.

### 3.2 Starter choice screen

- **Left:** the five starters in a circle, in the order of the pentagon, each with portrait, name and types.
- **Selecting one** marks the others with a coloured border and a note: "Loses to Wirrauge" or "Beats Wirrauge". The
  right side lists them as "Strong against" and "Weak against". Colour is never the only sign.
- **Right:** larger portrait, types, a short description, the four default abilities, the nickname field and
  the confirm button. The button is disabled until a starter is picked. No starter is preselected.
- The nickname is optional and follows `NicknameRules`.
- Started from the editor without a slot, the screen shows everything but cannot confirm.

### 3.3 The save

- One starter at `XpConfig.starter_level` (5), created like today's first beasts: random genome and sex
  (Knisterklotz has none), at most one broken allele per gene and therefore no ailments.
- It stands in the first team slot; the other slots are empty.
- Coins and seals come from `EconomyConfig` as today: 0 coins, 3 Cracked Seals.
- The save format does not change.

### 3.4 Code

| Unit | Task |
|---|---|
| `StarterCircle` (`core/collection/`), data in `data/starter_circle.tres` | The five species in circle order; who beats whom (the next two) |
| `BeastSpeciesData.description` | Short English text, filled for the starters and the new species |
| `NewGame.create_save` (`core/collection/`) | Builds the save of §3.3; pure logic |
| `SaveSlots.create` | Takes the chosen species and nickname |
| `GameSession` | Remembers the slot while the choice is open; `new_game` takes species and nickname |

`StarterCollection` (one of each of the six test beasts) stays for scenes started from the editor
without a save, and for tests. It no longer creates real saves.

## 4. Roster

The weak species become normal members of the roster, but stay in their own folders, because data tests and
balance runs treat the strong six as one group.

| Folder | Content |
|---|---|
| `data/species/` | the six test beasts (900 points), unchanged |
| `data/starters/` | the five starters, unchanged |
| `data/early_species/` | the four new species |

`Roster.load_all()` returns all three, sorted by id; `Roster.load_species(dir)` stays. Saves, team select,
battle scene and the debug generator use `load_all()`. **Saves in particular must
know every species, or beasts of an unknown species cannot be loaded.** The enemy roster in the
team select grows from 6 to 15 tiles and has to scroll.

## 5. The four wild species

Values after four rounds of balancing (§8).

### 5.1 Base values

| Species | Type | Role | HP | Str | Tou | Pre | Agi | Wil | Res | Spd | Ref | Sum |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| Streuner | Beast | fast melee attacker | 34 | 32 | 22 | 14 | 34 | 10 | 20 | 46 | 32 | 244 |
| Glibber | Ooze | tough, slows enemies | 56 | 26 | 32 | 40 | 10 | 12 | 30 | 16 | 30 | 252 |
| Hutpilz | Plant | heals and holds enemies | 42 | 10 | 28 | 38 | 14 | 28 | 34 | 18 | 30 | 242 |
| Blitzling | Charged | nimble ranged attacker | 30 | 16 | 22 | 38 | 32 | 20 | 26 | 42 | 28 | 254 |

None is genderless.

### 5.2 Basic attacks

All are `SINGLE` without wind-up.

| Species | Damage type | Category | Power | Cooldown | Reach |
|---|---|---|---|---|---|
| Streuner | Bludgeoning | MELEE | 5 | 1.1 s | 2 m |
| Glibber | Bludgeoning | RANGED | 6 | 1.6 s | 7 m |
| Hutpilz | Piercing | RANGED | 5.5 | 1.5 s | 7 m |
| Blitzling | Sonic | RANGED | 6 | 1.3 s | 7 m |

The types follow from the type chart and the balance runs:

- Glibber and Hutpilz have no Poison basic attack: Knisterklotz and Irrwisch are immune to Poison.
- Glibber hits with its body, not with Acid, which deals ×1.88 to Knisterklotz. Streuner tackles, because Piercing deals
  ×1.88 to Zeterling. Both keep attacks of their own types as abilities.
- Blitzling's is Sonic: Lightning deals ×1.88 to Knisterklotz and Zeterling.

### 5.3 Ability pools

Seven each; the first four are the default loadout, which wild beasts use. \* = new.

| Species | Default loadout | Rest of the pool |
|---|---|---|
| Streuner | Nip\*, Shoulder Charge, Bark\*, Rest | Dash, Scratch\*, Taunt |
| Glibber | Acid Drop, Sticky Goo\*, Jelly Body\*, Rest | Taunt, Acid Bite, Crushing Pressure |
| Hutpilz | Spore Cloud, Hypnotic Bloom, Root Grip, Sap Mend | Caustic Seed, Thorn Volley, Rest |
| Blitzling | Repulsor Pulse, Flicker, Overcharge, Dash | Shrill Peep, Arc Bolt, Shock Field |

### 5.4 New abilities

| Ability | Damage type | Category | Shape | Power | CD | Wind-up | Effect |
|---|---|---|---|---|---|---|---|
| Nip | Piercing | MELEE | SINGLE, 2.2 m | 13 | 5 s | 0.2 s | – |
| Scratch | Slashing | MELEE | SINGLE, 2.2 m | 12 | 5 s | 0.2 s | – |
| Bark | – | – | SINGLE, 7 m | – | 12 s | 0.3 s | Weaken: +20 % damage taken / 4 s |
| Sticky Goo | Poison | RANGED | CIRCLE 2.5 m, 8 m away | 8 | 10 s | 0.8 s | Slow −40 % / 4 s |
| Jelly Body | – | – | SELF | – | 14 s | 0 s | Shield −35 % / 4 s |

Existing abilities keep their values.

### 5.5 Models

From the Ultimate Monsters pack (Quaternius, CC0), recorded in `assets/LICENSES.md`: Dog (Streuner), GreenBlob
(Glibber), Mushnub (Hutpilz), Glub (Blitzling, violet with wings). Like the starters, they stand clearly smaller
than the six test beasts. Each gets a special colour. Except for Dog, the pack has a larger version of
each for a later evolution.

### 5.6 Breeding

| Starter | Can breed with, from the meadow |
|---|---|
| Wirrauge | Glibber |
| Zweihornwespe | Streuner, Hutpilz |
| Irrwisch | Streuner, Hutpilz, Glibber |
| Zeterling, Knisterklotz | nobody yet; partners live in later areas |

Breeding spec §3.2 promised two working pairs in every new game. That promise is dropped, together with its test.

## 6. Wild areas

| Area | Levels before | Levels now | Species |
|---|---|---|---|
| **Sunny Meadow** (new) | – | 1–20 | Streuner, Glibber, Hutpilz, Blitzling |
| Misty Forest | 3–20 | 20–40 | Dornranke, Aschmotte |
| Tidal Coast | 15–50 | 30–60 | Gezeitenschlund, Dornranke |
| Old Quarry, Ember Peak, Silent Ruins | | unchanged | unchanged |

Cracked Seals bind up to level 20 and so cover the whole meadow. Encounter rules do not change; a player with one
beast always meets one wild beast. The area card must fit four portraits, and the sixth card fills
the second row of the grid.

**Known gap until evolution exists:** a starter at level 20 has no fair area after the meadow. In the balance runs
of the starters it won no battle against a 900-point beast at equal level 20. The card's warning
looks only at levels and will not show this.

## 7. Trainer battles

Coins come only from beaten trainers. Two rules of today would lock a new player out of them:

1. **"Fill every slot":** with one starter the own team can never be full, so no trainer battle can start.
2. **Enemies:** the default enemies and "Random" are 900-point beasts, which a starter cannot beat.

### 7.1 Empty slots

- A battle needs at least one beast per side; other slots may stay empty on both sides. Own and enemy team may
  differ in size.
- An occupied enemy slot can be emptied again. An own one too.
- Training dummies: every *filled* enemy slot must be a dummy, or none.
- `GameSession.battle_setup` keeps the empty slots, so the team select shows them again after the battle.
  `BattleSetup.resolved` leaves them out, so the battle never sees them. `DataValidator` accepts empty slots
  but rejects a team without any beast.

XP and coins need no change: both count defeated enemies.

### 7.2 Random enemies

- A random enemy is drawn from species about as strong as an own beast: its base value sum differs by at most
  35 % (`CombatConfig.random_strength_range`). The first random enemy is compared with the first own beast, the
  second with the second, and so on, starting over when the own team is smaller.
- As today, a species is not drawn twice for a team while another one fits. If only used ones fit, it
  may repeat. An own species always fits itself, so the draw is never empty.
- Without a player team (AI against AI) the opposing team is the yardstick. If that is random too, every
  species can be drawn, as today.

Examples: a starter with 302 points meets species from 197 to 407 points, which are the other starters and the
four new ones; a 900-point beast still meets only the six.

### 7.3 Fresh selection

With a save, a fresh team select puts "Random" into as many enemy slots as the own team has beasts, at the own
average level. The fixed enemies of `data/battles/default.tres` remain for scenes started without a save.

## 8. Balance

Goals at levels 5 and 10, AI against AI, random genomes, default loadouts, at least 24 battles per pairing:

- every starter wins at least 60 % of its solo battles against every one of the four species at equal level,
- every starter wins 75–90 % over all four species together.

`scripts/balance.ps1` gets `-Roster early` (the four among themselves) and `-Roster starters-vs-early`.
Results go to `docs/balance.md`.

Only the wild species were tuned, not the starters: the pentagon stays as it is.

Result in % of battles won by the starter, level 5 / level 10, 24 battles per pairing. Bold = goal missed:

| Starter | Streuner | Glibber | Hutpilz | Blitzling | Total |
|---|---|---|---|---|---|
| Wirrauge | 100 / 100 | 100 / 96 | 100 / 100 | 100 / 96 | 100 / 98 |
| Zweihornwespe | 100 / 100 | 100 / 100 | 100 / 100 | 100 / 100 | 100 / 100 |
| Knisterklotz | 75 / **58** | 92 / 75 | 100 / 100 | **0 / 0** | **67 / 58** |
| Zeterling | 75 / 92 | 100 / 100 | 100 / 100 | 79 / **33** | 89 / 81 |
| Irrwisch | 100 / 96 | 100 / 92 | 100 / 100 | 100 / 100 | 100 / 97 |

With real encounter levels (level 5 starter, wild beasts 2 levels below to 1 above, 12 battles per pairing and level):

| Starter | -2 | -1 | 0 | +1 | Mean |
|---|---|---|---|---|---|
| Wirrauge | 100 | 100 | 100 | 65 | 91 |
| Zweihornwespe | 100 | 100 | 100 | 90 | 97 |
| Knisterklotz | 75 | 75 | 58 | 46 | 64 |
| Zeterling | 100 | 100 | 77 | 23 | 75 |
| Irrwisch | 100 | 100 | 100 | 71 | 93 |

Open points:

- **Knisterklotz never beats Blitzling.** Blitzling is immune to its Lightning, which leaves one Bludgeoning attack in the whole
  pool. No values of Blitzling that keep it a real opponent for the others change that. Knisterklotz can win against
  the other three.
- Zeterling against Blitzling and Knisterklotz against Streuner miss the 60 % at level 10.
- Wirrauge, Zweihornwespe and Irrwisch win more often than intended. Stronger wild species would hit the two weaker
  starters first.

## 9. Tests

- **New game:** for each starter one beast, level 5, first team slot, nickname, seals and coins; without ailments for
  many seeds; written and loaded again; a used slot is not overwritten.
- **Circle:** order and "beats the next two" agree with the live type chart.
- **Roster:** `load_all()` has 15 different ids; saves with a beast of each species load without warnings; an
  old save with the six test beasts loads unchanged.
- **Species:** valid, pool of 7, loadout of 4, sum 220–260, model, size; abilities match §5.4; every
  species can damage every species of the roster with its default loadout.
- **Areas:** the table in §6.
- **Trainer battles:** 1 against 1, 1 against 2 and 2 against 1 start and end; no beast on one side is refused;
  empty slots return after the battle; random draws for weak, strong and mixed teams with many seeds.
- **Screens:** pick, change the pick, confirm, go back, failed save; fresh enemies in the team select; scrolling
  roster.

Tests that state today's rules and change with this design: `test_wild_areas.gd` (list of areas),
`test_wild_screen.gd` ("Level 3–20", area picked by level), `test_wild_battle.gd` and `test_wild_binding.gd` (fight in
Misty Forest at level 10), `test_breeding_rules.gd` (two guaranteed pairs, pairs of the roster),
`test_starter_data.gd` (starters not in the roster), `test_game_data.gd` (list of damaging abilities), the
"Fill every slot" tests of the team select, and tests that create a new game with six beasts.

The older specs get a note where this design replaces them: Individual beasts §6.6, Breeding §3.2, Obtaining beasts
§3.1, Starter beasts §7.

## 10. Order of work

1. New species, abilities and models; `Roster.load_all()`; balance runs.
2. Areas with new level ranges.
3. Trainer battles with empty slots; random enemies; fresh selection.
4. Starter choice and the new save.

The new save comes last, so the game can be played after every step. Until then a new game still gives the six
test beasts, not all 15 species. All steps happen on `feature/new-game` in its
own Git worktree.
