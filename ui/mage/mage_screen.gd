class_name MageScreen
extends Control
## The mage who sells seal stones (Obtaining beasts spec §6.3): the coins, and one row per kind of
## seal with its level, price, the number owned and "Buy". Every purchase is autosaved. "Back (Esc)"
## returns to the screen the player came from.

const BACKGROUND := Color(0.1, 0.11, 0.14)
const COINS_COLOR := Color(1.0, 0.85, 0.3)
const MARGIN := 16
const COLUMN_GAP := 32
const ROW_GAP := 16

var _save: SaveData
var _coins := Label.new()
var _grid := GridContainer.new()
var _back := Button.new()
var _seals: Array[SealData] = []
## SealData id -> its Labels (name, level, price, number owned).
var _labels := {}
## SealData id -> its "Buy" button.
var _buttons := {}


func _ready() -> void:
	_save = ActiveSave.of(
		self,
		Roster.load_species(),
		load(BeastActor.STAT_CONFIG_PATH) as StatConfig,
		load(XpConfig.PATH) as XpConfig,
		load(GeneticsConfig.PATH) as GeneticsConfig
	)
	_seals = SealCatalog.load_seals()
	_build()
	_refresh()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_on_back()


func get_coins_text() -> String:
	return _coins.text


## The texts of the row of [param seal_id], separated by " · ".
func get_row_text(seal_id: StringName) -> String:
	var texts := PackedStringArray()
	for label: Label in _labels[seal_id]:
		texts.append(label.text)
	return " · ".join(texts)


func get_buy_button(seal_id: StringName) -> Button:
	return _buttons[seal_id]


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
	margin.add_child(page)
	var content := VBoxContainer.new()
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.alignment = BoxContainer.ALIGNMENT_CENTER
	content.add_theme_constant_override("separation", ROW_GAP)
	page.add_child(content)
	var title := Label.new()
	title.text = "Mage"
	title.add_theme_font_size_override("font_size", 28)
	var hint := Label.new()
	hint.text = "A seal stone binds one beast you defeated in the wild."
	_coins.add_theme_font_size_override("font_size", 20)
	_coins.add_theme_color_override("font_color", COINS_COLOR)
	for label: Label in [title, hint, _coins]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		content.add_child(label)
	_grid.columns = 5
	_grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_grid.add_theme_constant_override("h_separation", COLUMN_GAP)
	_grid.add_theme_constant_override("v_separation", ROW_GAP)
	content.add_child(_grid)
	for seal in _seals:
		_add_row(seal)
	_back.text = "Back (Esc)"
	_back.focus_mode = Control.FOCUS_NONE
	_back.pressed.connect(_on_back)
	page.add_child(_back)


func _add_row(seal: SealData) -> void:
	var labels: Array[Label] = []
	for text: String in [
		seal.display_name, "Binds up to level %d" % seal.max_level, "%d coins" % seal.price, ""
	]:
		var label := Label.new()
		label.text = text
		labels.append(label)
		_grid.add_child(label)
	_labels[seal.id] = labels
	var buy := Button.new()
	buy.text = "Buy"
	buy.focus_mode = Control.FOCUS_NONE
	buy.pressed.connect(_on_buy.bind(seal))
	_grid.add_child(buy)
	_buttons[seal.id] = buy


## Shows the coins and the numbers owned, and which seals the coins reach for.
func _refresh() -> void:
	_coins.text = "Coins: %d" % _save.inventory.get_coins()
	for seal in _seals:
		(_labels[seal.id].back() as Label).text = "Owned: %d" % _save.inventory.count_of(seal.id)
		(_buttons[seal.id] as Button).disabled = not _save.inventory.can_buy(seal)


func _on_buy(seal: SealData) -> void:
	if not _save.inventory.buy(seal):
		return
	ActiveSave.persist(self, _save)
	_refresh()


func _on_back() -> void:
	var session := get_node_or_null(ActiveSave.SESSION_PATH)
	if session != null:
		session.leave_mage()
