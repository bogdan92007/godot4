extends Node

signal state_changed
signal visual_upgrade_unlocked(upgrade_id: String)
signal faction_changed(faction_id: String)
signal notification_pushed(msg: String, color: Color)
signal run_phase_changed(new_phase: String)

const SAVE_SLOTS: Array[String] = ["autosave", "slot_1", "slot_2", "slot_3"]

var resources: Dictionary = {}
var active_faction: String = "humans"
var current_wave: int = 1
var highest_wave_by_faction: Dictionary = {}
var selected_start_wave_by_faction: Dictionary = {}
var boss_trophies: Dictionary = {}

var slaves_owned: Dictionary = {}
var workplace_assignments: Dictionary = {}
var upgrade_levels: Dictionary = {}
var buildings_built: Dictionary = {}
var wall_tier: int = 1

var heroes_unlocked: Dictionary = {}
var hero_branch: Dictionary = {}
var loot_inventory: Array = []
var hero_equipped: Dictionary = {}
var artifacts_owned: Dictionary = {}

var gate_hp: float = 750.0
var gate_max_hp: float = 750.0
var game_speed: float = 1.0
var is_paused: bool = false
var in_title_screen: bool = true

# "PRE_BATTLE" (Before-Battle Citadel Hub — all menus & Spiderweb unlocked!)
# or "RUN_ACTIVE" (Live endless battlefield combat!)
var run_phase: String = "PRE_BATTLE"
var retinue_stance: String = "hunt"
var auto_salvage_max_rarity: int = 0 # 0=Keep All, 1=Common, 2=<=Uncommon, 3=<=Rare
# Custom Tactical Placements:
# hero_placements: hero_id -> slot_idx (in GameData.HERO_DEPLOY_SLOTS)
var hero_placements: Dictionary = {}
# placed_wall_towers: str(socket_idx) -> tower_type_id ("tesla" / "ballista" / "mortar" / "frost")
var placed_wall_towers: Dictionary = {}
var last_run_report: Dictionary = {}

var _prod_accum: float = 0.0
var _save_accum: float = 0.0

func _ready() -> void:
	reset_new_game(false)

func reset_new_game(emit_sig: bool = true) -> void:
	resources = {
		"gold": 55.0, "food": 40.0, "corpses": 6.0, "wood": 35.0, "stone": 30.0, "iron": 25.0,
		"aluminum": 0.0, "titanium": 0.0, "crystals": 0.0, "souls": 0.0, "alloys": 0.0, "marks": 0.0
	}
	active_faction = "humans"
	current_wave = 1
	highest_wave_by_faction.clear()
	selected_start_wave_by_faction.clear()
	boss_trophies.clear()
	slaves_owned.clear()
	workplace_assignments.clear()
	# Start with Citadel Heart + 1 Wall Tesla Coil so lightning chains right from Wave 1 (up to 6 coils!)
	upgrade_levels = {"heart": 1, "n_tesla_towers": 1}
	buildings_built.clear()
	wall_tier = 1
	heroes_unlocked.clear()
	hero_branch.clear()
	loot_inventory.clear()
	hero_equipped.clear()
	artifacts_owned.clear()
	hero_placements.clear()
	placed_wall_towers.clear()
	auto_salvage_max_rarity = 0
	last_run_report = {}
	run_phase = "PRE_BATTLE"
	is_paused = false
	game_speed = 1.0
	_init_defaults()
	if emit_sig:
		state_changed.emit()

func _init_defaults() -> void:
	for fid in GameData.FACTIONS.keys():
		if not highest_wave_by_faction.has(fid): highest_wave_by_faction[fid] = 0
		if not selected_start_wave_by_faction.has(fid): selected_start_wave_by_faction[fid] = 1
		if not slaves_owned.has(fid): slaves_owned[fid] = 0
		if not boss_trophies.has(fid): boss_trophies[fid] = false

	if get_total_slaves() == 0:
		slaves_owned["humans"] = 2
		slaves_owned["orcs"] = 2
		slaves_owned["elves"] = 1

	for bid in GameData.BUILDINGS.keys():
		var bdef: Dictionary = GameData.BUILDINGS[bid]
		if not buildings_built.has(bid):
			buildings_built[bid] = bool(bdef.get("unlocked_default", false))
		if bool(bdef.get("workplace", false)) and not workplace_assignments.has(bid):
			workplace_assignments[bid] = {}

	# Migrate any legacy "farm" assignments safely into "abattoir"
	if workplace_assignments.has("farm"):
		workplace_assignments.erase("farm")

	if workplace_assignments.has("abattoir"):
		workplace_assignments.erase("abattoir")
	auto_assign_all_slaves()

	for hid in GameData.HEROES.keys():
		var hdef: Dictionary = GameData.HEROES[hid]
		if not heroes_unlocked.has(hid):
			heroes_unlocked[hid] = bool(hdef.get("unlocked_default", false))
		if not hero_branch.has(hid):
			hero_branch[hid] = ""
		if not hero_equipped.has(hid) or not (hero_equipped[hid] is Dictionary):
			hero_equipped[hid] = {}
		var eq_map: Dictionary = hero_equipped[hid]
		for slot in GameData.GEAR_SLOTS:
			if not eq_map.has(slot):
				eq_map[slot] = ""

	if not resources.has("corpses"):
		resources["corpses"] = 0.0
	recalc_gate_max_hp(true)

func _process(delta: float) -> void:
	if is_paused or in_title_screen: return
	if run_phase == "RUN_ACTIVE":
		var dt: float = delta * game_speed
		_prod_accum += dt
		if _prod_accum >= 1.0:
			var ticks: float = floor(_prod_accum)
			_prod_accum -= ticks
			_tick_workplaces(ticks)
			_tick_gate_regen(ticks)
	_save_accum += delta
	if _save_accum >= 25.0:
		_save_accum = 0.0
		save_to_slot("autosave", false)

func set_run_phase(phase: String) -> void:
	run_phase = phase
	run_phase_changed.emit(phase)
	state_changed.emit()

func can_upgrade_spiderweb_now() -> bool:
	return run_phase == "PRE_BATTLE"

# ==============================================================================
# CORPSE WAGON, TESLA COIL & HERO ARROW HELPERS
# ==============================================================================
func get_hero_ascension_level() -> int:
	return get_upgrade_level("e_hero_ascension")

func get_retinue_ascension_level() -> int:
	return get_upgrade_level("e_ret_ascension")

func get_tower_ascension_level() -> int:
	return get_upgrade_level("n_tower_ascension")

func has_dreadnought_wagons() -> bool:
	return get_upgrade_level("s_wagon_juggernaut") > 0

func has_orbital_spire() -> bool:
	return get_upgrade_level("n_orbital_spire") > 0

func has_rift_vacuum() -> bool:
	return get_upgrade_level("w_rift_vacuum") > 0

func get_skill_evo_level(skill_idx: int) -> int:
	if skill_idx == 0: return get_upgrade_level("e_skill_volley")
	if skill_idx == 1: return get_upgrade_level("n_skill_storm")
	if skill_idx == 2: return get_upgrade_level("e_skill_rally")
	if skill_idx == 3: return get_upgrade_level("s_skill_nets")
	return 0

func get_corpse_wagon_count() -> int:
	return 1 + get_upgrade_level("s_wagon_fleet")

func get_corpse_wagon_capacity() -> int:
	var caps: Array[int] = [5, 7, 10, 14, 18, 24, 32]
	var idx: int = clampi(get_upgrade_level("s_wagon_cap"), 0, caps.size() - 1)
	return caps[idx] + (60 if has_dreadnought_wagons() else 0)

func get_corpse_wagon_speed() -> float:
	var spd: float = 112.0 * (1.0 + float(get_upgrade_level("s_wagon_fleet")) * 0.15 + float(get_upgrade_level("s_shackles")) * 0.15 + float(get_upgrade_level("s_haulers")) * 0.25 + float(get_upgrade_level("x_sw_bridge")) * 0.25)
	if has_dreadnought_wagons(): spd *= 1.65
	if bool(boss_trophies.get("halflings", false)): spd *= 1.25
	return spd

func get_flesh_per_corpse() -> float:
	var base: float = 3.5 * (1.0 + float(get_upgrade_level("s_butchery")) * 0.35)
	if bool(boss_trophies.get("humans", false)): base *= 1.15
	return base

func deliver_corpses_from_wagon(count: int) -> float:
	var flesh_gained: float = float(count) * get_flesh_per_corpse()
	resources["corpses"] = float(resources.get("corpses", 0.0)) + float(count)
	resources["food"] = float(resources.get("food", 0.0)) + flesh_gained
	state_changed.emit()
	return flesh_gained


func get_max_wall_towers() -> int:
	return clampi(get_upgrade_level("n_tesla_towers"), 0, GameData.TESLA_WALL_SLOTS.size())

func get_placed_tower_count() -> int:
	return placed_wall_towers.size()

func get_remaining_wall_towers() -> int:
	return maxi(0, get_max_wall_towers() - placed_wall_towers.size())

func is_tower_type_unlocked(ttype: String) -> bool:
	if not GameData.WALL_TOWER_TYPES.has(ttype): return false
	var req: String = str(GameData.WALL_TOWER_TYPES[ttype].get("unlock_node", ""))
	if req == "": return true
	return get_upgrade_level(req) > 0

func get_tower_at_socket(sock_idx: int) -> String:
	return str(placed_wall_towers.get(str(sock_idx), ""))

func set_tower_at_socket(sock_idx: int, ttype: String) -> bool:
	var key: String = str(sock_idx)
	if ttype == "":
		if placed_wall_towers.has(key):
			placed_wall_towers.erase(key)
			state_changed.emit()
			return true
		return false
	if not is_tower_type_unlocked(ttype):
		return false
	if not placed_wall_towers.has(key) and placed_wall_towers.size() >= get_max_wall_towers():
		return false
	placed_wall_towers[key] = ttype
	state_changed.emit()
	return true

func move_tower_socket(from_idx: int, to_idx: int) -> bool:
	if from_idx == to_idx: return false
	var fk: String = str(from_idx); var tk: String = str(to_idx)
	if not placed_wall_towers.has(fk): return false
	var ftype: String = str(placed_wall_towers[fk])
	if placed_wall_towers.has(tk):
		var ttype: String = str(placed_wall_towers[tk])
		placed_wall_towers[fk] = ttype
		placed_wall_towers[tk] = ftype
	else:
		placed_wall_towers.erase(fk)
		placed_wall_towers[tk] = ftype
	state_changed.emit()
	return true

func get_hero_slot_idx(hid: String) -> int:
	return int(hero_placements.get(hid, -1))

func get_hero_at_slot(slot_idx: int) -> String:
	for hid in hero_placements.keys():
		if int(hero_placements[hid]) == slot_idx and bool(heroes_unlocked.get(hid, false)):
			return str(hid)
	return ""

func place_hero_at_slot(hid: String, slot_idx: int) -> bool:
	if not bool(heroes_unlocked.get(hid, false)): return false
	if slot_idx < 0 or slot_idx >= GameData.HERO_DEPLOY_SLOTS.size(): return false
	var occupant: String = get_hero_at_slot(slot_idx)
	var old_slot: int = get_hero_slot_idx(hid)
	if occupant != "" and occupant != hid:
		if old_slot >= 0:
			hero_placements[occupant] = old_slot # Cleanly swap the two heroes!
		else:
			hero_placements.erase(occupant)
	hero_placements[hid] = slot_idx
	state_changed.emit()
	return true

func unplace_hero(hid: String) -> void:
	if hero_placements.has(hid):
		hero_placements.erase(hid)
		state_changed.emit()

func get_unplaced_heroes() -> Array[String]:
	var out: Array[String] = []
	for hid in get_unlocked_hero_ids():
		if get_hero_slot_idx(hid) < 0:
			out.append(hid)
	return out

func auto_place_remaining_units() -> void:
	# Place any unplaced unlocked Heroes into free Hero pads
	var pref_slots: Dictionary = {"marksman": 0, "vanguard": 9, "weaver": 1, "corsair": 2}
	for hid in get_unplaced_heroes():
		var pref: int = int(pref_slots.get(hid, 0))
		if get_hero_at_slot(pref) == "":
			hero_placements[hid] = pref
		else:
			for si in range(GameData.HERO_DEPLOY_SLOTS.size()):
				if get_hero_at_slot(si) == "":
					hero_placements[hid] = si
					break
	# Place any unplaced available Wall Towers into free sockets (defaulting to Tesla)
	var rem: int = get_remaining_wall_towers()
	for ti in range(GameData.TESLA_WALL_SLOTS.size()):
		if rem <= 0: break
		if get_tower_at_socket(ti) == "":
			placed_wall_towers[str(ti)] = "tesla"
			rem -= 1
	state_changed.emit()

func has_legendary_unique(uid_key: String) -> bool:
	for hid in heroes_unlocked.keys():
		if not bool(heroes_unlocked[hid]): continue
		for slot in GameData.GEAR_SLOTS:
			var it: Dictionary = get_equipped_item(str(hid), slot)
			if not it.is_empty() and str(it.get("unique_id", "")) == uid_key:
				return true
	return false

func cycle_auto_salvage_filter() -> int:
	auto_salvage_max_rarity = (auto_salvage_max_rarity + 1) % 4
	state_changed.emit()
	save_to_slot("autosave", false)
	return auto_salvage_max_rarity

func get_auto_salvage_label() -> String:
	if auto_salvage_max_rarity == 1: return "Auto-Salvage: Common"
	if auto_salvage_max_rarity == 2: return "Auto-Salvage: <=Uncommon"
	if auto_salvage_max_rarity == 3: return "Auto-Salvage: <=Rare"
	return "Auto-Salvage: OFF"

func get_tesla_tower_count() -> int:
	return clampi(get_upgrade_level("n_tesla_towers"), 0, GameData.TESLA_WALL_SLOTS.size())

func get_tesla_chain_count() -> int:
	return 2 + get_upgrade_level("n_tesla_chains")

func get_tesla_damage_range() -> Vector2i:
	var v: int = get_upgrade_level("n_tesla_volts")
	var asc: int = get_tower_ascension_level()
	var mult: float = pow(2.2, float(asc))
	return Vector2i(int(round(float(10 + v * 18) * mult)), int(round(float(18 + v * 34) * mult)))

func get_tesla_cooldown() -> float:
	var v: int = get_upgrade_level("n_tesla_volts")
	var asc: int = get_tower_ascension_level()
	return maxf(0.28, 1.35 / ((1.0 + float(v) * 0.12) * (1.0 + float(asc) * 0.25)))

func get_hero_arrow_splits() -> int:
	# 0 = no split, 1 = splits into 2 shards, 2 = 3 shards, 3 = 4, 4 = 5!
	var lvl: int = get_upgrade_level("e_split_arrows")
	return (1 + lvl) if lvl > 0 else 0

func get_hero_bleed_level() -> int:
	return get_upgrade_level("e_bleed_barbs")

func get_hero_poison_level() -> int:
	return get_upgrade_level("e_venom_tips")

func _tick_workplaces(seconds: float) -> void:
	var rates: Dictionary = get_production_rates()
	# Separate Giant Dark Elf Butcher at the Abattoir (never uses slaves!)
	if bool(buildings_built.get("abattoir", false)) and float(resources.get("corpses", 0.0)) > 0.0:
		var butcher_rate: float = 0.55 * (1.0 + float(get_upgrade_level("s_butchery")) * 0.25)
		var burn: float = minf(float(resources["corpses"]), butcher_rate * seconds)
		resources["corpses"] = maxf(0.0, float(resources["corpses"]) - burn)
		resources["food"] = float(resources.get("food", 0.0)) + burn * get_flesh_per_corpse() * 1.45

	for r in rates.keys():
		var val: float = float(rates[r]) * seconds
		if val != 0.0:
			resources[r] = maxf(0.0, float(resources.get(r, 0.0)) + val)
	state_changed.emit()

func _tick_gate_regen(seconds: float) -> void:
	var regen: float = float(get_upgrade_level("n_masonry")) * 5.0
	if wall_tier >= 4: regen += 22.0
	if get_upgrade_level("n_aegis_key") > 0: regen += 60.0
	if wall_tier >= 5: regen += 250.0
	if bool(boss_trophies.get("lizards", false)): regen += 18.0
	if regen > 0.0 and gate_hp > 0.0 and gate_hp < gate_max_hp:
		gate_hp = minf(gate_max_hp, gate_hp + regen * seconds)

func is_well_fed() -> bool:
	return float(resources.get("food", 0.0)) >= 1.0

func is_starving() -> bool:
	return float(resources.get("food", 0.0)) <= 0.01

func get_food_shortage_speed_mult() -> float:
	return 0.62 if is_starving() else 1.0

func get_food_shortage_damage_mult() -> float:
	return 0.65 if is_starving() else 1.0

func get_workplace_speed_mult() -> float:
	var m: float = 1.0
	if is_well_fed(): m += 0.50
	m += float(get_upgrade_level("s_discipline")) * 0.14
	m += float(get_upgrade_level("s_haulers")) * 0.15
	m += float(get_upgrade_level("s_tithes")) * 0.10
	m += float(get_upgrade_level("s_thrall_stam")) * 0.20
	if get_upgrade_level("s_empire_key") > 0: m += 1.00
	m += float(get_upgrade_level("s_blood_forge")) * 1.20
	if bool(artifacts_owned.get("art_whip", false)): m += 0.40
	return m

func get_production_rates() -> Dictionary:
	var totals: Dictionary = {}
	var base_mult: float = get_workplace_speed_mult()
	var total_workers: int = get_total_assigned_slaves()

	for bid in workplace_assignments.keys():
		if not GameData.BUILDINGS.has(bid): continue
		if not bool(buildings_built.get(bid, false)): continue
		var bdef: Dictionary = GameData.BUILDINGS[bid]
		var produces: Dictionary = bdef.get("produces", {})
		var best_factions: Array = bdef.get("best_factions", [])
		var assigned: Dictionary = workplace_assignments[bid]
		var effective_power: float = 0.0
		for fid in assigned.keys():
			var cnt: int = int(assigned[fid])
			if cnt <= 0: continue
			effective_power += float(cnt) * (2.6 if best_factions.has(fid) else 1.0)
		if effective_power <= 0.0: continue

		for res_key in produces.keys():
			var amt: float = float(produces[res_key]) * effective_power * base_mult

			if res_key == "wood":
				if bool(boss_trophies.get("elves", false)): amt *= 1.30
				if bool(boss_trophies.get("orcs", false)): amt *= 1.30
			elif res_key == "stone" or res_key == "iron":
				amt *= (1.0 + float(get_upgrade_level("n_kilns")) * 0.15 + float(get_upgrade_level("x_nw_bridge")) * 0.15)
				if res_key == "stone" and bool(boss_trophies.get("orcs", false)): amt *= 1.30
				if res_key == "iron" and bool(boss_trophies.get("dwarves", false)): amt *= 1.35
			elif res_key == "aluminum":
				amt *= (1.0 + float(get_upgrade_level("n_bauxite")) * 0.20 + float(get_upgrade_level("s_foundry_oc")) * 0.25)
				if bool(boss_trophies.get("dwarves", false)): amt *= 1.35
			elif res_key == "titanium" or res_key == "alloys":
				amt *= (1.0 + float(get_upgrade_level("n_ti_shafts")) * 0.22 + float(get_upgrade_level("s_foundry_oc")) * 0.25 + float(get_upgrade_level("x_nw_bridge")) * 0.15)
				if res_key == "titanium" and bool(boss_trophies.get("dwarves", false)): amt *= 1.35
			elif res_key == "crystals" or res_key == "souls":
				amt *= (1.0 + float(get_upgrade_level("s_deep_drills")) * 0.25)
				if res_key == "crystals" and bool(boss_trophies.get("dungeon", false)): amt *= 1.40
				if res_key == "souls" and bool(boss_trophies.get("demons", false)): amt *= 1.50
			elif res_key == "gold":
				amt *= (1.0 + float(get_upgrade_level("s_tithes")) * 0.20)

			if (res_key == "aluminum" or res_key == "titanium" or res_key == "alloys") and bool(artifacts_owned.get("art_alloy_blueprint", false)):
				amt *= 1.60
			totals[res_key] = float(totals.get(res_key, 0.0)) + amt

	if total_workers > 0:
		var upkeep_per: float = maxf(0.06, 0.20 - float(get_upgrade_level("s_butchery")) * 0.025)
		totals["food"] = float(totals.get("food", 0.0)) - float(total_workers) * upkeep_per
	return totals

func get_upgrade_level(node_id: String) -> int:
	return int(upgrade_levels.get(node_id, 0))

func get_unlocked_node_count() -> int:
	var c: int = 0
	for k in upgrade_levels.keys():
		if int(upgrade_levels[k]) > 0: c += 1
	return c

func get_unlocked_hero_ids() -> Array[String]:
	var out: Array[String] = []
	for hid in GameData.HEROES.keys():
		if bool(heroes_unlocked.get(hid, false)): out.append(str(hid))
	return out

func get_gear_drop_chance() -> float:
	# Tightened drop rates: regular enemies rarely drop gear (1.5% base -> max 10%)
	return clampf(0.015 + float(get_upgrade_level("w_scouts")) * 0.008 + float(get_upgrade_level("w_relic_hunt")) * 0.012, 0.015, 0.10)

func get_gear_rarity_luck() -> float:
	return minf(1.25, float(get_upgrade_level("w_relic_hunt")) * 0.08 + float(get_upgrade_level("w_leg_drops")) * 0.15 + (0.28 if has_rift_vacuum() else 0.0))

func get_max_slaves() -> int:
	var cap: int = 10 + get_upgrade_level("s_pens") * 10 + get_upgrade_level("s_grand_auction") * 20
	if get_upgrade_level("s_empire_key") > 0: cap += 50
	return cap

func get_hauler_count() -> int:
	return 2 + int(floor(float(get_upgrade_level("s_pens")) / 2.0)) + get_upgrade_level("s_thrall_stam") * 2

func get_hauler_speed() -> float:
	var spd: float = 128.0 * (1.0 + float(get_upgrade_level("s_haulers")) * 0.25 + float(get_upgrade_level("s_shackles")) * 0.15 + float(get_upgrade_level("x_sw_bridge")) * 0.25)
	if has_dreadnought_wagons(): spd *= 1.65
	if bool(boss_trophies.get("halflings", false)): spd *= 1.25
	return spd

func get_capture_chance() -> float:
	# Tightened captive rate: 6% base -> max 40% (Iron Nets multiplies to cap 55%)
	var c: float = 0.06 + float(get_upgrade_level("s_nets")) * 0.03 + float(get_upgrade_level("s_shackles")) * 0.025 + float(get_upgrade_level("x_se_bridge")) * 0.03
	if bool(heroes_unlocked.get("corsair", false)):
		c += 0.03
		if str(hero_branch.get("corsair", "")) == "slavemaster": c += 0.06
	for hid in heroes_unlocked.keys():
		if bool(heroes_unlocked[hid]): c += float(get_hero_gear_bonuses(str(hid))["capture_bonus"]) * 0.5
	if bool(artifacts_owned.get("art_shackles", false)): c += 0.05
	return clampf(c, 0.03, 0.40)

func get_loot_mult() -> float:
	var m: float = 1.0 + float(get_upgrade_level("w_scouts")) * 0.20 + float(get_upgrade_level("w_warchest")) * 0.30 + float(get_upgrade_level("w_leg_drops")) * 0.25 + float(get_upgrade_level("x_sw_bridge")) * 0.25
	if get_upgrade_level("w_conqueror_key") > 0: m += 1.00
	m += float(get_upgrade_level("s_blood_forge")) * 0.80
	if bool(boss_trophies.get("halflings", false)): m += 0.20
	if str(hero_branch.get("corsair", "")) == "plunder": m += 0.25
	for hid in heroes_unlocked.keys():
		if bool(heroes_unlocked[hid]): m += float(get_hero_gear_bonuses(str(hid))["loot_bonus"])
	if bool(artifacts_owned.get("art_rift_crown", false)): m += 0.50
	return m

func get_retinue_cap() -> int:
	return 1 + get_upgrade_level("e_retinue_cap") + get_upgrade_level("e_veterans")

func get_retinue_hp_mult() -> float:
	var m: float = 1.0 + float(get_upgrade_level("e_drills")) * 0.15 + float(get_upgrade_level("e_retinue_cap")) * 0.25 + float(get_upgrade_level("e_ret_plate")) * 0.30 + float(get_upgrade_level("x_ne_bridge")) * 0.20 + float(wall_tier - 1) * 0.20
	if get_upgrade_level("n_aegis_key") > 0: m += 0.35
	m += float(get_retinue_ascension_level()) * 1.50
	return m

func get_retinue_speed_mult() -> float:
	return (1.0 + float(get_upgrade_level("e_drills")) * 0.12) * get_food_shortage_speed_mult()

# ==============================================================================
# ARPG RNG LOOT INVENTORY + CRAFTABLE BLUEPRINTS
# ==============================================================================
func get_item_by_uid(uid: String) -> Dictionary:
	if uid == "": return {}
	for it in loot_inventory:
		if str(it.get("uid", "")) == uid: return it
	return {}

func get_equipped_item_uid(hid: String, slot: String) -> String:
	if not hero_equipped.has(hid): return ""
	return str(hero_equipped[hid].get(slot, ""))

func get_equipped_item(hid: String, slot: String) -> Dictionary:
	return get_item_by_uid(get_equipped_item_uid(hid, slot))

func get_hero_slot_tier(hid: String, slot: String) -> int:
	var it: Dictionary = get_equipped_item(hid, slot)
	return 0 if it.is_empty() else int(it.get("tier", 1))

func get_items_for_hero_slot(hid: String, slot: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for it in loot_inventory:
		if str(it.get("hero", "")) == hid and str(it.get("slot", "")) == slot: out.append(it)
	out.sort_custom(func(a, b): return int(a.get("power", 0)) > int(b.get("power", 0)))
	return out

func add_loot_item(item: Dictionary, auto_equip_if_empty: bool = true) -> bool:
	var hid: String = str(item["hero"]); var slot: String = str(item["slot"])
	var eq_empty: bool = (get_equipped_item_uid(hid, slot) == "")
	var r: int = int(item.get("rarity", 1))
	# Auto-Salvage Rarity Filter (never destroys items if the Hero's slot is empty!)
	if not eq_empty and auto_salvage_max_rarity > 0 and r <= auto_salvage_max_rarity:
		_grant_salvage_resources(r)
		state_changed.emit()
		return false
	loot_inventory.append(item)
	if auto_equip_if_empty and eq_empty:
		hero_equipped[hid][slot] = str(item["uid"])
		recalc_gate_max_hp(false)
	state_changed.emit()
	return true

func _grant_salvage_resources(r: int) -> void:
	var salv_m: float = 1.0 + float(get_upgrade_level("w_salvage")) * 0.25
	resources["gold"] = float(resources["gold"]) + float(12 * r * r) * salv_m
	if r <= 2: resources["iron"] = float(resources["iron"]) + float(6 * r) * salv_m
	elif r == 3: resources["aluminum"] = float(resources["aluminum"]) + 8.0 * salv_m
	elif r == 4:
		resources["titanium"] = float(resources["titanium"]) + 8.0 * salv_m
		resources["crystals"] = float(resources["crystals"]) + 5.0 * salv_m
	else:
		resources["alloys"] = float(resources["alloys"]) + 10.0 * salv_m
		resources["souls"] = float(resources["souls"]) + 8.0 * salv_m

func equip_item_uid(hid: String, slot: String, uid: String) -> void:
	if uid == "": hero_equipped[hid][slot] = ""
	else:
		var it: Dictionary = get_item_by_uid(uid)
		if not it.is_empty() and str(it["hero"]) == hid and str(it["slot"]) == slot:
			hero_equipped[hid][slot] = uid
	recalc_gate_max_hp(false)
	state_changed.emit()
	save_to_slot("autosave", false)

func salvage_item_uid(uid: String) -> bool:
	var it: Dictionary = get_item_by_uid(uid)
	if it.is_empty(): return false
	if get_equipped_item_uid(str(it["hero"]), str(it["slot"])) == uid: return false
	_grant_salvage_resources(int(it.get("rarity", 1)))
	loot_inventory.erase(it)
	state_changed.emit()
	save_to_slot("autosave", false)
	return true

func salvage_unequipped_for_slot(hid: String, slot: String) -> int:
	var eq_uid: String = get_equipped_item_uid(hid, slot)
	var to_salvage: Array[String] = []
	for it in loot_inventory:
		var u: String = str(it.get("uid", ""))
		if str(it["hero"]) == hid and str(it["slot"]) == slot and u != eq_uid: to_salvage.append(u)
	var cnt: int = 0
	for u in to_salvage:
		if salvage_item_uid(u): cnt += 1
	if cnt > 0:
		notification_pushed.emit("Salvaged %d spare %s drops into Gold & Metals!" % [cnt, str(GameData.SLOT_LABELS[slot])], Color("#fbbf24"))
	return cnt

func temper_item_uid(uid: String) -> bool:
	if not bool(buildings_built.get("forge", false)):
		notification_pushed.emit("Build Citadel Forge in Spiderweb North Spoke to Temper gear!", Color("#f87171"))
		return false
	var it: Dictionary = get_item_by_uid(uid)
	if it.is_empty(): return false
	var lvl: int = int(it.get("temper", 0))
	var cost: Dictionary = {"aluminum": 10 * (lvl + 1), "titanium": 6 * (lvl + 1), "alloys": 4 * (lvl + 1)}
	if not spend(cost): return false
	it["temper"] = lvl + 1
	it["power"] = GameData.compute_item_power(it)
	recalc_gate_max_hp(false)
	notification_pushed.emit("Tempered %s to +%d!" % [str(it["name"]), lvl + 1], Color("#fbbf24"))
	state_changed.emit()
	save_to_slot("autosave", false)
	return true

func craft_blueprint(bp_id: String) -> bool:
	if not bool(buildings_built.get("forge", false)): return false
	var bp: Dictionary = GameData.get_blueprint_def(bp_id)
	if bp.is_empty() or not spend(bp["cost"]): return false
	var item: Dictionary = bp.duplicate(true)
	item["uid"] = "craft_%d_%d" % [Time.get_ticks_usec(), randi() % 100000]
	item["source"] = "CRAFTED"; item["item_level"] = current_wave; item["temper"] = 0
	item["power"] = GameData.compute_item_power(item)
	loot_inventory.append(item)
	hero_equipped[str(item["hero"])][str(item["slot"])] = str(item["uid"])
	recalc_gate_max_hp(false)
	notification_pushed.emit("Crafted & Equipped %s!" % str(item["name"]), Color("#38bdf8"))
	state_changed.emit()
	save_to_slot("autosave", false)
	return true

func get_hero_gear_bonuses(hid: String) -> Dictionary:
	var out: Dictionary = {
		"min_dmg": 0, "max_dmg": 0, "crit": 0.0, "crit_mult": 0.0, "armor_pen": 0.0,
		"spd_bonus": 0.0, "range_bonus": 0.0, "aoe_bonus": 0.0, "retinue_hp": 0,
		"gate_hp": 0, "capture_bonus": 0.0, "loot_bonus": 0.0
	}
	var temper_mastery: float = 1.0 + float(get_upgrade_level("n_tempering")) * 0.15
	for slot in GameData.GEAR_SLOTS:
		var it: Dictionary = get_equipped_item(hid, slot)
		if it.is_empty(): continue
		var tmp: int = int(it.get("temper", 0))
		var tmp_mult: float = (1.0 + float(tmp) * 0.25) * temper_mastery
		out["min_dmg"] = int(out["min_dmg"]) + int(round(float(it.get("min_dmg", 0)) * tmp_mult))
		out["max_dmg"] = int(out["max_dmg"]) + int(round(float(it.get("max_dmg", 0)) * tmp_mult))
		out["crit"] = float(out["crit"]) + float(it.get("crit", 0.0))
		out["crit_mult"] = float(out["crit_mult"]) + float(it.get("crit_mult", 0.0))
		out["armor_pen"] = float(out["armor_pen"]) + float(it.get("armor_pen", 0.0))
		out["spd_bonus"] = float(out["spd_bonus"]) + float(it.get("spd_bonus", 0.0))
		out["range_bonus"] = float(out["range_bonus"]) + float(it.get("range_bonus", 0.0))
		out["aoe_bonus"] = float(out["aoe_bonus"]) + float(it.get("aoe_bonus", 0.0))
		out["retinue_hp"] = int(out["retinue_hp"]) + int(round(float(it.get("retinue_hp", 0)) * (1.0 + float(tmp) * 0.20)))
		out["gate_hp"] = int(out["gate_hp"]) + int(round(float(it.get("gate_hp", 0)) * (1.0 + float(tmp) * 0.20)))
		out["capture_bonus"] = float(out["capture_bonus"]) + float(it.get("capture_bonus", 0.0))
		out["loot_bonus"] = float(out["loot_bonus"]) + float(it.get("loot_bonus", 0.0))
	return out

func get_hero_damage_range(hid: String, is_retinue: bool = false) -> Vector2i:
	var hdef: Dictionary = GameData.HEROES[hid]
	var min_d: int = int(hdef["retinue_min_dmg"]) if is_retinue else int(hdef["base_min_dmg"])
	var max_d: int = int(hdef["retinue_max_dmg"]) if is_retinue else int(hdef["base_max_dmg"])

	var sharp: int = get_upgrade_level("e_sharpen")
	min_d += sharp * 4; max_d += sharp * 8
	min_d += get_upgrade_level("x_ne_bridge") * 15; max_d += get_upgrade_level("x_ne_bridge") * 30
	min_d += get_upgrade_level("e_lethal") * 20; max_d += get_upgrade_level("e_lethal") * 40
	if is_retinue:
		min_d += get_upgrade_level("e_ret_plate") * 8; max_d += get_upgrade_level("e_ret_plate") * 16
		min_d += get_upgrade_level("e_heavy_caliber") * 18; max_d += get_upgrade_level("e_heavy_caliber") * 35
		min_d += get_upgrade_level("e_mythic_arms") * 35; max_d += get_upgrade_level("e_mythic_arms") * 65
		if get_upgrade_level("e_overlord_key") > 0: min_d += 100; max_d += 200
		var rasc: int = get_retinue_ascension_level()
		if rasc > 0: min_d += rasc * 140; max_d += rasc * 280
	else:
		min_d += get_upgrade_level("e_heavy_caliber") * 45; max_d += get_upgrade_level("e_heavy_caliber") * 85
		min_d += get_upgrade_level("e_mythic_arms") * 90; max_d += get_upgrade_level("e_mythic_arms") * 170
		if get_upgrade_level("e_overlord_key") > 0: min_d += 250; max_d += 500
		var hasc: int = get_hero_ascension_level()
		if hasc > 0: min_d += hasc * 450; max_d += hasc * 900

	if hid == "weaver":
		var ar: int = get_upgrade_level("e_arcane_res")
		min_d += ar * (12 if is_retinue else 25); max_d += ar * (22 if is_retinue else 45)

	var gbon: Dictionary = get_hero_gear_bonuses(hid)
	if is_retinue:
		min_d += int(floor(float(gbon["min_dmg"]) / 3.0))
		max_d += int(floor(float(gbon["max_dmg"]) / 3.0))
	else:
		min_d += int(gbon["min_dmg"]); max_d += int(gbon["max_dmg"])

	var br_id: String = str(hero_branch.get(hid, ""))
	if br_id != "":
		for b in hdef.get("branches", []):
			if str(b["id"]) == br_id:
				if is_retinue:
					min_d += int(floor(float(b["min_bonus"]) / 3.0)); max_d += int(floor(float(b["max_bonus"]) / 3.0))
				else:
					min_d += int(b["min_bonus"]); max_d += int(b["max_bonus"])
				break

	if bool(boss_trophies.get("humans", false)): min_d += 5; max_d += 10
	if bool(boss_trophies.get("dungeon", false)) and hid == "weaver": min_d += 25; max_d += 50
	if bool(boss_trophies.get("demons", false)): min_d += 50; max_d += 100

	for art in GameData.ARTIFACTS:
		var aid: String = str(art["id"])
		if bool(artifacts_owned.get(aid, false)) and str(art["effect"]) == "flat_dmg":
			var a_min: int = int(art["min_val"]); var a_max: int = int(art["max_val"])
			if is_retinue: min_d += int(floor(float(a_min) / 2.0)); max_d += int(floor(float(a_max) / 2.0))
			else: min_d += a_min; max_d += a_max
	var f_dmg_m: float = get_food_shortage_damage_mult()
	if f_dmg_m < 1.0:
		min_d = maxi(1, int(round(float(min_d) * f_dmg_m)))
		max_d = maxi(min_d, int(round(float(max_d) * f_dmg_m)))
	return Vector2i(min_d, max_d)

func get_hero_combat_stats(hid: String) -> Dictionary:
	var hdef: Dictionary = GameData.HEROES[hid]
	var gbon: Dictionary = get_hero_gear_bonuses(hid)
	var cd: float = float(hdef["cooldown"])
	var crit: float = float(hdef["crit_chance"]) + float(gbon["crit"])
	var crit_mult: float = 2.0 + float(gbon["crit_mult"])
	var armor_pen: float = float(gbon["armor_pen"])
	var aoe: float = float(hdef["aoe"]) + float(gbon["aoe_bonus"])
	var rng: float = float(hdef["range"]) + float(gbon["range_bonus"])

	crit += float(get_upgrade_level("e_precision")) * 0.04 + float(get_upgrade_level("e_lethal")) * 0.05
	rng += float(get_upgrade_level("n_parapets")) * 25.0 + float(get_upgrade_level("e_precision")) * 15.0
	if aoe > 0.0: aoe += float(get_upgrade_level("e_arcane_res")) * 14.0

	var spd_mult: float = 1.0 + float(gbon["spd_bonus"]) + float(get_upgrade_level("n_parapets")) * 0.06 + float(get_upgrade_level("e_reload")) * 0.07 + float(get_upgrade_level("x_se_bridge")) * 0.10
	if wall_tier >= 3: spd_mult += 0.10
	if get_upgrade_level("e_overlord_key") > 0: spd_mult += 0.25
	if bool(boss_trophies.get("elves", false)): spd_mult += 0.10
	cd = cd / spd_mult

	var br_id: String = str(hero_branch.get(hid, ""))
	if br_id != "":
		for b in hdef.get("branches", []):
			if str(b["id"]) == br_id:
				cd *= float(b["cd_mult"]); crit += float(b["crit_bonus"]); aoe += float(b["aoe_bonus"]); break

	return {
		"cooldown": maxf(0.18, cd / get_food_shortage_speed_mult()), "crit": clampf(crit, 0.0, 0.90), "crit_mult": crit_mult,
		"armor_pen": clampf(armor_pen, 0.0, 0.85), "aoe": aoe, "range": rng, "branch": br_id,
		"weapon_tier": get_hero_slot_tier(hid, "weapon"), "armor_tier": get_hero_slot_tier(hid, "armor"),
		"helm_tier": get_hero_slot_tier(hid, "helm"), "gloves_tier": get_hero_slot_tier(hid, "gloves"),
		"relic_tier": get_hero_slot_tier(hid, "relic"), "retinue_hp_bonus": int(gbon["retinue_hp"])
	}

func get_retinue_combat_stats(hid: String) -> Dictionary:
	var hdef: Dictionary = GameData.HEROES[hid]
	var hero_st: Dictionary = get_hero_combat_stats(hid)
	var r_dmg: Vector2i = get_hero_damage_range(hid, true)
	var max_hp: float = (float(hdef["retinue_hp"]) + float(hero_st["retinue_hp_bonus"])) * get_retinue_hp_mult()
	var r_speed: float = float(hdef["retinue_speed"]) * get_retinue_speed_mult()
	var respawn_sec: float = maxf(2.5, 6.0 - float(get_upgrade_level("e_veterans")) * 1.5)
	return {
		"name": str(hdef["retinue_name"]), "style": str(hdef["retinue_style"]),
		"count": get_retinue_cap(), "max_hp": max_hp, "speed": r_speed,
		"range": float(hdef["retinue_range"]), "min_dmg": r_dmg.x, "max_dmg": r_dmg.y,
		"cooldown": float(hero_st["cooldown"]) * 1.15,
		"crit": clampf(float(hero_st["crit"]) * 0.55, 0.0, 0.90),
		"crit_mult": float(hero_st["crit_mult"]),
		"armor_pen": clampf(float(hero_st["armor_pen"]) * 0.50, 0.0, 0.85),
		"aoe": float(hero_st["aoe"]) * 0.60,
		"respawn_sec": respawn_sec,
		"branch": str(hero_st["branch"]), "weapon_tier": int(hero_st["weapon_tier"]),
		"ascension_lvl": get_retinue_ascension_level()
	}

func get_total_slaves() -> int:
	var total: int = 0
	for fid in slaves_owned.keys(): total += int(slaves_owned[fid])
	return total

func get_assigned_slaves_for_faction(fid: String) -> int:
	var total: int = 0
	for bid in workplace_assignments.keys(): total += int(workplace_assignments[bid].get(fid, 0))
	return total

func get_total_assigned_slaves() -> int:
	var total: int = 0
	for bid in workplace_assignments.keys():
		if str(bid) == "abattoir": continue
		var d: Dictionary = workplace_assignments[bid]
		for fid in d.keys(): total += int(d[fid])
	return total

func get_idle_slaves(fid: String) -> int:
	return maxi(0, int(slaves_owned.get(fid, 0)) - get_assigned_slaves_for_faction(fid))

func auto_assign_all_slaves() -> void:
	var wp_ids: Array[String] = []
	for bid in GameData.BUILDINGS.keys():
		var bdef: Dictionary = GameData.BUILDINGS[bid]
		if bool(bdef.get("workplace", false)) and bool(buildings_built.get(bid, false)):
			if not workplace_assignments.has(bid):
				workplace_assignments[bid] = {}
			wp_ids.append(str(bid))
	if wp_ids.is_empty(): return
	for fid in GameData.FACTIONS.keys():
		var idle: int = get_idle_slaves(str(fid))
		if idle <= 0: continue
		var chosen: String = ""
		var bonus_list: Array = GameData.FACTIONS[fid].get("bonus_workplaces", [])
		for b_cand in bonus_list:
			if wp_ids.has(str(b_cand)):
				chosen = str(b_cand)
				break
		if chosen == "":
			var best_n: int = 999999
			for wid in wp_ids:
				var d_w: Dictionary = workplace_assignments[wid]
				var tot_w: int = 0
				for k_f in d_w.keys(): tot_w += int(d_w[k_f])
				if tot_w < best_n:
					best_n = tot_w
					chosen = wid
		if chosen != "":
			var d_target: Dictionary = workplace_assignments[chosen]
			d_target[fid] = int(d_target.get(fid, 0)) + idle

func add_captive(fid: String, amount: int = 1) -> bool:
	var cap: int = get_max_slaves()
	var current: int = get_total_slaves()
	if current >= cap:
		resources["gold"] = float(resources["gold"]) + float(amount) * 6.0
		if bool(buildings_built.get("market", false)):
			resources["marks"] = float(resources["marks"]) + float(amount) * 1.0
		state_changed.emit()
		return false
	var to_add: int = mini(amount, cap - current)
	slaves_owned[fid] = int(slaves_owned.get(fid, 0)) + to_add
	auto_assign_all_slaves()
	state_changed.emit()
	return true

func assign_worker(bid: String, fid: String, delta: int) -> void:
	if not bool(buildings_built.get(bid, false)) or not workplace_assignments.has(bid): return
	var d: Dictionary = workplace_assignments[bid]
	var cur: int = int(d.get(fid, 0))
	if delta > 0:
		var add_amt: int = mini(delta, get_idle_slaves(fid))
		if add_amt > 0: d[fid] = cur + add_amt
	elif delta < 0:
		var rem_amt: int = mini(-delta, cur)
		if rem_amt > 0: d[fid] = cur - rem_amt
	state_changed.emit()

func sell_captives(fid: String, count: int) -> bool:
	var owned: int = int(slaves_owned.get(fid, 0))
	if owned < count or count <= 0: return false
	var idle: int = get_idle_slaves(fid)
	var need_unassign: int = maxi(0, count - idle)
	if need_unassign > 0:
		for bid in workplace_assignments.keys():
			if need_unassign <= 0: break
			var d: Dictionary = workplace_assignments[bid]
			var here: int = int(d.get(fid, 0))
			if here > 0:
				var take: int = mini(here, need_unassign)
				d[fid] = here - take; need_unassign -= take
	slaves_owned[fid] = owned - count
	var tier_mult: float = 1.0
	if fid == "dwarves" or fid == "lizards": tier_mult = 2.0
	elif fid == "dungeon": tier_mult = 3.0
	elif fid == "demons": tier_mult = 4.0
	var sale_bonus: float = 1.0 + float(get_upgrade_level("s_arbitrage")) * 0.25 + float(get_upgrade_level("s_grand_auction")) * 0.35
	var marks_gained: float = float(count) * 2.0 * tier_mult * sale_bonus
	var gold_gained: float = float(count) * 14.0 * tier_mult * sale_bonus
	resources["marks"] = float(resources["marks"]) + marks_gained
	resources["gold"] = float(resources["gold"]) + gold_gained
	notification_pushed.emit("Sold %d captives for +%d Marks & +%d Gold" % [count, int(marks_gained), int(gold_gained)], Color("#fbbf24"))
	state_changed.emit()
	return true

func can_afford(cost: Dictionary) -> bool:
	for k in cost.keys():
		if float(resources.get(k, 0.0)) < float(cost[k]): return false
	return true

func spend(cost: Dictionary) -> bool:
	if not can_afford(cost): return false
	for k in cost.keys(): resources[k] = float(resources[k]) - float(cost[k])
	state_changed.emit()
	return true

func get_scaled_node_cost(node_def: Dictionary) -> Dictionary:
	var lvl: int = get_upgrade_level(str(node_def["id"]))
	# Super-exponential curve: affordable early, climbing to truly massive late-game investments!
	var base_exp: float = 3.2 if bool(node_def.get("ascension", false)) else 2.28
	var mult: float = pow(base_exp, float(lvl)) * (1.0 + 0.35 * float(lvl * lvl))
	var out: Dictionary = {}
	var base_cost: Dictionary = node_def.get("cost", {})
	for k in base_cost.keys():
		out[k] = int(ceil(float(base_cost[k]) * mult))
	return out

func is_node_unlocked(node_def: Dictionary) -> bool:
	var parents: Array = node_def.get("parents", [])
	if parents.is_empty(): return true
	for p in parents:
		if get_upgrade_level(str(p)) > 0: return true
	return false

func buy_spiderweb_node(node_id: String) -> bool:
	if not can_upgrade_spiderweb_now():
		notification_pushed.emit("Spiderweb Tree is available in the Before-Battle Citadel Hub!", Color("#f87171"))
		return false
	var ndef: Dictionary = GameData.get_node_def(node_id)
	if ndef.is_empty(): return false
	var lvl: int = get_upgrade_level(node_id)
	var max_l: int = int(ndef.get("max_level", 1))
	if lvl >= max_l or not is_node_unlocked(ndef): return false
	var cost: Dictionary = get_scaled_node_cost(ndef)
	if not spend(cost): return false

	upgrade_levels[node_id] = lvl + 1
	if ndef.has("visual_building"):
		var bid: String = str(ndef["visual_building"])
		buildings_built[bid] = true
		visual_upgrade_unlocked.emit(bid)
		notification_pushed.emit("Constructed %s in Citadel!" % str(GameData.BUILDINGS[bid]["name"]), Color("#38bdf8"))
	if ndef.has("visual_wall_tier"):
		wall_tier = maxi(wall_tier, int(ndef["visual_wall_tier"]))
		visual_upgrade_unlocked.emit("wall_tier_%d" % wall_tier)
		notification_pushed.emit("Curtain Wall Upgraded to Tier %d!" % wall_tier, Color("#a855f7"))
	if ndef.has("unlock_hero"):
		var hid: String = str(ndef["unlock_hero"])
		heroes_unlocked[hid] = true
		visual_upgrade_unlocked.emit("hero_" + hid)
		notification_pushed.emit("Hero Recruited: %s!" % str(GameData.HEROES[hid]["name"]), Color("#f472b6"))
	if node_id == "n_tesla_towers":
		visual_upgrade_unlocked.emit("tesla_%d" % (lvl + 1))
		notification_pushed.emit("Tesla Arc-Coil Tower #%d Mounted on Wall!" % (lvl + 1), Color("#38bdf8"))
	if ndef.has("unlock_faction"):
		notification_pushed.emit("New Biome Portal Destination Unlocked!", Color("#4ade80"))

	recalc_gate_max_hp(node_id == "n_stone_walls" or node_id == "n_masonry" or ndef.has("visual_wall_tier") or node_id == "n_aegis_key")
	state_changed.emit()
	save_to_slot("autosave", false)
	return true

func recalc_gate_max_hp(heal_diff: bool = false) -> void:
	var old_max: float = gate_max_hp
	var base: float = 750.0 + float(get_upgrade_level("n_stone_walls")) * 250.0 + float(get_upgrade_level("x_nw_bridge")) * 500.0
	if wall_tier >= 2: base += 1200.0
	if wall_tier >= 3: base += 3000.0
	if wall_tier >= 4: base += 8000.0
	if wall_tier >= 5: base += 40000.0
	if get_upgrade_level("n_aegis_key") > 0: base += 10000.0
	for hid in heroes_unlocked.keys():
		if bool(heroes_unlocked[hid]): base += float(get_hero_gear_bonuses(str(hid))["gate_hp"])
	base *= (1.0 + float(get_upgrade_level("n_masonry")) * 0.15)
	if bool(boss_trophies.get("lizards", false)): base *= 1.25
	gate_max_hp = base
	if heal_diff: gate_hp = minf(gate_max_hp, gate_hp + maxf(0.0, gate_max_hp - old_max) + 150.0)
	else: gate_hp = minf(gate_hp, gate_max_hp)

func is_faction_unlocked(fid: String) -> bool:
	var req_wave: int = int(GameData.FACTIONS[fid].get("unlock_wave", 0))
	if req_wave <= 0: return true
	if (fid == "dwarves" or fid == "lizards") and get_upgrade_level("w_dwarves") > 0: return true
	if fid == "dungeon" and get_upgrade_level("w_dungeon") > 0: return true
	if fid == "demons" and get_upgrade_level("w_demons") > 0: return true
	var best_any: int = 0
	for k in highest_wave_by_faction.keys(): best_any = maxi(best_any, int(highest_wave_by_faction[k]))
	return best_any >= req_wave

func set_target_biome(fid: String, reset_wave: bool = true) -> bool:
	if not is_faction_unlocked(fid): return false
	active_faction = fid
	if reset_wave:
		current_wave = get_selected_checkpoint(fid)
	gate_hp = gate_max_hp
	faction_changed.emit(fid)
	state_changed.emit()
	save_to_slot("autosave", false)
	return true

func get_unlocked_checkpoints(fid: String) -> Array[int]:
	var out: Array[int] = [1]
	var best: int = int(highest_wave_by_faction.get(fid, 0))
	var cp: int = 5
	while cp <= best:
		out.append(cp)
		cp += 5
	return out

func get_selected_checkpoint(fid: String) -> int:
	var cps: Array[int] = get_unlocked_checkpoints(fid)
	var sel: int = int(selected_start_wave_by_faction.get(fid, 1))
	if not cps.has(sel):
		sel = cps[cps.size() - 1]
		selected_start_wave_by_faction[fid] = sel
	return sel

func set_start_checkpoint(fid: String, wave: int) -> void:
	var cps: Array[int] = get_unlocked_checkpoints(fid)
	if cps.has(wave):
		selected_start_wave_by_faction[fid] = wave
		if fid == active_faction and run_phase == "PRE_BATTLE":
			current_wave = wave
		state_changed.emit()

func cycle_retinue_stance() -> String:
	if retinue_stance == "hunt": retinue_stance = "guard"
	elif retinue_stance == "guard": retinue_stance = "skirmish"
	else: retinue_stance = "hunt"
	state_changed.emit()
	return retinue_stance

func cycle_start_checkpoint(fid: String, step: int) -> void:
	var cps: Array[int] = get_unlocked_checkpoints(fid)
	if cps.size() <= 1: return
	var cur: int = get_selected_checkpoint(fid)
	var idx: int = cps.find(cur)
	if idx < 0: idx = 0
	var next_idx: int = (idx + step + cps.size()) % cps.size()
	set_start_checkpoint(fid, cps[next_idx])

func sacrifice_captive_for_flesh() -> bool:
	# Emergency Dark Elf fallback: sacrifice 1 captive at the Abattoir for +28 Flesh
	for fid in GameData.FACTIONS.keys():
		var owned: int = int(slaves_owned.get(fid, 0))
		if owned > 0:
			var idle: int = get_idle_slaves(str(fid))
			if idle <= 0:
				for bid in workplace_assignments.keys():
					var d: Dictionary = workplace_assignments[bid]
					if int(d.get(fid, 0)) > 0:
						d[fid] = int(d[fid]) - 1
						break
			slaves_owned[fid] = owned - 1
			var flesh_gain: float = 28.0 * (1.0 + float(get_upgrade_level("s_butchery")) * 0.25)
			resources["food"] = float(resources.get("food", 0.0)) + flesh_gain
			notification_pushed.emit("Sacrificed 1 %s captive at Abattoir (+%d Flesh)!" % [str(fid).capitalize(), int(round(flesh_gain))], Color("#f87171"))
			state_changed.emit()
			save_to_slot("autosave", false)
			return true
	return false


func select_hero_branch(hid: String, branch_id: String) -> bool:
	if get_upgrade_level("e_advancement") <= 0: return false
	hero_branch[hid] = branch_id
	notification_pushed.emit("%s advanced — New Projectile Unlocked!" % str(GameData.HEROES[hid]["name"]), Color("#e879f9"))
	state_changed.emit()
	save_to_slot("autosave", false)
	return true

func buy_artifact(art_id: String) -> bool:
	if bool(artifacts_owned.get(art_id, false)): return false
	var adef: Dictionary = GameData.get_artifact_def(art_id)
	if adef.is_empty() or not spend({"marks": int(adef["cost_marks"])}): return false
	artifacts_owned[art_id] = true
	notification_pushed.emit("Permanent Artifact Acquired: %s!" % str(adef["name"]), Color("#f59e0b"))
	state_changed.emit()
	save_to_slot("autosave", false)
	return true

func record_wave_cleared(w: int) -> void:
	var prev: int = int(highest_wave_by_faction.get(active_faction, 0))
	if w > prev: highest_wave_by_faction[active_faction] = w
	state_changed.emit()

# ==============================================================================
# MULTI-SLOT SAVE / LOAD / CONTINUE SYSTEM (Autosave + 3 Manual Slots)
# ==============================================================================
func _slot_path(slot_id: String) -> String:
	return "user://dark_elf_citadel_%s_v15.json" % slot_id

func has_any_save() -> bool:
	return get_most_recent_slot() != ""

func get_most_recent_slot() -> String:
	var best_slot: String = ""
	var best_t: float = -1.0
	for sid in SAVE_SLOTS:
		var info: Dictionary = get_slot_summary(sid)
		if bool(info.get("exists", false)):
			var st: float = float(info.get("saved_at", 0.0))
			if st > best_t:
				best_t = st
				best_slot = sid
	return best_slot

func get_slot_summary(slot_id: String) -> Dictionary:
	var path: String = _slot_path(slot_id)
	if not FileAccess.file_exists(path):
		return {"slot": slot_id, "exists": false}
	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {"slot": slot_id, "exists": false}
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	if not (parsed is Dictionary):
		return {"slot": slot_id, "exists": false}
	var d: Dictionary = parsed
	var fid: String = str(d.get("active_faction", "humans"))
	var fname: String = str(GameData.FACTIONS.get(fid, {}).get("name", fid))
	var saved_unix: int = int(d.get("saved_at", 0))
	var dt_str: String = Time.get_datetime_string_from_unix_time(saved_unix, true)
	var nodes_c: int = 0
	var ul: Dictionary = d.get("upgrade_levels", {})
	for k in ul.keys():
		if int(ul[k]) > 0: nodes_c += 1
	return {
		"slot": slot_id, "exists": true, "saved_at": float(saved_unix),
		"date_str": dt_str, "faction_name": fname, "wave": int(d.get("current_wave", 1)),
		"nodes": nodes_c, "wall_tier": int(d.get("wall_tier", 1)),
		"gold": int(d.get("resources", {}).get("gold", 0))
	}

func save_to_slot(slot_id: String, notify: bool = true) -> bool:
	var data: Dictionary = {
		"resources": resources, "active_faction": active_faction, "current_wave": current_wave,
		"highest_wave_by_faction": highest_wave_by_faction, "selected_start_wave_by_faction": selected_start_wave_by_faction, "boss_trophies": boss_trophies,
		"slaves_owned": slaves_owned, "workplace_assignments": workplace_assignments,
		"upgrade_levels": upgrade_levels, "buildings_built": buildings_built, "wall_tier": wall_tier,
		"heroes_unlocked": heroes_unlocked, "hero_branch": hero_branch, "hero_equipped": hero_equipped,
		"loot_inventory": loot_inventory, "artifacts_owned": artifacts_owned, "hero_placements": hero_placements, "placed_wall_towers": placed_wall_towers, "auto_salvage_max_rarity": auto_salvage_max_rarity,
		"saved_at": Time.get_unix_time_from_system()
	}
	var f: FileAccess = FileAccess.open(_slot_path(slot_id), FileAccess.WRITE)
	if f == null: return false
	f.store_string(JSON.stringify(data))
	f.close()
	if notify:
		notification_pushed.emit("Saved Campaign to %s!" % slot_id.to_upper().replace("_", " "), Color("#4ade80"))
	return true

func load_from_slot(slot_id: String) -> bool:
	var path: String = _slot_path(slot_id)
	if not FileAccess.file_exists(path): return false
	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
	if f == null: return false
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	if not (parsed is Dictionary): return false
	var data: Dictionary = parsed

	reset_new_game(false)
	if data.has("resources"):
		for k in data["resources"].keys(): resources[k] = float(data["resources"][k])
	if data.has("active_faction"): active_faction = str(data["active_faction"])
	if data.has("current_wave"): current_wave = maxi(1, int(data["current_wave"]))
	if data.has("highest_wave_by_faction"): highest_wave_by_faction = data["highest_wave_by_faction"]
	if data.has("selected_start_wave_by_faction"): selected_start_wave_by_faction = data["selected_start_wave_by_faction"]
	if data.has("boss_trophies"): boss_trophies = data["boss_trophies"]
	if data.has("slaves_owned"): slaves_owned = data["slaves_owned"]
	if data.has("workplace_assignments"): workplace_assignments = data["workplace_assignments"]
	if data.has("upgrade_levels"): upgrade_levels = data["upgrade_levels"]
	if data.has("buildings_built"): buildings_built = data["buildings_built"]
	if data.has("wall_tier"): wall_tier = int(data["wall_tier"])
	if data.has("heroes_unlocked"): heroes_unlocked = data["heroes_unlocked"]
	if data.has("hero_branch"): hero_branch = data["hero_branch"]
	if data.has("hero_equipped"): hero_equipped = data["hero_equipped"]
	if data.has("loot_inventory") and data["loot_inventory"] is Array: loot_inventory = data["loot_inventory"]
	if data.has("artifacts_owned"): artifacts_owned = data["artifacts_owned"]
	if data.has("hero_placements") and data["hero_placements"] is Dictionary: hero_placements = data["hero_placements"]
	if data.has("placed_wall_towers") and data["placed_wall_towers"] is Dictionary: placed_wall_towers = data["placed_wall_towers"]
	if data.has("auto_salvage_max_rarity"): auto_salvage_max_rarity = int(data["auto_salvage_max_rarity"])

	_init_defaults()
	recalc_gate_max_hp(true)
	run_phase = "PRE_BATTLE"
	state_changed.emit()
	return true

func delete_slot(slot_id: String) -> void:
	var path: String = _slot_path(slot_id)
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
