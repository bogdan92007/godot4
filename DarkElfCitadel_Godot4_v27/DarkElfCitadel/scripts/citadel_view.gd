extends Node2D

signal building_clicked(building_id: String)
signal portal_clicked

const TILE_SIZE := 64
const MAP_W := 44
const MAP_H := 20

const WALL_INNER_X := 15
const WALL_OUTER_X := 16
const GATE_Y_TOP := 9
const GATE_Y_BOT := 10

const PORTAL_TILE := Vector2i(2, 6)
const VAULT_TILE := Vector2i(6, 6)
const STORAGE_TILE := Vector2i(6, 9)
const PEN_RECT := Rect2i(1, 10, 4, 4)

const GROVE_TREES: Array[Vector2] = [
	Vector2(108, 96), Vector2(186, 84), Vector2(268, 102), Vector2(342, 88),
	Vector2(130, 178), Vector2(216, 172), Vector2(302, 186), Vector2(154, 256), Vector2(252, 248)
]

const QUARRY_ROCKS: Array[Vector2] = [
	Vector2(118, 1020), Vector2(204, 1005), Vector2(292, 1030),
	Vector2(152, 1118), Vector2(254, 1126), Vector2(346, 1095)
]

const ABATTOIR_SLABS: Array[Vector2] = [
	Vector2(544, 134), Vector2(624, 134), Vector2(704, 134),
	Vector2(544, 214), Vector2(624, 214), Vector2(704, 214)
]

var input_blocked: bool = false
var _last_gate_bucket: int = 100
var battlefield_layout: Dictionary = {}

func _ready() -> void:
	GameState.state_changed.connect(_on_state_changed)
	GameState.visual_upgrade_unlocked.connect(_on_visual_upgrade)
	GameState.faction_changed.connect(_on_faction_changed)
	regenerate_battlefield()

func regenerate_battlefield(custom_seed: int = -1) -> void:
	var s: int = custom_seed if custom_seed >= 0 else (int(Time.get_ticks_usec()) ^ randi())
	battlefield_layout = BattlefieldGen.generate(GameState.active_faction, s)
	queue_redraw()

func _on_state_changed() -> void:
	# Only redraw static terrain when Gate HP visibly changes or state updates (NOT 60 times/sec!)
	var b: int = int(round((GameState.gate_hp / maxf(1.0, GameState.gate_max_hp)) * 40.0))
	if b != _last_gate_bucket:
		_last_gate_bucket = b
	queue_redraw()

func _on_visual_upgrade(_upgrade_id: String) -> void:
	queue_redraw()

func _on_faction_changed(_fid: String) -> void:
	regenerate_battlefield()

func get_enemy_spawn_points() -> Array[Vector2]:
	var out: Array[Vector2] = []
	for b in battlefield_layout.get("buildings", []):
		if not bool(b.get("destroyed", false)):
			out.append(b["spawn_pt"])
	if out.is_empty():
		out.append(get_village_hq_pos() + Vector2(-50.0, 22.0))
	return out

func get_village_buildings() -> Array:
	return battlefield_layout.get("buildings", [])

func get_obstacles() -> Array:
	return battlefield_layout.get("obstacles", [])

func get_village_campfires() -> Array:
	return battlefield_layout.get("campfires", [])

func get_village_hq_pos() -> Vector2:
	return battlefield_layout.get("hq_pos", Vector2(40 * TILE_SIZE, 10 * TILE_SIZE))

func get_abattoir_drop_pos() -> Vector2:
	return Vector2(640.0, 232.0)

func get_storage_world_pos() -> Vector2:
	return Vector2(STORAGE_TILE.x * TILE_SIZE + 64.0, STORAGE_TILE.y * TILE_SIZE + 64.0)

func get_pen_world_rect() -> Rect2:
	return Rect2(
		PEN_RECT.position.x * TILE_SIZE + 22.0, PEN_RECT.position.y * TILE_SIZE + 26.0,
		PEN_RECT.size.x * TILE_SIZE - 44.0, PEN_RECT.size.y * TILE_SIZE - 44.0
	)

func _unhandled_input(event: InputEvent) -> void:
	if input_blocked: return
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			var world_pos: Vector2 = get_global_mouse_position()
			var portal_rect: Rect2 = Rect2(PORTAL_TILE.x * TILE_SIZE, PORTAL_TILE.y * TILE_SIZE, TILE_SIZE * 2, TILE_SIZE * 2)
			if portal_rect.has_point(world_pos):
				portal_clicked.emit()
				get_viewport().set_input_as_handled()
				return
			var clicked_bid: String = _hit_test_building(world_pos)
			if clicked_bid != "":
				building_clicked.emit(clicked_bid)

func _hit_test_building(world_pos: Vector2) -> String:
	for bid in GameData.BUILDINGS.keys():
		if not bool(GameState.buildings_built.get(bid, false)): continue
		var t: Vector2i = GameData.BUILDINGS[bid]["tile"]
		var rect: Rect2 = Rect2(Vector2(t.x * TILE_SIZE, t.y * TILE_SIZE), Vector2(TILE_SIZE, TILE_SIZE))
		if rect.has_point(world_pos): return str(bid)
	return ""

func _draw() -> void:
	var font: Font = ThemeDB.fallback_font
	var fid: String = GameState.active_faction
	var biome_tex: Texture2D = SpriteBank.get_tex("ground_biome_" + fid)
	var courtyard_tex: Texture2D = SpriteBank.get_tex("ground_courtyard")

	# 1. CITADEL INTERIOR FLOOR
	for x in range(WALL_INNER_X):
		for y in range(MAP_H):
			draw_texture_rect(courtyard_tex, Rect2(x * TILE_SIZE, y * TILE_SIZE, TILE_SIZE, TILE_SIZE), false)

	# 1a. Timber Grove Floor
	var grove_rect: Rect2 = Rect2(1 * TILE_SIZE - 16, 1 * TILE_SIZE - 16, 5 * TILE_SIZE + 16, 4 * TILE_SIZE + 16)
	draw_rect(grove_rect, Color("#18291d"))
	draw_rect(grove_rect, Color("#2d4a34"), false, 2.0)

	# 1b. Flesh Abattoir Slaughter Yard & Corpse Larder
	var ab_zone: Rect2 = Rect2(7 * TILE_SIZE + 8, 1 * TILE_SIZE + 8, 5 * TILE_SIZE - 16, 3 * TILE_SIZE + 16)
	draw_rect(ab_zone, Color("#211219"))
	draw_rect(ab_zone, Color("#6b182c"), false, 2.5)
	for sp in ABATTOIR_SLABS:
		draw_rect(Rect2(sp - Vector2(26, 16), Vector2(52, 32)), Color("#332938"))
		draw_rect(Rect2(sp - Vector2(26, 16), Vector2(52, 32)), Color("#140e17"), false, 2.0)
		draw_circle(sp + Vector2(4, 2), 9.0, Color(0.55, 0.07, 0.12, 0.85))
		draw_line(sp + Vector2(-14, -4), sp + Vector2(-4, 6), Color("#fef3c7"), 2.2)
	draw_string(font, ab_zone.position + Vector2(6, -6), "FLESH ABATTOIR & CORPSE LARDER (Corpses: %d)" % int(GameState.resources.get("corpses", 0.0)), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("#f87171"))

	# 1c. Deep Quarry Pit
	var quarry_zone: Rect2 = Rect2(1 * TILE_SIZE - 12, 15 * TILE_SIZE, 5 * TILE_SIZE + 12, 4 * TILE_SIZE - 12)
	draw_rect(quarry_zone, Color("#1f1d24"))
	draw_rect(quarry_zone, Color("#57534e"), false, 2.5)
	draw_rect(quarry_zone.grow(-14.0), Color("#15131a"))

	# 1d. Paved Citadel Avenue
	var main_ave: Rect2 = Rect2(PORTAL_TILE.x * TILE_SIZE + 64, GATE_Y_TOP * TILE_SIZE + 14, (WALL_INNER_X - PORTAL_TILE.x - 1) * TILE_SIZE, TILE_SIZE * 2 - 28)
	draw_rect(main_ave, Color(0.28, 0.23, 0.38, 0.58))
	draw_rect(Rect2(main_ave.position, Vector2(main_ave.size.x, 2)), Color("#6b5891"))
	draw_rect(Rect2(main_ave.position + Vector2(0, main_ave.size.y - 2), Vector2(main_ave.size.x, 2)), Color("#6b5891"))

	# 1e. Fenced Slave Holding Pens
	var pen_px: Rect2 = Rect2(PEN_RECT.position.x * TILE_SIZE, PEN_RECT.position.y * TILE_SIZE, PEN_RECT.size.x * TILE_SIZE, PEN_RECT.size.y * TILE_SIZE)
	draw_rect(pen_px, Color("#241f29"))
	draw_rect(pen_px.grow(-10.0), Color("#2b2421"))
	draw_rect(pen_px, Color("#94a3b8"), false, 4.0)
	for fx in range(int(pen_px.position.x), int(pen_px.end.x) + 1, 24):
		draw_line(Vector2(fx, pen_px.position.y - 6), Vector2(fx, pen_px.position.y + 4), Color("#cbd5e1"), 3.0)
		draw_line(Vector2(fx, pen_px.end.y - 4), Vector2(fx, pen_px.end.y + 6), Color("#cbd5e1"), 3.0)
	for fy in range(int(pen_px.position.y), int(pen_px.end.y) + 1, 24):
		draw_line(Vector2(pen_px.position.x - 4, fy), Vector2(pen_px.position.x + 4, fy), Color("#cbd5e1"), 3.0)
		draw_line(Vector2(pen_px.end.x - 4, fy), Vector2(pen_px.end.x + 4, fy), Color("#cbd5e1"), 3.0)
	draw_string(font, pen_px.position + Vector2(8, -8), "SLAVE HOLDING PENS (%d/%d)" % [GameState.get_total_slaves(), GameState.get_max_slaves()], HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("#c084fc"))

	# 2. BIOME BATTLEFIELD & ENEMY VILLAGE GROUND (4 Seamless Tile Variants — Kills Grid Seams!)
	var b_variants: Array[Texture2D] = [
		biome_tex,
		SpriteBank.get_tex("ground_biome_%s_v2" % fid),
		SpriteBank.get_tex("ground_biome_%s_v3" % fid),
		SpriteBank.get_tex("ground_biome_%s_v4" % fid)
	]
	var lay_seed: int = int(battlefield_layout.get("seed", 1))
	for x in range(WALL_OUTER_X + 1, MAP_W):
		for y in range(MAP_H):
			var h_idx: int = absi((x * 73856093) ^ (y * 19349663) ^ (lay_seed * 83492791)) % 100
			var v_pick: int = 0 if h_idx < 40 else (1 if h_idx < 62 else (2 if h_idx < 82 else 3))
			draw_texture_rect(b_variants[v_pick], Rect2(x * TILE_SIZE, y * TILE_SIZE, TILE_SIZE, TILE_SIZE), false)

	# 2a. Procedural Ambient Ground Patches (Meadows, Bogs, Ash, Snow Drifts)
	var pcol: Color = battlefield_layout.get("patch_col", Color(0.2, 0.3, 0.2, 0.4))
	for gp in battlefield_layout.get("ground_patches", []):
		draw_set_transform(gp["pos"], 0.0, Vector2(1.0, float(gp["ry"]) / maxf(1.0, float(gp["rx"]))))
		draw_circle(Vector2.ZERO, float(gp["rx"]), pcol)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 2b. Procedural Winding Assault Road + Radiating Village Footpaths!
	var road_col: Color = battlefield_layout.get("road_col", Color(0.20, 0.16, 0.14, 0.62))
	var rpts: PackedVector2Array = battlefield_layout.get("road_points", PackedVector2Array())
	if rpts.size() >= 2:
		draw_polyline(rpts, Color(road_col.r * 0.7, road_col.g * 0.7, road_col.b * 0.7, 0.45), 96.0)
		draw_polyline(rpts, road_col, 78.0)
	for vp in battlefield_layout.get("village_paths", []):
		draw_line(vp[0], vp[1], Color(road_col.r, road_col.g, road_col.b, 0.55), 34.0)

	var hq_p: Vector2 = get_village_hq_pos()
	draw_set_transform(hq_p + Vector2(-44, 24), 0.0, Vector2(1.0, 0.68))
	draw_circle(Vector2.ZERO, 230.0, Color(road_col.r, road_col.g, road_col.b, 0.52))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 3. WIDE CURTAIN WALL + GATEHOUSE BATTLE DAMAGE CRACKS + TESLA COIL TOWERS
	var wt: int = clampi(GameState.wall_tier, 1, 5)
	var wall_names: Array[String] = ["wall_t1_stone", "wall_t2_steel", "wall_t3_aluminum", "wall_t4_titanium", "wall_t5_void"]
	var wall_tex: Texture2D = SpriteBank.get_tex(wall_names[wt - 1])
	var gate_tex: Texture2D = SpriteBank.get_tex("gate_t%d" % wt)
	var bastion_tex: Texture2D = SpriteBank.get_tex("bastion_t%d" % wt)

	draw_rect(Rect2((WALL_OUTER_X + 1) * TILE_SIZE, 0, 24, MAP_H * TILE_SIZE), Color(0.03, 0.02, 0.06, 0.55))

	var bastion_ys: Array[int] = [5, 14]
	for y in range(MAP_H):
		var inner_rect: Rect2 = Rect2(WALL_INNER_X * TILE_SIZE, y * TILE_SIZE, TILE_SIZE, TILE_SIZE)
		var outer_rect: Rect2 = Rect2(WALL_OUTER_X * TILE_SIZE, y * TILE_SIZE, TILE_SIZE, TILE_SIZE)
		if y == GATE_Y_TOP or y == GATE_Y_BOT:
			draw_texture_rect(courtyard_tex, inner_rect, false)
			draw_rect(inner_rect, Color(0.10, 0.07, 0.16, 0.45))
			draw_texture_rect(gate_tex, outer_rect, false)
		elif bastion_ys.has(y):
			draw_texture_rect(wall_tex, inner_rect, false)
			draw_texture_rect(bastion_tex, outer_rect, false)
		else:
			draw_texture_rect(wall_tex, inner_rect, false)
			draw_texture_rect(wall_tex, outer_rect, false)

	# Progressive visual battle damage cracks on the Gatehouse as Gate HP drops!
	var hp_ratio: float = clampf(GameState.gate_hp / maxf(1.0, GameState.gate_max_hp), 0.0, 1.0)
	var gate_top_p: Vector2 = Vector2(WALL_OUTER_X * TILE_SIZE, GATE_Y_TOP * TILE_SIZE)
	if hp_ratio < 0.75:
		draw_line(gate_top_p + Vector2(18, 22), gate_top_p + Vector2(40, 44), Color("#09060d"), 2.5)
		draw_line(gate_top_p + Vector2(40, 44), gate_top_p + Vector2(30, 62), Color("#09060d"), 2.0)
	if hp_ratio < 0.50:
		draw_line(gate_top_p + Vector2(46, 74), gate_top_p + Vector2(22, 98), Color("#09060d"), 3.0)
		draw_line(gate_top_p + Vector2(22, 98), gate_top_p + Vector2(44, 114), Color("#09060d"), 2.5)
	if hp_ratio < 0.25:
		draw_rect(Rect2(gate_top_p + Vector2(6, 6), Vector2(52, 116)), Color(0.85, 0.15, 0.15, 0.28))

	# 8 Modular Wall Tower Sockets (Tesla, Ballista, Plague Mortar, Frost Obelisk!)
	for ti in range(GameData.TESLA_WALL_SLOTS.size()):
		var ts: Vector2i = GameData.TESLA_WALL_SLOTS[ti]
		var trect: Rect2 = Rect2(ts.x * TILE_SIZE, ts.y * TILE_SIZE, TILE_SIZE, TILE_SIZE)
		var ttype: String = GameState.get_tower_at_socket(ti)
		if ttype != "" and GameData.WALL_TOWER_TYPES.has(ttype):
			var sp_n: String = str(GameData.WALL_TOWER_TYPES[ttype]["sprite"])
			draw_texture_rect(SpriteBank.get_tex(sp_n), trect, false)
		else:
			draw_arc(trect.position + Vector2(32.0, 32.0), 18.0, 0.0, TAU, 16, Color(0.45, 0.65, 0.95, 0.16), 2.0)

	# 4. CITADEL RIFT PORTAL BASE, HEART VAULT & STORAGE YARD
	var portal_rect: Rect2 = Rect2(PORTAL_TILE.x * TILE_SIZE, PORTAL_TILE.y * TILE_SIZE, TILE_SIZE * 2, TILE_SIZE * 2)
	draw_texture_rect(SpriteBank.get_tex("citadel_portal"), portal_rect, false)
	draw_string(font, portal_rect.position + Vector2(-12, TILE_SIZE * 2 + 12), "CITADEL RIFT PORTAL", HORIZONTAL_ALIGNMENT_CENTER, 152, 11, Color("#38bdf8"))

	var vault_rect: Rect2 = Rect2(VAULT_TILE.x * TILE_SIZE, VAULT_TILE.y * TILE_SIZE, TILE_SIZE * 2, TILE_SIZE * 2)
	draw_texture_rect(SpriteBank.get_tex("vault_heart"), vault_rect, false)
	draw_string(font, vault_rect.position + Vector2(0, -6), "CITADEL HEART", HORIZONTAL_ALIGNMENT_CENTER, 128, 11, Color("#f472b6"))

	var stor_rect: Rect2 = Rect2(STORAGE_TILE.x * TILE_SIZE, STORAGE_TILE.y * TILE_SIZE, TILE_SIZE * 2, TILE_SIZE * 2)
	draw_texture_rect(SpriteBank.get_tex("storage_yard"), stor_rect, false)
	draw_string(font, stor_rect.position + Vector2(0, TILE_SIZE * 2 + 12), "RESOURCE STORAGE YARD", HORIZONTAL_ALIGNMENT_CENTER, 128, 11, Color("#fbbf24"))

	# 5. QUARRY ORE VEINS & LABELS (Grove Trees drawn in CitadelFX so individual trees shake smoothly!)
	draw_string(font, Vector2(80, 44), "FORTRESS TIMBER GROVE", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("#4ade80"))
	var rock_tex: Texture2D = SpriteBank.get_tex("rock_vein")
	for rp in QUARRY_ROCKS:
		draw_texture_rect(rock_tex, Rect2(rp + Vector2(-34, -40), Vector2(68, 60)), false)
	draw_string(font, Vector2(68, 950), "DEEP QUARRY & ORE VEINS", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("#cbd5e1"))

	# 6. COURTYARD BUILDINGS & RAMPART TURRETS
	for bid in GameData.BUILDINGS.keys():
		var bdef: Dictionary = GameData.BUILDINGS[bid]
		var t: Vector2i = bdef["tile"]
		var rect: Rect2 = Rect2(t.x * TILE_SIZE, t.y * TILE_SIZE, TILE_SIZE, TILE_SIZE)
		if bool(GameState.buildings_built.get(bid, false)):
			draw_texture_rect(SpriteBank.get_tex(str(bdef["sprite"])), rect, false)
			var short_nm: String = str(bdef["name"]).split(" ")[0]
			draw_string(font, rect.position + Vector2(-8, TILE_SIZE + 12), short_nm, HORIZONTAL_ALIGNMENT_CENTER, TILE_SIZE + 16, 10, Color(0.86, 0.82, 0.96, 0.88))
			if bool(bdef.get("workplace", false)):
				var assigned: Dictionary = GameState.workplace_assignments.get(bid, {})
				var cnt: int = 0
				for k_f in assigned.keys(): cnt += int(assigned[k_f])
				var badge_pos: Vector2 = rect.position + Vector2(TILE_SIZE - 20, 4)
				draw_rect(Rect2(badge_pos, Vector2(18, 15)), Color(0.06, 0.05, 0.1, 0.88))
				draw_string(font, badge_pos + Vector2(4, 12), str(cnt), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("#4ade80") if cnt > 0 else Color("#94a3b8"))
		else:
			draw_rect(Rect2(rect.position + Vector2(6, 6), Vector2(TILE_SIZE - 12, TILE_SIZE - 12)), Color(1, 1, 1, 0.08), false, 1.5)

	# 7. PROCEDURAL Y-SORTED ENEMY VILLAGE & BIOME ENVIRONMENT PROPS!
	for pr in battlefield_layout.get("props", []):
		var p_tex: Texture2D = SpriteBank.get_prop(str(pr["tex"])) if bool(pr["is_prop"]) else SpriteBank.get_tex(str(pr["tex"]))
		var sz: Vector2 = pr["size"]
		var pos_p: Vector2 = pr["pos"]
		draw_texture_rect(p_tex, Rect2(pos_p + Vector2(-sz.x * 0.5, float(pr["y_off"])), sz), false)

	# Destructible village buildings & HQ label drawn Y-sorted in BattleSystem!

	# 8. GATEHOUSE HP BAR
	var gate_px: Vector2 = Vector2(WALL_OUTER_X * TILE_SIZE - 10, GATE_Y_TOP * TILE_SIZE - 16)
	draw_rect(Rect2(gate_px, Vector2(84, 10)), Color("#0f0a17"))
	draw_rect(Rect2(gate_px + Vector2(1, 1), Vector2(82.0 * hp_ratio, 8)), Color("#a855f7") if hp_ratio > 0.35 else Color("#ef4444"))
