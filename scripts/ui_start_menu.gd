extends Control

signal biome_selected(faction_id: String)
signal close_requested

var _selected_fid: String = "humans"
var _view_only_mid_run: bool = false
var _anim_t: float = 0.0
var _area_list: VBoxContainer
var _area_title: Label
var _area_meta: Label
var _area_lore: Label
var _area_tactical: Label
var _area_captive: Label
var _roster_row: HBoxContainer
var _unit_canvases: Array[Control] = []
var _action_btn: Button
var _back_btn: Button

func _ready() -> void:
	_selected_fid = GameState.active_faction
	_build_ui()
	refresh()

func open_briefing(is_mid_run: bool) -> void:
	_view_only_mid_run = is_mid_run
	_selected_fid = GameState.active_faction
	refresh()

func _process(delta: float) -> void:
	if visible:
		_anim_t += delta
		for c in _unit_canvases:
			if is_instance_valid(c): c.queue_redraw()

func _panel_style(bg: Color, border: Color, rad: int = 8) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg; sb.border_color = border
	sb.set_border_width_all(2); sb.set_corner_radius_all(rad); sb.set_content_margin_all(12)
	return sb

func _build_ui() -> void:
	var bg: ColorRect = ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color("#0c0914")
	add_child(bg)

	var margin: MarginContainer = MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 24); margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_top", 16); margin.add_theme_constant_override("margin_bottom", 16)
	add_child(margin)

	var root: VBoxContainer = VBoxContainer.new()
	root.add_theme_constant_override("separation", 12)
	margin.add_child(root)

	var header_panel: PanelContainer = PanelContainer.new()
	header_panel.add_theme_stylebox_override("panel", _panel_style(Color("#181129"), Color("#9333ea"), 10))
	root.add_child(header_panel)

	var hbox: HBoxContainer = HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 14)
	header_panel.add_child(hbox)

	var crest: TextureRect = TextureRect.new()
	crest.texture = SpriteBank.get_tex("citadel_portal")
	crest.custom_minimum_size = Vector2(58, 58)
	crest.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	hbox.add_child(crest)

	var title_v: VBoxContainer = VBoxContainer.new()
	title_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hbox.add_child(title_v)

	var title: Label = Label.new()
	title.text = "REALM BRIEFING & CITADEL RIFT PORTAL"
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Color("#f5d0fe"))
	title_v.add_child(title)

	var subtitle: Label = Label.new()
	subtitle.text = "Inspect enemy unit formations, bosses, and corpse/captive specialties across all 8 realms. Viewing Intel mid-battle safely pauses your run!"
	subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	subtitle.add_theme_font_size_override("font_size", 12)
	subtitle.add_theme_color_override("font_color", Color("#cbd5e1"))
	title_v.add_child(subtitle)

	var split: HBoxContainer = HBoxContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 14)
	root.add_child(split)

	var left_p: PanelContainer = PanelContainer.new()
	left_p.custom_minimum_size = Vector2(345, 0)
	left_p.add_theme_stylebox_override("panel", _panel_style(Color("#130e21"), Color("#4c356e"), 8))
	split.add_child(left_p)

	var left_v: VBoxContainer = VBoxContainer.new()
	left_v.add_theme_constant_override("separation", 8)
	left_p.add_child(left_v)

	var l_hdr: Label = Label.new()
	l_hdr.text = "BIOMES & ENEMY SETTLEMENTS (8 REALMS)"
	l_hdr.add_theme_font_size_override("font_size", 13)
	l_hdr.add_theme_color_override("font_color", Color("#fbbf24"))
	left_v.add_child(l_hdr)

	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_v.add_child(scroll)

	_area_list = VBoxContainer.new()
	_area_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_area_list.add_theme_constant_override("separation", 6)
	scroll.add_child(_area_list)

	var right_p: PanelContainer = PanelContainer.new()
	right_p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_p.add_theme_stylebox_override("panel", _panel_style(Color("#151026"), Color("#7e22ce"), 8))
	split.add_child(right_p)

	var rv: VBoxContainer = VBoxContainer.new()
	rv.add_theme_constant_override("separation", 10)
	right_p.add_child(rv)

	_area_title = Label.new()
	_area_title.add_theme_font_size_override("font_size", 20)
	_area_title.add_theme_color_override("font_color", Color.WHITE)
	rv.add_child(_area_title)

	_area_meta = Label.new()
	_area_meta.add_theme_font_size_override("font_size", 13)
	_area_meta.add_theme_color_override("font_color", Color("#fbbf24"))
	rv.add_child(_area_meta)

	_area_lore = Label.new()
	_area_lore.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_area_lore.add_theme_font_size_override("font_size", 12)
	_area_lore.add_theme_color_override("font_color", Color("#e2e8f0"))
	rv.add_child(_area_lore)

	var dossier_hdr: Label = Label.new()
	dossier_hdr.text = "LORE ENEMY ROSTER FACED IN THIS REALM (Live Preview)"
	dossier_hdr.add_theme_font_size_override("font_size", 13)
	dossier_hdr.add_theme_color_override("font_color", Color("#f472b6"))
	rv.add_child(dossier_hdr)

	_roster_row = HBoxContainer.new()
	_roster_row.add_theme_constant_override("separation", 10)
	_roster_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rv.add_child(_roster_row)

	_area_tactical = Label.new()
	_area_tactical.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_area_tactical.add_theme_font_size_override("font_size", 12)
	_area_tactical.add_theme_color_override("font_color", Color("#7dd3fc"))
	rv.add_child(_area_tactical)

	_area_captive = Label.new()
	_area_captive.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_area_captive.add_theme_font_size_override("font_size", 12)
	_area_captive.add_theme_color_override("font_color", Color("#4ade80"))
	rv.add_child(_area_captive)

	var btn_row: HBoxContainer = HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 12)
	rv.add_child(btn_row)

	_back_btn = Button.new()
	_back_btn.custom_minimum_size = Vector2(240, 46)
	_back_btn.add_theme_font_size_override("font_size", 15)
	_back_btn.pressed.connect(func(): close_requested.emit())
	btn_row.add_child(_back_btn)

	_action_btn = Button.new()
	_action_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_action_btn.custom_minimum_size = Vector2(260, 46)
	_action_btn.add_theme_font_size_override("font_size", 15)
	_action_btn.pressed.connect(_on_action_pressed)
	btn_row.add_child(_action_btn)

func refresh() -> void:
	for ch in _area_list.get_children(): ch.queue_free()
	for fid in GameData.FACTIONS.keys():
		var fdef: Dictionary = GameData.FACTIONS[fid]
		var unlocked: bool = GameState.is_faction_unlocked(str(fid))
		var best_w: int = int(GameState.highest_wave_by_faction.get(fid, 0))
		var trophy: String = " ★" if bool(GameState.boss_trophies.get(fid, false)) else ""
		var active_s: String = " [HERE]" if str(fid) == GameState.active_faction else ""
		var btn: Button = Button.new()
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.custom_minimum_size = Vector2(0, 52)
		btn.icon = SpriteBank.get_tex("village_%s_hq" % str(fid))
		btn.expand_icon = true
		var lock_txt: String = "" if unlocked else " [LOCKED — W%d]" % int(fdef["unlock_wave"])
		btn.text = "%s%s%s\n%s | Best W%d%s" % [str(fdef["name"]), active_s, lock_txt, str(fdef["faction_name"]), best_w, trophy]
		if str(fid) == _selected_fid: btn.modulate = Color("#fde047")
		elif not unlocked: btn.modulate = Color(0.55, 0.55, 0.65, 0.85)
		btn.pressed.connect(_select_area.bind(str(fid)))
		_area_list.add_child(btn)
	_update_dossier()

func _select_area(fid: String) -> void:
	_selected_fid = fid
	refresh()

func _draw_lore_unit(canvas: Control, fid: String, arch: Dictionary, idx: int) -> void:
	var fdef: Dictionary = GameData.FACTIONS[fid]
	var sz: Vector2 = canvas.size
	var tier: int = mini(4, idx + 1)
	var pal: Dictionary = {"c": str(fdef["t1_armor"]), "hi": "#a8a29e", "dk": "#272329", "trim": "#d6d3d1", "sh": "", "glow": ""}
	if tier == 2: pal = {"c": "#64748b", "hi": "#cbd5e1", "dk": "#334155", "trim": "#e2e8f0", "sh": "shd_steel", "glow": ""}
	elif tier == 3: pal = {"c": "#b45309", "hi": "#fde047", "dk": "#713f12", "trim": "#fef08a", "sh": "shd_gold", "glow": "#fbbf24"}
	elif tier == 4: pal = {"c": "#3b0764", "hi": "#c084fc", "dk": "#1e1b4b", "trim": "#38bdf8", "sh": "shd_runic", "glow": "#e879f9"}

	var wtype_e: String = str(arch["wtype"])
	var sh_p: String = str(pal["sh"]) if (wtype_e == "sword" or wtype_e == "axe" or wtype_e == "spear") else ""
	var head_p: String = str(arch["head"]) if str(arch["head"]) != "" else "head_%s_t%d" % [fid, tier]
	var torso_p: String = str(arch["torso"]) if str(arch["torso"]) != "" else "torso_enemy_t%d" % tier
	var atk_c: float = fmod(_anim_t + float(idx) * 0.45, 2.0)
	var atk_a: float = clampf(1.0 - (atk_c / 0.55), 0.0, 1.0) if atk_c < 0.55 else 0.0
	var atk_v: int = int(floor(_anim_t / 2.0)) % 3
	var bp_u: Dictionary = GameData.get_body_profile(fid, str(arch.get("id", "")))
	var sc_u: float = 1.12

	UnitRenderer.draw_humanoid(canvas, Vector2(sz.x * 0.5, sz.y * 0.90), {
		"facing": -1.0, "scale": sc_u,
		"body_height_m": float(bp_u["height_m"]), "body_width_m": float(bp_u["width_m"]),
		"body_limb_m": float(bp_u["limb_m"]), "body_head_m": float(bp_u["head_m"]),
		"body_leg_m": float(bp_u["leg_m"]), "walk_phase": _anim_t * 5.0 + float(idx), "move_amt": 0.72, "idle_t": _anim_t,
		"atk_anim": atk_a, "atk_variant": atk_v, "aim_angle": PI,
		"weapon_type": wtype_e, "head_part": head_p, "torso_part": torso_p,
		"wpn_part": str(arch["wpn"]), "shield_part": sh_p, "wings_part": str(arch["wings"]),
		"body_style": str(arch["body"]), "is_flier": bool(arch["flier"]),
		"armor_c": str(pal["c"]), "armor_hi": str(pal["hi"]), "armor_dk": str(pal["dk"]),
		"trim_c": str(pal["trim"]), "cape_c": str(fdef["cape_c"]) if tier >= 2 else "",
		"glow_c": str(pal["glow"]), "armor_tier": tier
	})

func _update_dossier() -> void:
	var fdef: Dictionary = GameData.FACTIONS[_selected_fid]
	var unlocked: bool = GameState.is_faction_unlocked(_selected_fid)
	var best_w: int = int(GameState.highest_wave_by_faction.get(_selected_fid, 0))
	var trophy_s: String = "CAPTURED" if bool(GameState.boss_trophies.get(_selected_fid, false)) else "Uncaptured"

	_area_title.text = "%s  (%s)" % [str(fdef["name"]), str(fdef["faction_name"])]
	_area_meta.text = "Threat: %s   |   Highest Wave: %d   |   Boss: %s (%s)" % [str(fdef["difficulty"]), best_w, str(fdef["boss_name"]), trophy_s]
	_area_lore.text = str(fdef["lore"])
	_area_tactical.text = "Tactical Intel: %s" % str(fdef["tactical_note"])
	_area_captive.text = "Captive Specialty: %s   |   Boss Trophy Bonus: %s" % [str(fdef["specialty_label"]), str(fdef["trophy_desc"])]

	for ch in _roster_row.get_children(): ch.queue_free()
	_unit_canvases.clear()

	var roster: Array = GameData.FACTION_UNITS.get(_selected_fid, [])
	var border_cols: Array[Color] = [Color("#94a3b8"), Color("#38bdf8"), Color("#fbbf24"), Color("#e879f9")]
	for idx in range(roster.size()):
		var arch: Dictionary = roster[idx]; var bcol: Color = border_cols[idx % border_cols.size()]
		var card: PanelContainer = PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel", _panel_style(Color("#1d1633"), bcol, 6))
		_roster_row.add_child(card)
		var cv: VBoxContainer = VBoxContainer.new()
		cv.add_theme_constant_override("separation", 3)
		card.add_child(cv)
		var rlbl: Label = Label.new()
		rlbl.text = "%s (W%d+)" % [str(arch["role"]), int(arch["min_wave"])]
		rlbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		rlbl.add_theme_font_size_override("font_size", 10); rlbl.add_theme_color_override("font_color", bcol)
		cv.add_child(rlbl)
		var unit_box: Control = Control.new()
		unit_box.custom_minimum_size = Vector2(0, 108); unit_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
		unit_box.draw.connect(_draw_lore_unit.bind(unit_box, _selected_fid, arch, idx))
		cv.add_child(unit_box); _unit_canvases.append(unit_box)
		var ulbl: Label = Label.new()
		ulbl.text = str(arch["name"]); ulbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		ulbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		ulbl.add_theme_font_size_override("font_size", 11); ulbl.add_theme_color_override("font_color", Color("#f1f5f9"))
		cv.add_child(ulbl)

	if _view_only_mid_run:
		_back_btn.text = "RETURN TO BATTLE (WAVE %d)" % GameState.current_wave
		_back_btn.modulate = Color("#4ade80")
		_action_btn.visible = false
	else:
		_back_btn.text = "Back to War Room"
		_back_btn.modulate = Color.WHITE
		_action_btn.visible = true
		if _selected_fid == GameState.active_faction:
			_action_btn.text = "CITADEL ALREADY AT %s" % str(fdef["name"]).to_upper()
			_action_btn.disabled = true
			_action_btn.modulate = Color("#94a3b8")
		elif unlocked:
			_action_btn.text = "TELEPORT CITADEL TO %s" % str(fdef["name"]).to_upper()
			_action_btn.disabled = false
			_action_btn.modulate = Color("#38bdf8")
		else:
			_action_btn.text = "LOCKED — Reach Wave %d or Unlock in Spiderweb Tree" % int(fdef["unlock_wave"])
			_action_btn.disabled = true
			_action_btn.modulate = Color("#94a3b8")

func _on_action_pressed() -> void:
	biome_selected.emit(_selected_fid)
