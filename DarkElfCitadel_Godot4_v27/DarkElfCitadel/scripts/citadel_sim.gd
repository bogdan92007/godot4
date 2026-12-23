class_name CitadelSim
extends RefCounted

const TILE_SIZE := 64
const WALL_LEFT_X := 960.0    # 15 * 64 (inside edge of Curtain Wall)
const WALL_RIGHT_X := 1088.0  # 17 * 64 (outside edge of Curtain Wall)
const GATE_Y_MIN := 598.0
const GATE_Y_MAX := 682.0
const GATE_IN_POS := Vector2(932.0, 640.0)
const GATE_OUT_POS := Vector2(1116.0, 640.0)

const STORAGE_POS := Vector2(7 * TILE_SIZE, 10 * TILE_SIZE)
const ABATTOIR_POS := Vector2(640.0, 232.0)
const PEN_DROP_POS := Vector2(190.0, 760.0)

var pen_captives: Array[Dictionary] = []
var fortress_workers: Array[Dictionary] = []
var abattoir_butcher: Dictionary = {}
var haulers: Array[Dictionary] = []
var corpse_wagons: Array[Dictionary] = []

# Strict Gatehouse Waypoint Router: units crossing between Citadel (x <= WALL_LEFT_X)
# and Battlefield (x >= WALL_RIGHT_X) MUST funnel cleanly through the double Gatehouse archway!
static func compute_waypoint(pos: Vector2, dest: Vector2) -> Vector2:
	var on_inside: bool = pos.x < WALL_LEFT_X
	var on_outside: bool = pos.x > WALL_RIGHT_X
	var dest_inside: bool = dest.x < WALL_LEFT_X
	var dest_outside: bool = dest.x > WALL_RIGHT_X

	if on_inside and dest_outside:
		# First line up with inside Gatehouse entrance, then drive straight through!
		if pos.y < GATE_Y_MIN or pos.y > GATE_Y_MAX:
			return Vector2(minf(pos.x, GATE_IN_POS.x), clampf(pos.y, GATE_Y_MIN + 14.0, GATE_Y_MAX - 14.0)) if pos.x > GATE_IN_POS.x - 10.0 else GATE_IN_POS
		return GATE_OUT_POS
	elif on_outside and dest_inside:
		# First line up with outside Gatehouse entrance, then drive straight through!
		if pos.y < GATE_Y_MIN or pos.y > GATE_Y_MAX:
			return Vector2(maxf(pos.x, GATE_OUT_POS.x), clampf(pos.y, GATE_Y_MIN + 14.0, GATE_Y_MAX - 14.0)) if pos.x < GATE_OUT_POS.x + 10.0 else GATE_OUT_POS
		return GATE_IN_POS
	elif not on_inside and not on_outside:
		# Currently inside the Gatehouse tunnel! Exit cleanly on destination side!
		if dest_outside:
			return Vector2(GATE_OUT_POS.x, clampf(pos.y, GATE_Y_MIN + 10.0, GATE_Y_MAX - 10.0))
		elif dest_inside:
			return Vector2(GATE_IN_POS.x, clampf(pos.y, GATE_Y_MIN + 10.0, GATE_Y_MAX - 10.0))
	return dest

func reset_haulers_and_wagons() -> void:
	for h in haulers:
		h["state"] = "idle"; h["carry_type"] = ""; h["carry_head"] = ""; h["target"] = null
	for w in corpse_wagons:
		w["state"] = "idle"; w["target"] = null; w["cargo"] = []
		w["pos"] = ABATTOIR_POS + Vector2(randf_range(-36.0, 36.0), randf_range(28.0, 58.0))

func sync(citadel_view: Node2D) -> void:
	# 1. Hauler Thralls
	var desired_h: int = GameState.get_hauler_count()
	while haulers.size() < desired_h:
		haulers.append({
			"pos": STORAGE_POS + Vector2(randf_range(-42.0, 42.0), randf_range(-42.0, 42.0)),
			"state": "idle", "target": null, "carry_type": "", "carry_head": "", "carry_data": {},
			"walk_phase": randf() * TAU, "move_amt": 0.0, "facing": 1.0
		})

	# 2. Specialized Corpse Wagons
	var desired_w: int = GameState.get_corpse_wagon_count()
	while corpse_wagons.size() < desired_w:
		corpse_wagons.append({
			"pos": ABATTOIR_POS + Vector2(randf_range(-36.0, 36.0), randf_range(28.0, 58.0)),
			"state": "idle", "target": null, "cargo": [],
			"facing": 1.0, "wheel_rot": 0.0, "walk_phase": randf() * TAU, "move_amt": 0.0
		})

	# 3. Idle Pen Captives
	var pen_rect: Rect2 = Rect2(90, 666, 212, 200)
	if citadel_view != null and citadel_view.has_method("get_pen_world_rect"):
		pen_rect = citadel_view.call("get_pen_world_rect")

	var old_pen: Dictionary = {}
	for pc in pen_captives: old_pen[str(pc["uid"])] = pc
	var new_pen: Array[Dictionary] = []
	for fid in GameData.FACTIONS.keys():
		var idle_n: int = GameState.get_idle_slaves(str(fid))
		for i in range(idle_n):
			if new_pen.size() >= 18: break
			var uid: String = "pen_%s_%d" % [str(fid), i]
			if old_pen.has(uid): new_pen.append(old_pen[uid])
			else:
				var sx: float = randf_range(pen_rect.position.x, pen_rect.end.x)
				var sy: float = randf_range(pen_rect.position.y, pen_rect.end.y)
				new_pen.append({
					"uid": uid, "faction": str(fid), "pos": Vector2(sx, sy), "target_pos": Vector2(sx, sy),
					"wait_t": randf_range(0.5, 3.0), "walk_phase": randf() * TAU, "move_amt": 0.0, "facing": 1.0 if randf() < 0.5 else -1.0
				})
	pen_captives = new_pen

	# 4. Assigned Fortress Workers
	var old_wk: Dictionary = {}
	for w in fortress_workers: old_wk[str(w["uid"])] = w
	var new_wk: Array[Dictionary] = []
	for bid in GameState.workplace_assignments.keys():
		if str(bid) == "abattoir": continue
		if not GameData.BUILDINGS.has(bid) or not bool(GameState.buildings_built.get(bid, false)): continue
		var assigned: Dictionary = GameState.workplace_assignments[bid]
		for fid in assigned.keys():
			var cnt: int = int(assigned[fid])
			for i in range(cnt):
				if new_wk.size() >= 30: break
				var uid: String = "wk_%s_%s_%d" % [str(bid), str(fid), i]
				if old_wk.has(uid): new_wk.append(old_wk[uid])
				else:
					var btile: Vector2i = GameData.BUILDINGS[bid]["tile"]
					var bpos: Vector2 = Vector2(btile.x * TILE_SIZE + 32.0, btile.y * TILE_SIZE + 44.0)
					var w_obj: Dictionary = {
						"uid": uid, "bid": str(bid), "faction": str(fid),
						"pos": bpos + Vector2(randf_range(-20.0, 20.0), randf_range(-16.0, 16.0)),
						"state": "to_work", "work_pos": bpos, "node_idx": 0,
						"work_timer": 0.0, "swing_cd": 0.0, "atk_anim": 0.0,
						"carry_type": "", "walk_phase": randf() * TAU, "move_amt": 0.0, "facing": 1.0
					}
					_assign_work_spot(w_obj, citadel_view)
					new_wk.append(w_obj)
	fortress_workers = new_wk
	_sync_abattoir_butcher(citadel_view)

func _sync_abattoir_butcher(citadel_view: Node2D) -> void:
	if not bool(GameState.buildings_built.get("abattoir", false)):
		abattoir_butcher = {}
		return
	if abattoir_butcher.is_empty():
		var slabs: Array = citadel_view.ABATTOIR_SLABS if citadel_view != null else [Vector2(624, 170)]
		abattoir_butcher = {
			"uid": "abattoir_butcher", "bid": "abattoir", "faction": "dark_elf",
			"pos": Vector2(624.0, 178.0), "state": "working",
			"work_pos": Vector2(624.0, 178.0), "node_idx": 1,
			"work_timer": 2.6, "swing_cd": 0.4, "atk_anim": 0.0,
			"carry_type": "", "walk_phase": 0.0, "move_amt": 0.0, "facing": -1.0,
			"slabs": slabs
		}

func _update_abattoir_butcher(dt: float, vfx: VfxGore) -> void:
	if abattoir_butcher.is_empty(): return
	var b: Dictionary = abattoir_butcher
	b["atk_anim"] = maxf(0.0, float(b["atk_anim"]) - dt * 2.4)
	var has_corpses: bool = float(GameState.resources.get("corpses", 0.0)) > 0.0
	var st: String = str(b["state"])
	var p: Vector2 = b["pos"]
	if st == "working":
		b["move_amt"] = lerpf(float(b["move_amt"]), 0.0, minf(1.0, dt * 10.0))
		if not has_corpses:
			return
		b["work_timer"] = float(b["work_timer"]) - dt
		b["swing_cd"] = float(b["swing_cd"]) - dt
		if float(b["swing_cd"]) <= 0.0:
			b["swing_cd"] = 0.78
			b["atk_anim"] = 1.0
			vfx.spawn_work_burst(p + Vector2(float(b["facing"]) * 24.0, -28.0), Color("#dc2626"), 8)
		if float(b["work_timer"]) <= 0.0:
			b["carry_type"] = "meat"
			b["state"] = "to_storage"
	elif st == "to_storage":
		if p.distance_to(STORAGE_POS) < 36.0:
			vfx.spawn_work_burst(STORAGE_POS + Vector2(0, -14), Color("#f87171"), 5)
			b["carry_type"] = ""
			b["state"] = "to_work"
		else:
			var dir: Vector2 = (STORAGE_POS - p).normalized()
			p += dir * 74.0 * dt
			b["pos"] = p
			b["facing"] = 1.0 if dir.x >= -0.05 else -1.0
			b["walk_phase"] = float(b["walk_phase"]) + 74.0 * dt * 0.16
			b["move_amt"] = lerpf(float(b["move_amt"]), 0.9, minf(1.0, dt * 10.0))
	elif st == "to_work":
		var wp: Vector2 = b["work_pos"]
		if p.distance_to(wp) < 14.0:
			b["state"] = "working"
			b["work_timer"] = 2.6
			b["swing_cd"] = 0.25
			b["facing"] = -1.0
			b["move_amt"] = 0.0
		else:
			var dir2: Vector2 = (wp - p).normalized()
			p += dir2 * 78.0 * dt
			b["pos"] = p
			b["facing"] = 1.0 if dir2.x >= -0.05 else -1.0
			b["walk_phase"] = float(b["walk_phase"]) + 78.0 * dt * 0.16
			b["move_amt"] = lerpf(float(b["move_amt"]), 0.95, minf(1.0, dt * 10.0))

func _assign_work_spot(w: Dictionary, citadel_view: Node2D) -> void:
	var bid: String = str(w["bid"])
	if bid == "lumber":
		var trees: Array = citadel_view.GROVE_TREES if citadel_view != null else [Vector2(180, 140)]
		var idx: int = randi() % trees.size(); w["node_idx"] = idx
		w["work_pos"] = trees[idx] + Vector2(28.0 if randf() < 0.5 else -28.0, randf_range(6.0, 18.0))
	elif bid == "quarry":
		var rocks: Array = citadel_view.QUARRY_ROCKS if citadel_view != null else [Vector2(180, 1060)]
		var idx2: int = randi() % rocks.size(); w["node_idx"] = idx2
		w["work_pos"] = rocks[idx2] + Vector2(28.0 if randf() < 0.5 else -28.0, randf_range(4.0, 16.0))
	elif bid == "abattoir":
		var slabs: Array = citadel_view.ABATTOIR_SLABS if citadel_view != null else [Vector2(624, 170)]
		var idx3: int = randi() % slabs.size(); w["node_idx"] = idx3
		w["work_pos"] = slabs[idx3] + Vector2(randf_range(-18.0, 18.0), randf_range(12.0, 22.0))
	else:
		var btile: Vector2i = GameData.BUILDINGS[bid]["tile"]
		w["work_pos"] = Vector2(btile.x * TILE_SIZE + 32.0 + randf_range(-24.0, 24.0), btile.y * TILE_SIZE + 56.0 + randf_range(-10.0, 14.0))

func _worker_carry_kind(bid: String) -> String:
	if bid == "lumber": return "log"
	if bid == "quarry": return "ore"
	if bid == "abattoir": return "meat"
	if bid == "foundry": return "alloy"
	if bid == "soul": return "soul"
	return "gold"

func worker_tool_part(bid: String) -> String:
	if bid == "lumber": return "wpn_woodaxe"
	if bid == "quarry": return "wpn_pickaxe"
	if bid == "abattoir": return "wpn_cleaver"
	if bid == "foundry": return "wpn_warhammer"
	if bid == "soul": return "wpn_staff_t1"
	return ""

func update_citadel_workers(dt: float, citadel_view: Node2D, citadel_fx: Node2D, vfx: VfxGore) -> void:
	var pen_rect: Rect2 = Rect2(90, 666, 212, 200)
	if citadel_view != null and citadel_view.has_method("get_pen_world_rect"):
		pen_rect = citadel_view.call("get_pen_world_rect")

	for pc in pen_captives:
		var p: Vector2 = pc["pos"]; var tgt: Vector2 = pc["target_pos"]
		if p.distance_to(tgt) < 8.0:
			pc["move_amt"] = lerpf(float(pc["move_amt"]), 0.0, minf(1.0, dt * 8.0))
			pc["wait_t"] = float(pc["wait_t"]) - dt
			if float(pc["wait_t"]) <= 0.0:
				pc["wait_t"] = randf_range(1.4, 4.0)
				pc["target_pos"] = Vector2(randf_range(pen_rect.position.x, pen_rect.end.x), randf_range(pen_rect.position.y, pen_rect.end.y))
		else:
			var d: Vector2 = (tgt - p).normalized(); p += d * 36.0 * dt; pc["pos"] = p
			pc["facing"] = 1.0 if d.x >= -0.05 else -1.0
			pc["walk_phase"] = float(pc["walk_phase"]) + 36.0 * dt * 0.19
			pc["move_amt"] = lerpf(float(pc["move_amt"]), 0.75, minf(1.0, dt * 10.0))

	var wk_spd: float = 84.0
	var has_corpses: bool = float(GameState.resources.get("corpses", 0.0)) >= 0.5
	for w in fortress_workers:
		w["atk_anim"] = maxf(0.0, float(w["atk_anim"]) - dt * 2.8)
		var st: String = str(w["state"]); var p: Vector2 = w["pos"]; var bid: String = str(w["bid"])

		if st == "to_work":
			var wp: Vector2 = w["work_pos"]
			if p.distance_to(wp) < 12.0:
				w["state"] = "working"; w["work_timer"] = randf_range(2.4, 3.8); w["swing_cd"] = 0.25; w["move_amt"] = 0.0
				if bid == "lumber" and citadel_view != null:
					var tp: Vector2 = citadel_view.GROVE_TREES[int(w["node_idx"])]; w["facing"] = 1.0 if tp.x >= p.x else -1.0
				elif bid == "quarry" and citadel_view != null:
					var rp: Vector2 = citadel_view.QUARRY_ROCKS[int(w["node_idx"])]; w["facing"] = 1.0 if rp.x >= p.x else -1.0
			else:
				var dir: Vector2 = (wp - p).normalized(); p += dir * wk_spd * dt; w["pos"] = p
				w["facing"] = 1.0 if dir.x >= -0.05 else -1.0
				w["walk_phase"] = float(w["walk_phase"]) + wk_spd * dt * 0.18
				w["move_amt"] = lerpf(float(w["move_amt"]), 1.0, minf(1.0, dt * 10.0))
		elif st == "working":
			w["move_amt"] = lerpf(float(w["move_amt"]), 0.0, minf(1.0, dt * 10.0))
			# Abattoir butchers pause cleanly at the slab when Corpse Larder is empty!
			if bid == "abattoir" and not has_corpses:
				continue
			w["work_timer"] = float(w["work_timer"]) - dt; w["swing_cd"] = float(w["swing_cd"]) - dt
			if float(w["swing_cd"]) <= 0.0:
				w["swing_cd"] = 0.72; w["atk_anim"] = 1.0
				var fx_p: Vector2 = p + Vector2(float(w["facing"]) * 20.0, -24.0)
				if bid == "lumber":
					if citadel_fx != null: citadel_fx.call("trigger_tree_shake", int(w["node_idx"]))
					vfx.spawn_work_burst(fx_p, Color("#b45309"), 5)
				elif bid == "quarry": vfx.spawn_work_burst(fx_p, Color("#fde047"), 5)
				elif bid == "abattoir": vfx.spawn_work_burst(fx_p, Color("#dc2626"), 6)
				elif bid == "foundry": vfx.spawn_work_burst(fx_p, Color("#f97316"), 5)
				elif bid == "soul": vfx.spawn_work_burst(fx_p, Color("#c084fc"), 5)
			if float(w["work_timer"]) <= 0.0:
				w["carry_type"] = _worker_carry_kind(bid); w["state"] = "to_storage"
		elif st == "to_storage":
			var sp: Vector2 = STORAGE_POS + Vector2(randf_range(-18.0, 18.0), randf_range(-16.0, 16.0))
			if p.distance_to(STORAGE_POS) < 34.0:
				var ck: String = str(w["carry_type"])
				var pop_c: Color = Color("#d97706") if ck == "log" else (Color("#cbd5e1") if ck == "ore" else (Color("#f87171") if ck == "meat" else Color("#38bdf8")))
				vfx.spawn_work_burst(STORAGE_POS + Vector2(0, -14), pop_c, 4)
				w["carry_type"] = ""; _assign_work_spot(w, citadel_view); w["state"] = "to_work"
			else:
				var dir2: Vector2 = (sp - p).normalized(); p += dir2 * (wk_spd * 0.86) * dt; w["pos"] = p
				w["facing"] = 1.0 if dir2.x >= -0.05 else -1.0
				w["walk_phase"] = float(w["walk_phase"]) + wk_spd * 0.86 * dt * 0.18
				w["move_amt"] = lerpf(float(w["move_amt"]), 0.9, minf(1.0, dt * 10.0))

func update_corpse_wagons(dt: float, vfx: VfxGore, on_corpses_delivered: Callable, obstacles: Array = []) -> void:
	var spd: float = GameState.get_corpse_wagon_speed()
	var cap: int = GameState.get_corpse_wagon_capacity()

	for w in corpse_wagons:
		var st: String = str(w["state"]); var wpos: Vector2 = w["pos"]; var prev_p: Vector2 = wpos
		var cargo: Array = w["cargo"]

		if st == "idle":
			var found = vfx.find_nearest_unclaimed_corpse(wpos)
			if found != null:
				found["claimed"] = true; w["target"] = found; w["state"] = "collecting"
			elif cargo.size() > 0:
				w["state"] = "returning"
			elif wpos.distance_to(ABATTOIR_POS + Vector2(0, 44)) > 64.0:
				var wp_home: Vector2 = compute_waypoint(wpos, ABATTOIR_POS + Vector2(0, 44))
				var d_h: Vector2 = (wp_home - wpos).normalized()
				if wpos.x > WALL_RIGHT_X + 12.0: d_h = BattlefieldGen.steer_around_obstacles(wpos, d_h, 24.0, obstacles)
				wpos += d_h * spd * 0.65 * dt
		elif st == "collecting":
			var tgt = w["target"]
			if tgt == null or not vfx.corpses.has(tgt):
				w["target"] = null
				if cargo.size() >= cap: w["state"] = "returning"
				else:
					var next_c = vfx.find_nearest_unclaimed_corpse(wpos)
					if next_c != null: next_c["claimed"] = true; w["target"] = next_c
					elif cargo.size() > 0: w["state"] = "returning"
					else: w["state"] = "idle"
				continue
			var tpos: Vector2 = tgt["pos"]
			if wpos.distance_to(tpos) < 28.0:
				cargo.append({"head_part": str(tgt["head_part"]), "faction": str(tgt["faction"])})
				vfx.corpses.erase(tgt); w["target"] = null
				vfx.spawn_work_burst(wpos + Vector2(0, -16), Color("#991b1b"), 4)
				if cargo.size() >= cap: w["state"] = "returning"
				else:
					var more = vfx.find_nearest_unclaimed_corpse(wpos)
					if more != null: more["claimed"] = true; w["target"] = more
					else: w["state"] = "returning"
			else:
				var wp_t: Vector2 = compute_waypoint(wpos, tpos)
				var d_t: Vector2 = (wp_t - wpos).normalized()
				if wpos.x > WALL_RIGHT_X + 12.0: d_t = BattlefieldGen.steer_around_obstacles(wpos, d_t, 24.0, obstacles)
				wpos += d_t * spd * dt
		elif st == "returning":
			if wpos.distance_to(ABATTOIR_POS) < 38.0:
				var cnt: int = cargo.size()
				if cnt > 0:
					var flesh_gained: float = GameState.deliver_corpses_from_wagon(cnt)
					if on_corpses_delivered.is_valid(): on_corpses_delivered.call(cnt)
					vfx.spawn_work_burst(ABATTOIR_POS + Vector2(0, -14), Color("#dc2626"), 10)
					vfx.spawn_text(ABATTOIR_POS + Vector2(0, -34), "+%d FLESH (%d CORPSES)" % [int(round(flesh_gained)), cnt], Color("#f87171"), true)
					cargo.clear()
				w["state"] = "idle"
			else:
				var wp_r: Vector2 = compute_waypoint(wpos, ABATTOIR_POS)
				var d_r: Vector2 = (wp_r - wpos).normalized()
				if wpos.x > WALL_RIGHT_X + 12.0: d_r = BattlefieldGen.steer_around_obstacles(wpos, d_r, 24.0, obstacles)
				wpos += d_r * (spd * 0.92) * dt

		if wpos.x > WALL_RIGHT_X + 16.0: wpos = BattlefieldGen.resolve_obstacle_overlap(wpos, 22.0, obstacles)
		w["pos"] = wpos
		var moved: float = prev_p.distance_to(wpos)
		if moved > 0.15:
			var dx: float = wpos.x - prev_p.x
			if absf(dx) > 0.1: w["facing"] = 1.0 if dx >= 0.0 else -1.0
			w["wheel_rot"] = float(w["wheel_rot"]) + moved * 0.11 * float(w["facing"])
			w["walk_phase"] = float(w["walk_phase"]) + moved * 0.18
			w["move_amt"] = lerpf(float(w["move_amt"]), 1.0, minf(1.0, dt * 10.0))
		else:
			w["move_amt"] = lerpf(float(w["move_amt"]), 0.0, minf(1.0, dt * 10.0))

func update_haulers(dt: float, gear_drops: Array[Dictionary], downed_captives: Array[Dictionary], loot_crates: Array[Dictionary], vfx: VfxGore, on_gear_cb: Callable, on_captive_cb: Callable, on_crate_cb: Callable, obstacles: Array = []) -> void:
	var h_speed: float = GameState.get_hauler_speed()
	var prosp: int = GameState.get_upgrade_level("w_prospect")
	for h in haulers:
		var st: String = str(h["state"]); var hpos: Vector2 = h["pos"]; var prev_p: Vector2 = hpos
		if st == "idle":
			var found_gear = null
			for gd in gear_drops:
				if not bool(gd["claimed"]): found_gear = gd; break
			if found_gear != null:
				found_gear["claimed"] = true; h["target"] = found_gear; h["carry_type"] = "gear"; h["state"] = "fetching"; continue
			var found_cap = null
			for c in downed_captives:
				if not bool(c["claimed"]): found_cap = c; break
			if found_cap != null:
				found_cap["claimed"] = true; h["target"] = found_cap; h["carry_type"] = "captive"; h["state"] = "fetching"; continue
			var found_gilded = null
			for cr in loot_crates:
				if not bool(cr["claimed"]) and bool(cr.get("is_gilded", false)): found_gilded = cr; break
			if found_gilded != null:
				found_gilded["claimed"] = true; h["target"] = found_gilded; h["carry_type"] = "gilded"; h["state"] = "fetching"; continue
			var found_crate = null
			for cr in loot_crates:
				if not bool(cr["claimed"]): found_crate = cr; break
			if found_crate != null:
				found_crate["claimed"] = true; h["target"] = found_crate; h["carry_type"] = "crate"; h["state"] = "fetching"; continue
			if hpos.distance_to(STORAGE_POS) > 64.0:
				var wp_h: Vector2 = compute_waypoint(hpos, STORAGE_POS)
				var dh_v: Vector2 = (wp_h - hpos).normalized()
				if hpos.x > WALL_RIGHT_X + 12.0: dh_v = BattlefieldGen.steer_around_obstacles(hpos, dh_v, 14.0, obstacles)
				hpos += dh_v * h_speed * 0.65 * dt
		elif st == "fetching":
			var tgt = h["target"]; var ctype: String = str(h["carry_type"])
			var still_exists: bool = gear_drops.has(tgt) if ctype == "gear" else (downed_captives.has(tgt) if ctype == "captive" else loot_crates.has(tgt))
			if not still_exists: h["state"] = "idle"; h["target"] = null; continue
			var tpos: Vector2 = tgt["pos"]
			if hpos.distance_to(tpos) < 18.0:
				h["carry_data"] = tgt.duplicate()
				if ctype == "gear": h["carry_head"] = ""; gear_drops.erase(tgt)
				elif ctype == "captive": h["carry_head"] = str(tgt.get("head_part", "head_humans_t1")); downed_captives.erase(tgt)
				else: h["carry_head"] = ""; loot_crates.erase(tgt)
				h["target"] = null; h["state"] = "returning"
			else:
				var wp_f: Vector2 = compute_waypoint(hpos, tpos)
				var df_v: Vector2 = (wp_f - hpos).normalized()
				if hpos.x > WALL_RIGHT_X + 12.0: df_v = BattlefieldGen.steer_around_obstacles(hpos, df_v, 14.0, obstacles)
				hpos += df_v * h_speed * dt
		elif st == "returning":
			var dest: Vector2 = PEN_DROP_POS if str(h["carry_type"]) == "captive" else STORAGE_POS
			if hpos.distance_to(dest) < 34.0:
				var cdata: Dictionary = h["carry_data"]; var ctype2: String = str(h["carry_type"])
				if ctype2 == "gear":
					if on_gear_cb.is_valid(): on_gear_cb.call(cdata)
				elif ctype2 == "captive":
					var fid: String = str(cdata["faction"]); var tier: int = int(cdata.get("tier", 1))
					var added: bool = GameState.add_captive(fid, 1)
					if on_captive_cb.is_valid(): on_captive_cb.call()
					vfx.spawn_text(dest + Vector2(0, -34), "+1 CAPTIVE" if added else "SOLD OVERFLOW", Color("#c084fc") if added else Color("#fbbf24"), false)
					if tier > 1: GameState.resources["gold"] = float(GameState.resources["gold"]) + float(tier * 12)
				else:
					var rk: String = str(cdata["res"]); var amt: float = float(cdata["amt"]); var st_cnt: int = int(cdata.get("stack", 1))
					GameState.resources[rk] = float(GameState.resources.get(rk, 0.0)) + amt
					if on_crate_cb.is_valid(): on_crate_cb.call(st_cnt)
					if bool(cdata.get("is_gilded", false)):
						var b_map: Dictionary = cdata.get("bonus_bundle", {})
						for bk in b_map.keys():
							GameState.resources[bk] = float(GameState.resources.get(bk, 0.0)) + float(b_map[bk])
						AudioManager.play("loot", -8.0, 0.06, 0.08)
						vfx.spawn_text(dest + Vector2(0, -40), "+GILDED CHEST! (+%s %s)" % [GameData.fmt_num(amt), rk.to_upper()], Color("#fbbf24"), true)
					else:
						if prosp > 0:
							GameState.resources["iron"] = float(GameState.resources["iron"]) + float(prosp * 2 * st_cnt)
							GameState.resources["aluminum"] = float(GameState.resources["aluminum"]) + float(prosp * st_cnt)
							GameState.resources["crystals"] = float(GameState.resources["crystals"]) + float(prosp * st_cnt) * 0.5
						vfx.spawn_text(dest + Vector2(0, -34), "+%s %s" % [GameData.fmt_num(amt), rk.to_upper()], Color("#4ade80"), false)
					GameState.state_changed.emit()
				h["carry_type"] = ""; h["carry_head"] = ""; h["carry_data"] = {}; h["state"] = "idle"
			else:
				var wp_ret: Vector2 = compute_waypoint(hpos, dest)
				var dr_v: Vector2 = (wp_ret - hpos).normalized()
				if hpos.x > WALL_RIGHT_X + 12.0: dr_v = BattlefieldGen.steer_around_obstacles(hpos, dr_v, 14.0, obstacles)
				hpos += dr_v * h_speed * 0.9 * dt
		if hpos.x > WALL_RIGHT_X + 16.0: hpos = BattlefieldGen.resolve_obstacle_overlap(hpos, 12.0, obstacles)
		h["pos"] = hpos
		var moved: float = prev_p.distance_to(hpos)
		if moved > 0.15:
			h["facing"] = 1.0 if (hpos.x - prev_p.x) >= -0.05 else -1.0
			h["walk_phase"] = float(h["walk_phase"]) + moved * 0.18
			h["move_amt"] = lerpf(float(h["move_amt"]), 1.0, minf(1.0, dt * 12.0))
		else:
			h["move_amt"] = lerpf(float(h["move_amt"]), 0.0, minf(1.0, dt * 12.0))

func draw_corpse_wagon(canvas: CanvasItem, w: Dictionary, global_time: float) -> void:
	var pos: Vector2 = w["pos"]; var facing: float = float(w["facing"])
	var wrot: float = float(w["wheel_rot"]); var cargo: Array = w["cargo"]
	var cap: int = GameState.get_corpse_wagon_capacity()
	var font: Font = ThemeDB.fallback_font

	canvas.draw_set_transform(pos + Vector2(0.0, 4.0), 0.0, Vector2(1.0, 0.32))
	canvas.draw_circle(Vector2.ZERO, 44.0, Color(0.02, 0.01, 0.05, 0.56))
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	var puller_pos: Vector2 = pos + Vector2(facing * 48.0, 2.0)
	UnitRenderer.draw_humanoid(canvas, puller_pos, {
		"facing": facing, "scale": 0.74, "walk_phase": float(w["walk_phase"]),
		"move_amt": float(w["move_amt"]), "idle_t": global_time,
		"weapon_type": "hauler", "carry_type": "", "head_part": "head_hauler",
		"torso_part": "torso_hauler", "wpn_part": "",
		"armor_c": "#44403c", "armor_hi": "#78716c", "armor_dk": "#1c1917", "trim_c": "#a8a29e"
	})

	var vis_pile: int = mini(cargo.size(), 10)
	for ci in range(vis_pile):
		var c_item: Dictionary = cargo[ci]
		var col_x: float = (-20.0 + float(ci % 4) * 12.0) * facing
		var row_y: float = -22.0 - floor(float(ci) / 4.0) * 9.0
		canvas.draw_circle(pos + Vector2(col_x, row_y), 7.5, Color("#475569"))
		canvas.draw_circle(pos + Vector2(col_x + 2.0, row_y - 1.0), 3.8, Color("#991b1b"))
		var chtex: Texture2D = SpriteBank.get_part(str(c_item["head_part"]))
		canvas.draw_set_transform(pos + Vector2(col_x + 4.0 * facing, row_y - 3.0), float(ci) * 0.7, Vector2(0.24, 0.24))
		canvas.draw_texture(chtex, -chtex.get_size() * 0.5, Color(0.84, 0.76, 0.78, 1.0))
		canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	var is_dread: bool = GameState.has_dreadnought_wagons()
	var wtex: Texture2D = SpriteBank.get_tex("corpse_wagon_t2" if is_dread else "corpse_wagon")
	var w_sc: float = 0.94 if is_dread else 0.85
	canvas.draw_set_transform(pos + Vector2(0.0, -25.0), 0.0, Vector2(facing * w_sc, w_sc))
	canvas.draw_texture(wtex, -wtex.get_size() * 0.5)
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	for wx in [-24.0, 18.0]:
		var wp: Vector2 = pos + Vector2(wx * facing, -4.0)
		canvas.draw_circle(wp, 11.0 if is_dread else 10.5, Color("#1c0a24") if is_dread else Color("#261409"))
		canvas.draw_arc(wp, 11.0 if is_dread else 10.5, 0.0, TAU, 16, Color("#f43f8e") if is_dread else Color("#64748b"), 3.2 if is_dread else 2.8)
		for sp_i in range(4):
			var sa: float = wrot + float(sp_i) * (PI * 0.5)
			canvas.draw_line(wp - Vector2(cos(sa), sin(sa)) * 9.0, wp + Vector2(cos(sa), sin(sa)) * 9.0, Color("#78350f"), 2.0)
		canvas.draw_circle(wp, 3.0, Color("#cbd5e1"))

	var badge: String = "%d/%d" % [cargo.size(), cap]
	canvas.draw_rect(Rect2(pos + Vector2(-18, -56), Vector2(36, 14)), Color(0.06, 0.04, 0.10, 0.86))
	canvas.draw_string(font, pos + Vector2(-18, -45), badge, HORIZONTAL_ALIGNMENT_CENTER, 36, 10, Color("#f87171") if cargo.size() >= cap else Color("#e2e8f0"))
