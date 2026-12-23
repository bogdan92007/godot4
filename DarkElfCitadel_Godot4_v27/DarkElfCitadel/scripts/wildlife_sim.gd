class_name WildlifeSim
extends RefCounted

var critters: Array[Dictionary] = []
var crows: Array[Dictionary] = []
var rats: Array[Dictionary] = []
var motes: Array[Dictionary] = []
var _t: float = 0.0

static func _biome_ground_critters(fid: String) -> Array[String]:
	if fid == "humans" or fid == "halflings": return ["critter_chicken", "critter_rabbit"]
	if fid == "elves": return ["critter_fawn", "critter_rabbit"]
	if fid == "orcs": return ["critter_scorpion"]
	if fid == "dwarves": return ["critter_goat"]
	if fid == "lizards": return ["critter_frog"]
	if fid == "dungeon": return ["critter_beetle"]
	return ["critter_beetle"]

static func _biome_flyer_critters(fid: String) -> Array[String]:
	if fid == "humans" or fid == "halflings" or fid == "elves": return ["critter_bird"]
	if fid == "orcs": return ["critter_raven"]
	if fid == "dwarves": return ["critter_owl"]
	if fid == "dungeon": return ["critter_bat"]
	return []

func spawn_for_biome(fid: String) -> void:
	critters.clear()
	crows.clear()
	rats.clear()
	motes.clear()

	var ground_pool: Array[String] = _biome_ground_critters(fid)
	var flyer_pool: Array[String] = _biome_flyer_critters(fid)

	var g_cnt: int = randi_range(9, 12)
	for _i in range(g_cnt):
		var sp: String = ground_pool[randi() % ground_pool.size()]
		var px: float = randf_range(18.5 * 64.0, 42.0 * 64.0)
		var py: float = randf_range(2.0 * 64.0, 18.0 * 64.0)
		critters.append({
			"tex": sp, "pos": Vector2(px, py), "home": Vector2(px, py),
			"target": Vector2(px, py), "wait": randf_range(0.5, 3.0),
			"facing": 1.0 if randf() < 0.5 else -1.0,
			"hop_t": randf() * TAU, "scared": 0.0, "flyer": false,
			"scale": randf_range(0.85, 1.15)
		})

	if not flyer_pool.is_empty():
		var f_cnt: int = randi_range(4, 6)
		for _j in range(f_cnt):
			var spf: String = flyer_pool[randi() % flyer_pool.size()]
			var fx: float = randf_range(18.0 * 64.0, 42.5 * 64.0)
			var fy: float = randf_range(1.6 * 64.0, 18.4 * 64.0)
			critters.append({
				"tex": spf, "pos": Vector2(fx, fy), "home": Vector2(fx, fy),
				"target": Vector2(randf_range(18.5 * 64.0, 42.0 * 64.0), randf_range(2.0 * 64.0, 18.0 * 64.0)),
				"wait": 0.0, "facing": 1.0, "hop_t": randf() * TAU,
				"scared": 0.0, "flyer": true, "scale": randf_range(0.85, 1.15)
			})

	var m_col: Color = Color("#fde047")
	if fid == "elves": m_col = Color("#7dd3fc")
	elif fid == "lizards": m_col = Color("#4ade80")
	elif fid == "dungeon": m_col = Color("#e879f9")
	elif fid == "demons" or fid == "orcs": m_col = Color("#fb923c")
	elif fid == "dwarves": m_col = Color("#e0f2fe")
	var m_cnt: int = randi_range(6, 9)
	for _k in range(m_cnt):
		motes.append({
			"pos": Vector2(randf_range(18.5 * 64.0, 41.5 * 64.0), randf_range(2.0 * 64.0, 18.0 * 64.0)),
			"vel": Vector2(randf_range(-18.0, 18.0), randf_range(-14.0, 14.0)),
			"phase": randf() * TAU, "color": m_col
		})

	for _r in range(4):
		var anchor: Vector2 = Vector2(620.0 + randf_range(-90.0, 90.0), 175.0 + randf_range(-50.0, 50.0)) if _r < 2 else Vector2(190.0 + randf_range(-70.0, 70.0), 770.0 + randf_range(-60.0, 60.0))
		rats.append({
			"pos": anchor, "home": anchor, "target": anchor,
			"wait": randf_range(0.4, 2.2), "facing": 1.0, "hop_t": randf() * TAU
		})

func scatter_near(center: Vector2, radius: float) -> void:
	for cr in critters:
		var cp: Vector2 = cr["pos"]
		if cp.distance_to(center) <= radius:
			var away: Vector2 = (cp - center).normalized()
			if away.length_squared() < 0.01: away = Vector2(1.0, 0.0)
			cr["target"] = Vector2(
				clampf(cp.x + away.x * 190.0, 18.2 * 64.0, 42.5 * 64.0),
				clampf(cp.y + away.y * 150.0, 1.5 * 64.0, 18.5 * 64.0)
			)
			cr["scared"] = 1.6
			cr["wait"] = 0.0

func update(dt: float, enemies: Array, corpses: Array) -> void:
	_t += dt

	for cr in critters:
		cr["hop_t"] = float(cr["hop_t"]) + dt * (11.0 if float(cr["scared"]) > 0.0 else 5.2)
		if float(cr["scared"]) > 0.0:
			cr["scared"] = maxf(0.0, float(cr["scared"]) - dt)
		var pos: Vector2 = cr["pos"]
		var is_fly: bool = bool(cr["flyer"])
		if not is_fly and float(cr["scared"]) <= 0.0 and not enemies.is_empty():
			for ei in range(mini(6, enemies.size())):
				var ep: Vector2 = enemies[ei]["pos"]
				if pos.distance_to(ep) < 92.0:
					var away: Vector2 = (pos - ep).normalized()
					cr["target"] = Vector2(
						clampf(pos.x + away.x * 165.0, 18.2 * 64.0, 42.5 * 64.0),
						clampf(pos.y + away.y * 130.0, 1.5 * 64.0, 18.5 * 64.0)
					)
					cr["scared"] = 1.2
					cr["wait"] = 0.0
					break

		var tgt: Vector2 = cr["target"]
		if pos.distance_to(tgt) < 8.0:
			if is_fly:
				cr["target"] = Vector2(randf_range(18.5 * 64.0, 42.2 * 64.0), randf_range(1.8 * 64.0, 18.2 * 64.0))
			else:
				cr["wait"] = float(cr["wait"]) - dt
				if float(cr["wait"]) <= 0.0:
					cr["wait"] = randf_range(1.2, 4.2)
					var hm: Vector2 = cr["home"]
					cr["target"] = Vector2(
						clampf(hm.x + randf_range(-130.0, 130.0), 18.2 * 64.0, 42.5 * 64.0),
						clampf(hm.y + randf_range(-95.0, 95.0), 1.6 * 64.0, 18.4 * 64.0)
					)
		else:
			var spd: float = 82.0 if is_fly else (112.0 if float(cr["scared"]) > 0.0 else 32.0)
			var dir: Vector2 = (tgt - pos).normalized()
			pos += dir * spd * dt
			cr["pos"] = pos
			if absf(dir.x) > 0.05: cr["facing"] = 1.0 if dir.x >= 0.0 else -1.0

	for m in motes:
		var ph: float = float(m["phase"])
		var mp: Vector2 = m["pos"]
		var mv: Vector2 = m["vel"]
		mv = mv.rotated(sin(_t * 2.5 + ph) * 1.4 * dt)
		mp += mv * dt
		if mp.x < 18.0 * 64.0 or mp.x > 42.5 * 64.0: mv.x = -mv.x
		if mp.y < 1.5 * 64.0 or mp.y > 18.5 * 64.0: mv.y = -mv.y
		m["pos"] = mp; m["vel"] = mv

	var unclaimed: Array[Vector2] = []
	for cp in corpses:
		if float(cp.get("fall_prog", 0.0)) >= 0.95 and not bool(cp.get("claimed", false)):
			unclaimed.append(cp["pos"])
			if unclaimed.size() >= 12: break

	var want_crows: int = mini(5, int(ceil(float(unclaimed.size()) / 2.0)))
	while crows.size() < want_crows:
		var anchor_c: Vector2 = unclaimed[crows.size() % unclaimed.size()]
		crows.append({
			"center": anchor_c, "angle": randf() * TAU,
			"rad": randf_range(24.0, 44.0), "spd": randf_range(1.2, 2.0), "pos": anchor_c
		})
	if unclaimed.is_empty() and not crows.is_empty():
		crows.clear()
	else:
		while crows.size() > want_crows:
			crows.pop_back()
		for ci in range(crows.size()):
			var cw: Dictionary = crows[ci]
			var target_c: Vector2 = unclaimed[ci % unclaimed.size()]
			cw["center"] = cw["center"].lerp(target_c, minf(1.0, dt * 1.5))
			cw["angle"] = float(cw["angle"]) + float(cw["spd"]) * dt
			var a: float = float(cw["angle"]); var r: float = float(cw["rad"])
			cw["pos"] = cw["center"] + Vector2(cos(a) * r, sin(a) * r * 0.55 - 32.0)

	var larder_has_corpses: bool = float(GameState.resources.get("corpses", 0.0)) >= 1.0
	for rt in rats:
		if not larder_has_corpses and float(rt["home"].y) < 400.0:
			continue
		var rp: Vector2 = rt["pos"]; var rtgt: Vector2 = rt["target"]
		if rp.distance_to(rtgt) < 6.0:
			rt["wait"] = float(rt["wait"]) - dt
			if float(rt["wait"]) <= 0.0:
				rt["wait"] = randf_range(0.8, 2.8)
				var rh: Vector2 = rt["home"]
				rt["target"] = rh + Vector2(randf_range(-80.0, 80.0), randf_range(-46.0, 46.0))
		else:
			var rdir: Vector2 = (rtgt - rp).normalized()
			rp += rdir * 52.0 * dt
			rt["pos"] = rp
			rt["hop_t"] = float(rt["hop_t"]) + dt * 10.0
			if absf(rdir.x) > 0.05: rt["facing"] = 1.0 if rdir.x >= 0.0 else -1.0

func draw_ground_critters(canvas: CanvasItem) -> void:
	for cr in critters:
		if bool(cr["flyer"]): continue
		var tex: Texture2D = SpriteBank.get_critter(str(cr["tex"]))
		var sc: float = float(cr["scale"])
		var hop: float = absf(sin(float(cr["hop_t"]))) * (5.0 if float(cr["scared"]) > 0.0 else 2.2)
		var f: float = float(cr["facing"])
		canvas.draw_set_transform(cr["pos"] + Vector2(0.0, -hop - 6.0), 0.0, Vector2(f * sc, sc))
		canvas.draw_texture(tex, -tex.get_size() * 0.5)
		canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	var larder_has_corpses: bool = float(GameState.resources.get("corpses", 0.0)) >= 1.0
	var rat_tex: Texture2D = SpriteBank.get_critter("critter_rat")
	for rt in rats:
		if not larder_has_corpses and float(rt["home"].y) < 400.0: continue
		var bob: float = absf(sin(float(rt["hop_t"]))) * 1.4
		canvas.draw_set_transform(rt["pos"] + Vector2(0.0, -bob - 4.0), 0.0, Vector2(float(rt["facing"]), 1.0))
		canvas.draw_texture(rat_tex, -rat_tex.get_size() * 0.5)
		canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func draw_airborne_critters(canvas: CanvasItem) -> void:
	for cr in critters:
		if not bool(cr["flyer"]): continue
		var tex: Texture2D = SpriteBank.get_critter(str(cr["tex"]))
		var sc: float = float(cr["scale"])
		var flap_y: float = 0.72 + absf(sin(float(cr["hop_t"]))) * 0.35
		var bob: float = sin(float(cr["hop_t"]) * 0.6) * 4.5
		canvas.draw_circle(cr["pos"] + Vector2(0.0, 22.0), 5.0 * sc, Color(0.02, 0.01, 0.05, 0.25))
		canvas.draw_set_transform(cr["pos"] + Vector2(0.0, -18.0 + bob), 0.0, Vector2(float(cr["facing"]) * sc, sc * flap_y))
		canvas.draw_texture(tex, -tex.get_size() * 0.5)
		canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	var raven_tex: Texture2D = SpriteBank.get_critter("critter_raven")
	for cw in crows:
		var a: float = float(cw["angle"])
		var fx: float = -1.0 if sin(a) >= 0.0 else 1.0
		var flap: float = 0.70 + absf(sin(_t * 10.0 + a)) * 0.38
		canvas.draw_set_transform(cw["pos"], 0.0, Vector2(fx, flap))
		canvas.draw_texture(raven_tex, -raven_tex.get_size() * 0.5)
		canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	for m in motes:
		var ph: float = float(m["phase"])
		var w: float = 1.5 + absf(sin(_t * 16.0 + ph)) * 3.0
		var col: Color = m["color"]
		var p: Vector2 = m["pos"]
		canvas.draw_line(p - Vector2(w, 1.5), p + Vector2(w, 1.5), Color(col.r, col.g, col.b, 0.85), 2.0)
