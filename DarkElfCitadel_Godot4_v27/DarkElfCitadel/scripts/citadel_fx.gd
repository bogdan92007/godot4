extends Node2D

const TILE_SIZE := 64
const WEATHER_COUNT := 48

var _t: float = 0.0
var _teleport_fx: float = 0.0
const TELEPORT_DUR := 2.4
var _dust_effects: Array[Dictionary] = []
var _tree_shake: Dictionary = {}
var _weather: Array[Dictionary] = []
var _smoke: Array[Dictionary] = []
var _smoke_timer: float = 0.0
var _light_layer: Node2D = null

func _ready() -> void:
	GameState.visual_upgrade_unlocked.connect(_on_visual_upgrade)
	_init_weather()

	_light_layer = Node2D.new()
	_light_layer.z_index = 20
	var mat: CanvasItemMaterial = CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_light_layer.material = mat
	_light_layer.draw.connect(_draw_dynamic_lights)
	add_child(_light_layer)

func _init_weather() -> void:
	_weather.clear()
	for _i in range(WEATHER_COUNT):
		_weather.append({
			"pos": Vector2(randf_range(0.0, 2816.0), randf_range(0.0, 1280.0)),
			"spd": randf_range(0.7, 1.4), "phase": randf() * TAU, "r": randf_range(1.8, 3.6)
		})

func trigger_tree_shake(tree_idx: int) -> void:
	_tree_shake[tree_idx] = 0.28

func play_teleport_cinematic() -> void:
	_teleport_fx = TELEPORT_DUR
	_smoke.clear()
	AudioManager.play("portal", -4.0, 0.04, 0.1)

func _on_visual_upgrade(upgrade_id: String) -> void:
	if GameData.BUILDINGS.has(upgrade_id):
		var t: Vector2i = GameData.BUILDINGS[upgrade_id]["tile"]
		_dust_effects.append({"pos": Vector2(t.x * TILE_SIZE + 32, t.y * TILE_SIZE + 32), "life": 1.3})
	elif upgrade_id.begins_with("tesla_"):
		var idx: int = clampi(GameState.get_tesla_tower_count() - 1, 0, GameData.TESLA_WALL_SLOTS.size() - 1)
		var ts: Vector2i = GameData.TESLA_WALL_SLOTS[idx]
		_dust_effects.append({"pos": Vector2(ts.x * TILE_SIZE + 32, ts.y * TILE_SIZE + 32), "life": 1.3})
	else:
		_dust_effects.append({"pos": Vector2(16 * TILE_SIZE + 32, 10 * TILE_SIZE), "life": 1.3})

func _spawn_smoke_puff(pos: Vector2, col: Color, r: float, rise: float, life: float) -> void:
	if _smoke.size() > 110: _smoke.remove_at(0)
	_smoke.append({"pos": pos, "vel": Vector2(randf_range(-10.0, 14.0), -rise), "r": r, "color": col, "life": life, "max_life": life})

func _process(delta: float) -> void:
	if GameState.in_title_screen: return
	_t += delta
	if _teleport_fx > 0.0: _teleport_fx = maxf(0.0, _teleport_fx - delta)
	for i in range(_dust_effects.size() - 1, -1, -1):
		_dust_effects[i]["life"] = float(_dust_effects[i]["life"]) - delta
		if float(_dust_effects[i]["life"]) <= 0.0: _dust_effects.remove_at(i)
	var done_t: Array = []
	for k in _tree_shake.keys():
		_tree_shake[k] = float(_tree_shake[k]) - delta
		if float(_tree_shake[k]) <= 0.0: done_t.append(k)
	for k in done_t: _tree_shake.erase(k)

	_smoke_timer -= delta
	if _smoke_timer <= 0.0:
		_smoke_timer = 0.28
		var cv: Node2D = get_parent().get_node_or_null("CitadelView")
		if cv != null and cv.has_method("get_village_buildings"):
			for b in cv.call("get_village_buildings"):
				var bp: Vector2 = b["pos"]
				if bool(b.get("destroyed", false)):
					if randf() < 0.55:
						_spawn_smoke_puff(bp + Vector2(randf_range(-14, 14), -12), Color(0.18, 0.16, 0.18, 0.50), randf_range(7, 12), 28.0, 1.8)
				else:
					var hp_r: float = float(b["hp"]) / maxf(1.0, float(b["max_hp"]))
					if hp_r < 0.55:
						_spawn_smoke_puff(bp + Vector2(randf_range(-16, 16), -36), Color(0.14, 0.12, 0.14, 0.65), randf_range(8, 14), 42.0, 1.6)
					elif str(b["kind"]) == "house" and randf() < 0.35:
						_spawn_smoke_puff(bp + Vector2(18, -50), Color(0.75, 0.78, 0.85, 0.25), randf_range(4, 7), 22.0, 2.1)

	for i in range(_smoke.size() - 1, -1, -1):
		var sm: Dictionary = _smoke[i]
		sm["life"] = float(sm["life"]) - delta
		sm["pos"] = sm["pos"] + sm["vel"] * delta
		sm["r"] = float(sm["r"]) + delta * 6.5
		if float(sm["life"]) <= 0.0: _smoke.remove_at(i)

	var fid: String = GameState.active_faction
	for w in _weather:
		var p: Vector2 = w["pos"]; var sp: float = float(w["spd"]); var ph: float = float(w["phase"])
		if fid == "dwarves":
			p += Vector2(-22.0 + sin(_t * 2.0 + ph) * 14.0, 48.0) * sp * delta
		elif fid == "demons" or fid == "orcs":
			p += Vector2(-18.0 + sin(_t * 3.0 + ph) * 18.0, -38.0) * sp * delta
		else:
			p += Vector2(sin(_t * 1.4 + ph) * 24.0, cos(_t * 1.1 + ph) * 18.0) * sp * delta
		if p.x < 0.0: p.x += 2816.0
		elif p.x > 2816.0: p.x -= 2816.0
		if p.y < 0.0: p.y += 1280.0
		elif p.y > 1280.0: p.y -= 1280.0
		w["pos"] = p

	queue_redraw()
	if _light_layer != null:
		_light_layer.queue_redraw()

func _draw_light(canvas: CanvasItem, pos: Vector2, radius: float, col: Color) -> void:
	var lt: Texture2D = SpriteBank.get_tex("light_radial")
	canvas.draw_texture_rect(lt, Rect2(pos - Vector2(radius, radius), Vector2(radius * 2.0, radius * 2.0)), false, col)

func _draw_dynamic_lights() -> void:
	var cv: Node2D = get_parent().get_node_or_null("CitadelView")
	if cv == null: return
	var pulse_s: float = 0.88 + sin(_t * 3.2) * 0.12
	var flicker: float = 0.86 + sin(_t * 13.0) * 0.10 + cos(_t * 7.5) * 0.04

	var tp_boost: float = 1.0 + (2.2 if _teleport_fx > 0.0 else 0.0)
	_draw_light(_light_layer, Vector2(cv.PORTAL_TILE.x * TILE_SIZE + 64, cv.PORTAL_TILE.y * TILE_SIZE + 60), 175.0 * pulse_s * tp_boost, Color(0.45, 0.78, 1.0, minf(0.95, 0.34 * tp_boost)))
	_draw_light(_light_layer, Vector2(cv.VAULT_TILE.x * TILE_SIZE + 64, cv.VAULT_TILE.y * TILE_SIZE + 60), 165.0 * pulse_s, Color(0.96, 0.28, 0.65, 0.30))

	for by in [5, 14]:
		_draw_light(_light_layer, Vector2(16 * TILE_SIZE + 32, by * TILE_SIZE + 32), 110.0 * flicker, Color(1.0, 0.48, 0.15, 0.24))
	var has_corp: bool = float(GameState.resources.get("corpses", 0.0)) >= 1.0
	var ab_col: Color = Color(0.95, 0.18, 0.22, 0.30) if has_corp else Color(0.55, 0.58, 0.65, 0.12)
	_draw_light(_light_layer, Vector2(12 * TILE_SIZE + 32, 2 * TILE_SIZE + 32), (112.0 if has_corp else 68.0) * flicker, ab_col)

	for ti in range(GameData.TESLA_WALL_SLOTS.size()):
		var ttype: String = GameState.get_tower_at_socket(ti)
		if ttype == "": continue
		var ts: Vector2i = GameData.TESLA_WALL_SLOTS[ti]
		var tc: Vector2 = Vector2(ts.x * TILE_SIZE + 32.0, ts.y * TILE_SIZE + 24.0)
		var lcol: Color = Color(0.22, 0.78, 1.0, 0.30 * flicker)
		if ttype == "ballista": lcol = Color(0.98, 0.25, 0.38, 0.26 * pulse_s)
		elif ttype == "mortar": lcol = Color(0.25, 0.92, 0.45, 0.28 * pulse_s)
		elif ttype == "frost": lcol = Color(0.45, 0.88, 1.0, 0.30 * pulse_s)
		_draw_light(_light_layer, tc, 128.0, lcol)

	for cf in cv.get_village_campfires():
		_draw_light(_light_layer, cf, 118.0 * flicker, Color(1.0, 0.50, 0.12, 0.34))
	if cv.has_method("get_village_buildings"):
		for b in cv.call("get_village_buildings"):
			var hp_r: float = float(b["hp"]) / maxf(1.0, float(b["max_hp"]))
			if bool(b.get("destroyed", false)):
				_draw_light(_light_layer, b["pos"] + Vector2(0, -4), 76.0 * flicker, Color(1.0, 0.36, 0.08, 0.22))
			elif hp_r < 0.55:
				_draw_light(_light_layer, b["pos"] + Vector2(0, -24), 108.0 * flicker, Color(1.0, 0.42, 0.10, 0.32))

func _draw() -> void:
	var cv: Node2D = get_parent().get_node_or_null("CitadelView")
	if cv == null: return

	var dark_tree_tex: Texture2D = SpriteBank.get_tex("tree_dark")
	for ti in range(cv.GROVE_TREES.size()):
		var tp: Vector2 = cv.GROVE_TREES[ti]
		var shk: float = sin(float(_tree_shake[ti]) * 48.0) * 4.5 if _tree_shake.has(ti) else 0.0
		draw_texture_rect(dark_tree_tex, Rect2(tp + Vector2(-38 + shk, -72), Vector2(76, 92)), false)

	var portal_c: Vector2 = Vector2(cv.PORTAL_TILE.x * TILE_SIZE + 64, cv.PORTAL_TILE.y * TILE_SIZE + 60)
	draw_arc(portal_c, 34.0, _t * 2.2, _t * 2.2 + PI * 1.4, 24, Color("#38bdf8"), 2.8)
	draw_arc(portal_c, 22.0, -_t * 3.1, -_t * 3.1 + PI * 1.2, 20, Color("#e879f9"), 2.4)

	if GameState.wall_tier >= 5:
		var bar_x: float = 17.0 * TILE_SIZE + 4.0
		var pulse_b: float = 0.65 + sin(_t * 5.0) * 0.35
		draw_line(Vector2(bar_x, 0.0), Vector2(bar_x, 20.0 * TILE_SIZE), Color(0.95, 0.25, 0.56, 0.45 * pulse_b), 7.0)
		draw_line(Vector2(bar_x, 0.0), Vector2(bar_x, 20.0 * TILE_SIZE), Color(0.22, 0.74, 0.97, 0.75 * pulse_b), 2.5)

	var t_asc: int = GameState.get_tower_ascension_level()
	for ti in range(GameData.TESLA_WALL_SLOTS.size()):
		var ttype: String = GameState.get_tower_at_socket(ti)
		if ttype == "": continue
		var ts: Vector2i = GameData.TESLA_WALL_SLOTS[ti]
		var tc: Vector2 = Vector2(ts.x * TILE_SIZE + 32.0, ts.y * TILE_SIZE + 18.0)
		var sa: float = _t * 7.0 + float(ti) * 1.9
		if ttype == "tesla":
			draw_arc(tc + Vector2(0, -4), 13.0, sa, sa + 1.5, 10, Color("#7dd3fc"), 2.0)
			draw_arc(tc + Vector2(0, -4), 16.0, -sa * 1.3, -sa * 1.3 + 1.2, 10, Color("#e879f9"), 1.6)
		elif ttype == "mortar":
			var bub: float = fmod(_t * 1.8 + float(ti), 1.0)
			draw_circle(tc + Vector2(12.0 + sin(sa) * 3.0, -4.0 - bub * 14.0), 3.2 * (1.0 - bub * 0.5), Color(0.29, 0.87, 0.50, 0.7 * (1.0 - bub)))
		elif ttype == "frost":
			var pulse: float = 0.6 + sin(_t * 3.5 + float(ti)) * 0.4
			draw_arc(tc + Vector2(0, 6), 16.0 + pulse * 4.0, 0.0, TAU, 16, Color(0.49, 0.83, 0.99, 0.45 * pulse), 2.0)
		elif ttype == "ballista":
			draw_circle(tc + Vector2(20.0, 10.0), 3.0 + sin(sa) * 1.0, Color(0.96, 0.25, 0.37, 0.55))
		if t_asc >= 1:
			var or_c: Color = Color("#fde047") if t_asc >= 3 else (Color("#f43f8e") if t_asc == 2 else Color("#38bdf8"))
			draw_arc(tc + Vector2(0, 10), 22.0 + float(t_asc) * 3.0, sa * 0.7, sa * 0.7 + PI * 1.4, 18, Color(or_c.r, or_c.g, or_c.b, 0.72), 2.2)
		if t_asc >= 2:
			var orb_p: Vector2 = tc + Vector2(0, 10) + Vector2(cos(-sa), sin(-sa)) * 26.0
			draw_circle(orb_p, 4.0, Color("#fde047"))

	var larder_ok: bool = float(GameState.resources.get("corpses", 0.0)) >= 1.0
	draw_circle(Vector2(12 * TILE_SIZE + 32, 2 * TILE_SIZE + 44), 5.5 if larder_ok else 4.0, Color("#ef4444") if larder_ok else Color("#475569"))
	if not larder_ok:
		var warn_p: float = 0.55 + sin(_t * 6.0) * 0.45
		draw_arc(Vector2(12 * TILE_SIZE + 32, 2 * TILE_SIZE + 44), 8.5, 0.0, TAU, 12, Color(0.75, 0.78, 0.88, warn_p), 1.6)
	var fire_p: float = 0.8 + sin(_t * 12.0) * 0.2
	for cf in cv.get_village_campfires():
		draw_circle(cf, 12.0 * fire_p, Color(0.98, 0.45, 0.09, 0.35))
		draw_circle(cf, 5.5 * fire_p, Color("#f97316"))
		draw_circle(cf + Vector2(0, -2), 3.0, Color("#fef08a"))

	for sm in _smoke:
		var a_s: float = clampf(float(sm["life"]) / maxf(0.01, float(sm["max_life"])), 0.0, 1.0)
		var sc_col: Color = sm["color"]
		draw_circle(sm["pos"], float(sm["r"]), Color(sc_col.r, sc_col.g, sc_col.b, sc_col.a * a_s))

	var fid: String = GameState.active_faction
	var wcol: Color = Color(0.9, 0.95, 0.75, 0.35)
	if fid == "dwarves": wcol = Color(0.92, 0.96, 1.0, 0.55)
	elif fid == "demons": wcol = Color(1.0, 0.42, 0.12, 0.65)
	elif fid == "orcs": wcol = Color(0.85, 0.55, 0.35, 0.42)
	elif fid == "elves" or fid == "halflings": wcol = Color(0.85, 1.0, 0.55, 0.55)
	elif fid == "lizards": wcol = Color(0.45, 0.95, 0.55, 0.42)
	elif fid == "dungeon": wcol = Color(0.85, 0.45, 1.0, 0.50)

	for w in _weather:
		var wp: Vector2 = w["pos"]
		if wp.x < 1080.0: continue
		var twk: float = 0.65 + sin(_t * 4.0 + float(w["phase"])) * 0.35
		draw_circle(wp, float(w["r"]), Color(wcol.r, wcol.g, wcol.b, wcol.a * twk))

	for fx in _dust_effects:
		var life: float = float(fx["life"])
		draw_arc(fx["pos"], (1.3 - life) * 58.0 + 14.0, 0.0, TAU, 32, Color(0.75, 0.52, 0.99, clampf(life, 0.0, 1.0)), 3.0)

	if _teleport_fx > 0.0:
		var tp_prog: float = 1.0 - (_teleport_fx / TELEPORT_DUR)
		if tp_prog < 0.26:
			# Phase 1: Rift charge-up implosion converging onto the Portal!
			var cp_t: float = tp_prog / 0.26
			var impl_r: float = lerpf(280.0, 22.0, cp_t * cp_t)
			draw_circle(portal_c, 64.0 + cp_t * 48.0, Color(0.28, 0.75, 1.0, 0.25 + cp_t * 0.45))
			draw_arc(portal_c, impl_r, _t * 6.0, _t * 6.0 + PI * 1.6, 40, Color("#38bdf8"), 8.0)
			draw_arc(portal_c, impl_r * 0.68, -_t * 8.0, -_t * 8.0 + PI * 1.5, 36, Color("#e879f9"), 6.0)
			for ai in range(6):
				var ang_a: float = float(ai) * (TAU / 6.0) + _t * 5.0
				var p_out: Vector2 = portal_c + Vector2(cos(ang_a), sin(ang_a)) * impl_r
				var p_mid: Vector2 = portal_c + Vector2(cos(ang_a + 0.18), sin(ang_a + 0.18)) * (impl_r * 0.5)
				draw_polyline(PackedVector2Array([p_out, p_mid, portal_c]), Color("#f5d0fe"), 3.0)
		else:
			# Phase 2: Dimensional flash + twin shockwaves + rift lightning sweeping across the new realm!
			var ex_t: float = (tp_prog - 0.26) / 0.74
			var ring_r: float = ex_t * 2550.0 + 36.0
			var ring_a: float = clampf(1.0 - ex_t, 0.0, 1.0)
			var flash_a: float = maxf(0.0, 1.0 - ex_t * 3.8)
			if flash_a > 0.01:
				draw_rect(Rect2(0, 0, cv.MAP_W * TILE_SIZE, cv.MAP_H * TILE_SIZE), Color(0.85, 0.65, 1.0, flash_a * 0.55))
			draw_arc(portal_c, ring_r, 0.0, TAU, 72, Color(0.22, 0.74, 0.97, ring_a), 20.0 * ring_a + 4.0)
			draw_arc(portal_c, ring_r * 0.78, 0.0, TAU, 64, Color(0.91, 0.47, 0.98, ring_a * 0.9), 14.0 * ring_a + 2.0)
			draw_arc(portal_c, ring_r * 0.56, 0.0, TAU, 56, Color(1.0, 1.0, 1.0, ring_a * 0.65), 6.0)
			draw_rect(Rect2(0, 0, cv.MAP_W * TILE_SIZE, cv.MAP_H * TILE_SIZE), Color(0.45, 0.18, 0.85, ring_a * 0.18))
