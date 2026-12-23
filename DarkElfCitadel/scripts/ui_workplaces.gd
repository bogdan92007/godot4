extends Control

signal close_requested

var _summary_label: Label
var _list_box: VBoxContainer

func _ready() -> void:
	_build_ui()
	GameState.state_changed.connect(_on_state_changed)

func _on_state_changed() -> void:
	if visible: refresh()

func _build_ui() -> void:
	var bg: ColorRect = ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.06, 0.05, 0.10, 0.96)
	add_child(bg)

	var root: VBoxContainer = VBoxContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.offset_left = 20; root.offset_right = -20; root.offset_top = 16; root.offset_bottom = -16
	root.add_theme_constant_override("separation", 10)
	add_child(root)

	var hdr: HBoxContainer = HBoxContainer.new()
	root.add_child(hdr)
	var title: Label = Label.new()
	title.text = "CITADEL WORKPLACES, FLESH ABATTOIR & ALLOY REFINERIES"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 18)
	title.add_theme_color_override("font_color", Color("#4ade80"))
	hdr.add_child(title)
	var close_b: Button = Button.new()
	close_b.text = "Back to War Room"
	close_b.pressed.connect(func(): close_requested.emit())
	hdr.add_child(close_b)

	_summary_label = Label.new()
	_summary_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_summary_label.add_theme_font_size_override("font_size", 13)
	root.add_child(_summary_label)

	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(scroll)

	_list_box = VBoxContainer.new()
	_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_box.add_theme_constant_override("separation", 10)
	scroll.add_child(_list_box)

func refresh() -> void:
	var idle_parts: PackedStringArray = PackedStringArray()
	for fid in GameData.FACTIONS.keys():
		var owned: int = int(GameState.slaves_owned.get(fid, 0))
		if owned > 0:
			idle_parts.append("%s: %d (%d idle)" % [str(GameData.FACTIONS[fid]["faction_name"]), owned, GameState.get_idle_slaves(str(fid))])
	var pool_txt: String = ", ".join(idle_parts) if not idle_parts.is_empty() else "None yet — wound enemies so Haulers capture them!"
	var mult_pct: int = int(round(GameState.get_workplace_speed_mult() * 100.0))
	_summary_label.text = "Total Captives: %d/%d  |  Global Efficiency: %d%% (%s)\nOwned Captives: %s" % [
		GameState.get_total_slaves(), GameState.get_max_slaves(), mult_pct,
		"Well-Fed (Flesh) +50%" if GameState.is_well_fed() else "Need Corpses/Flesh", pool_txt
	]

	for ch in _list_box.get_children(): ch.queue_free()
	for bid in GameData.BUILDINGS.keys():
		var bdef: Dictionary = GameData.BUILDINGS[bid]
		if not bool(bdef.get("workplace", false)): continue
		var built: bool = bool(GameState.buildings_built.get(bid, false))
		var card: PanelContainer = PanelContainer.new()
		var sb: StyleBoxFlat = StyleBoxFlat.new()
		sb.bg_color = Color("#171326") if built else Color("#100d1a")
		sb.border_color = Color("#4c356e") if built else Color("#282138")
		sb.set_border_width_all(1); sb.set_corner_radius_all(6); sb.set_content_margin_all(10)
		card.add_theme_stylebox_override("panel", sb)
		_list_box.add_child(card)

		var cv: VBoxContainer = VBoxContainer.new()
		cv.add_theme_constant_override("separation", 6)
		card.add_child(cv)
		var top: HBoxContainer = HBoxContainer.new()
		top.add_theme_constant_override("separation", 10)
		cv.add_child(top)

		var icon: TextureRect = TextureRect.new()
		icon.texture = SpriteBank.get_tex(str(bdef["sprite"]))
		icon.custom_minimum_size = Vector2(44, 44)
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		top.add_child(icon)

		var prod_parts: PackedStringArray = PackedStringArray()
		for rk in bdef.get("produces", {}).keys(): prod_parts.append(str(GameData.RESOURCE_META[rk]["name"]))
		var info: Label = Label.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var best_f: Array = bdef.get("best_factions", [])
		var extra_s: String = ""
		if str(bid) == "abattoir":
			extra_s = "  |  Larder Corpses: %d (Requires Corpses hauled by Wagons!)" % int(GameState.resources.get("corpses", 0.0))
		info.text = "%s — Produces: %s  |  Best Captives (2.6x): %s%s" % [str(bdef["name"]), ", ".join(prod_parts), ", ".join(PackedStringArray(best_f)).to_upper(), extra_s]
		info.add_theme_font_size_override("font_size", 14)
		info.add_theme_color_override("font_color", Color.WHITE if built else Color("#64748b"))
		top.add_child(info)
		if str(bid) == "abattoir":
			var sac_btn: Button = Button.new()
			sac_btn.text = "Sacrifice 1 Captive (+28 Flesh)"
			sac_btn.modulate = Color("#f87171")
			sac_btn.disabled = GameState.get_total_slaves() <= 0
			sac_btn.pressed.connect(GameState.sacrifice_captive_for_flesh)
			top.add_child(sac_btn)

		if not built:
			var lock_l: Label = Label.new()
			lock_l.text = "LOCKED — Unlock this building in the Spiderweb Upgrade Tree after your run."
			lock_l.add_theme_color_override("font_color", Color("#94a3b8"))
			cv.add_child(lock_l)
			continue

		var f_row: HFlowContainer = HFlowContainer.new()
		f_row.add_theme_constant_override("h_separation", 8)
		f_row.add_theme_constant_override("v_separation", 6)
		cv.add_child(f_row)

		var assigned: Dictionary = GameState.workplace_assignments.get(bid, {})
		for fid in GameData.FACTIONS.keys():
			var owned: int = int(GameState.slaves_owned.get(fid, 0))
			var cur: int = int(assigned.get(fid, 0))
			if owned <= 0 and cur <= 0: continue
			var is_best: bool = best_f.has(fid)
			var cell: HBoxContainer = HBoxContainer.new()
			cell.add_theme_constant_override("separation", 4)
			f_row.add_child(cell)
			var flbl: Label = Label.new()
			flbl.text = "%s%s: %d" % [str(fid).capitalize(), " (2.6x!)" if is_best else "", cur]
			flbl.add_theme_font_size_override("font_size", 12)
			flbl.add_theme_color_override("font_color", Color("#4ade80") if is_best else Color("#cbd5e1"))
			cell.add_child(flbl)
			var minus_b: Button = Button.new()
			minus_b.text = "-"; minus_b.custom_minimum_size = Vector2(26, 24)
			minus_b.pressed.connect(GameState.assign_worker.bind(str(bid), str(fid), -1))
			cell.add_child(minus_b)
			var plus_b: Button = Button.new()
			plus_b.text = "+"; plus_b.custom_minimum_size = Vector2(26, 24)
			plus_b.pressed.connect(GameState.assign_worker.bind(str(bid), str(fid), 1))
			cell.add_child(plus_b)
