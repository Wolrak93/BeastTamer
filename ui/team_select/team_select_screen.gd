class_name TeamSelectScreen
extends Control
## The team select screen, the main scene (Cycle 2 spec §4, layout A): your team on the
## left, in the middle your beasts (while an own slot is selected) or the species roster
## (while an enemy slot is selected), the enemy and its trainer on the right, the loadout of
## the selected beast and the ability info below, FIGHT at the bottom right. The state is a
## TeamSelection; FIGHT (or Enter) hands its BattleSetup to GameSession. The own team is made
## of the active save's beasts (Individual beasts spec §8.3) and is saved after every change;
## "Collection" opens the collection screen and keeps the selection.

const DEFAULT_SETUP := "res://data/battles/default.tres"
const DUMMY_PATH := "res://data/dummy/training_dummy.tres"
const CREATURE_TYPES_DIR := "res://data/creature_types"
## A new training dummy starts with this creature type (the dummy's own default).
const DEFAULT_DUMMY_TYPE := &"beast"
const TRAINER_PATHS: Array[String] = [
	"res://data/trainers/easy.tres",
	"res://data/trainers/normal.tres",
	"res://data/trainers/hard.tres",
]
const DEFAULT_TRAINER := "res://data/trainers/normal.tres"
const TYPE_CONFIG_PATH := "res://data/type_config.tres"
const COMBAT_CONFIG_PATH := "res://data/combat_config.tres"
## Node path of the GameSession autoload (see BattleScene.SESSION_PATH).
const SESSION_PATH := "/root/GameSession"
const FIGHT_ACTION := "start_battle"
const BACKGROUND := Color(0.1, 0.11, 0.14)
const ROSTER_COLUMNS := 3
const MARGIN := 16
## The FIGHT button; the hint above it wraps at this width so it never widens the row.
const FIGHT_SIZE := Vector2(200, 64)

var _selection: TeamSelection
var _save: SaveData
var _roster: Array[BeastSpeciesData] = []
var _dummy: BeastSpeciesData
var _dummy_types: Array[CreatureTypeData] = []
var _trainers: Array[TrainerProfile] = []
var _chart: TypeChart
var _heal_decay := 0.0
var _stat_config: StatConfig
## Per team (TeamSelection.OWN, ENEMY): its SlotCards in slot order.
var _cards: Array = [[], []]
var _tiles := {}
## Beast id -> RosterTile of the beast list.
var _beast_tiles := {}
var _random_tile: RosterTile
var _dummy_tile: RosterTile
var _beast_list: VBoxContainer
var _roster_list: VBoxContainer
var _trainer_picker: OptionButton
var _enemy_level: SpinBox
var _loadout: LoadoutPanel
var _info: AbilityInfoBox
var _fight: Button
var _collection: Button
var _wild: Button
var _change_save: Button
var _problem: Label


func _ready() -> void:
	_roster = Roster.load_all()
	_dummy = load(DUMMY_PATH) as BeastSpeciesData
	_dummy_types = _load_creature_types()
	for path in TRAINER_PATHS:
		_trainers.append(load(path) as TrainerProfile)
	_chart = TypeChart.new(load(TYPE_CONFIG_PATH) as TypeConfig)
	_heal_decay = (load(COMBAT_CONFIG_PATH) as CombatConfig).heal_decay
	_stat_config = load(BeastActor.STAT_CONFIG_PATH) as StatConfig
	var setup := _start_setup()
	var own_size := setup.teams[maxi(setup.get_player_team(), 0)].members.size()
	_save = _load_save(own_size)
	_selection = TeamSelection.from_setup(
		setup,
		load(DEFAULT_TRAINER),
		_stat_config.default_level,
		CollectionTeam.beasts_of(_save, own_size)
	)
	if not _has_session_setup():
		# A fresh selection: the enemy starts at the own team's average level (spec §8.3).
		var average := CollectionTeam.average_level(_selection)
		if average > 0:
			_selection.set_level(TeamSelection.ENEMY, average)
	_selection.select(TeamSelection.OWN, 0)
	_build()
	_refresh()
	_show_selected_beast()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(FIGHT_ACTION):
		_on_fight()


func get_selection() -> TeamSelection:
	return _selection


func get_slot_card(team: int, slot: int) -> SlotCard:
	return _cards[team][slot]


func get_roster_tile(species_id: StringName) -> RosterTile:
	return _tiles[species_id]


func get_random_tile() -> RosterTile:
	return _random_tile


func get_dummy_tile() -> RosterTile:
	return _dummy_tile


func get_trainer_picker() -> OptionButton:
	return _trainer_picker


## The enemy's beast level picker; own beasts have their own levels.
func get_enemy_level_picker() -> SpinBox:
	return _enemy_level


## The beast list's tile of the collection beast with [param beast_id].
func get_beast_tile(beast_id: int) -> RosterTile:
	return _beast_tiles[beast_id]


func get_loadout_panel() -> LoadoutPanel:
	return _loadout


func get_info_box() -> AbilityInfoBox:
	return _info


func get_fight_button() -> Button:
	return _fight


func get_change_save_button() -> Button:
	return _change_save


func get_collection_button() -> Button:
	return _collection


func get_wild_button() -> Button:
	return _wild


func get_problem_text() -> String:
	return _problem.text


## The last selection of this session, or a fresh one: with a save as many random enemies as the
## own team has beasts (New game spec §7.3), else the default battle.
func _start_setup() -> BattleSetup:
	if _has_session_setup():
		return get_node(SESSION_PATH).battle_setup
	var setup := load(DEFAULT_SETUP) as BattleSetup
	var session := get_node_or_null(SESSION_PATH)
	if session == null or session.save_data == null:
		return setup
	var own := CollectionTeam.present_beasts(session.save_data).size()
	return setup.with_random_enemies(maxi(own, 1))


## Whether the session holds the last fight's selection (then it is shown again).
func _has_session_setup() -> bool:
	var session := get_node_or_null(SESSION_PATH)
	return session != null and session.battle_setup != null


## The active save, or (started without one, e.g. from the editor) a starter collection with
## [param team_size] team slots that is never saved. Each visit rolls a new one, so such a test
## run keeps no own team between battles.
func _load_save(team_size: int) -> SaveData:
	var session := get_node_or_null(SESSION_PATH)
	if session != null and session.save_data != null:
		return session.save_data
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var xp_config := load(XpConfig.PATH) as XpConfig
	return StarterCollection.create_save(
		Roster.load_species(), team_size, 0, rng, _stat_config, xp_config
	)


func _load_creature_types() -> Array[CreatureTypeData]:
	var types: Array[CreatureTypeData] = []
	for file in DirAccess.get_files_at(CREATURE_TYPES_DIR):
		var path := CREATURE_TYPES_DIR.path_join(file.trim_suffix(".remap"))
		if path.ends_with(".tres"):
			types.append(load(path) as CreatureTypeData)
	types.sort_custom(
		func(a: CreatureTypeData, b: CreatureTypeData) -> bool:
			return a.display_name < b.display_name
	)
	return types


func _build() -> void:
	var background := ColorRect.new()
	background.color = BACKGROUND
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, MARGIN)
	add_child(margin)
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 12)
	margin.add_child(page)
	var teams := HBoxContainer.new()
	teams.size_flags_vertical = Control.SIZE_EXPAND_FILL
	teams.add_theme_constant_override("separation", 24)
	teams.add_child(_build_team_column(TeamSelection.OWN, "Your team"))
	teams.add_child(_build_middle())
	teams.add_child(_build_team_column(TeamSelection.ENEMY, "Enemy"))
	page.add_child(teams)
	page.add_child(_build_bottom())


func _build_team_column(team: int, title: String) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	var header := HBoxContainer.new()
	var label := _make_label(title, 20)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(label)
	if team == TeamSelection.ENEMY:
		header.add_child(_build_level_picker())
	column.add_child(header)
	if team == TeamSelection.ENEMY:
		_trainer_picker = OptionButton.new()
		for trainer in _trainers:
			_trainer_picker.add_item("Trainer: %s" % trainer.display_name)
		# Without focus: Enter (FIGHT) would also open its popup.
		_trainer_picker.focus_mode = Control.FOCUS_NONE
		var index := _trainers.find(_selection.trainer)
		if index < 0:
			# A trainer the picker does not offer: use the default, so both agree.
			_selection.trainer = load(DEFAULT_TRAINER) as TrainerProfile
			index = _trainers.find(_selection.trainer)
		_trainer_picker.select(index)
		_trainer_picker.item_selected.connect(_on_trainer_picked)
		column.add_child(_trainer_picker)
	for slot in _selection.get_slot_count(team):
		var card := SlotCard.new()
		card.setup(BeastActor.TEAM_COLORS[team], team == TeamSelection.OWN, _dummy_types)
		card.pressed.connect(_on_card_pressed.bind(team, slot))
		card.clear_pressed.connect(_on_clear_pressed.bind(team, slot))
		card.dummy_type_picked.connect(_on_dummy_type_picked.bind(slot))
		column.add_child(card)
		_cards[team].append(card)
	return column


## The middle column: the own beasts while an own slot is selected, the species roster (with
## Random and the training dummy) while an enemy slot is selected.
func _build_middle() -> VBoxContainer:
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_beast_list = _build_beast_list()
	column.add_child(_beast_list)
	_roster_list = _build_roster()
	column.add_child(_roster_list)
	return column


## The save's beasts as tiles; scrolls once the collection outgrows the column.
func _build_beast_list() -> VBoxContainer:
	var list := VBoxContainer.new()
	list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list.add_child(_make_label("Your beasts", 20))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var grid := GridContainer.new()
	grid.columns = ROSTER_COLUMNS
	for beast in _save.collection.get_beasts():
		var tile := RosterTile.new()
		tile.setup_beast(beast)
		tile.pressed.connect(_on_beast_tile_pressed.bind(beast))
		grid.add_child(tile)
		_beast_tiles[beast.id] = tile
	scroll.add_child(grid)
	list.add_child(scroll)
	return list


func _build_roster() -> VBoxContainer:
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(_make_label("Roster", 20))
	var grid := GridContainer.new()
	grid.columns = ROSTER_COLUMNS
	for species in _roster:
		var tile := RosterTile.new()
		tile.setup_species(species)
		tile.pressed.connect(_on_tile_pressed.bind(species))
		grid.add_child(tile)
		_tiles[species.id] = tile
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.add_child(grid)
	column.add_child(scroll)
	var extras := HBoxContainer.new()
	_random_tile = RosterTile.new()
	_random_tile.setup_text("Random", "enemy only: drawn at the start")
	_random_tile.pressed.connect(_on_random_pressed)
	extras.add_child(_random_tile)
	_dummy_tile = RosterTile.new()
	_dummy_tile.setup_text(_dummy.display_name, "enemy only: practice")
	_dummy_tile.pressed.connect(_on_dummy_pressed)
	extras.add_child(_dummy_tile)
	column.add_child(extras)
	return column


func _build_bottom() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	_loadout = LoadoutPanel.new()
	_loadout.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_loadout.ability_toggled.connect(_on_ability_toggled)
	_loadout.ability_hovered.connect(_on_ability_hovered)
	_loadout.reset_requested.connect(_on_reset)
	row.add_child(_loadout)
	_info = AbilityInfoBox.new()
	# Takes the row's spare width, so matchup lines wrap less and the row stays low.
	_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_info)
	var fight_box := VBoxContainer.new()
	fight_box.alignment = BoxContainer.ALIGNMENT_END
	var places := HBoxContainer.new()
	_collection = Button.new()
	_collection.text = "Collection"
	_collection.pressed.connect(_on_collection)
	_wild = Button.new()
	_wild.text = "Wild areas"
	_wild.pressed.connect(_on_wild)
	for button: Button in [_collection, _wild]:
		# Without focus: Enter (FIGHT) must not press it.
		button.focus_mode = Control.FOCUS_NONE
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		places.add_child(button)
	fight_box.add_child(places)
	_change_save = Button.new()
	_change_save.text = "Change save"
	# Without focus: Enter (FIGHT) must not press it.
	_change_save.focus_mode = Control.FOCUS_NONE
	_change_save.pressed.connect(_on_change_save)
	fight_box.add_child(_change_save)
	_problem = _make_label("", 14)
	_problem.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_problem.custom_minimum_size.x = FIGHT_SIZE.x
	fight_box.add_child(_problem)
	_fight = Button.new()
	_fight.text = "FIGHT (Enter)"
	_fight.custom_minimum_size = FIGHT_SIZE
	_fight.add_theme_font_size_override("font_size", 24)
	_fight.pressed.connect(_on_fight)
	fight_box.add_child(_fight)
	row.add_child(fight_box)
	return row


func _refresh() -> void:
	for team in [TeamSelection.OWN, TeamSelection.ENEMY]:
		for slot in _cards[team].size():
			var card: SlotCard = _cards[team][slot]
			card.show_member(_selection.get_member(team, slot))
			card.set_selected(
				team == _selection.get_selected_team() and slot == _selection.get_selected_slot()
			)
	var enemy_selected := _selection.get_selected_team() == TeamSelection.ENEMY
	_beast_list.visible = not enemy_selected
	_roster_list.visible = enemy_selected
	for tile: RosterTile in _beast_tiles.values():
		tile.set_available(not _selection.is_used(tile.species, tile.beast))
	for tile: RosterTile in _tiles.values():
		tile.set_available(not _selection.is_used(tile.species))
	_random_tile.set_available(enemy_selected)
	_dummy_tile.set_available(enemy_selected)
	_loadout.show_member(_selection.get_selected_member(), not enemy_selected)
	_problem.text = _selection.get_fight_problem()
	_fight.disabled = not _problem.text.is_empty()


## The enemy's level picker (1–256) in its title row: one beast level for the whole enemy team.
func _build_level_picker() -> SpinBox:
	var picker := SpinBox.new()
	picker.min_value = StatFormula.MIN_LEVEL
	picker.max_value = StatFormula.MAX_LEVEL
	picker.step = 1
	picker.prefix = "Level"
	picker.value = _selection.get_level(TeamSelection.ENEMY)
	picker.value_changed.connect(_on_level_changed)
	# Every control here is FOCUS_NONE so that Enter starts the fight, but the SpinBox's text
	# field keeps focus after typing and would swallow the next Enter: give the focus back.
	# (Releasing it also applies the typed value.)
	picker.get_line_edit().text_submitted.connect(
		func(_text: String) -> void: picker.get_line_edit().release_focus()
	)
	_enemy_level = picker
	return picker


func _on_level_changed(value: float) -> void:
	_selection.set_level(TeamSelection.ENEMY, roundi(value))
	_show_selected_beast()


## Shows the stats of the selected beast (see [method _stats_of]), or the hint when the selected
## slot is empty, random or a training dummy.
func _show_selected_beast() -> void:
	var member := _selection.get_selected_member()
	if member == null or member.random or member.species.training_dummy:
		_info.clear()
		return
	_info.show_beast(member.species, _stats_of(member, _selection.get_selected_team()))


## A collection beast's real stats (level, IVs, training, ailments); an enemy's placeholder stats
## at the enemy level (its genome is rolled when the battle starts).
func _stats_of(member: TeamMember, team: int) -> StatBlock:
	var beast := member.beast
	if beast != null:
		return StatBlock.compute(
			member.species,
			beast.level,
			_stat_config,
			beast.get_ivs(),
			beast.training,
			beast.get_defects()
		)
	return StatBlock.compute(member.species, _selection.get_level(team), _stat_config)


func _on_card_pressed(team: int, slot: int) -> void:
	_selection.select(team, slot)
	_show_selected_beast()
	_refresh()


func _on_clear_pressed(team: int, slot: int) -> void:
	_selection.clear_slot(team, slot)
	if team == TeamSelection.OWN:
		_commit()
	_show_selected_beast()
	_refresh()


func _on_tile_pressed(species: BeastSpeciesData) -> void:
	if _selection.put_species(species):
		_show_selected_beast()
		_refresh()


func _on_beast_tile_pressed(beast: BeastInstance) -> void:
	if _selection.put_beast(beast):
		_commit()
		_show_selected_beast()
		_refresh()


func _on_random_pressed() -> void:
	if _selection.put_random():
		_show_selected_beast()
		_refresh()


func _on_dummy_pressed() -> void:
	var start_type: CreatureTypeData = _dummy_types[0]
	for creature_type in _dummy_types:
		if creature_type.id == DEFAULT_DUMMY_TYPE:
			start_type = creature_type
	if _selection.put_dummy(_dummy, start_type):
		_show_selected_beast()
		_refresh()


func _on_dummy_type_picked(dummy_type: CreatureTypeData, slot: int) -> void:
	_selection.set_dummy_type(slot, dummy_type)
	_show_selected_beast()
	_refresh()


func _on_trainer_picked(index: int) -> void:
	_selection.trainer = _trainers[index]


func _on_ability_toggled(ability: AbilityData) -> void:
	if _selection.toggle_ability(ability):
		_commit()
		_refresh()


## Shows [param ability] of the selected beast against every slot of the other team.
func _on_ability_hovered(ability: AbilityData) -> void:
	var member := _selection.get_selected_member()
	if member == null or member.random:
		return
	var other := 1 - _selection.get_selected_team()
	var opponents := []
	for slot in _selection.get_slot_count(other):
		opponents.append(_selection.get_member(other, slot))
	var stats := _stats_of(member, _selection.get_selected_team())
	_info.show_ability(
		ability,
		member.species.creature_types,
		opponents,
		_chart,
		_heal_decay,
		stats.cooldown_factor
	)


func _on_reset() -> void:
	_selection.reset_loadout()
	_commit()
	_refresh()


func _on_fight() -> void:
	if not _selection.get_fight_problem().is_empty():
		return
	var session := get_node_or_null(SESSION_PATH)
	if session == null:
		push_error("TeamSelectScreen: no GameSession to start the battle")
		return
	_commit()
	session.start_battle(_selection.to_battle_setup())


func _on_change_save() -> void:
	var session := get_node_or_null(SESSION_PATH)
	if session != null:
		session.go_to_save_select()


func _on_collection() -> void:
	var session := _park_selection()
	if session != null:
		session.go_to_collection()


func _on_wild() -> void:
	var session := _park_selection()
	if session != null:
		session.go_to_wild()


## Saves the own team and parks the whole selection in the session: it comes back like after a
## battle (spec §8.4). Returns the session; null without one.
func _park_selection() -> Node:
	var session := get_node_or_null(SESSION_PATH)
	if session != null:
		_commit()
		session.battle_setup = _selection.to_battle_setup()
	return session


## Writes the own team into the active save and saves it (spec §6.5); does nothing for the
## unsaved starter collection of a screen started without a save.
func _commit() -> void:
	var session := get_node_or_null(SESSION_PATH)
	if session == null or session.save_data != _save:
		return
	_save.team = CollectionTeam.ids_of(_selection)
	session.save()


func _make_label(text: String, font_size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	return label
