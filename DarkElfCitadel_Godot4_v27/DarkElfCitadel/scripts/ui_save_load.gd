extends Control

signal close_requested
signal loaded_slot_succeeded

var allow_saving: bool = true
var _title_lbl: Label
var _slots_box: VBoxContainer

func _ready() -> void:
	_build_ui()

func _style(bg: Color, border: Color, rad: int = 8) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg; sb.border_color = border
	sb.set_border_width_all(2); sb.set_corner_radius_all(rad); sb.set_content_margin_all(16)
	return sb

func _build_ui() -> void:
	var dim: ColorRect = ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.03, 0.02, 0.07, 0.86)
	add_child(dim)

	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var card: PanelContainer = PanelContainer.new()
	card.custom_minimum_size = Vector2(640, 440)
	card.add_theme_stylebox_override("panel", _style(Color("#151026"), Color("#38bdf8"), 10))
	center.add_child(card)

	var v: VBoxContainer = VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	card.add_child(v)

	var hdr: HBoxContainer = HBoxContainer.new()
	v.add_child(hdr)
	_title_lbl = Label.new()
	_title_lbl.text = "SAVE & LOAD CAMPAIGN"
	_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_lbl.add_theme_font_size_override("font_size", 19)
	_title_lbl.add_theme_color_override("font_color", Color("#38bdf8"))
	hdr.add_child(_title_lbl)

	var close_b: Button = Button.new()
	close_b.text = "Close"
	close_b.pressed.connect(func(): close_requested.emit())
	hdr.add_child(close_b)

	v.add_child(HSeparator.new())

	_slots_box = VBoxContainer.new()
	_slots_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_slots_box.add_theme_constant_override("separation", 10)
	v.add_child(_slots_box)

func open_panel(can_save: bool) -> void:
	allow_saving = can_save
	_title_lbl.text = "SAVE & LOAD CAMPAIGN" if can_save else "LOAD SAVED CAMPAIGN"
	refresh()

func refresh() -> void:
	for ch in _slots_box.get_children(): ch.queue_free()

	for sid in GameState.SAVE_SLOTS:
		var info: Dictionary = GameState.get_slot_summary(sid)
		var exists: bool = bool(info.get("exists", false))
		var pretty: String = sid.to_upper().replace("_", " ")

		var row_card: PanelContainer = PanelContainer.new()
		var sb: StyleBoxFlat = StyleBoxFlat.new()
		sb.bg_color = Color("#1d1633") if exists else Color("#120e1f")
		sb.border_color = Color("#4ade80") if exists else Color("#332a4a")
		sb.set_border_width_all(1); sb.set_corner_radius_all(6); sb.set_content_margin_all(10)
		row_card.add_theme_stylebox_override("panel", sb)
		_slots_box.add_child(row_card)

		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		row_card.add_child(row)

		var lbl: Label = Label.new()
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.add_theme_font_size_override("font_size", 12)
		if exists:
			lbl.text = "%s — %s (Wave %d)\nWall T%d  |  %d Nodes  |  %d Gold  |  Saved: %s" % [
				pretty, str(info["faction_name"]), int(info["wave"]),
				int(info["wall_tier"]), int(info["nodes"]), int(info["gold"]), str(info["date_str"])
			]
			lbl.add_theme_color_override("font_color", Color("#f8fafc"))
		else:
			lbl.text = "%s — [EMPTY SLOT]" % pretty
			lbl.add_theme_color_override("font_color", Color("#64748b"))
		row.add_child(lbl)

		if allow_saving and sid != "autosave":
			var save_b: Button = Button.new()
			save_b.text = "Save"
			save_b.custom_minimum_size = Vector2(72, 34)
			save_b.modulate = Color("#4ade80")
			save_b.pressed.connect(_on_save.bind(sid))
			row.add_child(save_b)

		var load_b: Button = Button.new()
		load_b.text = "Load"
		load_b.custom_minimum_size = Vector2(72, 34)
		load_b.disabled = not exists
		load_b.modulate = Color("#38bdf8") if exists else Color.WHITE
		load_b.pressed.connect(_on_load.bind(sid))
		row.add_child(load_b)

		if exists:
			var del_b: Button = Button.new()
			del_b.text = "Del"
			del_b.custom_minimum_size = Vector2(48, 34)
			del_b.modulate = Color("#f87171")
			del_b.pressed.connect(_on_delete.bind(sid))
			row.add_child(del_b)

func _on_save(sid: String) -> void:
	GameState.save_to_slot(sid, true)
	refresh()

func _on_load(sid: String) -> void:
	if GameState.load_from_slot(sid):
		loaded_slot_succeeded.emit()

func _on_delete(sid: String) -> void:
	GameState.delete_slot(sid)
	refresh()
