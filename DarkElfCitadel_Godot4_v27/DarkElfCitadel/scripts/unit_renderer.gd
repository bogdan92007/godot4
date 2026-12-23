class_name UnitRenderer
extends RefCounted

# Draws a safe non-degenerate triangle (never fails Godot's polygon triangulator!)
static func _safe_tri(canvas: CanvasItem, a: Vector2, b: Vector2, c: Vector2, col: Color) -> void:
	var cross: float = (b.x - a.x) * (c.y - a.y) - (b.y - a.y) * (c.x - a.x)
	if absf(cross) < 0.25:
		return
	canvas.draw_colored_polygon(PackedVector2Array([a, b, c]), col)

# Draws a guaranteed non-self-intersecting quad split into two safe triangles
static func _safe_quad(canvas: CanvasItem, p0: Vector2, p1: Vector2, p2: Vector2, p3: Vector2, col: Color) -> void:
	_safe_tri(canvas, p0, p1, p2, col)
	_safe_tri(canvas, p0, p2, p3, col)

static func draw_humanoid(canvas: CanvasItem, pos: Vector2, spec: Dictionary) -> void:
	var body_style: String = str(spec.get("body_style", "humanoid"))
	if body_style == "beholder":
		_draw_beholder(canvas, pos, spec)
		return

	var facing: float = float(spec.get("facing", 1.0))
	var sc: float = float(spec.get("scale", 1.0))
	var h_m: float = float(spec.get("body_height_m", 1.0))
	var w_m: float = float(spec.get("body_width_m", 1.0))
	var lm_m: float = float(spec.get("body_limb_m", 1.0))
	var hd_m: float = float(spec.get("body_head_m", 1.0))
	var lg_m: float = float(spec.get("body_leg_m", h_m))
	var prop_avg: float = 0.5 * (w_m + h_m)
	var pauld_m: float = maxf(w_m, lm_m)
	var walk_phase: float = float(spec.get("walk_phase", 0.0))
	var move_amt: float = clampf(float(spec.get("move_amt", 0.0)), 0.0, 1.0)
	var idle_t: float = float(spec.get("idle_t", 0.0))
	var atk_anim: float = clampf(float(spec.get("atk_anim", 0.0)), 0.0, 1.0)
	var atk_var: int = int(spec.get("atk_variant", 0))
	var aim_angle: float = float(spec.get("aim_angle", 0.0 if facing >= 0.0 else PI))
	var wtype: String = str(spec.get("weapon_type", "sword"))
	var carry_type: String = str(spec.get("carry_type", ""))
	var carry_head: String = str(spec.get("carry_head", ""))

	var is_dead: bool = bool(spec.get("dead", false))
	var fall_prog: float = clampf(float(spec.get("fall_prog", 0.0)), 0.0, 1.0)
	var fall_dir: float = float(spec.get("fall_dir", 1.0))
	var headless: bool = bool(spec.get("headless", false))
	var hit_flash: float = clampf(float(spec.get("hit_flash", 0.0)), 0.0, 1.0)
	var is_flier: bool = bool(spec.get("is_flier", false))

	var armor_c: Color = Color(str(spec.get("armor_c", "#475569")))
	var armor_hi: Color = Color(str(spec.get("armor_hi", "#94a3b8")))
	var armor_dk: Color = Color(str(spec.get("armor_dk", "#1e293b")))
	var trim_c: Color = Color(str(spec.get("trim_c", "#fbbf24")))
	var cape_hex: String = str(spec.get("cape_c", ""))
	var glow_hex: String = str(spec.get("glow_c", ""))
	var head_part: String = str(spec.get("head_part", "head_marksman"))
	var torso_part: String = str(spec.get("torso_part", "torso_enemy_t1"))
	var wpn_part: String = str(spec.get("wpn_part", "wpn_sword"))
	var shield_part: String = str(spec.get("shield_part", ""))
	var wings_part: String = str(spec.get("wings_part", ""))
	var armor_tier: int = int(spec.get("armor_tier", 1))
	var gloves_tier: int = int(spec.get("gloves_tier", 1))
	var relic_tier: int = int(spec.get("relic_tier", 0))
	var asc_lvl: int = int(spec.get("ascension_lvl", 0))
	var frozen: bool = bool(spec.get("frozen", false))

	if is_dead:
		var dim_t: float = fall_prog * 0.18
		armor_c = armor_c.darkened(dim_t)
		armor_hi = armor_hi.darkened(dim_t)
		armor_dk = armor_dk.darkened(dim_t)
		trim_c = trim_c.darkened(dim_t)
		move_amt = 0.0
		atk_anim = 0.0
	elif hit_flash > 0.0:
		armor_c = armor_c.lerp(Color("#fca5a5"), hit_flash * 0.55)
		armor_hi = armor_hi.lerp(Color.WHITE, hit_flash * 0.65)

	var eased_fall: float = 0.0
	if is_dead:
		if fall_prog < 0.84:
			var t_f: float = fall_prog / 0.84
			eased_fall = t_f * t_f
		else:
			var t_b: float = (fall_prog - 0.84) / 0.16
			eased_fall = 1.0 - sin(t_b * PI) * 0.055

	# Hover offset for flying creatures (Harpies, Drakes) drops to 0 when slain!
	var hover_y: float = 0.0
	if is_flier:
		hover_y = (-14.0 + sin(idle_t * 6.5 + walk_phase * 0.4) * 5.0) * sc * (1.0 - eased_fall)

	# Ground shadow
	var sh_w: float = (17.0 * w_m + eased_fall * 14.0 * h_m) * sc
	var sh_h: float = (6.0 + eased_fall * 2.5) * sc
	var sh_off_x: float = fall_dir * eased_fall * 20.0 * sc if is_dead else 0.0
	canvas.draw_set_transform(pos + Vector2(sh_off_x, 2.0 * sc), 0.0, Vector2(1.0, sh_h / sh_w))
	canvas.draw_circle(Vector2.ZERO, sh_w, Color(0.02, 0.01, 0.05, 0.45 if is_flier and not is_dead else 0.54))
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	if asc_lvl >= 1 and not is_dead:
		# Radiant Ascended Ground Sigil beneath God-Tier Hero/Retinue!
		var sig_c: Color = Color("#e879f9") if asc_lvl == 1 else (Color("#f43f8e") if asc_lvl == 2 else Color("#fde047"))
		var sig_r: float = (20.0 + float(asc_lvl) * 4.0) * sc * w_m
		canvas.draw_set_transform(pos + Vector2(0.0, 2.0 * sc), 0.0, Vector2(1.0, 0.36))
		canvas.draw_arc(Vector2.ZERO, sig_r, idle_t * 1.8, idle_t * 1.8 + PI * 1.5, 24, Color(sig_c.r, sig_c.g, sig_c.b, 0.65), 2.8)
		if asc_lvl >= 3:
			canvas.draw_arc(Vector2.ZERO, sig_r * 1.25, -idle_t * 2.4, -idle_t * 2.4 + PI * 1.3, 24, Color(0.22, 0.74, 0.97, 0.65), 2.4)
		canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	var body_rot: float = 0.0
	var root_origin: Vector2 = pos + Vector2(0.0, hover_y)
	if is_dead:
		body_rot = fall_dir * eased_fall * 1.48
		var buckle_drop: float = sin(minf(1.0, fall_prog * 1.6) * PI * 0.5) * 4.5 * sc
		root_origin = pos + Vector2(fall_dir * eased_fall * 3.0 * sc, hover_y + buckle_drop * (1.0 - eased_fall * 0.5))

	var stride_s: float = sin(walk_phase) * move_amt
	var stride_c: float = cos(walk_phase) * move_amt
	var breath_y: float = 0.0 if is_dead else sin(idle_t * 2.6) * 0.9 * sc
	var bob_y: float = -absf(stride_s) * 3.8 * sc + breath_y

	var atk_lean: float = 0.0
	var atk_crouch: float = 0.0
	if atk_anim > 0.0 and not is_dead:
		var ap: float = 1.0 - atk_anim
		if wtype == "crossbow" or wtype == "bow" or wtype == "musket" or wtype == "blowdart":
			atk_lean = -sin(atk_anim * PI) * 2.6
		elif wtype == "staff" or wtype == "fire_staff":
			atk_lean = sin(ap * PI) * 3.0
			atk_crouch = -sin(ap * PI) * 2.0
		else:
			if ap < 0.28:
				atk_lean = -lerpf(0.0, 3.8, ap / 0.28)
				atk_crouch = lerpf(0.0, 2.2, ap / 0.28)
			elif ap < 0.65:
				var st: float = (ap - 0.28) / 0.37
				atk_lean = lerpf(-3.8, 6.2, st)
				atk_crouch = lerpf(2.2, 0.5, st)
			else:
				atk_lean = lerpf(6.2, 0.0, (ap - 0.65) / 0.35)

	var lean_x: float = facing * (move_amt * 2.8 + atk_lean) * sc
	if is_dead:
		atk_crouch = eased_fall * 3.0

	var l_hip: Vector2 = Vector2(lean_x * 0.3, -20.0 * sc * lg_m + bob_y + atk_crouch * sc)
	var l_chest: Vector2 = l_hip + Vector2(lean_x * 0.65, -17.0 * sc * h_m)
	var l_head: Vector2 = l_chest + Vector2(facing * 1.0 * sc, -13.5 * sc * (0.52 * h_m + 0.48 * hd_m))

	var chest_pos: Vector2 = _xform(l_chest, root_origin, body_rot)
	var head_pos: Vector2 = _xform(l_head, root_origin, body_rot)

	# 1. Animated Wings behind back (Harpies, Obsidian Drakes, Pit Fiends!)
	if wings_part != "":
		var wtex_bg: Texture2D = SpriteBank.get_part(wings_part)
		var flap: float = 0.0 if is_dead else sin(idle_t * 11.0 + walk_phase * 0.5) * 0.32
		var wing_sc_y: float = (0.72 + flap) * sc * prop_avg
		var w_tint: Color = Color(0.75, 0.72, 0.78, 1.0) if is_dead else Color.WHITE
		canvas.draw_set_transform(chest_pos + Vector2(-facing * 3.5 * sc * w_m, -4.0 * sc * h_m), body_rot + flap * 0.25, Vector2(facing * sc * 0.78 * prop_avg, wing_sc_y))
		canvas.draw_texture(wtex_bg, -wtex_bg.get_size() * 0.5, w_tint)
		canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 2. Safe Non-Crossing Flowing Cape (guaranteed convex quad split into 2 safe triangles -> ZERO errors!)
	if cape_hex != "":
		var cape_col: Color = Color(cape_hex).darkened(0.22 if is_dead else 0.14)
		var sway: float = 0.0 if is_dead else sin(idle_t * 4.0 + walk_phase * 0.7) * (2.6 + move_amt * 3.0) * sc
		var back_d: float = -facing
		var top_f: Vector2 = _xform(l_chest + Vector2(facing * 2.0 * sc, -1.0 * sc), root_origin, body_rot)
		var top_b: Vector2 = _xform(l_chest + Vector2(back_d * 6.2 * sc * w_m, -2.0 * sc), root_origin, body_rot)
		var bot_b: Vector2 = _xform(Vector2(back_d * (14.0 * w_m + move_amt * 8.0 + eased_fall * 4.0) * sc + sway, -2.0 * sc), root_origin, body_rot)
		var bot_f: Vector2 = _xform(Vector2(back_d * (4.0 + move_amt * 3.0) * sc + sway * 0.5, -3.0 * sc), root_origin, body_rot)
		_safe_quad(canvas, top_f, top_b, bot_b, bot_f, cape_col)
		canvas.draw_polyline(PackedVector2Array([top_f, top_b, bot_b, bot_f, top_f]), Color("#0a0812"), 1.2)

	# 3. Orbiting Hero Class Relic
	if relic_tier >= 1 and not is_dead:
		var rel_ang: float = idle_t * 2.8
		var rel_pos: Vector2 = chest_pos + Vector2(-facing * 16.0 * sc + cos(rel_ang) * 4.0 * sc, -12.0 * sc + sin(rel_ang * 1.5) * 4.0 * sc)
		var rel_col: Color = Color("#38bdf8") if relic_tier == 2 else (Color("#f472b6") if relic_tier == 3 else (Color("#f43f5e") if relic_tier >= 4 else Color("#fbbf24")))
		canvas.draw_circle(rel_pos, (4.2 + float(relic_tier) * 0.8) * sc, Color(rel_col.r, rel_col.g, rel_col.b, 0.30))
		canvas.draw_circle(rel_pos, 3.0 * sc, rel_col)
		canvas.draw_circle(rel_pos, 1.4 * sc, Color.WHITE)

	# 4. Back Leg (with metallic thigh + shin highlight + knee cap + boot!)
	_draw_leg_xform(canvas, l_hip + Vector2(-facing * 3.5 * sc * w_m, 0.0), walk_phase + PI, move_amt, facing, sc, armor_dk, armor_c, trim_c, root_origin, body_rot, eased_fall * 0.55, lg_m, lm_m)

	# 5. Back Arm & Shield / Offhand Twin Blade
	var l_bsh: Vector2 = l_chest + Vector2(-facing * 6.8 * sc * w_m, 1.5 * sc * h_m)
	var back_arm_ang: float = (PI * 0.5) - stride_s * 0.55 * facing
	if is_dead:
		back_arm_ang = (PI * 0.5) - facing * (0.35 + eased_fall * 0.55)
	elif wtype == "crossbow" or wtype == "bow" or wtype == "musket" or wtype == "blowdart":
		back_arm_ang = aim_angle
	elif (wtype == "staff" or wtype == "fire_staff") and atk_anim > 0.0 and atk_var == 1:
		back_arm_ang = aim_angle + facing * 0.15
	elif atk_anim > 0.0 and wtype == "twin_blades":
		back_arm_ang = _compute_melee_swing(facing, atk_anim, atk_var, true)

	var arm_len_m: float = 0.60 * h_m + 0.40 * lg_m
	var l_belb: Vector2 = l_bsh + Vector2(cos(back_arm_ang), sin(back_arm_ang)) * (8.5 * sc * arm_len_m)
	var l_bhnd: Vector2 = l_belb + Vector2(cos(back_arm_ang - facing * 0.25), sin(back_arm_ang - facing * 0.25)) * (8.0 * sc * arm_len_m)
	var bsh: Vector2 = _xform(l_bsh, root_origin, body_rot)
	var belb: Vector2 = _xform(l_belb, root_origin, body_rot)
	var bhnd: Vector2 = _xform(l_bhnd, root_origin, body_rot)
	_draw_limb_seg(canvas, bsh, belb, 4.6 * sc * lm_m, armor_dk)
	_draw_limb_seg(canvas, belb, bhnd, 3.8 * sc * lm_m, armor_c if gloves_tier <= 1 else armor_hi)

	if wtype == "twin_blades" and wpn_part != "" and not is_dead:
		_draw_weapon_tex(canvas, bhnd, back_arm_ang - facing * 0.2, facing, sc * 0.85 * (0.45 + 0.55 * prop_avg), wpn_part, atk_anim, Color("#5eead4"), atk_var)
	elif shield_part != "":
		var stex: Texture2D = SpriteBank.get_part(shield_part)
		var sh_pos: Vector2 = _xform(l_bhnd + Vector2(facing * 2.0 * sc, -2.0 * sc), root_origin, body_rot)
		var sh_rot: float = body_rot + (0.0 if is_dead else stride_c * 0.10)
		canvas.draw_set_transform(sh_pos, sh_rot, Vector2(sc * 0.66 * prop_avg, sc * 0.66 * prop_avg))
		canvas.draw_texture(stex, -stex.get_size() * 0.5, Color(0.82, 0.80, 0.82, 1.0) if is_dead else Color.WHITE)
		canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 6. Front Leg
	_draw_leg_xform(canvas, l_hip + Vector2(facing * 3.5 * sc * w_m, 0.0), walk_phase, move_amt, facing, sc, armor_c, armor_hi, trim_c, root_origin, body_rot, eased_fall * 0.28, lg_m, lm_m)

	# 7. HIGH-DETAIL PAINTED CUIRASS / ARMOR TORSO TEXTURE!
	var torso_ang: float = body_rot + (0.0 if is_dead else facing * (move_amt * 0.11 + atk_lean * 0.032))
	var torso_center: Vector2 = _xform((l_hip + l_chest) * 0.5, root_origin, body_rot)
	var ttex: Texture2D = SpriteBank.get_part(torso_part)
	var t_tint: Color = Color(0.82, 0.78, 0.82, 1.0) if is_dead else (Color(1.0, 0.75, 0.75, 1.0) if hit_flash > 0.2 else Color.WHITE)
	canvas.draw_set_transform(torso_center, torso_ang, Vector2(facing * sc * 0.42 * w_m, sc * 0.42 * h_m))
	canvas.draw_texture(ttex, -ttex.get_size() * 0.5, t_tint)
	if is_dead:
		canvas.draw_circle(Vector2(3.0, -2.0), 9.5, Color(0.55, 0.05, 0.08, 0.82))
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 8. High-Res Painted Head / Face / Helm
	if not headless:
		var htex: Texture2D = SpriteBank.get_part(head_part)
		var head_tilt: float = body_rot + (fall_dir * eased_fall * 0.20 if is_dead else facing * (move_amt * 0.06 + atk_lean * 0.015))
		canvas.draw_set_transform(head_pos, head_tilt, Vector2(facing * sc * 0.44 * hd_m, sc * 0.44 * hd_m))
		canvas.draw_texture(htex, -htex.get_size() * 0.5, Color(0.84, 0.78, 0.80, 1.0) if is_dead else Color.WHITE)
		canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	else:
		canvas.draw_circle(_xform(l_chest + Vector2(0.0, -7.0 * sc), root_origin, body_rot), 4.2 * sc, Color("#881337"))

	if asc_lvl >= 2 and not is_dead:
		# Twin Orbiting Void-Flame Runes
		for ri in range(2):
			var ra: float = idle_t * 3.6 + float(ri) * PI
			var rp: Vector2 = chest_pos + Vector2(cos(ra) * 20.0 * sc * w_m, -6.0 * sc * h_m + sin(ra) * 7.0 * sc)
			var rcol: Color = Color("#fde047") if ri == 0 else Color("#f43f8e")
			canvas.draw_circle(rp, 5.2 * sc, Color(rcol.r, rcol.g, rcol.b, 0.32))
			canvas.draw_circle(rp, 2.8 * sc, rcol)
			canvas.draw_circle(rp, 1.2 * sc, Color.WHITE)
	if asc_lvl >= 3 and not is_dead:
		# Solar-Eclipse Abyssal Halo behind Crown!
		var halo_p: Vector2 = head_pos + Vector2(0.0, -14.0 * sc * hd_m)
		canvas.draw_arc(halo_p, 15.0 * sc, 0.0, TAU, 24, Color(0.99, 0.88, 0.28, 0.82), 2.6)
		canvas.draw_arc(halo_p, 11.5 * sc, idle_t * 3.0, idle_t * 3.0 + PI * 1.4, 18, Color("#f43f8e"), 2.0)

	# 9. Front Layered Pauldron & Articulated Weapon Arm
	var l_fsh: Vector2 = l_chest + Vector2(facing * 5.4 * sc * w_m, 1.5 * sc * h_m)
	var arm_ang: float = (PI * 0.5) + stride_s * 0.65 * facing
	var recoil_off: Vector2 = Vector2.ZERO
	var wpn_ang: float = arm_ang

	if is_dead:
		arm_ang = (PI * 0.5) + facing * (0.25 + eased_fall * 0.65)
		wpn_ang = arm_ang
	elif wtype == "crossbow" or wtype == "bow" or wtype == "musket" or wtype == "blowdart":
		var elev: float = -facing * 0.14 if (atk_anim > 0.0 and atk_var == 1) else 0.0
		arm_ang = aim_angle + elev
		wpn_ang = arm_ang
		if atk_anim > 0.0:
			var kick_mult: float = 8.2 if atk_var == 2 else (4.8 if atk_var == 1 else 6.0)
			var kick_wave: float = sin(atk_anim * PI * (2.0 if atk_var == 1 else 1.0))
			recoil_off = -Vector2(cos(aim_angle), sin(aim_angle)) * (absf(kick_wave) * kick_mult * sc)
	elif wtype == "staff" or wtype == "fire_staff":
		if atk_anim > 0.0:
			var ap_s: float = 1.0 - atk_anim
			if atk_var == 0:
				var lift: float = sin(ap_s * PI)
				arm_ang = aim_angle - facing * (1.15 * lift)
				wpn_ang = arm_ang - facing * 0.35 * lift
			elif atk_var == 1:
				arm_ang = aim_angle
				wpn_ang = aim_angle
				recoil_off = Vector2(cos(aim_angle), sin(aim_angle)) * (sin(ap_s * PI) * 9.5 * sc)
			else:
				arm_ang = aim_angle + lerpf(-1.1, 0.9, ap_s) * facing
				wpn_ang = arm_ang
		else:
			arm_ang = (PI * 0.35 if facing > 0.0 else PI * 0.65) + sin(idle_t * 2.2) * 0.08
			wpn_ang = -PI * 0.42 if facing > 0.0 else -PI * 0.58
	elif wtype == "spear":
		if atk_anim > 0.0:
			var ap_p: float = 1.0 - atk_anim
			if atk_var == 0:
				var jab: float = absf(sin(ap_p * PI * 2.0))
				arm_ang = aim_angle; wpn_ang = aim_angle
				recoil_off = Vector2(cos(aim_angle), sin(aim_angle)) * (jab * 13.5 * sc)
			elif atk_var == 1:
				arm_ang = aim_angle + lerpf(-1.15, 0.35, ap_p) * facing
				wpn_ang = arm_ang
				recoil_off = Vector2(cos(aim_angle), sin(aim_angle)) * (sin(ap_p * PI) * 8.0 * sc)
			else:
				arm_ang = _compute_melee_swing(facing, atk_anim, 1, false); wpn_ang = arm_ang
		else:
			arm_ang = (0.18 if facing > 0.0 else PI - 0.18) + stride_s * 0.25; wpn_ang = arm_ang
	elif wtype == "hauler":
		arm_ang = (PI * 0.45 if facing > 0.0 else PI * 0.55) + stride_s * 0.45
	else:
		if atk_anim > 0.0:
			arm_ang = _compute_melee_swing(facing, atk_anim, atk_var, false)
			wpn_ang = arm_ang
			if atk_var == 2:
				recoil_off = Vector2(facing * sin((1.0 - atk_anim) * PI) * 6.5 * sc, 0.0)
		else:
			arm_ang = (0.35 if facing > 0.0 else PI - 0.35) + stride_s * 0.35
			wpn_ang = arm_ang - facing * 0.55

	var l_felb: Vector2 = l_fsh + Vector2(cos(arm_ang), sin(arm_ang)) * (8.5 * sc * arm_len_m) + recoil_off * 0.5
	var l_fhnd: Vector2 = l_felb + Vector2(cos(arm_ang + facing * 0.12), sin(arm_ang + facing * 0.12)) * (8.5 * sc * arm_len_m) + recoil_off * 0.5
	var fsh: Vector2 = _xform(l_fsh, root_origin, body_rot)
	var felb: Vector2 = _xform(l_felb, root_origin, body_rot)
	var fhnd: Vector2 = _xform(l_fhnd, root_origin, body_rot)

	_draw_limb_seg(canvas, fsh, felb, 5.0 * sc * lm_m, armor_c)
	_draw_limb_seg(canvas, felb, fhnd, 4.3 * sc * lm_m, armor_hi if gloves_tier <= 2 else trim_c)
	# Layered Sculpted Shoulder Pauldron + Rim Trim
	var pauld_r: float = (6.4 + float(mini(armor_tier, 4)) * 0.45) * sc * pauld_m
	canvas.draw_circle(fsh, pauld_r, armor_c)
	canvas.draw_circle(fsh + Vector2(-1.2 * sc, -1.2 * sc), pauld_r * 0.65, armor_hi)
	canvas.draw_arc(fsh, pauld_r, 0.0, TAU, 16, Color("#0b0812"), 1.5)
	canvas.draw_arc(fsh, pauld_r - 1.4 * sc, -PI * 0.9, -PI * 0.1, 10, trim_c if glow_hex == "" else Color(glow_hex), 2.0)

	if is_dead:
		return

	if carry_type != "":
		if carry_type == "captive":
			var cap_c: Vector2 = chest_pos + Vector2(0.0, -11.0 * sc)
			var sway_h: float = sin(walk_phase) * 0.12
			canvas.draw_set_transform(cap_c, sway_h, Vector2(sc, sc))
			canvas.draw_line(Vector2(-12, 2), Vector2(12, 2), Color("#475569"), 8.0)
			canvas.draw_line(Vector2(-4, -2), Vector2(4, 5), Color("#991b1b"), 4.5)
			canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			if carry_head != "":
				var chtex: Texture2D = SpriteBank.get_part(carry_head)
				canvas.draw_set_transform(cap_c + Vector2(facing * 12.0 * sc, 2.0 * sc), 0.7 * facing, Vector2(sc * 0.36, sc * 0.36))
				canvas.draw_texture(chtex, -chtex.get_size() * 0.5)
				canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		elif carry_type == "crate" or carry_type == "gear" or carry_type == "gilded":
			var ltex: Texture2D = SpriteBank.get_tex("gilded_chest" if carry_type == "gilded" else "loot_crate")
			var lsc: float = 0.54 if carry_type == "gilded" else 0.65
			canvas.draw_set_transform(fhnd + Vector2(facing * 4.0 * sc, -5.0 * sc), 0.0, Vector2(sc * lsc, sc * lsc))
			canvas.draw_texture(ltex, -ltex.get_size() * 0.5)
			canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		elif carry_type == "log":
			# Freshly chopped wooden timber log hoisted on worker's shoulder!
			var log_p: Vector2 = chest_pos + Vector2(facing * 2.0 * sc, -11.0 * sc)
			var log_sway: float = sin(walk_phase) * 0.08
			canvas.draw_set_transform(log_p, log_sway, Vector2(sc, sc))
			canvas.draw_rect(Rect2(-15, -4, 30, 8), Color("#78350f"))
			canvas.draw_rect(Rect2(-15, -4, 30, 3), Color("#b45309"))
			canvas.draw_circle(Vector2(15, 0), 4.0, Color("#fde68a"))
			canvas.draw_rect(Rect2(-15, -4, 30, 8), Color("#1c0d03"), false, 1.4)
			canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		elif carry_type == "ore":
			var ore_p: Vector2 = fhnd + Vector2(facing * 4.0 * sc, -5.0 * sc)
			canvas.draw_circle(ore_p, 6.2 * sc, Color("#64748b"))
			canvas.draw_circle(ore_p + Vector2(-1.5 * sc, -1.5 * sc), 3.0 * sc, Color("#cbd5e1"))
			canvas.draw_circle(ore_p + Vector2(2.0 * sc, 1.0 * sc), 2.2 * sc, Color("#e879f9"))
			canvas.draw_arc(ore_p, 6.2 * sc, 0.0, TAU, 12, Color("#0f172a"), 1.3)
		elif carry_type == "meat" or carry_type == "food":
			# Butchered crimson slab of flesh carried to Storage Yard
			var mt_p: Vector2 = fhnd + Vector2(facing * 4.0 * sc, -5.0 * sc)
			canvas.draw_circle(mt_p, 6.2 * sc, Color("#991b1b"))
			canvas.draw_circle(mt_p + Vector2(-1.5 * sc, -1.5 * sc), 3.4 * sc, Color("#f87171"))
			canvas.draw_line(mt_p + Vector2(-6.0 * sc, 0), mt_p + Vector2(6.0 * sc, 0), Color("#fef3c7"), 2.2 * sc)
			canvas.draw_arc(mt_p, 6.2 * sc, 0.0, TAU, 12, Color("#24090d"), 1.3)
		elif carry_type == "alloy":
			var al_p: Vector2 = fhnd + Vector2(facing * 4.0 * sc, -4.0 * sc)
			canvas.draw_rect(Rect2(al_p - Vector2(6.0, 3.5) * sc, Vector2(12.0, 7.0) * sc), Color("#38bdf8"))
			canvas.draw_rect(Rect2(al_p - Vector2(6.0, 3.5) * sc, Vector2(12.0, 7.0) * sc), Color("#0c4a6e"), false, 1.4)
		elif carry_type == "soul":
			var sl_p: Vector2 = fhnd + Vector2(facing * 5.0 * sc, -7.0 * sc)
			canvas.draw_circle(sl_p, 7.5 * sc, Color(0.75, 0.52, 0.99, 0.35))
			canvas.draw_circle(sl_p, 4.5 * sc, Color("#c084fc"))
			canvas.draw_circle(sl_p, 2.2 * sc, Color.WHITE)
		elif carry_type == "gold":
			var gl_p: Vector2 = fhnd + Vector2(facing * 4.0 * sc, -4.0 * sc)
			canvas.draw_rect(Rect2(gl_p - Vector2(5.5, 4.5) * sc, Vector2(11.0, 9.0) * sc), Color("#ca8a04"))
			canvas.draw_rect(Rect2(gl_p - Vector2(5.5, 1.0) * sc, Vector2(11.0, 2.5) * sc), Color("#fef08a"))
	elif wpn_part != "":
		var trail_c: Color = Color(glow_hex) if glow_hex != "" else Color("#f8fafc")
		_draw_weapon_tex(canvas, fhnd, wpn_ang, facing, sc * (0.45 + 0.55 * prop_avg), wpn_part, atk_anim, trail_c, atk_var)
		if atk_anim > 0.45:
			var fx_a: float = (atk_anim - 0.45) / 0.55
			var tip_dir: Vector2 = Vector2(cos(wpn_ang), sin(wpn_ang))
			var tip_pos: Vector2 = fhnd + tip_dir * (26.0 * sc)
			if wtype == "crossbow" or wtype == "bow" or wtype == "musket":
				var mf_c: Color = Color("#f97316") if wtype == "musket" else (Color("#f0abfc") if glow_hex == "" else Color(glow_hex))
				mf_c.a = fx_a
				canvas.draw_circle(tip_pos, (6.0 + (1.0 - fx_a) * 7.0) * sc, Color(mf_c.r, mf_c.g, mf_c.b, fx_a * 0.50))
				canvas.draw_circle(tip_pos, 3.2 * sc, Color(1, 1, 1, fx_a))
				if atk_var == 2 or wtype == "musket":
					canvas.draw_arc(tip_pos, (8.0 + (1.0 - fx_a) * 11.0) * sc, 0.0, TAU, 14, mf_c, 2.2)
			elif wtype == "staff" or wtype == "fire_staff":
				var cast_c: Color = Color("#f97316") if wtype == "fire_staff" else (Color("#38bdf8") if glow_hex == "" else Color(glow_hex))
				cast_c.a = fx_a
				canvas.draw_arc(tip_pos, (7.0 + (1.0 - fx_a) * 14.0) * sc, 0.0, TAU, 16, cast_c, 2.6)
				canvas.draw_circle(tip_pos, 4.5 * sc, Color(1, 1, 1, fx_a * 0.85))
			elif wtype == "spear":
				var perp_s: Vector2 = Vector2(-tip_dir.y, tip_dir.x)
				canvas.draw_line(tip_pos - tip_dir * 16.0 * sc, tip_pos + tip_dir * 12.0 * sc, Color(1, 1, 1, fx_a * 0.85), 2.8 * sc)
				canvas.draw_line(tip_pos - tip_dir * 12.0 * sc + perp_s * 5.0 * sc, tip_pos + tip_dir * 8.0 * sc + perp_s * 2.0 * sc, Color(trail_c.r, trail_c.g, trail_c.b, fx_a * 0.7), 1.8 * sc)

	if frozen and not is_dead:
		# Translucent crystalline Ice Block encasing a Flash-Frozen enemy!
		var ice_w: float = 36.0 * sc * maxf(0.85, w_m)
		var ice_h: float = (20.0 * lg_m + 17.0 * h_m + 24.0 * hd_m) * sc
		var ice_r: Rect2 = Rect2(pos + Vector2(-ice_w * 0.5, -ice_h), Vector2(ice_w, ice_h + 2.0))
		canvas.draw_rect(ice_r, Color(0.49, 0.86, 1.0, 0.36))
		canvas.draw_rect(ice_r, Color("#e0f2fe"), false, 2.2)
		canvas.draw_line(ice_r.position + Vector2(4, 8), ice_r.position + Vector2(18, 26), Color(1, 1, 1, 0.6), 2.0)

# ==============================================================================
# FLOATING BEHOLDER / EVIL EYE GAZE-FIEND (HoMM3 Subterranean Dungeon!)
# ==============================================================================
static func _draw_beholder(canvas: CanvasItem, pos: Vector2, spec: Dictionary) -> void:
	var sc: float = float(spec.get("scale", 1.0))
	var idle_t: float = float(spec.get("idle_t", 0.0))
	var is_dead: bool = bool(spec.get("dead", false))
	var fall_prog: float = clampf(float(spec.get("fall_prog", 0.0)), 0.0, 1.0)
	var atk_anim: float = clampf(float(spec.get("atk_anim", 0.0)), 0.0, 1.0)
	var hit_flash: float = clampf(float(spec.get("hit_flash", 0.0)), 0.0, 1.0)

	var hover: float = (-26.0 + sin(idle_t * 4.5) * 6.0) * sc * (1.0 - fall_prog)
	var squash_y: float = 1.0 - fall_prog * 0.45
	var bpos: Vector2 = pos + Vector2(0.0, hover - 14.0 * sc * (1.0 - fall_prog * 0.6))

	canvas.draw_set_transform(pos + Vector2(0.0, 2.0 * sc), 0.0, Vector2(1.0, 0.35))
	canvas.draw_circle(Vector2.ZERO, (18.0 + fall_prog * 10.0) * sc, Color(0.04, 0.01, 0.07, 0.50))
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	var tex: Texture2D = SpriteBank.get_part("mob_beholder")
	var tint: Color = Color(0.65, 0.55, 0.68, 1.0) if is_dead else (Color(1.0, 0.7, 0.7, 1.0) if hit_flash > 0.2 else Color.WHITE)
	var tilt: float = fall_prog * 0.85 if is_dead else sin(idle_t * 2.5) * 0.08
	canvas.draw_set_transform(bpos, tilt, Vector2(sc * 0.64, sc * 0.64 * squash_y))
	canvas.draw_texture(tex, -tex.get_size() * 0.5, tint)
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	if atk_anim > 0.35 and not is_dead:
		var a: float = (atk_anim - 0.35) / 0.65
		canvas.draw_arc(bpos + Vector2(-10.0 * sc, -2.0 * sc), (10.0 + (1.0 - a) * 14.0) * sc, 0.0, TAU, 18, Color(0.91, 0.47, 0.98, a), 3.0)

# ==============================================================================
# WOUNDED CAPTIVE — Dropped to ground, clinging for life!
# ==============================================================================
static func draw_wounded_captive(canvas: CanvasItem, pos: Vector2, spec: Dictionary) -> void:
	var sc: float = float(spec.get("scale", 0.92))
	var h_m: float = float(spec.get("body_height_m", 1.0))
	var w_m: float = float(spec.get("body_width_m", 1.0))
	var lm_m: float = float(spec.get("body_limb_m", 1.0))
	var hd_m: float = float(spec.get("body_head_m", 1.0))
	var t: float = float(spec.get("time", 0.0)) + float(spec.get("phase", 0.0))
	var facing: float = float(spec.get("facing", -1.0))
	var armor_c: Color = Color(str(spec.get("armor_c", "#475569")))
	var armor_hi: Color = Color(str(spec.get("armor_hi", "#94a3b8")))
	var armor_dk: Color = Color(str(spec.get("armor_dk", "#1e293b")))
	var head_part: String = str(spec.get("head_part", "head_humans_t1"))
	var torso_part: String = str(spec.get("torso_part", "torso_enemy_t1"))
	var blood_c: Color = Color(str(spec.get("blood_c", "#881337")))

	var pulse: float = 1.0 + sin(t * 2.2) * 0.06
	canvas.draw_set_transform(pos + Vector2(0.0, 2.0 * sc), 0.0, Vector2(1.0, 0.44))
	canvas.draw_circle(Vector2.ZERO, 23.0 * sc * pulse, Color(blood_c.r * 0.7, blood_c.g * 0.5, blood_c.b * 0.6, 0.78))
	canvas.draw_circle(Vector2(-3.0 * facing * sc, 2.0), 14.5 * sc, Color(blood_c.r, blood_c.g, blood_c.b, 0.92))
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	var heave: float = sin(t * 3.8) * 1.9 * sc
	var twitch: float = sin(t * 6.5) * 1.5 * sc
	var reach_p: float = (sin(t * 1.9) * 0.5 + 0.5)

	var hip_p: Vector2 = pos + Vector2(-facing * 7.5 * sc, 0.0)
	var chest_p: Vector2 = pos + Vector2(facing * 7.5 * sc, -5.5 * sc - heave)
	var head_p: Vector2 = chest_p + Vector2(facing * 11.0 * sc, -4.5 * sc + sin(t * 2.1) * 1.3 * sc)

	var knee1: Vector2 = hip_p + Vector2(-facing * 10.5 * sc, -3.8 * sc + twitch * 0.4)
	var foot1: Vector2 = knee1 + Vector2(-facing * 9.5 * sc, 5.8 * sc)
	var knee2: Vector2 = hip_p + Vector2(-facing * 8.5 * sc, 4.2 * sc)
	var foot2: Vector2 = knee2 + Vector2(-facing * 10.5 * sc, 2.5 * sc - twitch * 0.3)
	_draw_limb_seg(canvas, hip_p, knee2, 4.8 * sc * lm_m, armor_dk)
	_draw_limb_seg(canvas, knee2, foot2, 4.2 * sc * lm_m, armor_c)
	_draw_limb_seg(canvas, hip_p, knee1, 5.0 * sc * lm_m, armor_c)
	_draw_limb_seg(canvas, knee1, foot1, 4.2 * sc * lm_m, armor_hi)
	canvas.draw_circle(knee1, 2.6 * sc, armor_hi)

	# Same Painted Cuirass Texture lying wounded on the dirt!
	var torso_ang: float = (chest_p - hip_p).angle() + PI * 0.5
	var ttex: Texture2D = SpriteBank.get_part(torso_part)
	canvas.draw_set_transform((hip_p + chest_p) * 0.5, torso_ang, Vector2(sc * 0.39 * w_m, sc * 0.39 * h_m))
	canvas.draw_texture(ttex, -ttex.get_size() * 0.5, Color(0.88, 0.80, 0.82, 1.0))
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	var wound_p: Vector2 = (hip_p + chest_p) * 0.5 + Vector2(0.0, -2.0 * sc)
	canvas.draw_circle(wound_p, 5.0 * sc, Color("#7f1d1d"))
	canvas.draw_circle(wound_p + Vector2(facing * 1.5 * sc, 0.0), 3.0 * sc, Color("#dc2626"))

	var clutch_elbow: Vector2 = chest_p + Vector2(-facing * 2.0 * sc, 6.0 * sc)
	_draw_limb_seg(canvas, chest_p, clutch_elbow, 4.0 * sc, armor_c)
	_draw_limb_seg(canvas, clutch_elbow, wound_p, 3.5 * sc, armor_hi)

	var reach_hand: Vector2 = chest_p + Vector2(facing * (11.5 + reach_p * 6.5) * sc, 5.5 * sc + sin(t * 14.0) * 0.8 * sc)
	var reach_elbow: Vector2 = (chest_p + reach_hand) * 0.5 + Vector2(0.0, -2.0 * sc)
	_draw_limb_seg(canvas, chest_p, reach_elbow, 4.2 * sc, armor_c)
	_draw_limb_seg(canvas, reach_elbow, reach_hand, 3.5 * sc, armor_hi)
	canvas.draw_circle(chest_p, 5.4 * sc, armor_hi)
	canvas.draw_arc(chest_p, 5.4 * sc, 0.0, TAU, 12, Color("#0b0812"), 1.3)

	var htex: Texture2D = SpriteBank.get_part(head_part)
	var tilt: float = facing * (0.42 + sin(t * 2.1) * 0.08)
	canvas.draw_set_transform(head_p, tilt, Vector2(facing * sc * 0.40 * hd_m, sc * 0.40 * hd_m))
	canvas.draw_texture(htex, -htex.get_size() * 0.5)
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	canvas.draw_line(head_p + Vector2(-2.0 * sc, -3.0 * sc), head_p + Vector2(1.0 * sc, 3.0 * sc), Color("#dc2626"), 2.0 * sc)

	var ring_a: float = 0.28 + (sin(t * 4.0) * 0.5 + 0.5) * 0.35
	canvas.draw_arc(pos, 19.5 * sc, 0.0, TAU, 20, Color(0.85, 0.25, 0.35, ring_a), 1.6)

static func _xform(local_pt: Vector2, origin: Vector2, rot: float) -> Vector2:
	if absf(rot) < 0.0001:
		return origin + local_pt
	return origin + local_pt.rotated(rot)

static func _compute_melee_swing(facing: float, atk_anim: float, variant: int, is_offhand: bool) -> float:
	var prog: float = 1.0 - atk_anim
	if is_offhand: prog = clampf((prog - 0.14) * 1.18, 0.0, 1.0)
	var local_ang: float = 0.0
	if variant == 0:
		if prog < 0.28: local_ang = lerpf(0.25, -1.75, prog / 0.28)
		elif prog < 0.66:
			var t: float = (prog - 0.28) / 0.38
			local_ang = lerpf(-1.75, 1.25, t * t)
		else: local_ang = lerpf(1.25, 0.25, (prog - 0.66) / 0.34)
	elif variant == 1:
		if prog < 0.24: local_ang = lerpf(0.20, 1.65, prog / 0.24)
		elif prog < 0.68:
			var t: float = (prog - 0.24) / 0.44
			local_ang = lerpf(1.65, -0.85, t * t)
		else: local_ang = lerpf(-0.85, 0.20, (prog - 0.68) / 0.32)
	else:
		if prog < 0.26: local_ang = lerpf(0.25, 1.45, prog / 0.26)
		elif prog < 0.64:
			var t: float = (prog - 0.26) / 0.38
			local_ang = lerpf(1.45, -1.45, t * t)
		else: local_ang = lerpf(-1.45, 0.25, (prog - 0.64) / 0.36)
	if is_offhand and variant == 1: local_ang = -local_ang
	return local_ang if facing >= 0.0 else (PI - local_ang)

static func _draw_leg_xform(canvas: CanvasItem, l_hip: Vector2, phase: float, move_amt: float, facing: float, sc: float, thigh_c: Color, boot_c: Color, trim_c: Color, origin: Vector2, rot: float, ragdoll_bend: float, lg_m: float = 1.0, lm_m: float = 1.0) -> void:
	var s: float = sin(phase) * move_amt
	var thigh_ang: float = (PI * 0.5) - s * 0.62 * facing - ragdoll_bend * 0.45 * facing
	var knee_bend: float = (maxf(0.0, sin(phase - 0.7) * move_amt) * 0.72 + ragdoll_bend * 0.65) * facing
	var shin_ang: float = thigh_ang + knee_bend
	var l_knee: Vector2 = l_hip + Vector2(cos(thigh_ang), sin(thigh_ang)) * (10.5 * sc * lg_m)
	var l_foot: Vector2 = l_knee + Vector2(cos(shin_ang), sin(shin_ang)) * (10.5 * sc * lg_m)
	var hip: Vector2 = _xform(l_hip, origin, rot)
	var knee: Vector2 = _xform(l_knee, origin, rot)
	var foot: Vector2 = _xform(l_foot, origin, rot)
	var toe: Vector2 = _xform(l_foot + Vector2(facing * 5.5 * sc * lm_m, 0.8 * sc), origin, rot)
	_draw_limb_seg(canvas, hip, knee, 5.4 * sc * lm_m, thigh_c)
	_draw_limb_seg(canvas, knee, foot, 4.6 * sc * lm_m, boot_c)
	canvas.draw_circle(knee, 3.1 * sc, trim_c)
	canvas.draw_arc(knee, 3.1 * sc, 0.0, TAU, 10, Color("#0b0812"), 1.0)
	canvas.draw_line(foot, toe, boot_c.darkened(0.25), 3.8 * sc)

static func _draw_limb_seg(canvas: CanvasItem, a: Vector2, b: Vector2, width: float, col: Color) -> void:
	canvas.draw_line(a, b, Color(0.04, 0.03, 0.07, col.a), width + 2.0)
	canvas.draw_line(a, b, col, width)
	canvas.draw_circle(a, width * 0.46, col)
	canvas.draw_circle(b, width * 0.44, col)

static func _draw_weapon_tex(canvas: CanvasItem, hand: Vector2, angle: float, facing: float, sc: float, wpn_part: String, atk_anim: float, trail_c: Color, atk_var: int = 0) -> void:
	var wtex: Texture2D = SpriteBank.get_part(wpn_part)
	var flip_y: float = 1.0 if facing >= 0.0 else -1.0
	var draw_sc: float = sc * 0.48
	canvas.draw_set_transform(hand, angle, Vector2(draw_sc, draw_sc * flip_y))
	canvas.draw_texture(wtex, Vector2(-26.0, -31.0))
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if atk_anim > 0.20 and atk_anim < 0.82:
		var slash_col: Color = trail_c
		var intensity: float = sin((atk_anim - 0.20) / 0.62 * PI)
		slash_col.a = intensity * 0.80
		var r1: float = (28.0 + float(atk_var) * 3.0) * sc
		canvas.draw_arc(hand, r1, angle - 0.85, angle + 0.55, 16, slash_col, 4.2 * sc)
		canvas.draw_arc(hand, r1 - 4.0 * sc, angle - 0.65, angle + 0.40, 14, Color(1, 1, 1, intensity * 0.55), 1.8 * sc)
