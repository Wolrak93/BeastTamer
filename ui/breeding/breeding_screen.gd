class_name BreedingScreen
extends Control
## The breeding screen (Breeding spec §9.1): the own beasts on the left, the picked pair in the
## middle, the eggs on the right. The only place that changes the save here: laying and hatching
## are autosaved. "Back (Esc)" returns to the collection.

const BACKGROUND := Color(0.1, 0.11, 0.14)
const MARGIN := 16
const LIST_COLUMNS := 2
const LIST_WIDTH := 300
## Room for the sex and the reason why a beast is blocked.
const TILE_EXTRA_HEIGHT := 60
const EGGS_WIDTH := 240

## Returns the Unix time. Test seam.
var clock := func() -> int: return int(Time.get_unix_time_from_system())

var _save: SaveData
var _stat_config: StatConfig
var _xp_config: XpConfig
var _genetics: GeneticsConfig
var _rng := RandomNumberGenerator.new()
var _pair := BreedingPair.new()
var _list := BeastListPanel.new()
var _pair_panel := PairPanel.new()
var _egg_panel := EggPanel.new()
var _dialog := HatchedDialog.new()
var _back := Button.new()


func _ready() -> void:
	_rng.randomize()
	_stat_config = load(BeastActor.STAT_CONFIG_PATH) as StatConfig
	_xp_config = load(XpConfig.PATH) as XpConfig
	_genetics = load(GeneticsConfig.PATH) as GeneticsConfig
	_save = ActiveSave.of(self, Roster.load_species(), _stat_config, _xp_config, _genetics)
	_build()
	_show_beasts()
	_show_eggs()
	_show_pair()
	var timer := Timer.new()
	timer.timeout.connect(tick)
	add_child(timer)
	timer.start(1.0)


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel"):
		return
	get_viewport().set_input_as_handled()
	if _dialog.visible:
		_dialog.close()
	else:
		_on_back()


## Updates the remaining times; runs every second.
func tick() -> void:
	var now: int = clock.call()
	if _save.sync_egg_clocks(now):
		ActiveSave.persist(self, _save)
	_egg_panel.update_time(now)


func get_list() -> BeastListPanel:
	return _list


func get_pair_panel() -> PairPanel:
	return _pair_panel


func get_egg_panel() -> EggPanel:
	return _egg_panel


func get_dialog() -> HatchedDialog:
	return _dialog


func get_back_button() -> Button:
	return _back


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
	var columns := HBoxContainer.new()
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	columns.add_theme_constant_override("separation", 24)
	page.add_child(columns)
	_list.columns = LIST_COLUMNS
	_list.show_sex = true
	_list.tile_extra_height = TILE_EXTRA_HEIGHT
	_list.custom_minimum_size.x = LIST_WIDTH
	_list.beast_selected.connect(_on_beast_clicked)
	columns.add_child(_list)
	_pair_panel.setup(_stat_config)
	_pair_panel.breed_requested.connect(_on_breed)
	_pair_panel.swap_requested.connect(_on_swap)
	columns.add_child(_pair_panel)
	_egg_panel.setup(_genetics)
	_egg_panel.custom_minimum_size.x = EGGS_WIDTH
	_egg_panel.hatch_requested.connect(_on_hatch)
	columns.add_child(_egg_panel)
	_back.text = "Back (Esc)"
	_back.focus_mode = Control.FOCUS_NONE
	_back.pressed.connect(_on_back)
	page.add_child(_back)
	_dialog.setup(_stat_config)
	add_child(_dialog)


func _show_beasts() -> void:
	_list.show_beasts(_save.collection.get_beasts(), [])


func _show_eggs() -> void:
	_egg_panel.show_eggs(_save.eggs, _save.collection, clock.call())


## Shows the picks in the middle and, in the list, who is picked and who cannot be.
func _show_pair() -> void:
	_pair_panel.show_pair(_pair)
	var bound := _save.get_bound_ids()
	var reasons := {}
	for beast in _save.collection.get_beasts():
		var problem := _pair.problem_of(beast, bound)
		if problem != BreedingRules.Problem.NONE:
			reasons[beast.id] = BreedingRules.describe(problem)
	_list.set_blocked(reasons)
	_list.select_all(_pair.get_ids())


func _on_beast_clicked(beast: BeastInstance) -> void:
	_pair.toggle(beast)
	_show_pair()


func _on_swap() -> void:
	_pair.swap()
	_show_pair()


func _on_breed() -> void:
	if not _pair.is_complete():
		return
	var egg := Breeding.breed(
		_pair.first,
		_pair.second,
		_save.get_bound_ids(),
		clock.call(),
		_rng,
		_stat_config,
		_xp_config,
		_genetics
	)
	if egg == null:
		return
	_save.eggs.append(egg)
	ActiveSave.persist(self, _save)
	_pair.clear()
	_show_eggs()
	_show_pair()


func _on_hatch(egg: Egg) -> void:
	var beast := _save.hatch(egg, clock.call(), _genetics)
	if beast == null:
		return
	ActiveSave.persist(self, _save)
	_show_beasts()
	_show_eggs()
	_show_pair()
	_dialog.present(beast)


func _on_back() -> void:
	var session := get_node_or_null(ActiveSave.SESSION_PATH)
	if session != null:
		session.go_to_collection()
