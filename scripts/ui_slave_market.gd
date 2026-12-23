extends Control

signal close_requested

var _status_label: Label
var _sell_box: VBoxContainer
var _art_box: VBoxContainer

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
	title.text = "DARK ELF SLAVE MARKET & PERMANENT ARTIFACTS"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 18)
	title.add_theme_color_override("font_color", Color("#f59e0b"))
	hdr.add_child(title)
	var close_b: Button = Button.new()
	close_b.text = "Back to War Room"
	close_b.pressed.connect(func(): close_requested.emit())
	hdr.add_child(close_b)

	_status_label = Label.new()
	_status_label.add_theme_font_size_override("font_size", 13)
	root.add_child(_status_label)

	var split: HBoxContainer = HBoxContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 14)
	root.add_child(split)

	var l_sc: ScrollContainer = ScrollContainer.new()
	l_sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split.add_child(l_sc)
	_sell_box = VBoxContainer.new()
	_sell_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sell_box.add_theme_constant_override("separation", 8)
	l_sc.add_child(_sell_box)

	var r_sc: ScrollContainer = ScrollContainer.new()
	r_sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split.add_child(r_sc)
	_art_box = VBoxContainer.new()
	_art_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_art_box.add_theme_constant_override("separation", 8)
	r_sc.add_child(_art_box)

func _card_style(border_c: Color) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color("#171326"); sb.border_color = border_c
	sb.set_border_width_all(1); sb.set_corner_radius_all(6); sb.set_content_margin_all(10)
	return sb

func refresh() -> void:
	var built: bool = bool(GameState.buildings_built.get("market", false))
	var marks: int = int(floor(float(GameState.resources.get("marks", 0.0))))
	_status_label.text = "Market Marks: %d   |   %s" % [
		marks,
		"Trade surplus captives for Market Marks & permanent account-wide Artifacts." if built else "LOCKED — Build the Slave Market Post in the Spiderweb South Spoke!"
	]
	_status_label.add_theme_color_override("font_color", Color("#fbbf24") if built else Color("#f87171"))

	for ch in _sell_box.get_children(): ch.queue_free()
	for ch in _art_box.get_children(): ch.queue_free()

	var l_hdr: Label = Label.new()
	l_hdr.text = "TRADE SURPLUS CAPTIVES"
	l_hdr.add_theme_font_size_override("font_size", 14)
	l_hdr.add_theme_color_override("font_color", Color("#c084fc"))
	_sell_box.add_child(l_hdr)

	for fid in GameData.FACTIONS.keys():
		var owned: int = int(GameState.slaves_owned.get(fid, 0))
		var idle: int = GameState.get_idle_slaves(str(fid))
		var card: PanelContainer = PanelContainer.new()
		card.add_theme_stylebox_override("panel", _card_style(Color("#4c356e")))
		_sell_box.add_child(card)
		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		card.add_child(row)
		var icon: TextureRect = TextureRect.new()
		icon.texture = SpriteBank.get_enemy_head(str(fid), 2)
		icon.custom_minimum_size = Vector2(40, 40)
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		row.add_child(icon)
		var lbl: Label = Label.new()
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.text = "%s — Owned: %d (%d idle)" % [str(GameData.FACTIONS[fid]["faction_name"]), owned, idle]
		lbl.add_theme_font_size_override("font_size", 12)
		row.add_child(lbl)
		var s1: Button = Button.new()
		s1.text = "Sell 1"; s1.disabled = (not built) or owned < 1
		s1.pressed.connect(GameState.sell_captives.bind(str(fid), 1))
		row.add_child(s1)
		var s5: Button = Button.new()
		s5.text = "Sell 5"; s5.disabled = (not built) or owned < 5
		s5.pressed.connect(GameState.sell_captives.bind(str(fid), 5))
		row.add_child(s5)

	var r_hdr: Label = Label.new()
	r_hdr.text = "PERMANENT ARTIFACT VAULT"
	r_hdr.add_theme_font_size_override("font_size", 14)
	r_hdr.add_theme_color_override("font_color", Color("#fbbf24"))
	_art_box.add_child(r_hdr)

	for art in GameData.ARTIFACTS:
		var aid: String = str(art["id"])
		var owned: bool = bool(GameState.artifacts_owned.get(aid, false))
		var cost_m: int = int(art["cost_marks"])
		var card: PanelContainer = PanelContainer.new()
		card.add_theme_stylebox_override("panel", _card_style(Color("#4ade80") if owned else Color("#92400e")))
		_art_box.add_child(card)
		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		card.add_child(row)
		var lbl: Label = Label.new()
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lbl.text = "%s (%d Marks)\n%s" % [str(art["name"]), cost_m, str(art["desc"])]
		lbl.add_theme_font_size_override("font_size", 12)
		row.add_child(lbl)
		var bbtn: Button = Button.new()
		bbtn.custom_minimum_size = Vector2(96, 34)
		if owned: bbtn.text = "OWNED"; bbtn.disabled = true
		else:
			bbtn.text = "Buy"; bbtn.disabled = (not built) or (marks < cost_m)
			bbtn.pressed.connect(GameState.buy_artifact.bind(aid))
		row.add_child(bbtn)
