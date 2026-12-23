extends Node2D

signal run_ended(report: Dictionary)
signal deployment_changed

const TILE_SIZE := 64
const GATE_WORLD_POS := Vector2(17 * TILE_SIZE + 8, 10 * TILE_SIZE)

var citadel_view: Node2D = null
var citadel_fx: Node2D = null
var camera: Camera2D = null
var vfx: VfxGore = VfxGore.new()
var sim: CitadelSim = CitadelSim.new()
var wildlife: WildlifeSim = WildlifeSim.new()
var boss_telegraphs: Array[Dictionary] = []
var unit_stats: Dictionary = {}
var inspected_unit_key: String = ""
var _run_elapsed_time: float = 0.0

var _last_biome_id: String = ""
var enemies_to_spawn: int = 0
var boss_pending: bool = false
var spawn_timer: float = 0.0
var next_wave_delay: float = 0.0
var global_time: float = 0.0

var _run_start_wave: int = 1
var _run_gold: float = 0.0
var _run_captives: int = 0
var _run_crates: int = 0
var _run_corpses_hauled: int = 0
var _run_kills: int = 0
var _run_gear_total: int = 0
var _run_auto_salvaged: int = 0
var acid_pools: Array[Dictionary] = []
var orbital_beams: Array[Dictionary] = []
var _orbital_cd: float = 4.0
var _vacuum_cd: float = 3.5
var _hitstop_timer: float = 0.0
var _siege_target_uid: String = ""
var _village_buildings_razed: int = 0

# Pre-Run Interactive Deployment State (Place & Move Heroes + Modular Wall Towers!)
var deploy_mode: String = "" # "", "hero", "tower_new", "tower_move"
var deploy_id: String = ""
var deploy_from_idx: int = -1
var _run_gear_counts: Dictionary = {1: 0, 2: 0, 3: 0, 4: 0, 5: 0}

# 4 Cooldown-Based Active Tactical Skills ([1]-[4])
var skill_cds: Array[float] = [0.0, 0.0, 0.0, 0.0]
const SKILL_MAX_CDS: Array[float] = [14.0, 20.0, 22.0, 18.0]
const SKILL_NAMES: Array[String] = ["[1] Volley", "[2] Overcharge", "[3] Rally", "[4] Iron Nets"]
var buff_tesla_overcharge: float = 0.0
var buff_bloodhorn: float = 0.0
var buff_net_barrage: float = 0.0

var heroes: Array[Dictionary] = []
var tesla_towers: Array[Dictionary] = []
var retinues: Array[Dictionary] = []
var enemies: Array[Dictionary] = []
var projectiles: Array[Dictionary] = []
var enemy_projectiles: Array[Dictionary] = []

# Persistent Stacking Drops (stack forever within same biome; auto-banked on biome teleport!)
var downed_captives: Array[Dictionary] = []
var loot_crates: Array[Dictionary] = []
var gear_drops: Array[Dictionary] = []

func _ready() -> void:
	citadel_view = get_parent().get_node_or_null("CitadelView")
	citadel_fx = get_parent().get_node_or_null("CitadelFX")
	camera = get_parent().get_node_or_null("CitadelCamera")
	_last_biome_id = GameState.active_faction
	wildlife.spawn_for_biome(_last_biome_id)
	GameState.state_changed.connect(_sync_units)
	GameState.faction_changed.connect(_on_faction_changed)
	_sync_units()

func _on_faction_changed(new_fid: String) -> void:
	if new_fid != _last_biome_id:
		_bank_and_clear_biome_drops()
		_last_biome_id = new_fid
		wildlife.spawn_for_biome(new_fid)
	_clear_for_new_run()
	if GameState.run_phase == "RUN_ACTIVE":
		start_new_run(GameState.current_wave)
	else:
		queue_redraw()

# Biome Switch Hygiene: Auto-bank remaining RNG Gear & Crates, wipe old biome's corpses/captives!
func _bank_and_clear_biome_drops() -> void:
	var banked_gear: int = 0
	var banked_crates: int = 0
	for gd in gear_drops:
		GameState.add_loot_item(gd["item"], true)
		banked_gear += 1
	gear_drops.clear()
	for cr in loot_crates:
		var rk: String = str(cr["res"])
		GameState.resources[rk] = float(GameState.resources.get(rk, 0.0)) + float(cr["amt"])
		if bool(cr.get("is_gilded", false)):
			var b_map: Dictionary = cr.get("bonus_bundle", {})
			for bk in b_map.keys():
				GameState.resources[bk] = float(GameState.resources.get(bk, 0.0)) + float(b_map[bk])
		banked_crates += int(cr.get("stack", 1))
	loot_crates.clear()
	downed_captives.clear()
	vfx.clear_battlefield_fx()
	acid_pools.clear()
	orbital_beams.clear()
	boss_telegraphs.clear()
	sim.reset_haulers_and_wagons()
	if banked_gear > 0 or banked_crates > 0:
		GameState.notification_pushed.emit("Rift Teleport: Auto-banked %d Gear & %d Crates!" % [banked_gear, banked_crates], Color("#38bdf8"))

func _clear_for_new_run() -> void:
	enemies.clear()
	projectiles.clear()
	enemy_projectiles.clear()
	vfx.clear_battlefield_fx()
	acid_pools.clear()
	orbital_beams.clear()
	boss_telegraphs.clear()
	sim.reset_haulers_and_wagons()
	for c in downed_captives: c["claimed"] = false
	for cr in loot_crates: cr["claimed"] = false
	for gd in gear_drops: gd["claimed"] = false
	for r in retinues:
		r["hp"] = r["max_hp"]; r["respawn_timer"] = 0.0
		r["pos"] = r["rally_pos"]; r["target"] = null; r["atk_anim"] = 0.0

func start_new_run(start_w: int) -> void:
	if GameState.active_faction != _last_biome_id:
		_bank_and_clear_biome_drops()
		_last_biome_id = GameState.active_faction
	_clear_for_new_run()
	_run_start_wave = maxi(1, start_w)
	_run_gold = 0.0; _run_captives = 0; _run_crates = 0; _run_corpses_hauled = 0; _run_kills = 0
	_run_gear_total = 0
	_run_auto_salvaged = 0
	_village_buildings_razed = 0
	_run_elapsed_time = 0.0
	unit_stats.clear()
	inspected_unit_key = ""
	_siege_target_uid = ""
	_hitstop_timer = 0.0
	acid_pools.clear()
	orbital_beams.clear()
	boss_telegraphs.clear()
	_scale_village_buildings_hp(_run_start_wave)
	clear_deploy_selection()
	_run_gear_counts = {1: 0, 2: 0, 3: 0, 4: 0, 5: 0}
	skill_cds = [0.0, 0.0, 0.0, 0.0]
	buff_tesla_overcharge = 0.0; buff_bloodhorn = 0.0; buff_net_barrage = 0.0
	GameState.gate_hp = GameState.gate_max_hp
	GameState.set_run_phase("RUN_ACTIVE")
	_setup_wave(_run_start_wave)
	_sync_units()
	queue_redraw()

func _setup_wave(w: int) -> void:
	GameState.current_wave = maxi(1, w)
	enemies_to_spawn = 5 + int(floor(float(w) * 1.8))
	boss_pending = (w % 10 == 0)
	spawn_timer = 0.70
	next_wave_delay = 0.0

func end_run_manually() -> void:
	if GameState.run_phase == "PRE_BATTLE": return
	_finish_run(true)

func _finish_run(retreated: bool) -> void:
	enemies.clear(); projectiles.clear(); enemy_projectiles.clear()
	var end_w: int = GameState.current_wave
	# Reset next run's default start wave cleanly to the player's chosen checkpoint (no trap!)
	GameState.current_wave = GameState.get_selected_checkpoint(GameState.active_faction)
	GameState.gate_hp = GameState.gate_max_hp
	var rep: Dictionary = {
		"start_wave": _run_start_wave, "end_wave": end_w, "retreated": retreated,
		"gold": int(round(_run_gold)), "captives": _run_captives, "crates": _run_crates,
		"corpses_hauled": _run_corpses_hauled, "kills": _run_kills,
		"pending_drops": loot_crates.size() + downed_captives.size() + gear_drops.size(),
		"razed": _village_buildings_razed, "gear_total": _run_gear_total, "gear_counts": _run_gear_counts.duplicate(), "auto_salvaged": _run_auto_salvaged
	}
	GameState.last_run_report = rep
	GameState.set_run_phase("PRE_BATTLE")
	GameState.save_to_slot("autosave", false)
	run_ended.emit(rep)


func enter_deployment_phase(start_w: int) -> void:
	if GameState.active_faction != _last_biome_id:
		_bank_and_clear_biome_drops()
		_last_biome_id = GameState.active_faction
	_clear_for_new_run()
	# Procedurally generate a fresh Enemy Village & Battlefield terrain layout for every run!
	if citadel_view != null and citadel_view.has_method("regenerate_battlefield"):
		citadel_view.call("regenerate_battlefield")
	GameState.current_wave = maxi(1, start_w)
	GameState.gate_hp = GameState.gate_max_hp
	GameState.set_run_phase("DEPLOYMENT")
	clear_deploy_selection()
	# Automatically select the first unplaced Hero (or first available Wall Tower) so the player can place immediately!
	var unp: Array[String] = GameState.get_unplaced_heroes()
	if not unp.is_empty():
		select_deploy_hero(unp[0])
	elif GameState.get_remaining_wall_towers() > 0:
		select_deploy_tower("tesla")
	_sync_units()
	deployment_changed.emit()
	queue_redraw()

func clear_deploy_selection() -> void:
	deploy_mode = ""
	deploy_id = ""
	deploy_from_idx = -1
	deployment_changed.emit()

func select_deploy_hero(hid: String) -> void:
	if not bool(GameState.heroes_unlocked.get(hid, false)): return
	deploy_mode = "hero"
	deploy_id = hid
	deploy_from_idx = -1
	deployment_changed.emit()
	queue_redraw()

func select_deploy_tower(ttype: String) -> void:
	if not GameState.is_tower_type_unlocked(ttype): return
	if deploy_mode == "tower_move" and deploy_from_idx >= 0:
		# Change the type of the currently picked-up tower!
		deploy_id = ttype
		deployment_changed.emit()
		queue_redraw()
		return
	if GameState.get_remaining_wall_towers() <= 0: return
	deploy_mode = "tower_new"
	deploy_id = ttype
	deploy_from_idx = -1
	deployment_changed.emit()
	queue_redraw()

func deploy_auto_place() -> void:
	GameState.auto_place_remaining_units()
	clear_deploy_selection()
	AudioManager.play("loot", -12.0, 0.08, 0.05)
	_sync_units()
	deployment_changed.emit()
	queue_redraw()

func deploy_clear_all() -> void:
	GameState.hero_placements.clear()
	GameState.placed_wall_towers.clear()
	clear_deploy_selection()
	GameState.state_changed.emit()
	var unp: Array[String] = GameState.get_unplaced_heroes()
	if not unp.is_empty():
		select_deploy_hero(unp[0])
	_sync_units()
	deployment_changed.emit()
	queue_redraw()

func _hero_pad_world_pos(slot_idx: int) -> Vector2:
	var t: Vector2 = GameData.HERO_DEPLOY_SLOTS[slot_idx]
	return Vector2(t.x * TILE_SIZE + 32.0, t.y * TILE_SIZE + 44.0)

func _tower_socket_world_pos(sock_idx: int) -> Vector2:
	var t: Vector2i = GameData.TESLA_WALL_SLOTS[sock_idx]
	return Vector2(t.x * TILE_SIZE + 32.0, t.y * TILE_SIZE + 32.0)

func _find_nearest_hero_pad(wpos: Vector2, max_d: float) -> int:
	var best: int = -1; var bd: float = max_d
	for i in range(GameData.HERO_DEPLOY_SLOTS.size()):
		var d: float = wpos.distance_to(_hero_pad_world_pos(i))
		if d < bd: bd = d; best = i
	return best

func _find_nearest_tower_socket(wpos: Vector2, max_d: float) -> int:
	var best: int = -1; var bd: float = max_d
	for i in range(GameData.TESLA_WALL_SLOTS.size()):
		var d: float = wpos.distance_to(_tower_socket_world_pos(i))
		if d < bd: bd = d; best = i
	return best

func _handle_deployment_click(mb: InputEventMouseButton) -> bool:
	var wpos: Vector2 = get_global_mouse_position()
	var h_pad: int = _find_nearest_hero_pad(wpos, 38.0)
	var t_sock: int = _find_nearest_tower_socket(wpos, 38.0)

	# RIGHT-CLICK: Cancel pickup OR unplace clicked Hero/Tower back to tray!
	if mb.button_index == MOUSE_BUTTON_RIGHT:
		if deploy_mode != "":
			clear_deploy_selection()
			queue_redraw()
			return true
		if h_pad >= 0:
			var occ_h: String = GameState.get_hero_at_slot(h_pad)
			if occ_h != "":
				GameState.unplace_hero(occ_h)
				AudioManager.play("hit", -14.0, 0.1, 0.05)
				_sync_units(); deployment_changed.emit(); queue_redraw()
				return true
		if t_sock >= 0 and GameState.get_tower_at_socket(t_sock) != "":
			GameState.set_tower_at_socket(t_sock, "")
			AudioManager.play("hit", -14.0, 0.1, 0.05)
			_sync_units(); deployment_changed.emit(); queue_redraw()
			return true
		return false

	if mb.button_index != MOUSE_BUTTON_LEFT:
		return false

	# LEFT-CLICK: Place, Move, Swap or Pick Up!
	if deploy_mode == "hero":
		if h_pad >= 0:
			GameState.place_hero_at_slot(deploy_id, h_pad)
			AudioManager.play("loot", -12.0, 0.08, 0.05)
			vfx.spawn_ring(_hero_pad_world_pos(h_pad) + Vector2(0, -14), 34.0, 0.35, Color("#f472b6"), "ring")
			clear_deploy_selection()
			# Smoothly auto-select next unplaced Hero or available Tower!
			var unp: Array[String] = GameState.get_unplaced_heroes()
			if not unp.is_empty(): select_deploy_hero(unp[0])
			elif GameState.get_remaining_wall_towers() > 0: select_deploy_tower("tesla")
			_sync_units(); queue_redraw()
			return true
		# Allow clicking a placed tower directly to switch selection to moving it
		if t_sock >= 0 and GameState.get_tower_at_socket(t_sock) != "":
			deploy_mode = "tower_move"
			deploy_id = GameState.get_tower_at_socket(t_sock)
			deploy_from_idx = t_sock
			deployment_changed.emit(); queue_redraw()
			return true
		return false

	elif deploy_mode == "tower_new":
		if t_sock >= 0:
			if GameState.set_tower_at_socket(t_sock, deploy_id):
				AudioManager.play("tesla", -12.0, 0.08, 0.05)
				vfx.spawn_ring(_tower_socket_world_pos(t_sock), 38.0, 0.35, Color("#38bdf8"), "ring")
				if GameState.get_remaining_wall_towers() <= 0:
					clear_deploy_selection()
				_sync_units(); deployment_changed.emit(); queue_redraw()
				return true
		if h_pad >= 0:
			var occ_h2: String = GameState.get_hero_at_slot(h_pad)
			if occ_h2 != "":
				select_deploy_hero(occ_h2)
				return true
		return false

	elif deploy_mode == "tower_move":
		if t_sock >= 0:
			if t_sock == deploy_from_idx:
				# Update type in-place if user changed tower type while moving!
				GameState.set_tower_at_socket(t_sock, deploy_id)
			else:
				var prev_type: String = GameState.get_tower_at_socket(deploy_from_idx)
				if prev_type != deploy_id:
					GameState.placed_wall_towers[str(deploy_from_idx)] = deploy_id
				GameState.move_tower_socket(deploy_from_idx, t_sock)
			AudioManager.play("tesla", -12.0, 0.08, 0.05)
			vfx.spawn_ring(_tower_socket_world_pos(t_sock), 38.0, 0.35, Color("#38bdf8"), "ring")
			clear_deploy_selection(); _sync_units(); queue_redraw()
			return true
		return false

	else:
		# Not currently holding anything -> Left-click any placed Hero or Wall Tower to pick it up & move!
		if h_pad >= 0:
			var occ: String = GameState.get_hero_at_slot(h_pad)
			if occ != "":
				select_deploy_hero(occ)
				return true
		if t_sock >= 0 and GameState.get_tower_at_socket(t_sock) != "":
			deploy_mode = "tower_move"
			deploy_id = GameState.get_tower_at_socket(t_sock)
			deploy_from_idx = t_sock
			deployment_changed.emit(); queue_redraw()
			return true
		return false



func _ensure_stat_entry(skey: String, nm: String, kind: String, rng: float, col: Color, icon_tex: String, is_part: bool, extra_txt: String, wpos: Vector2, stat_line: String = "", parent_hero_key: String = "", group_key: String = "") -> void:
	if not unit_stats.has(skey):
		unit_stats[skey] = {
			"key": skey, "name": nm, "kind": kind, "kills": 0, "total_dmg": 0.0,
			"recent_hits": [], "range": rng, "color": col,
			"icon_tex": icon_tex, "is_part_icon": is_part, "extra": extra_txt, "pos": wpos,
			"stat_line": stat_line, "parent_hero_key": parent_hero_key, "group_key": group_key
		}
	else:
		var d: Dictionary = unit_stats[skey]
		d["name"] = nm; d["range"] = rng; d["extra"] = extra_txt; d["pos"] = wpos; d["color"] = col
		d["stat_line"] = stat_line; d["parent_hero_key"] = parent_hero_key; d["group_key"] = group_key

func _record_stat_dmg(skey: String, dmg: int) -> void:
	if skey == "" or dmg <= 0 or not unit_stats.has(skey): return
	var d: Dictionary = unit_stats[skey]
	d["total_dmg"] = float(d["total_dmg"]) + float(dmg)
	var rh: Array = d["recent_hits"]
	rh.append([global_time, float(dmg)])
	var gk: String = str(d.get("group_key", ""))
	if gk != "" and gk != skey and unit_stats.has(gk):
		var gd: Dictionary = unit_stats[gk]
		gd["total_dmg"] = float(gd["total_dmg"]) + float(dmg)
		var grh: Array = gd["recent_hits"]
		grh.append([global_time, float(dmg)])

func _record_stat_kill(skey: String) -> void:
	if skey == "" or not unit_stats.has(skey): return
	var d: Dictionary = unit_stats[skey]
	d["kills"] = int(d["kills"]) + 1
	var gk: String = str(d.get("group_key", ""))
	if gk != "" and gk != skey and unit_stats.has(gk):
		var gd: Dictionary = unit_stats[gk]
		gd["kills"] = int(gd["kills"]) + 1

func _compute_dps_pair(d: Dictionary) -> Vector2:
	var rh: Array = d["recent_hits"]
	var cutoff: float = global_time - 5.0
	var sum_5s: float = 0.0
	var write_i: int = 0
	for ri in range(rh.size()):
		var entry: Array = rh[ri]
		if float(entry[0]) >= cutoff:
			sum_5s += float(entry[1])
			rh[write_i] = entry
			write_i += 1
	rh.resize(write_i)
	var live_dps: float = sum_5s / maxf(1.0, minf(5.0, maxf(0.1, _run_elapsed_time)))
	var avg_dps: float = float(d["total_dmg"]) / maxf(1.0, _run_elapsed_time)
	return Vector2(live_dps, avg_dps)

func _build_hero_stat_line(hid: String) -> String:
	var st: Dictionary = GameState.get_hero_combat_stats(hid)
	var dr: Vector2i = GameState.get_hero_damage_range(hid, false)
	var aoe_i: int = int(round(float(st["aoe"])))
	var line: String = "Dmg %s-%s | CD %.2fs | Crit %d%% (%.1fx) | Pen %d%% | Rng %d" % [
		GameData.fmt_num(float(dr.x)), GameData.fmt_num(float(dr.y)),
		float(st["cooldown"]), int(round(float(st["crit"]) * 100.0)),
		float(st["crit_mult"]), int(round(float(st["armor_pen"]) * 100.0)),
		int(round(float(st["range"])))
	]
	if aoe_i > 0: line += " | AoE %d" % aoe_i
	return line

func _build_retinue_stat_line(hid: String) -> String:
	var rst: Dictionary = GameState.get_retinue_combat_stats(hid)
	var aoe_i: int = int(round(float(rst["aoe"])))
	var line: String = "Dmg %s-%s | CD %.2fs | Crit %d%% | Pen %d%% | Rng %d | Spd %d" % [
		GameData.fmt_num(float(rst["min_dmg"])), GameData.fmt_num(float(rst["max_dmg"])),
		float(rst["cooldown"]), int(round(float(rst["crit"]) * 100.0)),
		int(round(float(rst["armor_pen"]) * 100.0)), int(round(float(rst["range"]))),
		int(round(float(rst["speed"])))
	]
	if aoe_i > 0: line += " | AoE %d" % aoe_i
	return line

func clear_inspected_unit() -> void:
	inspected_unit_key = ""

func get_inspected_unit_stats() -> Dictionary:
	if inspected_unit_key == "" or not unit_stats.has(inspected_unit_key):
		return {}
	var d: Dictionary = unit_stats[inspected_unit_key]
	var dps: Vector2 = _compute_dps_pair(d)
	var kind: String = str(d["kind"])
	var out: Dictionary = {
		"key": inspected_unit_key, "name": str(d["name"]), "kind": kind,
		"kills": int(d["kills"]), "total_dmg": float(d["total_dmg"]),
		"live_dps": dps.x, "avg_dps": dps.y, "range": float(d["range"]),
		"color": d["color"], "icon_tex": str(d["icon_tex"]),
		"is_part_icon": bool(d["is_part_icon"]), "extra": str(d["extra"]),
		"stat_line": str(d.get("stat_line", "")), "pos": d["pos"]
	}

	if kind == "hero":
		var hid: String = inspected_unit_key.trim_prefix("hero_")
		var gk: String = "retgroup_" + hid
		var rst: Dictionary = GameState.get_retinue_combat_stats(hid)
		var alive_cnt: int = 0
		var hp_cur: float = 0.0
		var hp_max: float = 0.0
		var min_resp: float = 0.0
		for r in retinues:
			if str(r["hero_id"]) == hid:
				hp_max += float(r["max_hp"])
				if float(r["respawn_timer"]) <= 0.0:
					alive_cnt += 1
					hp_cur += maxf(0.0, float(r["hp"]))
				else:
					if min_resp <= 0.0 or float(r["respawn_timer"]) < min_resp:
						min_resp = float(r["respawn_timer"])
		var r_dmg: float = 0.0
		var r_kills: int = 0
		var r_dps: Vector2 = Vector2.ZERO
		if unit_stats.has(gk):
			var gd: Dictionary = unit_stats[gk]
			r_dps = _compute_dps_pair(gd)
			r_dmg = float(gd["total_dmg"])
			r_kills = int(gd["kills"])
		var comb_dmg: float = float(d["total_dmg"]) + r_dmg
		var hero_share: float = (float(d["total_dmg"]) / comb_dmg) if comb_dmg > 0.0 else 0.5
		out["stat_line"] = _build_hero_stat_line(hid)
		out["retinue"] = {
			"name": str(rst["name"]), "count": int(rst["count"]), "alive": alive_cnt,
			"hp_cur": hp_cur, "hp_max": maxf(1.0, hp_max), "respawn_eta": min_resp,
			"live_dps": r_dps.x, "avg_dps": r_dps.y, "kills": r_kills, "total_dmg": r_dmg,
			"range": float(rst["range"]), "stat_line": _build_retinue_stat_line(hid),
			"asc_lvl": int(rst["ascension_lvl"])
		}
		out["comb_dmg"] = comb_dmg
		out["comb_kills"] = int(d["kills"]) + r_kills
		out["comb_live_dps"] = dps.x + r_dps.x
		out["hero_share"] = hero_share

	elif kind == "retinue":
		var p_key: String = str(d.get("parent_hero_key", ""))
		var hid_r: String = p_key.trim_prefix("hero_")
		var r_pos: Vector2 = d["pos"]
		var r_hp: float = 0.0; var r_max: float = 1.0; var r_resp: float = 0.0
		for r in retinues:
			if str(r["uid"]) == inspected_unit_key:
				r_pos = r["pos"]; r_hp = maxf(0.0, float(r["hp"])); r_max = maxf(1.0, float(r["max_hp"])); r_resp = float(r["respawn_timer"])
				d["pos"] = r_pos
				break
		out["pos"] = r_pos
		out["stat_line"] = _build_retinue_stat_line(hid_r)
		var hp_txt: String = "Respawning %.1fs" % r_resp if r_resp > 0.0 else "HP %s/%s" % [GameData.fmt_num(r_hp), GameData.fmt_num(r_max)]
		out["extra"] = "Retinue of %s | Asc Lv%d | %s" % [str(GameData.HEROES[hid_r]["name"]), GameState.get_retinue_ascension_level(), hp_txt]
		if unit_stats.has(p_key):
			var pd: Dictionary = unit_stats[p_key]
			var pdps: Vector2 = _compute_dps_pair(pd)
			var sq_key: String = "retgroup_" + hid_r
			var sq_dmg: float = float(unit_stats[sq_key]["total_dmg"]) if unit_stats.has(sq_key) else float(d["total_dmg"])
			var sq_kills: int = int(unit_stats[sq_key]["kills"]) if unit_stats.has(sq_key) else int(d["kills"])
			var comb_tot: float = float(pd["total_dmg"]) + sq_dmg
			out["parent_hero"] = {
				"name": str(pd["name"]), "live_dps": pdps.x, "avg_dps": pdps.y,
				"kills": int(pd["kills"]), "total_dmg": float(pd["total_dmg"]),
				"stat_line": _build_hero_stat_line(hid_r),
				"squad_dmg": sq_dmg, "squad_kills": sq_kills,
				"comb_dmg": comb_tot, "hero_share": (float(pd["total_dmg"]) / comb_tot) if comb_tot > 0.0 else 0.5
			}
	return out

func _find_inspectable_unit_at(wpos: Vector2) -> String:
	for h in heroes:
		if wpos.distance_to(h["pos"] + Vector2(0, -16)) <= 34.0:
			return str(h["uid"])
	for tt in tesla_towers:
		if wpos.distance_to(tt["pos"] + Vector2(0, 12)) <= 36.0:
			return "tower_%d" % int(tt["idx"])
	for r in retinues:
		if float(r["respawn_timer"]) <= 0.0 and wpos.distance_to(r["pos"] + Vector2(0, -18)) <= 26.0:
			return str(r["uid"])
	return ""

func _get_buildings() -> Array:
	if citadel_view != null and citadel_view.has_method("get_village_buildings"):
		return citadel_view.call("get_village_buildings")
	return []

func _get_obstacles() -> Array:
	if citadel_view != null and citadel_view.has_method("get_obstacles"):
		return citadel_view.call("get_obstacles")
	return []

func _scale_village_buildings_hp(w: int) -> void:
	var tier: int = get_current_gear_tier(w)
	var mult: float = (1.0 + float(w - 1) * 0.34) * pow(1.85, float(tier - 1))
	for b in _get_buildings():
		var hp_val: float = maxf(60.0, round(float(b.get("base_hp", 180.0)) * mult))
		b["max_hp"] = hp_val
		b["hp"] = hp_val
		b["destroyed"] = false
		b["hit_flash"] = 0.0

func _find_building_at_point(wpos: Vector2) -> Variant:
	for b in _get_buildings():
		if bool(b.get("destroyed", false)): continue
		var bp: Vector2 = b["pos"]
		var sz: Vector2 = b["size"]
		var rect: Rect2 = Rect2(bp + Vector2(-sz.x * 0.5, float(b["y_off"])), sz)
		if rect.has_point(wpos):
			return b
	return null

func _find_target_building(origin: Vector2, max_range: float) -> Variant:
	var best = null
	var best_d: float = max_range
	for b in _get_buildings():
		if bool(b.get("destroyed", false)): continue
		var d: float = origin.distance_to(b["pos"])
		if str(b["uid"]) == _siege_target_uid and d <= max_range + 450.0:
			return b
		if d < best_d:
			best_d = d
			best = b
	return best

func _damage_building(b: Dictionary, dmg: int, hit_dir: Vector2) -> void:
	if bool(b.get("destroyed", false)): return
	b["hp"] = maxf(0.0, float(b["hp"]) - float(dmg))
	b["hit_flash"] = 1.0
	var bp: Vector2 = b["pos"]
	vfx.spawn_armor_sparks(bp + Vector2(0.0, -10.0), hit_dir, 5)
	vfx.spawn_text(bp + Vector2(randf_range(-14.0, 14.0), -58.0), "-%d" % dmg, Color("#fb923c"), false)
	AudioManager.play("hit", -14.0, 0.16, 0.08)
	if float(b["hp"]) <= 0.0:
		_destroy_building(b)

func _destroy_building(b: Dictionary) -> void:
	b["destroyed"] = true
	b["hp"] = 0.0
	_village_buildings_razed += 1
	var bp: Vector2 = b["pos"]
	if str(b["uid"]) == _siege_target_uid:
		_siege_target_uid = ""
	var obs_arr: Array = _get_obstacles()
	for i in range(obs_arr.size() - 1, -1, -1):
		if str(obs_arr[i].get("kind", "")) == "building" and bp.distance_to(obs_arr[i]["pos"]) < 14.0:
			obs_arr.remove_at(i)

	var is_hq: bool = (str(b["kind"]) == "hq")
	vfx.spawn_building_collapse(bp, 84.0 if is_hq else 58.0)
	wildlife.scatter_near(bp, 320.0)
	AudioManager.play("blast", -4.0 if is_hq else -7.0, 0.08, 0.04)
	_shake(0.70 if is_hq else 0.42)
	_hitstop_timer = maxf(_hitstop_timer, 0.05 if is_hq else 0.03)
	vfx.spawn_text(bp + Vector2(0, -68), "RAZED! LOOT CHEST!" if not is_hq else "HQ RAZED! MEGA LOOT!", Color("#fde047"), true)
	GameState.notification_pushed.emit("Razed %s! Gilded Loot Chests dropped!" % str(b["name"]), Color("#fbbf24"))

	var fid: String = GameState.active_faction
	var tier: int = get_current_gear_tier(GameState.current_wave)
	var loot_m: float = GameState.get_loot_mult() * float(b.get("loot_mult", 3.0))
	var chest_cnt: int = int(b.get("chest_count", 1))
	var spec_res: String = str(GameData.FACTIONS[fid]["specialty"])

	for ci in range(chest_cnt):
		var cpos: Vector2 = bp + Vector2(randf_range(-42.0, 42.0), randf_range(-20.0, 32.0))
		var base_amt: float = (18.0 + float(GameState.current_wave) * 4.5) * float(tier) * loot_m / float(chest_cnt)
		var bundle: Dictionary = {
			"gold": round((35.0 + float(GameState.current_wave) * 9.0) * float(tier) * loot_m / float(chest_cnt)),
			"iron": round((8.0 + float(GameState.current_wave) * 1.4) * float(tier) * (1.6 if is_hq else 1.0)),
			"stone": round((10.0 + float(GameState.current_wave) * 1.5) * float(tier)),
			"wood": round((8.0 + float(GameState.current_wave) * 1.2) * float(tier))
		}
		if tier >= 2 or is_hq:
			bundle["aluminum"] = round(10.0 * float(tier) * (1.8 if is_hq else 1.0))
			bundle["crystals"] = round(6.0 * float(tier) * (1.8 if is_hq else 1.0))
		if tier >= 3 or (is_hq and GameState.current_wave >= 10):
			bundle["titanium"] = round(8.0 * float(tier))
			bundle["souls"] = round(7.0 * float(tier))
		loot_crates.append({
			"pos": cpos, "res": spec_res, "amt": round(base_amt), "stack": 1,
			"claimed": false, "is_gilded": true, "bonus_bundle": bundle
		})

	var unlocked_h: Array[String] = GameState.get_unlocked_hero_ids()
	var luck: float = GameState.get_gear_rarity_luck() + (0.45 if is_hq else 0.18)
	var g_cnt: int = int(b.get("gear_drops", 0))
	var min_r: int = int(b.get("min_rarity", 2))
	for _g in range(g_cnt):
		_spawn_gear_drop(bp + Vector2(randf_range(-34.0, 34.0), randf_range(-18.0, 24.0)), GameData.roll_rng_gear(GameState.current_wave, unlocked_h, min_r, luck))
	GameState.state_changed.emit()

func _unhandled_input(event: InputEvent) -> void:
	if GameState.in_title_screen: return
	if GameState.run_phase == "DEPLOYMENT":
		if event is InputEventMouseButton and event.pressed:
			if _handle_deployment_click(event):
				get_viewport().set_input_as_handled()
		return
	if GameState.run_phase != "RUN_ACTIVE": return
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			var wpos: Vector2 = get_global_mouse_position()
			for i in range(gear_drops.size() - 1, -1, -1):
				var gd: Dictionary = gear_drops[i]
				if wpos.distance_to(gd["pos"]) <= 28.0:
					_collect_gear_drop(gd)
					gear_drops.remove_at(i)
					get_viewport().set_input_as_handled()
					return
			var b_clicked = _find_building_at_point(wpos)
			if b_clicked != null:
				var buid: String = str(b_clicked["uid"])
				if _siege_target_uid == buid:
					_siege_target_uid = ""
					vfx.spawn_text(b_clicked["pos"] + Vector2(0, -64), "TARGET CLEARED", Color("#94a3b8"), false)
				else:
					_siege_target_uid = buid
					AudioManager.play("horn", -14.0, 0.14, 0.1)
					vfx.spawn_text(b_clicked["pos"] + Vector2(0, -64), "SIEGE TARGET!", Color("#f43f5e"), true)
				get_viewport().set_input_as_handled()
				return
			var insp_k: String = _find_inspectable_unit_at(wpos)
			if insp_k != "":
				inspected_unit_key = "" if inspected_unit_key == insp_k else insp_k
				AudioManager.play("hit", -18.0, 0.08, 0.05)
				get_viewport().set_input_as_handled()
				return
			if inspected_unit_key != "":
				inspected_unit_key = ""

func _collect_gear_drop(gd: Dictionary) -> void:
	var item: Dictionary = gd["item"]
	var kept: bool = GameState.add_loot_item(item, true)
	var r_idx: int = clampi(int(item.get("rarity", 1)), 1, 5)
	var col: Color = Color(str(item["rarity_color"]))
	if not kept:
		_run_auto_salvaged += 1
		AudioManager.play("hit", -15.0, 0.12, 0.08)
		vfx.spawn_text(gd["pos"] + Vector2(0, -34), "AUTO-SALVAGED", Color("#fbbf24"), false)
		return
	_run_gear_total += 1
	_run_gear_counts[r_idx] = int(_run_gear_counts.get(r_idx, 0)) + 1
	AudioManager.play("loot", -7.0 if r_idx >= 4 else -10.0, 0.04 + float(r_idx) * 0.03, 0.06)
	if r_idx >= 4:
		vfx.spawn_ring(gd["pos"], 48.0 if r_idx >= 5 else 34.0, 0.55, col, "ring")
	vfx.spawn_text(gd["pos"] + Vector2(0, -34), "+1 %s GEAR" % str(item["rarity_label"]), col, r_idx >= 3)
	if r_idx >= 3:
		GameState.notification_pushed.emit("Looted [%s] %s (%s)" % [str(item["rarity_label"]), str(item["name"]), str(GameData.HEROES[str(item["hero"])]["name"])], col)

func _sync_units() -> void:
	var old_hero_state: Dictionary = {}
	for h in heroes:
		old_hero_state[str(h["uid"])] = {
			"timer": float(h["timer"]), "atk_anim": float(h["atk_anim"]),
			"atk_variant": int(h.get("atk_variant", 0)), "aim_angle": float(h["aim_angle"])
		}

	heroes.clear()
	for hid in GameData.HEROES.keys():
		if not bool(GameState.heroes_unlocked.get(hid, false)): continue
		var slot_i: int = GameState.get_hero_slot_idx(str(hid))
		if slot_i < 0 or slot_i >= GameData.HERO_DEPLOY_SLOTS.size(): continue
		var stats: Dictionary = GameState.get_hero_combat_stats(hid)
		var dmg_r: Vector2i = GameState.get_hero_damage_range(hid, false)
		var h_uid: String = "hero_" + str(hid)
		var prev: Dictionary = old_hero_state.get(h_uid, {})
		var h_info_d: Dictionary = GameData.HEROES[hid]
		var h_pos_w: Vector2 = _hero_pad_world_pos(slot_i)
		var br_lbl: String = str(stats["branch"]).capitalize() if str(stats["branch"]) != "" else "Base Class"
		var uq_list: PackedStringArray = PackedStringArray()
		for sl_k in GameData.GEAR_SLOTS:
			var eq_i: Dictionary = GameState.get_equipped_item(str(hid), sl_k)
			if not eq_i.is_empty() and str(eq_i.get("unique_name", "")) != "":
				uq_list.append(str(eq_i["unique_name"]))
		var h_extra: String = "%s | Asc Lv%d" % [br_lbl, GameState.get_hero_ascension_level()]
		if not uq_list.is_empty(): h_extra += "\nUnique: " + ", ".join(uq_list)
		_ensure_stat_entry(h_uid, str(h_info_d["name"]), "hero", float(stats["range"]), Color(str(h_info_d["trim_c"])), str(h_info_d["head_part"]), true, h_extra, h_pos_w, _build_hero_stat_line(str(hid)))
		heroes.append({
			"uid": h_uid, "hero_id": str(hid), "slot_idx": slot_i,
			"pos": h_pos_w,
			"range": float(stats["range"]), "min_dmg": dmg_r.x, "max_dmg": dmg_r.y,
			"cooldown": float(stats["cooldown"]), "crit": float(stats["crit"]),
			"crit_mult": float(stats["crit_mult"]), "armor_pen": float(stats["armor_pen"]),
			"aoe": float(stats["aoe"]), "branch": str(stats["branch"]),
			"weapon_tier": int(stats["weapon_tier"]), "armor_tier": int(stats["armor_tier"]),
			"helm_tier": int(stats["helm_tier"]), "gloves_tier": int(stats["gloves_tier"]),
			"relic_tier": int(stats["relic_tier"]),
			"timer": float(prev.get("timer", 0.0)), "atk_anim": float(prev.get("atk_anim", 0.0)),
			"atk_variant": int(prev.get("atk_variant", 0)), "aim_angle": float(prev.get("aim_angle", 0.0))
		})

	var oc_lvl: int = GameState.get_upgrade_level("n_overclock")
	var t_cd_mult: float = 1.0 / (1.0 + float(oc_lvl) * 0.18)
	if bool(GameState.buildings_built.get("turret_n", false)):
		var t_pos: Vector2i = GameData.BUILDINGS["turret_n"]["tile"]
		var prev_n: Dictionary = old_hero_state.get("turret_n", {})
		_ensure_stat_entry("turret_n", "Aluminum Repeater", "turret", 680.0, Color("#38bdf8"), "bld_turret", false, "Auto-Turret | Overclock Lv%d" % oc_lvl, Vector2(t_pos.x * TILE_SIZE + 36.0, t_pos.y * TILE_SIZE + 32.0), "Dmg %d-%d | CD %.2fs | Crit 15%% | Pen 20%%" % [25 + oc_lvl * 25, 50 + oc_lvl * 45, 0.45 * t_cd_mult])
		heroes.append({
			"uid": "turret_n", "hero_id": "turret_n",
			"pos": Vector2(t_pos.x * TILE_SIZE + 36.0, t_pos.y * TILE_SIZE + 32.0),
			"range": 680.0, "min_dmg": 25 + oc_lvl * 25, "max_dmg": 50 + oc_lvl * 45,
			"cooldown": 0.45 * t_cd_mult, "crit": 0.15, "crit_mult": 2.0, "armor_pen": 0.2,
			"aoe": 0.0, "branch": "", "weapon_tier": 3, "armor_tier": 3, "helm_tier": 3,
			"gloves_tier": 3, "relic_tier": 0,
			"timer": float(prev_n.get("timer", 0.0)), "atk_anim": 0.0, "atk_variant": 0, "aim_angle": 0.0
		})
	if bool(GameState.buildings_built.get("turret_s", false)):
		var t_pos2: Vector2i = GameData.BUILDINGS["turret_s"]["tile"]
		var prev_s: Dictionary = old_hero_state.get("turret_s", {})
		_ensure_stat_entry("turret_s", "Titanium Mortar", "turret", 760.0, Color("#f97316"), "bld_turret", false, "AoE 115px Siege | Overclock Lv%d" % oc_lvl, Vector2(t_pos2.x * TILE_SIZE + 36.0, t_pos2.y * TILE_SIZE + 32.0), "Dmg %d-%d | CD %.2fs | Crit 15%% | Pen 35%%" % [95 + oc_lvl * 30, 170 + oc_lvl * 50, 1.45 * t_cd_mult])
		heroes.append({
			"uid": "turret_s", "hero_id": "turret_s",
			"pos": Vector2(t_pos2.x * TILE_SIZE + 36.0, t_pos2.y * TILE_SIZE + 32.0),
			"range": 760.0, "min_dmg": 95 + oc_lvl * 30, "max_dmg": 170 + oc_lvl * 50,
			"cooldown": 1.45 * t_cd_mult, "crit": 0.15, "crit_mult": 2.2, "armor_pen": 0.35,
			"aoe": 115.0, "branch": "", "weapon_tier": 4, "armor_tier": 4, "helm_tier": 4,
			"gloves_tier": 4, "relic_tier": 0,
			"timer": float(prev_s.get("timer", 0.0)), "atk_anim": 0.0, "atk_variant": 0, "aim_angle": 0.0
		})

	var old_tesla: Dictionary = {}
	for tt in tesla_towers: old_tesla[int(tt["idx"])] = float(tt["timer"])
	tesla_towers.clear()
	for ti in range(GameData.TESLA_WALL_SLOTS.size()):
		var ttype: String = GameState.get_tower_at_socket(ti)
		if ttype == "" or not GameData.WALL_TOWER_TYPES.has(ttype): continue
		var tdef: Dictionary = GameData.WALL_TOWER_TYPES[ttype]
		var slot_t: Vector2i = GameData.TESLA_WALL_SLOTS[ti]
		var tw_pos: Vector2 = Vector2(slot_t.x * TILE_SIZE + 32.0, slot_t.y * TILE_SIZE + 18.0)
		var tw_extra: String = "Socket #%d | Overdrive Lv%d" % [ti + 1, GameState.get_tower_ascension_level()]
		if ttype == "tesla": tw_extra += " | Chains x%d" % GameState.get_tesla_chain_count()
		elif ttype == "ballista": tw_extra += " | 75% Pen, 2.2x Boss"
		elif ttype == "mortar": tw_extra += " | Acid Pools 4.5s"
		elif ttype == "frost": tw_extra += " | Chill Slow 45%"
		_ensure_stat_entry("tower_%d" % ti, str(tdef["name"]), "tower", float(tdef["range"]), Color(str(tdef["color"])), str(tdef["sprite"]), false, tw_extra, tw_pos)
		tesla_towers.append({
			"idx": ti, "ttype": ttype, "pos": tw_pos,
			"timer": float(old_tesla.get(ti, randf_range(0.0, 0.5))),
			"range": float(tdef["range"])
		})

	var existing_ret: Dictionary = {}
	for r in retinues: existing_ret[str(r["uid"])] = r
	var new_retinues: Array[Dictionary] = []
	for hid in GameData.HEROES.keys():
		if not bool(GameState.heroes_unlocked.get(hid, false)): continue
		var hdef: Dictionary = GameData.HEROES[hid]
		var rst: Dictionary = GameState.get_retinue_combat_stats(hid)
		var ret_cap: int = int(rst["count"])
		var rally_off: Vector2 = hdef["rally_offset"]
		var max_hp: float = float(rst["max_hp"])
		var r_speed: float = float(rst["speed"])
		var r_line: String = _build_retinue_stat_line(str(hid))
		var rg_key: String = "retgroup_" + str(hid)
		_ensure_stat_entry(rg_key, str(rst["name"]), "retgroup", float(rst["range"]), Color("#38bdf8"), str(hdef["retinue_head"]), true, "Retinue of %s" % str(hdef["name"]), GATE_WORLD_POS + rally_off, r_line, "hero_" + str(hid))

		for idx in range(ret_cap):
			var uid: String = "ret_%s_%d" % [str(hid), idx]
			var spread: Vector2 = Vector2((idx % 2) * 44.0, (idx - 1) * 44.0)
			var rally_p: Vector2 = GATE_WORLD_POS + rally_off + spread
			var r_entry: Dictionary
			if existing_ret.has(uid):
				r_entry = existing_ret[uid]
				r_entry["min_dmg"] = int(rst["min_dmg"]); r_entry["max_dmg"] = int(rst["max_dmg"])
				r_entry["cooldown"] = float(rst["cooldown"])
				r_entry["crit"] = float(rst["crit"]); r_entry["crit_mult"] = float(rst["crit_mult"])
				r_entry["armor_pen"] = float(rst["armor_pen"]); r_entry["aoe"] = float(rst["aoe"])
				r_entry["branch"] = str(rst["branch"]); r_entry["weapon_tier"] = int(rst["weapon_tier"])
				r_entry["max_hp"] = max_hp; r_entry["hp"] = minf(max_hp, float(r_entry["hp"]))
				r_entry["speed"] = r_speed; r_entry["rally_pos"] = rally_p
			else:
				r_entry = {
					"uid": uid, "hero_id": str(hid), "style": str(rst["style"]),
					"pos": GATE_WORLD_POS + Vector2(28.0, randf_range(-36.0, 36.0)), "rally_pos": rally_p,
					"hp": max_hp, "max_hp": max_hp, "speed": r_speed, "range": float(rst["range"]),
					"min_dmg": int(rst["min_dmg"]), "max_dmg": int(rst["max_dmg"]), "cooldown": float(rst["cooldown"]),
					"crit": float(rst["crit"]), "crit_mult": float(rst["crit_mult"]),
					"armor_pen": float(rst["armor_pen"]), "aoe": float(rst["aoe"]),
					"branch": str(rst["branch"]), "weapon_tier": int(rst["weapon_tier"]),
					"timer": 0.0, "respawn_timer": 0.0, "patrol_angle": randf() * TAU,
					"walk_phase": randf() * TAU, "move_amt": 0.0, "facing": 1.0,
					"atk_anim": 0.0, "atk_variant": 0, "aim_angle": 0.0, "hit_flash": 0.0, "step_cd": 0.0, "target": null
				}
			_ensure_stat_entry(uid, "%s #%d" % [str(rst["name"]), idx + 1], "retinue", float(rst["range"]), Color("#38bdf8"), str(hdef["retinue_head"]), true, "Retinue of %s" % str(hdef["name"]), r_entry["pos"], r_line, "hero_" + str(hid), rg_key)
			new_retinues.append(r_entry)
	retinues = new_retinues

	sim.sync(citadel_view)


func _shake(amount: float) -> void:
	if camera != null and camera.has_method("add_shake"):
		camera.call("add_shake", amount)

func get_skill_status() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i in range(4):
		var active_t: float = 0.0
		if i == 1: active_t = buff_tesla_overcharge
		elif i == 2: active_t = buff_bloodhorn
		elif i == 3: active_t = buff_net_barrage
		out.append({"name": SKILL_NAMES[i], "cd": skill_cds[i], "max_cd": SKILL_MAX_CDS[i], "active": active_t})
	return out

func trigger_skill(idx: int) -> bool:
	if GameState.run_phase != "RUN_ACTIVE" or GameState.is_paused: return false
	if idx < 0 or idx >= 4 or skill_cds[idx] > 0.0: return false
	skill_cds[idx] = SKILL_MAX_CDS[idx]
	var evo: int = GameState.get_skill_evo_level(idx)

	if idx == 0:
		# [1] VOLLEY SALVO -> SKY CATACLYSM (7 -> 15 -> 27 meteor-bolts!)
		var slot_m: int = GameState.get_hero_slot_idx("marksman")
		var origin: Vector2 = _hero_pad_world_pos(slot_m) + Vector2(0, -24) if slot_m >= 0 else Vector2(15.6 * TILE_SIZE + 32.0, 7.6 * TILE_SIZE + 18.0)
		var dmg_r: Vector2i = GameState.get_hero_damage_range("marksman", false)
		var st: Dictionary = GameState.get_hero_combat_stats("marksman")
		var count: int = 7 if evo == 0 else (15 if evo == 1 else 27)
		var aoe_v: float = 0.0 if evo == 0 else (48.0 if evo == 1 else 72.0)
		var tgts: Array = _find_nearest_enemies(origin, 1400.0, count)
		if not tgts.is_empty():
			for j in range(count):
				var t = tgts[j % tgts.size()]
				_spawn_proj(origin + Vector2(0.0, float(j % 9 - 4) * 9.0), t, "sniper_lance", 820.0, int(dmg_r.x * (1.35 + evo * 0.4)), int(dmg_r.y * (1.45 + evo * 0.5)), float(st["crit"]) + 0.25, float(st["crit_mult"]), float(st["armor_pen"]) + 0.30, aoe_v, 4, true, false, "hero_marksman")
		AudioManager.play("bolt", -6.0, 0.12, 0.01)
		_shake(0.28 + float(evo) * 0.15)
		GameState.notification_pushed.emit("SKY CATACLYSM (%d BOLTS)!" % count if evo > 0 else "VOLLEY SALVO UNLEASHED!", Color("#f0abfc"))

	elif idx == 1:
		# [2] TESLA OVERCHARGE -> ION STORM TEMPEST (Calls 12 / 24 Sky-Lightning Pillars!)
		buff_tesla_overcharge = 5.0 + float(evo) * 2.0
		for tt in tesla_towers:
			tt["timer"] = 0.0
			vfx.spawn_ring(tt["pos"], 54.0, 0.45, Color("#38bdf8"), "ring")
		if evo > 0 and not enemies.is_empty():
			var strikes: int = 12 * evo
			var t_dmg: Vector2i = GameState.get_tesla_damage_range()
			for _s in range(strikes):
				if enemies.is_empty(): break
				var e: Dictionary = enemies[randi() % enemies.size()]
				var ep: Vector2 = e["pos"]
				orbital_beams.append({"from": Vector2(ep.x + randf_range(-40, 40), 0.0), "to": ep, "life": 0.42, "max_life": 0.42, "color": Color("#38bdf8"), "width": 14.0})
				_apply_hit(e, t_dmg.x * 2, t_dmg.y * 2, 0.25, 2.2, 0.5, 58.0, "tesla_arc", Color("#38bdf8"), Vector2(0, 1), false, ("tower_%d" % int(tesla_towers[0]["idx"])) if not tesla_towers.is_empty() else "")
		AudioManager.play("tesla", -5.0, 0.08, 0.01)
		_shake(0.35 + float(evo) * 0.18)
		GameState.notification_pushed.emit("ION STORM TEMPEST UNLEASHED!" if evo > 0 else "TESLA COILS OVERCHARGED (5s)!", Color("#38bdf8"))

	elif idx == 2:
		# [3] BLOODHORN RALLY -> IMMORTAL FRENZY (Instant Revive + Crimson Shockwave Novas!)
		buff_bloodhorn = 6.0 + float(evo) * 2.5
		for r in retinues:
			if evo > 0 and float(r["respawn_timer"]) > 0.0:
				r["respawn_timer"] = 0.0
				r["hp"] = r["max_hp"]
				r["pos"] = GATE_WORLD_POS + Vector2(44.0, randf_range(-56.0, 56.0))
			if float(r["respawn_timer"]) <= 0.0:
				r["hp"] = minf(float(r["max_hp"]), float(r["hp"]) + float(r["max_hp"]) * (0.60 + float(evo) * 0.20))
				vfx.spawn_ring(r["pos"] + Vector2(0, -18), 42.0 + float(evo) * 40.0, 0.42, Color("#f43f5e"), "blast" if evo > 0 else "ring")
				vfx.spawn_text(r["pos"] + Vector2(0, -48), "IMMORTAL!" if evo > 0 else "RALLIED!", Color("#f43f5e"), evo > 0)
				if evo > 0:
					for e in enemies:
						if int(e["hp"]) > 0 and r["pos"].distance_to(e["pos"]) <= 115.0:
							_apply_hit(e, int(r["min_dmg"]) * 3, int(r["max_dmg"]) * 4, 0.30, 2.0, 0.4, 0.0, "melee", Color("#f43f5e"), (e["pos"] - r["pos"]).normalized(), false, str(r["uid"]))
		AudioManager.play("horn", -5.0, 0.04, 0.01)
		_shake(0.28 + float(evo) * 0.12)
		GameState.notification_pushed.emit("IMMORTAL BLOOD-FRENZY — ALL RETINUES REVIVED!" if evo > 0 else "BLOODHORN RALLY — RETINUES HEALED & FRENZIED!", Color("#f43f5e"))

	elif idx == 3:
		# [4] IRON NET BARRAGE -> SOUL-HARVESTER CHAINS (Executes <20% HP into Wounded Captives!)
		buff_net_barrage = 6.0 + float(evo) * 2.5
		var exec_thresh: float = 0.18 * float(evo)
		for i in range(enemies.size() - 1, -1, -1):
			if i >= enemies.size(): continue
			var e: Dictionary = enemies[i]
			e["slow_timer"] = maxf(float(e["slow_timer"]), 5.5 + float(evo) * 2.0)
			if evo > 0: e["frozen_timer"] = maxf(float(e.get("frozen_timer", 0.0)), 1.5 * float(evo))
			vfx.spawn_ring(e["pos"] + Vector2(0, -16), 30.0, 0.38, Color("#c084fc"), "ring")
			if evo > 0 and not bool(e["is_boss"]) and (float(e["hp"]) / maxf(1.0, float(e["max_hp"]))) <= exec_thresh:
				var fid_x: String = str(e["faction"])
				downed_captives.append({
					"pos": e["pos"], "faction": fid_x, "tier": int(e["tier"]), "claimed": false,
					"head_part": str(e["head_part"]), "torso_part": str(e["torso_part"]), "scale": float(e["scale"]), "body_profile": e.get("body_profile", {}),
					"facing": -1.0, "phase": randf() * TAU, "bleed_cd": 1.0
				})
				vfx.spawn_text(e["pos"] + Vector2(0, -60), "HARVESTED!", Color("#e879f9"), true)
				enemies.erase(e)
		AudioManager.play("slash", -6.0, 0.1, 0.01)
		GameState.notification_pushed.emit("SOUL-HARVESTER CHAINS — ENEMIES EXECUTED & 3x CAPTURE!" if evo > 0 else "IRON NET BARRAGE — ENEMIES ENSNARED & 2x CAPTURE!", Color("#c084fc"))
	return true

func _process(delta: float) -> void:
	if GameState.is_paused or GameState.in_title_screen:
		return
	if _hitstop_timer > 0.0:
		_hitstop_timer = maxf(0.0, _hitstop_timer - delta)
		queue_redraw()
		return
	var dt: float = delta * GameState.game_speed
	global_time += dt
	var obs: Array = _get_obstacles()

	for b in _get_buildings():
		if float(b.get("hit_flash", 0.0)) > 0.0:
			b["hit_flash"] = maxf(0.0, float(b["hit_flash"]) - dt * 7.0)

	sim.update_citadel_workers(dt, citadel_view, citadel_fx, vfx)
	sim.update_corpse_wagons(dt, vfx, func(cnt: int): _run_corpses_hauled += cnt, obs)
	wildlife.update(dt, enemies, vfx.corpses)

	if GameState.run_phase != "RUN_ACTIVE":
		_update_hunting_retinues(dt)
		sim.update_haulers(dt, gear_drops, downed_captives, loot_crates, vfx, Callable(self, "_collect_gear_drop"), Callable(self, "_on_captive_delivered"), func(c: int): _run_crates += c, obs)
		_update_wounded_bleed(dt)
		vfx.update(dt)
		queue_redraw()
		return

	if GameState.gate_hp <= 0.0:
		_finish_run(false)
		queue_redraw()
		return

	for si in range(4):
		if skill_cds[si] > 0.0: skill_cds[si] = maxf(0.0, skill_cds[si] - dt)
	if buff_tesla_overcharge > 0.0: buff_tesla_overcharge = maxf(0.0, buff_tesla_overcharge - dt)
	if buff_bloodhorn > 0.0: buff_bloodhorn = maxf(0.0, buff_bloodhorn - dt)
	if buff_net_barrage > 0.0: buff_net_barrage = maxf(0.0, buff_net_barrage - dt)
	_run_elapsed_time += dt
	_update_boss_telegraphs(dt)
	_update_spawner(dt)
	_update_heroes(dt)
	_update_tesla_towers(dt)
	_update_ascension_systems(dt)
	_update_hunting_retinues(dt)
	_update_projectiles(dt)
	_update_enemy_projectiles(dt)
	_update_enemies(dt)
	sim.update_haulers(dt, gear_drops, downed_captives, loot_crates, vfx, Callable(self, "_collect_gear_drop"), Callable(self, "_on_captive_delivered"), func(c: int): _run_crates += c, obs)
	_update_wounded_bleed(dt)
	vfx.update(dt)
	queue_redraw()

func get_current_gear_tier(w: int) -> int:
	return clampi(int(floor(float(w - 1) / 20.0)) + 1, 1, 4)


func _update_ascension_systems(dt: float) -> void:
	# 1. Decay active Orbital Disintegration Beams & Sky-Lightning Pillars
	for i in range(orbital_beams.size() - 1, -1, -1):
		orbital_beams[i]["life"] = float(orbital_beams[i]["life"]) - dt
		if float(orbital_beams[i]["life"]) <= 0.0:
			orbital_beams.remove_at(i)

	# 2. GOD-TIER: Citadel Heart Orbital Disintegration Beam (Sweeps battlefield every 6s!)
	if GameState.has_orbital_spire() and not enemies.is_empty():
		_orbital_cd -= dt
		if _orbital_cd <= 0.0:
			_orbital_cd = 6.0
			var heart_p: Vector2 = Vector2(7 * TILE_SIZE, 7 * TILE_SIZE)
			var tgt_e: Dictionary = enemies[randi() % enemies.size()]
			var beam_y: float = clampf(float(tgt_e["pos"].y), 140.0, 1140.0)
			var end_p: Vector2 = Vector2(42 * TILE_SIZE, beam_y)
			orbital_beams.append({"from": heart_p, "to": end_p, "life": 0.65, "max_life": 0.65, "color": Color("#f43f8e"), "width": 34.0})
			AudioManager.play("blast", -5.0, 0.06, 0.2)
			_shake(0.55)
			var beam_dmg: int = 850 + GameState.current_wave * 95
			for i in range(enemies.size() - 1, -1, -1):
				if i >= enemies.size(): continue
				var e: Dictionary = enemies[i]
				if absf(float(e["pos"].y) - beam_y) <= 78.0:
					_apply_hit(e, beam_dmg, int(beam_dmg * 1.4), 0.35, 2.2, 0.85, 0.0, "orbital_beam", Color("#f43f8e"), Vector2(1.0, 0.0), false)
			_hitstop_timer = maxf(_hitstop_timer, 0.035)
			wildlife.scatter_near(Vector2(2000.0, beam_y), 480.0)
			for b in _get_buildings():
				if not bool(b.get("destroyed", false)) and absf(float(b["pos"].y) - beam_y) <= 84.0:
					_damage_building(b, int(beam_dmg * 0.65), Vector2(1.0, 0.0))

	# 3. GOD-TIER: Abyssal Rift Vacuum (Teleports battlefield Crates & RNG Gear every 5s!)
	if GameState.has_rift_vacuum():
		_vacuum_cd -= dt
		if _vacuum_cd <= 0.0:
			_vacuum_cd = 5.0
			var pulled: int = 0
			for i in range(gear_drops.size() - 1, -1, -1):
				var gd: Dictionary = gear_drops[i]
				vfx.spawn_ring(gd["pos"], 32.0, 0.38, Color("#c084fc"), "ring")
				_collect_gear_drop(gd)
				gear_drops.remove_at(i)
				pulled += 1
				if pulled >= 6: break
			for i in range(loot_crates.size() - 1, -1, -1):
				var cr: Dictionary = loot_crates[i]
				var rk: String = str(cr["res"]); var amt: float = float(cr["amt"])
				GameState.resources[rk] = float(GameState.resources.get(rk, 0.0)) + amt
				if bool(cr.get("is_gilded", false)):
					var bm_v: Dictionary = cr.get("bonus_bundle", {})
					for bkv in bm_v.keys():
						GameState.resources[bkv] = float(GameState.resources.get(bkv, 0.0)) + float(bm_v[bkv])
				_run_crates += int(cr.get("stack", 1))
				vfx.spawn_ring(cr["pos"], 26.0, 0.32, Color("#a855f7"), "ring")
				loot_crates.remove_at(i)
				pulled += 1
				if pulled >= 12: break
			if pulled > 0:
				AudioManager.play("portal", -14.0, 0.12, 0.4)
				GameState.state_changed.emit()

	# 4. GOD-TIER: Dreadnought Soul-Furnace Wagons Trample Enemies in their path!
	if GameState.has_dreadnought_wagons():
		var crush_dmg: int = 120 + GameState.current_wave * 24
		for w in sim.corpse_wagons:
			if float(w["move_amt"]) < 0.25: continue
			var wp: Vector2 = w["pos"]
			for i in range(enemies.size() - 1, -1, -1):
				if i >= enemies.size(): continue
				var e: Dictionary = enemies[i]
				if wp.distance_to(e["pos"]) <= 38.0 and float(e.get("hit_flash", 0.0)) <= 0.05:
					_apply_hit(e, crush_dmg, int(crush_dmg * 1.4), 0.20, 2.0, 0.50, 0.0, "wagon_crush", Color("#f43f5e"), Vector2(float(w["facing"]), 0.0), false)


func _update_boss_telegraphs(dt: float) -> void:
	for i in range(boss_telegraphs.size() - 1, -1, -1):
		var tg: Dictionary = boss_telegraphs[i]
		tg["elapsed"] = float(tg["elapsed"]) + dt
		if float(tg["elapsed"]) >= float(tg["windup"]):
			_execute_boss_telegraph(tg)
			boss_telegraphs.remove_at(i)

	for e in enemies:
		if not bool(e["is_boss"]) or int(e["hp"]) <= 0: continue
		if float(e.get("frozen_timer", 0.0)) > 0.0: continue
		e["boss_skill_cd"] = float(e.get("boss_skill_cd", 4.5)) - dt
		if float(e["boss_skill_cd"]) <= 0.0:
			var fid_b: String = str(e["faction"])
			if not GameData.BOSS_TELEGRAPHS.has(fid_b): continue
			var bspec: Dictionary = GameData.BOSS_TELEGRAPHS[fid_b]
			e["boss_skill_cd"] = float(bspec["cd"])
			_spawn_boss_telegraph(e, bspec)

func _spawn_boss_telegraph(boss: Dictionary, bspec: Dictionary) -> void:
	var kind: String = str(bspec["kind"])
	var col: Color = Color(str(bspec["color"]))
	var rad: float = float(bspec["radius"])
	var windup: float = float(bspec["windup"])
	var cnt: int = int(bspec["count"])
	var b_dmg: float = float(boss["dmg"]) * float(bspec["dmg_mult"])

	var targets: Array[Vector2] = []
	if kind == "self_slam":
		targets.append(boss["pos"])
	elif kind == "gate_band":
		var ty: float = clampf(float(boss["pos"].y), 200.0, 1080.0)
		if not retinues.is_empty():
			for r in retinues:
				if float(r["respawn_timer"]) <= 0.0:
					ty = float(r["pos"].y); break
		targets.append(Vector2(GATE_WORLD_POS.x + 120.0, ty))
	else:
		var live_r: Array[Vector2] = []
		for r in retinues:
			if float(r["respawn_timer"]) <= 0.0 and float(r["hp"]) > 0.0:
				live_r.append(r["pos"])
		for j in range(cnt):
			if not live_r.is_empty():
				var base_p: Vector2 = live_r[j % live_r.size()]
				targets.append(base_p + Vector2(randf_range(-42.0, 42.0), randf_range(-38.0, 38.0)))
			else:
				targets.append(GATE_WORLD_POS + Vector2(randf_range(50.0, 220.0), randf_range(-160.0, 160.0)))

	for tp in targets:
		boss_telegraphs.append({
			"kind": kind, "pos": tp, "radius": rad, "color": col,
			"windup": windup, "elapsed": 0.0, "dmg": b_dmg,
			"faction": str(boss["faction"]), "label": str(bspec["name"])
		})
	AudioManager.play("horn", -8.0, 0.16, 0.25)
	vfx.spawn_text(boss["pos"] + Vector2(0, -82), "⚠ %s!" % str(bspec["name"]).to_upper(), col, true)

func _execute_boss_telegraph(tg: Dictionary) -> void:
	var kind: String = str(tg["kind"])
	var pos: Vector2 = tg["pos"]
	var rad: float = float(tg["radius"])
	var col: Color = tg["color"]
	var dmg: float = float(tg["dmg"])
	var fid_t: String = str(tg["faction"])

	AudioManager.play("blast", -7.0, 0.09, 0.08)
	_shake(0.38)
	wildlife.scatter_near(pos, rad + 220.0)

	if kind == "summon":
		vfx.spawn_ring(pos, rad, 0.45, col, "ring")
		for _s in range(2):
			_spawn_enemy(false)
			if not enemies.is_empty():
				enemies[enemies.size() - 1]["pos"] = pos + Vector2(randf_range(-28, 28), randf_range(-24, 24))
		return

	if kind == "gate_band":
		vfx.spawn_ring(pos, rad, 0.42, col, "blast")
		orbital_beams.append({"from": Vector2(GATE_WORLD_POS.x + 700.0, pos.y), "to": Vector2(GATE_WORLD_POS.x - 10.0, pos.y), "life": 0.36, "max_life": 0.36, "color": col, "width": 24.0})
		for r in retinues:
			if float(r["respawn_timer"]) <= 0.0 and absf(float(r["pos"].y) - pos.y) <= rad * 0.72:
				_hurt_retinue(r, dmg * 0.70, Vector2(-1, 0))
		GameState.gate_hp = maxf(0.0, GameState.gate_hp - dmg * 0.85)
		vfx.spawn_text(GATE_WORLD_POS + Vector2(0, -40), "-%d" % int(dmg * 0.85), col, true)
		GameState.state_changed.emit()
		return

	vfx.spawn_ring(pos, rad, 0.42, col, "blast")
	if fid_t == "lizards":
		acid_pools.append({"pos": pos, "r": rad * 0.75, "life": 3.5, "tick": 0.35, "dmg": 0, "src_key": ""})
	for r in retinues:
		if float(r["respawn_timer"]) <= 0.0 and r["pos"].distance_to(pos) <= rad:
			_hurt_retinue(r, dmg * 0.75, (r["pos"] - pos).normalized())
	if pos.distance_to(GATE_WORLD_POS) <= rad + 42.0:
		GameState.gate_hp = maxf(0.0, GameState.gate_hp - dmg * 0.65)
		vfx.spawn_text(GATE_WORLD_POS + Vector2(0, -40), "-%d" % int(dmg * 0.65), col, true)
		GameState.state_changed.emit()

func _hurt_retinue(r: Dictionary, dmg: float, dir: Vector2) -> void:
	r["hp"] = float(r["hp"]) - dmg
	r["hit_flash"] = 1.0
	vfx.spawn_blood_spray(r["pos"], dir, Color("#9f1239"), 5, 0.85)
	vfx.spawn_text(r["pos"] + Vector2(0, -48), "-%d" % int(dmg), Color("#f87171"), false)
	if float(r["hp"]) <= 0.0:
		r["hp"] = 0.0; r["respawn_timer"] = float(r.get("respawn_duration", 6.0)); r["target"] = null
		vfx.spawn_text(r["pos"] + Vector2(0, -58), "FALLING BACK", Color("#94a3b8"), false)


func _update_spawner(dt: float) -> void:
	if enemies_to_spawn > 0:
		spawn_timer -= dt
		if spawn_timer <= 0.0:
			_spawn_enemy(false)
			enemies_to_spawn -= 1
			spawn_timer = maxf(0.42, 1.45 - float(GameState.current_wave) * 0.022) * (1.0 + minf(0.36, float(_village_buildings_razed) * 0.04))
	elif boss_pending:
		boss_pending = false
		_spawn_enemy(true)
	elif enemies.is_empty():
		next_wave_delay += dt
		if next_wave_delay >= 2.2:
			var cleared_w: int = GameState.current_wave
			GameState.record_wave_cleared(cleared_w)
			GameState.save_to_slot("autosave", false)
			_setup_wave(cleared_w + 1)
			GameState.notification_pushed.emit("Wave %d Cleared — Wave %d Marching!" % [cleared_w, GameState.current_wave], Color("#c084fc"))

func _pick_faction_archetype(fid: String, w: int, is_boss: bool) -> Dictionary:
	var roster: Array = GameData.FACTION_UNITS.get(fid, [])
	if roster.is_empty(): return {}
	if is_boss: return roster[roster.size() - 1]
	var eligible: Array = []; var total_w: int = 0
	for u in roster:
		if w >= int(u["min_wave"]): eligible.append(u); total_w += int(u["weight"])
	if eligible.is_empty(): return roster[0]
	var roll: int = randi() % maxi(1, total_w); var acc: int = 0
	for u in eligible:
		acc += int(u["weight"])
		if roll < acc: return u
	return eligible[0]

func _spawn_enemy(is_boss: bool) -> void:
	var fid: String = GameState.active_faction; var fdef: Dictionary = GameData.FACTIONS[fid]
	var w: int = GameState.current_wave; var tier: int = get_current_gear_tier(w)
	var arch: Dictionary = _pick_faction_archetype(fid, w, is_boss)
	var is_elite: bool = (not is_boss) and (w >= 3) and (randf() < 0.12)

	var tier_mult: float = pow(2.35, float(tier - 1))
	var base_hp: float = float(fdef["base_hp"]) * float(arch.get("hp_mult", 1.0))
	var max_hp: int = int((base_hp + float(w - 1) * base_hp * 0.42) * tier_mult)
	var dmg: int = int((float(fdef["base_dmg"]) * float(arch.get("dmg_mult", 1.0)) + float(w) * 1.35) * (1.0 + float(tier - 1) * 0.80))
	var spd: float = (float(fdef["base_speed"]) * float(arch.get("spd_mult", 1.0))) + minf(float(w) * 0.70, 26.0)
	var armor_dr: float = float(tier - 1) * 0.08; var sc: float = 1.0
	var arch_id: String = str(arch.get("id", ""))
	var b_prof: Dictionary = GameData.get_body_profile(fid, arch_id)

	if is_elite: max_hp = int(float(max_hp) * 2.2); dmg = int(float(dmg) * 1.45); sc *= 1.15
	if is_boss: max_hp = int(float(max_hp) * 5.8); dmg = int(float(dmg) * 2.1); spd *= 0.75; armor_dr += 0.10; sc = 1.34

	var spawn_pos: Vector2 = Vector2(39.0 * TILE_SIZE, randf_range(3.5 * TILE_SIZE, 16.5 * TILE_SIZE))
	if citadel_view != null and citadel_view.has_method("get_enemy_spawn_points"):
		var sp_pts: Array = citadel_view.call("get_enemy_spawn_points")
		if not sp_pts.is_empty():
			spawn_pos = (sp_pts[0] if is_boss else sp_pts[randi() % sp_pts.size()]) + Vector2(randf_range(-14.0, 14.0), randf_range(-18.0, 18.0))

	var torso_ov: String = str(arch.get("torso", ""))
	if torso_ov == "": torso_ov = "torso_enemy_t%d" % clampi(tier, 1, 4)
	var head_ov: String = str(arch.get("head", ""))
	if head_ov == "": head_ov = "head_%s_t%d" % [fid, clampi(tier, 1, 4)]

	enemies.append({
		"faction": fid, "arch_name": str(arch.get("name", "Soldier")),
		"pos": spawn_pos, "hp": max_hp, "max_hp": max_hp, "speed": spd, "dmg": dmg,
		"armor_dr": clampf(armor_dr, 0.0, 0.45), "atk_range": float(arch.get("range", 50.0)),
		"proj_type": str(arch.get("proj", "")), "wtype": str(arch.get("wtype", "sword")),
		"wpn_part": str(arch.get("wpn", "wpn_sword")), "torso_part": torso_ov,
		"head_part": head_ov, "wings_part": str(arch.get("wings", "")),
		"body_style": str(arch.get("body", "humanoid")), "is_flier": bool(arch.get("flier", false)),
		"arch_id": arch_id, "body_profile": b_prof, "scale": sc, "tier": tier, "is_elite": is_elite, "is_boss": is_boss,
		"attack_timer": 0.0, "slow_timer": 0.0, "frozen_timer": 0.0, "boss_skill_cd": 4.5, "last_src_key": "",
		"bleed_timer": 0.0, "bleed_tick": 0.0, "bleed_dmg": 0,
		"poison_timer": 0.0, "poison_tick": 0.0, "poison_dmg": 0,
		"walk_phase": randf() * TAU, "move_amt": 1.0,
		"facing": -1.0, "atk_anim": 0.0, "atk_variant": 0, "aim_angle": PI, "hit_flash": 0.0, "step_cd": 0.0
	})
	if is_boss:
		AudioManager.play("horn", -6.0, 0.05, 0.5)
		_shake(0.55)
		GameState.notification_pushed.emit("BOSS EMERGING FROM SETTLEMENT: %s!" % str(fdef["boss_name"]), Color("#f43f5e"))

func _update_heroes(dt: float) -> void:
	for h in heroes:
		h["atk_anim"] = maxf(0.0, float(h["atk_anim"]) - dt * 2.5)
		h["timer"] = float(h["timer"]) - dt
		var target = _find_closest_enemy(h["pos"], float(h["range"]))
		if target != null:
			h["aim_angle"] = (target["pos"] - h["pos"]).angle()
			if float(h["timer"]) <= 0.0:
				h["timer"] = float(h["cooldown"]); h["atk_anim"] = 1.0
				h["atk_variant"] = (int(h.get("atk_variant", 0)) + 1) % 3
				_fire_class_attack(h, target, true)
				if GameState.get_hero_ascension_level() >= 3:
					var alt_t = _find_closest_enemy(h["pos"] + Vector2(0, 40), float(h["range"]))
					_fire_class_attack(h, alt_t if alt_t != null else target, true)

func _update_tesla_towers(dt: float) -> void:
	# 1. Tick lingering Plague Mortar Acid/Poison Ground Pools!
	for i in range(acid_pools.size() - 1, -1, -1):
		var ap: Dictionary = acid_pools[i]
		ap["life"] = float(ap["life"]) - dt
		ap["tick"] = float(ap["tick"]) - dt
		if float(ap["tick"]) <= 0.0:
			ap["tick"] = 0.45
			var ap_pos: Vector2 = ap["pos"]
			var ap_r: float = float(ap["r"])
			var ap_d: int = int(ap["dmg"])
			for e in enemies:
				if int(e["hp"]) > 0 and ap_pos.distance_to(e["pos"]) <= ap_r and ap_d > 0:
					e["poison_timer"] = maxf(float(e.get("poison_timer", 0.0)), 3.0)
					e["poison_dmg"] = maxi(int(e.get("poison_dmg", 0)), ap_d)
					var apk: String = str(ap.get("src_key", ""))
					if apk != "": e["last_src_key"] = apk; _record_stat_dmg(apk, ap_d)
					e["hp"] = int(e["hp"]) - ap_d
					vfx.spawn_text(e["pos"] + Vector2(0, -48), "-%d" % ap_d, Color("#4ade80"), false)
					if int(e["hp"]) <= 0:
						_on_enemy_defeated(e, Vector2(1.0, 0.0), false)
		if float(ap["life"]) <= 0.0:
			acid_pools.remove_at(i)

	if tesla_towers.is_empty(): return
	var base_cd: float = GameState.get_tesla_cooldown() * (0.35 if buff_tesla_overcharge > 0.0 else 1.0)
	var dmg_r: Vector2i = GameState.get_tesla_damage_range()
	var chain_max: int = GameState.get_tesla_chain_count() + (2 if buff_tesla_overcharge > 0.0 else 0)
	var frost_r_mult: float = 1.0 + float(GameState.get_upgrade_level("n_tesla_chains")) * 0.15

	for tt in tesla_towers:
		tt["timer"] = float(tt["timer"]) - dt
		if float(tt["timer"]) > 0.0: continue
		var ttype: String = str(tt.get("ttype", "tesla"))
		var origin: Vector2 = tt["pos"]
		var rng: float = float(tt["range"]) * (frost_r_mult if ttype == "frost" else 1.0)
		var first_target = _find_closest_enemy(origin, rng)
		if first_target == null: continue

		if ttype == "tesla":
			tt["timer"] = base_cd
			var chain_list: Array[Dictionary] = [first_target]
			var cur_pos: Vector2 = first_target["pos"]
			while chain_list.size() < chain_max:
				var next_e = null; var best_d: float = 240.0
				for e in enemies:
					if int(e["hp"]) <= 0 or chain_list.has(e): continue
					var d: float = cur_pos.distance_to(e["pos"])
					if d < best_d: best_d = d; next_e = e
				if next_e == null: break
				chain_list.append(next_e); cur_pos = next_e["pos"]
			AudioManager.play("tesla", -12.0, 0.14, 0.09)
			var prev_pt: Vector2 = origin
			for idx in range(chain_list.size()):
				var victim: Dictionary = chain_list[idx]
				if not enemies.has(victim): continue
				var v_pt: Vector2 = victim["pos"] + Vector2(0.0, -24.0)
				vfx.spawn_lightning(prev_pt, v_pt, 0.26, Color("#38bdf8") if idx == 0 else Color("#c084fc"))
				vfx.spawn_ring(v_pt, 24.0, 0.22, Color("#7dd3fc"), "ring")
				prev_pt = v_pt
				_apply_hit(victim, dmg_r.x, dmg_r.y, 0.12, 2.0, 0.25, 0.0, "tesla_arc", Color("#38bdf8"), (v_pt - origin).normalized(), false, "tower_%d" % int(tt["idx"]))
				if idx == chain_list.size() - 1 and GameState.get_tower_ascension_level() >= 1:
					# Ascended Tesla calls down a Sky-Lightning Pillar on the final chained enemy!
					orbital_beams.append({"from": Vector2(v_pt.x, 0.0), "to": v_pt, "life": 0.30, "max_life": 0.30, "color": Color("#fde047"), "width": 12.0})
					_apply_hit(victim, dmg_r.x, dmg_r.y, 0.25, 2.2, 0.45, 52.0, "tesla_arc", Color("#fde047"), Vector2(0, 1), false, "tower_%d" % int(tt["idx"]))

		elif ttype == "ballista":
			# Prefer highest-HP Boss/Elite/Tank target within range!
			tt["timer"] = base_cd * 1.45
			var best_b = first_target
			for e in enemies:
				if int(e["hp"]) > int(best_b["hp"]) and origin.distance_to(e["pos"]) <= rng:
					best_b = e
			AudioManager.play("bolt", -9.0, 0.08, 0.08)
			if GameState.get_tower_ascension_level() >= 1:
				# Ascended Void-Railgun pierces straight through every enemy in a laser line!
				var b_dir: Vector2 = (best_b["pos"] - origin).normalized()
				var beam_end: Vector2 = origin + b_dir * rng
				orbital_beams.append({"from": origin, "to": beam_end, "life": 0.28, "max_life": 0.28, "color": Color("#f43f5e"), "width": 11.0})
				for i_e in range(enemies.size() - 1, -1, -1):
					if i_e >= enemies.size(): continue
					var pe: Dictionary = enemies[i_e]
					var to_e: Vector2 = pe["pos"] - origin
					var proj_l: float = to_e.dot(b_dir)
					if proj_l > 0.0 and proj_l <= rng and (to_e - b_dir * proj_l).length() <= 38.0:
						_apply_hit(pe, int(dmg_r.x * 2.3), int(dmg_r.y * 2.8), 0.30, 2.4, 0.85, 0.0, "ballista_harpoon", Color("#f43f5e"), b_dir, false, "tower_%d" % int(tt["idx"]))
			else:
				_spawn_proj(origin, best_b, "ballista_harpoon", 860.0, int(dmg_r.x * 2.1), int(dmg_r.y * 2.4), 0.24, 2.3, 0.75, 0.0, 3, false, false, "tower_%d" % int(tt["idx"]))

		elif ttype == "mortar":
			tt["timer"] = base_cd * 1.85
			AudioManager.play("blast", -13.0, 0.12, 0.12)
			_spawn_proj(origin, first_target, "plague_shell", 370.0, int(dmg_r.x * 0.9), int(dmg_r.y * 1.15), 0.10, 2.0, 0.20, 88.0, 2, false, false, "tower_%d" % int(tt["idx"]))

		elif ttype == "frost":
			tt["timer"] = base_cd * 1.65
			AudioManager.play("portal", -14.0, 0.15, 0.18)
			vfx.spawn_ring(origin + Vector2(20.0, 12.0), rng, 0.45, Color("#7dd3fc"), "frost")
			var f_min: int = maxi(4, int(dmg_r.x * 0.65))
			var f_max: int = maxi(8, int(dmg_r.y * 0.75))
			for e in enemies:
				if int(e["hp"]) > 0 and origin.distance_to(e["pos"]) <= rng:
					e["slow_timer"] = maxf(float(e["slow_timer"]), 3.6)
					if GameState.get_tower_ascension_level() >= 1:
						e["frozen_timer"] = maxf(float(e.get("frozen_timer", 0.0)), 1.8 + float(GameState.get_tower_ascension_level()) * 0.45)
					_apply_hit(e, f_min, f_max, 0.08, 2.0, 0.15, 0.0, "frost_pulse", Color("#7dd3fc"), (e["pos"] - origin).normalized(), false, "tower_%d" % int(tt["idx"]))

# Soft Boids / Unit Separation Steering (Eliminates overlapping unit blobs!)
func _compute_separation(self_u: Dictionary, group: Array[Dictionary], min_sep: float) -> Vector2:
	var push: Vector2 = Vector2.ZERO
	var p: Vector2 = self_u["pos"]
	for other in group:
		if other == self_u: continue
		if other.has("respawn_timer") and float(other["respawn_timer"]) > 0.0: continue
		var diff: Vector2 = p - other["pos"]
		var dist_sq: float = diff.length_squared()
		if dist_sq < min_sep * min_sep:
			if dist_sq < 0.01:
				push += Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)).normalized()
			else:
				var dist: float = sqrt(dist_sq)
				push += (diff / dist) * ((min_sep - dist) / min_sep)
	return push

func _update_hunting_retinues(dt: float) -> void:
	var respawn_sec: float = maxf(2.5, 6.0 - float(GameState.get_upgrade_level("e_veterans")) * 1.5)
	for r in retinues:
		r["atk_anim"] = maxf(0.0, float(r["atk_anim"]) - dt * 2.7)
		r["hit_flash"] = maxf(0.0, float(r.get("hit_flash", 0.0)) - dt * 6.0)
		if float(r["respawn_timer"]) > 0.0:
			r["respawn_timer"] = float(r["respawn_timer"]) - dt
			if float(r["respawn_timer"]) <= 0.0:
				r["hp"] = r["max_hp"]; r["pos"] = GATE_WORLD_POS + Vector2(24.0, randf_range(-34.0, 34.0))
				vfx.spawn_text(r["pos"] + Vector2(0, -34), "DEPLOYED", Color("#c084fc"), false)
			continue

		r["timer"] = float(r["timer"]) - dt
		var rpos: Vector2 = r["pos"]; var prev_pos: Vector2 = rpos
		var sep: Vector2 = _compute_separation(r, retinues, 30.0) * 68.0
		var stance: String = GameState.retinue_stance
		var rally_spd: float = float(r["speed"]) * (1.45 if buff_bloodhorn > 0.0 else 1.0)
		var rally_cd: float = float(r["cooldown"]) * (0.65 if buff_bloodhorn > 0.0 else 1.0)
		var hp_pct: float = float(r["hp"]) / maxf(1.0, float(r["max_hp"]))

		var obs: Array = _get_obstacles()
		var tgt = r["target"]
		var siege_b = null
		if stance == "skirmish" and hp_pct < 0.35:
			tgt = null
			r["target"] = null
		else:
			var search_r: float = 1450.0 if stance == "hunt" else (280.0 if stance == "guard" else 760.0)
			var search_origin: Vector2 = GATE_WORLD_POS + Vector2(90.0, 0.0) if stance == "guard" else rpos
			if tgt == null or not enemies.has(tgt) or int(tgt["hp"]) <= 0 or search_origin.distance_to(tgt["pos"]) > search_r + 120.0:
				tgt = _find_closest_enemy(search_origin, search_r)
				r["target"] = tgt
			if GameState.run_phase == "RUN_ACTIVE" and stance != "guard":
				if _siege_target_uid != "" and (tgt == null or rpos.distance_to(tgt["pos"]) > 170.0):
					siege_b = _find_target_building(rpos, 1800.0)
				elif tgt == null and stance == "hunt":
					siege_b = _find_target_building(rpos, 1800.0)

		if tgt == null and siege_b != null:
			var bpos: Vector2 = siege_b["pos"]
			var bdist: float = rpos.distance_to(bpos)
			var stop_b: float = maxf(float(r["range"]), float(siege_b.get("obs_r", 28.0)) + 26.0)
			r["aim_angle"] = (bpos - rpos).angle(); r["facing"] = 1.0 if bpos.x >= rpos.x else -1.0
			if bdist > stop_b:
				var bdir: Vector2 = BattlefieldGen.steer_around_obstacles(rpos, (bpos - rpos).normalized(), 14.0, obs)
				rpos += (bdir * rally_spd + sep) * dt
			else:
				rpos += sep * 0.45 * dt
				if float(r["timer"]) <= 0.0:
					r["timer"] = rally_cd; r["atk_anim"] = 1.0
					r["atk_variant"] = (int(r.get("atk_variant", 0)) + 1) % 3
					var bdmg: int = maxi(1, randi_range(int(r["min_dmg"]), int(r["max_dmg"])))
					vfx.spawn_ring(bpos + Vector2(-20, -18), 24.0, 0.22, Color("#fb923c"), "slash", r["aim_angle"])
					_damage_building(siege_b, bdmg, (bpos - rpos).normalized())
		elif tgt == null:
			r["hp"] = minf(float(r["max_hp"]), float(r["hp"]) + float(r["max_hp"]) * 0.25 * dt)
			r["patrol_angle"] = float(r["patrol_angle"]) + dt * 0.9
			var anchor: Vector2 = Vector2(GATE_WORLD_POS.x + 88.0, clampf(r["rally_pos"].y, GATE_WORLD_POS.y - 160.0, GATE_WORLD_POS.y + 160.0)) if stance == "guard" else r["rally_pos"]
			var patrol_pt: Vector2 = anchor + Vector2(cos(float(r["patrol_angle"])) * 28.0, sin(float(r["patrol_angle"])) * 22.0)
			if rpos.distance_to(patrol_pt) > 6.0:
				var pdir: Vector2 = BattlefieldGen.steer_around_obstacles(rpos, (patrol_pt - rpos).normalized(), 14.0, obs)
				rpos += (pdir * rally_spd * 0.72 + sep * 0.5) * dt
				r["facing"] = 1.0 if pdir.x >= -0.05 else -1.0
				r["aim_angle"] = 0.0 if float(r["facing"]) >= 0.0 else PI
			else:
				rpos += sep * 0.4 * dt
		else:
			var tpos: Vector2 = tgt["pos"]; var dist: float = rpos.distance_to(tpos)
			var atk_range: float = float(r["range"])
			r["aim_angle"] = (tpos - rpos).angle(); r["facing"] = 1.0 if tpos.x >= rpos.x else -1.0
			if str(r["style"]) == "melee_hunter":
				if dist > atk_range:
					var mdir: Vector2 = BattlefieldGen.steer_around_obstacles(rpos, (tpos - rpos).normalized(), 14.0, obs)
					rpos += (mdir * rally_spd + sep) * dt
				else:
					rpos += sep * 0.45 * dt
					if float(r["timer"]) <= 0.0:
						r["timer"] = rally_cd; r["atk_anim"] = 1.0
						r["atk_variant"] = (int(r.get("atk_variant", 0)) + 1) % 3
						_fire_class_attack(r, tgt, false)
						if GameState.get_retinue_ascension_level() > 0:
							r["hp"] = minf(float(r["max_hp"]), float(r["hp"]) + float(r["max_hp"]) * 0.08)
			else:
				if dist > atk_range * 0.90:
					var sdir: Vector2 = BattlefieldGen.steer_around_obstacles(rpos, (tpos - rpos).normalized(), 14.0, obs)
					rpos += (sdir * rally_spd + sep) * dt
				elif dist < atk_range * 0.48 and rpos.x > GATE_WORLD_POS.x + 32.0:
					var kdir: Vector2 = BattlefieldGen.steer_around_obstacles(rpos, (rpos - tpos).normalized(), 14.0, obs)
					rpos += (kdir * rally_spd * 0.85 + sep) * dt
				else:
					rpos += sep * 0.45 * dt
				if dist <= atk_range and float(r["timer"]) <= 0.0:
					r["timer"] = rally_cd; r["atk_anim"] = 1.0
					r["atk_variant"] = (int(r.get("atk_variant", 0)) + 1) % 3
					_fire_class_attack(r, tgt, false)
					if GameState.get_retinue_ascension_level() > 0:
						r["hp"] = minf(float(r["max_hp"]), float(r["hp"]) + float(r["max_hp"]) * 0.08)

		rpos = BattlefieldGen.resolve_obstacle_overlap(rpos, 13.0, obs)
		rpos.x = clampf(rpos.x, GATE_WORLD_POS.x + 14.0, 42.6 * TILE_SIZE)
		rpos.y = clampf(rpos.y, 1.4 * TILE_SIZE, 18.6 * TILE_SIZE)
		r["pos"] = rpos
		if unit_stats.has(str(r["uid"])): unit_stats[str(r["uid"])]["pos"] = rpos

		var moved: float = prev_pos.distance_to(rpos)
		var spd_ratio: float = clampf(moved / maxf(0.01, float(r["speed"]) * dt), 0.0, 1.0)
		r["move_amt"] = lerpf(float(r["move_amt"]), spd_ratio, minf(1.0, dt * 12.0))
		if moved > 0.15:
			r["walk_phase"] = float(r["walk_phase"]) + moved * 0.17
			r["step_cd"] = float(r["step_cd"]) - dt
			if float(r["step_cd"]) <= 0.0: r["step_cd"] = 0.28; vfx.spawn_dust(rpos)
		r["respawn_duration"] = respawn_sec

func _fire_class_attack(unit: Dictionary, target: Dictionary, is_hero: bool) -> void:
	var hid: String = str(unit["hero_id"]); var branch: String = str(unit["branch"]); var wtier: int = int(unit["weapon_tier"])
	var sk: String = str(unit["uid"])
	var origin: Vector2 = unit["pos"] + Vector2(0.0, -26.0)
	var min_d: int = int(unit["min_dmg"]); var max_d: int = int(unit["max_dmg"])
	var crit: float = float(unit["crit"]); var cmult: float = float(unit.get("crit_mult", 2.0))
	var apen: float = float(unit.get("armor_pen", 0.0)); var aoe: float = float(unit["aoe"])

	if hid == "marksman":
		AudioManager.play("bolt", -14.0, 0.12, 0.06)
		var ptype: String = "bolt_steel"; var spd: float = 580.0
		if branch == "sniper": ptype = "sniper_lance"; spd = 800.0
		elif branch == "venom": ptype = "venom_bolt"; spd = 540.0
		elif wtier >= 2: ptype = "rail_needle"; spd = 700.0
		if is_hero and branch == "volley":
			var targets: Array = _find_nearest_enemies(origin, float(unit["range"]), 3)
			for i in range(3):
				_spawn_proj(origin + Vector2(0, (i - 1) * 8.0), targets[i] if i < targets.size() else target, ptype, spd, min_d, max_d, crit, cmult, apen, aoe, wtier, is_hero, false, sk)
		else:
			_spawn_proj(origin, target, ptype, spd, min_d, max_d, crit, cmult, apen, aoe, wtier, is_hero, false, sk)
	elif hid == "vanguard":
		AudioManager.play("slash", -13.0, 0.12, 0.08)
		if not is_hero:
			var dir: Vector2 = (target["pos"] - origin).normalized()
			vfx.spawn_ring(origin + dir * 24.0, 28.0, 0.22, Color("#f87171"), "slash", dir.angle())
			_apply_hit(target, min_d, max_d, crit, cmult, apen, 0.0, "melee", Color("#f87171"), dir, false, sk)
			return
		var ptype_v: String = "blade_wave"
		if branch == "exec": ptype_v = "guillotine_wave"
		elif branch == "bulwark": ptype_v = "bulwark_shock"
		elif branch == "reaver": ptype_v = "twin_x_slash"
		_spawn_proj(origin, target, ptype_v, 440.0, min_d, max_d, crit, cmult, apen, aoe, wtier, true, false, sk)
	elif hid == "weaver":
		var ptype_w: String = "arcane_orb"; var spd_w: float = 430.0
		if branch == "harvester": ptype_w = "soul_scythe"; spd_w = 445.0
		elif branch == "frost": ptype_w = "frost_meteor"; spd_w = 455.0
		elif branch == "chaos": ptype_w = "chaos_lightning"; spd_w = 530.0
		elif wtier >= 2: ptype_w = "eldritch_comet"; spd_w = 465.0
		_spawn_proj(origin, target, ptype_w, spd_w, min_d, max_d, crit, cmult, apen, aoe, wtier, is_hero, false, sk)
	elif hid == "corsair":
		if not is_hero:
			var dir_c: Vector2 = (target["pos"] - origin).normalized()
			vfx.spawn_ring(origin + dir_c * 22.0, 26.0, 0.20, Color("#2dd4bf"), "slash", dir_c.angle())
			_apply_hit(target, min_d, max_d, crit, cmult, apen, 0.0, "melee", Color("#2dd4bf"), dir_c, false, sk)
			return
		var ptype_c: String = "chakram"; var spd_c: float = 525.0
		if branch == "slavemaster": ptype_c = "capture_bolo"; spd_c = 475.0
		elif branch == "plunder": ptype_c = "grapeshot"; spd_c = 555.0
		elif wtier >= 2: ptype_c = "alloy_chakram"; spd_c = 575.0
		if branch == "bladedancer":
			var targets_c: Array = _find_nearest_enemies(origin, float(unit["range"]), 3)
			for i in range(3):
				_spawn_proj(origin + Vector2(0, (i - 1) * 10.0), targets_c[i] if i < targets_c.size() else target, "alloy_chakram", 590.0, min_d, max_d, crit, cmult, apen, aoe, wtier, true, false, sk)
		else:
			_spawn_proj(origin, target, ptype_c, spd_c, min_d, max_d, crit, cmult, apen, aoe, wtier, true, false, sk)
	elif hid == "turret_n":
		_spawn_proj(unit["pos"], target, "twin_plasma", 700.0, min_d, max_d, crit, cmult, apen, 0.0, 3, false, false, "turret_n")
	elif hid == "turret_s":
		AudioManager.play("blast", -11.0, 0.10, 0.15)
		_spawn_proj(unit["pos"], target, "siege_mortar", 400.0, min_d, max_d, crit, cmult, apen, aoe, 4, false, false, "turret_s")

func _spawn_proj(origin: Vector2, target: Dictionary, ptype: String, spd: float, min_d: int, max_d: int, crit: float, cmult: float, apen: float, aoe: float, gtier: int, from_hero: bool, is_split: bool, src_key: String = "") -> void:
	var t_center: Vector2 = target["pos"] + Vector2(0.0, -24.0)
	projectiles.append({
		"pos": origin, "target": target, "ptype": ptype, "speed": spd,
		"min_dmg": min_d, "max_dmg": max_d, "crit": crit, "crit_mult": cmult, "armor_pen": apen,
		"aoe": aoe, "tier": gtier, "from_hero": from_hero, "is_split": is_split, "src_key": src_key,
		"angle": (t_center - origin).angle(), "spin": 0.0
	})

func _spawn_enemy_proj(origin: Vector2, target_pos: Vector2, target_ret: Variant, ptype: String, dmg: float) -> void:
	var spd: float = 360.0
	if ptype == "enemy_musket": spd = 560.0
	elif ptype == "enemy_eyebeam": spd = 620.0
	elif ptype == "enemy_bomb": spd = 270.0
	elif ptype == "enemy_dragonfire": spd = 340.0
	enemy_projectiles.append({
		"pos": origin, "target_pos": target_pos, "target_ret": target_ret,
		"ptype": ptype, "speed": spd, "dmg": dmg, "angle": (target_pos - origin).angle(), "spin": 0.0
	})

func _update_enemy_projectiles(dt: float) -> void:
	for i in range(enemy_projectiles.size() - 1, -1, -1):
		var ep: Dictionary = enemy_projectiles[i]
		var tret = ep["target_ret"]; var tpos: Vector2 = ep["target_pos"]
		if tret != null and retinues.has(tret) and float(tret["hp"]) > 0.0 and float(tret["respawn_timer"]) <= 0.0:
			tpos = tret["pos"] + Vector2(0.0, -20.0); ep["target_pos"] = tpos
		var ppos: Vector2 = ep["pos"]; var dir: Vector2 = (tpos - ppos).normalized()
		ppos += dir * float(ep["speed"]) * dt
		ep["pos"] = ppos; ep["angle"] = dir.angle(); ep["spin"] = float(ep["spin"]) + dt * 12.0
		if ppos.distance_to(tpos) < 18.0:
			var ptype: String = str(ep["ptype"])
			if ptype == "enemy_fireball" or ptype == "enemy_bomb" or ptype == "enemy_dragonfire":
				vfx.spawn_ring(tpos, 42.0, 0.28, Color("#f97316"), "blast")
			elif ptype == "enemy_eyebeam" or ptype == "enemy_starfire":
				vfx.spawn_ring(tpos, 30.0, 0.25, Color("#e879f9"), "ring")
			if tret != null and retinues.has(tret) and float(tret["hp"]) > 0.0 and float(tret["respawn_timer"]) <= 0.0:
				var dmg: float = float(ep["dmg"]) * 0.65
				tret["hp"] = float(tret["hp"]) - dmg; tret["hit_flash"] = 1.0
				vfx.spawn_blood_spray(tret["pos"], dir, Color("#9f1239"), 4, 0.75)
				vfx.spawn_text(tret["pos"] + Vector2(0, -48), "-%d" % int(dmg), Color("#f87171"), false)
				if float(tret["hp"]) <= 0.0:
					tret["hp"] = 0.0; tret["respawn_timer"] = float(tret.get("respawn_duration", 6.0)); tret["target"] = null
					vfx.spawn_text(tret["pos"] + Vector2(0, -58), "FALLING BACK", Color("#94a3b8"), false)
			else:
				var gdmg: float = float(ep["dmg"])
				GameState.gate_hp = maxf(0.0, GameState.gate_hp - gdmg)
				vfx.spawn_text(tpos + Vector2(0, -18), "-%d" % int(gdmg), Color("#ef4444"), false)
				GameState.state_changed.emit()
			enemy_projectiles.remove_at(i)

func _find_closest_enemy(origin: Vector2, max_range: float) -> Variant:
	var best = null; var best_dist: float = max_range
	for e in enemies:
		if int(e["hp"]) <= 0: continue
		var dist: float = origin.distance_to(e["pos"])
		if dist < best_dist: best_dist = dist; best = e
	return best

func _find_nearest_enemies(origin: Vector2, max_range: float, max_count: int) -> Array:
	var pool: Array = []
	for e in enemies:
		if int(e["hp"]) <= 0: continue
		var dist: float = origin.distance_to(e["pos"])
		if dist <= max_range: pool.append({"e": e, "d": dist})
	pool.sort_custom(func(a, b): return float(a["d"]) < float(b["d"]))
	var out: Array = []
	for i in range(mini(max_count, pool.size())): out.append(pool[i]["e"])
	return out

func _update_projectiles(dt: float) -> void:
	for i in range(projectiles.size() - 1, -1, -1):
		var p: Dictionary = projectiles[i]
		var target = p["target"]
		if not enemies.has(target) or int(target["hp"]) <= 0:
			projectiles.remove_at(i); continue
		var tpos: Vector2 = target["pos"] + Vector2(0.0, -24.0)
		var ppos: Vector2 = p["pos"]; var dir: Vector2 = (tpos - ppos).normalized()
		ppos += dir * float(p["speed"]) * dt
		p["pos"] = ppos; p["angle"] = dir.angle(); p["spin"] = float(p["spin"]) + dt * 16.0
		if ppos.distance_to(tpos) < 20.0:
			var from_h: bool = bool(p.get("from_hero", false))
			var is_sp: bool = bool(p.get("is_split", false))
			var ptype: String = str(p["ptype"])
			if from_h and (not is_sp) and ptype in ["bolt_steel", "rail_needle", "sniper_lance", "venom_bolt", "chakram", "alloy_chakram"]:
				var splits: int = GameState.get_hero_arrow_splits() + (2 if GameState.has_legendary_unique("widowmaker") else 0)
				if splits > 0:
					var nearby: Array = _find_nearest_enemies(tpos, 260.0, splits + 1)
					var spawned: int = 0
					for nb in nearby:
						if nb == target: continue
						if spawned >= splits: break
						var s_min: int = maxi(1, int(round(float(p["min_dmg"]) * 0.65)))
						var s_max: int = maxi(2, int(round(float(p["max_dmg"]) * 0.65)))
						_spawn_proj(tpos, nb, "split_shard", 640.0, s_min, s_max, float(p["crit"]) * 0.6, float(p["crit_mult"]), float(p["armor_pen"]), 0.0, int(p["tier"]), true, true, str(p.get("src_key", "")))
						spawned += 1
			_apply_hit(target, int(p["min_dmg"]), int(p["max_dmg"]), float(p["crit"]), float(p["crit_mult"]), float(p["armor_pen"]), float(p["aoe"]), ptype, _proj_fx_color(ptype), dir, from_h, str(p.get("src_key", "")))
			projectiles.remove_at(i)

func _proj_fx_color(ptype: String) -> Color:
	if ptype == "venom_bolt": return Color("#4ade80")
	if ptype == "sniper_lance": return Color("#fbbf24")
	if ptype == "rail_needle" or ptype == "twin_plasma" or ptype == "split_shard": return Color("#38bdf8")
	if ptype == "frost_meteor": return Color("#7dd3fc")
	if ptype == "chaos_lightning": return Color("#e879f9")
	if ptype == "soul_scythe": return Color("#c084fc")
	if ptype == "grapeshot" or ptype == "siege_mortar": return Color("#f97316")
	if ptype == "blade_wave" or ptype == "guillotine_wave" or ptype == "twin_x_slash": return Color("#ef4444")
	if ptype == "bulwark_shock": return Color("#94a3b8")
	if ptype == "capture_bolo": return Color("#a855f7")
	return Color("#f0abfc")

func _apply_hit(primary: Dictionary, min_d: int, max_d: int, crit_ch: float, cmult: float, apen: float, aoe_r: float, ptype: String, fx_col: Color, hit_dir: Vector2, from_hero: bool, src_key: String = "") -> void:
	var is_crit: bool = randf() < crit_ch
	var raw_dmg: float = float(randi_range(min_d, max_d))
	if ptype == "ballista_harpoon" and (bool(primary["is_boss"]) or bool(primary.get("is_elite", false))):
		raw_dmg *= 2.2
	if bool(primary["is_boss"]) and GameState.get_upgrade_level("w_conqueror_key") > 0:
		raw_dmg += float(randi_range(150, 300))
	if is_crit: raw_dmg *= cmult

	var center: Vector2 = primary["pos"]
	var hit_list: Array[Dictionary] = [primary]
	if aoe_r > 0.0:
		var kind: String = "ring"
		if ptype == "frost_meteor": kind = "frost"
		elif ptype == "venom_bolt" or ptype == "plague_shell":
			kind = "poison"
			if ptype == "plague_shell":
				if acid_pools.size() > 16: acid_pools.remove_at(0)
				acid_pools.append({"pos": center, "r": 80.0, "life": 4.5, "tick": 0.25, "dmg": maxi(4, int(round(raw_dmg * 0.35))), "src_key": src_key})
				if GameState.get_tower_ascension_level() >= 1:
					for off_p in [Vector2(48, -32), Vector2(-46, 34)]:
						acid_pools.append({"pos": center + off_p, "r": 58.0, "life": 4.0, "tick": 0.30, "dmg": maxi(4, int(round(raw_dmg * 0.28))), "src_key": src_key})
		elif ptype == "siege_mortar" or ptype == "grapeshot":
			kind = "blast"
			AudioManager.play("blast", -11.0, 0.10, 0.12)
			_shake(0.28)
		vfx.spawn_ring(center + Vector2(0, -18), aoe_r, 0.36, fx_col, kind)
		for e in enemies:
			if e != primary and int(e["hp"]) > 0 and center.distance_to(e["pos"]) <= aoe_r: hit_list.append(e)
		for b in _get_buildings():
			if not bool(b.get("destroyed", false)) and center.distance_to(b["pos"]) <= aoe_r + float(b.get("obs_r", 28.0)):
				_damage_building(b, maxi(1, int(round(raw_dmg * 0.6))), (b["pos"] - center).normalized())
	if ptype == "chaos_lightning":
		var jumps: Array = _find_nearest_enemies(center, 195.0, 4)
		var prev_p: Vector2 = center + Vector2(0, -22)
		for je in jumps:
			if je != primary and not hit_list.has(je):
				hit_list.append(je)
				vfx.spawn_lightning(prev_p, je["pos"] + Vector2(0, -22), 0.24, Color("#e879f9"))
				prev_p = je["pos"] + Vector2(0, -22)

	var bleed_lvl: int = GameState.get_hero_bleed_level() if from_hero else 0
	var poison_lvl: int = GameState.get_hero_poison_level() if from_hero else 0
	if ptype == "venom_bolt" or ptype == "plague_shell": poison_lvl = maxi(poison_lvl, 1)

	for victim in hit_list:
		if not enemies.has(victim): continue
		var fid: String = str(victim["faction"])
		var bcol: Color = Color(str(GameData.FACTIONS[fid].get("blood_c", "#991b1b")))
		var eff_dr: float = maxf(0.0, float(victim.get("armor_dr", 0.0)) * (1.0 - apen))
		var dmg: int = maxi(1, int(round(raw_dmg * (1.0 - eff_dr))))
		if ptype == "frost_meteor" or ptype == "capture_bolo": victim["slow_timer"] = 2.6
		if ptype == "bulwark_shock": victim["pos"] = victim["pos"] + Vector2(24.0, 0.0)
		if bleed_lvl > 0:
			victim["bleed_timer"] = 3.5; victim["bleed_dmg"] = maxi(int(victim.get("bleed_dmg", 0)), 4 + bleed_lvl * 6)
		if poison_lvl > 0:
			victim["poison_timer"] = 4.0; victim["poison_dmg"] = maxi(int(victim.get("poison_dmg", 0)), 3 + poison_lvl * 5)

		if src_key != "": victim["last_src_key"] = src_key
		_record_stat_dmg(src_key, dmg)
		victim["hp"] = int(victim["hp"]) - dmg; victim["hit_flash"] = 1.0
		victim["pos"] = victim["pos"] + hit_dir * (5.5 if is_crit else 2.5)
		vfx.spawn_blood_spray(victim["pos"], hit_dir, bcol, 8 if is_crit else 4, 1.15 if is_crit else 0.85)
		if int(victim.get("tier", 1)) >= 2 or float(victim.get("armor_dr", 0.0)) >= 0.14:
			vfx.spawn_armor_sparks(victim["pos"], hit_dir, 6 if is_crit else 3)
		if is_crit:
			vfx.spawn_blood_pool(victim["pos"], bcol, randf_range(8.0, 14.0))
			AudioManager.play("crit", -12.0, 0.10, 0.08)
			_shake(0.14)
			if from_hero and ptype != "storm_proc" and GameState.has_legendary_unique("stormcaller"):
				var st_tgts: Array = _find_nearest_enemies(victim["pos"], 220.0, 3)
				var sp_prev: Vector2 = victim["pos"] + Vector2(0, -24)
				for st_e in st_tgts:
					if st_e != victim and int(st_e["hp"]) > 0:
						vfx.spawn_lightning(sp_prev, st_e["pos"] + Vector2(0, -24), 0.22, Color("#f97316"))
						sp_prev = st_e["pos"] + Vector2(0, -24)
						st_e["hp"] = int(st_e["hp"]) - maxi(8, int(dmg * 0.45))
						vfx.spawn_text(st_e["pos"] + Vector2(0, -58), "STORM!", Color("#f97316"), false)
		else:
			AudioManager.play("hit", -16.0, 0.14, 0.07)
		var d_col: Color = Color("#7dd3fc") if ptype == "tesla_arc" else (Color("#fb923c") if is_crit else Color("#fde047"))
		vfx.spawn_text(victim["pos"] + Vector2(randf_range(-10.0, 10.0), -54.0), "%d!" % dmg if is_crit else str(dmg), d_col, is_crit)
		if int(victim["hp"]) <= 0:
			_on_enemy_defeated(victim, hit_dir, is_crit)


func _on_captive_delivered() -> void:
	_run_captives += 1
	if GameState.has_legendary_unique("slaver_signet"):
		GameState.resources["gold"] = float(GameState.resources["gold"]) + 15.0
		for r in retinues:
			if float(r["respawn_timer"]) <= 0.0:
				r["hp"] = minf(float(r["max_hp"]), float(r["hp"]) + float(r["max_hp"]) * 0.20)
				vfx.spawn_ring(r["pos"] + Vector2(0, -18), 26.0, 0.3, Color("#4ade80"), "ring")

func _on_enemy_defeated(e: Dictionary, hit_dir: Vector2, is_crit: bool) -> void:
	var pos: Vector2 = e["pos"]; var fid: String = str(e["faction"]); var tier: int = int(e["tier"])
	var is_boss: bool = bool(e["is_boss"]); var is_elite: bool = bool(e.get("is_elite", false))
	var was_bleeding: bool = float(e.get("bleed_timer", 0.0)) > 0.0
	_record_stat_kill(str(e.get("last_src_key", "")))
	enemies.erase(e); _run_kills += 1
	if was_bleeding and GameState.has_legendary_unique("bloodletter"):
		var nova_dmg: int = mini(650, maxi(18, int(float(e["max_hp"]) * 0.35)))
		vfx.spawn_ring(pos + Vector2(0, -18), 105.0, 0.35, Color("#dc2626"), "blast")
		vfx.spawn_blood_spray(pos, Vector2(1.0, 0.0), Color("#dc2626"), 14, 1.4)
		_shake(0.22)
		for ne in enemies:
			if int(ne["hp"]) > 0 and pos.distance_to(ne["pos"]) <= 105.0:
				ne["hp"] = int(ne["hp"]) - nova_dmg
				vfx.spawn_text(ne["pos"] + Vector2(0, -56), "NOVA -%d" % nova_dmg, Color("#f43f5e"), true)

	var loot_m: float = GameState.get_loot_mult()
	var plunder_m: float = 1.0 + float(GameState.get_upgrade_level("w_plunder")) * 0.15
	var gold_gain: float = (3.5 + float(GameState.current_wave) * 1.15) * float(tier) * loot_m * plunder_m
	if is_elite: gold_gain *= 2.4
	if is_boss: gold_gain *= (8.0 + float(GameState.get_upgrade_level("w_bounties")) * 2.5)
	GameState.resources["gold"] = float(GameState.resources["gold"]) + gold_gain
	_run_gold += gold_gain

	var crate_ch: float = minf(0.25, 0.08 + float(GameState.get_upgrade_level("w_salvage")) * 0.04)
	if is_boss or (is_elite and randf() < 0.35) or randf() < crate_ch:
		var bonus_res: String = str(GameData.FACTIONS[fid]["specialty"])
		var salvage_m: float = 1.0 + float(GameState.get_upgrade_level("w_salvage")) * 0.15
		var amt: float = (5.0 + float(GameState.current_wave) * 0.85) * float(tier) * loot_m * salvage_m
		if is_elite: amt *= 2.2
		if is_boss: amt *= (5.5 + float(GameState.get_upgrade_level("w_bounties")) * 1.5)
		_add_stacking_crate(pos + Vector2(randf_range(-12.0, 12.0), randf_range(-8.0, 8.0)), bonus_res, amt)

	var unlocked_h: Array[String] = GameState.get_unlocked_hero_ids()
	var luck: float = GameState.get_gear_rarity_luck()
	if is_boss:
		var b_min_r: int = 3 if GameState.current_wave >= 15 else 2
		var bonus_drops: int = 1 + (1 if randf() < float(GameState.get_upgrade_level("w_trophies")) * 0.25 else 0)
		for _d in range(bonus_drops):
			_spawn_gear_drop(pos + Vector2(randf_range(-24.0, 24.0), randf_range(-16.0, 16.0)), GameData.roll_rng_gear(GameState.current_wave, unlocked_h, b_min_r, luck + 0.20))
	elif is_elite and randf() < 0.10:
		_spawn_gear_drop(pos + Vector2(randf_range(-14.0, 14.0), randf_range(-10.0, 10.0)), GameData.roll_rng_gear(GameState.current_wave, unlocked_h, 1, luck + 0.10))
	elif randf() < GameState.get_gear_drop_chance():
		_spawn_gear_drop(pos + Vector2(randf_range(-12.0, 12.0), randf_range(-8.0, 8.0)), GameData.roll_rng_gear(GameState.current_wave, unlocked_h, 1, luck))

	if is_boss:
		_hitstop_timer = maxf(_hitstop_timer, 0.045)
		var ab_lvl: int = GameState.get_upgrade_level("w_abyss_exp")
		if ab_lvl > 0:
			GameState.resources["marks"] = float(GameState.resources["marks"]) + float(ab_lvl * 10)
			GameState.resources["alloys"] = float(GameState.resources["alloys"]) + float(ab_lvl * 15)
		var trophy_ch: float = 0.45 + float(GameState.get_upgrade_level("w_trophies")) * 0.25
		if not bool(GameState.boss_trophies.get(fid, false)) and randf() < trophy_ch:
			GameState.boss_trophies[fid] = true; GameState.recalc_gate_max_hp(true)
			GameState.notification_pushed.emit("BOSS TROPHY CAPTURED: %s!" % str(GameData.FACTIONS[fid]["boss_name"]), Color("#fbbf24"))
			vfx.spawn_text(pos + Vector2(0, -68), "BOSS TROPHY!", Color("#fbbf24"), true)

	var can_cap: bool = str(e.get("body_style", "humanoid")) == "humanoid" and str(e.get("head_part", "")) != "head_dragon"
	var eff_cap: float = minf(0.55, GameState.get_capture_chance() * (1.40 if buff_net_barrage > 0.0 else 1.0))
	if can_cap and randf() < eff_cap:
		var bcol: Color = Color(str(GameData.FACTIONS[fid].get("blood_c", "#991b1b")))
		vfx.spawn_blood_spray(pos, hit_dir, bcol, 6, 0.85)
		vfx.spawn_blood_pool(pos, bcol, randf_range(12.0, 18.0))
		downed_captives.append({
			"pos": pos, "faction": fid, "tier": tier, "claimed": false,
			"head_part": str(e["head_part"]), "torso_part": str(e["torso_part"]), "scale": float(e["scale"]), "body_profile": e.get("body_profile", {}),
			"facing": -1.0 if hit_dir.x >= 0.0 else 1.0, "phase": randf() * TAU, "bleed_cd": randf_range(0.5, 1.5)
		})
		vfx.spawn_text(pos + Vector2(0, -56), "WOUNDED!", Color("#f43f5e"), false)
	else:
		vfx.spawn_falling_corpse(e, hit_dir, is_crit)
	GameState.state_changed.emit()

func _spawn_gear_drop(pos: Vector2, item: Dictionary) -> void:
	gear_drops.append({"pos": pos, "item": item, "claimed": false, "bob": randf() * TAU})
	var col: Color = Color(str(item["rarity_color"]))
	vfx.spawn_text(pos + Vector2(0, -68), "[%s GEAR!]" % str(item["rarity_label"]), col, int(item["rarity"]) >= 3)

func _add_stacking_crate(pos: Vector2, res_key: String, amt: float) -> void:
	if loot_crates.size() >= 120:
		for cr in loot_crates:
			if not bool(cr["claimed"]) and str(cr["res"]) == res_key and pos.distance_to(cr["pos"]) < 42.0:
				cr["amt"] = float(cr["amt"]) + amt; cr["stack"] = int(cr.get("stack", 1)) + 1; return
	loot_crates.append({"pos": pos, "res": res_key, "amt": amt, "stack": 1, "claimed": false})

func _update_enemies(dt: float) -> void:
	for i in range(enemies.size() - 1, -1, -1):
		if i >= enemies.size(): continue
		var e: Dictionary = enemies[i]
		e["atk_anim"] = maxf(0.0, float(e["atk_anim"]) - dt * 2.5)
		e["hit_flash"] = maxf(0.0, float(e.get("hit_flash", 0.0)) - dt * 7.5)
		if float(e["slow_timer"]) > 0.0: e["slow_timer"] = float(e["slow_timer"]) - dt
		if float(e.get("frozen_timer", 0.0)) > 0.0:
			e["frozen_timer"] = float(e["frozen_timer"]) - dt
			e["move_amt"] = 0.0
			continue

		if float(e.get("bleed_timer", 0.0)) > 0.0:
			e["bleed_timer"] = float(e["bleed_timer"]) - dt; e["bleed_tick"] = float(e.get("bleed_tick", 0.0)) - dt
			if float(e["bleed_tick"]) <= 0.0:
				e["bleed_tick"] = 0.50; var bd: int = int(e.get("bleed_dmg", 4))
				_record_stat_dmg(str(e.get("last_src_key", "")), bd)
				e["hp"] = int(e["hp"]) - bd
				vfx.spawn_blood_spray(e["pos"], Vector2(0.0, 1.0), Color("#dc2626"), 3, 0.55)
				vfx.spawn_text(e["pos"] + Vector2(-10, -48), "-%d" % bd, Color("#ef4444"), false)
				if int(e["hp"]) <= 0: _on_enemy_defeated(e, Vector2(1.0, 0.0), false); continue

		var poisoned: bool = float(e.get("poison_timer", 0.0)) > 0.0
		if poisoned:
			e["poison_timer"] = float(e["poison_timer"]) - dt; e["poison_tick"] = float(e.get("poison_tick", 0.0)) - dt
			if float(e["poison_tick"]) <= 0.0:
				e["poison_tick"] = 0.50; var pd: int = int(e.get("poison_dmg", 3))
				_record_stat_dmg(str(e.get("last_src_key", "")), pd)
				e["hp"] = int(e["hp"]) - pd
				vfx.spawn_work_burst(e["pos"] + Vector2(0, -24), Color("#4ade80"), 3)
				vfx.spawn_text(e["pos"] + Vector2(10, -48), "-%d" % pd, Color("#4ade80"), false)
				if int(e["hp"]) <= 0: _on_enemy_defeated(e, Vector2(1.0, 0.0), false); continue

		var epos: Vector2 = e["pos"]
		var spd: float = float(e["speed"])
		if float(e["slow_timer"]) > 0.0: spd *= 0.58
		if poisoned: spd *= 0.82
		var atk_rng: float = float(e.get("atk_range", 50.0))
		var ptype: String = str(e.get("proj_type", ""))

		# Soft Separation Steering keeps enemy ranks readable & prevents overlapping blobs!
		var e_prof: Dictionary = e.get("body_profile", {})
		var sep_r: float = 30.0 * float(e["scale"]) * maxf(0.82, float(e_prof.get("width_m", 1.0)))
		var sep_v: Vector2 = _compute_separation(e, enemies, sep_r) * 58.0

		var blocker = _find_blocking_retinue(epos, maxf(52.0, atk_rng))
		if blocker != null and epos.distance_to(blocker["pos"]) <= maxf(52.0, atk_rng):
			e["move_amt"] = lerpf(float(e["move_amt"]), 0.0, minf(1.0, dt * 10.0))
			e["aim_angle"] = (blocker["pos"] - epos).angle()
			e["facing"] = 1.0 if blocker["pos"].x > epos.x else -1.0
			# Gentle lateral spread around melee blocker so attackers surround instead of stacking!
			epos += sep_v * 0.45 * dt
			epos.x = maxf(GATE_WORLD_POS.x + 26.0, epos.x)
			epos.y = clampf(epos.y, 1.4 * TILE_SIZE, 18.6 * TILE_SIZE)
			e["pos"] = epos
			e["attack_timer"] = float(e["attack_timer"]) - dt
			if float(e["attack_timer"]) <= 0.0:
				e["attack_timer"] = 1.45 if ptype != "" else 1.12
				e["atk_anim"] = 1.0; e["atk_variant"] = (int(e.get("atk_variant", 0)) + 1) % 3
				if ptype != "":
					_spawn_enemy_proj(epos + Vector2(0.0, -24.0), blocker["pos"] + Vector2(0.0, -20.0), blocker, ptype, float(e["dmg"]))
				else:
					var edmg: float = float(e["dmg"]) * 0.65
					blocker["hp"] = float(blocker["hp"]) - edmg; blocker["hit_flash"] = 1.0
					vfx.spawn_blood_spray(blocker["pos"], (blocker["pos"] - epos).normalized(), Color("#9f1239"), 5, 0.8)
					vfx.spawn_text(blocker["pos"] + Vector2(0, -48), "-%d" % int(edmg), Color("#f87171"), false)
					if float(blocker["hp"]) <= 0.0:
						blocker["hp"] = 0.0; blocker["respawn_timer"] = float(blocker.get("respawn_duration", 6.0)); blocker["target"] = null
						vfx.spawn_text(blocker["pos"] + Vector2(0, -58), "FALLING BACK", Color("#94a3b8"), false)
			continue

		var wall_target: Vector2 = Vector2(GATE_WORLD_POS.x, clampf(epos.y, 1.8 * TILE_SIZE, 18.2 * TILE_SIZE))
		if ptype == "": wall_target = Vector2(GATE_WORLD_POS.x, lerpf(epos.y, GATE_WORLD_POS.y, 0.50))

		var dist_wall: float = epos.distance_to(wall_target)
		var stop_dist: float = maxf(40.0, atk_rng)
		if dist_wall > stop_dist:
			var dir: Vector2 = (wall_target - epos).normalized()
			if not bool(e["is_flier"]):
				dir = BattlefieldGen.steer_around_obstacles(epos, dir, 14.0 * float(e["scale"]), _get_obstacles())
			epos += (dir * spd + sep_v) * dt
			if not bool(e["is_flier"]):
				epos = BattlefieldGen.resolve_obstacle_overlap(epos, 12.0 * float(e["scale"]), _get_obstacles())
			epos.x = maxf(GATE_WORLD_POS.x + 28.0, epos.x)
			epos.y = clampf(epos.y, 1.4 * TILE_SIZE, 18.6 * TILE_SIZE)
			e["pos"] = epos
			e["facing"] = -1.0 if dir.x <= 0.0 else 1.0; e["aim_angle"] = dir.angle()
			e["move_amt"] = lerpf(float(e["move_amt"]), 1.0, minf(1.0, dt * 10.0))
			e["walk_phase"] = float(e["walk_phase"]) + spd * dt * 0.16
			if not bool(e["is_flier"]):
				e["step_cd"] = float(e["step_cd"]) - dt
				if float(e["step_cd"]) <= 0.0: e["step_cd"] = 0.34; vfx.spawn_dust(epos)
		else:
			e["move_amt"] = lerpf(float(e["move_amt"]), 0.0, minf(1.0, dt * 10.0))
			e["facing"] = -1.0; e["aim_angle"] = PI
			# Spread vertically along the wide Curtain Wall while striking!
			epos.y = clampf(epos.y + sep_v.y * 0.55 * dt, 1.6 * TILE_SIZE, 18.4 * TILE_SIZE)
			e["pos"] = epos
			e["attack_timer"] = float(e["attack_timer"]) - dt
			if float(e["attack_timer"]) <= 0.0:
				e["attack_timer"] = 1.50 if ptype != "" else 1.15
				e["atk_anim"] = 1.0; e["atk_variant"] = (int(e.get("atk_variant", 0)) + 1) % 3
				if ptype != "":
					_spawn_enemy_proj(epos + Vector2(0.0, -24.0), wall_target + Vector2(0.0, -18.0), null, ptype, float(e["dmg"]))
				else:
					var dmg: float = float(e["dmg"])
					GameState.gate_hp = maxf(0.0, GameState.gate_hp - dmg)
					vfx.spawn_text(wall_target + Vector2(0, -34), "-%d" % int(dmg), Color("#ef4444"), false)
					if GameState.wall_tier >= 5:
						var th_d: int = maxi(40, int(dmg * 4.0))
						vfx.spawn_lightning(wall_target + Vector2(-8, -18), epos + Vector2(0, -24), 0.20, Color("#f43f8e"))
						_apply_hit(e, th_d, int(th_d * 1.4), 0.20, 2.0, 0.5, 0.0, "tesla_arc", Color("#f43f8e"), Vector2(1, 0), false)
					GameState.state_changed.emit()

func _find_blocking_retinue(epos: Vector2, radius: float) -> Variant:
	var best = null; var best_d: float = radius
	for r in retinues:
		if float(r["respawn_timer"]) > 0.0 or float(r["hp"]) <= 0.0: continue
		var d: float = epos.distance_to(r["pos"])
		if d < best_d: best_d = d; best = r
	return best

func _update_wounded_bleed(dt: float) -> void:
	for c in downed_captives:
		c["bleed_cd"] = float(c["bleed_cd"]) - dt
		if float(c["bleed_cd"]) <= 0.0:
			c["bleed_cd"] = randf_range(0.9, 2.0)
			if vfx.blood_particles.size() < 340:
				var fid: String = str(c["faction"])
				var bcol: Color = Color(str(GameData.FACTIONS[fid].get("blood_c", "#991b1b")))
				vfx.blood_particles.append({
					"pos": c["pos"] + Vector2(randf_range(-5.0, 5.0), -6.0),
					"ground_y": c["pos"].y + randf_range(0.0, 5.0),
					"vel": Vector2(randf_range(-10.0, 10.0), randf_range(-18.0, -6.0)),
					"r": randf_range(1.6, 2.8), "color": bcol.lightened(0.18), "life": 0.45
				})

func _draw() -> void:
	var font: Font = ThemeDB.fallback_font

	# 1. Ground Gore Layer + Plague Mortar Bubbling Acid Pools
	vfx.draw_ground_layer(self)
	wildlife.draw_ground_critters(self)
	for ap in acid_pools:
		var a_fade: float = clampf(float(ap["life"]) / 1.2, 0.0, 1.0)
		var ar: float = float(ap["r"])
		draw_set_transform(ap["pos"], 0.0, Vector2(1.0, 0.48))
		draw_circle(Vector2.ZERO, ar, Color(0.12, 0.65, 0.22, 0.36 * a_fade))
		draw_arc(Vector2.ZERO, ar, 0.0, TAU, 24, Color(0.52, 0.94, 0.56, 0.65 * a_fade), 2.5)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		var bub_x: float = sin(global_time * 5.0 + ar) * ar * 0.4
		draw_circle(ap["pos"] + Vector2(bub_x, -4.0), 4.0 * a_fade, Color(0.52, 0.94, 0.56, 0.7 * a_fade))

	# 1b. Telegraphed Boss Signature Warning Rings & Bands (0% -> 100% Fill Animation!)
	for tg in boss_telegraphs:
		var prog: float = clampf(float(tg["elapsed"]) / maxf(0.01, float(tg["windup"])), 0.0, 1.0)
		var tc_col: Color = tg["color"]
		var tp_v: Vector2 = tg["pos"]
		var tg_rad: float = float(tg["radius"])
		var tk: String = str(tg["kind"])
		if tk == "gate_band":
			var band_h: float = tg_rad * 1.4
			var band_r: Rect2 = Rect2(GATE_WORLD_POS.x, tp_v.y - band_h * 0.5, 720.0, band_h)
			draw_rect(band_r, Color(tc_col.r, tc_col.g, tc_col.b, 0.14 + prog * 0.24))
			var inner_h: float = band_h * prog
			draw_rect(Rect2(GATE_WORLD_POS.x, tp_v.y - inner_h * 0.5, 720.0, inner_h), Color(tc_col.r, tc_col.g, tc_col.b, 0.28))
			draw_rect(band_r, Color(tc_col.r, tc_col.g, tc_col.b, 0.90), false, 3.0)
		else:
			var flash: float = 0.72 + sin(global_time * 18.0) * 0.28
			draw_circle(tp_v, tg_rad, Color(tc_col.r, tc_col.g, tc_col.b, 0.14 + prog * 0.18))
			draw_circle(tp_v, tg_rad * prog, Color(tc_col.r, tc_col.g, tc_col.b, 0.34))
			draw_arc(tp_v, tg_rad, 0.0, TAU, 32, Color(tc_col.r, tc_col.g, tc_col.b, 0.92 * flash), 3.4)
			draw_string(font, tp_v + Vector2(-46, -tg_rad - 6), "!", HORIZONTAL_ALIGNMENT_CENTER, 92, 16, Color(tc_col.r, tc_col.g, tc_col.b, flash))

	# 2. Stacking Resource Crates, Gilded Village Loot Chests & Glowing RNG Gear Drops
	var crate_tex: Texture2D = SpriteBank.get_tex("loot_crate")
	var gilded_tex: Texture2D = SpriteBank.get_tex("gilded_chest")
	for cr in loot_crates:
		var cp: Vector2 = cr["pos"]
		if bool(cr.get("is_gilded", false)):
			var gbob: float = sin(global_time * 3.8 + cp.x) * 2.5
			draw_line(cp, cp + Vector2(0.0, -44.0), Color(0.99, 0.78, 0.18, 0.34), 14.0)
			draw_arc(cp, 17.0, 0.0, TAU, 16, Color("#fbbf24"), 2.0)
			draw_texture_rect(gilded_tex, Rect2(cp + Vector2(-20, -34 + gbob), Vector2(40, 40)), false)
		else:
			var st_n: int = int(cr.get("stack", 1))
			draw_texture_rect(crate_tex, Rect2(cp - Vector2(15, 18), Vector2(30, 30)), false)
			if st_n > 1:
				draw_rect(Rect2(cp + Vector2(2, -20), Vector2(22, 13)), Color(0.06, 0.04, 0.1, 0.88))
				draw_string(font, cp + Vector2(4, -10), "x%d" % st_n, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#fbbf24"))

	for gd in gear_drops:
		var item: Dictionary = gd["item"]; var gp: Vector2 = gd["pos"]
		var rcol: Color = Color(str(item["rarity_color"])); var r: int = int(item["rarity"])
		var bob: float = sin(global_time * 4.0 + float(gd["bob"])) * 3.5
		var beam_h: float = (22.0 + float(r) * 14.0) if r < 4 else (90.0 if r == 4 else 145.0)
		draw_line(gp, gp + Vector2(0.0, -beam_h), Color(rcol.r, rcol.g, rcol.b, 0.38), 10.0)
		draw_line(gp, gp + Vector2(0.0, -beam_h * 0.85), Color(1, 1, 1, 0.45), 3.0)
		draw_arc(gp, 13.0, 0.0, TAU, 16, rcol, 2.0)
		draw_texture_rect(SpriteBank.get_gear_icon(str(item["icon"])), Rect2(gp + Vector2(-14, -26 + bob), Vector2(28, 28)), false)

	# 3. Y-Sorted Living Citadel + Corpse Wagons + Combat Units
	var draw_queue: Array[Dictionary] = []
	for pc in sim.pen_captives: draw_queue.append({"y": float(pc["pos"].y), "kind": "pen_captive", "ref": pc})
	for wk in sim.fortress_workers: draw_queue.append({"y": float(wk["pos"].y), "kind": "worker", "ref": wk})
	for cw in sim.corpse_wagons: draw_queue.append({"y": float(cw["pos"].y), "kind": "wagon", "ref": cw})
	for c in downed_captives: draw_queue.append({"y": float(c["pos"].y), "kind": "wounded", "ref": c})
	for h in sim.haulers: draw_queue.append({"y": float(h["pos"].y), "kind": "hauler", "ref": h})
	for h in heroes:
		if not str(h["hero_id"]).begins_with("turret"):
			draw_queue.append({"y": float(h["pos"].y), "kind": "hero", "ref": h})
	for r in retinues:
		if float(r["respawn_timer"]) <= 0.0:
			draw_queue.append({"y": float(r["pos"].y), "kind": "retinue", "ref": r})
	for b in _get_buildings(): draw_queue.append({"y": float(b["pos"].y), "kind": "village_bld", "ref": b})
	for e in enemies: draw_queue.append({"y": float(e["pos"].y), "kind": "enemy", "ref": e})

	draw_queue.sort_custom(func(a, b): return float(a["y"]) < float(b["y"]))

	for entry in draw_queue:
		var kind: String = str(entry["kind"]); var u: Dictionary = entry["ref"]
		if kind == "village_bld":
			var bp: Vector2 = u["pos"]
			var sz: Vector2 = u["size"]
			if bool(u.get("destroyed", false)):
				var rtex: Texture2D = SpriteBank.get_tex("rubble_crater")
				draw_texture_rect(rtex, Rect2(bp + Vector2(-sz.x * 0.48, -sz.y * 0.40), Vector2(sz.x * 0.96, sz.y * 0.72)), false)
			else:
				var btex: Texture2D = SpriteBank.get_prop(str(u["tex"])) if bool(u["is_prop"]) else SpriteBank.get_tex(str(u["tex"]))
				var hfl: float = float(u.get("hit_flash", 0.0))
				var mod_c: Color = Color(1.0, 1.0, 1.0, 1.0).lerp(Color(2.0, 0.85, 0.65, 1.0), hfl)
				var rect_b: Rect2 = Rect2(bp + Vector2(-sz.x * 0.5, float(u["y_off"])), sz)
				draw_texture_rect(btex, rect_b, false, mod_c)
				var hp_r: float = clampf(float(u["hp"]) / maxf(1.0, float(u["max_hp"])), 0.0, 1.0)
				if hp_r < 0.65:
					draw_line(bp + Vector2(-14, -36), bp + Vector2(6, -12), Color("#0b070d"), 2.4)
					draw_line(bp + Vector2(6, -12), bp + Vector2(-4, 0), Color("#0b070d"), 2.0)
				if hp_r < 0.50:
					var fl_p: float = 0.8 + sin(global_time * 14.0 + bp.x) * 0.2
					draw_circle(bp + Vector2(-6, -30), 8.0 * fl_p, Color(0.98, 0.42, 0.08, 0.72))
					draw_circle(bp + Vector2(8, -22), 6.0 * fl_p, Color(1.0, 0.88, 0.25, 0.80))
				if str(u["uid"]) == _siege_target_uid:
					var r_p: float = 28.0 + sin(global_time * 8.0) * 5.0
					draw_arc(bp + Vector2(0, -18), r_p, 0.0, TAU, 24, Color("#f43f5e"), 3.0)
					draw_line(bp + Vector2(-r_p - 6, -18), bp + Vector2(-r_p + 6, -18), Color("#fde047"), 2.4)
					draw_line(bp + Vector2(r_p - 6, -18), bp + Vector2(r_p + 6, -18), Color("#fde047"), 2.4)
				if hp_r < 0.999 or str(u["kind"]) == "hq":
					var bw: float = 68.0 if str(u["kind"]) == "hq" else 48.0
					var by: float = float(u["y_off"]) - 10.0
					draw_rect(Rect2(bp + Vector2(-bw * 0.5, by), Vector2(bw, 6)), Color("#0f0a17"))
					draw_rect(Rect2(bp + Vector2(-bw * 0.5 + 1, by + 1), Vector2((bw - 2.0) * hp_r, 4)), Color("#f59e0b") if str(u["kind"]) == "hq" else Color("#ef4444"))
				if str(u["kind"]) == "hq":
					var fdef_s: Dictionary = GameData.FACTIONS[GameState.active_faction]
					draw_string(font, bp + Vector2(-110, float(u["y_off"]) - 16), "%s SETTLEMENT (Click to Siege!)" % str(fdef_s["faction_name"]).to_upper(), HORIZONTAL_ALIGNMENT_CENTER, 220, 12, Color(str(fdef_s["color"])))
		elif kind == "wagon":
			sim.draw_corpse_wagon(self, u, global_time)
		elif kind == "pen_captive":
			var fid_p: String = str(u["faction"])
			var bp_p: Dictionary = GameData.get_body_profile(fid_p, "")
			UnitRenderer.draw_humanoid(self, u["pos"], {
				"facing": float(u["facing"]), "scale": 0.78,
				"body_height_m": float(bp_p["height_m"]), "body_width_m": float(bp_p["width_m"]),
				"body_limb_m": float(bp_p["limb_m"]), "body_head_m": float(bp_p["head_m"]),
				"body_leg_m": float(bp_p["leg_m"]),
				"walk_phase": float(u["walk_phase"]), "move_amt": float(u["move_amt"]), "idle_t": global_time,
				"weapon_type": "hauler", "carry_type": "", "head_part": "head_%s_t1" % fid_p,
				"torso_part": "torso_hauler", "wpn_part": "",
				"armor_c": "#57534e", "armor_hi": "#78716c", "armor_dk": "#292524", "trim_c": "#a8a29e"
			})
		elif kind == "worker":
			var fid_wk: String = str(u["faction"]); var bid_wk: String = str(u["bid"]); var carry_wk: String = str(u["carry_type"])
			var bp_wk: Dictionary = GameData.get_body_profile(fid_wk, "")
			var tool_p: String = "" if carry_wk != "" else sim.worker_tool_part(bid_wk)
			UnitRenderer.draw_humanoid(self, u["pos"], {
				"facing": float(u["facing"]), "scale": 0.82,
				"body_height_m": float(bp_wk["height_m"]), "body_width_m": float(bp_wk["width_m"]),
				"body_limb_m": float(bp_wk["limb_m"]), "body_head_m": float(bp_wk["head_m"]),
				"body_leg_m": float(bp_wk["leg_m"]),
				"walk_phase": float(u["walk_phase"]), "move_amt": float(u["move_amt"]), "idle_t": global_time,
				"atk_anim": float(u["atk_anim"]), "atk_variant": 0,
				"weapon_type": "axe" if tool_p != "" else "hauler", "carry_type": carry_wk,
				"head_part": "head_%s_t1" % fid_wk, "torso_part": "torso_hauler", "wpn_part": tool_p,
				"armor_c": "#57534e", "armor_hi": "#78716c", "armor_dk": "#292524", "trim_c": "#a8a29e"
			})
		elif kind == "butcher":
			var bp_b: Dictionary = GameData.get_body_profile("dark_elf", "")
			var carry_b: String = str(u["carry_type"])
			var tool_b: String = "" if carry_b != "" else "wpn_cleaver"
			UnitRenderer.draw_humanoid(self, u["pos"], {
				"facing": float(u["facing"]), "scale": 1.38,
				"body_height_m": float(bp_b["height_m"]) * 1.12, "body_width_m": float(bp_b["width_m"]) * 1.48,
				"body_limb_m": float(bp_b["limb_m"]) * 1.42, "body_head_m": float(bp_b["head_m"]) * 1.06,
				"body_leg_m": float(bp_b["leg_m"]) * 1.05,
				"walk_phase": float(u["walk_phase"]), "move_amt": float(u["move_amt"]), "idle_t": global_time,
				"atk_anim": float(u["atk_anim"]), "atk_variant": 1,
				"weapon_type": "axe" if tool_b != "" else "hauler", "carry_type": carry_b,
				"head_part": "head_corsair", "torso_part": "torso_ascended", "wpn_part": tool_b,
				"armor_c": "#4c1d95", "armor_hi": "#e879f9", "armor_dk": "#1e0b36", "trim_c": "#f43f5e",
				"cape_c": "#881337", "glow_c": "#f43f5e", "armor_tier": 4
			})
		elif kind == "wounded":
			var fid_w: String = str(u["faction"]); var tier_w: int = int(u["tier"])
			var pal_w: Dictionary = vfx.tier_palette(fid_w, tier_w); var fdef_w: Dictionary = GameData.FACTIONS[fid_w]
			var bp_w: Dictionary = u.get("body_profile", {})
			if bp_w.is_empty(): bp_w = GameData.get_body_profile(fid_w, "")
			UnitRenderer.draw_wounded_captive(self, u["pos"], {
				"scale": float(u.get("scale", 0.92)),
				"body_height_m": float(bp_w.get("height_m", 1.0)), "body_width_m": float(bp_w.get("width_m", 1.0)),
				"body_limb_m": float(bp_w.get("limb_m", 1.0)), "body_head_m": float(bp_w.get("head_m", 1.0)),
				"time": global_time, "phase": float(u["phase"]), "facing": float(u["facing"]),
				"armor_c": str(pal_w["c"]), "armor_hi": str(pal_w["hi"]), "armor_dk": str(pal_w["dk"]),
				"head_part": str(u.get("head_part", "head_%s_t%d" % [fid_w, clampi(tier_w, 1, 4)])),
				"torso_part": str(u.get("torso_part", "torso_enemy_t%d" % clampi(tier_w, 1, 4))),
				"blood_c": str(fdef_w.get("blood_c", "#991b1b"))
			})
		elif kind == "hauler":
			UnitRenderer.draw_humanoid(self, u["pos"], {
				"facing": float(u["facing"]), "scale": 0.78, "walk_phase": float(u["walk_phase"]), "move_amt": float(u["move_amt"]), "idle_t": global_time,
				"weapon_type": "hauler", "carry_type": str(u["carry_type"]) if str(u["state"]) == "returning" else "",
				"carry_head": str(u.get("carry_head", "")), "head_part": "head_hauler", "torso_part": "torso_hauler", "wpn_part": "",
				"armor_c": "#57534e", "armor_hi": "#78716c", "armor_dk": "#292524", "trim_c": "#a8a29e"
			})
		elif kind == "hero":
			var hid: String = str(u["hero_id"]); var hdef: Dictionary = GameData.HEROES[hid]
			var wtier: int = maxi(1, int(u["weapon_tier"])); var atier: int = int(u["armor_tier"]); var htier: int = int(u["helm_tier"])
			var glow: String = ""
			if atier >= 2 or htier >= 2: glow = "#38bdf8"
			if atier >= 3 or htier >= 3: glow = "#c084fc"
			if atier >= 4 or wtier >= 4: glow = "#f43f8e"
			var hasc: int = GameState.get_hero_ascension_level()
			var h_sc: float = 1.18 + float(hasc) * 0.09
			var h_torso: String = "torso_ascended" if hasc >= 2 else str(hdef["torso_part"])
			var h_wings: String = "wings_ascended" if hasc >= 1 else ""
			if hasc >= 1: glow = "#fde047" if hasc >= 3 else "#f43f8e"
			var bp_h: Dictionary = GameData.get_body_profile("dark_elf", "")
			UnitRenderer.draw_humanoid(self, u["pos"], {
				"facing": 1.0, "scale": h_sc, "walk_phase": 0.0, "move_amt": 0.0, "idle_t": global_time,
				"body_height_m": float(bp_h["height_m"]), "body_width_m": float(bp_h["width_m"]),
				"body_limb_m": float(bp_h["limb_m"]), "body_head_m": float(bp_h["head_m"]),
				"body_leg_m": float(bp_h["leg_m"]),
				"atk_anim": float(u["atk_anim"]), "atk_variant": int(u.get("atk_variant", 0)), "aim_angle": float(u["aim_angle"]),
				"weapon_type": str(hdef["weapon_type"]), "head_part": str(hdef["head_part"]),
				"torso_part": h_torso, "wpn_part": "wpn_%s_t%d" % [str(hdef["weapon_key"]), clampi(maxi(wtier, hasc + 1), 1, 4)],
				"shield_part": str(hdef["shield_part"]), "wings_part": h_wings,
				"armor_c": "#3b0764" if hasc >= 2 else str(hdef["armor_c"]),
				"armor_hi": "#fde047" if hasc >= 3 else str(hdef["armor_hi"]),
				"armor_dk": str(hdef["armor_dk"]), "trim_c": "#fde047" if hasc >= 2 else str(hdef["trim_c"]),
				"cape_c": str(hdef["cape_c"]), "glow_c": glow,
				"armor_tier": maxi(atier, hasc + 1), "gloves_tier": int(u["gloves_tier"]), "relic_tier": maxi(int(u["relic_tier"]), hasc),
				"ascension_lvl": hasc
			})
		elif kind == "retinue":
			var hid_r: String = str(u["hero_id"]); var hdef_r: Dictionary = GameData.HEROES[hid_r]; var rpos: Vector2 = u["pos"]
			var bp_r: Dictionary = GameData.get_body_profile("dark_elf", "")
			UnitRenderer.draw_humanoid(self, rpos, {
				"facing": float(u["facing"]), "scale": 0.90,
				"body_height_m": float(bp_r["height_m"]), "body_width_m": float(bp_r["width_m"]),
				"body_limb_m": float(bp_r["limb_m"]), "body_head_m": float(bp_r["head_m"]),
				"body_leg_m": float(bp_r["leg_m"]),
				"walk_phase": float(u["walk_phase"]), "move_amt": float(u["move_amt"]), "idle_t": global_time,
				"atk_anim": float(u["atk_anim"]), "atk_variant": int(u.get("atk_variant", 0)),
				"aim_angle": float(u["aim_angle"]), "hit_flash": float(u.get("hit_flash", 0.0)),
				"weapon_type": str(hdef_r["retinue_wtype"]), "head_part": str(hdef_r["retinue_head"]),
				"torso_part": "torso_ascended" if GameState.get_retinue_ascension_level() >= 1 else str(hdef_r["retinue_torso"]), "wpn_part": str(hdef_r["retinue_wpn"]), "ascension_lvl": GameState.get_retinue_ascension_level(),
				"shield_part": str(hdef_r["retinue_shield"]),
				"armor_c": str(hdef_r["armor_c"]), "armor_hi": str(hdef_r["armor_hi"]),
				"armor_dk": str(hdef_r["armor_dk"]), "trim_c": str(hdef_r["trim_c"]), "cape_c": str(hdef_r["cape_c"])
			})
			var hp_r: float = clampf(float(u["hp"]) / maxf(1.0, float(u["max_hp"])), 0.0, 1.0)
			draw_rect(Rect2(rpos + Vector2(-16, -54), Vector2(32, 4)), Color("#0f0a17"))
			draw_rect(Rect2(rpos + Vector2(-16, -54), Vector2(32.0 * hp_r, 4)), Color("#38bdf8"))
		elif kind == "enemy":
			var fid: String = str(u["faction"]); var tier: int = int(u["tier"])
			var is_boss: bool = bool(u["is_boss"]); var is_el: bool = bool(u.get("is_elite", false))
			var fdef: Dictionary = GameData.FACTIONS[fid]; var pal: Dictionary = vfx.tier_palette(fid, tier)
			var epos: Vector2 = u["pos"]; var sc: float = float(u["scale"])
			if float(u["slow_timer"]) > 0.0: draw_arc(epos, 20.0 * sc, 0.0, TAU, 18, Color("#7dd3fc"), 2.5)
			if float(u.get("poison_timer", 0.0)) > 0.0: draw_arc(epos, 17.0 * sc, 0.0, TAU, 16, Color("#4ade80"), 2.0)
			if is_el: draw_arc(epos, 21.0 * sc, 0.0, TAU, 18, Color("#fbbf24"), 2.2)
			if is_boss: draw_arc(epos, 25.0 * sc, 0.0, TAU, 22, Color("#f43f5e"), 3.2)
			var wtype_e: String = str(u["wtype"])
			var sh_p: String = str(pal["sh"]) if (wtype_e == "sword" or wtype_e == "axe" or wtype_e == "spear") else ""
			var bp_e: Dictionary = u.get("body_profile", {})
			if bp_e.is_empty(): bp_e = GameData.get_body_profile(fid, str(u.get("arch_id", "")))
			var bh_e: float = float(bp_e.get("height_m", 1.0))
			var bw_e: float = float(bp_e.get("width_m", 1.0))
			var blm_e: float = float(bp_e.get("limb_m", 1.0))
			var bhd_e: float = float(bp_e.get("head_m", 1.0))
			var blg_e: float = float(bp_e.get("leg_m", bh_e))
			UnitRenderer.draw_humanoid(self, epos, {
				"facing": float(u["facing"]), "scale": sc,
				"body_height_m": bh_e, "body_width_m": bw_e,
				"body_limb_m": blm_e, "body_head_m": bhd_e, "body_leg_m": blg_e,
				"walk_phase": float(u["walk_phase"]), "move_amt": float(u["move_amt"]), "idle_t": global_time,
				"atk_anim": float(u["atk_anim"]), "atk_variant": int(u.get("atk_variant", 0)),
				"aim_angle": float(u["aim_angle"]), "hit_flash": float(u.get("hit_flash", 0.0)),
				"weapon_type": wtype_e, "head_part": str(u["head_part"]), "torso_part": str(u["torso_part"]),
				"wpn_part": str(u["wpn_part"]), "shield_part": sh_p, "wings_part": str(u["wings_part"]),
				"body_style": str(u["body_style"]), "is_flier": bool(u["is_flier"]),
				"armor_c": str(pal["c"]), "armor_hi": str(pal["hi"]), "armor_dk": str(pal["dk"]),
				"trim_c": str(pal["trim"]), "cape_c": str(fdef["cape_c"]) if tier >= 2 or is_boss or is_el else "",
				"glow_c": str(pal["glow"]) if not is_el else "#fbbf24", "armor_tier": tier, "frozen": float(u.get("frozen_timer", 0.0)) > 0.0
			})
			var hp_ratio: float = clampf(float(u["hp"]) / maxf(1.0, float(u["max_hp"])), 0.0, 1.0)
			var bar_w: float = 48.0 if is_boss else (38.0 if is_el else 32.0)
			var est_h: float = (20.0 * blg_e + 17.0 * bh_e + 13.5 * (0.52 * bh_e + 0.48 * bhd_e) + 14.0 * bhd_e) * sc
			var bar_y: float = -(est_h + (16.0 * sc if bool(u["is_flier"]) else 6.0))
			draw_rect(Rect2(epos + Vector2(-bar_w * 0.5, bar_y), Vector2(bar_w, 5)), Color("#0f0a17"))
			var bar_c: Color = Color("#f43f5e") if is_boss else (Color("#fbbf24") if is_el else Color("#22c55e"))
			draw_rect(Rect2(epos + Vector2(-bar_w * 0.5, bar_y), Vector2(bar_w * hp_ratio, 5)), bar_c)

	# 4. Projectiles & Top VFX Layer
	for p in projectiles: _draw_projectile(p)
	for ep in enemy_projectiles: _draw_enemy_projectile(ep)
	for ob in orbital_beams:
		var a_b: float = clampf(float(ob["life"]) / maxf(0.01, float(ob["max_life"])), 0.0, 1.0)
		var oc: Color = ob["color"]
		var ow: float = float(ob["width"]) * (0.4 + 0.6 * a_b)
		draw_line(ob["from"], ob["to"], Color(oc.r, oc.g, oc.b, a_b * 0.45), ow * 1.9)
		draw_line(ob["from"], ob["to"], Color(oc.r, oc.g, oc.b, a_b * 0.90), ow)
		draw_line(ob["from"], ob["to"], Color(1, 1, 1, a_b), ow * 0.38)
	wildlife.draw_airborne_critters(self)
	vfx.draw_top_layer(self)
	if GameState.run_phase == "RUN_ACTIVE" and inspected_unit_key != "" and unit_stats.has(inspected_unit_key):
		var ud: Dictionary = unit_stats[inspected_unit_key]
		var u_kind: String = str(ud["kind"])
		var up: Vector2 = ud["pos"]
		if u_kind == "retinue":
			for r_sel in retinues:
				if str(r_sel["uid"]) == inspected_unit_key:
					up = r_sel["pos"]
					break
		var ur: float = float(ud["range"])
		var uc: Color = ud["color"]
		draw_circle(up, ur, Color(uc.r, uc.g, uc.b, 0.06))
		draw_arc(up, ur, 0.0, TAU, 56, Color(uc.r, uc.g, uc.b, 0.65), 2.2)
		draw_arc(up, 26.0 + sin(global_time * 6.0) * 3.0, 0.0, TAU, 20, Color("#fde047"), 3.0)
		if u_kind == "hero":
			var sel_hid: String = inspected_unit_key.trim_prefix("hero_")
			for r_sib in retinues:
				if str(r_sib["hero_id"]) == sel_hid and float(r_sib["respawn_timer"]) <= 0.0:
					draw_line(up + Vector2(0, -16), r_sib["pos"] + Vector2(0, -16), Color(0.22, 0.74, 0.97, 0.30), 1.6)
					draw_arc(r_sib["pos"] + Vector2(0, -2), 19.0, 0.0, TAU, 18, Color(0.22, 0.74, 0.97, 0.85), 2.2)
		elif u_kind == "retinue":
			var pk: String = str(ud.get("parent_hero_key", ""))
			if pk != "" and unit_stats.has(pk):
				var p_pos: Vector2 = unit_stats[pk]["pos"]
				var p_col: Color = unit_stats[pk]["color"]
				draw_line(up + Vector2(0, -16), p_pos + Vector2(0, -16), Color(p_col.r, p_col.g, p_col.b, 0.35), 1.8)
				draw_arc(p_pos + Vector2(0, -2), 23.0, 0.0, TAU, 20, p_col, 2.4)

	# 5. INTERACTIVE DEPLOYMENT OVERLAY (Glowing Hero Pads, Wall Sockets, Live Range & Ghost Cursor!)
	if GameState.run_phase == "DEPLOYMENT":
		_draw_deployment_overlay()

func _draw_deployment_overlay() -> void:
	var font: Font = ThemeDB.fallback_font
	var mpos: Vector2 = get_global_mouse_position()
	var hover_h: int = _find_nearest_hero_pad(mpos, 38.0)
	var hover_t: int = _find_nearest_tower_socket(mpos, 38.0)
	var pulse: float = 0.65 + sin(global_time * 5.5) * 0.35

	# Draw all 14 Hero Deployment Pads (Purple Rampart + Gold Vanguard Gatehouse pads!)
	for hi in range(GameData.HERO_DEPLOY_SLOTS.size()):
		var hp: Vector2 = _hero_pad_world_pos(hi)
		var occ: String = GameState.get_hero_at_slot(hi)
		var is_hov: bool = (hi == hover_h)
		var col: Color = Color("#fde047") if is_hov else (Color("#4ade80") if occ != "" else Color("#c084fc"))
		var alpha: float = 0.92 if (is_hov or deploy_mode == "hero") else 0.45
		draw_circle(hp + Vector2(0, -10), 20.0 if is_hov else 16.0, Color(col.r, col.g, col.b, alpha * 0.22))
		draw_arc(hp + Vector2(0, -10), 20.0 if is_hov else 16.0, 0.0, TAU, 20, Color(col.r, col.g, col.b, alpha * pulse), 2.8 if is_hov else 2.0)
		if occ == "" and deploy_mode == "hero":
			draw_string(font, hp + Vector2(-18, -6), "HERO", HORIZONTAL_ALIGNMENT_CENTER, 36, 9, Color(col.r, col.g, col.b, 0.85))
		elif is_hov and occ != "" and deploy_mode == "":
			# Hovering an already placed hero shows their live Attack Range & Move hint!
			var h_st: Dictionary = GameState.get_hero_combat_stats(occ)
			draw_arc(hp + Vector2(0, -16), float(h_st["range"]), 0.0, TAU, 48, Color(0.95, 0.45, 0.85, 0.42), 2.0)
			draw_string(font, hp + Vector2(-46, -66), "Click to Move", HORIZONTAL_ALIGNMENT_CENTER, 92, 10, Color("#fde047"))

	# Draw all 8 Modular Wall Tower Sockets
	for ti in range(GameData.TESLA_WALL_SLOTS.size()):
		var tp: Vector2 = _tower_socket_world_pos(ti)
		var t_occ: String = GameState.get_tower_at_socket(ti)
		var is_hov_t: bool = (ti == hover_t)
		var tcol: Color = Color("#fde047") if is_hov_t else (Color("#4ade80") if t_occ != "" else Color("#38bdf8"))
		var talpha: float = 0.95 if (is_hov_t or deploy_mode.begins_with("tower")) else 0.48
		draw_circle(tp, 24.0 if is_hov_t else 20.0, Color(tcol.r, tcol.g, tcol.b, talpha * 0.22))
		draw_arc(tp, 24.0 if is_hov_t else 20.0, 0.0, TAU, 20, Color(tcol.r, tcol.g, tcol.b, talpha * pulse), 3.0 if is_hov_t else 2.0)
		if t_occ == "" and deploy_mode.begins_with("tower"):
			draw_string(font, tp + Vector2(-22, 4), "TOWER", HORIZONTAL_ALIGNMENT_CENTER, 44, 9, Color(tcol.r, tcol.g, tcol.b, 0.9))
		elif is_hov_t and t_occ != "" and deploy_mode == "":
			var trng: float = float(GameData.WALL_TOWER_TYPES[t_occ]["range"])
			draw_arc(tp, trng, 0.0, TAU, 48, Color(0.22, 0.74, 0.97, 0.42), 2.0)
			draw_string(font, tp + Vector2(-46, -34), "Click to Move", HORIZONTAL_ALIGNMENT_CENTER, 92, 10, Color("#fde047"))

	# Draw Ghost Preview + Attack Range Ring for Currently Held Unit/Tower!
	if deploy_mode == "hero" and GameData.HEROES.has(deploy_id):
		var snap_p: Vector2 = _hero_pad_world_pos(hover_h) if hover_h >= 0 else mpos
		var st_h: Dictionary = GameState.get_hero_combat_stats(deploy_id)
		var rng_h: float = float(st_h["range"])
		draw_circle(snap_p + Vector2(0, -16), rng_h, Color(0.95, 0.45, 0.85, 0.06))
		draw_arc(snap_p + Vector2(0, -16), rng_h, 0.0, TAU, 56, Color(0.95, 0.45, 0.85, 0.55), 2.2)
		var hdef_g: Dictionary = GameData.HEROES[deploy_id]
		var wtier_g: int = maxi(1, int(st_h["weapon_tier"]))
		var bp_hg: Dictionary = GameData.get_body_profile("dark_elf", "")
		UnitRenderer.draw_humanoid(self, snap_p, {
			"facing": 1.0, "scale": 1.18, "walk_phase": 0.0, "move_amt": 0.0, "idle_t": global_time,
			"body_height_m": float(bp_hg["height_m"]), "body_width_m": float(bp_hg["width_m"]),
			"body_limb_m": float(bp_hg["limb_m"]), "body_head_m": float(bp_hg["head_m"]),
			"body_leg_m": float(bp_hg["leg_m"]),
			"weapon_type": str(hdef_g["weapon_type"]), "head_part": str(hdef_g["head_part"]),
			"torso_part": str(hdef_g["torso_part"]), "wpn_part": "wpn_%s_t%d" % [str(hdef_g["weapon_key"]), clampi(wtier_g, 1, 4)],
			"shield_part": str(hdef_g["shield_part"]), "armor_c": str(hdef_g["armor_c"]),
			"armor_hi": str(hdef_g["armor_hi"]), "armor_dk": str(hdef_g["armor_dk"]),
			"trim_c": str(hdef_g["trim_c"]), "cape_c": str(hdef_g["cape_c"])
		})
	elif (deploy_mode == "tower_new" or deploy_mode == "tower_move") and GameData.WALL_TOWER_TYPES.has(deploy_id):
		var snap_t: Vector2 = _tower_socket_world_pos(hover_t) if hover_t >= 0 else mpos
		var tdef_g: Dictionary = GameData.WALL_TOWER_TYPES[deploy_id]
		var rng_t: float = float(tdef_g["range"])
		var tcol_g: Color = Color(str(tdef_g["color"]))
		draw_circle(snap_t, rng_t, Color(tcol_g.r, tcol_g.g, tcol_g.b, 0.07))
		draw_arc(snap_t, rng_t, 0.0, TAU, 56, Color(tcol_g.r, tcol_g.g, tcol_g.b, 0.60), 2.2)
		draw_texture_rect(SpriteBank.get_tex(str(tdef_g["sprite"])), Rect2(snap_t - Vector2(32, 32), Vector2(64, 64)), false, Color(1, 1, 1, 0.85))

func _draw_enemy_projectile(ep: Dictionary) -> void:
	var pos: Vector2 = ep["pos"]; var ang: float = float(ep["angle"]); var ptype: String = str(ep["ptype"])
	var fwd: Vector2 = Vector2(cos(ang), sin(ang))
	if ptype == "enemy_musket":
		draw_line(pos - fwd * 22.0, pos + fwd * 6.0, Color(0.8, 0.78, 0.75, 0.55), 3.0); draw_circle(pos + fwd * 6.0, 3.2, Color("#fde047"))
	elif ptype == "enemy_arrow":
		draw_line(pos - fwd * 14.0, pos + fwd * 8.0, Color("#d97706"), 2.2); draw_circle(pos + fwd * 8.0, 2.2, Color("#e2e8f0"))
	elif ptype == "enemy_venom":
		draw_line(pos - fwd * 12.0, pos + fwd * 6.0, Color("#22c55e"), 2.8); draw_circle(pos + fwd * 6.0, 3.0, Color("#86efac"))
	elif ptype == "enemy_fireball" or ptype == "enemy_dragonfire":
		var r: float = 8.5 if ptype == "enemy_dragonfire" else 6.5
		draw_circle(pos - fwd * 10.0, r * 0.9, Color(0.95, 0.35, 0.08, 0.55)); draw_circle(pos, r, Color("#f97316")); draw_circle(pos, r * 0.5, Color("#fef08a"))
	elif ptype == "enemy_bomb":
		draw_circle(pos, 6.2, Color("#334155")); draw_circle(pos + Vector2(3, -5), 3.2, Color("#fbbf24"))
	elif ptype == "enemy_eyebeam":
		draw_line(pos - fwd * 30.0, pos + fwd * 10.0, Color("#d946ef"), 4.2); draw_line(pos - fwd * 24.0, pos + fwd * 10.0, Color.WHITE, 1.8)
	elif ptype == "enemy_waaagh":
		draw_circle(pos, 6.5, Color("#4ade80")); draw_arc(pos, 9.5, float(ep["spin"]), float(ep["spin"]) + PI, 10, Color("#bbf7d0"), 2.2)
	elif ptype == "enemy_starfire":
		draw_circle(pos, 6.5, Color("#38bdf8")); draw_circle(pos, 3.5, Color.WHITE)

func _draw_projectile(p: Dictionary) -> void:
	var pos: Vector2 = p["pos"]; var ang: float = float(p["angle"]); var spin: float = float(p["spin"]); var ptype: String = str(p["ptype"])
	var fwd: Vector2 = Vector2(cos(ang), sin(ang)); var perp: Vector2 = Vector2(-fwd.y, fwd.x)
	if ptype == "ballista_harpoon":
		draw_line(pos - fwd * 36.0, pos + fwd * 14.0, Color("#f43f5e"), 5.0)
		draw_line(pos - fwd * 28.0, pos + fwd * 14.0, Color("#fbbf24"), 2.4)
		draw_circle(pos + fwd * 14.0, 4.2, Color.WHITE)
	elif ptype == "plague_shell":
		draw_circle(pos - fwd * 10.0, 7.0, Color(0.16, 0.80, 0.32, 0.45))
		draw_circle(pos, 8.2, Color("#15803d"))
		draw_circle(pos, 4.5, Color("#86efac"))
	elif ptype == "split_shard":
		draw_line(pos - fwd * 14.0, pos + fwd * 8.0, Color("#38bdf8"), 2.6); draw_line(pos - fwd * 10.0, pos + fwd * 8.0, Color.WHITE, 1.2); draw_circle(pos + fwd * 8.0, 2.2, Color("#e879f9"))
	elif ptype == "bolt_steel":
		draw_line(pos - fwd * 14.0, pos + fwd * 8.0, Color("#e2e8f0"), 2.5)
		draw_line(pos - fwd * 14.0, pos - fwd * 19.0 + perp * 4.0, Color("#c084fc"), 2.0)
		draw_line(pos - fwd * 14.0, pos - fwd * 19.0 - perp * 4.0, Color("#c084fc"), 2.0)
		draw_circle(pos + fwd * 8.0, 2.5, Color("#f0abfc"))
	elif ptype == "rail_needle":
		draw_line(pos - fwd * 28.0, pos + fwd * 12.0, Color("#38bdf8"), 4.0); draw_line(pos - fwd * 22.0, pos + fwd * 12.0, Color.WHITE, 1.8)
		draw_line(pos - fwd * 6.0 + perp * 6.0, pos - fwd * 6.0 - perp * 6.0, Color("#e879f9"), 2.0)
	elif ptype == "sniper_lance":
		draw_line(pos - fwd * 44.0, pos + fwd * 14.0, Color("#f43f5e"), 4.5); draw_line(pos - fwd * 36.0, pos + fwd * 14.0, Color("#fde047"), 2.2); draw_circle(pos + fwd * 14.0, 4.0, Color.WHITE)
	elif ptype == "venom_bolt":
		draw_line(pos - fwd * 18.0, pos + fwd * 10.0, Color("#22c55e"), 3.5); draw_circle(pos + fwd * 8.0, 4.5, Color("#86efac")); draw_circle(pos - fwd * 12.0, 3.0, Color(0.29, 0.87, 0.50, 0.6))
	elif ptype == "blade_wave" or ptype == "guillotine_wave" or ptype == "twin_x_slash":
		var c_main: Color = Color("#ef4444") if ptype != "guillotine_wave" else Color("#fbbf24")
		var rad: float = 24.0 if ptype == "guillotine_wave" else 18.0
		draw_arc(pos - fwd * 8.0, rad, ang - 1.05, ang + 1.05, 16, c_main, 5.0); draw_arc(pos - fwd * 6.0, rad - 3.0, ang - 0.85, ang + 0.85, 14, Color("#fecaca"), 2.2)
		if ptype == "twin_x_slash":
			draw_line(pos - fwd * 12.0 + perp * 12.0, pos + fwd * 12.0 - perp * 12.0, Color("#f43f5e"), 3.5); draw_line(pos - fwd * 12.0 - perp * 12.0, pos + fwd * 12.0 + perp * 12.0, Color("#f43f5e"), 3.5)
	elif ptype == "bulwark_shock":
		draw_arc(pos - fwd * 6.0, 22.0, ang - 1.2, ang + 1.2, 16, Color("#94a3b8"), 6.0); draw_arc(pos - fwd * 6.0, 17.0, ang - 1.0, ang + 1.0, 14, Color("#38bdf8"), 2.5)
	elif ptype == "arcane_orb" or ptype == "eldritch_comet":
		draw_circle(pos - fwd * 10.0, 7.0, Color(0.66, 0.33, 0.97, 0.45)); draw_circle(pos, 8.5, Color("#9333ea")); draw_circle(pos, 4.5, Color("#f5d0fe"))
		draw_circle(pos + Vector2(cos(spin), sin(spin)) * 11.0, 2.8, Color("#38bdf8")); draw_circle(pos + Vector2(cos(spin + PI), sin(spin + PI)) * 11.0, 2.8, Color("#f472b6"))
	elif ptype == "soul_scythe":
		draw_circle(pos, 7.0, Color("#a855f7")); draw_arc(pos, 15.0, spin, spin + PI * 1.15, 14, Color("#67e8f9"), 4.0)
	elif ptype == "frost_meteor":
		UnitRenderer._safe_quad(self, pos + fwd * 14.0, pos + perp * 7.0, pos - fwd * 14.0, pos - perp * 7.0, Color("#7dd3fc"))
		draw_polyline(PackedVector2Array([pos + fwd * 14.0, pos + perp * 7.0, pos - fwd * 14.0, pos - perp * 7.0, pos + fwd * 14.0]), Color.WHITE, 2.0)
	elif ptype == "chaos_lightning":
		draw_circle(pos, 7.5, Color("#e879f9")); draw_circle(pos, 3.8, Color.WHITE)
		for k in range(3): var sp_a: float = spin + float(k) * 2.1; draw_line(pos, pos + Vector2(cos(sp_a), sin(sp_a)) * 13.0, Color("#38bdf8"), 2.0)
	elif ptype == "chakram" or ptype == "alloy_chakram":
		var c_ring: Color = Color("#5eead4") if ptype == "alloy_chakram" else Color("#cbd5e1")
		draw_arc(pos, 9.0, spin, spin + PI * 1.4, 14, c_ring, 3.5); draw_arc(pos, 9.0, spin + PI, spin + PI * 2.4, 14, Color("#fbbf24"), 2.5)
	elif ptype == "capture_bolo":
		var b1: Vector2 = pos + Vector2(cos(spin), sin(spin)) * 12.0; var b2: Vector2 = pos - Vector2(cos(spin), sin(spin)) * 12.0
		draw_line(b1, b2, Color("#c084fc"), 2.5); draw_circle(b1, 4.8, Color("#64748b")); draw_circle(b2, 4.8, Color("#64748b"))
	elif ptype == "grapeshot":
		draw_circle(pos - fwd * 12.0, 5.5, Color(0.98, 0.45, 0.09, 0.55)); draw_circle(pos, 6.5, Color("#f97316")); draw_circle(pos, 3.2, Color("#fef08a"))
	elif ptype == "twin_plasma":
		for off_s in [-4.5, 4.5]:
			var bp: Vector2 = pos + perp * off_s
			draw_line(bp - fwd * 14.0, bp + fwd * 8.0, Color("#38bdf8"), 3.0); draw_circle(bp + fwd * 8.0, 2.2, Color.WHITE)
	elif ptype == "siege_mortar":
		draw_circle(pos - fwd * 16.0, 7.0, Color(0.5, 0.45, 0.55, 0.45)); draw_circle(pos - fwd * 8.0, 8.0, Color("#f97316"))
		draw_circle(pos, 9.0, Color("#334155")); draw_arc(pos, 9.0, 0.0, TAU, 12, Color("#fbbf24"), 2.5)
