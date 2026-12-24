# BeastTamer — Obtaining Beasts Design (Cycle 3, sub-project 4)

Date: 2026-12-22 · Status: approved by user in brainstorming, written spec awaiting review ·
Builds on: `2026-12-20-individual-beasts-design.md` (Cycle 3.2), `2026-12-22-breeding-design.md` (Cycle 3.3)

## 1. Goal

The player gets new beasts by going into the wild: pick an area, beat the wild beasts there and bind them
with seal stones. Seal stones come from a mage, who sells them for coins, and coins come from beating
trainers. So both kinds of battle have a purpose: trainers pay, the wild gives beasts.

Out of scope for this sub-project:
- a world to walk through, unlocking of areas, quests (Cycle 4)
- new species: they are designed separately and only need an entry in an area (§3.1)
- the start of a new game with one starter beast (its own design)
- other goods, selling beasts, a second currency

## 2. Decisions

| Topic | Decision |
|---|---|
| When to bind | After the victory, in a dialog; never during the battle |
| Success | Always, if the seal stone reaches the level of the beast. One stone per beast |
| Seal stones | Four kinds, each binds up to its own maximum level |
| Supply | Bought from a mage; coins only |
| Coins | Paid by beaten trainers, depending on the enemy's level. Wild beasts pay none |
| Finding wild beasts | Pick an area with its own level range and species; who appears is random |
| Group size | 1 up to the size of the own team (today 1–2); every defeated beast can be bound |
| Level | Follows the average of the own team (−2 to +1), limited to the range of the area |
| Defeat or leaving | Costs nothing, but nothing can be bound |

## 3. Wild encounters

### 3.1 Areas

> Areas and levels: see New game spec §6 (new area Sunny Meadow, other levels for Misty Forest and Tidal Coast).

`WildAreaData` (`data/wild_areas/*.tres`): `id`, `display_name`, `level_min`, `level_max`, `species`. All areas are
open from the start. Every species of an area appears with the same chance.

| Area | Levels | Species |
|---|---|---|
| Misty Forest | 3–20 | Dornranke, Aschmotte |
| Tidal Coast | 15–50 | Gezeitenschlund, Dornranke |
| Old Quarry | 40–90 | Felsbrecher, Funkenwerk |
| Ember Peak | 80–150 | Glutschwinge, Felsbrecher |
| Silent Ruins | 130–256 | Aschmotte, Funkenwerk, Gezeitenschlund |

`DataValidator` rejects an area without species, with a training dummy or a duplicate, or with a level range
outside 1–256.

### 3.2 Rolling an encounter

`WildEncounter.roll(area, own_beasts, ...)` (`core/wild/`, pure logic, seeded) returns the wild beasts:

1. **Number:** with `single_chance` one beast, otherwise as many as the own team has beasts.
2. **Species:** drawn from the area for each beast on its own, so a pair can be of the same species.
3. **Level:** the rounded average level of the own team plus a random whole number from `level_offset_min`
   to `level_offset_max`, drawn for each beast. If there are fewer wild beasts than own ones, the level then
   rises by `outnumbered_bonus` (rounded, at least 1). Last, it is limited to the range of the area.
4. **Beast:** `BeastInstance.create(..., wild = true)`: random genome with possible ailments, random sex, automatic
   training of its level, default loadout.

Pure chance over the whole range of an area would not work: at level 5 a lead of three levels already
decides every battle (`docs/balance.md`, Progression).

`WildConfig` (`data/wild_config.tres`):

| Field | Start value |
|---|---|
| `single_chance` | 0.4 |
| `level_offset_min`, `level_offset_max` | −2, +1 |
| `outnumbered_bonus` | 0.10 |

### 3.3 The battle

- The battle scene stays the same. `BattleSetup` gets `wild_area` (null = no wild battle, not exported).
- Wild beasts have no trainer in the story, but a team without `TrainerProfile` would belong to the player.
  They get their own profile `data/trainers/wild.tres` ("Instinct"): slow decisions, no focus fire, no stance
  management. It is not offered in the team select.
- Wild battles give XP by the same rules as others and no coins.
- **No repeats:** a wild battle is never replayed. "Restart" becomes "New encounter" and rolls new beasts in the
  same area. Otherwise the same beast could be bound twice. This also holds for the Enter key.

## 4. Seal stones

`SealData` (`data/seals/*.tres`): `id` (persisted, never changed), `display_name`, `max_level`, `price`.

| Seal | Binds up to level | Price |
|---|---|---|
| Cracked Seal (`cracked`) | 20 | 100 |
| Plain Seal (`plain`) | 50 | 500 |
| Fine Seal (`fine`) | 100 | 1,500 |
| Royal Seal (`royal`) | 256 | 3,500 |

- A seal fits when its `max_level` is at least the level of the beast.
- The dialog suggests the weakest fitting seal the player owns; a stronger one can be picked.
- `DataValidator` checks ids, prices above 0, and that a higher maximum level never costs less.

**Binding** (`SaveData.seal_beast(beast, seal)`): returns false without a stone or when it does not fit. Otherwise the
stone is used up and the beast joins the collection with a new id. Level, XP, genes, sex, training and loadout
stay; ancestors are unknown. The game is saved after every binding. In code this is called *sealing*, because
"bound" already means a parent with an egg (`SaveData.is_bound`); the player reads "Bind".

## 5. Coins and the mage

`EconomyConfig` (`data/economy_config.tres`):

| Field | Start value |
|---|---|
| `coins_per_level` | 10 |
| `starting_coins` | 0 |
| `starting_seals` | 3 Cracked Seals |

- **Earning:** a won battle against a trainer pays `coins_per_level` × level for each defeated enemy, e.g. 100 coins
  for two enemies at level 5. A defeat, a draw, a practice battle, an AI-vs-AI battle or a battle without a save
  pays nothing. The trainer's difficulty does not change the pay, as with XP.
- **Repeating** a won trainer battle ("Restart") pays again, as it gives XP again today.
- **Buying:** one stone per click while the coins last; the game is saved after every purchase. There is no limit on
  stones or coins.

`Inventory` (`core/items/`) holds coins and the number of stones per kind, and is the only place that changes
them: `earn`, `buy(seal)`, `use(seal)`. Coins and counts never fall below 0.

## 6. Screens

### 6.1 Wild areas (`ui/wild/`)

Reached from the team select with "Wild areas"; "Back (Esc)" returns there.

- **Areas:** one card each with name, level range and the portraits of its species. If the own average is below the
  range, the card warns "Stronger than your team". The battle is still allowed.
- **Own team:** the team of the save with names and levels. It is changed in the team select, which is one step
  back, so there is no second team editor.
- **Stones and coins** the player owns, and "Mage" to buy more.
- "Explore" starts a battle in the picked area. It is disabled while the team is empty.

Leaving a wild battle returns here with the same area picked. The team select keeps its own selection of enemies
(`GameSession.battle_setup`); a wild battle does not overwrite it.

### 6.2 After a wild battle

The result panel shows the XP as today. After a victory it also has the button "Bind" and opens the dialog by
itself: one column per wild beast with portrait, sex, size, colour, IVs and ailments (`BeastSummary`), the
suggested seal with a picker, and "Bind". A bound beast shows "Joined your collection". Without a fitting stone
the column says so and names the kind that is needed. Esc closes the dialog, and a second Esc leaves the battle. The
dialog can be opened again until then.

### 6.3 Mage (`ui/mage/`)

Reached from the wild areas and from the collection; "Back (Esc)" returns to where the player came from. It lists
the four stones with maximum level, price, the number owned and "Buy" (disabled when the coins do not reach),
and shows the coins.

### 6.4 Other changes

- The result panel shows the coins of a won trainer battle ("+100 coins").
- Debug builds: a button in the collection's debug tools gives 1,000 coins.

## 7. Saving

### 7.1 Schema version 3

New per save: `coins` (whole number) and `seals` (id → count). Beasts and eggs do not change.

### 7.2 Old saves

Version 1 and 2 saves get `starting_coins` and `starting_seals`, like a new game. `SaveMigration` goes step by step
(1 → 2 → 3), and `GameSession` writes the upgraded save once, as in Cycle 3.3.

### 7.3 Error handling

| Case | Behaviour |
|---|---|
| `coins` missing, negative or not a number | 0, with a warning |
| `seals` missing or not a dictionary | No stones, with a warning |
| Count negative or not a number | 0, with a warning |
| Unknown seal id (e.g. from a newer build) | Kept and written back unchanged, not shown |

## 8. Delivery (feature branches)

1. `feature/seals-and-coins`: `SealData`, `EconomyConfig`, `Inventory`, schema version 3 with migration, coins for won
   trainer battles in the result panel
2. `feature/mage`: mage screen, button in the collection, debug coins
3. `feature/wild-encounters`: `WildAreaData`, `WildConfig`, `WildEncounter`, wild areas screen, wild battles without
   replay, navigation
4. `feature/binding`: `SaveData.seal_beast`, dialog after a wild battle
5. `feature/wild-balancing`: balance runs for encounters (two against one with `outnumbered_bonus`, pairs with the
   wild profile) and a check of the prices against the pay per battle; results in `docs/balance.md`

New species come from their own design and are entered into the areas when they are ready.

## 9. Testing

GUT unit tests for every new `core/` unit, in particular:

- **Encounters:** number for own teams of 1, 2 and 3 beasts, level offset, bonus when outnumbered, limits of the
  area, only species of the area, same seed gives the same encounter, own beasts are never changed.
- **Seals:** a stone at exactly its maximum level, one level above it, no stone, weakest fitting suggestion.
- **Sealing:** new id, unknown ancestors, everything else kept, stone used up exactly once, a second binding of the
  same beast fails.
- **Inventory:** buying with exactly enough and one coin too few, never below 0.
- **Coins:** win, defeat, draw, practice, wild battle, no save.
- **Saving:** lossless round trip, versions 1 and 2 with the starting stones, every case of §7.3.
- **Data:** all areas and seals pass `DataValidator`; every level from 1 to 256 has a fitting seal.
- **Screens:** pick an area, warning, battle, bind, new encounter, return to the areas with the team select's enemies
  unchanged, buy, autosave.
