extends Control

var _on_jump_camera: Callable
var _on_open_intel: Callable
var _on_end_run: Callable
var _on_trigger_skill: Callable
var _battle_ref: Node = null

var _top_bar: PanelContainer
var _res_labels: Dictionary = {}
var _wave_label: Label
var _gate_label: Label
var _corpse_label: Label
var _speed_btn: Button
var _pause_btn: Button
var _sfx_btn: Button
var _stance_btn: Button
var _skill_btns: Array[Button] = []
var _toast_box: VBoxContainer

# Upgraded Auto-Height Live Hero vs Retinue / Tower Inspector Card
var _insp_panel: PanelContainer
var _insp_title: Label
var _insp_sub: Label
var _insp_icon: TextureRect
var _insp_pri_box: PanelContainer
var _insp_pri_hdr: Label
var _insp_pri_metrics: Label
var _insp_pri_stats: Label
var _insp_sec_box: PanelContainer
var _insp_sec_hdr: Label
var _insp_sec_metrics: Label
var _insp_sec_stats: Label
var _insp_share_box: VBoxContainer
var _insp_share_lbl: Label
var _insp_share_bar: Control
var _insp_hero_share: float = 0.5
var _insp_hero_col: Color = Color("#e879f9")
var _last_insp_mode: String = ""

func _ready() -> void:
	_build_ui()
	GameState.state_changed.connect(_refresh)
	GameState.notification_pushed.connect(_push_toast)
	_refresh()

func setup_callbacks(jump_cb: Callable, intel_cb: Callable, end_run_cb: Callable, skill_cb: Callable, battle_node: Node) -> void:
	_on_jump_camera = jump_cb
	_on_open_intel = intel_cb
	_on_end_run = end_run_cb
	_on_trigger_skill = skill_cb
	_battle_ref = battle_node

func _make_panel_style(bg: Color, border: Color, bw: int = 1, pad_x: int = 8, pad_y: int = 4) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg; sb.border_color = border
	sb.set_border_width_all(bw); sb.set_corner_radius_all(5)
	sb.content_margin_left = pad_x; sb.content_margin_right = pad_x
	sb.content_margin_top = pad_y; sb.content_margin_bottom = pad_y
	return sb

func _build_ui() -> void:
	_top_bar = PanelContainer.new()
	_top_bar.anchor_left = 0.0; _top_bar.anchor_right = 1.0
	_top_bar.anchor_top = 0.0; _top_bar.anchor_bottom = 0.0
	_top_bar.offset_left = 0; _top_bar.offset_right = 0
	_top_bar.offset_top = 0; _top_bar.offset_bottom = 0
	_top_bar.grow_vertical = Control.GROW_DIRECTION_END
	_top_bar.add_theme_stylebox_override("panel", _make_panel_style(Color(0.08, 0.06, 0.13, 0.92), Color("#4c356e")))
	add_child(_top_bar)

	var top_vbox: VBoxContainer = VBoxContainer.new()
	top_vbox.add_theme_constant_override("separation", 3)
	_top_bar.add_child(top_vbox)

	var row1: HBoxContainer = HBoxContainer.new()
	row1.add_theme_constant_override("separation", 7)
	top_vbox.add_child(row1)

	_wave_label = Label.new()
	_wave_label.add_theme_font_size_override("font_size", 13)
	_wave_label.add_theme_color_override("font_color", Color("#f8fafc"))
	row1.add_child(_wave_label)

	_gate_label = Label.new()
	_gate_label.add_theme_font_size_override("font_size", 12)
	_gate_label.add_theme_color_override("font_color", Color("#c084fc"))
	row1.add_child(_gate_label)

	_corpse_label = Label.new()
	_corpse_label.add_theme_font_size_override("font_size", 11)
	_corpse_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_corpse_label.add_theme_color_override("font_color", Color("#f87171"))
	row1.add_child(_corpse_label)

	var spacer: Control = Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row1.add_child(spacer)

	_sfx_btn = Button.new()
	_sfx_btn.text = "SFX: ON"
	_sfx_btn.pressed.connect(_toggle_sfx)
	row1.add_child(_sfx_btn)

	_speed_btn = Button.new()
	_speed_btn.text = "1x"
	_speed_btn.pressed.connect(_cycle_speed)
	row1.add_child(_speed_btn)

	_pause_btn = Button.new()
	_pause_btn.text = "Pause"
	_pause_btn.pressed.connect(_toggle_pause)
	row1.add_child(_pause_btn)

	var intel_btn: Button = Button.new()
	intel_btn.text = "Intel [I]"
	intel_btn.modulate = Color("#38bdf8")
	intel_btn.pressed.connect(_emit_intel)
	row1.add_child(intel_btn)

	var end_btn: Button = Button.new()
	end_btn.text = "End Run"
	end_btn.modulate = Color("#fbbf24")
	end_btn.pressed.connect(_emit_end_run)
	row1.add_child(end_btn)

	var row2: HBoxContainer = HBoxContainer.new()
	row2.add_theme_constant_override("separation", 6)
	top_vbox.add_child(row2)

	for rk in GameData.RESOURCES:
		var lbl: Label = Label.new()
		lbl.add_theme_font_size_override("font_size", 10)
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		lbl.add_theme_color_override("font_color", Color(str(GameData.RESOURCE_META[rk]["color"])))
		row2.add_child(lbl)
		_res_labels[rk] = lbl

	# BOTTOM-LEFT COMPACT TACTICAL SKILL & RETINUE STANCE BAR
	var tac_panel: PanelContainer = PanelContainer.new()
	tac_panel.anchor_left = 0.0; tac_panel.anchor_right = 0.0
	tac_panel.anchor_top = 1.0; tac_panel.anchor_bottom = 1.0
	tac_panel.offset_left = 10; tac_panel.offset_right = 560
	tac_panel.offset_top = -44; tac_panel.offset_bottom = -8
	tac_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.08, 0.06, 0.13, 0.88), Color("#7e22ce")))
	add_child(tac_panel)

	var tac_row: HBoxContainer = HBoxContainer.new()
	tac_row.add_theme_constant_override("separation", 6)
	tac_panel.add_child(tac_row)

	var skill_cols: Array[Color] = [Color("#f0abfc"), Color("#38bdf8"), Color("#f43f5e"), Color("#c084fc")]
	var skill_labels: Array[String] = ["[1] Volley", "[2] Overcharge", "[3] Rally", "[4] Iron Nets"]
	for i in range(4):
		var sb_btn: Button = Button.new()
		sb_btn.text = skill_labels[i]
		sb_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sb_btn.add_theme_font_size_override("font_size", 11)
		sb_btn.modulate = skill_cols[i]
		sb_btn.pressed.connect(_emit_skill.bind(i))
		tac_row.add_child(sb_btn)
		_skill_btns.append(sb_btn)

	_stance_btn = Button.new()
	_stance_btn.text = "[R] Hunt"
	_stance_btn.custom_minimum_size = Vector2(96, 0)
	_stance_btn.add_theme_font_size_override("font_size", 11)
	_stance_btn.modulate = Color("#4ade80")
	_stance_btn.pressed.connect(_cycle_stance)
	tac_row.add_child(_stance_btn)

	# BOTTOM-RIGHT CAMERA QUICK-SNAP BAR
	var cam_panel: PanelContainer = PanelContainer.new()
	cam_panel.anchor_left = 1.0; cam_panel.anchor_right = 1.0
	cam_panel.anchor_top = 1.0; cam_panel.anchor_bottom = 1.0
	cam_panel.offset_left = -354; cam_panel.offset_right = -10
	cam_panel.offset_top = -44; cam_panel.offset_bottom = -8
	cam_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.08, 0.06, 0.13, 0.85), Color("#4c356e")))
	add_child(cam_panel)

	var cam_row: HBoxContainer = HBoxContainer.new()
	cam_row.add_theme_constant_override("separation", 6)
	cam_panel.add_child(cam_row)

	for item in [["courtyard", "Fortress"], ["gate", "Wall"], ["village", "Village"], ["overview", "Full Map"]]:
		var b: Button = Button.new()
		b.text = str(item[1])
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 11)
		b.pressed.connect(_emit_jump.bind(str(item[0])))
		cam_row.add_child(b)

	# AUTO-HEIGHT LIVE HERO vs RETINUE / TOWER KILL & DPS INSPECTOR CARD
	_insp_panel = PanelContainer.new()
	_insp_panel.anchor_left = 0.0; _insp_panel.anchor_right = 0.0
	_insp_panel.anchor_top = 1.0; _insp_panel.anchor_bottom = 1.0
	_insp_panel.offset_left = 10; _insp_panel.offset_right = 382
	_insp_panel.offset_top = -52; _insp_panel.offset_bottom = -52
	_insp_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_insp_panel.visible = false
	_insp_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.07, 0.05, 0.13, 0.95), Color("#fbbf24"), 2, 8, 6))
	add_child(_insp_panel)

	var iv: VBoxContainer = VBoxContainer.new()
	iv.add_theme_constant_override("separation", 4)
	_insp_panel.add_child(iv)

	var ih: HBoxContainer = HBoxContainer.new()
	ih.add_theme_constant_override("separation", 7)
	iv.add_child(ih)

	_insp_icon = TextureRect.new()
	_insp_icon.custom_minimum_size = Vector2(28, 28)
	_insp_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ih.add_child(_insp_icon)

	var title_v: VBoxContainer = VBoxContainer.new()
	title_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_v.add_theme_constant_override("separation", 0)
	ih.add_child(title_v)

	_insp_title = Label.new()
	_insp_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_insp_title.add_theme_font_size_override("font_size", 13)
	_insp_title.add_theme_color_override("font_color", Color("#fde047"))
	title_v.add_child(_insp_title)

	_insp_sub = Label.new()
	_insp_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_insp_sub.add_theme_font_size_override("font_size", 10)
	_insp_sub.add_theme_color_override("font_color", Color("#cbd5e1"))
	title_v.add_child(_insp_sub)

	var iclose: Button = Button.new()
	iclose.text = "X"
	iclose.custom_minimum_size = Vector2(24, 22)
	iclose.add_theme_font_size_override("font_size", 10)
	iclose.pressed.connect(_close_inspector)
	ih.add_child(iclose)

	# Box 1: Primary Unit (Hero-Only / Retinue Soldier / Tower)
	_insp_pri_box = PanelContainer.new()
	_insp_pri_box.add_theme_stylebox_override("panel", _make_panel_style(Color("#151026"), Color("#a855f7"), 1, 7, 4))
	iv.add_child(_insp_pri_box)

	var pv: VBoxContainer = VBoxContainer.new()
	pv.add_theme_constant_override("separation", 1)
	_insp_pri_box.add_child(pv)

	_insp_pri_hdr = Label.new()
	_insp_pri_hdr.add_theme_font_size_override("font_size", 10)
	_insp_pri_hdr.add_theme_color_override("font_color", Color("#e879f9"))
	pv.add_child(_insp_pri_hdr)

	_insp_pri_metrics = Label.new()
	_insp_pri_metrics.add_theme_font_size_override("font_size", 11)
	_insp_pri_metrics.add_theme_color_override("font_color", Color("#f8fafc"))
	pv.add_child(_insp_pri_metrics)

	_insp_pri_stats = Label.new()
	_insp_pri_stats.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_insp_pri_stats.add_theme_font_size_override("font_size", 10)
	_insp_pri_stats.add_theme_color_override("font_color", Color("#cbd5e1"))
	pv.add_child(_insp_pri_stats)

	# Box 2: Companion Unit (Retinue Squad when Hero selected / Parent Hero when Retinue selected)
	_insp_sec_box = PanelContainer.new()
	_insp_sec_box.add_theme_stylebox_override("panel", _make_panel_style(Color("#0f1a29"), Color("#38bdf8"), 1, 7, 4))
	iv.add_child(_insp_sec_box)

	var sv: VBoxContainer = VBoxContainer.new()
	sv.add_theme_constant_override("separation", 1)
	_insp_sec_box.add_child(sv)

	_insp_sec_hdr = Label.new()
	_insp_sec_hdr.add_theme_font_size_override("font_size", 10)
	_insp_sec_hdr.add_theme_color_override("font_color", Color("#7dd3fc"))
	sv.add_child(_insp_sec_hdr)

	_insp_sec_metrics = Label.new()
	_insp_sec_metrics.add_theme_font_size_override("font_size", 11)
	_insp_sec_metrics.add_theme_color_override("font_color", Color("#e0f2fe"))
	sv.add_child(_insp_sec_metrics)

	_insp_sec_stats = Label.new()
	_insp_sec_stats.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_insp_sec_stats.add_theme_font_size_override("font_size", 10)
	_insp_sec_stats.add_theme_color_override("font_color", Color("#93c5fd"))
	sv.add_child(_insp_sec_stats)

	# Combined Damage Share Bar (Hero vs Retinue)
	_insp_share_box = VBoxContainer.new()
	_insp_share_box.add_theme_constant_override("separation", 2)
	iv.add_child(_insp_share_box)

	_insp_share_lbl = Label.new()
	_insp_share_lbl.add_theme_font_size_override("font_size", 10)
	_insp_share_lbl.add_theme_color_override("font_color", Color("#fde68a"))
	_insp_share_box.add_child(_insp_share_lbl)

	_insp_share_bar = Control.new()
	_insp_share_bar.custom_minimum_size = Vector2(0, 7)
	_insp_share_bar.draw.connect(_draw_share_bar)
	_insp_share_box.add_child(_insp_share_bar)

	# BOUNDED, NON-CLIPPING TOAST STACK
	_toast_box = VBoxContainer.new()
	_toast_box.anchor_left = 1.0; _toast_box.anchor_right = 1.0
	_toast_box.offset_left = -372; _toast_box.offset_right = -12; _toast_box.offset_top = 74
	_toast_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_toast_box)

func _draw_share_bar() -> void:
	var sz: Vector2 = _insp_share_bar.size
	if sz.x <= 1.0: return
	var split_x: float = sz.x * clampf(_insp_hero_share, 0.0, 1.0)
	_insp_share_bar.draw_rect(Rect2(Vector2.ZERO, sz), Color("#1e293b"))
	if split_x > 0.5:
		_insp_share_bar.draw_rect(Rect2(0.0, 0.0, split_x, sz.y), _insp_hero_col)
	if sz.x - split_x > 0.5:
		_insp_share_bar.draw_rect(Rect2(split_x, 0.0, sz.x - split_x, sz.y), Color("#38bdf8"))
	_insp_share_bar.draw_rect(Rect2(Vector2.ZERO, sz), Color("#0b0712"), false, 1.0)

func _process(_delta: float) -> void:
	if not visible or _battle_ref == null or not _battle_ref.has_method("get_skill_status"):
		return
	if _top_bar != null and _toast_box != null:
		_toast_box.offset_top = _top_bar.size.y + 8.0
	var states: Array = _battle_ref.call("get_skill_status")
	for i in range(mini(states.size(), _skill_btns.size())):
		var st: Dictionary = states[i]
		var btn: Button = _skill_btns[i]
		var cd: float = float(st["cd"])
		var act: float = float(st["active"])
		if act > 0.0:
			btn.text = "%s (%.1fs!)" % [str(st["name"]), act]
			btn.disabled = true
		elif cd > 0.0:
			btn.text = "%s (%.0fs)" % [str(st["name"]), ceil(cd)]
			btn.disabled = true
		else:
			btn.text = str(st["name"])
			btn.disabled = false
	if _battle_ref.has_method("get_inspected_unit_stats"):
		var info: Dictionary = _battle_ref.call("get_inspected_unit_stats")
		if info.is_empty():
			_insp_panel.visible = false
			_last_insp_mode = ""
		else:
			_update_inspector(info)

func _update_inspector(info: Dictionary) -> void:
	_insp_panel.visible = true
	var kind: String = str(info["kind"])
	var hcol: Color = info["color"]
	_insp_title.text = str(info["name"])
	_insp_title.add_theme_color_override("font_color", hcol)
	_insp_sub.text = str(info.get("extra", ""))
	var ic_p: String = str(info.get("icon_tex", ""))
	if bool(info.get("is_part_icon", false)):
		_insp_icon.texture = SpriteBank.get_part(ic_p)
	elif ic_p != "":
		_insp_icon.texture = SpriteBank.get_tex(ic_p)

	if kind == "hero" and info.has("retinue"):
		var ret: Dictionary = info["retinue"]
		_insp_pri_box.add_theme_stylebox_override("panel", _make_panel_style(Color("#171029"), hcol, 1, 7, 4))
		_insp_pri_hdr.text = "HERO ONLY (100% Gear & Branch)"
		_insp_pri_hdr.add_theme_color_override("font_color", hcol)
		_insp_pri_metrics.text = "Live DPS: %s  |  Avg: %s  |  Kills: %d  |  Dmg: %s" % [
			GameData.fmt_num(float(info["live_dps"])), GameData.fmt_num(float(info["avg_dps"])),
			int(info["kills"]), GameData.fmt_num(float(info["total_dmg"]))
		]
		_insp_pri_stats.text = str(info.get("stat_line", ""))

		var status_s: String = "%d/%d alive" % [int(ret["alive"]), int(ret["count"])]
		if int(ret["alive"]) < int(ret["count"]) and float(ret["respawn_eta"]) > 0.0:
			status_s += " (next %.1fs)" % float(ret["respawn_eta"])
		_insp_sec_box.visible = true
		_insp_sec_box.add_theme_stylebox_override("panel", _make_panel_style(Color("#0f1a29"), Color("#38bdf8"), 1, 7, 4))
		_insp_sec_hdr.text = "RETINUE SQUAD: %s (%s) — HP %s/%s" % [
			str(ret["name"]), status_s,
			GameData.fmt_num(float(ret["hp_cur"])), GameData.fmt_num(float(ret["hp_max"]))
		]
		_insp_sec_hdr.add_theme_color_override("font_color", Color("#7dd3fc"))
		_insp_sec_metrics.text = "Live DPS: %s  |  Avg: %s  |  Kills: %d  |  Dmg: %s" % [
			GameData.fmt_num(float(ret["live_dps"])), GameData.fmt_num(float(ret["avg_dps"])),
			int(ret["kills"]), GameData.fmt_num(float(ret["total_dmg"]))
		]
		_insp_sec_stats.text = str(ret.get("stat_line", ""))

		_insp_share_box.visible = true
		_insp_hero_share = float(info.get("hero_share", 0.5))
		_insp_hero_col = hcol
		var h_pct: int = int(round(_insp_hero_share * 100.0))
		_insp_share_lbl.text = "Combined: %s Dmg (%d Kills | %s Live DPS) — Hero %d%% / Retinue %d%%" % [
			GameData.fmt_num(float(info.get("comb_dmg", 0.0))), int(info.get("comb_kills", 0)),
			GameData.fmt_num(float(info.get("comb_live_dps", 0.0))), h_pct, 100 - h_pct
		]
		_insp_share_bar.queue_redraw()

	elif kind == "retinue" and info.has("parent_hero"):
		var ph: Dictionary = info["parent_hero"]
		_insp_pri_box.add_theme_stylebox_override("panel", _make_panel_style(Color("#0f1a29"), Color("#38bdf8"), 1, 7, 4))
		_insp_pri_hdr.text = "THIS RETINUE SOLDIER"
		_insp_pri_hdr.add_theme_color_override("font_color", Color("#7dd3fc"))
		_insp_pri_metrics.text = "Live DPS: %s  |  Avg: %s  |  Kills: %d  |  Dmg: %s" % [
			GameData.fmt_num(float(info["live_dps"])), GameData.fmt_num(float(info["avg_dps"])),
			int(info["kills"]), GameData.fmt_num(float(info["total_dmg"]))
		]
		_insp_pri_stats.text = str(info.get("stat_line", ""))

		_insp_sec_box.visible = true
		_insp_sec_box.add_theme_stylebox_override("panel", _make_panel_style(Color("#171029"), Color("#e879f9"), 1, 7, 4))
		_insp_sec_hdr.text = "PARENT HERO: %s (Hero Only)" % str(ph["name"])
		_insp_sec_hdr.add_theme_color_override("font_color", Color("#f0abfc"))
		_insp_sec_metrics.text = "Live DPS: %s  |  Avg: %s  |  Kills: %d  |  Dmg: %s" % [
			GameData.fmt_num(float(ph["live_dps"])), GameData.fmt_num(float(ph["avg_dps"])),
			int(ph["kills"]), GameData.fmt_num(float(ph["total_dmg"]))
		]
		_insp_sec_stats.text = str(ph.get("stat_line", ""))

		_insp_share_box.visible = true
		_insp_hero_share = float(ph.get("hero_share", 0.5))
		_insp_hero_col = Color("#e879f9")
		var hp2: int = int(round(_insp_hero_share * 100.0))
		_insp_share_lbl.text = "Hero vs Full Squad: %s Dmg — Hero %d%% / Retinue %d%% (%s Dmg, %d Kills)" % [
			GameData.fmt_num(float(ph.get("comb_dmg", 0.0))), hp2, 100 - hp2,
			GameData.fmt_num(float(ph.get("squad_dmg", 0.0))), int(ph.get("squad_kills", 0))
		]
		_insp_share_bar.queue_redraw()

	else:
		_insp_pri_box.add_theme_stylebox_override("panel", _make_panel_style(Color("#151026"), hcol, 1, 7, 4))
		_insp_pri_hdr.text = "TOWER / TURRET OUTPUT"
		_insp_pri_hdr.add_theme_color_override("font_color", hcol)
		_insp_pri_metrics.text = "Live DPS: %s  |  Avg: %s  |  Kills: %d  |  Dmg: %s" % [
			GameData.fmt_num(float(info["live_dps"])), GameData.fmt_num(float(info["avg_dps"])),
			int(info["kills"]), GameData.fmt_num(float(info["total_dmg"]))
		]
		var st_s: String = str(info.get("stat_line", ""))
		_insp_pri_stats.text = (st_s + " | Rng %d" % int(info["range"])) if st_s != "" else ("Range: %d" % int(info["range"]))
		_insp_sec_box.visible = false
		_insp_share_box.visible = false

	if _last_insp_mode != kind:
		_last_insp_mode = kind
		_insp_panel.reset_size()

func _emit_jump(target: String) -> void:
	if _on_jump_camera.is_valid(): _on_jump_camera.call(target)

func _emit_intel() -> void:
	if _on_open_intel.is_valid(): _on_open_intel.call()

func _emit_end_run() -> void:
	if _on_end_run.is_valid(): _on_end_run.call()

func _emit_skill(idx: int) -> void:
	if _on_trigger_skill.is_valid(): _on_trigger_skill.call(idx)

func _cycle_stance() -> void:
	var s: String = GameState.cycle_retinue_stance()
	AudioManager.play("horn", -14.0, 0.12, 0.1)
	_push_toast("Retinue Stance: %s" % s.to_upper(), Color("#4ade80"))

func _toggle_sfx() -> void:
	var m: bool = AudioManager.toggle_mute()
	_sfx_btn.text = "SFX: OFF" if m else "SFX: ON"

func _cycle_speed() -> void:
	if GameState.game_speed < 1.5: GameState.game_speed = 2.0
	elif GameState.game_speed < 3.0: GameState.game_speed = 3.0
	else: GameState.game_speed = 1.0
	_speed_btn.text = "%dx" % int(GameState.game_speed)

func _toggle_pause() -> void:
	GameState.is_paused = not GameState.is_paused
	_pause_btn.text = "Resume" if GameState.is_paused else "Pause"

func _refresh() -> void:
	var fdef: Dictionary = GameData.FACTIONS[GameState.active_faction]
	var tier: int = clampi(int(floor(float(GameState.current_wave - 1) / 20.0)) + 1, 1, 4)
	_wave_label.text = "W%d | %s (T%d)" % [GameState.current_wave, str(fdef["faction_name"]), tier]
	_gate_label.text = "GATE %s/%s | Twr:%d(x%d)" % [
		GameData.fmt_num(GameState.gate_hp), GameData.fmt_num(GameState.gate_max_hp),
		GameState.get_placed_tower_count(), GameState.get_tesla_chain_count()
	]
	_corpse_label.text = "Wgn:%d(%d) | Cap:%d/%d" % [
		GameState.get_corpse_wagon_count(), GameState.get_corpse_wagon_capacity(),
		GameState.get_total_slaves(), GameState.get_max_slaves()
	]
	_pause_btn.text = "Resume" if GameState.is_paused else "Pause"
	var st_lbl: String = "Hunt"
	if GameState.retinue_stance == "guard": st_lbl = "Guard Wall"
	elif GameState.retinue_stance == "skirmish": st_lbl = "Skirmish"
	_stance_btn.text = "[R] " + st_lbl

	var rates: Dictionary = GameState.get_production_rates()
	for rk in _res_labels.keys():
		var lbl: Label = _res_labels[rk]
		var amt: int = int(floor(float(GameState.resources.get(rk, 0.0))))
		var rps: float = float(rates.get(rk, 0.0))
		var nm: String = str(GameData.RESOURCE_META[rk]["name"])
		var short_nm: String = nm.substr(0, 4) if nm.length() > 5 else nm
		if rk == "corpses": short_nm = "Corp"
		if rk == "food": short_nm = "Flesh"
		if absf(rps) >= 0.05:
			lbl.text = "%s:%s(%s%s)" % [short_nm, GameData.fmt_num(float(amt)), "+" if rps > 0.0 else "", GameData.fmt_num(rps)]
		else:
			lbl.text = "%s:%s" % [short_nm, GameData.fmt_num(float(amt))]

func _push_toast(msg: String, color: Color) -> void:
	if _toast_box.get_child_count() >= 4:
		_toast_box.get_child(0).queue_free()
	var p: PanelContainer = PanelContainer.new()
	p.custom_minimum_size = Vector2(340, 0)
	p.add_theme_stylebox_override("panel", _make_panel_style(Color(0.09, 0.07, 0.15, 0.92), color))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l: Label = Label.new()
	l.text = msg
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", 11)
	l.add_theme_color_override("font_color", color)
	p.add_child(l); _toast_box.add_child(p)
	var tw: Tween = create_tween()
	tw.tween_interval(2.8); tw.tween_property(p, "modulate:a", 0.0, 0.45); tw.tween_callback(p.queue_free)

func _close_inspector() -> void:
	if _battle_ref != null and _battle_ref.has_method("clear_inspected_unit"):
		_battle_ref.call("clear_inspected_unit")
	_insp_panel.visible = false
	_last_insp_mode = ""
