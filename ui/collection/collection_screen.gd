class_name CollectionScreen
extends Control
## The collection screen (Individual beasts spec §8.4): the own beasts on the left, the selected
## beast's details on the right, the debug tools below them in debug builds. The only place
## that changes the collection here: every change (name, focus, release, generator) is
## autosaved (§6.5). "Breeding" and "Mage" open their screens, "Back (Esc)" returns to the team
## select.

const BACKGROUND := Color(0.1, 0.11, 0.14)
const MARGIN := 16

## Whether the generator and allele view are built; set before the screen enters the tree.
var show_debug_tools := OS.is_debug_build()

var _save: SaveData
var _roster: Array[BeastSpeciesData] = []
var _stat_config: StatConfig
var _xp_config: XpConfig
var _genetics: GeneticsConfig
var _selected: BeastInstance
## Id of the beast the open release dialog asks about (0 = none).
var _pending_release_id := 0
var _list := BeastListPanel.new()
var _detail := BeastDetailPanel.new()
var _debug: DebugPanel
var _back := Button.new()
var _breeding := Button.new()
var _mage := Button.new()
var _confirm := ConfirmationDialog.new()


func _ready() -> void:
	_roster = Roster.load_all()
	_stat_config = load(BeastActor.STAT_CONFIG_PATH) as StatConfig
	_xp_config = load(XpConfig.PATH) as XpConfig
	_genetics = load(GeneticsConfig.PATH) as GeneticsConfig
	_save = ActiveSave.of(self, Roster.load_species(), _stat_config, _xp_config, _genetics)
	_build()
	_refresh_list()
	var shown := _list.get_shown_beasts()
	_select(shown[0] if not shown.is_empty() else null)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_on_back()


func get_list() -> BeastListPanel:
	return _list


func get_detail() -> BeastDetailPanel:
	return _detail


## The generator and allele view; null when [member show_debug_tools] was false.
func get_debug_panel() -> DebugPanel:
	return _debug


func get_back_button() -> Button:
	return _back


func get_breeding_button() -> Button:
	return _breeding


func get_mage_button() -> Button:
	return _mage


func get_confirm_dialog() -> ConfirmationDialog:
	return _confirm


func get_selected_beast() -> BeastInstance:
	return _selected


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
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.beast_selected.connect(_select)
	columns.add_child(_list)
	columns.add_child(_build_right_column())
	page.add_child(columns)
	var buttons := HBoxContainer.new()
	_breeding.text = "Breeding"
	_breeding.pressed.connect(_on_breeding)
	_mage.text = "Mage"
	_mage.pressed.connect(_on_mage)
	_back.text = "Back (Esc)"
	_back.pressed.connect(_on_back)
	for button: Button in [_breeding, _mage, _back]:
		button.focus_mode = Control.FOCUS_NONE
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		buttons.add_child(button)
	page.add_child(buttons)
	_confirm.confirmed.connect(_on_release_confirmed)
	add_child(_confirm)


## The details and debug tools; they scroll when the window is too low, so "Back" stays visible.
func _build_right_column() -> ScrollContainer:
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var column := VBoxContainer.new()
	scroll.add_child(column)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 24)
	_detail.setup(_stat_config, _xp_config)
	_detail.name_confirmed.connect(_on_name_confirmed)
	_detail.focus_changed.connect(_on_focus_changed)
	_detail.release_requested.connect(_on_release_requested)
	column.add_child(_detail)
	if show_debug_tools:
		_debug = DebugPanel.new()
		_debug.setup(_roster)
		_debug.create_requested.connect(_on_create_requested)
		_debug.finish_eggs_requested.connect(_on_finish_eggs)
		_debug.coins_requested.connect(_on_debug_coins)
		column.add_child(_debug)
	return scroll


## Shows [param beast] (null = none) in the details and the allele view, pressed in, in the list.
func _select(beast: BeastInstance) -> void:
	# Confirms a name still being typed first: the new details may name that beast as a parent.
	_detail.get_name_edit().release_focus()
	_selected = beast
	_list.select(beast.id if beast != null else 0)
	if beast == null:
		_detail.clear()
		if _debug != null:
			_debug.clear_genome()
		return
	_detail.show_beast(
		beast,
		_save.is_in_team(beast.id),
		_save.is_bound(beast.id),
		Kinship.describe_parents(beast, _save.collection)
	)
	if _debug != null:
		_debug.show_genome(beast)


func _refresh_list() -> void:
	_list.show_beasts(_save.collection.get_beasts(), _save.team)


## Applies a confirmed name to [param beast], the beast it was typed for. That beast may already be
## deselected: the detail panel confirms a typed name before it switches beasts.
func _on_name_confirmed(beast: BeastInstance, text: String) -> void:
	if _save.collection.find(beast.id) != beast:
		return  # released meanwhile
	var cleaned := NicknameRules.clean(text)
	if cleaned == beast.nickname:
		if beast == _selected:
			_detail.get_name_edit().text = cleaned
		return
	beast.nickname = cleaned
	ActiveSave.persist(self, _save)
	_refresh_list()
	if beast == _selected:
		_select(_selected)


func _on_focus_changed(stat: int) -> void:
	if _selected == null or stat == _selected.focus:
		return
	_selected.set_focus(stat, _stat_config)
	ActiveSave.persist(self, _save)
	_select(_selected)


func _on_release_requested() -> void:
	if _selected == null or _save.is_in_team(_selected.id) or _save.is_bound(_selected.id):
		return
	_pending_release_id = _selected.id
	_confirm.dialog_text = "Release %s? It is gone for good." % _selected.get_display_name()
	_confirm.popup_centered()


func _on_release_confirmed() -> void:
	var id := _pending_release_id
	_pending_release_id = 0
	if id == 0 or not _save.release(id):
		return
	ActiveSave.persist(self, _save)
	_refresh_list()
	var shown := _list.get_shown_beasts()
	_select(shown[0] if not shown.is_empty() else null)


func _on_create_requested(species: BeastSpeciesData, level: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	# Generated beasts are wild ones: they can have defective genes.
	var beast := BeastInstance.create(
		species, level, rng, _stat_config, _xp_config, _genetics, true
	)
	_save.collection.add(beast)
	ActiveSave.persist(self, _save)
	_refresh_list()
	_select(beast)


func _on_finish_eggs() -> void:
	if _save.eggs.is_empty():
		return
	for egg in _save.eggs:
		egg.laid_at = 0
	ActiveSave.persist(self, _save)


func _on_breeding() -> void:
	# See _on_back.
	_detail.get_name_edit().release_focus()
	var session := get_node_or_null(ActiveSave.SESSION_PATH)
	if session != null:
		session.go_to_breeding()


func _on_debug_coins() -> void:
	_save.inventory.earn(DebugPanel.COINS)
	ActiveSave.persist(self, _save)


func _on_mage() -> void:
	# See _on_back.
	_detail.get_name_edit().release_focus()
	var session := get_node_or_null(ActiveSave.SESSION_PATH)
	if session != null:
		session.go_to_mage()


func _on_back() -> void:
	# A name still being typed is only confirmed when the field loses focus; do it before leaving.
	_detail.get_name_edit().release_focus()
	var session := get_node_or_null(ActiveSave.SESSION_PATH)
	if session != null:
		session.go_to_team_select()
