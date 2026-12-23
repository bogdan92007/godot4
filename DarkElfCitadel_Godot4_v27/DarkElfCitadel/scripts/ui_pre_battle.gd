extends Control

signal launch_battle_requested
signal open_tab_requested(tab_key: String)
signal open_save_load_requested
signal title_screen_requested
signal inspect_citadel_requested

var _header_sub: Label
var _res_lbl: Label
var _realm_card_lbl: Label
var _realm_icon: TextureRect
var _fortress_lbl: Label
var _last_run_lbl: Label
var _cp_lbl: Label
var _cp_prev_btn: Button
var _cp_next_btn: Button
var _launch_btn: Button

func _ready() -> void:
	_build_ui()
	GameState.state_changed.connect(_on_state_changed)

func _on_state_changed() -> void:
	if visible: refresh()

func _style(bg: Color, border: Color, rad: int = 8) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg; sb.border_color = border
	sb.set_border_width_all(2); sb.set_corner_radius_all(rad); sb.set_content_margin_all(14)
	return sb

func _build_ui() -> void:
	var bg: ColorRect = ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.05, 0.04, 0.09, 0.94)
	add_child(bg)

	var margin: MarginContainer = MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_top", 18)
	margin.add_theme_constant_override("margin_bottom", 18)
	add_child(margin)

	var root: VBoxContainer = VBoxContainer.new()
	root.add_theme_constant_override("separation", 12)
	margin.add_child(root)

	# TOP BANNER
	var top_p: PanelContainer = PanelContainer.new()
	top_p.add_theme_stylebox_override("panel", _style(Color("#171129"), Color("#9333ea"), 10))
	root.add_child(top_p)

	var top_h: HBoxContainer = HBoxContainer.new()
	top_h.add_theme_constant_override("separation", 14)
	top_p.add_child(top_h)

	var crest: TextureRect = TextureRect.new()
	crest.texture = SpriteBank.get_tex("vault_heart")
	crest.custom_minimum_size = Vector2(56, 56)
	crest.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	top_h.add_child(crest)

	var tv: VBoxContainer = VBoxContainer.new()
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_h.add_child(tv)

	var t_lbl: Label = Label.new()
	t_lbl.text = "DARK ELF CITADEL — BEFORE-BATTLE WAR ROOM"
	t_lbl.add_theme_font_size_override("font_size", 22)
	t_lbl.add_theme_color_override("font_color", Color("#f5d0fe"))
	tv.add_child(t_lbl)

	_header_sub = Label.new()
	_header_sub.add_theme_font_size_override("font_size", 12)
	_header_sub.add_theme_color_override("font_color", Color("#cbd5e1"))
	tv.add_child(_header_sub)

	var inspect_btn: Button = Button.new()
	inspect_btn.text = "Inspect Citadel"
	inspect_btn.custom_minimum_size = Vector2(128, 38)
	inspect_btn.modulate = Color("#4ade80")
	inspect_btn.pressed.connect(func(): inspect_citadel_requested.emit())
	top_h.add_child(inspect_btn)

	var save_btn: Button = Button.new()
	save_btn.text = "Save / Load"
	save_btn.custom_minimum_size = Vector2(110, 38)
	save_btn.modulate = Color("#38bdf8")
	save_btn.pressed.connect(func(): open_save_load_requested.emit())
	top_h.add_child(save_btn)

	var title_btn: Button = Button.new()
	title_btn.text = "Title Screen"
	title_btn.custom_minimum_size = Vector2(105, 38)
	title_btn.pressed.connect(func(): title_screen_requested.emit())
	top_h.add_child(title_btn)

	# RESOURCE STOCKPILE BAR
	var res_p: PanelContainer = PanelContainer.new()
	res_p.add_theme_stylebox_override("panel", _style(Color("#120d1f"), Color("#4c356e"), 6))
	root.add_child(res_p)

	_res_lbl = Label.new()
	_res_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_res_lbl.add_theme_font_size_override("font_size", 13)
	_res_lbl.add_theme_color_override("font_color", Color("#fde047"))
	res_p.add_child(_res_lbl)

	# MIDDLE SPLIT: Left = Citadel Command Menus, Right = Target Biome & Status Dossier
	var split: HBoxContainer = HBoxContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 14)
	root.add_child(split)

	# LEFT: ALL MANAGEMENT MENUS (Moved cleanly off the battlefield!)
	var menu_p: PanelContainer = PanelContainer.new()
	menu_p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	menu_p.size_flags_stretch_ratio = 1.15
	menu_p.add_theme_stylebox_override("panel", _style(Color("#140f24"), Color("#7e22ce"), 8))
	split.add_child(menu_p)

	var mv: VBoxContainer = VBoxContainer.new()
	mv.add_theme_constant_override("separation", 10)
	menu_p.add_child(mv)

	var m_hdr: Label = Label.new()
	m_hdr.text = "CITADEL PREPARATION MENUS"
	m_hdr.add_theme_font_size_override("font_size", 15)
	m_hdr.add_theme_color_override("font_color", Color("#f0abfc"))
	mv.add_child(m_hdr)

	var menu_grid: GridContainer = GridContainer.new()
	menu_grid.columns = 2
	menu_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	menu_grid.add_theme_constant_override("h_separation", 10)
	menu_grid.add_theme_constant_override("v_separation", 10)
	mv.add_child(menu_grid)

	var buttons_meta: Array[Array] = [
		["spiderweb", "SPIDERWEB UPGRADE TREE\n89 Nodes: 4 Wall Towers, God-Tier Ascensions & Skill Evos", Color("#c084fc")],
		["heroes", "HEROES, RNG LOOT & FORGE\n5-Slot Gear Loadout, Branches & Salvage", Color("#38bdf8")],
		["workplaces", "WORKPLACES & ABATTOIR\nAssign Slaves to Butcher Corpses, Chop & Mine", Color("#4ade80")],
		["market", "SLAVE MARKET & ARTIFACTS\nTrade Surplus Captives for Permanent Buffs", Color("#f59e0b")],
		["briefing", "RIFT PORTAL & BRIEFING\nTeleport to 8 Biomes & Inspect Enemy Villages", Color("#f472b6")],
		["world_map", "WORLD REALM MAP\nView Biome Progress & Boss Trophies", Color("#fbbf24")]
	]
	for bm in buttons_meta:
		var b: Button = Button.new()
		b.text = str(bm[1])
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.size_flags_vertical = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 68)
		b.modulate = bm[2]
		b.add_theme_font_size_override("font_size", 13)
		b.pressed.connect(func(): open_tab_requested.emit(str(bm[0])))
		menu_grid.add_child(b)

	# RIGHT: TARGET BIOME, FORTRESS SPECS & LAST RUN REPORT
	var info_p: PanelContainer = PanelContainer.new()
	info_p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_p.size_flags_stretch_ratio = 0.95
	info_p.add_theme_stylebox_override("panel", _style(Color("#140f24"), Color("#4c356e"), 8))
	split.add_child(info_p)

	var iv: VBoxContainer = VBoxContainer.new()
	iv.add_theme_constant_override("separation", 10)
	info_p.add_child(iv)

	var r_hdr: Label = Label.new()
	r_hdr.text = "ACTIVE TELEPORT DESTINATION"
	r_hdr.add_theme_font_size_override("font_size", 14)
	r_hdr.add_theme_color_override("font_color", Color("#fbbf24"))
	iv.add_child(r_hdr)

	var r_row: HBoxContainer = HBoxContainer.new()
	r_row.add_theme_constant_override("separation", 12)
	iv.add_child(r_row)

	_realm_icon = TextureRect.new()
	_realm_icon.custom_minimum_size = Vector2(76, 76)
	_realm_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r_row.add_child(_realm_icon)

	_realm_card_lbl = Label.new()
	_realm_card_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_realm_card_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_realm_card_lbl.add_theme_font_size_override("font_size", 13)
	r_row.add_child(_realm_card_lbl)

	var cp_row: HBoxContainer = HBoxContainer.new()
	cp_row.add_theme_constant_override("separation", 8)
	iv.add_child(cp_row)

	var cp_title: Label = Label.new()
	cp_title.text = "START CHECKPOINT:"
	cp_title.add_theme_font_size_override("font_size", 12)
	cp_title.add_theme_color_override("font_color", Color("#fbbf24"))
	cp_row.add_child(cp_title)

	_cp_prev_btn = Button.new()
	_cp_prev_btn.text = "<"
	_cp_prev_btn.custom_minimum_size = Vector2(34, 28)
	_cp_prev_btn.pressed.connect(func(): GameState.cycle_start_checkpoint(GameState.active_faction, -1))
	cp_row.add_child(_cp_prev_btn)

	_cp_lbl = Label.new()
	_cp_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cp_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cp_lbl.add_theme_font_size_override("font_size", 13)
	_cp_lbl.add_theme_color_override("font_color", Color("#4ade80"))
	cp_row.add_child(_cp_lbl)

	_cp_next_btn = Button.new()
	_cp_next_btn.text = ">"
	_cp_next_btn.custom_minimum_size = Vector2(34, 28)
	_cp_next_btn.pressed.connect(func(): GameState.cycle_start_checkpoint(GameState.active_faction, 1))
	cp_row.add_child(_cp_next_btn)

	iv.add_child(HSeparator.new())

	_fortress_lbl = Label.new()
	_fortress_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_fortress_lbl.add_theme_font_size_override("font_size", 12)
	_fortress_lbl.add_theme_color_override("font_color", Color("#e2e8f0"))
	iv.add_child(_fortress_lbl)

	iv.add_child(HSeparator.new())

	_last_run_lbl = Label.new()
	_last_run_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_last_run_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_last_run_lbl.add_theme_font_size_override("font_size", 12)
	_last_run_lbl.add_theme_color_override("font_color", Color("#7dd3fc"))
	iv.add_child(_last_run_lbl)

	# GIANT LAUNCH BATTLE BUTTON
	_launch_btn = Button.new()
	_launch_btn.custom_minimum_size = Vector2(0, 56)
	_launch_btn.add_theme_font_size_override("font_size", 20)
	_launch_btn.modulate = Color("#4ade80")
	_launch_btn.pressed.connect(func(): launch_battle_requested.emit())
	root.add_child(_launch_btn)

func refresh() -> void:
	var fdef: Dictionary = GameData.FACTIONS[GameState.active_faction]
	_header_sub.text = "Configure upgrades, RNG gear, wall Tesla coils, corpse wagons, and teleport destination before deploying to battle."

	var r_parts: PackedStringArray = PackedStringArray()
	for rk in GameData.RESOURCES:
		var nm: String = str(GameData.RESOURCE_META[rk]["name"])
		r_parts.append("%s: %s" % [nm, GameData.fmt_num(float(GameState.resources.get(rk, 0.0)))])
	_res_lbl.text = "  |  ".join(r_parts)

	_realm_icon.texture = SpriteBank.get_tex("village_%s_hq" % GameState.active_faction)
	var best_w: int = int(GameState.highest_wave_by_faction.get(GameState.active_faction, 0))
	_realm_card_lbl.text = "%s (%s)\nThreat: %s  |  Best Wave: %d\nBoss: %s  |  Captive Bonus: %s" % [
		str(fdef["name"]), str(fdef["faction_name"]), str(fdef["difficulty"]), best_w,
		str(fdef["boss_name"]), str(fdef["specialty_label"])
	]

	var splits: int = GameState.get_hero_arrow_splits()
	_fortress_lbl.text = "CITADEL READINESS:\n• Curtain Wall: Tier %d (%s Max Gate HP)  |  Wall Towers: %d/%d Placed (Tesla x%d | Ballista/Plague/Frost)\n• Corpse Wagons: %d Active (Capacity: %d Corpses each)  |  Captives: %d/%d (%s)\n• Hero Arrows: Split %s | Bleed Lv%d | Poison Lv%d  |  Spiderweb: %d/%d Nodes" % [
		GameState.wall_tier, GameData.fmt_num(GameState.gate_max_hp),
		GameState.get_placed_tower_count(), GameState.get_max_wall_towers(), GameState.get_tesla_chain_count(),
		GameState.get_corpse_wagon_count(), GameState.get_corpse_wagon_capacity(),
		GameState.get_total_slaves(), GameState.get_max_slaves(),
		"WELL-FED" if GameState.is_well_fed() else "NEED FLESH",
		("x%d" % splits) if splits > 0 else "None",
		GameState.get_hero_bleed_level(), GameState.get_hero_poison_level(),
		GameState.get_unlocked_node_count(), GameData.SPIDERWEB_NODES.size()
	]

	var rep: Dictionary = GameState.last_run_report
	if rep.is_empty():
		_last_run_lbl.text = "Ready for your first assault! Click 'Spiderweb Upgrade Tree' to preview your 89 upgrades, or click 'LAUNCH BATTLE' below to deploy immediately."
	else:
		var g_tot: int = int(rep.get("gear_total", 0))
		var g_cnts: Dictionary = rep.get("gear_counts", {})
		var auto_s: int = int(rep.get("auto_salvaged", 0))
		var rarity_txt: String = "None"
		if g_tot > 0:
			var parts: PackedStringArray = PackedStringArray()
			for r_k in [1, 2, 3, 4, 5]:
				var c_n: int = int(g_cnts.get(r_k, 0))
				if c_n > 0:
					parts.append("%d %s" % [c_n, str(GameData.RARITY_META[r_k]["label"]).capitalize()])
			rarity_txt = "%d Total  (%s)" % [g_tot, " • ".join(parts)]
		_last_run_lbl.text = "LAST RUN REPORT (%s at Wave %d):\nSlain: %d  |  Gold: +%d  |  Captives: +%d  |  Corpses Hauled: %d  |  Crates: %d  |  Buildings Razed: %d\nRNG Gear Looted: %s" % [
			"Retreated" if bool(rep.get("retreated", false)) else "Gate Breached",
			int(rep.get("end_wave", 1)), int(rep.get("kills", 0)), int(rep.get("gold", 0)),
			int(rep.get("captives", 0)), int(rep.get("corpses_hauled", 0)), int(rep.get("crates", 0)), int(rep.get("razed", 0)), rarity_txt + ("  |  Auto-Salvaged: %d" % auto_s if auto_s > 0 else "")
		]

	var cps: Array[int] = GameState.get_unlocked_checkpoints(GameState.active_faction)
	var sel_w: int = GameState.get_selected_checkpoint(GameState.active_faction)
	GameState.current_wave = sel_w
	_cp_lbl.text = "Wave %d  (%d Checkpoints Unlocked)" % [sel_w, cps.size()]
	_cp_prev_btn.disabled = (cps.size() <= 1)
	_cp_next_btn.disabled = (cps.size() <= 1)
	_launch_btn.text = "DEPLOY & START BATTLE — %s (START WAVE %d)" % [str(fdef["name"]).to_upper(), sel_w]
