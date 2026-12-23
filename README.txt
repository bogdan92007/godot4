DARK ELF CITADEL v18 (Clear Hero vs Retinue Stats Breakdown) — Godot 4.8 Project
================================================================================

WHAT'S NEW IN v18:
1. SINGLE SOURCE OF TRUTH FOR RETINUE STATS (`game_state.gd`):
   - Added `GameState.get_retinue_combat_stats(hid)` so combat, Armory, Deployment tooltips, and the Live Inspector Card all pull the exact same derived Retinue values (Count, HP, Speed, Range, Damage, 1.15x CD, 0.55x Crit, 0.50x Armor Pen, 0.60x AoE, Respawn).
2. SEPARATE HERO vs RETINUE LIVE COMBAT TELEMETRY (`battle_system.gd`, `ui_hud.gd`):
   - Retinue soldiers now record their own Damage, DoTs, Kills & Bloodhorn Rally novas (`ret_<hid>_<idx>` mirrored into `retgroup_<hid>`) instead of being merged into the Hero's total!
   - Clicking a **Hero** in battle opens an auto-height, zero-clipping Inspector Card showing:
     * **HERO ONLY** box (DPS, Avg DPS, Kills, Dmg + Dmg/CD/Crit/Pen/Rng/AoE)
     * **RETINUE SQUAD** box (alive/total, respawn ETA, combined HP, Retinue DPS/Kills/Dmg + Retinue combat stats)
     * **Combined Damage Share Bar** (e.g. `Hero 64% / Retinue 36%`)
     * Visual cyan tether lines & rings highlighting that Hero's active Retinue soldiers on the battlefield!
   - Clicking any **Retinue soldier** directly on the battlefield inspects that soldier's own stats, HP & DPS alongside its **Parent Hero** comparison and squad share!
3. CLEAR ARMORY & DEPLOYMENT BREAKDOWN (`ui_heroes_forge.gd`, `ui_deploy_bar.gd`):
   - Replaced the cramped 3-line Armory stats label with two dedicated color-coded cards: **HERO (100% Gear & Branch)** vs **RETINUE SQUAD (1/3 Gear & Branch Dmg)**.
   - Added Hero vs Retinue comparison tooltips when hovering Hero pills in the Deployment Bar.

DARK ELF CITADEL v17 (Fixed tr() shadow warning) — Godot 4.8 Project
===================================================================

WHAT'S FIXED IN v17:
- Renamed local variable `tr` to `tg_rad` in `scripts/battle_system.gd` (line 1933) so it no longer shadows `Object.tr()`.

DARK ELF CITADEL v16 — Godot 4.8 Project
=========================================

WHAT'S FIXED & NEW IN v16:
1. VISIBLE LIVE RIFT TELEPORT CINEMATIC (main.gd, citadel_fx.gd, ui_world_map.gd):
   - Teleporting from the World Map or Realm Briefing now closes menus first and plays a live 2.4-second multi-phase cinematic right on the map:
     * Phase 1 (0-0.6s): Camera snaps onto the Rift Portal as crackling violet-cyan arcs & charge rings implode into the vortex.
     * Phase 2 (0.6-2.4s): Bright dimensional flash + triple expanding shockwaves sweep across the newly generated biome & enemy settlement as the camera smoothly glides out to frame it.
   - A compact arrival bar lets you jump straight to 'War Room', 'Inspect Citadel', or 'Deploy & Start'!
2. CLEAN, SINGLE-BAR TOP CHROME (main.gd, ui_deploy_bar.gd, ui_hud.gd):
   - Replaced scattered visibility toggles in main.gd with one authoritative `_set_screen_mode()` controller ('title', 'war_room', 'overlay', 'inspect', 'teleport', 'deploy', 'battle') so only one top bar/chrome is ever shown at a time.
   - Deployment Bar auto-sizes tightly to its 2 compact rows (no empty dark band), switches hero/tower buttons to crisp fixed-width pills (so 'Marksman [OK]' no longer stretches across half the screen), and styles locked towers clearly with slate text & borders.
   - Combat HUD top bar auto-sizes cleanly with toast notifications anchored dynamically below it.
3. PER-RACE ANATOMICAL SIZE, BULK & PROPORTIONS (game_data.gd, unit_renderer.gd, battle_system.gd, vfx_gore.gd, ui_start_menu.gd):
   - Replaced uniform scaling with independent height_m, width_m (shoulders/torso/hips/pauldrons), limb_m (arm/leg thickness), head_m, and leg_m multipliers via GameData.get_body_profile().
   - Halflings are genuinely compact/half-sized (~0.64x Human height); Goblins/Imps/Skinks are small & nimble; Dwarves are short & wide/barrel-chested; Dark Elves & Sylvan Elves are sleek/tall; Orcs & Demons are tall AND bulky with broad shoulders & thick limbs; Black-Orc Brutes, Kroxigors, Minotaurs, Obsidian Drakes & Pit Fiends tower over regular soldiers!
   - Applied uniformly across living enemies, corpses, wounded captives, holding-pen captives, fortress workers, Heroes/Retinues, Armory preview, Deployment ghost preview, and Briefing roster previews (plus dynamic HP-bar height and separation radius!).

HOW TO RUN:
1. Extract into a fresh folder.
2. Open Godot 4.8 -> Import -> DarkElfCitadel/project.godot -> Import & Edit.
3. Wait ~2 seconds for sprites to import, then press F5.
