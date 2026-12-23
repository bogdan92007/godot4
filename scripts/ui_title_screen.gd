extends Control

signal continue_requested
signal new_game_requested
signal load_game_requested
signal quit_requested

var _continue_btn: Button
var _continue_sub: Label
var _preview_canvas: Control
var _anim_t: float = 0.0

func _ready() -> void:
	_build_ui()
	refresh()

func _process(delta: float) -> void:
	if visible and _preview_canvas != null:
		_anim_t += delta
		_preview_canvas.queue_redraw()

func _style(bg: Color, border: Color, rad: int = 10) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg; sb.border_color = border
	sb.set_border_width_all(2); sb.set_corner_radius_all(rad); sb.set_content_margin_all(22)
	return sb

func _build_ui() -> void:
	var bg: ColorRect = ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color("#090611")
	add_child(bg)

	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var card: PanelContainer = PanelContainer.new()
	card.custom_minimum_size = Vector2(680, 470)
	card.add_theme_stylebox_override("panel", _style(Color("#130d21"), Color("#9333ea"), 14))
	center.add_child(card)

	var hbox: HBoxContainer = HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 24)
	card.add_child(hbox)

	# Left Showcase: Animated Heroes & Citadel Crest
	var left_v: VBoxContainer = VBoxContainer.new()
	left_v.custom_minimum_size = Vector2(270, 0)
	left_v.alignment = BoxContainer.ALIGNMENT_CENTER
	left_v.add_theme_constant_override("separation", 10)
	hbox.add_child(left_v)

	var crest: TextureRect = TextureRect.new()
	crest.texture = SpriteBank.get_tex("vault_heart")
	crest.custom_minimum_size = Vector2(86, 86)
	crest.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	left_v.add_child(crest)

	_preview_canvas = Control.new()
	_preview_canvas.custom_minimum_size = Vector2(260, 210)
	_preview_canvas.draw.connect(_draw_showcase)
	left_v.add_child(_preview_canvas)

	var tag: Label = Label.new()
	tag.text = "2.5D Dark-Fantasy Fortress Defense\nEndless Waves • Corpse Wagons • Tesla Coils\nRNG Gear • 74-Node Spiderweb • 8 Biomes"
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag.add_theme_font_size_override("font_size", 11)
	tag.add_theme_color_override("font_color", Color("#94a3b8"))
	left_v.add_child(tag)

	# Right Menu Column: Title + New / Continue / Load / Quit
	var right_v: VBoxContainer = VBoxContainer.new()
	right_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_v.alignment = BoxContainer.ALIGNMENT_CENTER
	right_v.add_theme_constant_override("separation", 12)
	hbox.add_child(right_v)

	var title: Label = Label.new()
	title.text = "DARK ELF CITADEL"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 30)
	title.add_theme_color_override("font_color", Color("#f5d0fe"))
	right_v.add_child(title)

	var sub: Label = Label.new()
	sub.text = "RIFT FORTRESS COMMAND"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 13)
	sub.add_theme_color_override("font_color", Color("#38bdf8"))
	right_v.add_child(sub)

	right_v.add_child(HSeparator.new())

	_continue_btn = Button.new()
	_continue_btn.text = "CONTINUE CAMPAIGN"
	_continue_btn.custom_minimum_size = Vector2(0, 50)
	_continue_btn.add_theme_font_size_override("font_size", 16)
	_continue_btn.modulate = Color("#4ade80")
	_continue_btn.pressed.connect(func(): continue_requested.emit())
	right_v.add_child(_continue_btn)

	_continue_sub = Label.new()
	_continue_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_continue_sub.add_theme_font_size_override("font_size", 11)
	_continue_sub.add_theme_color_override("font_color", Color("#94a3b8"))
	right_v.add_child(_continue_sub)

	var new_btn: Button = Button.new()
	new_btn.text = "NEW CAMPAIGN"
	new_btn.custom_minimum_size = Vector2(0, 46)
	new_btn.add_theme_font_size_override("font_size", 15)
	new_btn.modulate = Color("#c084fc")
	new_btn.pressed.connect(func(): new_game_requested.emit())
	right_v.add_child(new_btn)

	var load_btn: Button = Button.new()
	load_btn.text = "LOAD SAVED GAME"
	load_btn.custom_minimum_size = Vector2(0, 44)
	load_btn.add_theme_font_size_override("font_size", 14)
	load_btn.modulate = Color("#38bdf8")
	load_btn.pressed.connect(func(): load_game_requested.emit())
	right_v.add_child(load_btn)

	var quit_btn: Button = Button.new()
	quit_btn.text = "QUIT TO DESKTOP"
	quit_btn.custom_minimum_size = Vector2(0, 40)
	quit_btn.add_theme_font_size_override("font_size", 13)
	quit_btn.modulate = Color("#f87171")
	quit_btn.pressed.connect(func(): quit_requested.emit())
	right_v.add_child(quit_btn)

func refresh() -> void:
	var latest: String = GameState.get_most_recent_slot()
	if latest != "":
		var info: Dictionary = GameState.get_slot_summary(latest)
		_continue_btn.disabled = false
		_continue_btn.modulate = Color("#4ade80")
		_continue_sub.text = "Latest: %s — %s (Wave %d | %d Nodes)" % [
			latest.to_upper().replace("_", " "), str(info["faction_name"]), int(info["wave"]), int(info["nodes"])
		]
	else:
		_continue_btn.disabled = true
		_continue_btn.modulate = Color(0.55, 0.55, 0.65, 0.8)
		_continue_sub.text = "No saved campaigns found yet."

func _draw_showcase() -> void:
	var sz: Vector2 = _preview_canvas.size
	_preview_canvas.draw_rect(Rect2(Vector2.ZERO, sz), Color("#0c0816"))
	_preview_canvas.draw_rect(Rect2(Vector2.ZERO, sz), Color("#3b285c"), false, 1.5)
	var atk_c: float = fmod(_anim_t, 1.8)
	var atk_a: float = clampf(1.0 - (atk_c / 0.55), 0.0, 1.0) if atk_c < 0.55 else 0.0
	var atk_v: int = int(floor(_anim_t / 1.8)) % 3
	# Animated Dusk Marksman + Blood Vanguard standing ready!
	var mk: Dictionary = GameData.HEROES["marksman"]
	var vg: Dictionary = GameData.HEROES["vanguard"]
	UnitRenderer.draw_humanoid(_preview_canvas, Vector2(sz.x * 0.32, sz.y * 0.84), {
		"facing": 1.0, "scale": 1.55, "walk_phase": _anim_t * 3.0, "move_amt": 0.15, "idle_t": _anim_t,
		"atk_anim": atk_a, "atk_variant": atk_v, "aim_angle": -0.05,
		"weapon_type": "crossbow", "head_part": str(mk["head_part"]), "torso_part": str(mk["torso_part"]),
		"wpn_part": "wpn_crossbow_t3", "shield_part": "", "armor_c": str(mk["armor_c"]),
		"armor_hi": str(mk["armor_hi"]), "armor_dk": str(mk["armor_dk"]), "trim_c": str(mk["trim_c"]),
		"cape_c": str(mk["cape_c"]), "glow_c": "#e879f9", "armor_tier": 3, "relic_tier": 3
	})
	UnitRenderer.draw_humanoid(_preview_canvas, Vector2(sz.x * 0.70, sz.y * 0.86), {
		"facing": -1.0, "scale": 1.55, "walk_phase": _anim_t * 3.0 + 1.5, "move_amt": 0.15, "idle_t": _anim_t + 0.4,
		"atk_anim": atk_a, "atk_variant": (atk_v + 1) % 3, "aim_angle": PI,
		"weapon_type": "halberd", "head_part": str(vg["head_part"]), "torso_part": str(vg["torso_part"]),
		"wpn_part": "wpn_halberd_t3", "shield_part": "shd_dread", "armor_c": str(vg["armor_c"]),
		"armor_hi": str(vg["armor_hi"]), "armor_dk": str(vg["armor_dk"]), "trim_c": str(vg["trim_c"]),
		"cape_c": str(vg["cape_c"]), "glow_c": "#f43f5e", "armor_tier": 3, "relic_tier": 2
	})
