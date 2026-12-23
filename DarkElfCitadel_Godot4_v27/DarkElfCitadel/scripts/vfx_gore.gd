class_name VfxGore
extends RefCounted

var blood_pools: Array[Dictionary] = []
var corpses: Array[Dictionary] = []
var dropped_weapons: Array[Dictionary] = []
var blood_particles: Array[Dictionary] = []
var gore_gibs: Array[Dictionary] = []
var floating_texts: Array[Dictionary] = []
var vfx_rings: Array[Dictionary] = []
var lightning_bolts: Array[Dictionary] = []
var dust_puffs: Array[Dictionary] = []
var work_particles: Array[Dictionary] = []

func clear_battlefield_fx() -> void:
	blood_pools.clear()
	corpses.clear()
	dropped_weapons.clear()
	blood_particles.clear()
	gore_gibs.clear()
	lightning_bolts.clear()
	vfx_rings.clear()
	dust_puffs.clear()

func tier_palette(fid: String, tier: int) -> Dictionary:
	var fdef: Dictionary = GameData.FACTIONS[fid]
	if tier == 1: return {"c": str(fdef["t1_armor"]), "hi": "#a8a29e", "dk": "#272329", "trim": "#d6d3d1", "sh": "", "glow": ""}
	elif tier == 2: return {"c": "#64748b", "hi": "#cbd5e1", "dk": "#334155", "trim": "#e2e8f0", "sh": "shd_steel", "glow": ""}
	elif tier == 3: return {"c": "#b45309", "hi": "#fde047", "dk": "#713f12", "trim": "#fef08a", "sh": "shd_gold", "glow": "#fbbf24"}
	return {"c": "#3b0764", "hi": "#c084fc", "dk": "#1e1b4b", "trim": "#38bdf8", "sh": "shd_runic", "glow": "#e879f9"}

func spawn_blood_spray(pos: Vector2, hit_dir: Vector2, blood_col: Color, count: int, power: float) -> void:
	for _i in range(count):
		if blood_particles.size() > 380: blood_particles.remove_at(0)
		var vdir: Vector2 = hit_dir.rotated(randf_range(-0.75, 0.75))
		var spd: float = randf_range(55.0, 175.0) * power
		blood_particles.append({
			"pos": pos + Vector2(randf_range(-4.0, 4.0), randf_range(-28.0, -14.0)),
			"ground_y": pos.y + randf_range(-6.0, 8.0),
			"vel": Vector2(vdir.x * spd, -randf_range(35.0, 115.0) * power + vdir.y * spd * 0.35),
			"r": randf_range(2.0, 4.4),
			"color": blood_col.lightened(randf_range(0.0, 0.25)),
			"life": randf_range(0.35, 0.75)
		})

func spawn_blood_pool(pos: Vector2, blood_col: Color, max_r: float) -> void:
	if blood_pools.size() > 340: blood_pools.remove_at(0)
	blood_pools.append({
		"pos": pos + Vector2(randf_range(-5.0, 5.0), randf_range(-3.0, 4.0)),
		"r": max_r * 0.35, "target_r": max_r, "color": blood_col,
		"splat_angle": randf() * TAU, "age": 0.0
	})

func spawn_falling_corpse(e: Dictionary, hit_dir: Vector2, is_crit: bool) -> void:
	var pos: Vector2 = e["pos"]; var fid: String = str(e["faction"]); var tier: int = int(e["tier"])
	var fdef: Dictionary = GameData.FACTIONS[fid]
	var bcol: Color = Color(str(fdef.get("blood_c", "#991b1b")))
	var pal: Dictionary = tier_palette(fid, tier)
	spawn_blood_spray(pos, hit_dir, bcol, 15 if is_crit else 8, 1.30 if is_crit else 1.0)
	spawn_blood_pool(pos, bcol, randf_range(14.0, 22.0) if is_crit else randf_range(10.0, 16.0))

	var bstyle: String = str(e.get("body_style", "humanoid"))
	var decapitate: bool = is_crit and (bstyle == "humanoid") and randf() < 0.16
	if decapitate:
		if gore_gibs.size() > 140: gore_gibs.remove_at(0)
		gore_gibs.append({
			"kind": "head", "head_part": str(e["head_part"]),
			"pos": pos + Vector2(0, -36.0), "ground_y": pos.y + randf_range(-6.0, 10.0),
			"vel": Vector2(hit_dir.x * randf_range(90.0, 185.0) + randf_range(-30.0, 30.0), -randf_range(120.0, 200.0)),
			"ang": randf() * TAU, "spin": randf_range(-10.0, 10.0), "bounces": 2,
			"color": Color(str(pal["c"])), "blood_c": bcol, "resting": false
		})
	var gib_cnt: int = randi_range(2, 4) if is_crit else randi_range(1, 2)
	for _g in range(gib_cnt):
		if gore_gibs.size() > 140: gore_gibs.remove_at(0)
		gore_gibs.append({
			"kind": "chunk", "head_part": "", "pos": pos + Vector2(randf_range(-5.0, 5.0), randf_range(-28.0, -14.0)),
			"ground_y": pos.y + randf_range(-8.0, 12.0),
			"vel": Vector2(hit_dir.x * randf_range(50.0, 150.0) + randf_range(-45.0, 45.0), -randf_range(75.0, 165.0)),
			"ang": randf() * TAU, "spin": randf_range(-12.0, 12.0), "bounces": 2,
			"color": bcol.darkened(0.15), "blood_c": bcol, "resting": false
		})

	var wpn_p: String = str(e.get("wpn_part", ""))
	var fall_dir: float = 1.0 if hit_dir.x >= -0.05 else -1.0
	if wpn_p != "":
		if dropped_weapons.size() > 110: dropped_weapons.remove_at(0)
		dropped_weapons.append({
			"wpn_part": wpn_p, "pos": pos + Vector2(0.0, -24.0), "ground_y": pos.y + randf_range(0.0, 8.0),
			"vel": Vector2(fall_dir * randf_range(40.0, 95.0) + randf_range(-20.0, 20.0), -randf_range(55.0, 110.0)),
			"ang": randf() * TAU, "spin": randf_range(-8.0, 8.0), "bounces": 1, "resting": false, "scale": float(e["scale"])
		})
	if corpses.size() > 160: corpses.remove_at(0)
	corpses.append({
		"pos": pos, "faction": fid, "tier": tier, "is_boss": bool(e["is_boss"]),
		"facing": float(e["facing"]), "walk_phase": float(e["walk_phase"]),
		"scale": float(e["scale"]), "body_profile": e.get("body_profile", {}), "wtype": str(e["wtype"]),
		"head_part": str(e["head_part"]), "torso_part": str(e["torso_part"]),
		"wings_part": str(e["wings_part"]), "body_style": bstyle, "is_flier": bool(e["is_flier"]),
		"fall_dir": fall_dir, "fall_prog": 0.0, "claimed": false,
		"slide_vel": Vector2(hit_dir.x * (58.0 if is_crit else 32.0), hit_dir.y * 14.0),
		"impact_done": false, "headless": decapitate, "blood_c": bcol
	})

func find_nearest_unclaimed_corpse(origin: Vector2) -> Variant:
	var best = null
	var best_d: float = 999999.0
	for cp in corpses:
		if float(cp["fall_prog"]) < 0.95 or bool(cp.get("claimed", false)): continue
		var d: float = origin.distance_to(cp["pos"])
		if d < best_d: best_d = d; best = cp
	return best

func spawn_dust(pos: Vector2) -> void:
	if dust_puffs.size() > 80: return
	dust_puffs.append({"pos": pos + Vector2(randf_range(-4.0, 4.0), 1.0), "life": 0.35, "r": randf_range(2.5, 4.8)})

func spawn_text(pos: Vector2, text: String, color: Color, big: bool) -> void:
	floating_texts.append({"pos": pos, "text": text, "color": color, "life": 0.9, "big": big})

func spawn_ring(pos: Vector2, max_r: float, life: float, color: Color, kind: String, angle: float = 0.0) -> void:
	vfx_rings.append({"pos": pos, "max_r": max_r, "life": life, "max_life": life, "color": color, "kind": kind, "angle": angle})

func spawn_lightning(from_p: Vector2, to_p: Vector2, life: float, color: Color) -> void:
	lightning_bolts.append({"from": from_p, "to": to_p, "life": life, "color": color})

func spawn_work_burst(pos: Vector2, col: Color, count: int) -> void:
	for _i in range(count):
		if work_particles.size() > 140: work_particles.remove_at(0)
		work_particles.append({
			"pos": pos, "vel": Vector2(randf_range(-65.0, 65.0), randf_range(-95.0, -25.0)),
			"color": col, "r": randf_range(2.0, 3.6), "life": randf_range(0.28, 0.55)
		})


func spawn_armor_sparks(pos: Vector2, hit_dir: Vector2, count: int) -> void:
	for _i in range(count):
		if work_particles.size() > 160: work_particles.remove_at(0)
		var sd: Vector2 = (-hit_dir).rotated(randf_range(-1.1, 1.1))
		var spd: float = randf_range(95.0, 210.0)
		work_particles.append({
			"pos": pos + Vector2(randf_range(-6.0, 6.0), randf_range(-26.0, -14.0)),
			"vel": sd * spd + Vector2(0.0, -40.0),
			"color": Color("#fef08a") if randf() < 0.6 else Color("#fb923c"),
			"r": randf_range(1.8, 3.0),
			"life": randf_range(0.18, 0.34)
		})

func spawn_building_collapse(pos: Vector2, radius: float) -> void:
	spawn_ring(pos + Vector2(0.0, -24.0), radius * 1.4, 0.55, Color("#f97316"), "blast")
	spawn_ring(pos + Vector2(0.0, -20.0), radius * 0.95, 0.42, Color("#fef08a"), "ring")
	for _i in range(22):
		if work_particles.size() > 180: work_particles.remove_at(0)
		var c: Color = Color("#78716c") if randf() < 0.45 else (Color("#451a03") if randf() < 0.72 else Color("#f97316"))
		work_particles.append({
			"pos": pos + Vector2(randf_range(-22.0, 22.0), randf_range(-40.0, -6.0)),
			"vel": Vector2(randf_range(-165.0, 165.0), randf_range(-220.0, -65.0)),
			"color": c,
			"r": randf_range(3.2, 6.2),
			"life": randf_range(0.55, 1.05)
		})
	for _d in range(6):
		spawn_dust(pos + Vector2(randf_range(-34.0, 34.0), randf_range(-10.0, 10.0)))

func update(dt: float) -> void:
	# 1. Expanding & gradually drying blood pools!
	for bp in blood_pools:
		var r_cur: float = float(bp["r"]); var r_tgt: float = float(bp["target_r"])
		if r_cur < r_tgt: bp["r"] = minf(r_tgt, r_cur + dt * 26.0)
		bp["age"] = minf(40.0, float(bp.get("age", 0.0)) + dt)

	# 2. Natural falling corpses & clattering dropped weapons
	for cp in corpses:
		var fp: float = float(cp["fall_prog"])
		if fp < 1.0:
			fp = minf(1.0, fp + dt * 2.15); cp["fall_prog"] = fp
			var sv: Vector2 = cp["slide_vel"]
			cp["pos"] = cp["pos"] + sv * dt * (1.0 - fp * 0.85)
			if fp >= 0.82 and not bool(cp["impact_done"]):
				cp["impact_done"] = true
				var land_pos: Vector2 = cp["pos"] + Vector2(float(cp["fall_dir"]) * 22.0, 0.0)
				spawn_dust(land_pos); spawn_blood_pool(land_pos, cp["blood_c"], randf_range(12.0, 20.0))
	for dw in dropped_weapons:
		if bool(dw["resting"]): continue
		var vel: Vector2 = dw["vel"]; vel.y += 430.0 * dt
		var p: Vector2 = dw["pos"] + vel * dt
		dw["ang"] = float(dw["ang"]) + float(dw["spin"]) * dt
		if p.y >= float(dw["ground_y"]):
			p.y = float(dw["ground_y"])
			var b: int = int(dw["bounces"])
			if b > 0 and absf(vel.y) > 40.0:
				vel.y = -vel.y * 0.35; vel.x *= 0.55; dw["spin"] = float(dw["spin"]) * 0.5; dw["bounces"] = b - 1
			else: vel = Vector2.ZERO; dw["resting"] = true
		dw["vel"] = vel; dw["pos"] = p

	# 3. Airborne blood droplets & gore gibs
	for i in range(blood_particles.size() - 1, -1, -1):
		var p: Dictionary = blood_particles[i]; p["life"] = float(p["life"]) - dt
		var vel: Vector2 = p["vel"]; vel.y += 420.0 * dt; p["vel"] = vel
		var pos: Vector2 = p["pos"] + vel * dt
		if pos.y >= float(p["ground_y"]): pos.y = float(p["ground_y"]); p["vel"] = Vector2.ZERO; p["life"] = minf(float(p["life"]), 0.08)
		p["pos"] = pos
		if float(p["life"]) <= 0.0: blood_particles.remove_at(i)

	for g in gore_gibs:
		if bool(g["resting"]): continue
		var vel: Vector2 = g["vel"]; vel.y += 460.0 * dt
		var pos: Vector2 = g["pos"] + vel * dt
		g["ang"] = float(g["ang"]) + float(g["spin"]) * dt
		if pos.y >= float(g["ground_y"]):
			pos.y = float(g["ground_y"])
			var b: int = int(g["bounces"])
			if b > 0 and absf(vel.y) > 45.0:
				vel.y = -vel.y * 0.42; vel.x *= 0.65; g["spin"] = float(g["spin"]) * 0.65; g["bounces"] = b - 1
				spawn_blood_pool(pos, g["blood_c"], randf_range(4.5, 8.5))
			else: vel = Vector2.ZERO; g["resting"] = true
		g["vel"] = vel; g["pos"] = pos

	# 4. Work sparks, floating combat numbers, rings, lightning, dust
	for i in range(work_particles.size() - 1, -1, -1):
		var wp_p: Dictionary = work_particles[i]; wp_p["life"] = float(wp_p["life"]) - dt
		var vel: Vector2 = wp_p["vel"]; vel.y += 280.0 * dt; wp_p["vel"] = vel
		wp_p["pos"] = wp_p["pos"] + vel * dt
		if float(wp_p["life"]) <= 0.0: work_particles.remove_at(i)
	for i in range(floating_texts.size() - 1, -1, -1):
		var t: Dictionary = floating_texts[i]; t["pos"] = t["pos"] + Vector2(0, -34.0 * dt); t["life"] = float(t["life"]) - dt
		if float(t["life"]) <= 0.0: floating_texts.remove_at(i)
	for i in range(vfx_rings.size() - 1, -1, -1):
		vfx_rings[i]["life"] = float(vfx_rings[i]["life"]) - dt
		if float(vfx_rings[i]["life"]) <= 0.0: vfx_rings.remove_at(i)
	for i in range(lightning_bolts.size() - 1, -1, -1):
		lightning_bolts[i]["life"] = float(lightning_bolts[i]["life"]) - dt
		if float(lightning_bolts[i]["life"]) <= 0.0: lightning_bolts.remove_at(i)
	for i in range(dust_puffs.size() - 1, -1, -1):
		dust_puffs[i]["life"] = float(dust_puffs[i]["life"]) - dt; dust_puffs[i]["pos"] = dust_puffs[i]["pos"] + Vector2(0, -8.0 * dt)
		if float(dust_puffs[i]["life"]) <= 0.0: dust_puffs.remove_at(i)

func draw_ground_layer(canvas: CanvasItem) -> void:
	# 1. Blood Pools (fresh vivid crimson dries into darker brownish-rust over 35s!)
	for bp in blood_pools:
		var dry_t: float = clampf(float(bp.get("age", 0.0)) / 35.0, 0.0, 1.0)
		var bc: Color = bp["color"].lerp(Color("#2b1114"), dry_t * 0.62)
		var r: float = float(bp["r"]); var ang: float = float(bp["splat_angle"])
		canvas.draw_set_transform(bp["pos"], 0.0, Vector2(1.0, 0.45))
		canvas.draw_circle(Vector2.ZERO, r, Color(bc.r * 0.75, bc.g * 0.58, bc.b * 0.62, 0.78 - dry_t * 0.16))
		canvas.draw_circle(Vector2(cos(ang) * r * 0.55, sin(ang) * r * 0.55), r * 0.48, Color(bc.r, bc.g, bc.b, 0.85 - dry_t * 0.18))
		canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 2. Dropped Enemy Weapons
	for dw in dropped_weapons:
		var wtex: Texture2D = SpriteBank.get_part(str(dw["wpn_part"]))
		var sc_w: float = float(dw["scale"]) * 0.44
		canvas.draw_set_transform(dw["pos"], float(dw["ang"]), Vector2(sc_w, sc_w))
		canvas.draw_texture(wtex, -wtex.get_size() * 0.5, Color(0.78, 0.76, 0.80, 0.95))
		canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 3. Falling & Resting Identical Corpses
	for cp in corpses:
		var fid_c: String = str(cp["faction"]); var tier_c: int = int(cp["tier"])
		var fdef_c: Dictionary = GameData.FACTIONS[fid_c]; var pal_c: Dictionary = tier_palette(fid_c, tier_c)
		var wtype_c: String = str(cp["wtype"])
		var sh_c: String = str(pal_c["sh"]) if (wtype_c == "sword" or wtype_c == "axe" or wtype_c == "spear") else ""
		var bp_c: Dictionary = cp.get("body_profile", {})
		if bp_c.is_empty(): bp_c = GameData.get_body_profile(fid_c, "")
		UnitRenderer.draw_humanoid(canvas, cp["pos"], {
			"facing": float(cp["facing"]), "scale": float(cp["scale"]),
			"body_height_m": float(bp_c.get("height_m", 1.0)), "body_width_m": float(bp_c.get("width_m", 1.0)),
			"body_limb_m": float(bp_c.get("limb_m", 1.0)), "body_head_m": float(bp_c.get("head_m", 1.0)),
			"body_leg_m": float(bp_c.get("leg_m", 1.0)),
			"walk_phase": float(cp["walk_phase"]), "move_amt": 0.0, "idle_t": 0.0,
			"weapon_type": wtype_c, "head_part": str(cp["head_part"]), "torso_part": str(cp["torso_part"]),
			"wpn_part": "", "shield_part": sh_c, "wings_part": str(cp["wings_part"]),
			"body_style": str(cp["body_style"]), "is_flier": bool(cp["is_flier"]),
			"armor_c": str(pal_c["c"]), "armor_hi": str(pal_c["hi"]), "armor_dk": str(pal_c["dk"]),
			"trim_c": str(pal_c["trim"]), "cape_c": str(fdef_c["cape_c"]) if tier_c >= 2 or bool(cp["is_boss"]) else "",
			"glow_c": str(pal_c["glow"]), "armor_tier": tier_c,
			"dead": true, "fall_prog": float(cp["fall_prog"]), "fall_dir": float(cp["fall_dir"]),
			"headless": bool(cp["headless"])
		})

	# 4. Gore Gibs & Dust Puffs
	for g in gore_gibs:
		var gpos: Vector2 = g["pos"]; var gang: float = float(g["ang"])
		if str(g["kind"]) == "head":
			var htex: Texture2D = SpriteBank.get_part(str(g["head_part"]))
			canvas.draw_set_transform(gpos, gang, Vector2(0.34, 0.34))
			canvas.draw_texture(htex, -htex.get_size() * 0.5)
			canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			canvas.draw_circle(gpos, 3.0, g["blood_c"])
		else:
			canvas.draw_circle(gpos, 3.2, g["color"]); canvas.draw_circle(gpos + Vector2(1.5, -1.0), 1.8, Color("#dc2626"))
	for dp in dust_puffs:
		var a: float = clampf(float(dp["life"]) / 0.35, 0.0, 1.0) * 0.42
		canvas.draw_circle(dp["pos"], float(dp["r"]) * (1.8 - a), Color(0.55, 0.50, 0.62, a))

func draw_top_layer(canvas: CanvasItem) -> void:
	var font: Font = ThemeDB.fallback_font
	for wp_p in work_particles:
		var wc: Color = wp_p["color"]; wc.a = clampf(float(wp_p["life"]) / 0.4, 0.0, 1.0)
		canvas.draw_circle(wp_p["pos"], float(wp_p["r"]), wc)
	for bp_p in blood_particles:
		var bc_p: Color = bp_p["color"]; bc_p.a = clampf(float(bp_p["life"]) / 0.45, 0.0, 1.0)
		canvas.draw_circle(bp_p["pos"], float(bp_p["r"]), bc_p)

	for ring in vfx_rings:
		var life: float = float(ring["life"]); var max_l: float = float(ring["max_life"])
		var prog: float = 1.0 - (life / maxf(0.01, max_l))
		var col: Color = ring["color"]; col.a = clampf(1.0 - prog, 0.0, 1.0)
		var kind_r: String = str(ring["kind"]); var r_now: float = float(ring["max_r"]) * (0.35 + 0.65 * prog)
		if kind_r == "slash": canvas.draw_arc(ring["pos"], r_now, float(ring["angle"]) - 0.9, float(ring["angle"]) + 0.9, 14, col, 4.0)
		elif kind_r == "frost":
			var pts: PackedVector2Array = PackedVector2Array()
			for k in range(7): var a: float = float(k) * (TAU / 6.0); pts.append(ring["pos"] + Vector2(cos(a), sin(a)) * r_now)
			canvas.draw_polyline(pts, col, 3.0); canvas.draw_circle(ring["pos"], r_now * 0.6, Color(col.r, col.g, col.b, col.a * 0.25))
		elif kind_r == "poison" or kind_r == "blast":
			canvas.draw_circle(ring["pos"], r_now * 0.8, Color(col.r, col.g, col.b, col.a * 0.35)); canvas.draw_arc(ring["pos"], r_now, 0.0, TAU, 24, col, 3.0)
		else: canvas.draw_arc(ring["pos"], r_now, 0.0, TAU, 24, col, 2.5)

	for lb in lightning_bolts:
		var a: Vector2 = lb["from"]; var b: Vector2 = lb["to"]
		var m1: Vector2 = a.lerp(b, 0.33) + Vector2(randf_range(-14.0, 14.0), randf_range(-14.0, 14.0))
		var m2: Vector2 = a.lerp(b, 0.66) + Vector2(randf_range(-14.0, 14.0), randf_range(-14.0, 14.0))
		var col: Color = lb["color"]; col.a = clampf(float(lb["life"]) / 0.26, 0.0, 1.0)
		var lpts: PackedVector2Array = PackedVector2Array([a, m1, m2, b])
		canvas.draw_polyline(lpts, col, 4.2)
		canvas.draw_polyline(lpts, Color(1, 1, 1, col.a), 1.8)

	for t in floating_texts:
		var c: Color = t["color"]; c.a = clampf(float(t["life"]) / 0.9, 0.0, 1.0)
		canvas.draw_string(font, t["pos"], str(t["text"]), HORIZONTAL_ALIGNMENT_CENTER, -1, 16 if bool(t["big"]) else 12, c)
