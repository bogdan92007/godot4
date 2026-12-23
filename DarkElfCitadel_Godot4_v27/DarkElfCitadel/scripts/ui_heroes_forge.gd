extends Control

signal close_requested

var _selected_hid: String = "marksman"
var _selected_slot: String = "weapon"
var _col3_mode: String = "loot" # "loot" (Primary RNG drops) or "craft" (Fallback Craftable Blueprints)
var _preview_time: float = 0.0

var _hero_tabs: HBoxContainer
var _preview_canvas: Control
var _hero_card_hdr: Label
var _hero_stats_lbl: Label
var _ret_card: PanelContainer
var _ret_card_hdr: Label
var _ret_stats_lbl: Label
var _branches_box: VBoxContainer
var _slots_box: VBoxContainer
var _tab_loot_btn: Button
var _tab_craft_btn: Button
var _auto_salv_btn: Button
var _salvage_all_btn: Button
var _options_hdr: Label
var _options_box: VBoxContainer

func _ready() -> void:
	_build_ui()
	GameState.state_changed.connect(_on_state_changed)

func _on_state_changed() -> void:
	if visible: refresh()

func _process(delta: float) -> void:
	if visible and _preview_canvas != null:
		_preview_time += delta
		_preview_canvas.queue_redraw()

func _card_style(bg: Color, border_c: Color, bw: int = 1, pad: int = 7) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border_c
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(5)
	sb.set_content_margin_all(pad)
	return sb

func _build_ui() -> void:
	var bg: ColorRect = ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.05, 0.04, 0.09, 0.97)
	add_child(bg)

	var root: VBoxContainer = VBoxContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.offset_left = 14; root.offset_right = -14; root.offset_top = 14; root.offset_bottom = -14
	root.add_theme_constant_override("separation", 6)
	root.clip_contents = true
	add_child(root)

	var hdr: HBoxContainer = HBoxContainer.new()
	root.add_child(hdr)
	var title: Label = Label.new()
	title.text = "DARK ELF HEROES — RNG BATTLE-LOOT GEAR, ARMORY STASH & CRAFTABLE FORGE"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title.add_theme_font_size_override("font_size", 15)
	title.add_theme_color_override("font_color", Color("#f472b6"))
	hdr.add_child(title)
	var close_b: Button = Button.new()
	close_b.text = "Back to War Room [Esc]"
	close_b.add_theme_font_size_override("font_size", 11)
	close_b.pressed.connect(func(): close_requested.emit())
	hdr.add_child(close_b)

	_hero_tabs = HBoxContainer.new()
	_hero_tabs.add_theme_constant_override("separation", 6)
	root.add_child(_hero_tabs)

	var cols: HBoxContainer = HBoxContainer.new()
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 8)
	cols.clip_contents = true
	root.add_child(cols)

	# COL 1: Live Animated Hero + Stats + Branches
	var c1: PanelContainer = PanelContainer.new()
	c1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c1.size_flags_stretch_ratio = 1.02
	c1.clip_contents = true
	c1.add_theme_stylebox_override("panel", _card_style(Color("#130e21"), Color("#7e22ce"), 2, 8))
	cols.add_child(c1)

	var c1v: VBoxContainer = VBoxContainer.new()
	c1v.add_theme_constant_override("separation", 5)
	c1.add_child(c1v)

	_preview_canvas = Control.new()
	_preview_canvas.custom_minimum_size = Vector2(0, 96)
	_preview_canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_preview_canvas.size_flags_stretch_ratio = 0.92
	_preview_canvas.clip_contents = true
	_preview_canvas.draw.connect(_draw_hero_preview)
	c1v.add_child(_preview_canvas)

	var hero_card: PanelContainer = PanelContainer.new()
	hero_card.add_theme_stylebox_override("panel", _card_style(Color("#1a1230"), Color("#a855f7"), 1, 6))
	c1v.add_child(hero_card)
	var hcv: VBoxContainer = VBoxContainer.new()
	hcv.add_theme_constant_override("separation", 1)
	hero_card.add_child(hcv)
	_hero_card_hdr = Label.new()
	_hero_card_hdr.add_theme_font_size_override("font_size", 10)
	_hero_card_hdr.add_theme_color_override("font_color", Color("#f0abfc"))
	hcv.add_child(_hero_card_hdr)
	_hero_stats_lbl = Label.new()
	_hero_stats_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hero_stats_lbl.add_theme_font_size_override("font_size", 10)
	_hero_stats_lbl.add_theme_color_override("font_color", Color("#f8fafc"))
	hcv.add_child(_hero_stats_lbl)

	_ret_card = PanelContainer.new()
	_ret_card.add_theme_stylebox_override("panel", _card_style(Color("#0f1b2b"), Color("#38bdf8"), 1, 6))
	c1v.add_child(_ret_card)
	var rcv: VBoxContainer = VBoxContainer.new()
	rcv.add_theme_constant_override("separation", 1)
	_ret_card.add_child(rcv)
	_ret_card_hdr = Label.new()
	_ret_card_hdr.add_theme_font_size_override("font_size", 10)
	_ret_card_hdr.add_theme_color_override("font_color", Color("#7dd3fc"))
	rcv.add_child(_ret_card_hdr)
	_ret_stats_lbl = Label.new()
	_ret_stats_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_ret_stats_lbl.add_theme_font_size_override("font_size", 10)
	_ret_stats_lbl.add_theme_color_override("font_color", Color("#e0f2fe"))
	rcv.add_child(_ret_stats_lbl)

	var br_hdr: Label = Label.new()
	br_hdr.text = "ADVANCEMENT BRANCHES (Hover for details)"
	br_hdr.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	br_hdr.add_theme_font_size_override("font_size", 11)
	br_hdr.add_theme_color_override("font_color", Color("#e879f9"))
	c1v.add_child(br_hdr)

	_branches_box = VBoxContainer.new()
	_branches_box.add_theme_constant_override("separation", 4)
	c1v.add_child(_branches_box)

	# COL 2: 5 Equipment Slots
	var c2: PanelContainer = PanelContainer.new()
	c2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c2.size_flags_stretch_ratio = 0.90
	c2.clip_contents = true
	c2.add_theme_stylebox_override("panel", _card_style(Color("#130e21"), Color("#4c356e"), 2, 8))
	cols.add_child(c2)

	var c2v: VBoxContainer = VBoxContainer.new()
	c2v.add_theme_constant_override("separation", 5)
	c2.add_child(c2v)

	var s_hdr: Label = Label.new()
	s_hdr.text = "5 EQUIPMENT SLOTS"
	s_hdr.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	s_hdr.add_theme_font_size_override("font_size", 12)
	s_hdr.add_theme_color_override("font_color", Color("#fbbf24"))
	c2v.add_child(s_hdr)

	_slots_box = VBoxContainer.new()
	_slots_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_slots_box.add_theme_constant_override("separation", 5)
	c2v.add_child(_slots_box)

	# COL 3: RNG Loot Stash (Primary) + Craftable Forge Sub-Tab
	var c3: PanelContainer = PanelContainer.new()
	c3.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c3.size_flags_stretch_ratio = 1.90
	c3.clip_contents = true
	c3.add_theme_stylebox_override("panel", _card_style(Color("#130e21"), Color("#38bdf8"), 2, 8))
	cols.add_child(c3)

	var c3v: VBoxContainer = VBoxContainer.new()
	c3v.add_theme_constant_override("separation", 5)
	c3.add_child(c3v)

	var mode_row: HBoxContainer = HBoxContainer.new()
	mode_row.add_theme_constant_override("separation", 6)
	c3v.add_child(mode_row)

	_tab_loot_btn = Button.new()
	_tab_loot_btn.text = "RNG Loot Stash"
	_tab_loot_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tab_loot_btn.add_theme_font_size_override("font_size", 11)
	_tab_loot_btn.pressed.connect(_set_col3_mode.bind("loot"))
	mode_row.add_child(_tab_loot_btn)

	_tab_craft_btn = Button.new()
	_tab_craft_btn.text = "Craftable Forge"
	_tab_craft_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tab_craft_btn.add_theme_font_size_override("font_size", 11)
	_tab_craft_btn.pressed.connect(_set_col3_mode.bind("craft"))
	mode_row.add_child(_tab_craft_btn)

	_auto_salv_btn = Button.new()
	_auto_salv_btn.text = "Auto-Salvage: OFF"
	_auto_salv_btn.add_theme_font_size_override("font_size", 10)
	_auto_salv_btn.modulate = Color("#c084fc")
	_auto_salv_btn.pressed.connect(_on_cycle_auto_salvage)
	mode_row.add_child(_auto_salv_btn)

	_salvage_all_btn = Button.new()
	_salvage_all_btn.text = "Salvage Spares"
	_salvage_all_btn.add_theme_font_size_override("font_size", 10)
	_salvage_all_btn.modulate = Color("#fbbf24")
	_salvage_all_btn.pressed.connect(_on_salvage_spares)
	mode_row.add_child(_salvage_all_btn)

	_options_hdr = Label.new()
	_options_hdr.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_options_hdr.add_theme_font_size_override("font_size", 11)
	_options_hdr.add_theme_color_override("font_color", Color("#94a3b8"))
	c3v.add_child(_options_hdr)

	var opt_scroll: ScrollContainer = ScrollContainer.new()
	opt_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	opt_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	opt_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	c3v.add_child(opt_scroll)

	_options_box = VBoxContainer.new()
	_options_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_options_box.add_theme_constant_override("separation", 5)
	opt_scroll.add_child(_options_box)

func _set_col3_mode(m: String) -> void:
	_col3_mode = m
	refresh()

func _on_cycle_auto_salvage() -> void:
	GameState.cycle_auto_salvage_filter()
	refresh()

func _format_delta_summary(cand: Dictionary, eq: Dictionary) -> Dictionary:
	if eq.is_empty():
		return {"text": "UPGRADE (Empty Slot)", "color": Color("#4ade80")}
	var d_pwr: int = int(cand.get("power", 0)) - int(eq.get("power", 0))
	var tmp_c: float = 1.0 + float(int(cand.get("temper", 0))) * 0.25
	var tmp_e: float = 1.0 + float(int(eq.get("temper", 0))) * 0.25
	var avg_c: float = (float(cand.get("min_dmg", 0)) + float(cand.get("max_dmg", 0))) * 0.5 * tmp_c
	var avg_e: float = (float(eq.get("min_dmg", 0)) + float(eq.get("max_dmg", 0))) * 0.5 * tmp_e
	var d_dmg: int = int(round(avg_c - avg_e))
	var d_crit: int = int(round((float(cand.get("crit", 0.0)) - float(eq.get("crit", 0.0))) * 100.0))
	var d_pen: int = int(round((float(cand.get("armor_pen", 0.0)) - float(eq.get("armor_pen", 0.0))) * 100.0))
	var d_spd: int = int(round((float(cand.get("spd_bonus", 0.0)) - float(eq.get("spd_bonus", 0.0))) * 100.0))
	var d_ghp: int = int(cand.get("gate_hp", 0)) - int(eq.get("gate_hp", 0))
	var d_rhp: int = int(cand.get("retinue_hp", 0)) - int(eq.get("retinue_hp", 0))

	var parts: PackedStringArray = PackedStringArray()
	parts.append("%s%d Pwr" % ["+" if d_pwr >= 0 else "", d_pwr])
	if d_dmg != 0: parts.append("%s%d AvgDmg" % ["+" if d_dmg > 0 else "", d_dmg])
	if d_crit != 0: parts.append("%s%d%% Crit" % ["+" if d_crit > 0 else "", d_crit])
	if d_pen != 0: parts.append("%s%d%% Pen" % ["+" if d_pen > 0 else "", d_pen])
	if d_spd != 0: parts.append("%s%d%% Spd" % ["+" if d_spd > 0 else "", d_spd])
	if d_rhp != 0: parts.append("%s%d RetHP" % ["+" if d_rhp > 0 else "", d_rhp])
	if d_ghp != 0: parts.append("%s%d GateHP" % ["+" if d_ghp > 0 else "", d_ghp])
	var col: Color = Color("#4ade80") if d_pwr > 0 else (Color("#f87171") if d_pwr < 0 else Color("#94a3b8"))
	return {"text": "vs Equipped: " + " | ".join(parts), "color": col}

func _on_salvage_spares() -> void:
	GameState.salvage_unequipped_for_slot(_selected_hid, _selected_slot)
	refresh()

func _draw_hero_preview() -> void:
	var sz: Vector2 = _preview_canvas.size
	_preview_canvas.draw_rect(Rect2(Vector2.ZERO, sz), Color("#0d0917"))
	var hdef: Dictionary = GameData.HEROES[_selected_hid]
	var wtier: int = maxi(1, GameState.get_hero_slot_tier(_selected_hid, "weapon"))
	var atier: int = GameState.get_hero_slot_tier(_selected_hid, "armor")
	var htier: int = GameState.get_hero_slot_tier(_selected_hid, "helm")
	var gtier: int = GameState.get_hero_slot_tier(_selected_hid, "gloves")
	var rtier: int = GameState.get_hero_slot_tier(_selected_hid, "relic")
	var glow: String = ""
	if atier >= 2 or htier >= 2: glow = "#38bdf8"
	if atier >= 3 or htier >= 3: glow = "#c084fc"
	if atier >= 4 or wtier >= 4: glow = "#f43f8e"
	var wpn_p: String = "wpn_%s_t%d" % [str(hdef["weapon_key"]), clampi(wtier, 1, 4)]

	var cycle_idx: int = int(floor(_preview_time / 1.4)) % 3
	var cycle_t: float = fmod(_preview_time, 1.4)
	var atk_anim: float = clampf(1.0 - (cycle_t / 0.55), 0.0, 1.0) if cycle_t < 0.55 else 0.0
	var draw_sc: float = clampf(sz.y / 84.0, 1.25, 1.85)

	var hasc: int = GameState.get_hero_ascension_level()
	if hasc >= 1: glow = "#fde047" if hasc >= 3 else "#f43f8e"
	var bp_hp: Dictionary = GameData.get_body_profile("dark_elf", "")
	UnitRenderer.draw_humanoid(_preview_canvas, Vector2(sz.x * 0.46, sz.y * 0.88), {
		"facing": 1.0, "scale": draw_sc,
		"body_height_m": float(bp_hp["height_m"]), "body_width_m": float(bp_hp["width_m"]),
		"body_limb_m": float(bp_hp["limb_m"]), "body_head_m": float(bp_hp["head_m"]),
		"body_leg_m": float(bp_hp["leg_m"]),
		"walk_phase": _preview_time * 3.5, "move_amt": 0.22, "idle_t": _preview_time,
		"atk_anim": atk_anim, "atk_variant": cycle_idx, "aim_angle": -0.05,
		"weapon_type": str(hdef["weapon_type"]), "head_part": str(hdef["head_part"]),
		"torso_part": "torso_ascended" if hasc >= 2 else str(hdef["torso_part"]),
		"wpn_part": wpn_p, "shield_part": str(hdef["shield_part"]),
		"wings_part": "wings_ascended" if hasc >= 1 else "",
		"armor_c": "#3b0764" if hasc >= 2 else str(hdef["armor_c"]),
		"armor_hi": "#fde047" if hasc >= 3 else str(hdef["armor_hi"]),
		"armor_dk": str(hdef["armor_dk"]), "trim_c": "#fde047" if hasc >= 2 else str(hdef["trim_c"]),
		"cape_c": str(hdef["cape_c"]), "glow_c": glow,
		"armor_tier": maxi(atier, hasc + 1), "gloves_tier": gtier, "relic_tier": maxi(rtier, hasc),
		"ascension_lvl": hasc
	})

func _format_item_stats(g: Dictionary) -> String:
	var tmp: int = int(g.get("temper", 0))
	var tmp_mult: float = 1.0 + float(tmp) * 0.25
	var sparts: PackedStringArray = PackedStringArray()
	if int(g.get("min_dmg", 0)) > 0:
		sparts.append("+%d-%d Dmg" % [int(round(float(g["min_dmg"]) * tmp_mult)), int(round(float(g["max_dmg"]) * tmp_mult))])
	if float(g.get("crit", 0.0)) > 0.0: sparts.append("+%d%% Crit" % int(round(float(g["crit"]) * 100.0)))
	if float(g.get("crit_mult", 0.0)) > 0.0: sparts.append("+%.2fx CMult" % float(g["crit_mult"]))
	if float(g.get("armor_pen", 0.0)) > 0.0: sparts.append("+%d%% Pen" % int(round(float(g["armor_pen"]) * 100.0)))
	if float(g.get("spd_bonus", 0.0)) > 0.0: sparts.append("+%d%% Spd" % int(round(float(g["spd_bonus"]) * 100.0)))
	if float(g.get("range_bonus", 0.0)) > 0.0: sparts.append("+%d Rng" % int(g["range_bonus"]))
	if float(g.get("aoe_bonus", 0.0)) > 0.0: sparts.append("+%d AoE" % int(g["aoe_bonus"]))
	if int(g.get("retinue_hp", 0)) > 0: sparts.append("+%d RetHP" % int(round(float(g["retinue_hp"]) * (1.0 + float(tmp) * 0.20))))
	if int(g.get("gate_hp", 0)) > 0: sparts.append("+%d GateHP" % int(round(float(g["gate_hp"]) * (1.0 + float(tmp) * 0.20))))
	if float(g.get("capture_bonus", 0.0)) > 0.0: sparts.append("+%d%% Cap" % int(round(float(g["capture_bonus"]) * 100.0)))
	if float(g.get("loot_bonus", 0.0)) > 0.0: sparts.append("+%d%% Loot" % int(round(float(g["loot_bonus"]) * 100.0)))
	return " • ".join(sparts)

func refresh() -> void:
	for ch in _hero_tabs.get_children(): ch.queue_free()
	for hid in GameData.HEROES.keys():
		var hdef: Dictionary = GameData.HEROES[hid]
		var unlocked: bool = bool(GameState.heroes_unlocked.get(hid, false))
		var tb: Button = Button.new()
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tb.custom_minimum_size = Vector2(0, 32)
		tb.clip_text = true
		tb.icon = SpriteBank.get_part(str(hdef["head_part"]))
		tb.expand_icon = true
		tb.add_theme_font_size_override("font_size", 12)
		tb.text = "%s%s" % [str(hdef["name"]), "" if unlocked else " [LOCK]"]
		if str(hid) == _selected_hid: tb.modulate = Color("#fde047")
		elif not unlocked: tb.modulate = Color(0.6, 0.6, 0.7, 0.85)
		tb.pressed.connect(_select_hero.bind(str(hid)))
		_hero_tabs.add_child(tb)

	var hdef_cur: Dictionary = GameData.HEROES[_selected_hid]
	var unlocked_cur: bool = bool(GameState.heroes_unlocked.get(_selected_hid, false))
	var dmg_r: Vector2i = GameState.get_hero_damage_range(_selected_hid, false)
	var st: Dictionary = GameState.get_hero_combat_stats(_selected_hid)
	var rst: Dictionary = GameState.get_retinue_combat_stats(_selected_hid)

	if unlocked_cur:
		_hero_card_hdr.text = "HERO: %s (100%% Gear & Branch)" % str(hdef_cur["name"]).to_upper()
		_hero_stats_lbl.text = "Dmg: %s-%s | CD: %.2fs | Rng: %d | AoE: %d\nCrit: %d%% (%.2fx) | Armor Pen: %d%%" % [
			GameData.fmt_num(float(dmg_r.x)), GameData.fmt_num(float(dmg_r.y)),
			float(st["cooldown"]), int(round(float(st["range"]))), int(round(float(st["aoe"]))),
			int(round(float(st["crit"]) * 100.0)), float(st["crit_mult"]),
			int(round(float(st["armor_pen"]) * 100.0))
		]
		_ret_card.visible = true
		_ret_card_hdr.text = "RETINUE SQUAD: %dx %s (1/3 Gear & Branch Dmg)" % [int(rst["count"]), str(rst["name"]).to_upper()]
		_ret_stats_lbl.text = "Dmg: %s-%s | CD: %.2fs (1.15x) | Rng: %d | AoE: %d\nCrit: %d%% (0.55x) | Pen: %d%% (0.5x)\nHP: %s | Spd: %d | Respawn: %.1fs" % [
			GameData.fmt_num(float(rst["min_dmg"])), GameData.fmt_num(float(rst["max_dmg"])),
			float(rst["cooldown"]), int(round(float(rst["range"]))), int(round(float(rst["aoe"]))),
			int(round(float(rst["crit"]) * 100.0)), int(round(float(rst["armor_pen"]) * 100.0)),
			GameData.fmt_num(float(rst["max_hp"])), int(round(float(rst["speed"]))), float(rst["respawn_sec"])
		]
	else:
		_hero_card_hdr.text = "%s [LOCKED]" % str(hdef_cur["name"]).to_upper()
		_hero_stats_lbl.text = "Recruit on the East Spoke of the Spiderweb Tree after a run."
		_ret_card.visible = false

	for ch in _branches_box.get_children(): ch.queue_free()
	var adv_ok: bool = unlocked_cur and GameState.get_upgrade_level("e_advancement") > 0
	var cur_br: String = str(GameState.hero_branch.get(_selected_hid, ""))
	for b in hdef_cur["branches"]:
		var bid: String = str(b["id"])
		var bb: Button = Button.new()
		bb.alignment = HORIZONTAL_ALIGNMENT_LEFT
		bb.clip_text = true
		bb.custom_minimum_size = Vector2(0, 28)
		bb.add_theme_font_size_override("font_size", 11)
		bb.text = "%s — %s" % [str(b["name"]), str(b["desc"])]
		bb.tooltip_text = "%s\n%s" % [str(b["name"]), str(b["desc"])]
		bb.disabled = not adv_ok
		if cur_br == bid: bb.modulate = Color("#4ade80")
		bb.pressed.connect(GameState.select_hero_branch.bind(_selected_hid, bid))
		_branches_box.add_child(bb)

	# 5 Equipment Slots
	for ch in _slots_box.get_children(): ch.queue_free()
	var wkey: String = str(hdef_cur["weapon_key"])
	for slot in GameData.GEAR_SLOTS:
		var eq_it: Dictionary = GameState.get_equipped_item(_selected_hid, slot)
		var slot_nm: String = str(GameData.SLOT_LABELS[slot])
		var slot_drops: Array[Dictionary] = GameState.get_items_for_hero_slot(_selected_hid, slot)
		var eq_txt: String = "Empty (%d in stash)" % slot_drops.size()
		var icon_name: String = "icon_weapon_%s_t1" % wkey if slot == "weapon" else "icon_%s_t1" % slot
		if not eq_it.is_empty():
			var tmp: int = int(eq_it.get("temper", 0))
			icon_name = str(eq_it["icon"])
			eq_txt = "%s%s (Pwr %d)" % [str(eq_it["name"]), " +%d" % tmp if tmp > 0 else "", int(eq_it.get("power", 0))]

		var row: HBoxContainer = HBoxContainer.new()
		row.size_flags_vertical = Control.SIZE_EXPAND_FILL
		row.add_theme_constant_override("separation", 4)
		_slots_box.add_child(row)

		var sbtn: Button = Button.new()
		sbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sbtn.size_flags_vertical = Control.SIZE_EXPAND_FILL
		sbtn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		sbtn.clip_text = true
		sbtn.custom_minimum_size = Vector2(0, 44)
		sbtn.icon = SpriteBank.get_gear_icon(icon_name)
		sbtn.expand_icon = true
		sbtn.add_theme_font_size_override("font_size", 11)
		sbtn.text = "%s (%d)\n%s" % [slot_nm.to_upper(), slot_drops.size(), eq_txt]
		sbtn.tooltip_text = "%s: %s" % [slot_nm, eq_txt]
		if slot == _selected_slot: sbtn.modulate = Color("#38bdf8")
		elif not eq_it.is_empty(): sbtn.modulate = Color(str(eq_it.get("rarity_color", "#e2e8f0")))
		else: sbtn.modulate = Color(0.76, 0.73, 0.86, 0.92)
		sbtn.pressed.connect(_select_slot.bind(slot))
		row.add_child(sbtn)

		if not eq_it.is_empty():
			var un_btn: Button = Button.new()
			un_btn.text = "X"
			un_btn.tooltip_text = "Unequip"
			un_btn.custom_minimum_size = Vector2(24, 0)
			un_btn.pressed.connect(GameState.equip_item_uid.bind(_selected_hid, slot, ""))
			row.add_child(un_btn)

	# COL 3: RNG Loot Stash OR Craftable Forge Blueprints
	var items_here: Array[Dictionary] = GameState.get_items_for_hero_slot(_selected_hid, _selected_slot)
	_tab_loot_btn.text = "RNG Loot Stash (%d)" % items_here.size()
	_tab_loot_btn.modulate = Color("#4ade80") if _col3_mode == "loot" else Color.WHITE
	_tab_craft_btn.modulate = Color("#38bdf8") if _col3_mode == "craft" else Color.WHITE
	_auto_salv_btn.visible = (_col3_mode == "loot")
	_auto_salv_btn.text = GameState.get_auto_salvage_label()
	_salvage_all_btn.visible = (_col3_mode == "loot")
	_salvage_all_btn.disabled = items_here.size() <= 1

	for ch in _options_box.get_children(): ch.queue_free()
	var forge_built: bool = bool(GameState.buildings_built.get("forge", false))

	if _col3_mode == "loot":
		_options_hdr.text = "RNG BATTLE DROPS FOR %s — %s (Click glowing beams on battlefield or let Haulers collect!)" % [
			str(hdef_cur["name"]).to_upper(), str(GameData.SLOT_LABELS[_selected_slot]).to_upper()
		]
		var cur_uid: String = GameState.get_equipped_item_uid(_selected_hid, _selected_slot)
		if items_here.is_empty():
			var empty_l: Label = Label.new()
			empty_l.text = "No RNG gear dropped for this slot yet!\nDefeat waves, Elites, and Bosses to loot randomized Common -> Legendary gear.\n(Or switch to 'Craftable Forge' above to craft baseline backup gear.)"
			empty_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			empty_l.add_theme_font_size_override("font_size", 12)
			empty_l.add_theme_color_override("font_color", Color("#94a3b8"))
			_options_box.add_child(empty_l)
		else:
			for it in items_here:
				var uid: String = str(it["uid"])
				var equipped: bool = (uid == cur_uid)
				var tmp: int = int(it.get("temper", 0))
				var rcol: Color = Color(str(it.get("rarity_color", "#cbd5e1")))

				var card: PanelContainer = PanelContainer.new()
				card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				card.clip_contents = true
				card.add_theme_stylebox_override("panel", _card_style(Color("#19142b"), Color("#4ade80") if equipped else rcol, 2 if equipped else 1, 6))
				_options_box.add_child(card)

				var gr: HBoxContainer = HBoxContainer.new()
				gr.add_theme_constant_override("separation", 8)
				card.add_child(gr)

				var icon_rect: TextureRect = TextureRect.new()
				icon_rect.texture = SpriteBank.get_gear_icon(str(it["icon"]))
				icon_rect.custom_minimum_size = Vector2(44, 44)
				icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				gr.add_child(icon_rect)

				var info_v: VBoxContainer = VBoxContainer.new()
				info_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				info_v.alignment = BoxContainer.ALIGNMENT_CENTER
				info_v.add_theme_constant_override("separation", 2)
				info_v.clip_contents = true
				gr.add_child(info_v)

				var tag: String = " [EQUIPPED]" if equipped else ""
				var src_t: String = str(it.get("source", "LOOT"))
				var nm_lbl: Label = Label.new()
				nm_lbl.text = "%s%s%s • %s (iLvl %d | Pwr %d) [%s]" % [
					str(it["name"]), " +%d" % tmp if tmp > 0 else "", tag,
					str(it.get("rarity_label", "COMMON")), int(it.get("item_level", 1)), int(it.get("power", 0)), src_t
				]
				nm_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
				nm_lbl.add_theme_font_size_override("font_size", 11)
				nm_lbl.add_theme_color_override("font_color", Color("#4ade80") if equipped else rcol)
				info_v.add_child(nm_lbl)

				var stat_lbl: Label = Label.new()
				stat_lbl.text = _format_item_stats(it)
				stat_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				stat_lbl.add_theme_font_size_override("font_size", 11)
				stat_lbl.add_theme_color_override("font_color", Color("#f8fafc"))
				info_v.add_child(stat_lbl)

				if str(it.get("unique_desc", "")) != "":
					var uq_lbl: Label = Label.new()
					uq_lbl.text = "★ %s — %s" % [str(it.get("unique_name", "")), str(it["unique_desc"])]
					uq_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
					uq_lbl.add_theme_font_size_override("font_size", 10)
					uq_lbl.add_theme_color_override("font_color", Color("#f97316"))
					info_v.add_child(uq_lbl)

				if not equipped:
					var eq_comp: Dictionary = GameState.get_equipped_item(_selected_hid, _selected_slot)
					var d_info: Dictionary = _format_delta_summary(it, eq_comp)
					var dlbl: Label = Label.new()
					dlbl.text = str(d_info["text"])
					dlbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
					dlbl.add_theme_font_size_override("font_size", 10)
					dlbl.add_theme_color_override("font_color", d_info["color"])
					info_v.add_child(dlbl)

				var act_row: HBoxContainer = HBoxContainer.new()
				act_row.add_theme_constant_override("separation", 4)
				gr.add_child(act_row)

				if not equipped:
					var eq_b: Button = Button.new()
					eq_b.text = "Equip"
					eq_b.custom_minimum_size = Vector2(58, 28)
					eq_b.add_theme_font_size_override("font_size", 11)
					eq_b.modulate = Color("#4ade80")
					eq_b.pressed.connect(GameState.equip_item_uid.bind(_selected_hid, _selected_slot, uid))
					act_row.add_child(eq_b)

				var tmp_b: Button = Button.new()
				var t_a: int = 10 * (tmp + 1); var t_t: int = 6 * (tmp + 1); var t_al: int = 4 * (tmp + 1)
				tmp_b.text = "+%d" % (tmp + 1)
				tmp_b.tooltip_text = "Temper +%d (%d Al, %d Ti, %d Alloys)" % [tmp + 1, t_a, t_t, t_al]
				tmp_b.custom_minimum_size = Vector2(40, 28)
				tmp_b.add_theme_font_size_override("font_size", 11)
				tmp_b.disabled = (not forge_built) or (not GameState.can_afford({"aluminum": t_a, "titanium": t_t, "alloys": t_al}))
				tmp_b.pressed.connect(GameState.temper_item_uid.bind(uid))
				act_row.add_child(tmp_b)

				if not equipped:
					var salv_b: Button = Button.new()
					salv_b.text = "Salvage"
					salv_b.custom_minimum_size = Vector2(60, 28)
					salv_b.add_theme_font_size_override("font_size", 10)
					salv_b.modulate = Color("#f87171")
					salv_b.pressed.connect(GameState.salvage_item_uid.bind(uid))
					act_row.add_child(salv_b)
	else:
		_options_hdr.text = "CRAFTABLE FALLBACK BLUEPRINTS (Legendary Tier is Battle-Loot Exclusive!) %s" % ("" if forge_built else "— Build Citadel Forge First!")
		var bps: Array[Dictionary] = GameData.get_craftable_blueprints_for(_selected_hid, _selected_slot)
		for bp in bps:
			var rcol_b: Color = Color(str(bp["rarity_color"]))
			var card_b: PanelContainer = PanelContainer.new()
			card_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			card_b.clip_contents = true
			card_b.add_theme_stylebox_override("panel", _card_style(Color("#19142b"), rcol_b, 1, 6))
			_options_box.add_child(card_b)

			var gr_b: HBoxContainer = HBoxContainer.new()
			gr_b.add_theme_constant_override("separation", 8)
			card_b.add_child(gr_b)

			var ir_b: TextureRect = TextureRect.new()
			ir_b.texture = SpriteBank.get_gear_icon(str(bp["icon"]))
			ir_b.custom_minimum_size = Vector2(46, 46)
			ir_b.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			gr_b.add_child(ir_b)

			var iv_b: VBoxContainer = VBoxContainer.new()
			iv_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			iv_b.alignment = BoxContainer.ALIGNMENT_CENTER
			iv_b.add_theme_constant_override("separation", 2)
			gr_b.add_child(iv_b)

			var nml_b: Label = Label.new()
			nml_b.text = "%s • %s" % [str(bp["name"]), str(bp["rarity_label"])]
			nml_b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			nml_b.add_theme_font_size_override("font_size", 12)
			nml_b.add_theme_color_override("font_color", rcol_b)
			iv_b.add_child(nml_b)

			var stl_b: Label = Label.new()
			stl_b.text = _format_item_stats(bp)
			stl_b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			stl_b.add_theme_font_size_override("font_size", 11)
			iv_b.add_child(stl_b)

			var cp: PackedStringArray = PackedStringArray()
			for rk in bp["cost"].keys(): cp.append("%d %s" % [int(bp["cost"][rk]), str(GameData.RESOURCE_META[rk]["name"])])
			var cl_b: Label = Label.new()
			cl_b.text = "Craft Cost: " + ", ".join(cp)
			cl_b.add_theme_font_size_override("font_size", 10)
			cl_b.add_theme_color_override("font_color", Color("#fbbf24"))
			iv_b.add_child(cl_b)

			var cb: Button = Button.new()
			cb.text = "Craft"
			cb.custom_minimum_size = Vector2(78, 32)
			cb.add_theme_font_size_override("font_size", 11)
			cb.disabled = (not forge_built) or (not GameState.can_afford(bp["cost"]))
			cb.pressed.connect(GameState.craft_blueprint.bind(str(bp["id"])))
			gr_b.add_child(cb)

func _select_hero(hid: String) -> void:
	_selected_hid = hid
	refresh()

func _select_slot(slot: String) -> void:
	_selected_slot = slot
	refresh()
