extends Control

signal close_requested

var _pan_offset: Vector2 = Vector2.ZERO
var _zoom_level: float = 0.58
var _dragging: bool = false
var _selected_id: String = "heart"

var _canvas: Control
var _lock_banner: Label
var _progress_lbl: Label
var _info_title: Label
var _info_spoke: Label
var _info_lvl: Label
var _info_desc: Label
var _info_cost: Label
var _buy_btn: Button

func _ready() -> void:
	_build_ui()
	GameState.state_changed.connect(refresh)

func _build_ui() -> void:
	var bg: ColorRect = ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.04, 0.03, 0.08, 0.97)
	add_child(bg)

	_canvas = Control.new()
	_canvas.anchor_left = 0.0
	_canvas.anchor_top = 0.0
	_canvas.anchor_right = 1.0
	_canvas.anchor_bottom = 1.0
	_canvas.offset_top = 12
	_canvas.offset_bottom = -12
	_canvas.offset_right = -332
	_canvas.clip_contents = true
	_canvas.draw.connect(_draw_web)
	_canvas.gui_input.connect(_on_canvas_input)
	add_child(_canvas)

	var side: PanelContainer = PanelContainer.new()
	side.anchor_left = 1.0
	side.anchor_right = 1.0
	side.anchor_top = 0.0
	side.anchor_bottom = 1.0
	side.offset_left = -328
	side.offset_top = 12
	side.offset_bottom = -12
	side.offset_right = -8
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0.10, 0.08, 0.17, 0.98)
	sb.border_color = Color("#7e22ce")
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(6)
	sb.set_content_margin_all(12)
	side.add_theme_stylebox_override("panel", sb)
	add_child(side)

	var v: VBoxContainer = VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	side.add_child(v)

	var hdr: HBoxContainer = HBoxContainer.new()
	v.add_child(hdr)
	var title: Label = Label.new()
	title.text = "SPIDERWEB TREE (89 NODES)"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 14)
	title.add_theme_color_override("font_color", Color("#f0abfc"))
	hdr.add_child(title)
	var close_b: Button = Button.new()
	close_b.text = "Back"
	close_b.pressed.connect(func(): close_requested.emit())
	hdr.add_child(close_b)

	_lock_banner = Label.new()
	_lock_banner.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lock_banner.add_theme_font_size_override("font_size", 12)
	v.add_child(_lock_banner)

	_progress_lbl = Label.new()
	_progress_lbl.add_theme_font_size_override("font_size", 12)
	_progress_lbl.add_theme_color_override("font_color", Color("#94a3b8"))
	v.add_child(_progress_lbl)

	var nav_row: HBoxContainer = HBoxContainer.new()
	nav_row.add_theme_constant_override("separation", 4)
	v.add_child(nav_row)
	for entry in [["Core", Vector2(0, 0)], ["N", Vector2(0, 340)], ["E", Vector2(-380, 0)], ["S", Vector2(0, -340)], ["W", Vector2(380, 0)]]:
		var fb: Button = Button.new()
		fb.text = str(entry[0])
		fb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		fb.pressed.connect(_focus_offset.bind(entry[1]))
		nav_row.add_child(fb)

	v.add_child(HSeparator.new())

	_info_title = Label.new()
	_info_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info_title.add_theme_font_size_override("font_size", 16)
	_info_title.add_theme_color_override("font_color", Color.WHITE)
	v.add_child(_info_title)

	_info_spoke = Label.new()
	_info_spoke.add_theme_font_size_override("font_size", 12)
	v.add_child(_info_spoke)

	_info_lvl = Label.new()
	_info_lvl.add_theme_font_size_override("font_size", 13)
	_info_lvl.add_theme_color_override("font_color", Color("#4ade80"))
	v.add_child(_info_lvl)

	_info_desc = Label.new()
	_info_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info_desc.add_theme_font_size_override("font_size", 13)
	v.add_child(_info_desc)

	_info_cost = Label.new()
	_info_cost.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info_cost.add_theme_font_size_override("font_size", 13)
	_info_cost.add_theme_color_override("font_color", Color("#fbbf24"))
	v.add_child(_info_cost)

	_buy_btn = Button.new()
	_buy_btn.custom_minimum_size = Vector2(0, 44)
	_buy_btn.pressed.connect(_on_buy_pressed)
	v.add_child(_buy_btn)

	var hint: Label = Label.new()
	hint.text = "Drag to pan | Scroll Wheel to zoom (42%-145%). Diamond nodes unlock Buildings, Heroes, Walls, Realms & Keystones!"
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.add_theme_font_size_override("font_size", 11)
	hint.add_theme_color_override("font_color", Color("#64748b"))
	v.add_child(hint)

func _focus_offset(off: Vector2) -> void:
	_pan_offset = off * _zoom_level
	_canvas.queue_redraw()

func refresh() -> void:
	_update_inspector()
	if _canvas != null: _canvas.queue_redraw()

func _spoke_color(spoke: String) -> Color:
	if spoke == "north": return Color("#38bdf8")
	elif spoke == "east": return Color("#f43f8e")
	elif spoke == "south": return Color("#a855f7")
	elif spoke == "west": return Color("#4ade80")
	return Color("#fbbf24")

func _on_canvas_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			_zoom_level = clampf(_zoom_level + 0.10, 0.30, 1.45)
			_canvas.queue_redraw()
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_zoom_level = clampf(_zoom_level - 0.10, 0.30, 1.45)
			_canvas.queue_redraw()
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				var hit: String = _hit_test_node(mb.position)
				if hit != "":
					_selected_id = hit
					refresh()
				else:
					_dragging = true
			else:
				_dragging = false
		elif mb.button_index == MOUSE_BUTTON_RIGHT or mb.button_index == MOUSE_BUTTON_MIDDLE:
			_dragging = mb.pressed
	elif event is InputEventMouseMotion and _dragging:
		var mm: InputEventMouseMotion = event
		_pan_offset += mm.relative
		_canvas.queue_redraw()

func _node_screen_pos(world_pt: Vector2) -> Vector2:
	return _canvas.size * 0.5 + _pan_offset + world_pt * _zoom_level

func _hit_test_node(local_pos: Vector2) -> String:
	for n in GameData.SPIDERWEB_NODES:
		var npos: Vector2 = _node_screen_pos(n["pos"])
		var r: float = (28.0 if bool(n.get("milestone", false)) else 22.0) * _zoom_level
		if local_pos.distance_to(npos) <= maxf(16.0, r):
			return str(n["id"])
	return ""

func _draw_web() -> void:
	var origin: Vector2 = _node_screen_pos(Vector2.ZERO)
	var font: Font = ThemeDB.fallback_font
	var z: float = _zoom_level

	for rad in [120.0, 260.0, 420.0, 580.0, 760.0, 930.0, 1085.0]:
		_canvas.draw_arc(origin, rad * z, 0.0, TAU, 64, Color(1, 1, 1, 0.045), 1.0)

	_canvas.draw_string(font, _node_screen_pos(Vector2(-120, -945)), "NORTH: FORTRESS, TOWERS & VOID ASCENSION", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("#38bdf8"))
	_canvas.draw_string(font, _node_screen_pos(Vector2(1145, 5)), "EAST: HERO AVATARS", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("#f43f8e"))
	_canvas.draw_string(font, _node_screen_pos(Vector2(-130, 965)), "SOUTH: WAGONS, ABATTOIR & BLOOD-TITAN ECONOMY", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("#a855f7"))
	_canvas.draw_string(font, _node_screen_pos(Vector2(-1245, 5)), "WEST: RIFT CONQUEST", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("#4ade80"))

	for n in GameData.SPIDERWEB_NODES:
		var npos: Vector2 = _node_screen_pos(n["pos"])
		var lvl: int = GameState.get_upgrade_level(str(n["id"]))
		for pid in n.get("parents", []):
			var pdef: Dictionary = GameData.get_node_def(str(pid))
			if pdef.is_empty(): continue
			var ppos: Vector2 = _node_screen_pos(pdef["pos"])
			var p_lvl: int = GameState.get_upgrade_level(str(pid))
			var line_col: Color = Color(0.24, 0.20, 0.34, 0.55)
			if lvl > 0 and p_lvl > 0: line_col = _spoke_color(str(n["spoke"]))
			elif p_lvl > 0: line_col = Color(0.62, 0.58, 0.78, 0.85)
			_canvas.draw_line(ppos, npos, line_col, (2.8 if lvl > 0 else 1.5) * maxf(0.7, z))

	var can_buy_now: bool = GameState.can_upgrade_spiderweb_now()
	for n in GameData.SPIDERWEB_NODES:
		var nid: String = str(n["id"])
		var npos: Vector2 = _node_screen_pos(n["pos"])
		var lvl: int = GameState.get_upgrade_level(nid)
		var max_l: int = int(n.get("max_level", 1))
		var unlocked: bool = GameState.is_node_unlocked(n)
		var cost: Dictionary = GameState.get_scaled_node_cost(n)
		var affordable: bool = can_buy_now and unlocked and lvl < max_l and GameState.can_afford(cost)
		var is_mile: bool = bool(n.get("milestone", false))
		var is_asc: bool = bool(n.get("ascension", false))
		var scol: Color = Color("#fde047") if is_asc else _spoke_color(str(n["spoke"]))

		var fill_c: Color = Color("#181426")
		var border_c: Color = Color("#37304d")
		if lvl >= max_l: fill_c = scol.darkened(0.55); border_c = scol
		elif affordable: fill_c = Color("#1e3829"); border_c = Color("#4ade80")
		elif unlocked: fill_c = Color("#241e38"); border_c = scol.darkened(0.25)

		var r: float = (28.0 if is_asc else (23.0 if is_mile else 18.0)) * z
		if is_asc: _canvas.draw_arc(npos, r + 4.0, 0.0, TAU, 20, Color(0.99, 0.88, 0.28, 0.45), 2.0)
		if nid == _selected_id: _canvas.draw_arc(npos, r + 5.0, 0.0, TAU, 24, Color.WHITE, 2.2)

		if is_mile:
			var pts: PackedVector2Array = PackedVector2Array([npos + Vector2(0, -r), npos + Vector2(r, 0), npos + Vector2(0, r), npos + Vector2(-r, 0)])
			_canvas.draw_colored_polygon(pts, fill_c)
			pts.append(npos + Vector2(0, -r))
			_canvas.draw_polyline(pts, border_c, 2.4)
		else:
			_canvas.draw_circle(npos, r, fill_c)
			_canvas.draw_arc(npos, r, 0.0, TAU, 22, border_c, 2.0)

		if z >= 0.52:
			_canvas.draw_string(font, npos + Vector2(-11, 4), "%d/%d" % [lvl, max_l], HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(8, int(10.0 * z)), Color.WHITE if unlocked else Color("#64748b"))
		if z >= 0.62 or nid == _selected_id or is_mile:
			var short_nm: String = str(n["name"])
			if short_nm.length() > 19: short_nm = short_nm.substr(0, 18) + "."
			_canvas.draw_string(font, npos + Vector2(-52, r + 12), short_nm, HORIZONTAL_ALIGNMENT_CENTER, 104, maxi(8, int(10.0 * z)), Color("#e2e8f0") if unlocked else Color("#64748b"))

func _update_inspector() -> void:
	var can_buy_now: bool = GameState.can_upgrade_spiderweb_now()
	if can_buy_now:
		_lock_banner.text = "BEFORE-BATTLE WAR ROOM — Upgrades Unlocked!"
		_lock_banner.add_theme_color_override("font_color", Color("#4ade80"))
	else:
		_lock_banner.text = "LOCKED DURING BATTLE — Return to War Room to spend!"
		_lock_banner.add_theme_color_override("font_color", Color("#f87171"))

	_progress_lbl.text = "Unlocked: %d / %d Nodes   |   Zoom: %d%%" % [
		GameState.get_unlocked_node_count(), GameData.SPIDERWEB_NODES.size(), int(round(_zoom_level * 100.0))
	]

	var ndef: Dictionary = GameData.get_node_def(_selected_id)
	if ndef.is_empty(): return
	var lvl: int = GameState.get_upgrade_level(_selected_id)
	var max_l: int = int(ndef.get("max_level", 1))
	var unlocked: bool = GameState.is_node_unlocked(ndef)
	var cost: Dictionary = GameState.get_scaled_node_cost(ndef)

	_info_title.text = str(ndef["name"])
	_info_spoke.text = "SPOKE: %s  %s" % [str(ndef["spoke"]).to_upper(), "(GOD-TIER ASCENSION)" if bool(ndef.get("ascension", false)) else ("(MILESTONE / KEYSTONE)" if bool(ndef.get("milestone", false)) else "(INCREMENTAL NODE)")]
	_info_spoke.add_theme_color_override("font_color", _spoke_color(str(ndef["spoke"])))
	_info_lvl.text = "Level: %d / %d" % [lvl, max_l]
	_info_desc.text = str(ndef["desc"])

	if lvl >= max_l:
		_info_cost.text = "MAXED OUT"
		_buy_btn.text = "Max Level"
		_buy_btn.disabled = true
	else:
		var parts: PackedStringArray = PackedStringArray()
		for k in cost.keys(): parts.append("%s %s" % [GameData.fmt_num(float(cost[k])), str(GameData.RESOURCE_META[k]["name"])])
		_info_cost.text = "Cost: " + ", ".join(parts)
		if not can_buy_now:
			_buy_btn.text = "Available After Run Ends"
			_buy_btn.disabled = true
		elif not unlocked:
			_buy_btn.text = "Locked (Unlock Parent First)"
			_buy_btn.disabled = true
		elif GameState.can_afford(cost):
			_buy_btn.text = "PURCHASE UPGRADE"
			_buy_btn.disabled = false
		else:
			_buy_btn.text = "Not Enough Resources"
			_buy_btn.disabled = true

func _on_buy_pressed() -> void:
	if GameState.buy_spiderweb_node(_selected_id):
		refresh()
