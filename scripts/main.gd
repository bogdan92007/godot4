extends Node2D

@onready var citadel_view: Node2D = $World/CitadelView
@onready var citadel_fx: Node2D = $World/CitadelFX
@onready var battle_system: Node2D = $World/BattleSystem
@onready var camera: Camera2D = $World/CitadelCamera
@onready var ui_layer: CanvasLayer = $UI

var title_screen: Control = null
var pre_battle_hub: Control = null
var save_load_panel: Control = null
var hud: Control = null
var deploy_bar: Control = null
var inspect_bar: PanelContainer = null
var teleport_bar: PanelContainer = null
var _teleport_lbl: Label = null
var _inspecting_citadel: bool = false
var _teleport_active: bool = false
var _teleport_timer: float = 0.0
var _teleport_panned: bool = false
var _teleport_fid: String = ""
var overlays: Dictionary = {}
var active_overlay: String = ""
var _paused_by_intel: bool = false

func _ready() -> void:
	hud = Control.new()
	hud.set_script(load("res://scripts/ui_hud.gd"))
	hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.visible = false
	ui_layer.add_child(hud)
	hud.call("setup_callbacks", Callable(self, "jump_camera"), Callable(self, "_on_open_mid_run_intel"), Callable(self, "_on_end_run_btn"), Callable(self, "_on_trigger_skill"), battle_system)

	deploy_bar = Control.new()
	deploy_bar.set_script(load("res://scripts/ui_deploy_bar.gd"))
	deploy_bar.set_anchors_preset(Control.PRESET_FULL_RECT)
	deploy_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	deploy_bar.visible = false
	ui_layer.add_child(deploy_bar)
	deploy_bar.call("set_battle_ref", battle_system)
	deploy_bar.connect("start_wave_requested", Callable(self, "_on_confirm_start_waves"))
	deploy_bar.connect("back_to_war_room_requested", Callable(self, "open_pre_battle_hub"))
	deploy_bar.connect("auto_place_requested", Callable(battle_system, "deploy_auto_place"))
	deploy_bar.connect("clear_all_requested", Callable(battle_system, "deploy_clear_all"))
	deploy_bar.connect("reroll_map_requested", Callable(self, "_on_reroll_battlefield"))
	deploy_bar.connect("pick_hero_requested", Callable(battle_system, "select_deploy_hero"))
	deploy_bar.connect("pick_tower_type_requested", Callable(battle_system, "select_deploy_tower"))
	battle_system.connect("deployment_changed", Callable(self, "_on_deployment_changed"))

	pre_battle_hub = Control.new()
	pre_battle_hub.set_script(load("res://scripts/ui_pre_battle.gd"))
	pre_battle_hub.set_anchors_preset(Control.PRESET_FULL_RECT)
	pre_battle_hub.visible = false
	ui_layer.add_child(pre_battle_hub)
	pre_battle_hub.connect("launch_battle_requested", Callable(self, "_on_launch_battle"))
	pre_battle_hub.connect("open_tab_requested", Callable(self, "open_pre_battle_overlay"))
	pre_battle_hub.connect("open_save_load_requested", Callable(self, "_on_open_save_load").bind(true))
	pre_battle_hub.connect("title_screen_requested", Callable(self, "open_title_screen"))
	pre_battle_hub.connect("inspect_citadel_requested", Callable(self, "_on_enter_inspect_citadel"))
	_build_inspect_bar()
	_build_teleport_bar()

	_register_overlay("spiderweb", "res://scripts/ui_spiderweb.gd")
	_register_overlay("world_map", "res://scripts/ui_world_map.gd")
	_register_overlay("workplaces", "res://scripts/ui_workplaces.gd")
	_register_overlay("heroes", "res://scripts/ui_heroes_forge.gd")
	_register_overlay("market", "res://scripts/ui_slave_market.gd")
	_register_overlay("briefing", "res://scripts/ui_start_menu.gd")
	overlays["briefing"].connect("biome_selected", Callable(self, "_on_biome_selected"))
	overlays["world_map"].connect("biome_teleported", Callable(self, "_on_biome_selected"))

	save_load_panel = Control.new()
	save_load_panel.set_script(load("res://scripts/ui_save_load.gd"))
	save_load_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	save_load_panel.visible = false
	ui_layer.add_child(save_load_panel)
	save_load_panel.connect("close_requested", Callable(self, "_on_close_save_load"))
	save_load_panel.connect("loaded_slot_succeeded", Callable(self, "_on_save_loaded"))

	title_screen = Control.new()
	title_screen.set_script(load("res://scripts/ui_title_screen.gd"))
	title_screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui_layer.add_child(title_screen)
	title_screen.connect("continue_requested", Callable(self, "_on_title_continue"))
	title_screen.connect("new_game_requested", Callable(self, "_on_title_new_game"))
	title_screen.connect("load_game_requested", Callable(self, "_on_open_save_load").bind(false))
	title_screen.connect("quit_requested", Callable(self, "_on_title_quit"))

	citadel_view.connect("building_clicked", Callable(self, "_on_building_clicked"))
	citadel_view.connect("portal_clicked", Callable(self, "_on_portal_clicked"))
	battle_system.connect("run_ended", Callable(self, "_on_run_ended"))

	open_title_screen()

func _register_overlay(key: String, script_path: String) -> void:
	var panel: Control = Control.new()
	panel.set_script(load(script_path))
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	panel.visible = false
	ui_layer.add_child(panel)
	if panel.has_signal("close_requested"):
		panel.connect("close_requested", Callable(self, "close_overlays"))
	overlays[key] = panel

# Single authoritative screen-mode switch — guarantees only ONE top bar / menu is ever visible!
func _set_screen_mode(mode: String) -> void:
	title_screen.visible = (mode == "title")
	pre_battle_hub.visible = (mode == "war_room")
	inspect_bar.visible = (mode == "inspect")
	teleport_bar.visible = (mode == "teleport")
	deploy_bar.visible = (mode == "deploy")
	hud.visible = (mode == "battle")
	_inspecting_citadel = (mode == "inspect")
	_teleport_active = (mode == "teleport")

	if mode != "overlay" and mode != "battle":
		for k in overlays.keys():
			overlays[k].visible = false
		active_overlay = ""
	if mode != "title" and mode != "war_room":
		save_load_panel.visible = false

	var allow_cam: bool = mode in ["inspect", "teleport", "deploy", "battle"]
	camera.set("input_blocked", not allow_cam)
	citadel_view.set("input_blocked", mode not in ["inspect", "battle"])

func _build_inspect_bar() -> void:
	inspect_bar = PanelContainer.new()
	inspect_bar.anchor_left = 0.5; inspect_bar.anchor_right = 0.5
	inspect_bar.anchor_top = 0.0; inspect_bar.anchor_bottom = 0.0
	inspect_bar.offset_left = -360; inspect_bar.offset_right = 360
	inspect_bar.offset_top = 8; inspect_bar.offset_bottom = 0
	inspect_bar.grow_vertical = Control.GROW_DIRECTION_END
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.06, 0.14, 0.94); sb.border_color = Color("#a855f7")
	sb.set_border_width_all(2); sb.set_corner_radius_all(8); sb.set_content_margin_all(6)
	inspect_bar.add_theme_stylebox_override("panel", sb)
	inspect_bar.visible = false
	ui_layer.add_child(inspect_bar)

	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	inspect_bar.add_child(row)

	var lbl: Label = Label.new()
	lbl.text = "INSPECTING CITADEL"
	lbl.add_theme_font_size_override("font_size", 12)
	lbl.add_theme_color_override("font_color", Color("#f0abfc"))
	row.add_child(lbl)

	for item in [["courtyard", "Fortress"], ["gate", "Wall"], ["village", "Village"], ["overview", "Full Map"]]:
		var cb: Button = Button.new()
		cb.text = str(item[1])
		cb.pressed.connect(jump_camera.bind(str(item[0])))
		row.add_child(cb)

	var sp: Control = Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(sp)

	var ret_b: Button = Button.new()
	ret_b.text = "War Room [Esc]"
	ret_b.modulate = Color("#fbbf24")
	ret_b.pressed.connect(open_pre_battle_hub)
	row.add_child(ret_b)

	var go_b: Button = Button.new()
	go_b.text = "DEPLOY & START"
	go_b.modulate = Color("#4ade80")
	go_b.pressed.connect(_on_launch_battle)
	row.add_child(go_b)

func _build_teleport_bar() -> void:
	teleport_bar = PanelContainer.new()
	teleport_bar.anchor_left = 0.5; teleport_bar.anchor_right = 0.5
	teleport_bar.anchor_top = 1.0; teleport_bar.anchor_bottom = 1.0
	teleport_bar.offset_left = -360; teleport_bar.offset_right = 360
	teleport_bar.offset_top = -54; teleport_bar.offset_bottom = -10
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.06, 0.16, 0.94); sb.border_color = Color("#38bdf8")
	sb.set_border_width_all(2); sb.set_corner_radius_all(8); sb.set_content_margin_all(8)
	teleport_bar.add_theme_stylebox_override("panel", sb)
	teleport_bar.visible = false
	ui_layer.add_child(teleport_bar)

	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	teleport_bar.add_child(row)

	_teleport_lbl = Label.new()
	_teleport_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_teleport_lbl.add_theme_font_size_override("font_size", 13)
	_teleport_lbl.add_theme_color_override("font_color", Color("#7dd3fc"))
	row.add_child(_teleport_lbl)

	var wr_b: Button = Button.new()
	wr_b.text = "War Room"
	wr_b.modulate = Color("#fbbf24")
	wr_b.pressed.connect(open_pre_battle_hub)
	row.add_child(wr_b)

	var insp_b: Button = Button.new()
	insp_b.text = "Inspect Citadel"
	insp_b.modulate = Color("#c084fc")
	insp_b.pressed.connect(_on_enter_inspect_citadel)
	row.add_child(insp_b)

	var dep_b: Button = Button.new()
	dep_b.text = "Deploy & Start"
	dep_b.modulate = Color("#4ade80")
	dep_b.pressed.connect(_on_launch_battle)
	row.add_child(dep_b)

func _process(delta: float) -> void:
	if _teleport_active:
		_teleport_timer += delta
		if not _teleport_panned and _teleport_timer >= 0.85:
			_teleport_panned = true
			var hq_p: Vector2 = citadel_view.call("get_village_hq_pos") if citadel_view.has_method("get_village_hq_pos") else Vector2(2360, 640)
			camera.call("jump_to", Vector2(lerpf(1180.0, hq_p.x, 0.55), 640.0), 0.68)
		if _teleport_timer >= 2.2:
			var fname: String = str(GameData.FACTIONS.get(_teleport_fid, {}).get("name", _teleport_fid)).to_upper()
			_teleport_lbl.text = "ARRIVED AT %s!" % fname
			_teleport_lbl.add_theme_color_override("font_color", Color("#4ade80"))

func _on_enter_inspect_citadel() -> void:
	close_overlays()
	_set_screen_mode("inspect")
	camera.call("jump_to", Vector2(560, 560), 0.78)

func open_title_screen() -> void:
	GameState.in_title_screen = true
	GameState.set_run_phase("PRE_BATTLE")
	_set_screen_mode("title")
	title_screen.call("refresh")

func open_pre_battle_hub() -> void:
	GameState.in_title_screen = false
	GameState.is_paused = false
	GameState.set_run_phase("PRE_BATTLE")
	_set_screen_mode("war_room")
	pre_battle_hub.call("refresh")

func _on_title_continue() -> void:
	var latest: String = GameState.get_most_recent_slot()
	if latest != "" and GameState.load_from_slot(latest):
		open_pre_battle_hub()

func _on_title_new_game() -> void:
	GameState.reset_new_game(true)
	GameState.save_to_slot("autosave", false)
	open_pre_battle_hub()

func _on_title_quit() -> void:
	get_tree().quit()

func _on_open_save_load(can_save: bool) -> void:
	save_load_panel.visible = true
	save_load_panel.call("open_panel", can_save)

func _on_close_save_load() -> void:
	save_load_panel.visible = false
	if title_screen.visible:
		title_screen.call("refresh")

func _on_save_loaded() -> void:
	save_load_panel.visible = false
	open_pre_battle_hub()

func _on_launch_battle() -> void:
	GameState.in_title_screen = false
	GameState.is_paused = false
	_set_screen_mode("deploy")
	battle_system.call("enter_deployment_phase", GameState.get_selected_checkpoint(GameState.active_faction))
	deploy_bar.call("refresh")
	camera.call("jump_to", Vector2(1240, 640), 0.78)

func _on_confirm_start_waves() -> void:
	if GameState.run_phase != "DEPLOYMENT": return
	if GameState.get_unplaced_heroes().size() > 0 or GameState.get_remaining_wall_towers() > 0:
		GameState.auto_place_remaining_units()
	_set_screen_mode("battle")
	AudioManager.play("horn", -7.0, 0.04, 0.1)
	battle_system.call("start_new_run", GameState.get_selected_checkpoint(GameState.active_faction))
	camera.call("jump_to", Vector2(1320, 640), 0.74)

func _on_deployment_changed() -> void:
	if deploy_bar != null and deploy_bar.visible:
		deploy_bar.call("refresh")

func _on_run_ended(_report: Dictionary) -> void:
	open_pre_battle_hub()

func _on_end_run_btn() -> void:
	battle_system.call("end_run_manually")

func _on_open_mid_run_intel() -> void:
	if GameState.run_phase != "RUN_ACTIVE" and not _inspecting_citadel: return
	if active_overlay == "briefing":
		close_overlays()
		return
	_paused_by_intel = not GameState.is_paused
	GameState.is_paused = true
	var br: Control = overlays["briefing"]
	br.visible = true
	br.call("open_briefing", true)
	active_overlay = "briefing"
	camera.set("input_blocked", true)
	citadel_view.set("input_blocked", true)

func open_pre_battle_overlay(key: String) -> void:
	if GameState.in_title_screen or GameState.run_phase != "PRE_BATTLE": return
	if not overlays.has(key): return
	_set_screen_mode("overlay")
	var ov: Control = overlays[key]
	ov.visible = true
	if key == "briefing":
		ov.call("open_briefing", false)
	elif ov.has_method("refresh"):
		ov.call("refresh")
	active_overlay = key

func _on_biome_selected(fid: String) -> void:
	GameState.set_target_biome(fid, true)
	_play_teleport_sequence(fid)

func _play_teleport_sequence(fid: String) -> void:
	_teleport_fid = fid
	_teleport_timer = 0.0
	_teleport_panned = false
	var fname: String = str(GameData.FACTIONS.get(fid, {}).get("name", fid)).to_upper()
	_teleport_lbl.text = "TELEPORTING CITADEL TO %s..." % fname
	_teleport_lbl.add_theme_color_override("font_color", Color("#7dd3fc"))
	_set_screen_mode("teleport")
	camera.call("jump_to", Vector2(460, 520), 0.78, true)
	if citadel_fx != null and citadel_fx.has_method("play_teleport_cinematic"):
		citadel_fx.call("play_teleport_cinematic")

func close_overlays() -> void:
	for k in overlays.keys():
		overlays[k].visible = false
	active_overlay = ""
	if GameState.in_title_screen or _teleport_active:
		return
	if GameState.run_phase == "PRE_BATTLE":
		if _inspecting_citadel:
			_set_screen_mode("inspect")
		else:
			_set_screen_mode("war_room")
			pre_battle_hub.call("refresh")
	elif GameState.run_phase == "DEPLOYMENT":
		_set_screen_mode("deploy")
	else:
		if _paused_by_intel:
			GameState.is_paused = false
			_paused_by_intel = false
		_set_screen_mode("battle")

func jump_camera(target: String) -> void:
	if GameState.run_phase != "RUN_ACTIVE" and not _inspecting_citadel and not _teleport_active: return
	if target == "gate": camera.call("jump_to", Vector2(1420, 640), 0.76)
	elif target == "courtyard": camera.call("jump_to", Vector2(460, 580), 0.82)
	elif target == "village":
		var hqp: Vector2 = citadel_view.call("get_village_hq_pos") if citadel_view.has_method("get_village_hq_pos") else Vector2(2360, 640)
		camera.call("jump_to", hqp + Vector2(-140.0, 0.0), 0.85)
	elif target == "overview": camera.call("jump_fit_all")

func _on_building_clicked(bid: String) -> void:
	if GameData.BUILDINGS.has(bid):
		var bdef: Dictionary = GameData.BUILDINGS[bid]
		GameState.notification_pushed.emit("%s — Manage in Before-Battle War Room!" % str(bdef["name"]), Color("#c084fc"))

func _on_portal_clicked() -> void:
	GameState.notification_pushed.emit("Citadel Rift Portal — End Run to Teleport to another Biome!", Color("#38bdf8"))

func _unhandled_input(event: InputEvent) -> void:
	if GameState.in_title_screen: return
	if event is InputEventKey:
		var ke: InputEventKey = event
		if not ke.pressed or ke.echo: return
		if save_load_panel.visible and ke.keycode == KEY_ESCAPE:
			_on_close_save_load()
			return
		if ke.keycode == KEY_ESCAPE:
			if active_overlay != "":
				close_overlays()
			elif _teleport_active or _inspecting_citadel:
				open_pre_battle_hub()
			elif GameState.run_phase == "DEPLOYMENT":
				if str(battle_system.get("deploy_mode")) != "":
					battle_system.call("clear_deploy_selection")
				else:
					open_pre_battle_hub()
			elif GameState.run_phase == "RUN_ACTIVE":
				GameState.is_paused = not GameState.is_paused
				GameState.state_changed.emit()
		elif ke.keycode == KEY_SPACE and GameState.run_phase == "DEPLOYMENT":
			_on_confirm_start_waves()
		elif ke.keycode == KEY_I and GameState.run_phase == "RUN_ACTIVE":
			_on_open_mid_run_intel()
		elif GameState.run_phase == "RUN_ACTIVE" and active_overlay == "":
			if ke.keycode == KEY_1: _on_trigger_skill(0)
			elif ke.keycode == KEY_2: _on_trigger_skill(1)
			elif ke.keycode == KEY_3: _on_trigger_skill(2)
			elif ke.keycode == KEY_4: _on_trigger_skill(3)
			elif ke.keycode == KEY_R:
				var st_s: String = GameState.cycle_retinue_stance()
				AudioManager.play("horn", -14.0, 0.12, 0.1)
				GameState.notification_pushed.emit("Retinue Stance: %s" % st_s.to_upper(), Color("#4ade80"))

func _on_trigger_skill(idx: int) -> void:
	battle_system.call("trigger_skill", idx)

func _on_reroll_battlefield() -> void:
	if citadel_view.has_method("regenerate_battlefield"):
		citadel_view.call("regenerate_battlefield")
		AudioManager.play("portal", -14.0, 0.14, 0.1)
