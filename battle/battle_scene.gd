class_name BattleScene
extends Node3D
## The battle scene: runs the battle described by [member setup] (data/battles/*.tres).
## A BattleManager runs the battle (countdown, win detection); the team without trainer is
## commanded by the player (PlayerCommander), every other team by its AI trainer
## (EnemyCommander). With a trainer on every team it is an AI-vs-AI battle to watch.
## A battle against a team of training dummies is a practice battle: it never ends, and the
## HUD shows a damage meter in place of the trainer status line (the trainer only commands
## passive dummies there).
##
## Debug controls: T = cycle all trainers' difficulty (off / easy / normal / hard),
## Enter = restart (same beasts), Esc = team select.
##
## A battle in a wild area (BattleSetup.wild_area, Obtaining beasts spec §3.3) pays no coins and is
## never fought again: Enter rolls a new encounter there, Esc leads to the wild areas. After a win
## the BindDialog opens; until it is closed, Esc closes it and Enter does nothing.
##
## At the end of a battle with individual beasts the player's beasts get their XP and a win pays
## coins (BattleRewards), the save is written and the result panel shows both (Individual beasts
## spec §7.2, Obtaining beasts spec §5).

## Trainer difficulties for T (data/trainers/<id>.tres); "" = no trainer orders.
const TRAINER_LEVELS := ["", "easy", "normal", "hard"]

## The battle when neither the scene nor GameSession sets one (e.g. started from the editor).
const DEFAULT_SETUP := "res://data/battles/default.tres"

## Node path of the GameSession autoload (project.godot). Looked up by path, not by
## identifier: the headless balance sim (-s script) compiles this script before autoloads
## exist, and always sets `setup` itself.
const SESSION_PATH := "/root/GameSession"

## The end of the help line, and what it says in a wild battle.
const HELP_KEYS := "Enter: restart · Esc: team select"
const WILD_HELP_KEYS := "Enter: new encounter · Esc: wild areas"

## The battle to run. Empty = GameSession.battle_setup, or DEFAULT_SETUP if that is empty too.
@export var setup: BattleSetup

var _controller: BeastAIController
var _manager: BattleManager
var _player: PlayerCommander
var _player_team := -1
var _trainers: Array[EnemyCommander] = []
## Index into TRAINER_LEVELS, or -1 while the trainers play as set up.
var _trainer_level := -1
## Damage dealt to training dummies; null outside practice battles.
var _meter: DamageMeter
## The battle being fought: [member setup] with its random members drawn. Restart replays it.
var _resolved: BattleSetup
var _stat_config: StatConfig
var _xp_config: XpConfig
## Null until a wild battle is won.
var _bind_dialog: BindDialog

@onready var _arena: Arena = $Arena
@onready var _camera_rig: ArenaCamera = $ArenaCamera
@onready var _help_label: Label = $HelpOverlay/HelpLabel
@onready var _status_label: Label = $HelpOverlay/StatusLabel
@onready var _hud: BattleHud = $BattleHud


func _ready() -> void:
	var replay := _take_replay()
	if replay != null:
		# Not validated again: the replay was resolved from a setup that passed, and its draws
		# may legitimately break team rules (a team larger than the roster repeats a species).
		setup = replay
	else:
		if setup == null:
			setup = _session_setup()
		var errors := DataValidator.validate_battle_setup(setup)
		assert(errors.is_empty(), str(errors))
	_player_team = setup.get_player_team()
	_controller = BeastAIController.new()
	_controller.arena_half_size = _arena.half_size
	_arena.add_child(_controller)
	_controller.hit.connect(_on_hit)
	_controller.healed.connect(_on_healed)
	_manager = BattleManager.new()
	_manager.name = "BattleManager"
	add_child(_manager)
	_stat_config = load(BeastActor.STAT_CONFIG_PATH) as StatConfig
	_xp_config = load(XpConfig.PATH) as XpConfig
	# Individual beasts (the team select's battles) need the configs for the enemy instances.
	var genetics := load(GeneticsConfig.PATH) as GeneticsConfig
	var combat := load(BattleManager.COMBAT_CONFIG_PATH) as CombatConfig
	_resolved = setup.resolved(
		Roster.load_all(), null, _stat_config, _xp_config, genetics, combat.random_strength_range
	)
	_manager.setup(_arena, _controller, _resolved.get_lineups())
	_hud.setup(_manager.get_actors())
	if _manager.is_practice():
		_meter = DamageMeter.new()
		_hud.show_damage_meter(0, 0.0)
		_status_label.visible = false
	if _resolved.wild_area != null:
		_hud.show_wild_buttons()
		_help_label.text = _help_label.text.replace(HELP_KEYS, WILD_HELP_KEYS)
	_spawn_trainers()
	if _player_team >= 0:
		_spawn_player()
	_manager.countdown_changed.connect(_hud.show_countdown)
	_manager.battle_ended.connect(_on_battle_ended)
	_hud.restart_requested.connect(_restart)
	_hud.team_select_requested.connect(_leave)


func _session() -> Node:
	return get_node_or_null(SESSION_PATH)


func _session_setup() -> BattleSetup:
	var session := _session()
	if session != null and session.battle_setup != null:
		return session.battle_setup
	return load(DEFAULT_SETUP) as BattleSetup


func _take_replay() -> BattleSetup:
	var session := _session()
	return session.take_replay_setup() if session != null else null


## Fights the same battle again (same beasts), or meets new wild beasts. Without a session
## (headless tools) the scene simply reloads.
func _restart() -> void:
	var session := _session()
	if session == null:
		_manager.restart()
		return
	if _resolved.wild_area != null:
		session.start_wild_battle(_resolved.wild_area)
	else:
		session.replay(_resolved)


func _process(_delta: float) -> void:
	if _resolved.wild_area != null and _trainer_level < 0:
		_status_label.text = "Wild beasts: %s" % _resolved.wild_area.display_name
	else:
		_status_label.text = "AI trainer: %s (T)" % _trainer_label()
	if _meter != null:
		var now := _manager.get_fight_time()
		_hud.show_damage_meter(_meter.get_total(), _meter.get_dps(now))


func _unhandled_input(event: InputEvent) -> void:
	if _bind_dialog != null and _bind_dialog.visible:
		if event.is_action_pressed("leave_battle"):
			_bind_dialog.close()
		return
	if event.is_action_pressed("leave_battle"):
		_leave()
		return
	if event.is_action_pressed("debug_restart"):
		_restart()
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
	if _meter != null and target.state.species.training_dummy:
		_meter.record(_manager.get_fight_time(), result.amount)


func _on_healed(
	_healer: BeastActor, target: BeastActor, amount: int, _ability: AbilityData
) -> void:
	DamageNumber.spawn_heal(_arena, target.global_position, amount)
	target.flash_heal()


func _on_battle_ended(winner: int) -> void:
	if _player != null:
		_player.enabled = false
	for trainer in _trainers:
		trainer.enabled = false
	_hud.show_result(winner, _player_team, _manager.get_fight_time())
	_award(winner)
	_offer_binding(winner)


## Gives the player's beasts their XP (spec §5.2) and the player the coins of a win, saves when
## there was any (spec §6.5) and shows both.
## Only beasts of the loaded save's collection get XP: nothing in AI-vs-AI battles, without a
## save, or for members without a collection beast (data/battles setups, throw-away instances).
## Without any such beast there are no coins either, and wild beasts never pay any.
func _award(winner: int) -> void:
	var session := _session()
	if _player_team < 0 or session == null or session.save_data == null:
		return
	var collection: Collection = session.save_data.collection
	var beasts := BattleRewards.team_beasts(_resolved, _player_team, collection)
	if beasts.is_empty():
		return
	var states: Array[BeastState] = []
	for actor in _manager.get_actors():
		states.append(actor.state)
	var defeated := BattleRewards.defeated_levels(states, _player_team)
	var won := winner == _player_team
	var results := BattleRewards.award(beasts, defeated, won, _stat_config, _xp_config)
	var coins := 0
	if _resolved.wild_area == null:
		coins = BattleRewards.coins(defeated, won, load(EconomyConfig.PATH) as EconomyConfig)
	session.save_data.inventory.earn(coins)
	if not defeated.is_empty():
		session.save()
	_hud.show_rewards(beasts, results, _xp_config, coins)


## Lets the player bind the beasts of a won wild battle (Obtaining beasts spec §6.2). The dialog
## opens by itself and again with "Bind".
func _offer_binding(winner: int) -> void:
	var session := _session()
	if _resolved.wild_area == null or winner != _player_team:
		return
	if session == null or session.save_data == null:
		return
	var beasts: Array[BeastInstance] = []
	for team in _resolved.teams.size():
		if team != _player_team:
			for member in _resolved.teams[team].members:
				beasts.append(member.beast)
	_bind_dialog = BindDialog.new()
	_hud.add_child(_bind_dialog)
	_bind_dialog.setup(session.save_data, beasts, _stat_config)
	var result := _hud.get_result_panel()
	result.show_bind_button()
	result.bind_requested.connect(_bind_dialog.open)
	_bind_dialog.open()


## Focus slow-motion resets itself when the scene leaves the tree (FocusController).
func _leave() -> void:
	var session := _session()
	if session == null:
		return
	if _resolved.wild_area != null:
		session.go_to_wild()
	else:
		session.go_to_team_select()


func _spawn_player() -> void:
	_player = PlayerCommander.new()
	_player.name = "PlayerCommander"
	add_child(_player)
	_player.selection_changed.connect(_hud.set_selected)
	_player.special_rejected.connect(_hud.get_ability_bar().flash)
	_player.dodge_rejected.connect(_hud.get_ability_bar().flash_dodge)
	_player.setup(_controller, _camera_rig.get_camera(), _player_team)
	_player.enabled = false  # until "Fight!"
	var focus := _manager.get_focus()
	_player.set_focus(focus)
	_player.focus_rejected.connect(_hud.get_focus_gauge().flash)
	_hud.set_focus(focus.meter)
	_manager.battle_started.connect(func() -> void: _player.enabled = true)


## One AI trainer per team that has one in the setup.
func _spawn_trainers() -> void:
	for team in setup.teams.size():
		var profile := setup.teams[team].trainer
		if profile == null:
			continue
		var trainer := EnemyCommander.new()
		trainer.name = "EnemyCommander"
		add_child(trainer, true)
		trainer.setup(_controller, team, profile)
		_trainers.append(trainer)


func _apply_trainer_level() -> void:
	var level_id: String = TRAINER_LEVELS[_trainer_level]
	for trainer in _trainers:
		trainer.enabled = level_id != "" and _manager.get_phase() != BattleManager.Phase.OVER
		if level_id != "":
			trainer.set_profile(load("res://data/trainers/%s.tres" % level_id) as TrainerProfile)


func _trainer_label() -> String:
	if _trainers.is_empty():
		return "none"
	if _trainer_level < 0:
		var names: Array[String] = []
		for trainer in _trainers:
			if not names.has(trainer.get_profile().display_name):
				names.append(trainer.get_profile().display_name)
		return " / ".join(names)
	if TRAINER_LEVELS[_trainer_level] == "":
		return "OFF"
	return _trainers[0].get_profile().display_name
