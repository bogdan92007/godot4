extends Control

signal close_requested
signal biome_teleported(faction_id: String)

var _cards_root: Control
var _detail_label: Label
var _provoke_btn: Button
var _selected_fid: String = "humans"

func _ready() -> void:
	_selected_fid = GameState.active_faction
	_build_ui()
	GameState.state_changed.connect(refresh)

func _build_ui() -> void:
	var bg: ColorRect = ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.06, 0.05, 0.10, 0.96)
	add_child(bg)

	var frame: VBoxContainer = VBoxContainer.new()
	frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	frame.offset_left = 20; frame.offset_right = -20; frame.offset_top = 16; frame.offset_bottom = -16
	frame.add_theme_constant_override("separation", 10)
	add_child(frame)

	var hdr: HBoxContainer = HBoxContainer.new()
	frame.add_child(hdr)
	var title: Label = Label.new()
	title.text = "CITADEL RIFT PORTAL — TELEPORT FORTRESS TO BIOME & ENEMY VILLAGE"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 18)
	title.add_theme_color_override("font_color", Color("#fbbf24"))
	hdr.add_child(title)
	var close_b: Button = Button.new()
	close_b.text = "Back to War Room"
	close_b.pressed.connect(func(): close_requested.emit())
	hdr.add_child(close_b)

	var map_panel: PanelContainer = PanelContainer.new()
	map_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color("#161224"); sb.border_color = Color("#5b3b8c")
	sb.set_border_width_all(2); sb.set_corner_radius_all(8)
	map_panel.add_theme_stylebox_override("panel", sb)
	frame.add_child(map_panel)

	_cards_root = Control.new()
	_cards_root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cards_root.size_flags_vertical = Control.SIZE_EXPAND_FILL
	map_panel.add_child(_cards_root)

	var bot: HBoxContainer = HBoxContainer.new()
	bot.add_theme_constant_override("separation", 14)
	frame.add_child(bot)

	_detail_label = Label.new()
	_detail_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_label.add_theme_font_size_override("font_size", 13)
	bot.add_child(_detail_label)

	_provoke_btn = Button.new()
	_provoke_btn.custom_minimum_size = Vector2(260, 44)
	_provoke_btn.pressed.connect(_on_provoke)
	bot.add_child(_provoke_btn)

func refresh() -> void:
	for ch in _cards_root.get_children(): ch.queue_free()
	for fid in GameData.FACTIONS.keys():
		var fdef: Dictionary = GameData.FACTIONS[fid]
		var unlocked: bool = GameState.is_faction_unlocked(str(fid))
		var is_active: bool = (GameState.active_faction == str(fid))
		var is_sel: bool = (_selected_fid == str(fid))
		var best_w: int = int(GameState.highest_wave_by_faction.get(fid, 0))
		var has_trophy: bool = bool(GameState.boss_trophies.get(fid, false))

		var btn: Button = Button.new()
		var mpos: Vector2 = fdef["map_pos"]
		btn.anchor_left = mpos.x; btn.anchor_top = mpos.y; btn.anchor_right = mpos.x; btn.anchor_bottom = mpos.y
		btn.offset_left = -114; btn.offset_right = 114; btn.offset_top = -36; btn.offset_bottom = 36
		btn.icon = SpriteBank.get_tex("village_%s_hq" % str(fid))
		btn.expand_icon = true
		var status_tag: String = " [ACTIVE]" if is_active else ("" if unlocked else " [LOCKED W%d]" % int(fdef["unlock_wave"]))
		var trophy_tag: String = " ★" if has_trophy else ""
		btn.text = "%s%s\nBest W%d%s | %s" % [str(fdef["name"]), status_tag, best_w, trophy_tag, str(fdef["specialty"]).to_upper()]
		if is_sel: btn.modulate = Color("#fde047")
		elif not unlocked: btn.modulate = Color(0.55, 0.55, 0.65, 0.85)
		btn.pressed.connect(_select_realm.bind(str(fid)))
		_cards_root.add_child(btn)
	_update_detail()

func _select_realm(fid: String) -> void:
	_selected_fid = fid
	refresh()

func _update_detail() -> void:
	var fdef: Dictionary = GameData.FACTIONS[_selected_fid]
	var unlocked: bool = GameState.is_faction_unlocked(_selected_fid)
	var roster: Array = GameData.FACTION_UNITS.get(_selected_fid, [])
	var rnames: PackedStringArray = PackedStringArray()
	for u in roster: rnames.append(str(u["name"]))
	var trophy_s: String = "CAPTURED" if bool(GameState.boss_trophies.get(_selected_fid, false)) else "Not Captured"
	_detail_label.text = "%s (%s)\nEnemy Roster: %s\nCaptive Specialty: %s  |  Boss (%s): %s [%s]" % [
		str(fdef["name"]), str(fdef["faction_name"]), ", ".join(rnames),
		str(fdef["specialty_label"]), str(fdef["boss_name"]), str(fdef["trophy_desc"]), trophy_s
	]
	if GameState.active_faction == _selected_fid:
		_provoke_btn.text = "CITADEL ALREADY IN THIS BIOME"
		_provoke_btn.disabled = true
	elif not unlocked:
		_provoke_btn.text = "Unlock via Wave %d or Spiderweb" % int(fdef["unlock_wave"])
		_provoke_btn.disabled = true
	else:
		_provoke_btn.text = "TELEPORT CITADEL TO %s" % str(fdef["name"]).to_upper()
		_provoke_btn.disabled = false

func _on_provoke() -> void:
	if GameState.set_target_biome(_selected_fid, true):
		biome_teleported.emit(_selected_fid)
