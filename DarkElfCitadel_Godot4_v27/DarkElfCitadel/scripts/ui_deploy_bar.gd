extends Control

signal start_wave_requested
signal back_to_war_room_requested
signal auto_place_requested
signal clear_all_requested
signal reroll_map_requested
signal pick_hero_requested(hero_id: String)
signal pick_tower_type_requested(tower_type: String)

var _status_lbl: Label
var _heroes_row: HBoxContainer
var _towers_row: HBoxContainer
var _start_btn: Button
var _top_panel: PanelContainer
var _battle_ref: Node = null

func _ready() -> void:
	_build_ui()
	GameState.state_changed.connect(_on_state_changed)

func set_battle_ref(b: Node) -> void:
	_battle_ref = b

func _on_state_changed() -> void:
	if visible: refresh()

func _style(bg: Color, border: Color, bw: int = 2, rad: int = 6, pad_x: int = 8, pad_y: int = 5) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg; sb.border_color = border
	sb.set_border_width_all(bw); sb.set_corner_radius_all(rad)
	sb.content_margin_left = pad_x; sb.content_margin_right = pad_x
	sb.content_margin_top = pad_y; sb.content_margin_bottom = pad_y
	return sb

func _apply_btn_style(btn: Button, bg: Color, border: Color, text_col: Color, bw: int = 1) -> void:
	btn.add_theme_stylebox_override("normal", _style(bg, border, bw, 5, 8, 4))
	btn.add_theme_stylebox_override("hover", _style(bg.lightened(0.14), border.lightened(0.20), bw, 5, 8, 4))
	btn.add_theme_stylebox_override("pressed", _style(bg.darkened(0.15), Color("#fde047"), maxi(1, bw), 5, 8, 4))
	btn.add_theme_stylebox_override("disabled", _style(Color("#191428"), Color("#475569"), 1, 5, 8, 4))
	btn.add_theme_color_override("font_color", text_col)
	btn.add_theme_color_override("font_hover_color", Color.WHITE)
	btn.add_theme_color_override("font_disabled_color", Color("#94a3b8"))

func _build_ui() -> void:
	# AUTO-HEIGHT TOP DEPLOYMENT BAR (Wraps its 2 compact rows cleanly — zero wasted vertical band!)
	_top_panel = PanelContainer.new()
	_top_panel.anchor_left = 0.0; _top_panel.anchor_right = 1.0
	_top_panel.anchor_top = 0.0; _top_panel.anchor_bottom = 0.0
	_top_panel.offset_left = 8; _top_panel.offset_right = -8
	_top_panel.offset_top = 6; _top_panel.offset_bottom = 0
	_top_panel.grow_vertical = Control.GROW_DIRECTION_END
	_top_panel.add_theme_stylebox_override("panel", _style(Color(0.08, 0.06, 0.14, 0.94), Color("#9333ea"), 2, 7, 10, 6))
	add_child(_top_panel)

	var v: VBoxContainer = VBoxContainer.new()
	v.add_theme_constant_override("separation", 5)
	_top_panel.add_child(v)

	# Row 1: Title + Status + Right-Aligned Action Buttons
	var r1: HBoxContainer = HBoxContainer.new()
	r1.add_theme_constant_override("separation", 6)
	v.add_child(r1)

	var t_lbl: Label = Label.new()
	t_lbl.text = "DEPLOY"
	t_lbl.add_theme_font_size_override("font_size", 13)
	t_lbl.add_theme_color_override("font_color", Color("#f5d0fe"))
	r1.add_child(t_lbl)

	_status_lbl = Label.new()
	_status_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_status_lbl.add_theme_font_size_override("font_size", 11)
	_status_lbl.add_theme_color_override("font_color", Color("#7dd3fc"))
	r1.add_child(_status_lbl)

	var reroll_b: Button = Button.new()
	reroll_b.text = "Re-Roll Map"
	reroll_b.add_theme_font_size_override("font_size", 11)
	_apply_btn_style(reroll_b, Color("#2a1647"), Color("#a855f7"), Color("#e9d5ff"))
	reroll_b.pressed.connect(func(): reroll_map_requested.emit())
	r1.add_child(reroll_b)

	var auto_b: Button = Button.new()
	auto_b.text = "Auto"
	auto_b.tooltip_text = "Auto-place remaining Heroes & Towers"
	auto_b.add_theme_font_size_override("font_size", 11)
	_apply_btn_style(auto_b, Color("#13263d"), Color("#38bdf8"), Color("#bae6fd"))
	auto_b.pressed.connect(func(): auto_place_requested.emit())
	r1.add_child(auto_b)

	var clr_b: Button = Button.new()
	clr_b.text = "Clear"
	clr_b.add_theme_font_size_override("font_size", 11)
	_apply_btn_style(clr_b, Color("#36151c"), Color("#f87171"), Color("#fecaca"))
	clr_b.pressed.connect(func(): clear_all_requested.emit())
	r1.add_child(clr_b)

	var back_b: Button = Button.new()
	back_b.text = "War Room"
	back_b.add_theme_font_size_override("font_size", 11)
	_apply_btn_style(back_b, Color("#33230f"), Color("#fbbf24"), Color("#fde68a"))
	back_b.pressed.connect(func(): back_to_war_room_requested.emit())
	r1.add_child(back_b)

	_start_btn = Button.new()
	_start_btn.text = "START W1 [Space]"
	_start_btn.custom_minimum_size = Vector2(138, 26)
	_start_btn.add_theme_font_size_override("font_size", 12)
	_apply_btn_style(_start_btn, Color("#143824"), Color("#4ade80"), Color("#bbf7d0"), 2)
	_start_btn.pressed.connect(func(): start_wave_requested.emit())
	r1.add_child(_start_btn)

	# Row 2: Compact Pill Trays for Heroes & Wall Towers (no stretched half-screen buttons!)
	var r2: HBoxContainer = HBoxContainer.new()
	r2.add_theme_constant_override("separation", 8)
	v.add_child(r2)

	var h_lbl: Label = Label.new()
	h_lbl.text = "HEROES:"
	h_lbl.add_theme_font_size_override("font_size", 11)
	h_lbl.add_theme_color_override("font_color", Color("#f472b6"))
	r2.add_child(h_lbl)

	_heroes_row = HBoxContainer.new()
	_heroes_row.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_heroes_row.add_theme_constant_override("separation", 5)
	r2.add_child(_heroes_row)

	var mid_div: VSeparator = VSeparator.new()
	r2.add_child(mid_div)

	var tw_lbl: Label = Label.new()
	tw_lbl.text = "TOWERS:"
	tw_lbl.add_theme_font_size_override("font_size", 11)
	tw_lbl.add_theme_color_override("font_color", Color("#38bdf8"))
	r2.add_child(tw_lbl)

	_towers_row = HBoxContainer.new()
	_towers_row.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_towers_row.add_theme_constant_override("separation", 5)
	r2.add_child(_towers_row)

	var end_spacer: Control = Control.new()
	end_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r2.add_child(end_spacer)

	# COMPACT BOTTOM HINT
	var bot_p: PanelContainer = PanelContainer.new()
	bot_p.anchor_left = 0.5; bot_p.anchor_right = 0.5
	bot_p.anchor_top = 1.0; bot_p.anchor_bottom = 1.0
	bot_p.offset_left = -320; bot_p.offset_right = 320
	bot_p.offset_top = -32; bot_p.offset_bottom = -6
	bot_p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bot_p.add_theme_stylebox_override("panel", _style(Color(0.06, 0.05, 0.11, 0.88), Color("#4c356e"), 1, 5, 10, 4))
	add_child(bot_p)

	var hint: Label = Label.new()
	hint.text = "L-Click: Place / Move / Swap  •  R-Click: Unplace  •  WASD / Scroll: Pan & Zoom  •  Space: Begin!"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	hint.add_theme_font_size_override("font_size", 10)
	hint.add_theme_color_override("font_color", Color("#e2e8f0"))
	bot_p.add_child(hint)

func refresh() -> void:
	var unplaced_h: int = GameState.get_unplaced_heroes().size()
	var rem_t: int = GameState.get_remaining_wall_towers()
	var max_t: int = GameState.get_max_wall_towers()
	var sel_mode: String = str(_battle_ref.get("deploy_mode")) if _battle_ref != null else ""
	var sel_id: String = str(_battle_ref.get("deploy_id")) if _battle_ref != null else ""

	if sel_mode == "hero":
		_status_lbl.text = "Moving %s — Click any Purple Hero Pad" % str(GameData.HEROES[sel_id]["name"])
	elif sel_mode == "tower_new" or sel_mode == "tower_move":
		_status_lbl.text = "Placing %s — Click any Cyan Wall Socket" % str(GameData.WALL_TOWER_TYPES[sel_id]["name"])
	else:
		_status_lbl.text = "Heroes Left: %d | Towers Left: %d/%d (Click placed units to move)" % [unplaced_h, rem_t, max_t]

	for ch in _heroes_row.get_children(): ch.queue_free()
	for hid in GameState.get_unlocked_hero_ids():
		var hdef: Dictionary = GameData.HEROES[hid]
		var placed: bool = GameState.get_hero_slot_idx(hid) >= 0
		var b: Button = Button.new()
		b.icon = SpriteBank.get_part(str(hdef["head_part"]))
		b.expand_icon = true
		b.custom_minimum_size = Vector2(118, 28)
		b.add_theme_font_size_override("font_size", 11)
		b.text = "%s%s" % [str(hdef["name"]).split(" ")[1], " [OK]" if placed else " [+]"]
		var h_dr: Vector2i = GameState.get_hero_damage_range(hid, false)
		var h_st: Dictionary = GameState.get_hero_combat_stats(hid)
		var r_st: Dictionary = GameState.get_retinue_combat_stats(hid)
		b.tooltip_text = "HERO — %s: %s-%s Dmg | %.2fs CD | %d%% Crit | Rng %d\nRETINUE — %dx %s: %s-%s Dmg | %.2fs CD | %s HP | Rng %d" % [
			str(hdef["name"]), GameData.fmt_num(float(h_dr.x)), GameData.fmt_num(float(h_dr.y)),
			float(h_st["cooldown"]), int(round(float(h_st["crit"]) * 100.0)), int(round(float(h_st["range"]))),
			int(r_st["count"]), str(r_st["name"]),
			GameData.fmt_num(float(r_st["min_dmg"])), GameData.fmt_num(float(r_st["max_dmg"])),
			float(r_st["cooldown"]), GameData.fmt_num(float(r_st["max_hp"])), int(round(float(r_st["range"])))
		]
		if sel_mode == "hero" and sel_id == hid:
			_apply_btn_style(b, Color("#3b2d0c"), Color("#fde047"), Color("#fef08a"), 2)
		elif placed:
			_apply_btn_style(b, Color("#152c22"), Color("#4ade80"), Color("#dcfce7"), 1)
		else:
			_apply_btn_style(b, Color("#311535"), Color("#f472b6"), Color("#fbcfe8"), 1)
		b.pressed.connect(func(): pick_hero_requested.emit(hid))
		_heroes_row.add_child(b)

	for ch in _towers_row.get_children(): ch.queue_free()
	for ttype in ["tesla", "ballista", "mortar", "frost"]:
		var tdef: Dictionary = GameData.WALL_TOWER_TYPES[ttype]
		var unlocked: bool = GameState.is_tower_type_unlocked(ttype)
		var b2: Button = Button.new()
		b2.icon = SpriteBank.get_tex(str(tdef["sprite"]))
		b2.expand_icon = true
		b2.custom_minimum_size = Vector2(104, 28)
		b2.add_theme_font_size_override("font_size", 11)
		b2.tooltip_text = "%s\n%s" % [str(tdef["name"]), str(tdef["desc"])]
		if unlocked:
			b2.text = "%s (%d)" % [str(tdef["short"]), rem_t]
			b2.disabled = (rem_t <= 0 and not (sel_mode == "tower_move"))
			if (sel_mode == "tower_new" or sel_mode == "tower_move") and sel_id == ttype:
				_apply_btn_style(b2, Color("#3b2d0c"), Color("#fde047"), Color("#fef08a"), 2)
			else:
				var tc: Color = Color(str(tdef["color"]))
				_apply_btn_style(b2, Color("#142236"), tc, Color("#e0f2fe"), 1)
		else:
			b2.text = "%s [LOCK]" % str(tdef["short"])
			b2.disabled = true
			_apply_btn_style(b2, Color("#191428"), Color("#475569"), Color("#94a3b8"), 1)
		b2.pressed.connect(func(): pick_tower_type_requested.emit(ttype))
		_towers_row.add_child(b2)

	var sel_w: int = GameState.get_selected_checkpoint(GameState.active_faction)
	_start_btn.text = "START W%d [Space]" % sel_w
