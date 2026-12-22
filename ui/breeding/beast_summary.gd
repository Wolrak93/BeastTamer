class_name BeastSummary
extends VBoxContainer
## One beast at a glance (Breeding spec §9.1): role, portrait, name, species, sex, level, size and
## colour, ailments and the nine IVs. Used for both parents and for a hatched beast.

const PORTRAIT_SIZE := 112

var _stat_config: StatConfig
var _role := Label.new()
var _portrait := PortraitFrame.new()
var _title := Label.new()
var _info := Label.new()
var _ailments := Label.new()
var _ivs := GridContainer.new()
## In Stat.Type order.
var _iv_labels: Array[Label] = []


func _init() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_portrait.custom_minimum_size = Vector2.ONE * PORTRAIT_SIZE
	_portrait.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_title.add_theme_font_size_override("font_size", 18)
	_info.add_theme_font_size_override("font_size", 14)
	_ailments.add_theme_font_size_override("font_size", 14)
	_ailments.add_theme_color_override("font_color", BeastDetailPanel.AILMENT_COLOR)
	add_child(_role)
	add_child(_portrait)
	for label: Label in [_role, _title, _info, _ailments]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		if label != _role:
			add_child(label)
	set_ivs_per_row(1)
	_ivs.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_ivs.add_theme_constant_override("h_separation", 16)
	for stat in Stat.all():
		var stat_name := Label.new()
		stat_name.text = "%s IV" % Stat.display_name(stat)
		_ivs.add_child(stat_name)
		var value := Label.new()
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_ivs.add_child(value)
		_iv_labels.append(value)
	add_child(_ivs)


## [param stat_config]: the penalty in the ailment texts. Call before show_beast.
func setup(stat_config: StatConfig) -> void:
	_stat_config = stat_config


## How many IVs stand side by side; more make the summary lower and wider.
func set_ivs_per_row(count: int) -> void:
	_ivs.columns = count * 2


## [param role]: a line above the portrait, e.g. "Mother"; "" = no such line.
func show_beast(beast: BeastInstance, role: String = "", look_right: bool = true) -> void:
	assert(_stat_config != null, "Call setup first")
	_role.text = role
	_role.visible = not role.is_empty()
	_portrait.show_beast(beast, look_right)
	_title.text = beast.get_display_name()
	_info.text = (
		"%s · %s · Level %d\n%s"
		% [
			beast.species.display_name,
			Sex.display_name(beast.sex),
			beast.level,
			BeastModel.appearance_of(beast.genome).describe(),
		]
	)
	_ailments.text = "\n".join(Ailments.describe(beast.get_defects(), _stat_config))
	_ailments.visible = not _ailments.text.is_empty()
	var ivs := beast.get_ivs()
	for stat in Stat.all():
		_iv_labels[stat].text = str(ivs[stat])
	_ivs.visible = true


## Shows only [param hint], no beast.
func show_hint(hint: String) -> void:
	_role.text = ""
	_role.visible = false
	_portrait.clear()
	_title.text = hint
	_info.text = ""
	_ailments.text = ""
	_ailments.visible = false
	_ivs.visible = false


func get_role() -> String:
	return _role.text


func get_title() -> String:
	return _title.text


func get_info() -> String:
	return _info.text


func get_ailment_text() -> String:
	return _ailments.text


func get_iv_text(stat: int) -> String:
	return _iv_labels[stat].text


## Null while only a hint is shown.
func get_portrait() -> BeastPortrait:
	return _portrait.get_portrait()
