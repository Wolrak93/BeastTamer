extends Node3D
## Manual check scene: 2 vs 2. A BattleManager runs the battle (countdown, win detection);
## the player commands the blue team (PlayerCommander), an AI trainer (EnemyCommander) the
## red team. The line-ups and the roster below are temporary until the roster exists as
## data (TODO item 10).
##
## Debug controls: T = cycle the red trainer's difficulty (off / easy / normal / hard),
## Enter = restart.

const MODEL_DIR := "res://assets/models/quaternius_ultimate_monsters/"
const D = DamageType.Type
## Beast names per team (index = team). Each team: one melee + one ranged beast.
## Team size follows from these lists; edit them to try other line-ups.
const TEAMS := [["Glutschwinge", "Dornranke"], ["Gezeitenschlund", "Funkenwerk"]]
## Special abilities per beast (ids of data/abilities/*.tres).
const SPECIALS := {
	"Glutschwinge": ["flame_blade", "fire_breath", "tail_slam"],
	"Felsbrecher": ["rock_smash", "quake", "taunt"],
	"Dornranke": ["thorn_volley", "spore_cloud", "root_grip"],
	"Aschmotte": ["acid_bite", "necrotic_dust", "dash"],
	"Gezeitenschlund": ["frost_wave", "tidal_slam", "shell_guard"],
	"Funkenwerk": ["arc_bolt", "shock_field", "overcharge"],
}
## The player's team; every other team is AI-only.
const PLAYER_TEAM := 0
## Red trainer difficulties for T (data/trainers/<id>.tres); "" = no trainer orders.
const TRAINER_LEVELS := ["", "easy", "normal", "hard"]
const DEFAULT_TRAINER_LEVEL := 2
## Temporary roster until it exists as data (TODO item 10):
## [name, creature types, model, scale, hp, attack, defense, speed, reflex,
##  basic attack damage types, power, reach, cooldown]
const SANDBOX_BEASTS := [
	[
		"Glutschwinge",
		["dragon"],
		"Dragon_Evolved.gltf",
		0.6,
		110,
		12,
		10,
		4.5,
		0.5,
		[D.SLASHING],
		8.0,
		2.0,
		1.2
	],
	[
		"Felsbrecher",
		["rock"],
		"Tribal.gltf",
		0.55,
		160,
		10,
		15,
		3.2,
		0.3,
		[D.BLUDGEONING],
		9.0,
		2.2,
		1.6
	],
	["Dornranke", ["plant"], "Cactoro.gltf", 0.5, 90, 11, 9, 4.0, 0.5, [D.PIERCING], 6.0, 7.0, 1.4],
	[
		"Aschmotte",
		["insect", "undead"],
		"Ghost_Skull.gltf",
		0.55,
		90,
		10,
		9,
		5.0,
		0.7,
		[D.ACID],
		6.0,
		2.0,
		0.9
	],
	[
		"Gezeitenschlund",
		["aquatic"],
		"Fish.gltf",
		0.5,
		125,
		11,
		12,
		4.0,
		0.4,
		[D.BLUDGEONING],
		8.0,
		2.2,
		1.3
	],
	[
		"Funkenwerk",
		["construct"],
		"Alpaking_Evolved.gltf",
		0.55,
		85,
		12,
		9,
		4.2,
		0.5,
		[D.LIGHTNING],
		6.0,
		7.0,
		1.5
	],
]

var _controller: BeastAIController
var _manager: BattleManager
var _player: PlayerCommander
var _trainers: Array[EnemyCommander] = []
var _trainer_level := DEFAULT_TRAINER_LEVEL

@onready var _arena: Arena = $Arena
@onready var _camera_rig: ArenaCamera = $ArenaCamera
@onready var _status_label: Label = $HelpOverlay/StatusLabel
@onready var _hud: BattleHud = $BattleHud


func _ready() -> void:
	_controller = BeastAIController.new()
	_controller.arena_half_size = _arena.half_size
	_arena.add_child(_controller)
	_controller.hit.connect(_on_hit)
	_manager = BattleManager.new()
	_manager.name = "BattleManager"
	add_child(_manager)
	_manager.setup(_arena, _controller, _team_species())
	_hud.setup(_manager.get_actors())
	_spawn_trainers()
	_player = PlayerCommander.new()
	_player.name = "PlayerCommander"
	add_child(_player)
	_player.selection_changed.connect(_hud.set_selected)
	_player.special_rejected.connect(_hud.get_ability_bar().flash)
	_player.dodge_rejected.connect(_hud.get_ability_bar().flash_dodge)
	_player.setup(_controller, _camera_rig.get_camera(), PLAYER_TEAM)
	_player.enabled = false  # until "Fight!"
	var focus := _manager.get_focus()
	_player.set_focus(focus)
	_player.focus_rejected.connect(_hud.get_focus_gauge().flash)
	_hud.set_focus(focus.meter)
	_manager.countdown_changed.connect(_hud.show_countdown)
	_manager.battle_started.connect(func() -> void: _player.enabled = true)
	_manager.battle_ended.connect(_on_battle_ended)
	_hud.restart_requested.connect(_manager.restart)


func _process(_delta: float) -> void:
	_status_label.text = "Red trainer: %s (T)" % _trainer_label()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("debug_restart"):
		_manager.restart()
		return
	if event.is_action_pressed("debug_trainer_level"):
		_trainer_level = (_trainer_level + 1) % TRAINER_LEVELS.size()
		_apply_trainer_level()


func _on_hit(
	_attacker: BeastActor,
	target: BeastActor,
	result: DamageCalculator.Result,
	_ability: AbilityData,
) -> void:
	DamageNumber.spawn(_arena, target.global_position, result)


func _on_battle_ended(winner: int) -> void:
	_player.enabled = false
	for trainer in _trainers:
		trainer.enabled = false
	_hud.show_result(winner, PLAYER_TEAM, _manager.get_fight_time())


## BeastSpeciesData per team, built from TEAMS and the sandbox roster.
func _team_species() -> Array:
	var teams := []
	for names: Array in TEAMS:
		var lineup := []
		for beast_name: String in names:
			lineup.append(_make_species(_roster_entry(beast_name)))
		teams.append(lineup)
	return teams


func _roster_entry(beast_name: String) -> Array:
	for entry: Array in SANDBOX_BEASTS:
		if entry[0] == beast_name:
			return entry
	assert(false, "Unknown sandbox beast: %s" % beast_name)
	return []


func _make_species(entry: Array) -> BeastSpeciesData:
	var species := BeastSpeciesData.new()
	species.display_name = entry[0]
	species.id = StringName(species.display_name.to_lower())
	for type_id: String in entry[1]:
		species.creature_types.append(
			load("res://data/creature_types/%s.tres" % type_id) as CreatureTypeData
		)
	species.model_scene = load(MODEL_DIR + entry[2])
	species.model_scale = entry[3]
	species.max_hp = entry[4]
	species.attack = entry[5]
	species.defense = entry[6]
	species.move_speed = entry[7]
	species.reflex = entry[8]
	var basic := AbilityData.new()
	basic.id = StringName("%s_basic" % species.id)
	basic.display_name = "Basic attack"
	basic.damage_types.assign(entry[9])
	basic.power = entry[10]
	basic.reach = entry[11]
	basic.cooldown = entry[12]
	species.basic_attack = basic
	for ability_id: String in SPECIALS[species.display_name]:
		species.specials.append(load("res://data/abilities/%s.tres" % ability_id) as AbilityData)
	return species


## One AI trainer per non-player team.
func _spawn_trainers() -> void:
	for team in TEAMS.size():
		if team == PLAYER_TEAM:
			continue
		var trainer := EnemyCommander.new()
		trainer.name = "EnemyCommander"
		add_child(trainer)
		trainer.setup(_controller, team, _trainer_profile(DEFAULT_TRAINER_LEVEL))
		_trainers.append(trainer)


func _apply_trainer_level() -> void:
	var level_id: String = TRAINER_LEVELS[_trainer_level]
	for trainer in _trainers:
		trainer.enabled = level_id != "" and _manager.get_phase() != BattleManager.Phase.OVER
		if level_id != "":
			trainer.set_profile(_trainer_profile(_trainer_level))


func _trainer_profile(level: int) -> TrainerProfile:
	return load("res://data/trainers/%s.tres" % TRAINER_LEVELS[level]) as TrainerProfile


func _trainer_label() -> String:
	if TRAINER_LEVELS[_trainer_level] == "":
		return "OFF"
	return _trainer_profile(_trainer_level).display_name
