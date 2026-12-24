# Balance log

How to measure: `./scripts/balance.ps1 -Runs 3`. This plays every 2v2 line-up of the roster against every
line-up that shares no beast with it, from both sides, which makes 90 match-ups per run. Both teams use
the `normal` AI trainer, so there is no player input. With 180 games per beast, the win rates are
accurate to about ±4 percentage points.

`./scripts/balance.ps1 -Loadouts random -Runs 5` gives every beast 4 random abilities from its pool,
drawn anew for every battle. Besides the beast table it prints a per-ability table:
- Games: battles with the ability equipped. Basic attacks count as equipped by every beast that has them.
- Win %: how often the ability's team won when it was equipped. An ability far above its beast's win
  rate is a must-pick, one far below is a never-pick.
- Dmg/btl and Heal/btl: damage and healing per battle equipped.
- Hits.
- Intr: knockback hits that interrupted a wind-up.

Each pool ability is equipped in about 100 games per 5 runs, so its win rate is accurate to about
±10 points. Every battle that runs out of time prints a `Timeout:` line with the beasts, their HP and
the loadouts.

`-Level n` sets the level of every beast (default `StatConfig.default_level`, 128). `-LevelGap n` puts
team 0 n levels above `-Level`. Every pairing is played from both sides, so every line-up is ahead once
and behind once, and the report line `Level lead` gives the win rate of the team that is ahead.

`-RandomGenomes` gives every beast a random genome and the automatic training of its level (Individual
beasts spec §7.1). Without it every beast uses the placeholders (IV 15, no training). With it, the
report line `IV lead` gives the win rate of the team with the higher IV sum (all nine IVs of both
beasts; battles with equal sums are not counted).

`-Genomes` is the general form (Breeding spec §10 item 6): `random` equals `-RandomGenomes` (never an
ailment), `wild` can have ailments, `perfect` has IV 31 everywhere, and `bred` comes from a breeding line set by
`-Generations`, `-Litter`, `-FreshEvery` and `-Wanted`. Two sources give each team its own, e.g.
`-Genomes bred,random`; every line-up then plays once on each side. `First team` is the win rate of team 0 and
`Health lead` that of the team with fewer defective genes.

`./scripts/breeding.ps1` simulates breeding lines without battles: IVs, defects and stat strength per
generation for nine ways of breeding.

`-Roster starters` plays the five starters instead of the roster. With `-TeamSize 1` the report also has a
table with the win rate of every pairing.

`./scripts/type_tally.ps1` prints the spread of the type matrix (Combat model v2 spec §6.4) and how
many roster abilities deal each damage type.

Target for Cycle 1: every beast wins 40–60 % of its games, and an average battle lasts long enough to
give orders (about 25 s or more).

## 2026-12-18 — first pass (feature/roster)

### Starting point (roster copied unchanged from the sandbox)

| Beast | Win % | Dmg dealt / battle |
|---|---|---|
| Dornranke | 61.7 | 111 |
| Gezeitenschlund | 58.3 | 116 |
| Felsbrecher | 56.7 | 105 |
| Funkenwerk | 56.7 | 113 |
| Aschmotte | 33.3 | 59 |
| Glutschwinge | 33.3 | 54 |

Average battle: 23 s (min 5.7 s). This is from 1 run, so the noise is about ±6 points.

Diagnosis:
- **Glutschwinge.** Three of its five opponents resist its slashing and fire damage (rock, aquatic and
  insect). Its specials Fire Breath (11 per hit) and Tail Slam (7 per hit) were weak.
- **Aschmotte.** It is both insect and undead, so bludgeoning hits it ×2.25. Felsbrecher and
  Gezeitenschlund both deal bludgeoning damage. Necrotic Dust was rarely used.
- **Felsbrecher.** It is the strongest tank. Rock resists slashing, piercing and fire, and is immune
  to poison.
- **Battles were too short** to leave room for tactical orders.

### Changes

| What | Before → after |
|---|---|
| Max HP of every beast | ×1.4 overall, then tuned per beast (see below) |
| Glutschwinge | HP 110 → 165, attack 12 → 13, defense 10 → 12, basic power 8 → 9 |
| Aschmotte | HP 90 → 150, attack 10 → 11, defense 9 → 10, basic power 6 → 7 |
| Dornranke | HP 90 → 135, basic power 6 → 7 |
| Felsbrecher | HP 160 → 195, defense 15 → 14, basic power 9 → 8 |
| Funkenwerk | HP 85 → 120 |
| Gezeitenschlund | HP 125 → 165 |
| Fire Breath | power 14 → 18, cooldown 10 → 9 |
| Tail Slam | power 10 → 14, cooldown 8 → 7 |
| Flame Blade | cooldown 6 → 5 |
| Acid Bite | power 14 → 16 |
| Dash | power 8 → 12 |
| Necrotic Dust | power 12 → 14, wind-up 0.9 → 0.7 |
| Thorn Volley | power 12 → 14 |
| Spore Cloud | power 12 → 15 |
| Rock Smash | power 18 → 16 |
| Tidal Slam | power 17 → 15 |

### Result (3 runs, 270 battles, no timeouts)

| Beast | Win % | Dmg dealt / battle | Dmg taken / battle |
|---|---|---|---|
| Dornranke | 55.6 | 140 | 102 |
| Gezeitenschlund | 53.3 | 149 | 152 |
| Felsbrecher | 52.8 | 131 | 158 |
| Aschmotte | 48.3 | 117 | 134 |
| Funkenwerk | 46.1 | 140 | 107 |
| Glutschwinge | 43.9 | 123 | 147 |

Average battle: 27.3 s (min 8.5 s, max 87.7 s).

### Open points for the playtest

- **These numbers do not include a player.** A player who commands well (focus fire, dodging,
  timed specials) should beat the `normal` trainer.
- **Poison is rarely useful.** Rock, undead and construct are immune to it, so Spore Cloud only
  deals about 10 per hit. If this feels bad in play, the next step is to look at the type values,
  not the power numbers.
- **Taunt and Root Grip deal no damage**, so these stats do not capture what they are worth.

## 2026-12-19 — loadout pass (feature/loadout-balancing)

Targets (Cycle 2 spec §9): beasts 40–60 % with default loadouts, every ability 40–60 % when
equipped with random loadouts, 0 timeouts in both modes.

**The pass was ended early by the user's decision, as a proof of concept.** The final check
(`-Runs 3` default, `-Loadouts random -Runs 5`) was not run. The numbers below come from the tuning
runs (`-Runs 2` default, `-Runs 3` random), so they are noisier than the targets assume.

### Starting point

Measured after Task 6 (knockback timing rule), before any tuning. Default loadouts, 2 runs,
180 battles, 0 timeouts, average battle 27.9 s (min 6.5, max 119.0):

| Beast | Win % | Dmg / battle | Taken / battle | Heal / battle |
|---|---|---|---|---|
| Gezeitenschlund | 67.5 | 176 | 152 | 0 |
| Felsbrecher | 65.0 | 134 | 176 | 62 |
| Glutschwinge | 45.0 | 135 | 152 | 0 |
| Aschmotte | 43.3 | 119 | 133 | 0 |
| Funkenwerk | 40.0 | 139 | 111 | 0 |
| Dornranke | 39.2 | 140 | 120 | 0 |

Random loadouts, 3 runs, 270 battles: Felsbrecher 70.0 %, Gezeitenschlund 63.3 %, Dornranke 47.2 %,
Glutschwinge 41.7 %, Funkenwerk 38.9 %, Aschmotte 36.7 %. 28 of 42 ability rows were out of band:
- **Too high:** every Felsbrecher and Gezeitenschlund ability except Chilling Mist (61–75 %). The top ones were
  Shoulder Charge 75.2, Rallying Stomp 73.5, Taunt 69.9 and Rock Smash 69.4.
- **Too low:** most Aschmotte, Funkenwerk and Glutschwinge abilities (34–40 %). The bottom ones were
  Chill Touch 33.9, Sonic Screech 34.7, Dash 35.0 and Necrotic Dust 35.1.

The per-ability rates mostly mirrored the beast's strength, so the beasts were tuned first.

There were 2 timeouts. Both were the known kiting stalemate: Dornranke (with Sap Mend, 54 and
99/135 HP) against the last Felsbrecher (with Rallying Stomp, 51 and 35/195 HP).

### Changes

Five tuning rounds are kept. Rounds 6–8 were tried and reverted (see below).

| Ability / species | Change |
|---|---|
| Felsbrecher | max HP 195 → 175 (round 1) → 160 (round 3). Its Rallying Stomp heal (15 % of max HP) shrinks with it. |
| Felsbrecher | defense 14 → 12 (round 2). The HP cut alone did not move its win rate; defense was its real edge. |
| Gezeitenschlund | attack 11 → 10 (round 1) |
| Gezeitenschlund | defense 12 → 11 (round 2) |
| Aschmotte | attack 11 → 12 (round 1) |
| Funkenwerk | max HP 120 → 135 (round 2) |
| Dornranke | basic attack power 7 → 8 (round 3). This lifts its default loadout and its damage against a healing Felsbrecher. |
| Glutschwinge | defense 12 → 13 (round 5). It took the most damage of all beasts. |
| Numbing Sting | power 12 → 15, cooldown 7 → 6 (round 4). It was below Aschmotte in every run; rock, construct and undead are immune to poison. |
| Shock Field | power 12 → 14 (round 4), wind-up 1.0 → 0.8 (round 5). It was below Funkenwerk in almost every run; its long telegraph got dodged. |

**Tried and reverted.** These rounds did not beat round 5 when the pass was stopped:
- **Round 6** (Water Jet cooldown 9 → 10, Sonic Screech power 12 → 14): measured worse, with
  Felsbrecher 62.2 % and 12 ability rows out of band in random.
- **Round 7** (Boulder Toss power 14 → 12, Funkenwerk HP 135 → 145): 5 out of band.
- **Round 8** (Boulder Toss cooldown 7 → 8, Shock Field power 14 → 17 and wind-up 0.8 → 0.6): never
  measured.

`heal_decay` (0.95), the heal magnitudes and the default loadouts are unchanged.

### Result (round 5: default 2 runs, 180 battles; random 3 runs, 270 battles)

Default loadouts:

| Beast | Win % | Dmg / battle | Taken / battle | Heal / battle |
|---|---|---|---|---|
| Gezeitenschlund | 54.2 | 153 | 154 | 0 |
| Felsbrecher | 50.8 | 114 | 170 | 45 |
| Aschmotte | 50.8 | 135 | 136 | 0 |
| Funkenwerk | 50.0 | 149 | 114 | 0 |
| Glutschwinge | 48.3 | 140 | 148 | 0 |
| Dornranke | 45.8 | 143 | 112 | 0 |

Random loadouts, beasts:

| Beast | Win % | Dmg / battle | Taken / battle | Heal / battle |
|---|---|---|---|---|
| Felsbrecher | 57.2 | 153 | 155 | 29 |
| Gezeitenschlund | 53.9 | 147 | 160 | 0 |
| Dornranke | 52.2 | 155 | 130 | 25 |
| Glutschwinge | 49.4 | 162 | 164 | 26 |
| Aschmotte | 43.9 | 136 | 139 | 0 |
| Funkenwerk | 43.3 | 145 | 150 | 31 |

Random loadouts, abilities (`*` = outside 40–60 %):

| Ability | Games | Win % | Dmg / battle | Heal / battle | Interrupts |
|---|---|---|---|---|---|
| Water Jet * | 124 | 60.5 | 31.5 | 0.0 | 43 |
| Rock Smash | 115 | 58.3 | 36.5 | 0.0 | 0 |
| Shoulder Charge | 117 | 58.1 | 34.3 | 0.0 | 80 |
| Quake | 121 | 57.9 | 12.9 | 0.0 | 0 |
| Rallying Stomp | 123 | 57.7 | 0.0 | 42.7 | 0 |
| Felsbrecher basic | 180 | 57.2 | 66.3 | 0.0 | 0 |
| Taunt | 114 | 57.0 | 0.0 | 0.0 | 0 |
| Thorn Volley | 106 | 56.6 | 43.8 | 0.0 | 0 |
| Cauterize | 113 | 55.8 | 0.0 | 42.0 | 0 |
| Crushing Pressure | 114 | 55.3 | 22.1 | 0.0 | 0 |
| Boulder Toss | 130 | 54.6 | 44.9 | 0.0 | 0 |
| Sap Mend | 118 | 54.2 | 0.0 | 37.7 | 0 |
| Gezeitenschlund basic | 180 | 53.9 | 82.0 | 0.0 | 0 |
| Frost Wave | 117 | 53.8 | 8.6 | 0.0 | 0 |
| Root Grip | 129 | 52.7 | 0.0 | 0.0 | 0 |
| Dornranke basic | 180 | 52.2 | 91.4 | 0.0 | 0 |
| Caustic Seed | 123 | 52.0 | 40.7 | 0.0 | 0 |
| Tidal Slam | 116 | 51.7 | 29.0 | 0.0 | 0 |
| Fire Breath | 124 | 51.6 | 17.4 | 0.0 | 0 |
| Chilling Mist | 121 | 51.2 | 7.3 | 0.0 | 0 |
| Tail Slam | 133 | 51.1 | 16.7 | 0.0 | 0 |
| Arc Bolt | 122 | 50.8 | 60.5 | 0.0 | 0 |
| Shell Guard | 128 | 50.8 | 0.0 | 0.0 | 0 |
| Spore Cloud | 122 | 50.0 | 7.4 | 0.0 | 0 |
| Glutschwinge basic | 180 | 49.4 | 90.0 | 0.0 | 0 |
| Bramble Snare | 122 | 48.4 | 7.0 | 0.0 | 0 |
| Flame Blade | 114 | 48.2 | 53.1 | 0.0 | 0 |
| Thunder Roar | 130 | 46.9 | 11.7 | 0.0 | 0 |
| Acid Bite | 111 | 45.0 | 37.0 | 0.0 | 0 |
| Chill Touch | 122 | 44.3 | 27.8 | 0.0 | 0 |
| Dash | 111 | 44.1 | 23.3 | 0.0 | 0 |
| Withering Curse | 127 | 44.1 | 10.5 | 0.0 | 0 |
| Aschmotte basic | 180 | 43.9 | 59.6 | 0.0 | 0 |
| Funkenwerk basic | 180 | 43.3 | 85.0 | 0.0 | 0 |
| Necrotic Dust | 121 | 43.0 | 9.8 | 0.0 | 0 |
| Numbing Sting | 128 | 43.0 | 9.6 | 0.0 | 0 |
| Wing Gust | 106 | 42.5 | 9.1 | 0.0 | 19 |
| Repulsor Pulse | 111 | 42.3 | 5.4 | 0.0 | 18 |
| Overcharge | 121 | 42.1 | 0.0 | 0.0 | 0 |
| Self-Repair | 136 | 41.9 | 0.0 | 40.5 | 0 |
| Shock Field | 117 | 41.9 | 13.6 | 0.0 | 0 |
| Sonic Screech | 113 | 40.7 | 10.7 | 0.0 | 0 |

Average battle: 23.6 s (min 9.0, max 69.3) default; 25.0 s (min 7.2, max 86.3) random.
Timeouts: 0 / 0.

The kiting stalemate has not shown up since round 2: there were 0 timeouts in every run of rounds 2–7.
This came from the Felsbrecher HP/defense cuts and the Dornranke basic buff. No heal value or
`heal_decay` was touched. Heals are still worthwhile: Rallying Stomp, Cauterize and Sap Mend are at
or above their beasts' win rates.

Targets met in round 5:
- Beasts with default loadouts: met (45.8–54.2 %).
- 0 timeouts: met in both modes.
- Abilities with random loadouts: missed by 1 (Water Jet 60.5 %).

None of this is confirmed by the final `-Runs 3` / `-Runs 5` check.

### Knockback interrupts

| Ability | Mode | Interrupts / knockback hits |
|---|---|---|
| Water Jet | default | 45 / 225 (20 %) |
| Repulsor Pulse | default | 20 / 80 (25 %) |
| Water Jet | random | 43 / 205 (21 %) |
| Shoulder Charge | random | 80 / 269 (30 %) |
| Wing Gust | random | 19 / 103 (18 %) |
| Repulsor Pulse | random | 18 / 81 (22 %) |

The timing rule of Task 6 makes knockbacks land in time: before it, 16 % (Water Jet) and 20 %
(Repulsor Pulse) of the hits interrupted. Right after it, the shares were 23 % and 37 %, and the
fast Shoulder Charge dash interrupts most often.

### Open points for the playtest

- **Final check not run.** The pass was stopped early. A `-Runs 3` / `-Loadouts random -Runs 5`
  check should confirm the targets before the next balance pass.
- **Out of band in random:** Water Jet 60.5 %. It was at 60 % or above in 5 of 6 tuning runs, about
  5 points over Gezeitenschlund. Next lever: cooldown 9 → 10 (tried in round 6 together with
  Sonic Screech; that round measured worse, but within noise).
- **Close to the lower edge in random:** all Funkenwerk abilities (40.7–43.3 %) and all Aschmotte
  abilities (43.0–45.0 %). Both beasts sit around 43–44 % with random loadouts but about 50 % with
  defaults, so their non-default pool abilities are slightly weaker. Shock Field was 4–9 points under
  Funkenwerk in most runs.
- **Random vs. default gap for Felsbrecher:** about 57 % random vs. about 50 % default. Boulder Toss
  (ranged, bludgeoning) is usually its best pool ability.
- **Noise is large.** Between two rounds with no change to it, Glutschwinge moved 13 points
  (51.7 → 38.9 %) in random 3-run samples. Act only on repeated outliers.
- **Shorter battles.** The average default battle dropped to 23.6 s, below the Cycle 1 goal of about
  25 s. If orders feel rushed, raise HP across the board rather than per beast.
- **No player in these numbers.** Taunt, Root Grip, Shell Guard and Overcharge deal no damage, so
  their value shows only in win rates. Slow and weaken effects need a feel check in play.

## 2026-12-20 — Combat model v2 (feature/stat-balancing)

Plan: `docs/superpowers/plans/2026-12-20-stat-balancing.md`. Decided with the user: the level gap is
only measured, the base total stays 900 per species, at most 5 tuning rounds and a final check.

| Check | Target |
|---|---|
| Level 128, default loadouts | every beast 40–60 % (aim 45–55 %) |
| Level 128, random loadouts | every beast 40–60 %; abilities 40–60 %, acting only on repeated outliers |
| Timeouts | 0 in every mode, including the level-gap and level-sample runs |
| Average battle, level 128 default | 23–28 s |
| Average battle, level 32 and 256 | within ±20 % of the level 128 average |
| Level gap 128 vs 140 | measured and logged only |

### Type tally

`./scripts/type_tally.ps1` matches spec §6.4 exactly:
- Damage types: Sonic +2; Radiant, Water +1; Bludgeoning, Lightning 0; Slashing, Piercing, Fire,
  Cold, Acid, Necrotic, Psychic −1; Poison −2.
- Creature types: Aquatic, Blaze, Charged, Construct, Frost, Ooze, Undead +1; Avian, Fey −1; the rest 0.
- Abilities per damage type (basic attacks and pools): Bludgeoning 9, Lightning 4, Piercing 4, and
  2–3 for every other type. Bludgeoning is still the most common type after the Water conversion.

### Baseline

Runs: default `-Runs 2`, random `-Runs 3`, gap `-Runs 2 -LevelGap 12`, `-Level 32`, `-Level 256`
(one run each). A 2v2 run of 90 match-ups takes about 1.5 minutes.

| Beast | Default 128 | Random 128 | Gap 140/128 | Level 32 | Level 256 |
|---|---|---|---|---|---|
| Dornranke | 57.5 | 69.4 | 57.5 | 63.3 | 63.3 |
| Funkenwerk | 56.7 | 63.3 | 57.5 | 51.7 | 61.7 |
| Felsbrecher | 55.8 | 48.3 | 55.8 | 60.0 | 53.3 |
| Aschmotte | 48.3 | 45.0 | 44.2 | 50.0 | 48.3 |
| Gezeitenschlund | 46.7 | 38.9 | 50.8 | 46.7 | 50.0 |
| Glutschwinge | 35.0 | 30.6 | 34.2 | 28.3 | 23.3 |

| Run | Average battle | Timeouts |
|---|---|---|
| Default 128 | 25.5 s (min 9.9, max 68.8) | 0 |
| Random 128 | 30.3 s (min 9.4, max 120) | 4 |
| Gap 140/128 | 24.9 s | 0 |
| Level 32 | 25.8 s | 0 |
| Level 256 | 27.2 s | 0 |

Level lead (+12 levels): the higher-level team won 139 of 180 (77.2 %).

Abilities out of band in random (3 runs): above 60 % are Caustic Seed 78, Thorn Volley 74, Hypnotic
Bloom 71, Bramble Snare 70, Sap Mend 69, Prism Beam 69, Arc Bolt 67, Self-Repair 66, Root Grip 64,
Sonic Screech 63, Overcharge 62, Shoulder Charge 61 and Spore Cloud 61. They all belong to Dornranke
and Funkenwerk, except Shoulder Charge. Below 40 % are Water Jet 39, Frost Wave 38, Shell Guard 37,
Chilling Mist 35, Solar Flare 32, Tail Slam 31, Fire Breath 29, Thunder Roar 29, Cauterize 28 and Wing
Gust 23. These are all Glutschwinge and Gezeitenschlund abilities. The ability table mostly mirrors
the beasts.

All 4 timeouts end with Funkenwerk against Dornranke: two ranged beasts that resist each other's
basic attack (Plant resists Lightning, Construct resists Piercing), with Sap Mend or Self-Repair
equipped, and in three of them without Prism Beam or Arc Bolt.

Diagnosis:
- **Battle length is on target.** The default 25.5 s is inside 23–28 s. Level 32 (+1 %) and level
  256 (+7 %) are well within ±20 %, so the level factor works as intended. `damage_scale` stays
  0.67.
- **Glutschwinge is far too weak** at every level (23–35 %). Since type system v2 it is Dragon +
  Blaze: Cold hits it ×2.25, Water and Piercing ×1.5. It takes the most damage of all beasts. It is
  a slow melee beast (Speed 90) with weak ranged defence (Agility 95) against the two best ranged
  attackers.
- **Dornranke and Funkenwerk are too strong**, most clearly with random loadouts (69 % and 63 %).
  Both are ranged beasts with high Precision (125, 130).
- **HP base values matter little.** At level 128 a stat is base + 12, but HP is base + 145. 20 base
  points are about 8 % HP but about 18 % of a stat. Moving HP points into other stats is a strong
  buff, and moving points into HP is a mild nerf.
- **The level lead** of 12 levels wins about three in four battles: strong, but not decisive.

Round 1 plan: Glutschwinge moves points from HP, Resolve and Precision into Agility, Speed and
Reflex. Dornranke and Funkenwerk each move 10 Precision into HP.


### Round 1

Changes (base values, order HP / Str / Tou / Pre / Agi / Wil / Res / Spd / Ref):
- Glutschwinge 120/125/110/95/95/115/100/90/50 → 100/125/110/90/115/115/90/100/55
  (HP −20, Pre −5, Res −10 into Agi +20, Spd +10, Ref +5)
- Dornranke Pre 125 → 115, HP 105 → 115
- Funkenwerk Pre 130 → 120, HP 100 → 110

| Beast | Default (2 runs) | Random (3 runs) |
|---|---|---|
| Funkenwerk | 60.8 | 57.2 |
| Dornranke | 59.2 | 60.6 |
| Felsbrecher | 52.5 | 58.9 |
| Gezeitenschlund | 47.5 | 40.0 |
| Aschmotte | 46.7 | 42.2 |
| Glutschwinge | 33.3 | 40.0 |

Battles: default 28.8 s, 0 timeouts; random 30.7 s, 1 timeout (Dornranke against Funkenwerk again).
Random outliers above 60 %: Sap Mend 70, Shoulder Charge 66, Self-Repair 65, Thorn Volley 65, Caustic
Seed 64, Rock Smash 64, Prism Beam 63, Arc Bolt 62, Root Grip 61. Below 40 %: Wing Gust 37, Crushing
Pressure 36, Fire Breath 34, Tail Slam 31, Frost Wave 31.

Result: random loadouts are closer together (40–61 %), but Glutschwinge with its default loadout did
not improve (33 %). Dornranke and Funkenwerk are still near 60 %. The default battle got longer
(28.8 s, just over the target): the two ranged beasts have more HP and less damage now.

Glutschwinge's handicap comes from type system v2. Blaze's Fire immunity is worth nothing in this
roster, because only Glutschwinge deals Fire damage. Its new weaknesses meet many attacks: Cold
(×2.25 with Dragon) from Frost Wave, Chilling Mist and Chill Touch, and Water from Gezeitenschlund's
basic attack, Water Jet and Tidal Slam. The type values stay as they are (playtest-driven), so the
base values have to make up for it.

### Round 2

Changes:
- Glutschwinge 100/125/110/90/115/115/90/100/55 → 80/130/125/90/120/110/80/105/60
  (HP −20, Res −10, Wil −5 into Tou +15, Str/Agi/Spd/Ref +5)
- Dornranke Pre 115 → 110, Str 80 → 85; Funkenwerk Pre 120 → 115, Wil 75 → 80. Strength and
  Willpower are unused by these two beasts' default loadouts, so this is a nerf that does not make
  battles longer.

| Beast | Default (2 runs) | Random (3 runs) |
|---|---|---|
| Dornranke | 62.5 | 58.9 |
| Felsbrecher | 53.3 | 59.4 |
| Gezeitenschlund | 50.0 | 33.3 |
| Aschmotte | 48.3 | 46.1 |
| Funkenwerk | 45.0 | 56.7 |
| Glutschwinge | 40.8 | 42.2 |

Battles: default 27.8 s, 0 timeouts; random 33.9 s, 3 timeouts. In all three, Funkenwerk is left
against a beast that resists Lightning (Felsbrecher, Dornranke) and outheals its damage.
Random outliers above 60 %: Sap Mend 67, Caustic Seed 66, Spore Cloud 64, Rock Smash 63, Rallying Stomp
63, Arc Bolt 63, Shoulder Charge 63, Self-Repair 62. Below 40 %: every Gezeitenschlund ability
(Water Jet 32, Abyssal Gaze 31, Frost Wave 29, Chilling Mist 28 and others), Thunder Roar 39, Solar
Flare 39, Fire Breath 37.

Result: Glutschwinge moved up (41 / 42 %). Funkenwerk dropped 16 points in default after a small nerf;
the random run (57 %) suggests that is mostly noise. Gezeitenschlund is below 40 % with random
loadouts for the third run in a row (39, 40, 33): its pool spreads over all three categories and its
base values sit in HP (135), the stat that matters least. Sap Mend and Self-Repair are above 60 % in
every run and take part in the timeouts.

### Round 3

Changes:
- Gezeitenschlund 135/100/120/100/100/90/120/80/55 → 105/110/120/110/110/90/120/80/55
  (HP −30 into Str, Pre, Agi +10 each)
- Dornranke 115/85/75/110/100/110/125/80/100 → 115/100/75/105/100/110/125/80/90
  (Ref −10, Pre −5 into Str)
- Self-Repair cooldown 16 → 18 s, Sap Mend cooldown 14 → 16 s

| Beast | Default (2 runs) | Random (3 runs) |
|---|---|---|
| Dornranke | 58.3 | 63.9 |
| Felsbrecher | 57.5 | 56.7 |
| Gezeitenschlund | 50.8 | 40.6 |
| Aschmotte | 47.5 | 48.9 |
| Funkenwerk | 45.0 | 52.2 |
| Glutschwinge | 40.8 | 35.6 |

Battles: default 26.4 s, 0 timeouts; random 30.7 s, 2 timeouts.
Random outliers above 60 %: Shoulder Charge 68, Sap Mend 67, Caustic Seed 67, Thorn Volley 66,
Hypnotic Bloom 66, Root Grip 63, Spore Cloud 61, Rock Smash 61. Below 40 %: every Glutschwinge ability
(Wing Gust 28 to Tail Slam 38), Frost Wave 38, Shell Guard 40, Chilling Mist 40.

Result: with default loadouts every beast is in band now (40.8–58.3 %). With random loadouts
Dornranke (64 %) and Glutschwinge (36 %) are still out.

The timeouts follow one pattern. In all 10 random-mode timeouts so far, Funkenwerk had neither Prism
Beam nor Arc Bolt, and in nearly all of them Funkenwerk and Dornranke were the last two. Each resists
the other's basic attack (Plant resists Lightning, Construct resists Piercing). Sap Mend or Self-Repair
then outheals the rest. This is the type stalemate listed under the ROADMAP open questions (draw /
time-limit rule), made worse by heals.

### Round 4

Changes:
- Sap Mend heals 15 % instead of 20 % (above 60 % in every random run, part of the timeouts)
- Dornranke 115/100/75/105/100/110/125/80/90 → 130/100/75/100/100/110/115/80/90
  (Pre −5, Res −10 into HP)
- Glutschwinge basic attack power 9 → 10

| Beast | Default (2 runs) | Random (3 runs) |
|---|---|---|
| Felsbrecher | 57.5 | 61.7 |
| Gezeitenschlund | 55.8 | 38.9 |
| Dornranke | 52.5 | 58.9 |
| Funkenwerk | 51.7 | 54.4 |
| Aschmotte | 43.3 | 46.1 |
| Glutschwinge | 39.2 | 38.9 |

Battles: default 28.9 s, 0 timeouts; random 31.8 s, 1 timeout (Dornranke against Funkenwerk).
Random outliers above 60 %: Root Grip 66, Taunt 65, Crystal Flash 65, Rallying Stomp 64, Shoulder
Charge 64, Thorn Volley 64, Boulder Toss 63, Self-Repair 62, Sap Mend 61, Caustic Seed 61, Prism Beam
61. Below 40 %: Wing Gust 33, Tidal Slam 35, Thunder Roar 35, Abyssal Gaze 37 and other Glutschwinge
and Gezeitenschlund abilities.

Result: Dornranke is back in band in both modes. Default battles are a little over the 28 s target:
the HP moves of rounds 1, 3 and 4 add up. Gezeitenschlund is fine with its default loadout (50–56 %)
but stays near 39 % with random loadouts (5 of 5 runs at or below 41 %). Its non-default pool
abilities are weak.

### Round 5

Changes:
- `StatConfig.damage_scale` 0.67 → 0.70 (battles had grown to 28.9 s)
- Glutschwinge 80/130/125/90/120/110/80/105/60 → 80/135/125/85/120/110/70/115/60
  (Res −10, Pre −5 into Spd +10, Str +5)
- Abyssal Gaze power 9 → 11 (new ability, below 40 % in random runs)

| Beast | Default (2 runs) | Random (3 runs) |
|---|---|---|
| Funkenwerk | 58.3 | 55.0 |
| Felsbrecher | 53.3 | 53.9 |
| Dornranke | 53.3 | 58.9 |
| Glutschwinge | 51.7 | 48.3 |
| Gezeitenschlund | 42.5 | 42.8 |
| Aschmotte | 40.8 | 37.8 |

Battles: default 27.5 s, 0 timeouts; random 30.0 s, 3 timeouts. All three again end with Funkenwerk
against Dornranke.
Random outliers above 60 %: Caustic Seed 63, Sap Mend 61, Shoulder Charge 61, Thorn Volley 60. Below
40 %: most Aschmotte abilities (Necrotic Dust 32 to Acid Bite 39), Frost Wave 37, Wing Gust 39.

Result: every default target is met (40.8–58.3 %, 27.5 s, 0 timeouts). With random loadouts five
beasts are in band. Aschmotte (37.8 %) is below 40 % for the first time; its five earlier random runs
were 42–49 %, so this is not yet a repeated outlier. The random-mode timeouts remain: the Funkenwerk
and Dornranke type stalemate is not fixed by heal and stat tuning.

The user decided (2026-12-20) to accept the remaining random-mode timeouts as a known type stalemate,
part of the ROADMAP open question on a draw / time-limit rule, and to go on to the final check.

### Final check

Runs: default `-Runs 3`, random `-Runs 5`, gap `-Runs 2 -LevelGap 12`, `-Level 32`, `-Level 256`.

| Beast | Default 128 (3) | Random 128 (5) | Gap 140/128 (2) | Level 32 (1) | Level 256 (1) |
|---|---|---|---|---|---|
| Felsbrecher | 57.8 | 56.0 | 53.3 | 58.3 | 56.7 |
| Dornranke | 55.6 | 62.3 | 51.7 | 50.0 | 53.3 |
| Funkenwerk | 51.7 | 51.0 | 49.2 | 48.3 | 50.0 |
| Gezeitenschlund | 48.9 | 40.7 | 53.3 | 46.7 | 56.7 |
| Glutschwinge | 43.9 | 46.0 | 46.7 | 46.7 | 48.3 |
| Aschmotte | 42.2 | 44.0 | 45.8 | 50.0 | 35.0 |

| Run | Average battle | Timeouts |
|---|---|---|
| Default 128 | 27.3 s (min 8.9, max 63.1) | 0 |
| Random 128 | 29.3 s (min 10.0, max 118.0) | 0 |
| Gap 140/128 | 24.5 s | 0 |
| Level 32 | 27.6 s (+1 % against level 128) | 0 |
| Level 256 | 26.4 s (−3 %) | 0 |

Level lead (+12 levels): the higher-level team won 145 of 180 (80.6 %; baseline 77.2 %).

Random outliers above 60 %: Caustic Seed 69, Sap Mend 67, Root Grip 64, Thorn Volley 64, Shoulder
Charge 62, Hypnotic Bloom 61, Spore Cloud 61. Below 40 %: Water Jet 39.9, Frost Wave 39, Chilling Mist
39, Shell Guard 38.

| Target | Result |
|---|---|
| Level 128 default: every beast 40–60 % | met (42.2–57.8 %) |
| Level 128 random: every beast 40–60 % | missed by Dornranke (62.3 %); the other five are 40.7–56.0 % |
| Abilities 40–60 % in random | missed: 7 Dornranke / Felsbrecher abilities above, 4 Gezeitenschlund abilities just below |
| 0 timeouts | met in this check; random runs during tuning had 1–3 per 270 battles (accepted, see above) |
| Average battle 23–28 s at level 128 | met (27.3 s) |
| Level 32 and 256 within ±20 % | met (+1 %, −3 %) |
| Level gap measured | 80.6 % for the team 12 levels ahead |

Compared with the baseline: Glutschwinge rose from 35 to 44 % (default) and from 31 to 46 % (random).
Dornranke fell from 69 to 62 % in random. Every beast is in band with default loadouts.

Tuned values (base values HP / Str / Tou / Pre / Agi / Wil / Res / Spd / Ref, all 900 in total):

| Species | Before | After |
|---|---|---|
| Felsbrecher | 130/130/140/80/120/60/120/60/60 | unchanged |
| Glutschwinge | 120/125/110/95/95/115/100/90/50 | 80/135/125/85/120/110/70/115/60 |
| Gezeitenschlund | 135/100/120/100/100/90/120/80/55 | 105/110/120/110/110/90/120/80/55 |
| Dornranke | 105/80/75/125/100/110/125/80/100 | 130/100/75/100/100/110/115/80/90 |
| Funkenwerk | 100/85/100/130/125/75/75/100/110 | 110/85/100/115/125/80/75/100/110 |
| Aschmotte | 85/105/75/90/105/120/85/115/120 | unchanged |

Other values: `damage_scale` 0.67 → 0.70; Glutschwinge basic attack power 9 → 10; Abyssal Gaze power
9 → 11; Sap Mend cooldown 14 → 16 s and heal 20 → 15 %; Self-Repair cooldown 16 → 18 s.

### Open points for the playtest

- **Dornranke with random loadouts** stays just above 60 % (62.3 % in 5 runs). Its whole pool is
  strong (Caustic Seed 69 %, Sap Mend 67 %, Root Grip 64 %), while its default loadout is in band
  (55.6 %). Next lever: Caustic Seed power or cooldown, or a further Sap Mend cut.
- **Gezeitenschlund's non-default pool** (Water Jet, Frost Wave, Chilling Mist, Shell Guard) sits just
  below 40 % in random runs.
- **Aschmotte at level 256** was 35 % in a single run (noise ±9 points). At levels 32 and 128 it is
  42–50 %. Recheck with more runs before acting.
- **Type stalemate Funkenwerk vs Dornranke**: about 1 % of random-loadout battles time out when
  Funkenwerk has neither Prism Beam nor Arc Bolt (ROADMAP open question: draw / time-limit rule).
- **HP base values are cheap.** At level 128 a stat is base + 12, but HP is base + 145, so 20 base
  points are about 8 % HP but about 18 % of a stat. The tuning used this: points moved out of HP buff
  a beast, points moved into HP nerf it mildly. Sub-project 2 (IVs, training) should keep it in mind;
  a different HP formula would change every tuned value here.
- **A level lead is strong**: +12 levels wins about 4 of 5 battles. Whether that feels right needs a
  playtest in team select (for example 128 against 140).
- **No player in these numbers**: Speed (move speed, cooldowns) and Reflex (dodging) only show in
  win rates here; their feel needs a playtest.

## 2026-12-22 — Progression (feature/progression-balancing)

Plan: `docs/superpowers/plans/2026-12-21-progression-balancing.md`. Decided with the user: this pass
measures and logs only, nothing is tuned. All runs use default loadouts and the `normal` trainer.

| # | Run | Runs |
|---|---|---|
| 1 | Level 5, placeholders | 3 |
| 2 | Level 5, random genomes | 3 |
| 3 | Level 8 vs 5, random genomes | 2 |
| 4 | Level 15 vs 5, random genomes | 2 |
| 5 | Level 128, random genomes | 3 |
| 6 | Level 140 vs 128, random genomes | 2 |
| 7 | Level 6 vs 5 and 7 vs 5, random genomes (added after run 3) | 2 each |

"Random genomes" always includes the automatic training of the level. The comparison column "128
placeholders" is the final check of 2026-12-20.

### Stats at level 5

Computed from the stat formula, over all six species and without training:

| | Level 5 | Level 128 |
|---|---|---|
| Lowest and highest stat (without HP) | 7–11 | 65–160 |
| HP | 18–20 | 218–283 |
| Every IV 31 instead of 0 | +0 or +1 per stat, +0 HP | +15 per stat, +15 HP |
| Automatic training | 4 points: +0 or +1 in one stat | 127 points: about +31 in each of two stats |

### Win rates

Win % per beast. Runs with a level gap are left out for level 5: the team ahead won every battle of
runs 3 and 4, so every beast has exactly 50 % there.

| Beast | 5 placeholders | 5 genomes | 128 placeholders | 128 genomes | 140 vs 128 genomes |
|---|---|---|---|---|---|
| Dornranke | 56.1 | 64.4 | 55.6 | 53.3 | 51.7 |
| Aschmotte | 56.7 | 57.2 | 42.2 | 36.7 | 38.3 |
| Gezeitenschlund | 56.7 | 55.0 | 48.9 | 41.1 | 49.2 |
| Funkenwerk | 51.7 | 46.7 | 51.7 | 68.3 | 58.3 |
| Felsbrecher | 40.6 | 39.4 | 57.8 | 54.4 | 49.2 |
| Glutschwinge | 38.3 | 37.2 | 43.9 | 46.1 | 53.3 |

180 games per beast (120 in the last column), so about ±7 points (±9).

### Battles

| Run | Average battle | Timeouts |
|---|---|---|
| Level 5, placeholders | 24.8 s (min 10.0, max 55.8) | 0 |
| Level 5, genomes | 24.9 s (min 9.5, max 58.5) | 0 |
| Level 6 vs 5 | 22.7 s (min 7.7, max 57.6) | 0 |
| Level 7 vs 5 | 19.6 s (min 7.0, max 54.7) | 0 |
| Level 8 vs 5 | 15.5 s (min 4.3, max 41.8) | 0 |
| Level 15 vs 5 | 7.7 s (min 2.7, max 26.2) | 0 |
| Level 128, genomes | 27.4 s (min 8.5, max 64.6) | 0 |
| Level 140 vs 128 | 24.4 s (min 7.9, max 63.3) | 0 |

Level 5 is 9 % shorter than level 128 (both with genomes): inside the ±20 % target.

### Leads

| Run | Level lead | IV lead |
|---|---|---|
| Level 5 | – | 130 of 267 (48.7 %) |
| Level 6 vs 5 | 144 of 180 (80.0 %) | 83 of 178 (46.6 %) |
| Level 7 vs 5 | 174 of 180 (96.7 %) | 87 of 178 (48.9 %) |
| Level 8 vs 5 | 180 of 180 (100 %) | 85 of 178 (47.8 %) |
| Level 15 vs 5 | 180 of 180 (100 %) | 99 of 179 (55.3 %) |
| Level 128 | – | 123 of 267 (46.1 %) |
| Level 140 vs 128 | 142 of 180 (78.9 %) | 87 of 177 (49.2 %) |

### Assessment

- **A small level lead decides everything at level 5.** One level ahead wins 80 %, as much as 12
  levels at level 128. Two levels win 97 %, three win every battle. Four factors multiply: level
  factor, attack, defence and HP. For an average beast their product is ×2.4 at 8 vs 5, but only ×1.4
  at 140 vs 128.
- **So the start can snowball.** A win at level 5 gives 3–4 levels. Team select then restores the last
  selection including the enemy level, so the next enemy is still level 5 and has no chance until the
  player raises the level. A beast that stayed out of the team is just as hopeless next to the others.
- **Training shifts the species at level 128.** Funkenwerk rises from 51.7 to 68.3 % and leaves the
  40–60 % band; Aschmotte falls to 36.7 %. IVs are random and favour nobody, so the automatic training
  is the likely cause: it puts 63 points each into the two highest base stats. For Funkenwerk these
  are Agility and Precision, its defence and its attack. For Aschmotte they are Willpower and Reflex,
  and Reflex only helps against telegraphed attacks.
- **Level 5 is close to the target, not on it.** Nobody is hopeless, but Glutschwinge (37–38 %) and
  Felsbrecher (39–41 %) sit at the lower edge, and Dornranke is at 56–64 %.
- **Random genes do not decide battles.** The team with more IVs wins about half the time at every
  level. The sums of two random teams are too close: they differ by about one IV point per stat. This
  says nothing about bred beasts. By the formula, IV 31 in every stat instead of 15 is worth about 6
  levels at level 128, and next to nothing at level 5.

### Levers, not applied

- Early level lead:
  - Let the enemy level follow the team's average again after a battle (team select, no balancing
    value).
  - Raise `XpConfig.starter_level`: at level 20, three levels are ×1.7 instead of ×2.4.
  - Flatten the early XP curve (`XpConfig.curve_scale` up, `curve_exponent` down) for fewer level-ups
    per win.
  - Raise the flat bonuses in `StatFormula` (`STAT_BONUS`, `HP_BONUS`), which soften ratios at low
    levels. This changes every level a little and needs a new balance pass.
- Beasts left behind: a higher `XpConfig.ratio_max` lets them catch up faster against strong enemies.
- Funkenwerk and Aschmotte: base values, or a lower `StatConfig.training_max`.

### Open points for the playtest

- Does the start feel like a snowball, and does the player notice that the enemy level stays behind?
- Tune species with `-RandomGenomes` from now on: enemies in the real game have training, and the
  placeholders hide its effect.
- Recheck Funkenwerk and Aschmotte with random loadouts and genomes before changing their values.
- How much bred beasts gain from high IVs needs its own run in sub-project 3.3 (fixed high IVs against
  random ones).

## 2026-12-22 — Breeding (feature/breeding-balancing)

Plan: `docs/superpowers/plans/2026-12-22-breeding-balancing.md`. This pass measures and logs only, nothing is
tuned.

### Breeding lines

`./scripts/breeding.ps1 -Lines 1000`, seed 1, level 128. Founders and fresh mates are wild beasts. "Best of 8": eight
children per generation, of which the keeper takes the best by the sum of all nine IVs or of two wanted
stats. Among siblings these are the best daughter and the best son (4 + 4). Children replace their parents.

Defective stat genes per beast (of 36):

| Way of breeding | Gen. 3 | Gen. 5 | Gen. 8 | Gen. 12 |
|---|---|---|---|---|
| Siblings, no selection | 0.9 | 1.6 | 2.6 | 3.9 |
| Fresh mates, no selection | 0.2 | 0.2 | 0.2 | 0.2 |
| Fresh mate every 3rd generation, no selection | 0.8 | 0.8 | 1.0 | 1.2 |
| Siblings, best of 8 by all IVs | 0.6 | 0.9 | 1.2 | 1.4 |
| Siblings, best of 8 by two IVs | 0.8 | 1.4 | 2.1 | 3.2 |
| Fresh mate every 3rd generation, best of 8 by two IVs | 0.8 | 0.7 | 0.8 | 1.1 |

The first two rows match the table of the Breeding spec §4.4 (0.9 / 1.6 / 2.7 / 4.0 and 0.2). With a fresh mate
every third generation, the number falls to about 0.2 right after it (generations 4 and 10) and rises again with
the next siblings.

IVs and stat strength after 12 generations. Strength is the average over the nine stats of an average beast,
ailments included; 100 % = IV 15 everywhere and no ailment.

| Way of breeding | IV, all stats | IV, wanted stats | Strength |
|---|---|---|---|
| Wild beast (generation 0) | 15.5 | 15.5 | 100.3 % |
| Siblings, no selection | 13.8 | – | 95.4 % |
| Fresh mates, no selection | 15.4 | – | 100.2 % |
| Siblings, best of 8 by all IVs | 18.3 | – | 100.1 % |
| Fresh mates, best of 8 by all IVs | 18.0 | – | 101.3 % |
| Siblings, best of 8 by two IVs | 15.4 | 21.5 | 96.9 % |
| Fresh mates, best of 8 by two IVs | 16.7 | 20.9 | 100.8 % |
| Fresh mate every 3rd generation, best of 8 by two IVs | 16.7 | 22.7 | 99.8 % |
| Perfect beast (IV 31, by the formula) | 31 | 31 | 106.7 % |

### Battles

Default loadouts, trainer `normal`, 3 runs (270 battles) per row, no timeouts. The first team fights against
random beasts, which are what enemies are today (no ailments). Accuracy about ±6 points.

| First team | Level | Defective genes | Wins |
|---|---|---|---|
| Random beasts (the baseline) | 128 | 0 | 50.4 % |
| Siblings, 8 generations, no selection | 128 | 2.6 | 39.3 % |
| Siblings, 8 generations, best of 8 by two IVs | 128 | 2.1 | 42.2 % |
| Fresh mate every 3rd, 12 generations, no selection | 128 | 1.2 | 48.1 % |
| Fresh mate every 3rd, 12 generations, best of 8 by two IVs | 128 | 1.1 | 46.7 % |
| Fresh mate every 3rd, 10 generations, best of 8 by two IVs | 128 | 0.2 | 49.6 % |
| Perfect beasts | 128 | 0 | 70.0 % |
| Siblings, 8 generations, no selection | 5 | 2.6 | 38.9 % |
| Perfect beasts | 5 | 0 | 55.9 % |

Generation 12 is the worst moment of a line with fresh mates (just before the next one takes effect), generation
10 the best one (right after it).

The two wanted stats are the highest base stats of the species, the ones that automatic training fills first.

Wild against wild at level 128 (270 battles): the team with fewer defective genes won 37 of 66 battles (56 %, ±12), and
the other 204 battles had no difference. Average battle 27.6 s, against 27.4 s in the progression pass.

Win % per species, the seven rows at level 128 and wild against wild together (1,440 games each, about ±3
points):

| Dornranke | Aschmotte | Gezeitenschlund | Funkenwerk | Felsbrecher | Glutschwinge |
|---|---|---|---|---|---|
| 52.0 | 34.9 | 44.1 | 65.5 | 52.6 | 50.8 |

### Assessment

- **The warning about relatives is justified.** Eight generations of siblings cost about 11 points win rate, at
  level 5 as much as at level 128. With a fresh mate every third generation no clear loss is left: 47–50 %,
  depending on the moment, which is within the accuracy of the baseline.
- **Wild ailments have no clear effect on the balance.** Three of four battles have no difference at all, and the
  length of a battle stays the same. The remaining 66 battles are too few to measure a small effect.
- **Careful breeding hardly pays off in battle.** Ten generations with eight eggs each are 80 eggs, 80 hours for
  one pair at a time, and no advantage over random beasts shows. Three reasons:
  - An IV weighs little: IV 31 instead of 15 is about 7 % of a stat at level 128. A defective gene costs 10 % of
    its stat and its share of the IV, so about four of them cancel perfect IVs in all nine stats.
  - The IVs level off early. Without fresh blood a line only has the four alleles per gene of its two
    founders; the best of them average 6.4, which limits an IV to about 25.
  - The child's active allele is drawn at random, so a good allele is often hidden.
- **The upper limit is noticeable but out of reach.** Perfect beasts win 70 %, less than a lead of 12 levels
  (79 %).
- **Aschmotte and Funkenwerk are outside the 40–60 % band** in every one of these eight. This confirms the
  progression pass: it happens with every kind of genome as soon as the automatic training is on. With
  placeholders both are inside the band.

The simulated keeper is simple: children always replace their parents. A player who keeps the best beasts of
several generations and crosses them back should do better than these lines, but not better than "perfect".

### Levers, not applied

- More reward for breeding:
  - Count the IV twice in `StatFormula`. This also spreads random beasts further apart and shifts the reference
    beast, so it needs a new balance pass.
  - Let the stronger allele become active more often in `Inheritance`. This speeds up selection and leaves the
    battles as they are, but the upper limit stays.
  - A shorter `GeneticsConfig.incubation_seconds` allows larger litters in the same time and so a stricter
    selection, but the upper limit stays.
- Less punishment: lower `StatConfig.ailment_penalty` (10 %), `GeneticsConfig.mutation_chance` or
  `wild_broken_chance`.
- Aschmotte and Funkenwerk: base values, or a lower `StatConfig.training_max`, as listed in the progression
  pass.

### Open points for the playtest

- Decided with the user for now: breeding stays as it is and is about looks (size, special colour) and healthy
  lines, not about winning battles. Look at it again after a playtest.
- Enemies never have ailments. Once wild beasts can be met (sub-project 3.4), check whether that feels
  fair.

## 2026-12-22 — Starters (feature/starter-beasts)

Five starters with about 300 base points (Starter beasts spec). Each should beat the next two in the
circle Wirrauge → Zweihornwespe → Knisterklotz → Zeterling → Irrwisch. Target at levels 5 and 20 in 1v1:
every advantage wins at least 60 %, every starter 35–65 % overall.

Runs: `-Roster starters -TeamSize 1 -Genomes random`, several processes in parallel, results averaged.
With 20–30 battles per pairing a win rate is accurate to about ±20 points, a total to about ±10.

### Rounds

| Round | Change | Reason |
|---|---|---|
| 1 | Basic attack power: Wirrauge 8 → 6.5, Irrwisch 7 → 5.5 | both dominated; no effect on Zeterling's pairings (still 0 %) |
| 2 | Zeterling: basic attack Slashing melee (7) → Sonic ranged (6, 1.4 s, 7 m); Talon Scratch single → dash 7 m; Knisterklotz: basic attack melee → ranged 7 m | Zeterling landed 2.1 basic hits per battle, Wirrauge and Irrwisch 4.9 and 5.8: ranged beasts keep their distance and melee beasts do not reach them |
| 3 | Acid Drop power 14 → 17; Zeterling Tou 32 → 28, Agi 34 → 28, Wil 16 → 12, Res 30 → 42 | Wirrauge > Knisterklotz and Zeterling > Wirrauge too low |
| 4 | Knisterklotz Tou 34 → 28, Pre 36 → 40, Agi 18 → 14; Zeterling Str 40 → 38, Pre 40 → 44 | Knisterklotz too strong; round 3 measured again gave Zweihornwespe > Knisterklotz only 23 % |

### Win rate of the beast with the advantage

| Pairing | L5 start | L20 start | L5 final | L20 final | L100 final |
|---|---|---|---|---|---|
| Wirrauge > Zweihornwespe | 100 | 100 | 100 | 100 | 95 |
| Wirrauge > Knisterklotz | 85 | 95 | **53** | 73 | 70 |
| Zweihornwespe > Knisterklotz | 95 | 35 | 70 | 60 | **25** |
| Zweihornwespe > Zeterling | 100 | 95 | 93 | 90 | 85 |
| Knisterklotz > Zeterling | 60 | 50 | 73 | **40** | 60 |
| Knisterklotz > Irrwisch | 30 | 50 | 77 | 80 | 85 |
| Zeterling > Irrwisch | 0 | 0 | 83 | 77 | 75 |
| Zeterling > Wirrauge | 0 | 0 | **53** | 77 | 100 |
| Irrwisch > Wirrauge | 100 | 100 | 100 | 97 | 100 |
| Irrwisch > Zweihornwespe | 100 | 100 | 100 | 100 | 100 |

Start: 20 battles per pairing, final: 30, level 100: 20. Bold = below 60 %.

### Win rate per beast

| Beast | L5 start | L20 start | L5 final | L20 final | L100 final | 2v2 L20 final |
|---|---|---|---|---|---|---|
| Wirrauge | 71 | 74 | 50 | 50 | 41 | 68 |
| Zweihornwespe | 49 | 33 | 41 | 38 | 29 | 18 |
| Knisterklotz | 28 | 43 | 57 | 47 | 63 | 48 |
| Zeterling | 10 | 14 | 42 | 56 | 58 | 43 |
| Irrwisch | 93 | 88 | 60 | 60 | 60 | 73 |

2v2: 150 battles, 120 games per beast, average duration 14.4 s. No timeouts in any run.

### Zweihornwespe

After round 4 it won only 18 % in teams of two. Variants, 48–72 games each in 2v2 at level 20:

| HP | Tou | Pre | Res | Spd | Basic | Acid Drop equipped | Sum | 2v2 win % |
|---|---|---|---|---|---|---|---|---|
| 44 | 27 | 30 | 35 | 50 | 4.5 | yes | 332 | 35 |
| 52 | 30 | 30 | 45 | 60 | 5.0 | yes | 363 | 58, but beats Irrwisch in 1v1 (67 %) |
| 48 | 34 | 25 | 40 | 70 | 5.0 | no (48 Str) | 366 | 27 |
| **48** | **28** | **30** | **38** | **55** | **4.5** | **yes** | **345** | **42** |
| 50 | 30 | 30 | 40 | 50 | 5.0 | yes | 346 | 40, only 50 % for Irrwisch at level 20 |

Chosen: the bold row. The ranged Acid Drop (instead of Numbing Sting) matters more than speed. Fresh
confirmation run, 24 battles per pairing in 1v1 and 96 games per beast in 2v2:

| Pairing | L5 | L20 |
|---|---|---|
| Wirrauge > Zweihornwespe | 100 | 100 |
| Wirrauge > Knisterklotz | 67 | 71 |
| Zweihornwespe > Knisterklotz | 100 | 100 |
| Zweihornwespe > Zeterling | 96 | 96 |
| Knisterklotz > Zeterling | 67 | **33** |
| Knisterklotz > Irrwisch | 75 | 75 |
| Zeterling > Irrwisch | 79 | 83 |
| Zeterling > Wirrauge | 67 | 87 |
| Irrwisch > Wirrauge | 100 | 100 |
| Irrwisch > Zweihornwespe | 67 | 87 |

| Beast | 1v1 L5 | 1v1 L20 | 2v2 L20 |
|---|---|---|---|
| Wirrauge | 50 | 46 | 67 |
| Zweihornwespe | 57 | 52 | 48 |
| Knisterklotz | 44 | 34 | 46 |
| Zeterling | 45 | 60 | 30 |
| Irrwisch | 52 | 57 | 57 |

Level 100 was not measured again.

### Open points

- Knisterklotz > Zeterling at level 20 (33 %, 40 % in the run before) is the only pairing below 60 %.
- In teams of two Zeterling is weak (30 %) and Wirrauge strong (67 %).
- 1v1 battles last about 12–13 s, half of the 25 s target for the roster. There is little time for orders.


## 2026-12-25 — Early species (feature/new-game)

The four species of Sunny Meadow against the five starters (New game spec §8), AI against AI, 1v1, random genomes,
default loadouts. Goals at levels 5 and 10: every pairing at least 60 % for the starter, every starter 75–90 % in
total. Only the wild species may change, at most four rounds.

| Round | Change | Problem left (level 5) |
|---|---|---|
| 0 | first draft | Blitzling beat Knisterklotz, Zeterling and Wirrauge; Hutpilz beat Knisterklotz; Glibber lost everything |
| 1 | Hypnotic Bloom instead of Caustic Seed for Hutpilz, Blitzling weaker, Glibber stronger | Streuner and Blitzling beat Zeterling |
| 2 | Streuner and Glibber hit with Bludgeoning; Blitzling has only one attack of Lightning | Streuner beats Zeterling |
| 3 | Rest instead of Dash for Streuner; stronger basic attacks | Hutpilz beats Zeterling |
| 4 | weaker basic attacks for Streuner and Hutpilz | see below |

Win % of the starter, level 5 / level 10, 24 battles per pairing:

| Starter | Streuner | Glibber | Hutpilz | Blitzling | Total |
|---|---|---|---|---|---|
| Wirrauge | 100 / 100 | 100 / 96 | 100 / 100 | 100 / 96 | 100 / 98 |
| Zweihornwespe | 100 / 100 | 100 / 100 | 100 / 100 | 100 / 100 | 100 / 100 |
| Knisterklotz | 75 / **58** | 92 / 75 | 100 / 100 | **0 / 0** | **67 / 58** |
| Zeterling | 75 / 92 | 100 / 100 | 100 / 100 | 79 / **33** | 89 / 81 |
| Irrwisch | 100 / 96 | 100 / 92 | 100 / 100 | 100 / 100 | 100 / 97 |

Level 5 starters against real encounter levels (12 battles per pairing and level):

| Starter | -2 | -1 | 0 | +1 | Mean |
|---|---|---|---|---|---|
| Wirrauge | 100 | 100 | 100 | 65 | 91 |
| Zweihornwespe | 100 | 100 | 100 | 90 | 97 |
| Knisterklotz | 75 | 75 | 58 | 46 | 64 |
| Zeterling | 100 | 100 | 77 | 23 | 75 |
| Irrwisch | 100 | 100 | 100 | 71 | 93 |

The early species among themselves at level 5: Glibber 69 %, Blitzling 64 %, Streuner 35 %, Hutpilz 32 %. No timeouts;
battles last about 17 s against starters.

### Open points

- Knisterklotz never beats Blitzling (immune to Lightning). It wins 64 % of its real encounters.
- Zeterling against Blitzling (33 %) and Knisterklotz against Streuner (58 %) at level 10.
- One level ahead still decides a lot: at +1 Zeterling falls from 77 % to 23 %.
