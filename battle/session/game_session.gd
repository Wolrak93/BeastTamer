extends Node
## Autoload "GameSession" (Cycle 2 spec §3.3, Individual beasts spec §7.3): what the player picked
## for the next battle, and the save slot being played. Lives as long as the game runs.

## The battle scene (BattleScene).
const BATTLE_SCENE := "res://battle/battle_scene.tscn"
## Where "Team select (Esc)" leads.
const TEAM_SELECT_SCENE := "res://ui/team_select/team_select_screen.tscn"
## The save select screen, the main scene.
const SAVE_SELECT_SCENE := "res://ui/save_select/save_select_screen.tscn"
## The collection screen (Individual beasts spec §8.4).
const COLLECTION_SCENE := "res://ui/collection/collection_screen.tscn"
## The breeding screen (Breeding spec §9.1).
const BREEDING_SCENE := "res://ui/breeding/breeding_screen.tscn"
## The mage who sells seal stones (Obtaining beasts spec §6.3).
const MAGE_SCENE := "res://ui/mage/mage_screen.tscn"
## The wild areas (Obtaining beasts spec §6.1).
const WILD_SCENE := "res://ui/wild/wild_screen.tscn"
## The starter choice of a new game (New game spec §3.2).
const STARTER_SCENE := "res://ui/new_game/starter_screen.tscn"
## Its player team sets the team size of a new game.
const DEFAULT_SETUP := "res://data/battles/default.tres"

## The battle the team select screen set up; null until the player picked one.
var battle_setup: BattleSetup
## The battle to fight again on restart: the last battle with its random members already
## drawn (BattleSetup.resolved). The battle scene takes it before anything else.
var replay_setup: BattleSetup
## Test seam: when valid, called with the scene path instead of changing the scene.
var scene_changer: Callable
## The save slots in user://saves. Tests replace it with slots on a temp directory.
var slots: SaveSlots
## The slot being played (1..SaveStore.SLOT_COUNT); 0 = none, e.g. a scene started from the editor.
var active_slot := 0
## The loaded save of [member active_slot]; null when there is none.
var save_data: SaveData
## The empty slot the player is choosing a starter for; 0 = none.
var new_game_slot := 0
## The wild area picked or explored last; null = none yet.
var wild_area: WildAreaData
## The scene [method leave_mage] leads back to.
var _mage_return := COLLECTION_SCENE


func _ready() -> void:
	slots = SaveSlots.new(
		SaveStore.new(),
		Roster.load_all(),
		load(BeastActor.STAT_CONFIG_PATH) as StatConfig,
		load(XpConfig.PATH) as XpConfig,
		load(GeneticsConfig.PATH) as GeneticsConfig,
		load(EconomyConfig.PATH) as EconomyConfig
	)


## Leaves the current scene for the team select screen.
func go_to_team_select() -> void:
	replay_setup = null
	_change_scene(TEAM_SELECT_SCENE)


## Saves and closes the active slot, then leaves the current scene for the save select screen.
func go_to_save_select() -> void:
	save()
	active_slot = 0
	save_data = null
	battle_setup = null
	replay_setup = null
	wild_area = null
	_change_scene(SAVE_SELECT_SCENE)


## Leaves the current scene for the collection screen. The caller stores the team select's
## selection in [member battle_setup] first, so it comes back on return.
func go_to_collection() -> void:
	replay_setup = null
	_change_scene(COLLECTION_SCENE)


## Leaves the current scene for the breeding screen (Breeding spec §9.1).
func go_to_breeding() -> void:
	replay_setup = null
	_change_scene(BREEDING_SCENE)


## Leaves the current scene for the mage (Obtaining beasts spec §6.3). [method leave_mage] leads
## back to the scene [param from].
func go_to_mage(from: String = COLLECTION_SCENE) -> void:
	replay_setup = null
	_mage_return = from
	_change_scene(MAGE_SCENE)


## Leaves the mage for the scene the player came from.
func leave_mage() -> void:
	_change_scene(_mage_return)


## Leaves the current scene for the wild areas (Obtaining beasts spec §6.1).
func go_to_wild() -> void:
	replay_setup = null
	_change_scene(WILD_SCENE)


## Starts a battle against newly rolled wild beasts of [param area]. [member battle_setup] stays, so
## the team select keeps its enemies. False when the save's own team cannot fight.
func start_wild_battle(area: WildAreaData) -> bool:
	if save_data == null:
		return false
	var own := CollectionTeam.present_beasts(save_data)
	if WildEncounter.team_problem(own) != "":
		return false
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var wild := WildEncounter.roll(
		area,
		own,
		rng,
		load(WildConfig.PATH) as WildConfig,
		load(BeastActor.STAT_CONFIG_PATH) as StatConfig,
		load(XpConfig.PATH) as XpConfig,
		load(GeneticsConfig.PATH) as GeneticsConfig
	)
	wild_area = area
	var instinct := load(WildEncounter.INSTINCT_PATH) as TrainerProfile
	replay(WildEncounter.to_battle_setup(area, own, wild, instinct))
	return true


## Starts a new battle of [param setup] (random members are drawn anew).
func start_battle(setup: BattleSetup) -> void:
	battle_setup = setup
	replay_setup = null
	_change_scene(BATTLE_SCENE)


## Fights [param resolved] again: the same beasts, random ones included.
func replay(resolved: BattleSetup) -> void:
	replay_setup = resolved
	_change_scene(BATTLE_SCENE)


## The replay setup, once: later calls return null until the next [method replay].
func take_replay_setup() -> BattleSetup:
	var setup := replay_setup
	replay_setup = null
	return setup


## Opens the starter choice for a new game in slot [param slot]. Nothing is saved before
## [method new_game]. False when the slot holds a file.
func choose_starter(slot: int) -> bool:
	if slots.store.has_save(slot):
		return false
	new_game_slot = slot
	_change_scene(STARTER_SCENE)
	return true


## Leaves the starter choice without a new game.
func cancel_new_game() -> void:
	new_game_slot = 0
	_change_scene(SAVE_SELECT_SCENE)


## Starts a new game with [param starter] in the empty slot [param slot] and opens the wild areas:
## the first goal is a partner. False when the slot holds a file or writing failed.
func new_game(slot: int, starter: BeastSpeciesData, nickname: String = "") -> bool:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var save := slots.create(slot, starter, nickname, _team_size(), _now(), rng)
	if save == null:
		return false
	new_game_slot = 0
	_open(slot, save, WILD_SCENE)
	return true


## Loads slot [param slot] and opens the team select. False when it is empty or corrupt.
func continue_game(slot: int) -> bool:
	var save := slots.load_save(slot)
	if save == null:
		return false
	_open(slot, save)
	return true


## Deletes slot [param slot]; closes it first when it is the active one.
func delete_slot(slot: int) -> Error:
	if slot == active_slot:
		active_slot = 0
		save_data = null
	return slots.delete(slot)


## Writes the active save with played_at = now. False without an active save or when writing
## failed.
func save() -> bool:
	if save_data == null or active_slot == 0:
		return false
	var error := slots.write(active_slot, save_data, _now())
	if error != OK:
		push_warning("GameSession: saving slot %d failed (%s)" % [active_slot, error_string(error)])
	return error == OK


func _open(slot: int, opened: SaveData, scene: String = TEAM_SELECT_SCENE) -> void:
	active_slot = slot
	save_data = opened
	battle_setup = null
	wild_area = null
	var clock_changed := opened.sync_egg_clocks(_now())
	if (opened.migrated or clock_changed) and save():
		opened.migrated = false
	replay_setup = null
	_change_scene(scene)


func _team_size() -> int:
	var setup := load(DEFAULT_SETUP) as BattleSetup
	var player := setup.get_player_team()
	assert(player >= 0, "%s has no player team" % DEFAULT_SETUP)
	return setup.teams[maxi(player, 0)].members.size()


func _now() -> int:
	return int(Time.get_unix_time_from_system())


func _change_scene(path: String) -> void:
	if scene_changer.is_valid():
		scene_changer.call(path)
	else:
		get_tree().change_scene_to_file(path)
