class_name DamageMeterPanel
extends PanelContainer
## Practice battle readout (Cycle 2 spec §7): damage dealt to training dummies in total and
## per second over the last DamageMeter.WINDOW seconds.

const FONT_SIZE := 18

var _label: Label


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label = Label.new()
	_label.add_theme_font_size_override("font_size", FONT_SIZE)
	add_child(_label)
	set_values(0, 0.0)


func set_values(total: int, dps: float) -> void:
	_label.text = (
		"Training dummy\nDamage: %d\nDPS (last %d s): %.1f\nEsc: leave"
		% [total, int(DamageMeter.WINDOW), dps]
	)


func get_text() -> String:
	return _label.text
