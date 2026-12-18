# Project Roadmap

## Goal

Real-time 3D beast battler (Godot 4) where the player acts as a conductor: beasts are never controlled
directly but led through tactical orders and timed special abilities. Combat uses a DnD-style split between
damage types (attacks) and creature types (beasts).

Design specs:
- Cycle 1: `docs/superpowers/specs/2026-12-17-battle-prototype-design.md`
- Cycle 2: `docs/superpowers/specs/2026-12-18-team-building-design.md`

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
* [ ] New abilities — 18 abilities as data, pools of 6, new default loadouts, R slot
* [ ] Training dummy — immortal passive dummy with a chosen creature type, practice battles,
      damage meter
* [ ] Team select screen — the new main scene: teams, enemy and trainer level, loadouts, FIGHT
* [ ] Loadout balancing — random-loadout balance runs, per-ability and healing stats, tuning pass

### Cycle 3 — Collecting & training

* [ ] Progression, stats, how beasts are obtained

### Cycle 4 — World / campaign

* [ ] To be defined

## Open Questions

- Training system design; how beasts are caught/collected
- Final type values (playtest-driven)
- PvP (local/online)?
- Controller support timing
- GitHub remote (deferred by user)
