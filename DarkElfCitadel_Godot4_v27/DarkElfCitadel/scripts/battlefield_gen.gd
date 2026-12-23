class_name BattlefieldGen
extends RefCounted

const TILE_SIZE := 64.0
const GATE_EXIT := Vector2(17.0 * 64.0, 10.0 * 64.0)

static func _biome_prop_palettes(fid: String) -> Dictionary:
	if fid == "humans":
		return {
			"trees": ["prop_oak", "prop_pine", "tree_sylvan"],
			"rocks": ["prop_boulder_a", "prop_ruin_pillar", "prop_stump"],
			"clutter": ["prop_bush", "prop_barricade", "prop_bones_pile", "prop_crates_pile"],
			"patch_col": Color(0.24, 0.36, 0.19, 0.45),
			"road_col": Color(0.24, 0.19, 0.14, 0.65)
		}
	elif fid == "halflings":
		return {
			"trees": ["prop_oak", "tree_sylvan", "prop_pine"],
			"rocks": ["prop_boulder_a", "prop_stump", "prop_bush"],
			"clutter": ["prop_bush", "prop_crates_pile", "prop_barricade"],
			"patch_col": Color(0.30, 0.45, 0.21, 0.48),
			"road_col": Color(0.28, 0.22, 0.15, 0.65)
		}
	elif fid == "orcs":
		return {
			"trees": ["prop_dead_tree", "prop_boulder_b"],
			"rocks": ["prop_boulder_b", "prop_boulder_a", "prop_ruin_pillar"],
			"clutter": ["prop_bones_pile", "prop_barricade", "prop_crates_pile", "prop_stump"],
			"patch_col": Color(0.32, 0.16, 0.11, 0.50),
			"road_col": Color(0.22, 0.13, 0.10, 0.68)
		}
	elif fid == "elves":
		return {
			"trees": ["tree_sylvan", "prop_pine", "prop_oak", "prop_mushroom_giant"],
			"rocks": ["prop_ruin_pillar", "prop_crystal_cluster", "prop_boulder_a"],
			"clutter": ["prop_bush", "prop_stump", "prop_ruin_pillar"],
			"patch_col": Color(0.14, 0.34, 0.26, 0.46),
			"road_col": Color(0.20, 0.24, 0.22, 0.60)
		}
	elif fid == "dwarves":
		return {
			"trees": ["prop_pine", "prop_boulder_b"],
			"rocks": ["prop_boulder_b", "prop_boulder_a", "prop_ruin_pillar"],
			"clutter": ["prop_barricade", "prop_crates_pile", "prop_stump", "prop_bones_pile"],
			"patch_col": Color(0.58, 0.66, 0.76, 0.28),
			"road_col": Color(0.20, 0.22, 0.28, 0.68)
		}
	elif fid == "lizards":
		return {
			"trees": ["prop_swamp_tree", "tree_dark", "prop_mushroom_giant"],
			"rocks": ["prop_ruin_pillar", "prop_boulder_a", "prop_stump"],
			"clutter": ["prop_bush", "prop_bones_pile", "prop_barricade"],
			"patch_col": Color(0.08, 0.26, 0.22, 0.62),
			"road_col": Color(0.16, 0.20, 0.15, 0.62)
		}
	elif fid == "dungeon":
		return {
			"trees": ["prop_mushroom_giant", "prop_crystal_cluster", "prop_dead_tree"],
			"rocks": ["prop_crystal_cluster", "prop_boulder_b", "prop_ruin_pillar"],
			"clutter": ["prop_bones_pile", "prop_ruin_pillar", "prop_barricade"],
			"patch_col": Color(0.24, 0.12, 0.38, 0.45),
			"road_col": Color(0.14, 0.10, 0.20, 0.68)
		}
	return {
		"trees": ["prop_dead_tree", "prop_lava_vent", "prop_boulder_b"],
		"rocks": ["prop_lava_vent", "prop_boulder_b", "prop_ruin_pillar"],
		"clutter": ["prop_bones_pile", "prop_barricade", "prop_lava_vent"],
		"patch_col": Color(0.65, 0.18, 0.08, 0.45),
		"road_col": Color(0.15, 0.08, 0.09, 0.70)
	}

static func _prop_obstacle_radius(tex_k: String, sz: Vector2) -> float:
	if tex_k == "prop_bush" or tex_k == "prop_bones_pile" or tex_k == "prop_stump" or tex_k == "prop_crates_pile":
		return 0.0
	if tex_k == "prop_boulder_a" or tex_k == "prop_boulder_b" or tex_k == "prop_lava_vent" or tex_k == "prop_crystal_cluster":
		return maxf(18.0, sz.x * 0.34)
	if tex_k == "prop_ruin_pillar" or tex_k == "prop_well" or tex_k == "prop_barricade":
		return maxf(17.0, sz.x * 0.32)
	return 15.0

static func generate(fid: String, seed_val: int) -> Dictionary:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_val
	var pal: Dictionary = _biome_prop_palettes(fid)

	var layout: Dictionary = {
		"seed": seed_val,
		"faction": fid,
		"road_col": pal["road_col"],
		"patch_col": pal["patch_col"],
		"road_points": PackedVector2Array(),
		"village_paths": [],
		"ground_patches": [],
		"hq_pos": Vector2(40 * TILE_SIZE, 9.5 * TILE_SIZE),
		"spawn_points": [],
		"campfires": [],
		"props": [],
		"buildings": [],
		"obstacles": []
	}

	var occupied: Array[Dictionary] = []
	var b_uid: int = 0

	var hq_x: float = rng.randf_range(38.5 * TILE_SIZE, 41.2 * TILE_SIZE)
	var hq_y: float = rng.randf_range(5.2 * TILE_SIZE, 14.8 * TILE_SIZE)
	var hq_pos: Vector2 = Vector2(hq_x, hq_y)
	layout["hq_pos"] = hq_pos

	var mid1_y: float = clampf(lerpf(GATE_EXIT.y, hq_y, 0.35) + rng.randf_range(-165.0, 165.0), 3.0 * TILE_SIZE, 17.0 * TILE_SIZE)
	var mid2_y: float = clampf(lerpf(GATE_EXIT.y, hq_y, 0.70) + rng.randf_range(-165.0, 165.0), 3.0 * TILE_SIZE, 17.0 * TILE_SIZE)
	var ctrl: Array[Vector2] = [
		GATE_EXIT,
		Vector2(23.5 * TILE_SIZE, mid1_y),
		Vector2(30.5 * TILE_SIZE, mid2_y),
		hq_pos + Vector2(-86.0, 26.0)
	]
	var road_pts: PackedVector2Array = PackedVector2Array()
	var segs: int = 18
	for s in range(segs + 1):
		var t: float = float(s) / float(segs)
		var omt: float = 1.0 - t
		var pt: Vector2 = (omt * omt * omt) * ctrl[0] + (3.0 * omt * omt * t) * ctrl[1] + (3.0 * omt * t * t) * ctrl[2] + (t * t * t) * ctrl[3]
		road_pts.append(pt)
	layout["road_points"] = road_pts

	var hq_tex: String = "village_%s_hq" % fid
	var hq_sp: Vector2 = hq_pos + Vector2(-58.0, 28.0)
	layout["buildings"].append({
		"uid": "bld_%d" % b_uid, "kind": "hq", "name": "%s HQ" % str(GameData.FACTIONS[fid]["faction_name"]),
		"pos": hq_pos, "tex": hq_tex, "is_prop": false, "size": Vector2(128, 128), "y_off": -74.0,
		"spawn_pt": hq_sp, "obs_r": 42.0, "base_hp": 520.0, "loot_mult": 9.0, "chest_count": 2,
		"gear_drops": 1, "min_rarity": 2, "hp": 520.0, "max_hp": 520.0, "destroyed": false, "hit_flash": 0.0
	})
	b_uid += 1
	occupied.append({"pos": hq_pos, "r": 94.0})
	layout["obstacles"].append({"pos": hq_pos + Vector2(0.0, -4.0), "r": 42.0, "kind": "building"})
	layout["spawn_points"].append(hq_sp)

	var house_tex: String = "village_%s_house" % fid
	var house_cnt: int = rng.randi_range(5, 8)
	for _h in range(house_cnt):
		for _try in range(28):
			var hx: float = rng.randf_range(34.2 * TILE_SIZE, 42.4 * TILE_SIZE)
			var hy: float = rng.randf_range(2.2 * TILE_SIZE, 18.0 * TILE_SIZE)
			var hp: Vector2 = Vector2(hx, hy)
			if _is_clear(hp, 70.0, occupied, road_pts, 62.0):
				var sc_h: float = rng.randf_range(0.92, 1.08)
				var sp_h: Vector2 = hp + Vector2(-38.0, 22.0)
				layout["buildings"].append({
					"uid": "bld_%d" % b_uid, "kind": "house", "name": "Village House",
					"pos": hp, "tex": house_tex, "is_prop": false, "size": Vector2(88, 88) * sc_h, "y_off": -54.0 * sc_h,
					"spawn_pt": sp_h, "obs_r": 30.0 * sc_h, "base_hp": 190.0, "loot_mult": 4.2, "chest_count": 1,
					"gear_drops": 1 if rng.randf() < 0.08 else 0, "min_rarity": 1,
					"hp": 190.0, "max_hp": 190.0, "destroyed": false, "hit_flash": 0.0
				})
				b_uid += 1
				occupied.append({"pos": hp, "r": 66.0})
				layout["obstacles"].append({"pos": hp + Vector2(0.0, -4.0), "r": 30.0 * sc_h, "kind": "building"})
				layout["spawn_points"].append(sp_h)
				layout["village_paths"].append([hp + Vector2(0, 14), hq_pos + Vector2(-64, 24)])
				break

	var bld_specs: Array[Dictionary] = [
		{"kind": "watchtower", "name": "Lookout Tower", "tex": "prop_watchtower", "size": Vector2(76, 106), "y_off": -86.0, "r": 54.0, "obs_r": 24.0, "base_hp": 260.0, "loot_mult": 5.0, "chests": 1, "gear": 1 if rng.randf() < 0.25 else 0, "min_r": 2, "cnt": rng.randi_range(1, 2)},
		{"kind": "tent", "name": "Supply Tent", "tex": "prop_tent", "size": Vector2(74, 66), "y_off": -44.0, "r": 52.0, "obs_r": 24.0, "base_hp": 140.0, "loot_mult": 3.5, "chests": 1, "gear": 1 if rng.randf() < 0.06 else 0, "min_r": 1, "cnt": rng.randi_range(1, 2)}
	]
	for bs in bld_specs:
		for _c in range(int(bs["cnt"])):
			for _try in range(24):
				var sx: float = rng.randf_range(33.4 * TILE_SIZE, 42.0 * TILE_SIZE)
				var sy: float = rng.randf_range(2.2 * TILE_SIZE, 18.0 * TILE_SIZE)
				var p: Vector2 = Vector2(sx, sy)
				if _is_clear(p, float(bs["r"]), occupied, road_pts, 56.0):
					layout["buildings"].append({
						"uid": "bld_%d" % b_uid, "kind": str(bs["kind"]), "name": str(bs["name"]),
						"pos": p, "tex": str(bs["tex"]), "is_prop": true, "size": bs["size"], "y_off": float(bs["y_off"]),
						"spawn_pt": p + Vector2(-34.0, 20.0), "obs_r": float(bs["obs_r"]),
						"base_hp": float(bs["base_hp"]), "loot_mult": float(bs["loot_mult"]), "chest_count": int(bs["chests"]),
						"gear_drops": int(bs["gear"]), "min_rarity": int(bs["min_r"]),
						"hp": float(bs["base_hp"]), "max_hp": float(bs["base_hp"]), "destroyed": false, "hit_flash": 0.0
					})
					b_uid += 1
					occupied.append({"pos": p, "r": float(bs["r"])})
					layout["obstacles"].append({"pos": p + Vector2(0.0, -4.0), "r": float(bs["obs_r"]), "kind": "building"})
					break

	var static_vprops: Array[Dictionary] = [
		{"tex": "prop_well", "size": Vector2(62, 62), "y_off": -40.0, "r": 46.0, "cnt": 1},
		{"tex": "prop_crates_pile", "size": Vector2(52, 46), "y_off": -30.0, "r": 34.0, "cnt": rng.randi_range(2, 4)},
		{"tex": "prop_barricade", "size": Vector2(62, 48), "y_off": -32.0, "r": 42.0, "cnt": rng.randi_range(2, 4)}
	]
	for sp in static_vprops:
		for _c in range(int(sp["cnt"])):
			for _try in range(24):
				var min_x_s: float = 31.8 * TILE_SIZE if str(sp["tex"]) == "prop_barricade" else 34.0 * TILE_SIZE
				var sx: float = rng.randf_range(min_x_s, 42.0 * TILE_SIZE)
				var sy: float = rng.randf_range(2.2 * TILE_SIZE, 18.0 * TILE_SIZE)
				var p: Vector2 = Vector2(sx, sy)
				if _is_clear(p, float(sp["r"]), occupied, road_pts, 52.0):
					var tk_v: String = str(sp["tex"])
					layout["props"].append({
						"pos": p, "tex": tk_v, "is_prop": true, "size": sp["size"], "y_off": float(sp["y_off"]), "kind": "village_prop"
					})
					var orad_v: float = _prop_obstacle_radius(tk_v, sp["size"])
					if orad_v > 0.0:
						layout["obstacles"].append({"pos": p, "r": orad_v, "kind": "prop"})
					occupied.append({"pos": p, "r": float(sp["r"])})
					break

	var fire_cnt: int = rng.randi_range(2, 3)
	for _f in range(fire_cnt):
		for _try in range(20):
			var fp: Vector2 = hq_pos + Vector2(rng.randf_range(-210.0, 90.0), rng.randf_range(-190.0, 190.0))
			fp.x = clampf(fp.x, 34.5 * TILE_SIZE, 42.2 * TILE_SIZE)
			fp.y = clampf(fp.y, 2.2 * TILE_SIZE, 17.8 * TILE_SIZE)
			if _is_clear(fp, 32.0, occupied, road_pts, 44.0):
				layout["campfires"].append(fp)
				occupied.append({"pos": fp, "r": 28.0})
				break

	var patch_cnt: int = rng.randi_range(5, 8)
	for _gp in range(patch_cnt):
		layout["ground_patches"].append({
			"pos": Vector2(rng.randf_range(19.5 * TILE_SIZE, 38.0 * TILE_SIZE), rng.randf_range(2.0 * TILE_SIZE, 18.0 * TILE_SIZE)),
			"rx": rng.randf_range(75.0, 165.0), "ry": rng.randf_range(44.0, 96.0)
		})

	var tree_list: Array = pal["trees"]
	var rock_list: Array = pal["rocks"]
	var clut_list: Array = pal["clutter"]

	var cluster_cnt: int = rng.randi_range(4, 6)
	for _cl in range(cluster_cnt):
		var cx: float = rng.randf_range(20.5 * TILE_SIZE, 35.0 * TILE_SIZE)
		var cy: float = rng.randf_range(2.0 * TILE_SIZE, 18.0 * TILE_SIZE)
		var center: Vector2 = Vector2(cx, cy)
		if _dist_to_road(center, road_pts) < 100.0:
			cy = 2.6 * TILE_SIZE if cy < 10.0 * TILE_SIZE else 17.4 * TILE_SIZE
			center = Vector2(cx, cy)

		var members: int = rng.randi_range(4, 7)
		for _m in range(members):
			for _try in range(18):
				var mp: Vector2 = center + Vector2(rng.randf_range(-135.0, 135.0), rng.randf_range(-110.0, 110.0))
				mp.x = clampf(mp.x, 20.0 * TILE_SIZE, 35.8 * TILE_SIZE)
				mp.y = clampf(mp.y, 1.5 * TILE_SIZE, 18.7 * TILE_SIZE)
				if _is_clear(mp, 50.0, occupied, road_pts, 74.0):
					var roll_k: float = rng.randf()
					var tex_k: String = ""
					var is_prop_dir: bool = true
					var sz: Vector2 = Vector2(72, 88)
					var y_off: float = -68.0
					if roll_k < 0.50:
						tex_k = str(tree_list[rng.randi() % tree_list.size()])
						is_prop_dir = tex_k.begins_with("prop_")
						var sc_t: float = rng.randf_range(0.84, 1.15)
						sz = Vector2(76, 94) * sc_t
						y_off = -74.0 * sc_t
					elif roll_k < 0.84:
						tex_k = str(rock_list[rng.randi() % rock_list.size()])
						var sc_r: float = rng.randf_range(0.85, 1.18)
						sz = Vector2(58, 58) * sc_r
						y_off = -40.0 * sc_r
					else:
						tex_k = str(clut_list[rng.randi() % clut_list.size()])
						var sc_c: float = rng.randf_range(0.85, 1.12)
						sz = Vector2(48, 44) * sc_c
						y_off = -30.0 * sc_c
					layout["props"].append({
						"pos": mp, "tex": tex_k, "is_prop": is_prop_dir, "size": sz, "y_off": y_off, "kind": "scenery"
					})
					var orad_s: float = _prop_obstacle_radius(tex_k, sz)
					if orad_s > 0.0:
						layout["obstacles"].append({"pos": mp, "r": orad_s, "kind": "terrain"})
					occupied.append({"pos": mp, "r": 46.0})
					break

	var scatter_cnt: int = rng.randi_range(10, 16)
	for _sc in range(scatter_cnt):
		for _try in range(14):
			var sp_p: Vector2 = Vector2(rng.randf_range(20.0 * TILE_SIZE, 36.2 * TILE_SIZE), rng.randf_range(1.6 * TILE_SIZE, 18.6 * TILE_SIZE))
			if _is_clear(sp_p, 40.0, occupied, road_pts, 64.0):
				var tk: String = str(clut_list[rng.randi() % clut_list.size()])
				var sz_c: Vector2 = Vector2(48, 44)
				layout["props"].append({
					"pos": sp_p, "tex": tk, "is_prop": tk.begins_with("prop_"),
					"size": sz_c, "y_off": -28.0, "kind": "clutter"
				})
				var orad_c: float = _prop_obstacle_radius(tk, sz_c)
				if orad_c > 0.0:
					layout["obstacles"].append({"pos": sp_p, "r": orad_c, "kind": "terrain"})
				occupied.append({"pos": sp_p, "r": 34.0})
				break

	layout["props"].sort_custom(func(a, b): return float(a["pos"].y) < float(b["pos"].y))
	return layout

static func steer_around_obstacles(pos: Vector2, desired_dir: Vector2, unit_r: float, obstacles: Array) -> Vector2:
	var steer: Vector2 = desired_dir
	for obs in obstacles:
		var o_pos: Vector2 = obs["pos"]
		var o_r: float = float(obs["r"]) + unit_r
		var to_u: Vector2 = pos - o_pos
		var d_sq: float = to_u.length_squared()
		var feel_r: float = o_r + 22.0
		if d_sq < feel_r * feel_r and d_sq > 0.01:
			var d: float = sqrt(d_sq)
			var nrm: Vector2 = to_u / d
			var weight: float = clampf((feel_r - d) / 22.0, 0.0, 1.0)
			var t1: Vector2 = Vector2(-nrm.y, nrm.x)
			var tang: Vector2 = t1 if t1.dot(desired_dir) >= 0.0 else -t1
			steer += (nrm * 1.15 + tang * 1.35) * weight
	return steer.normalized() if steer.length_squared() > 0.001 else desired_dir

static func resolve_obstacle_overlap(pos: Vector2, unit_r: float, obstacles: Array) -> Vector2:
	var out: Vector2 = pos
	for obs in obstacles:
		var o_pos: Vector2 = obs["pos"]
		var min_d: float = float(obs["r"]) + unit_r
		var diff: Vector2 = out - o_pos
		var d_sq: float = diff.length_squared()
		if d_sq < min_d * min_d:
			if d_sq < 0.01:
				out += Vector2(0.0, min_d)
			else:
				var d: float = sqrt(d_sq)
				out = o_pos + (diff / d) * min_d
	return out

static func _dist_to_road(pt: Vector2, road_pts: PackedVector2Array) -> float:
	var best: float = 99999.0
	for rp in road_pts:
		var d: float = pt.distance_to(rp)
		if d < best: best = d
	return best

static func _is_clear(pt: Vector2, rad: float, occupied: Array[Dictionary], road_pts: PackedVector2Array, road_pad: float) -> bool:
	if _dist_to_road(pt, road_pts) < road_pad:
		return false
	for o in occupied:
		if pt.distance_to(o["pos"]) < (rad + float(o["r"])) * 0.90:
			return false
	return true
