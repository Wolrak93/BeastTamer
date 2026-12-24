# Project Roadmap

## Goal

Real-time 3D beast battler (Godot 4) where the player acts as a conductor: beasts are never controlled
directly but led through tactical orders and timed special abilities. Combat uses a DnD-style split between
damage types (attacks) and creature types (beasts).

Design specs:
- Cycle 1: `docs/superpowers/specs/2026-12-17-battle-prototype-design.md`
- Cycle 2: `docs/superpowers/specs/2026-12-18-team-building-design.md`
- Cycle 3.1: `docs/superpowers/specs/2026-12-19-combat-model-v2-design.md`
- Cycle 3.2: `docs/superpowers/specs/2026-12-20-individual-beasts-design.md`
- Cycle 3.3: `docs/superpowers/specs/2026-12-22-breeding-design.md`
- Cycle 3.4: `docs/superpowers/specs/2026-12-22-obtaining-beasts-design.md`

## Development Cycles

### Cycle 1 — Battle prototype (2v2 vs AI)

* [x] Type system — damage types, creature types, type chart
* [x] Combat core — ability/species data, beast state, damage calculation, cooldowns, data validation
* [x] Arena & actors — arena scene, CC0 models, beast movement/navigation, camera
* [x] Beast AI — rule-based AI driven by stances and target priority, basic attacks
* [x] Abilities — melee, projectile, telegraphed AoE, dash, buff/taunt/immobilize
* [x] Player commander — input map, selection, specials, right-click orders, radial menu, "Dodge now!"
* [x] Focus slow-motion — meter + time-scale toggle
* [x] Enemy commander — AI trainer using the Commander interface
* [x] Battle flow & HUD — start/end, win condition, HUD
* [x] Roster + balancing sim — 6 beasts as data, headless AI-vs-AI smoke/balance test

### Cycle 2 — Team building (pick teams and loadouts, practice against a dummy)

* [x] Loadout data — ability pools (6) and default loadouts, team members, battle setup copies,
      game session, battle scene, "Team select" exit
* [x] New effects — heal (with per-use decay), slow, knockback, weaken
* [x] Trainer effects — AI trainer scores the new effects
* [x] New abilities — 18 abilities as data, pools of 6, new default loadouts, R slot
* [x] Training dummy — immortal passive dummy with a chosen creature type, practice battles,
      damage meter
* [x] Team select screen — the new main scene: teams, enemy and trainer level, loadouts, FIGHT
* [x] Loadout balancing — random-loadout balance runs, per-ability and healing stats, tuning pass

### Cycle 3 — Collecting & training

Split into four sub-projects, each with its own spec and plan.

#### 3.1 Combat model v2 (spec: `docs/superpowers/specs/2026-12-19-combat-model-v2-design.md`)

* [x] Stat model — nine stats, stat formula (levels 1–256), StatConfig, base values, level per beast
* [x] Attack categories — melee / ranged / mental, new damage formula, Speed and Reflex effects
* [x] Type system v2 — Water damage type, 6 new creature types, revised matrix, re-typed species
* [x] New abilities — 6 new abilities (Mental, Radiant, Psychic), pool of 7, Water conversion;
  Prism Beam replaces Arc Bolt in Funkenwerk's default loadout, so a Funkenwerk mirror match can end
* [x] Beast level UI — level per team and stat display in team select
* [x] Stat balancing — balance runs at level 128 and with a level gap, tuning pass

#### 3.2 Individual beasts (spec: `docs/superpowers/specs/2026-12-20-individual-beasts-design.md`)

* [x] Genome — alleles (active + recessive, 0–8), gene groups, 4 genes per stat, IVs 0–31;
  stat block takes IVs and training
* [x] Beast instance — training focus (1 point per level-up up to level 200, max 63 per stat),
  automatic distribution, collection
* [x] XP & progression — XP curve (levels 1–256, ~400 battles), XP per defeated enemy, level-ups
* [x] Save system — versioned JSON, 3 save slots, save select as main scene, starter collection (level 5)
* [x] Team select from collection — own beasts from the collection, throw-away enemy instances,
  enemy level from the own average
* [x] Battle XP — XP after battle, result panel with level-ups, autosave
* [x] Collection screen — details, focus, rename, release; generator and allele view in debug builds
* [x] Progression balancing — balance runs with random genomes, at level 5 and with a level gap

#### 3.3 Breeding (spec: `docs/superpowers/specs/2026-12-22-breeding-design.md`)

* [x] Inheritance — size and colour genes, sex, breeding groups, inheritance with mutation, kinship,
  save format for sex and ancestry, loading of old saves
* [x] Ailments — a gene with two broken alleles weakens its stat, shown in the collection
* [x] Beast appearance — model size, special colour per species, portrait in the collection
* [x] Eggs — laying and hatching (1 hour real time), bound parents, saving of eggs
* [x] Breeding screen — pick a pair, kinship warning, eggs and hatching
* [x] Breeding balancing — simulated breeding lines, balance runs with ailments

#### 3.4 Obtaining beasts (spec: `docs/superpowers/specs/2026-12-22-obtaining-beasts-design.md`)

* [x] Seals and coins — four kinds of seal stones, coins for beaten trainers, save format
* [x] Mage — screen to buy seal stones
* [x] Wild encounters — areas with level ranges and species, wild battles
* [x] Binding — bind defeated wild beasts after the battle
* [ ] Wild balancing — balance runs for encounters, prices against pay
* [x] Starter species — five small first-stage beasts with a type pentagon in `data/starters/`
  (spec: `docs/superpowers/specs/2026-12-22-starter-beasts-design.md`)
* [x] New game with one of the five starters, first wild area Sunny Meadow with four early species, trainer
  battles with empty slots (spec: `docs/superpowers/specs/2026-12-24-new-game-design.md`)
* [ ] Evolution — starters keep up with stronger species (separate design)
* [ ] New species for the new creature types (separate design)

### Cycle 4 — World / campaign

* [ ] To be defined

## Open Questions

- Final type values (playtest-driven)
- Early level lead: at level 5 one level ahead wins 80 % and three levels win every battle, while a win
  gives 3–4 levels (`docs/balance.md`, 2026-12-22; levers listed there, none applied)
- Knisterklotz never beats a wild Blitzling, which is immune to Lightning (`docs/balance.md`, 2026-12-25)
- Draw / time-limit rule for battles where no side can deal damage (immunities, e.g. an all-Lightning
  loadout against a Charged beast)
- PvP (local/online)?
- Controller support timing
- GitHub remote (deferred by user)
