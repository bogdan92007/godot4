extends Node

const RESOURCES: Array[String] = [
	"gold", "food", "corpses", "wood", "stone", "iron",
	"aluminum", "titanium", "crystals", "souls", "alloys", "marks"
]

const GEAR_SLOTS: Array[String] = ["weapon", "helm", "armor", "gloves", "relic"]

const SLOT_LABELS: Dictionary = {
	"weapon": "Weapon",
	"helm": "Helm / Headgear",
	"armor": "Chest Armor",
	"gloves": "Gloves / Bracers",
	"relic": "Class Relic"
}

const RARITY_META: Dictionary = {
	1: {"label": "COMMON", "color": "#cbd5e1", "mat": "Tempered Iron", "mult": 1.0, "affixes": 1, "icon_tier": 1},
	2: {"label": "UNCOMMON", "color": "#4ade80", "mat": "Hardened Steel", "mult": 1.45, "affixes": 2, "icon_tier": 1},
	3: {"label": "RARE", "color": "#38bdf8", "mat": "Aluminum-Alloy", "mult": 2.25, "affixes": 2, "icon_tier": 2},
	4: {"label": "EPIC", "color": "#c084fc", "mat": "Titanium-Crystal", "mult": 3.60, "affixes": 3, "icon_tier": 3},
	5: {"label": "LEGENDARY", "color": "#f97316", "mat": "Mythic Void-Alloy", "mult": 5.80, "affixes": 4, "icon_tier": 4}
}

const RESOURCE_META: Dictionary = {
	"gold": {"name": "Gold", "color": "#fbbf24"},
	"food": {"name": "\"Food\"", "color": "#f87171"},
	"corpses": {"name": "Corpses", "color": "#a8a29e"},
	"wood": {"name": "Wood", "color": "#d97706"},
	"stone": {"name": "Stone", "color": "#94a3b8"},
	"iron": {"name": "Iron", "color": "#cbd5e1"},
	"aluminum": {"name": "Aluminum", "color": "#7dd3fc"},
	"titanium": {"name": "Titanium", "color": "#a78bfa"},
	"crystals": {"name": "Crystals", "color": "#f472b6"},
	"souls": {"name": "Souls", "color": "#c084fc"},
	"alloys": {"name": "Alloys", "color": "#38bdf8"},
	"marks": {"name": "Market Marks", "color": "#f59e0b"}
}

# 8 Modular Wall Tower Sockets along the Wide Curtain Wall (x=16)
const TESLA_WALL_SLOTS: Array[Vector2i] = [
	Vector2i(16, 4),
	Vector2i(16, 15),
	Vector2i(16, 6),
	Vector2i(16, 13),
	Vector2i(16, 3),
	Vector2i(16, 16),
	Vector2i(16, 1),
	Vector2i(16, 18)
]

# 14 Tactical Hero Deployment Pads (Rampart Walkway x=15 + Forward Gatehouse Vanguard x=17)
const HERO_DEPLOY_SLOTS: Array[Vector2] = [
	Vector2(15.6, 7.5), Vector2(15.6, 11.5), Vector2(15.6, 4.5), Vector2(15.6, 14.5),
	Vector2(15.6, 2.2), Vector2(15.6, 16.8), Vector2(15.6, 5.8), Vector2(15.6, 13.0),
	Vector2(17.1, 8.2), Vector2(17.1, 9.6), Vector2(17.1, 11.0), Vector2(17.1, 6.4),
	Vector2(17.1, 12.8), Vector2(15.6, 9.5)
]

# 4 Modular Wall Tower Archetypes
const WALL_TOWER_TYPES: Dictionary = {
	"tesla": {
		"id": "tesla", "name": "Tesla Arc-Coil", "short": "Tesla",
		"sprite": "bld_tesla", "range": 510.0, "color": "#38bdf8",
		"unlock_node": "", "desc": "Chain Lightning jumping across 2-7 enemies. Shreds swarms & fliers."
	},
	"ballista": {
		"id": "ballista", "name": "Obsidian Rail-Ballista", "short": "Ballista",
		"sprite": "bld_ballista", "range": 690.0, "color": "#f43f5e",
		"unlock_node": "n_ballista_unlock", "desc": "Heavy 75% Armor-Pen harpoon dealing 2.2x damage to Bosses & Tanks."
	},
	"mortar": {
		"id": "mortar", "name": "Plague Alchemical Mortar", "short": "Plague",
		"sprite": "bld_plague_mortar", "range": 620.0, "color": "#4ade80",
		"unlock_node": "n_mortar_unlock", "desc": "Lobs corrosive shells leaving 4.5s Acid/Poison pools on the ground."
	},
	"frost": {
		"id": "frost", "name": "Frost Obelisk", "short": "Frost",
		"sprite": "bld_frost_obelisk", "range": 290.0, "color": "#7dd3fc",
		"unlock_node": "n_frost_unlock", "desc": "Pulses expanding 290px chill waves slowing enemies 45% + AoE frost dmg."
	}
}

# 4 Legendary Unique Procs (Rolled exclusively on Legendary [Orange] Battle Drops!)

# Telegraphed Boss Signature Attacks (Every 10 Waves!)
const BOSS_TELEGRAPHS: Dictionary = {
	"humans":    {"name": "Artillery Barrage",    "color": "#ef4444", "kind": "circles", "count": 3, "radius": 78.0, "windup": 1.65, "cd": 8.0, "dmg_mult": 2.4},
	"halflings": {"name": "Hot-Pot Oil Rain",     "color": "#f59e0b", "kind": "circles", "count": 4, "radius": 66.0, "windup": 1.45, "cd": 7.5, "dmg_mult": 1.9},
	"orcs":      {"name": "Waaagh Ground Slam",   "color": "#84cc16", "kind": "self_slam", "count": 1, "radius": 145.0, "windup": 1.55, "cd": 7.5, "dmg_mult": 2.8},
	"elves":     {"name": "Starfall Volley",      "color": "#38bdf8", "kind": "circles", "count": 4, "radius": 64.0, "windup": 1.40, "cd": 7.2, "dmg_mult": 2.2},
	"dwarves":   {"name": "Runic Quake",          "color": "#60a5fa", "kind": "gate_band", "count": 1, "radius": 92.0, "windup": 1.80, "cd": 8.5, "dmg_mult": 2.6},
	"lizards":   {"name": "Solar Flare Beam",     "color": "#facc15", "kind": "gate_band", "count": 1, "radius": 84.0, "windup": 1.65, "cd": 8.0, "dmg_mult": 2.4},
	"dungeon":   {"name": "Abyssal Rift Summon",  "color": "#d946ef", "kind": "summon",  "count": 2, "radius": 90.0, "windup": 1.75, "cd": 9.5, "dmg_mult": 2.0},
	"demons":    {"name": "Hellfire Meteorfall",  "color": "#f43f5e", "kind": "circles", "count": 3, "radius": 88.0, "windup": 1.75, "cd": 8.0, "dmg_mult": 2.9}
}

const LEGENDARY_UNIQUES: Array[Dictionary] = [
	{"id": "widowmaker", "name": "Widowmaker's Quiver", "desc": "UNIQUE: +2 Extra Arrow Split Shards on all Hero bolts & chakrams!"},
	{"id": "bloodletter", "name": "Bloodletter's Edge", "desc": "UNIQUE: Bleeding enemies explode in a 105px Crimson Gore Nova on death!"},
	{"id": "stormcaller", "name": "Stormcaller's Crest", "desc": "UNIQUE: Hero Critical Hits unleash a free 3-target Chain Lightning arc!"},
	{"id": "slaver_signet", "name": "Slaver Lord's Signet", "desc": "UNIQUE: Every captive hauled heals all active Retinues 20% HP & +15 Gold!"}
]

const FACTIONS: Dictionary = {
	"humans": {
		"id": "humans", "name": "Imperial Borderlands", "faction_name": "Imperial Humans",
		"subtitle": "Halberdiers, Black-Powder Musketeers, Greatshield Knights & Battle Wizards",
		"lore": "Combined-arms Imperial provinces deploying steel halberdiers behind black-powder musket volleys, tower-shield knights, and pyromancer battle wizards.",
		"tactical_note": "Musketeers & Battle Wizards bombard your sallying Retinues from afar while Greatshield Knights soak bolts on the frontline.",
		"specialty": "food", "specialty_label": "Food Butchery (2.6x Food Abattoir)", "bonus_workplaces": ["abattoir"],
		"unlock_wave": 0, "difficulty": "Low — Combined Arms", "map_pos": Vector2(0.24, 0.34),
		"color": "#ef4444", "blood_c": "#991b1b", "cape_c": "#991b1b", "t1_armor": "#991b1b",
		"base_hp": 26, "base_speed": 48.0, "base_dmg": 7,
		"boss_name": "Grand Marshal Valerius", "trophy_desc": "+15% Food Yield & +5-10 Global Hero Damage"
	},
	"halflings": {
		"id": "halflings", "name": "Verdant Halfling Shires", "faction_name": "Halfling Shires",
		"subtitle": "Shire Slingers, Knife-Scouts, Hot-Pot Bomb Sappers & Briar Outriders",
		"lore": "Deceptively fierce countryside militias swarming out of hillside burrows with quick sling volleys, agile flankers, and burning hot-pot oil bombs.",
		"tactical_note": "Fast swarms plus Hot-Pot Sappers tossing explosive oil bombs. Split Arrows & Tesla Chain Lightning chew through them rapidly.",
		"specialty": "food", "specialty_label": "Butchery & Gold (2.6x Abattoir & Market)", "bonus_workplaces": ["abattoir", "market"],
		"unlock_wave": 0, "difficulty": "Low — Fast Bomb Swarms", "map_pos": Vector2(0.18, 0.64),
		"color": "#eab308", "blood_c": "#b91c1c", "cape_c": "#65a30d", "t1_armor": "#a16207",
		"base_hp": 19, "base_speed": 64.0, "base_dmg": 5,
		"boss_name": "Master Chef Bramble", "trophy_desc": "+25% Wagon/Hauler Speed & +20% Gold Loot"
	},
	"orcs": {
		"id": "orcs", "name": "Ashen Orc Badlands", "faction_name": "Orc & Goblin Warbands",
		"subtitle": "Goblin Sneaks, Orc Choppas, Hulking Black-Orc Brutes & Goblin Shamans",
		"lore": "Raging greenskin hordes where swarming Goblin Sneaks screen colossal double-axe Black-Orc Brutes and cackling Waaagh Shamans.",
		"tactical_note": "Black-Orc Brutes hit like battering rams while Shamans hurl green lightning. Bleed & Poison DoTs melt their massive HP pools.",
		"specialty": "stone", "specialty_label": "Heavy Labor (2.6x Quarry & Lumber Mill)", "bonus_workplaces": ["quarry", "lumber"],
		"unlock_wave": 0, "difficulty": "Moderate — Hulking Brutes & Shamans", "map_pos": Vector2(0.42, 0.72),
		"color": "#65a30d", "blood_c": "#6b1c23", "cape_c": "#422006", "t1_armor": "#3f6212",
		"base_hp": 36, "base_speed": 44.0, "base_dmg": 10,
		"boss_name": "Ironhide Warboss Grimgor", "trophy_desc": "+30% Quarry & Lumber Mill Output"
	},
	"elves": {
		"id": "elves", "name": "Silverleaf Sylvan Glades", "faction_name": "Sylvan & High Elves",
		"subtitle": "Glade Longbowmen, Twin-Blade Wardancers, Starfire Battlemages & Phoenix Guard",
		"lore": "Swift aristocratic hosts pairing deadly longbow snipers and whirling Wardancers with radiant arcane battlemages and gilded Phoenix halberdiers.",
		"tactical_note": "Fastest ranged firepower in the early game. Upgrade Wall Tesla Coils and Retinue HP to survive Starfire barrages.",
		"specialty": "wood", "specialty_label": "Wood & Arcane (2.6x Lumber & Soul Refinery)", "bonus_workplaces": ["lumber", "soul"],
		"unlock_wave": 0, "difficulty": "Moderate — Precision Snipers & Mages", "map_pos": Vector2(0.44, 0.24),
		"color": "#22c55e", "blood_c": "#a3162b", "cape_c": "#15803d", "t1_armor": "#166534",
		"base_hp": 24, "base_speed": 58.0, "base_dmg": 11,
		"boss_name": "Arch-Ranger Aelindor", "trophy_desc": "+10% Hero Attack Speed & +30% Wood Yield"
	},
	"dwarves": {
		"id": "dwarves", "name": "Ironpeak Mountain Holds", "faction_name": "Mountain Dwarves",
		"subtitle": "Clan Axe-Warriors, Ironbreaker Shieldwalls, Thunderer Gunners & Runesmith Hammerers",
		"lore": "Unbreakable alpine clans advancing behind heavy steel shields, black-powder Thunderer rifles, and rune-etched warhammers.",
		"tactical_note": "Massive armor and HP across the whole line. Loot Armor Penetration gear & Poison/Bleed arrows to crack Ironbreakers.",
		"specialty": "iron", "specialty_label": "Iron, Aluminum & Titanium (2.6x Quarry/Foundry)", "bonus_workplaces": ["quarry", "foundry"],
		"unlock_wave": 10, "difficulty": "Hard — Heavy Armored Gunline", "map_pos": Vector2(0.66, 0.28),
		"color": "#3b82f6", "blood_c": "#991b1b", "cape_c": "#1e3a8a", "t1_armor": "#1d4ed8",
		"base_hp": 50, "base_speed": 36.0, "base_dmg": 13,
		"boss_name": "Runelord Thane Kazrik", "trophy_desc": "+35% Iron, Aluminum & Titanium Output"
	},
	"lizards": {
		"id": "lizards", "name": "Sunken Swamp Ziggurats", "faction_name": "Swamp Cold-Bloods",
		"subtitle": "Skink Blowdarts, Saurus Spear-Cohorts, Giant Kroxigor Maulers & Slann Solar Priests",
		"lore": "Ancient temple-swamp legions combining darting venom-spitting Skinks, armored Saurus phalanxes, towering Kroxigors, and arcane Slann Priests.",
		"tactical_note": "Skinks pepper Retinues with fast toxic darts while towering Kroxigor Maulers smash through frontlines.",
		"specialty": "stone", "specialty_label": "Masonry & Metals (2.6x Quarry & Foundry)", "bonus_workplaces": ["quarry", "foundry"],
		"unlock_wave": 15, "difficulty": "Hard — Scaled Monsters & Solar Magic", "map_pos": Vector2(0.34, 0.85),
		"color": "#14b8a6", "blood_c": "#7c1c28", "cape_c": "#064e3b", "t1_armor": "#0f766e",
		"base_hp": 54, "base_speed": 39.0, "base_dmg": 12,
		"boss_name": "Primeval Rex Kroq", "trophy_desc": "+25% Max Gate HP & Passive Gate Repair"
	},
	"dungeon": {
		"id": "dungeon", "name": "Obsidian Subterranean Caverns", "faction_name": "Subterranean Dungeon",
		"subtitle": "Winged Blood Harpies, Floating Beholder Evil Eyes, Labyrinth Minotaurs & Obsidian Drakes",
		"lore": "Classic HoMM3-inspired underdark warhosts: swooping winged Harpies, floating multi-eyed Beholders firing purple disintegration beams, hulking bull-horned Minotaurs, and fire-breathing Obsidian Drakes.",
		"tactical_note": "Extreme variety: flying Harpies, floating beam-casting Beholders, giant Minotaurs, and fire-breathing Drakes. Prime source of Rare Crystals & Epic loot!",
		"specialty": "crystals", "specialty_label": "Rare Crystals & Souls (2.6x Quarry/Soul)", "bonus_workplaces": ["quarry", "soul"],
		"unlock_wave": 20, "difficulty": "Very Hard — Monstrous Underdark", "map_pos": Vector2(0.68, 0.58),
		"color": "#d946ef", "blood_c": "#831843", "cape_c": "#4a044e", "t1_armor": "#581c87",
		"base_hp": 46, "base_speed": 50.0, "base_dmg": 16,
		"boss_name": "Obsidian Overlord Malakor", "trophy_desc": "+40% Crystal Yield & +25-50 Weaver Dmg"
	},
	"demons": {
		"id": "demons", "name": "Shattered Demon Rifts", "faction_name": "Demon Rifts",
		"subtitle": "Swarming Rift Imps, Hellblade Bloodletters, Brimstone Pyromancers & Winged Pit Fiends",
		"lore": "Tearing hellscapes spilling vicious clawed Imps, dual-blade Bloodletters, meteor-hurling Pyromancers, and colossal winged Pit Fiends.",
		"tactical_note": "Relentless speed and explosive hellfire damage. Best endgame hunting ground for Legendary Void-Alloy RNG drops and Souls.",
		"specialty": "souls", "specialty_label": "Souls & Void-Alloys (2.6x Soul & Foundry)", "bonus_workplaces": ["soul", "foundry"],
		"unlock_wave": 30, "difficulty": "Extreme — Endgame Hellfire", "map_pos": Vector2(0.84, 0.42),
		"color": "#f43f5e", "blood_c": "#9f1239", "cape_c": "#450a0a", "t1_armor": "#7f1d1d",
		"base_hp": 44, "base_speed": 58.0, "base_dmg": 21,
		"boss_name": "Rift Tyrant Kar'gath", "trophy_desc": "+50% Souls & +50-100 Global Hero Dmg"
	}
}

const FACTION_UNITS: Dictionary = {
	"humans": [
		{"id": "hum_halb", "name": "Imperial Halberdier", "role": "Frontline Polearm", "hp_mult": 1.0, "spd_mult": 1.0, "dmg_mult": 1.0, "range": 52.0, "wtype": "halberd", "wpn": "wpn_halberd_t1", "torso": "", "head": "", "wings": "", "body": "humanoid", "proj": "", "scale": 0.96, "min_wave": 1, "weight": 40, "flier": false},
		{"id": "hum_musk", "name": "Imperial Musketeer", "role": "Ranged Gunner", "hp_mult": 0.72, "spd_mult": 0.95, "dmg_mult": 1.15, "range": 250.0, "wtype": "musket", "wpn": "wpn_musket", "torso": "torso_enemy_t1", "head": "", "wings": "", "body": "humanoid", "proj": "enemy_musket", "scale": 0.92, "min_wave": 1, "weight": 28, "flier": false},
		{"id": "hum_knight", "name": "Greatshield Knight", "role": "Armored Tank", "hp_mult": 1.85, "spd_mult": 0.76, "dmg_mult": 1.25, "range": 50.0, "wtype": "sword", "wpn": "wpn_sword", "torso": "torso_enemy_t2", "head": "", "wings": "", "body": "humanoid", "proj": "", "scale": 1.08, "min_wave": 2, "weight": 22, "flier": false},
		{"id": "hum_mage", "name": "Imperial Battle Wizard", "role": "Fireball Caster", "hp_mult": 0.80, "spd_mult": 0.90, "dmg_mult": 1.45, "range": 290.0, "wtype": "fire_staff", "wpn": "wpn_fire_staff", "torso": "torso_mage", "head": "", "wings": "", "body": "humanoid", "proj": "enemy_fireball", "scale": 0.96, "min_wave": 4, "weight": 15, "flier": false}
	],
	"halflings": [
		{"id": "hlf_sling", "name": "Shire Slinger", "role": "Fast Ranged", "hp_mult": 0.85, "spd_mult": 1.08, "dmg_mult": 0.90, "range": 215.0, "wtype": "bow", "wpn": "wpn_bow", "torso": "", "head": "", "wings": "", "body": "humanoid", "proj": "enemy_arrow", "scale": 0.74, "min_wave": 1, "weight": 38, "flier": false},
		{"id": "hlf_scout", "name": "Pantry Knife-Scout", "role": "Swarm Flanker", "hp_mult": 0.80, "spd_mult": 1.32, "dmg_mult": 0.95, "range": 42.0, "wtype": "twin_blades", "wpn": "wpn_blade_t1", "torso": "", "head": "", "wings": "", "body": "humanoid", "proj": "", "scale": 0.72, "min_wave": 1, "weight": 34, "flier": false},
		{"id": "hlf_sapper", "name": "Hot-Pot Bomb Sapper", "role": "Explosive Bomber", "hp_mult": 0.95, "spd_mult": 0.96, "dmg_mult": 1.55, "range": 210.0, "wtype": "bomb", "wpn": "wpn_bomb", "torso": "torso_enemy_t2", "head": "", "wings": "", "body": "humanoid", "proj": "enemy_bomb", "scale": 0.78, "min_wave": 2, "weight": 20, "flier": false},
		{"id": "hlf_guard", "name": "Briar Outrider", "role": "Sturdy Defender", "hp_mult": 1.55, "spd_mult": 0.95, "dmg_mult": 1.20, "range": 48.0, "wtype": "spear", "wpn": "wpn_spear", "torso": "torso_enemy_t3", "head": "", "wings": "", "body": "humanoid", "proj": "", "scale": 0.82, "min_wave": 4, "weight": 16, "flier": false}
	],
	"orcs": [
		{"id": "orc_gob", "name": "Goblin Sneak", "role": "Fast Swarm", "hp_mult": 0.58, "spd_mult": 1.42, "dmg_mult": 0.75, "range": 42.0, "wtype": "twin_blades", "wpn": "wpn_blade_t1", "torso": "", "head": "", "wings": "", "body": "humanoid", "proj": "", "scale": 0.72, "min_wave": 1, "weight": 34, "flier": false},
		{"id": "orc_boy", "name": "Orc Choppa Boy", "role": "Heavy Cleaver", "hp_mult": 1.15, "spd_mult": 1.0, "dmg_mult": 1.10, "range": 50.0, "wtype": "axe", "wpn": "wpn_axe", "torso": "", "head": "", "wings": "", "body": "humanoid", "proj": "", "scale": 1.02, "min_wave": 1, "weight": 36, "flier": false},
		{"id": "orc_brute", "name": "Black-Orc Brute", "role": "Giant Juggernaut", "hp_mult": 2.15, "spd_mult": 0.78, "dmg_mult": 1.65, "range": 58.0, "wtype": "halberd", "wpn": "wpn_greataxe", "torso": "torso_enemy_t3", "head": "", "wings": "", "body": "humanoid", "proj": "", "scale": 1.24, "min_wave": 2, "weight": 18, "flier": false},
		{"id": "orc_shaman", "name": "Goblin Waaagh Shaman", "role": "Lightning Caster", "hp_mult": 0.82, "spd_mult": 0.96, "dmg_mult": 1.40, "range": 270.0, "wtype": "staff", "wpn": "wpn_staff_t1", "torso": "torso_mage", "head": "", "wings": "", "body": "humanoid", "proj": "enemy_waaagh", "scale": 0.82, "min_wave": 3, "weight": 16, "flier": false}
	],
	"elves": [
		{"id": "elf_bow", "name": "Glade Longbowman", "role": "Long-Range Sniper", "hp_mult": 0.82, "spd_mult": 1.04, "dmg_mult": 1.15, "range": 300.0, "wtype": "bow", "wpn": "wpn_bow", "torso": "", "head": "", "wings": "", "body": "humanoid", "proj": "enemy_arrow", "scale": 0.94, "min_wave": 1, "weight": 36, "flier": false},
		{"id": "elf_dance", "name": "Wardancer Blademaster", "role": "Fast Duelist", "hp_mult": 0.95, "spd_mult": 1.38, "dmg_mult": 1.25, "range": 48.0, "wtype": "twin_blades", "wpn": "wpn_blade_t2", "torso": "torso_marksman", "head": "", "wings": "", "body": "humanoid", "proj": "", "scale": 0.96, "min_wave": 1, "weight": 28, "flier": false},
		{"id": "elf_mage", "name": "High-Elf Battlemage", "role": "Starfire Caster", "hp_mult": 0.88, "spd_mult": 0.98, "dmg_mult": 1.50, "range": 310.0, "wtype": "staff", "wpn": "wpn_staff_t2", "torso": "torso_mage", "head": "", "wings": "", "body": "humanoid", "proj": "enemy_starfire", "scale": 0.98, "min_wave": 2, "weight": 20, "flier": false},
		{"id": "elf_phx", "name": "Phoenix Guard", "role": "Elite Halberdier", "hp_mult": 1.75, "spd_mult": 1.0, "dmg_mult": 1.45, "range": 56.0, "wtype": "halberd", "wpn": "wpn_halberd_t3", "torso": "torso_enemy_t3", "head": "", "wings": "", "body": "humanoid", "proj": "", "scale": 1.06, "min_wave": 4, "weight": 16, "flier": false}
	],
	"dwarves": [
		{"id": "dwf_axe", "name": "Clan Axe-Warrior", "role": "Sturdy Frontline", "hp_mult": 1.15, "spd_mult": 1.0, "dmg_mult": 1.05, "range": 48.0, "wtype": "axe", "wpn": "wpn_axe", "torso": "", "head": "", "wings": "", "body": "humanoid", "proj": "", "scale": 0.88, "min_wave": 1, "weight": 34, "flier": false},
		{"id": "dwf_thund", "name": "Thunderer Gunner", "role": "Heavy Rifleman", "hp_mult": 0.95, "spd_mult": 0.95, "dmg_mult": 1.35, "range": 265.0, "wtype": "musket", "wpn": "wpn_musket", "torso": "torso_enemy_t2", "head": "", "wings": "", "body": "humanoid", "proj": "enemy_musket", "scale": 0.86, "min_wave": 1, "weight": 28, "flier": false},
		{"id": "dwf_iron", "name": "Ironbreaker Shieldwall", "role": "Fortress Tank", "hp_mult": 2.25, "spd_mult": 0.80, "dmg_mult": 1.15, "range": 48.0, "wtype": "sword", "wpn": "wpn_sword", "torso": "torso_enemy_t3", "head": "", "wings": "", "body": "humanoid", "proj": "", "scale": 0.94, "min_wave": 2, "weight": 22, "flier": false},
		{"id": "dwf_rune", "name": "Runesmith Hammerer", "role": "Runic Crusher", "hp_mult": 1.85, "spd_mult": 0.88, "dmg_mult": 1.75, "range": 54.0, "wtype": "halberd", "wpn": "wpn_warhammer", "torso": "torso_enemy_t4", "head": "", "wings": "", "body": "humanoid", "proj": "", "scale": 0.98, "min_wave": 3, "weight": 16, "flier": false}
	],
	"lizards": [
		{"id": "liz_skink", "name": "Skink Blowdart", "role": "Venom Skirmisher", "hp_mult": 0.68, "spd_mult": 1.38, "dmg_mult": 1.0, "range": 235.0, "wtype": "blowdart", "wpn": "wpn_blowdart", "torso": "torso_lizard", "head": "", "wings": "", "body": "humanoid", "proj": "enemy_venom", "scale": 0.76, "min_wave": 1, "weight": 34, "flier": false},
		{"id": "liz_saurus", "name": "Saurus Spear-Warrior", "role": "Armored Phalanx", "hp_mult": 1.25, "spd_mult": 0.98, "dmg_mult": 1.15, "range": 54.0, "wtype": "spear", "wpn": "wpn_spear", "torso": "torso_lizard", "head": "", "wings": "", "body": "humanoid", "proj": "", "scale": 1.04, "min_wave": 1, "weight": 34, "flier": false},
		{"id": "liz_krox", "name": "Kroxigor Great-Mauler", "role": "Colossal Brute", "hp_mult": 2.30, "spd_mult": 0.82, "dmg_mult": 1.75, "range": 62.0, "wtype": "halberd", "wpn": "wpn_warhammer", "torso": "torso_lizard", "head": "", "wings": "", "body": "humanoid", "proj": "", "scale": 1.30, "min_wave": 2, "weight": 18, "flier": false},
		{"id": "liz_slann", "name": "Temple Solar Priest", "role": "Solar-Beam Caster", "hp_mult": 1.10, "spd_mult": 0.84, "dmg_mult": 1.60, "range": 300.0, "wtype": "fire_staff", "wpn": "wpn_fire_staff", "torso": "torso_mage", "head": "", "wings": "", "body": "humanoid", "proj": "enemy_fireball", "scale": 1.02, "min_wave": 3, "weight": 14, "flier": false}
	],
	"dungeon": [
		{"id": "dng_harpy", "name": "Blood Harpy", "role": "Winged Swooper", "hp_mult": 0.78, "spd_mult": 1.48, "dmg_mult": 1.10, "range": 46.0, "wtype": "twin_blades", "wpn": "wpn_blade_t2", "torso": "torso_enemy_t4", "head": "", "wings": "wings_dark", "body": "humanoid", "proj": "", "scale": 0.90, "min_wave": 1, "weight": 32, "flier": true},
		{"id": "dng_beholder", "name": "Beholder Evil Eye", "role": "Floating Beam Orb", "hp_mult": 1.05, "spd_mult": 0.92, "dmg_mult": 1.50, "range": 310.0, "wtype": "staff", "wpn": "", "torso": "", "head": "", "wings": "", "body": "beholder", "proj": "enemy_eyebeam", "scale": 1.02, "min_wave": 1, "weight": 26, "flier": true},
		{"id": "dng_mino", "name": "Labyrinth Minotaur", "role": "Horned Juggernaut", "hp_mult": 2.10, "spd_mult": 0.94, "dmg_mult": 1.75, "range": 60.0, "wtype": "halberd", "wpn": "wpn_greataxe", "torso": "torso_enemy_t3", "head": "head_minotaur", "wings": "", "body": "humanoid", "proj": "", "scale": 1.28, "min_wave": 2, "weight": 24, "flier": false},
		{"id": "dng_drake", "name": "Obsidian Black Drake", "role": "Fire-Breathing Wyrm", "hp_mult": 2.65, "spd_mult": 1.05, "dmg_mult": 2.10, "range": 250.0, "wtype": "fire_staff", "wpn": "", "torso": "torso_enemy_t4", "head": "head_dragon", "wings": "wings_dark", "body": "humanoid", "proj": "enemy_dragonfire", "scale": 1.32, "min_wave": 3, "weight": 18, "flier": true}
	],
	"demons": [
		{"id": "dem_imp", "name": "Rift Imp", "role": "Fast Hell-Swarm", "hp_mult": 0.62, "spd_mult": 1.46, "dmg_mult": 0.88, "range": 42.0, "wtype": "twin_blades", "wpn": "wpn_blade_t1", "torso": "torso_demon", "head": "", "wings": "wings_demon", "body": "humanoid", "proj": "", "scale": 0.74, "min_wave": 1, "weight": 34, "flier": true},
		{"id": "dem_blood", "name": "Bloodletter Reaver", "role": "Hellblade Berserker", "hp_mult": 1.20, "spd_mult": 1.15, "dmg_mult": 1.35, "range": 52.0, "wtype": "twin_blades", "wpn": "wpn_blade_t3", "torso": "torso_demon", "head": "", "wings": "", "body": "humanoid", "proj": "", "scale": 1.04, "min_wave": 1, "weight": 30, "flier": false},
		{"id": "dem_pyro", "name": "Hellfire Pyromancer", "role": "Brimstone Caster", "hp_mult": 1.0, "spd_mult": 0.96, "dmg_mult": 1.70, "range": 300.0, "wtype": "fire_staff", "wpn": "wpn_fire_staff", "torso": "torso_mage", "head": "", "wings": "", "body": "humanoid", "proj": "enemy_fireball", "scale": 1.0, "min_wave": 2, "weight": 20, "flier": false},
		{"id": "dem_pit", "name": "Pit Fiend Juggernaut", "role": "Winged Demon Lord", "hp_mult": 2.60, "spd_mult": 0.90, "dmg_mult": 2.15, "range": 62.0, "wtype": "halberd", "wpn": "wpn_greataxe", "torso": "torso_demon", "head": "", "wings": "wings_demon", "body": "humanoid", "proj": "", "scale": 1.34, "min_wave": 3, "weight": 16, "flier": false}
	]
}

const HEROES: Dictionary = {
	"marksman": {
		"id": "marksman", "name": "Dusk Marksman", "role": "Rampart Sniper (Split/Bleed/Poison Bolts)",
		"head_part": "head_marksman", "torso_part": "torso_marksman", "weapon_key": "crossbow", "weapon_type": "crossbow", "shield_part": "",
		"armor_c": "#581c87", "armor_hi": "#9333ea", "armor_dk": "#2e1065", "trim_c": "#e879f9", "cape_c": "#3b0764",
		"retinue_name": "Repeater Arbalest", "retinue_head": "head_arbalest", "retinue_torso": "torso_marksman", "retinue_wpn": "wpn_crossbow_t1", "retinue_wtype": "crossbow", "retinue_shield": "",
		"retinue_style": "skirmish_ranged", "retinue_hp": 68, "retinue_speed": 105.0, "retinue_range": 260.0,
		"unlocked_default": true, "base_min_dmg": 6, "base_max_dmg": 12, "retinue_min_dmg": 2, "retinue_max_dmg": 5,
		"cooldown": 0.70, "range": 560.0, "aoe": 0.0, "crit_chance": 0.12,
		"pos_tile": Vector2(15.6, 7.6), "rally_offset": Vector2(160, -110),
		"branches": [
			{"id": "sniper", "name": "Shadow Sniper", "desc": "Crimson Piercing Rail-Lance | +45-80 Dmg & +20% Crit", "min_bonus": 45, "max_bonus": 80, "crit_bonus": 0.20, "cd_mult": 1.0, "aoe_bonus": 0.0},
			{"id": "volley", "name": "Volley Master", "desc": "Fires 3-Bolt Spread Fan | +15-30 Dmg & 30% Faster", "min_bonus": 15, "max_bonus": 30, "crit_bonus": 0.05, "cd_mult": 0.70, "aoe_bonus": 0.0},
			{"id": "venom", "name": "Venom Stalker", "desc": "Toxic Acid Cloud Bolts (65px AoE) | +28-50 Dmg", "min_bonus": 28, "max_bonus": 50, "crit_bonus": 0.08, "cd_mult": 0.88, "aoe_bonus": 65.0}
		]
	},
	"vanguard": {
		"id": "vanguard", "name": "Blood Vanguard", "role": "Gatehouse Cleaver",
		"head_part": "head_vanguard", "torso_part": "torso_vanguard", "weapon_key": "halberd", "weapon_type": "halberd", "shield_part": "shd_dread",
		"armor_c": "#7f1d1d", "armor_hi": "#dc2626", "armor_dk": "#450a0a", "trim_c": "#fbbf24", "cape_c": "#450a0a",
		"retinue_name": "Dread Spearman", "retinue_head": "head_spearman", "retinue_torso": "torso_vanguard", "retinue_wpn": "wpn_spear", "retinue_wtype": "spear", "retinue_shield": "shd_dread",
		"retinue_style": "melee_hunter", "retinue_hp": 140, "retinue_speed": 115.0, "retinue_range": 48.0,
		"unlocked_default": false, "base_min_dmg": 12, "base_max_dmg": 22, "retinue_min_dmg": 4, "retinue_max_dmg": 10,
		"cooldown": 0.90, "range": 240.0, "aoe": 62.0, "crit_chance": 0.10,
		"pos_tile": Vector2(17.1, 9.5), "rally_offset": Vector2(130, 0),
		"branches": [
			{"id": "exec", "name": "Executioner", "desc": "Golden-Crimson Guillotine Wave | +65-115 Dmg & +15% Crit", "min_bonus": 65, "max_bonus": 115, "crit_bonus": 0.15, "cd_mult": 0.95, "aoe_bonus": 18.0},
			{"id": "bulwark", "name": "Iron Bulwark", "desc": "Knockback Obsidian Slam Ring (110px) | +40-70 Dmg", "min_bonus": 40, "max_bonus": 70, "crit_bonus": 0.05, "cd_mult": 0.88, "aoe_bonus": 52.0},
			{"id": "reaver", "name": "Crimson Reaver", "desc": "Twin Scarlet X-Slash Waves | 35% Faster & +42-78 Dmg", "min_bonus": 42, "max_bonus": 78, "crit_bonus": 0.10, "cd_mult": 0.65, "aoe_bonus": 14.0}
		]
	},
	"weaver": {
		"id": "weaver", "name": "Dread Weaver", "role": "Arcane Rampart Caster",
		"head_part": "head_weaver", "torso_part": "torso_weaver", "weapon_key": "staff", "weapon_type": "staff", "shield_part": "",
		"armor_c": "#1e1b4b", "armor_hi": "#4f46e5", "armor_dk": "#0f0d2b", "trim_c": "#38bdf8", "cape_c": "#312e81",
		"retinue_name": "Void Acolyte", "retinue_head": "head_acolyte", "retinue_torso": "torso_weaver", "retinue_wpn": "wpn_staff_t1", "retinue_wtype": "staff", "retinue_shield": "",
		"retinue_style": "skirmish_ranged", "retinue_hp": 62, "retinue_speed": 98.0, "retinue_range": 280.0,
		"unlocked_default": false, "base_min_dmg": 14, "base_max_dmg": 28, "retinue_min_dmg": 5, "retinue_max_dmg": 11,
		"cooldown": 1.22, "range": 540.0, "aoe": 86.0, "crit_chance": 0.10,
		"pos_tile": Vector2(15.6, 11.4), "rally_offset": Vector2(165, 110),
		"branches": [
			{"id": "harvester", "name": "Soul Harvester", "desc": "Spectral Soul-Scythe Nova | +80-135 Dmg & +25px AoE", "min_bonus": 80, "max_bonus": 135, "crit_bonus": 0.10, "cd_mult": 0.95, "aoe_bonus": 25.0},
			{"id": "frost", "name": "Frost Binder", "desc": "Ice-Lance Meteor (Slows Enemies 40%!) | +50-90 Dmg", "min_bonus": 50, "max_bonus": 90, "crit_bonus": 0.08, "cd_mult": 0.86, "aoe_bonus": 48.0},
			{"id": "chaos", "name": "Chaos Conduit", "desc": "Forked Chain-Lightning Arcs (3 Targets) | +58-105 Dmg", "min_bonus": 58, "max_bonus": 105, "crit_bonus": 0.15, "cd_mult": 0.68, "aoe_bonus": 15.0}
		]
	},
	"corsair": {
		"id": "corsair", "name": "Reaver Corsair", "role": "Crit & Slaver Specialist",
		"head_part": "head_corsair", "torso_part": "torso_corsair", "weapon_key": "blade", "weapon_type": "twin_blades", "shield_part": "",
		"armor_c": "#115e59", "armor_hi": "#14b8a6", "armor_dk": "#042f2e", "trim_c": "#fbbf24", "cape_c": "#134e4a",
		"retinue_name": "Chain Raider", "retinue_head": "head_raider", "retinue_torso": "torso_corsair", "retinue_wpn": "wpn_blade_t1", "retinue_wtype": "twin_blades", "retinue_shield": "",
		"retinue_style": "melee_hunter", "retinue_hp": 104, "retinue_speed": 140.0, "retinue_range": 48.0,
		"unlocked_default": false, "base_min_dmg": 10, "base_max_dmg": 20, "retinue_min_dmg": 4, "retinue_max_dmg": 9,
		"cooldown": 0.62, "range": 440.0, "aoe": 0.0, "crit_chance": 0.25,
		"pos_tile": Vector2(15.6, 4.4), "rally_offset": Vector2(215, -55),
		"branches": [
			{"id": "slavemaster", "name": "Slave Master", "desc": "Weighted Capture-Chain Bolo (Slows & +18% Capture) | +38-68 Dmg", "min_bonus": 38, "max_bonus": 68, "crit_bonus": 0.12, "cd_mult": 0.85, "aoe_bonus": 0.0},
			{"id": "bladedancer", "name": "Blade Dancer", "desc": "Fires 3 Spinning Teal Chakrams | +30% Crit & Faster", "min_bonus": 45, "max_bonus": 82, "crit_bonus": 0.30, "cd_mult": 0.68, "aoe_bonus": 0.0},
			{"id": "plunder", "name": "Plunder Captain", "desc": "Explosive Black-Powder Grapeshot (75px) | +60-110 Dmg", "min_bonus": 60, "max_bonus": 110, "crit_bonus": 0.15, "cd_mult": 0.82, "aoe_bonus": 75.0}
		]
	}
}

# Farming REMOVED -> Replaced with Dark Elf Food Abattoir (butchers hauled corpses into Food!)
const BUILDINGS: Dictionary = {
	"pens": {"id": "pens", "name": "Holding Pens", "sprite": "bld_pens", "tile": Vector2i(4, 13), "unlocked_default": true, "workplace": false, "desc": "Houses captured slaves. Upgrade in Spiderweb for higher Slave Cap & Haulers."},
	"abattoir": {"id": "abattoir", "name": "Abattoir", "sprite": "bld_abattoir", "tile": Vector2i(12, 2), "unlocked_default": true, "workplace": false, "desc": "Staffed by a massive Dark Elf Butcher (separate from slaves). Turns hauled corpses into Food rations."},
	"lumber": {"id": "lumber", "name": "Shadow Lumber Mill", "sprite": "bld_lumber", "tile": Vector2i(6, 3), "unlocked_default": true, "workplace": true, "produces": {"wood": 0.72}, "best_factions": ["elves", "orcs"], "desc": "Processes timber from the fortress grove for walls, wagons, and towers."},
	"quarry": {"id": "quarry", "name": "Deep Quarry & Mines", "sprite": "bld_quarry", "tile": Vector2i(6, 16), "unlocked_default": true, "workplace": true, "produces": {"stone": 0.70, "iron": 0.42, "crystals": 0.12}, "best_factions": ["dwarves", "orcs", "dungeon", "lizards"], "desc": "Extracts Stone, Iron, and deep Crystals (Dwarves & Dungeon excel)."},
	"foundry": {"id": "foundry", "name": "Alloy Foundry", "sprite": "bld_foundry", "tile": Vector2i(9, 16), "unlocked_default": false, "workplace": true, "produces": {"aluminum": 0.38, "titanium": 0.24, "alloys": 0.11}, "best_factions": ["dwarves", "demons", "lizards"], "desc": "Refines Aluminum, Titanium, and engineered Darksteel/Void-Alloys."},
	"forge": {"id": "forge", "name": "Citadel Forge", "sprite": "bld_forge", "tile": Vector2i(11, 12), "unlocked_default": false, "workplace": false, "desc": "Temper RNG battle-loot gear or craft baseline blueprint equipment."},
	"soul": {"id": "soul", "name": "Soul Refinery", "sprite": "bld_soul", "tile": Vector2i(12, 16), "unlocked_default": false, "workplace": true, "produces": {"souls": 0.35, "crystals": 0.20}, "best_factions": ["demons", "dungeon", "elves"], "desc": "Distills Souls & Arcane Crystals for high-tier upgrades and Void-Alloys."},
	"market": {"id": "market", "name": "Slave Market Post", "sprite": "bld_market", "tile": Vector2i(11, 7), "unlocked_default": false, "workplace": true, "produces": {"gold": 1.15}, "best_factions": ["halflings", "humans"], "desc": "Generates Gold and unlocks permanent Artifact trades for surplus captives."},
	"turret_n": {"id": "turret_n", "name": "Aluminum Repeater Tower", "sprite": "bld_turret", "tile": Vector2i(16, 2), "unlocked_default": false, "workplace": false, "desc": "Automated magitech rampart turret atop the North Wall."},
	"turret_s": {"id": "turret_s", "name": "Titanium Siege Battery", "sprite": "bld_turret", "tile": Vector2i(16, 17), "unlocked_default": false, "workplace": false, "desc": "Heavy automated Titanium siege mortar atop the South Wall."}
}

const ARTIFACTS: Array[Dictionary] = [
	{"id": "art_shackles", "name": "Runic Shackles", "cost_marks": 20, "desc": "+12% Enemy Capture Chance", "effect": "capture_chance", "val": 0.12},
	{"id": "art_whip", "name": "Taskmaster's Sigil", "cost_marks": 35, "desc": "+40% All Workplace Production", "effect": "workplace_mult", "val": 0.40},
	{"id": "art_obsidian_core", "name": "Obsidian Heartstone", "cost_marks": 55, "desc": "+25-50 Flat Damage to ALL Heroes & Retinues", "effect": "flat_dmg", "min_val": 25, "max_val": 50},
	{"id": "art_alloy_blueprint", "name": "Dwarven Crucible Codex", "cost_marks": 85, "desc": "+60% Aluminum, Titanium & Alloy Output", "effect": "alloy_mult", "val": 0.60},
	{"id": "art_dragonskull", "name": "Obsidian Dragon Idol", "cost_marks": 130, "desc": "+100-200 Flat Damage to ALL Heroes", "effect": "flat_dmg", "min_val": 100, "max_val": 200},
	{"id": "art_rift_crown", "name": "Crown of Eternal Tithes", "cost_marks": 210, "desc": "+250-500 Flat Damage & +50% Gold/Loot", "effect": "flat_dmg", "min_val": 250, "max_val": 500}
]

var SPIDERWEB_NODES: Array[Dictionary] = []
var _blueprint_list: Array[Dictionary] = []

const PREFIXES: Array[Dictionary] = [
	{"name": "Brutal", "stat": "dmg_pct", "val": 0.18},
	{"name": "Keen", "stat": "crit", "val": 0.06},
	{"name": "Piercing", "stat": "armor_pen", "val": 0.10},
	{"name": "Swift", "stat": "spd_bonus", "val": 0.08},
	{"name": "Bastion", "stat": "gate_hp", "val": 220},
	{"name": "Warband", "stat": "retinue_hp", "val": 45},
	{"name": "Slaver's", "stat": "capture_bonus", "val": 0.06},
	{"name": "Gilded", "stat": "loot_bonus", "val": 0.14},
	{"name": "Far-Sight", "stat": "range_bonus", "val": 38.0},
	{"name": "Cataclysmic", "stat": "aoe_bonus", "val": 22.0}
]

const SUFFIXES: Array[Dictionary] = [
	{"name": "of Slaughter", "stat": "crit_mult", "val": 0.25},
	{"name": "of the Abyss", "stat": "dmg_pct", "val": 0.22},
	{"name": "of Sundering", "stat": "armor_pen", "val": 0.12},
	{"name": "of Alacrity", "stat": "spd_bonus", "val": 0.09},
	{"name": "of the Citadel", "stat": "gate_hp", "val": 280},
	{"name": "of Plunder", "stat": "loot_bonus", "val": 0.16},
	{"name": "of Chains", "stat": "capture_bonus", "val": 0.07},
	{"name": "of Precision", "stat": "crit", "val": 0.07}
]

const BASE_ITEM_NAMES: Dictionary = {
	"marksman": {
		"weapon": ["Iron Repeater", "Steel Crossbow", "Aluminum Railbow", "Void-Alloy Sky-Piercer"],
		"helm": ["Shadowleaf Cowl", "Optic Visor", "Titanium Hawk-Circlet", "Void Sniper Crown"],
		"armor": ["Nightshade Brigandine", "Feather-Mail Coat", "Darksteel Ranger Plate", "Obsidian Wraith Mantle"],
		"gloves": ["Drawstring Bracers", "Quick-Loader Gloves", "Titanium Steady-Grip", "Deadeye Gauntlets"],
		"relic": ["Barbed Quiver", "Venom Satchel", "Crystal Scope Prism", "Heart of Endless Volley"]
	},
	"vanguard": {
		"weapon": ["Steel Halberd", "Executioner Glaive", "Darksteel World-Cleaver", "Obsidian Titan-Breaker"],
		"helm": ["Ironhorn Barbute", "Skull Greathelm", "Titanium Warlord Crown", "Abyssal Juggernaut Helm"],
		"armor": ["Crimson Scale Hauberk", "Steel Bastion Plate", "Titanium Spiked Cuirass", "Obsidian Fortress Plate"],
		"gloves": ["Spiked Vambraces", "Crusher Gauntlets", "Titanium Cleave-Fists", "Bloodlord Gauntlets"],
		"relic": ["Gate Medallion", "Warband Banner Crest", "Darksteel Blood-Chalice", "Unbroken Wall Sigil"]
	},
	"weaver": {
		"weapon": ["Crystal Conduit", "Soul-Amplifier Staff", "Void-Alloy Singularity", "Obsidian Rift Scepter"],
		"helm": ["Acolyte Dusk Hood", "Resonance Diadem", "Soul-Woven Hood", "Astral Arch-Weaver Tiara"],
		"armor": ["Runed Vestments", "Conduit Robes", "Crystal War Mantle", "Abyssal Rift Shroud"],
		"gloves": ["Silk Casting Wraps", "Arcane Focus Cuffs", "Soul-Channel Bracers", "Rift-Weaver Grips"],
		"relic": ["Soul Phylactery", "Frost-Core Talisman", "Storm-Spark Grimoire", "Eye of the Abyss"]
	},
	"corsair": {
		"weapon": ["Chain-Sabers", "Aluminum Twin-Blades", "Void Slaver Hooks", "Nightmare Corsair Fangs"],
		"helm": ["Raider Bandana", "Captain Tricorne", "Aluminum Visor-Mask", "Dread Admiral Circlet"],
		"armor": ["Sea-Drake Coat", "Scale Jerkin", "Darksteel Corsair Coat", "Leviathan Harness"],
		"gloves": ["Chain-Link Grips", "Quick-Draw Cuffs", "Titanium Hook-Gauntlets", "Slaver King Shackles"],
		"relic": ["Iron Net Weight", "Plunderer Compass", "Runic Capture Ledger", "Black-Flag Seal"]
	}
}

func _ready() -> void:
	_build_craftable_blueprints()
	_build_huge_spiderweb()

func get_craftable_blueprints_for(hid: String, slot: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for bp in _blueprint_list:
		if str(bp["hero"]) == hid and str(bp["slot"]) == slot:
			out.append(bp)
	return out

func get_blueprint_def(bp_id: String) -> Dictionary:
	for bp in _blueprint_list:
		if str(bp["id"]) == bp_id: return bp
	return {}

func roll_rng_gear(wave: int, unlocked_heroes: Array[String], forced_min_rarity: int = 1, bonus_luck: float = 0.0) -> Dictionary:
	var hid: String = unlocked_heroes[randi() % unlocked_heroes.size()] if not unlocked_heroes.is_empty() else "marksman"
	var slot: String = GEAR_SLOTS[randi() % GEAR_SLOTS.size()]

	# Weighted rarity pool: prevents 100% Legendary collapse at high wave/luck!
	var wf: float = minf(2.5, float(wave) * 0.04)
	var lk: float = clampf(bonus_luck, 0.0, 1.35)
	var w_arr: Array[float] = [
		maxf(24.0, 68.0 - wf * 6.5 - lk * 10.0),
		22.0 + wf * 2.5 + lk * 3.2,
		7.5 + wf * 2.8 + lk * 4.5,
		2.0 + wf * 1.4 + lk * 3.0,
		0.5 + wf * 0.50 + lk * 1.60
	]
	var min_r: int = clampi(forced_min_rarity, 1, 5)
	for ri in range(min_r - 1):
		w_arr[ri] = 0.0
	var tot_w: float = 0.0
	for wv in w_arr:
		tot_w += wv
	var pick_v: float = randf() * maxf(0.001, tot_w)
	var acc_w: float = 0.0
	var rarity: int = min_r
	for ri in range(5):
		acc_w += w_arr[ri]
		if pick_v <= acc_w and w_arr[ri] > 0.0:
			rarity = ri + 1
			break

	var rmeta: Dictionary = RARITY_META[rarity]
	var r_mult: float = float(rmeta["mult"])
	var icon_tier: int = int(rmeta["icon_tier"])
	var w_scale: float = 1.0 + float(maxi(0, wave - 1)) * 0.14
	var variance: float = randf_range(0.86, 1.18)

	var wkey: String = str(HEROES[hid]["weapon_key"])
	var icon_name: String = "icon_weapon_%s_t%d" % [wkey, icon_tier] if slot == "weapon" else "icon_%s_t%d" % [slot, icon_tier]
	var base_names: Array = BASE_ITEM_NAMES[hid][slot]
	var base_nm: String = str(base_names[clampi(icon_tier - 1, 0, 3)])

	var item: Dictionary = {
		"uid": "loot_%d_%d" % [Time.get_ticks_usec(), randi() % 100000],
		"name": base_nm, "hero": hid, "slot": slot, "rarity": rarity,
		"rarity_label": str(rmeta["label"]), "rarity_color": str(rmeta["color"]),
		"tier": icon_tier, "icon": icon_name, "source": "LOOT", "item_level": wave, "temper": 0,
		"min_dmg": 0, "max_dmg": 0, "crit": 0.0, "crit_mult": 0.0, "armor_pen": 0.0,
		"spd_bonus": 0.0, "range_bonus": 0.0, "aoe_bonus": 0.0,
		"retinue_hp": 0, "gate_hp": 0, "capture_bonus": 0.0, "loot_bonus": 0.0
	}

	if slot == "weapon":
		item["min_dmg"] = maxi(4, int(round(9.0 * r_mult * w_scale * variance)))
		item["max_dmg"] = maxi(8, int(round(19.0 * r_mult * w_scale * variance)))
		item["crit"] = snappedf(0.03 * float(rarity) * randf_range(0.85, 1.20), 0.01)
		item["armor_pen"] = snappedf(0.05 * float(rarity) * randf_range(0.8, 1.2), 0.01)
	elif slot == "helm":
		item["min_dmg"] = maxi(2, int(round(4.0 * r_mult * w_scale * variance)))
		item["max_dmg"] = maxi(5, int(round(9.0 * r_mult * w_scale * variance)))
		item["crit"] = snappedf(0.025 * float(rarity) * randf_range(0.85, 1.25), 0.01)
		item["range_bonus"] = float(int(round(16.0 * float(rarity) * randf_range(0.85, 1.2))))
	elif slot == "armor":
		item["retinue_hp"] = maxi(15, int(round(22.0 * r_mult * w_scale * variance)))
		item["gate_hp"] = maxi(80, int(round(135.0 * r_mult * w_scale * variance)))
		item["min_dmg"] = maxi(1, int(round(2.5 * r_mult * w_scale)))
		item["max_dmg"] = maxi(3, int(round(5.5 * r_mult * w_scale)))
	elif slot == "gloves":
		item["min_dmg"] = maxi(3, int(round(5.0 * r_mult * w_scale * variance)))
		item["max_dmg"] = maxi(6, int(round(11.0 * r_mult * w_scale * variance)))
		item["spd_bonus"] = snappedf(0.035 * float(rarity) * randf_range(0.85, 1.2), 0.01)
		item["crit"] = snappedf(0.02 * float(rarity), 0.01)
	elif slot == "relic":
		item["min_dmg"] = maxi(3, int(round(6.0 * r_mult * w_scale * variance)))
		item["max_dmg"] = maxi(7, int(round(13.0 * r_mult * w_scale * variance)))
		item["capture_bonus"] = snappedf(0.025 * float(rarity) * randf_range(0.8, 1.25), 0.01)
		item["loot_bonus"] = snappedf(0.05 * float(rarity) * randf_range(0.8, 1.25), 0.01)

	var affix_cnt: int = int(rmeta["affixes"])
	var dmg_pct_bonus: float = 0.0
	if affix_cnt >= 1:
		var pref: Dictionary = PREFIXES[randi() % PREFIXES.size()]
		item["name"] = "%s %s" % [str(pref["name"]), str(item["name"])]
		dmg_pct_bonus += _apply_affix(item, pref, r_mult, w_scale)
	if affix_cnt >= 2:
		var suff: Dictionary = SUFFIXES[randi() % SUFFIXES.size()]
		item["name"] = "%s %s" % [str(item["name"]), str(suff["name"])]
		dmg_pct_bonus += _apply_affix(item, suff, r_mult, w_scale)
	if affix_cnt >= 3:
		dmg_pct_bonus += _apply_affix(item, PREFIXES[randi() % PREFIXES.size()], r_mult * 0.7, w_scale)
	if affix_cnt >= 4:
		dmg_pct_bonus += _apply_affix(item, SUFFIXES[randi() % SUFFIXES.size()], r_mult * 0.85, w_scale)

	if dmg_pct_bonus > 0.0:
		item["min_dmg"] = int(round(float(item["min_dmg"]) * (1.0 + dmg_pct_bonus)))
		item["max_dmg"] = int(round(float(item["max_dmg"]) * (1.0 + dmg_pct_bonus)))

	if rarity >= 5:
		var uq: Dictionary = LEGENDARY_UNIQUES[randi() % LEGENDARY_UNIQUES.size()]
		item["unique_id"] = str(uq["id"])
		item["unique_name"] = str(uq["name"])
		item["unique_desc"] = str(uq["desc"])
	item["power"] = compute_item_power(item)
	return item

func _apply_affix(item: Dictionary, aff: Dictionary, r_mult: float, w_scale: float) -> float:
	var st: String = str(aff["stat"])
	var v: float = float(aff["val"])
	if st == "dmg_pct": return v
	elif st == "gate_hp" or st == "retinue_hp":
		item[st] = int(item[st]) + int(round(v * (0.65 + r_mult * 0.35) * (0.7 + w_scale * 0.3)))
	elif st == "range_bonus" or st == "aoe_bonus":
		item[st] = float(item[st]) + round(v * (0.7 + r_mult * 0.25))
	else:
		item[st] = snappedf(float(item[st]) + v * (0.65 + r_mult * 0.22), 0.01)
	return 0.0

func compute_item_power(item: Dictionary) -> int:
	var tmp: float = 1.0 + float(int(item.get("temper", 0))) * 0.25
	var p: float = (float(item.get("min_dmg", 0)) + float(item.get("max_dmg", 0))) * 0.8 * tmp
	p += float(item.get("crit", 0.0)) * 220.0 + float(item.get("crit_mult", 0.0)) * 75.0
	p += float(item.get("armor_pen", 0.0)) * 160.0 + float(item.get("spd_bonus", 0.0)) * 240.0
	p += float(item.get("retinue_hp", 0)) * 0.55 + float(item.get("gate_hp", 0)) * 0.12
	p += float(item.get("aoe_bonus", 0.0)) * 1.4 + float(item.get("range_bonus", 0.0)) * 0.6
	p += float(item.get("capture_bonus", 0.0)) * 180.0 + float(item.get("loot_bonus", 0.0)) * 120.0
	return maxi(1, int(round(p)))

func _build_craftable_blueprints() -> void:
	_blueprint_list.clear()
	var tier_costs: Array[Dictionary] = [
		{"iron": 35, "wood": 25, "gold": 65},
		{"aluminum": 40, "iron": 55, "gold": 190},
		{"titanium": 45, "alloys": 40, "crystals": 28}
	]
	for hid in HEROES.keys():
		var wkey: String = str(HEROES[hid]["weapon_key"])
		for slot in GEAR_SLOTS:
			var base_names: Array = BASE_ITEM_NAMES[hid][slot]
			for t_idx in range(3):
				var rarity: int = t_idx + 2
				var rmeta: Dictionary = RARITY_META[rarity]
				var icon_tier: int = int(rmeta["icon_tier"])
				var icon_name: String = "icon_weapon_%s_t%d" % [wkey, icon_tier] if slot == "weapon" else "icon_%s_t%d" % [slot, icon_tier]
				var bp: Dictionary = {
					"id": "bp_%s_%s_t%d" % [str(hid), str(slot), t_idx + 1],
					"name": "Forged " + str(base_names[t_idx]),
					"hero": str(hid), "slot": str(slot),
					"rarity": rarity, "rarity_label": "CRAFTED " + str(rmeta["label"]),
					"rarity_color": str(rmeta["color"]), "tier": icon_tier, "icon": icon_name,
					"cost": tier_costs[t_idx],
					"min_dmg": 0, "max_dmg": 0, "crit": 0.0, "crit_mult": 0.0, "armor_pen": 0.0,
					"spd_bonus": 0.0, "range_bonus": 0.0, "aoe_bonus": 0.0,
					"retinue_hp": 0, "gate_hp": 0, "capture_bonus": 0.0, "loot_bonus": 0.0
				}
				var mult: float = [1.0, 2.4, 5.2][t_idx]
				if slot == "weapon":
					bp["min_dmg"] = int(12 * mult); bp["max_dmg"] = int(24 * mult); bp["crit"] = 0.04 * (t_idx + 1); bp["armor_pen"] = 0.07 * (t_idx + 1)
				elif slot == "helm":
					bp["min_dmg"] = int(5 * mult); bp["max_dmg"] = int(10 * mult); bp["crit"] = 0.03 * (t_idx + 1); bp["range_bonus"] = 20.0 * (t_idx + 1)
				elif slot == "armor":
					bp["retinue_hp"] = int(30 * mult); bp["gate_hp"] = int(180 * mult); bp["min_dmg"] = int(3 * mult); bp["max_dmg"] = int(7 * mult)
				elif slot == "gloves":
					bp["min_dmg"] = int(6 * mult); bp["max_dmg"] = int(12 * mult); bp["spd_bonus"] = 0.05 * (t_idx + 1); bp["crit"] = 0.025 * (t_idx + 1)
				elif slot == "relic":
					bp["min_dmg"] = int(7 * mult); bp["max_dmg"] = int(14 * mult); bp["capture_bonus"] = 0.035 * (t_idx + 1); bp["loot_bonus"] = 0.07 * (t_idx + 1)
				_blueprint_list.append(bp)

func _add_node(id: String, nm: String, spoke: String, pos: Vector2, parents: Array, milestone: bool, max_l: int, cost: Dictionary, desc: String, extra: Dictionary = {}) -> void:
	var d: Dictionary = {
		"id": id, "name": nm, "spoke": spoke, "pos": pos, "parents": parents,
		"milestone": milestone, "max_level": max_l, "cost": cost, "desc": desc
	}
	for k in extra.keys(): d[k] = extra[k]
	SPIDERWEB_NODES.append(d)

func _build_huge_spiderweb() -> void:
	SPIDERWEB_NODES.clear()
	_add_node("heart", "Citadel Heart", "core", Vector2(0, 0), [], true, 1, {}, "The obsidian heart of your fortress. Unlock upgrades before battle across 89 interconnected nodes (including God-Tier Ascensions)!", {"unlocked_default": true})

	# NORTH SPOKE — Walls, Tesla Arc-Coil Towers & Alloys (19 Nodes)
	_add_node("n_stone_walls", "Reinforced Gatehouse", "north", Vector2(0, -105), ["heart"], false, 5, {"stone": 40, "wood": 30}, "+250 Gate Max HP per level & heals gate.")
	_add_node("n_tesla_towers", "Wall Tower Capacity", "north", Vector2(0, -210), ["n_stone_walls"], true, 8, {"iron": 35, "stone": 40, "gold": 55}, "WALL TOWERS: +1 Deployable Wall Tower slot (up to 8!). Place & move Tesla, Ballista, Plague & Frost towers before battle!")
	_add_node("n_tesla_chains", "Arc-Chain Conductors", "north", Vector2(-110, -260), ["n_tesla_towers"], false, 5, {"iron": 40, "gold": 75, "crystals": 6}, "+1 Tesla Chain Lightning jump target per level (2 -> up to 7 enemies!) & +15% Frost Pulse Radius.")
	_add_node("n_tesla_volts", "High-Voltage Capacitors", "north", Vector2(110, -260), ["n_tesla_towers"], false, 5, {"iron": 45, "wood": 40, "gold": 70}, "+18-34 Wall Tower Damage & +12% Wall Tower Fire Rate across ALL 4 tower types per level.")
	_add_node("n_ballista_unlock", "Unlock: Rail-Ballista Tower", "north", Vector2(-215, -215), ["n_tesla_towers"], true, 1, {"wood": 55, "iron": 45, "gold": 80}, "TOWER TYPE: Unlocks Obsidian Rail-Ballista (75% Armor Pen, 2.2x Boss-shredding harpoons!).")
	_add_node("n_mortar_unlock", "Unlock: Plague Mortar Tower", "north", Vector2(215, -215), ["n_tesla_towers"], true, 1, {"iron": 50, "food": 40, "gold": 85}, "TOWER TYPE: Unlocks Plague Alchemical Mortar (lobs corrosive shells leaving 4.5s Acid/Poison pools!).")
	_add_node("n_frost_unlock", "Unlock: Frost Obelisk Tower", "north", Vector2(0, -300), ["n_tesla_chains", "n_tesla_volts"], true, 1, {"stone": 70, "crystals": 12, "gold": 110}, "TOWER TYPE: Unlocks Frost Obelisk (AoE chill shockwaves slowing enemies by 45%!).")
	_add_node("n_masonry", "Obsidian Masonry", "north", Vector2(-135, -165), ["n_stone_walls"], false, 4, {"stone": 55, "gold": 50}, "+15% Gate Max HP & +5 Gate Armor Repair/sec per level.")
	_add_node("n_kilns", "Smelter Kilns", "north", Vector2(135, -165), ["n_stone_walls"], false, 4, {"stone": 50, "iron": 25}, "+15% Stone & Iron extraction speed per level.")
	_add_node("n_steel_walls", "Steel Bastion Walls", "north", Vector2(-215, -315), ["n_masonry", "n_tesla_chains"], true, 1, {"stone": 140, "iron": 90, "gold": 140}, "VISUAL UPGRADE: Steel Curtain Wall & Bastions (+1,200 Gate HP).", {"visual_wall_tier": 2})
	_add_node("n_foundry", "Build Alloy Foundry", "north", Vector2(215, -315), ["n_kilns", "n_tesla_volts"], true, 1, {"stone": 120, "iron": 80, "wood": 90}, "VISUAL UPGRADE: Constructs Alloy Foundry (Aluminum, Titanium & Alloys).", {"visual_building": "foundry"})
	_add_node("n_parapets", "Elevated Parapets", "north", Vector2(0, -345), ["n_tesla_chains", "n_tesla_volts"], false, 4, {"wood": 70, "iron": 45}, "+25 Hero Range & +6% Attack Speed per level.")
	_add_node("n_bauxite", "Bauxite Refining", "north", Vector2(290, -425), ["n_foundry"], false, 5, {"iron": 85, "aluminum": 20, "gold": 120}, "+20% Aluminum output per level.")
	_add_node("n_forge", "Build Citadel Forge", "north", Vector2(150, -445), ["n_foundry"], true, 1, {"iron": 110, "aluminum": 30, "gold": 200}, "VISUAL UPGRADE: Unlocks Gear Tempering & Craftable Fallback Blueprints.", {"visual_building": "forge"})
	_add_node("n_alu_walls", "Aluminum Ramparts", "north", Vector2(-175, -445), ["n_steel_walls", "n_parapets"], true, 1, {"aluminum": 75, "iron": 130, "gold": 320}, "VISUAL UPGRADE: Aluminum Curtain Wall (+3,000 Gate HP & +10% Fire Rate).", {"visual_wall_tier": 3})
	_add_node("n_turret_n", "Aluminum Repeater Tower", "north", Vector2(-10, -455), ["n_parapets", "n_foundry"], true, 1, {"aluminum": 55, "wood": 130, "gold": 280}, "VISUAL UPGRADE: Builds North Wall Turret (twin plasma bolts).", {"visual_building": "turret_n"})
	_add_node("n_tempering", "Master Tempering", "north", Vector2(245, -555), ["n_forge", "n_bauxite"], false, 4, {"aluminum": 45, "titanium": 25, "gold": 250}, "+15% Bonus Flat Damage from all equipped Loot & Forged Gear per level.")
	_add_node("n_overclock", "Twin-Barrel Overclock", "north", Vector2(-10, -575), ["n_turret_n"], false, 4, {"aluminum": 55, "alloys": 18, "gold": 280}, "+18% Automated Turret Fire Rate & +25-45 Turret Damage per level.")
	_add_node("n_ti_shafts", "Deep Titanium Shafts", "north", Vector2(-275, -555), ["n_alu_walls"], false, 5, {"iron": 140, "titanium": 25, "gold": 260}, "+22% Titanium & Alloy production per level.")
	_add_node("n_ti_walls", "Titanium Obsidian Bastion", "north", Vector2(-120, -680), ["n_alu_walls", "n_ti_shafts"], true, 1, {"titanium": 95, "alloys": 55, "gold": 700}, "VISUAL UPGRADE: Ultimate Titanium Curtain Wall (+8,000 Gate HP & Regen).", {"visual_wall_tier": 4})
	_add_node("n_turret_s", "Titanium Siege Battery", "north", Vector2(110, -680), ["n_overclock", "n_tempering"], true, 1, {"titanium": 85, "alloys": 48, "gold": 620}, "VISUAL UPGRADE: Builds South Wall Siege Mortar (heavy explosive shells).", {"visual_building": "turret_s"})
	_add_node("n_aegis_key", "KEYSTONE: Obsidian Aegis", "north", Vector2(0, -795), ["n_ti_walls", "n_turret_s"], true, 1, {"titanium": 160, "alloys": 120, "souls": 90}, "KEYSTONE: +10,000 Gate HP, +60 Gate Regen/sec & +35% Retinue Max HP.")

	# EAST SPOKE — Heroes, Split Arrows, Bleed & Poison DoTs (19 Nodes)
	_add_node("e_sharpen", "Obsidian Quarrels", "east", Vector2(115, 0), ["heart"], false, 5, {"gold": 40, "wood": 25}, "+4-8 Flat Damage to all Heroes & Retinues per level.")
	_add_node("e_split_arrows", "Split-Shaft Volleys", "east", Vector2(220, 0), ["e_sharpen"], true, 4, {"gold": 55, "wood": 40, "iron": 20}, "HERO ARROWS: Arrows/bolts split on impact into 2/3/4/5 homing shards hitting nearby enemies!")
	_add_node("e_bleed_barbs", "Serrated Bleed Barbs", "east", Vector2(215, -105), ["e_sharpen"], false, 5, {"gold": 50, "iron": 25}, "HERO ARROWS: Inflicts stacking Bleed DoT (crimson blood ticks every 0.5s)!")
	_add_node("e_venom_tips", "Nightshade Venom Tips", "east", Vector2(215, 105), ["e_sharpen"], false, 5, {"gold": 50, "food": 25}, "HERO ARROWS: Inflicts stacking Poison DoT (toxic ticks + 18% Slow)!")
	_add_node("e_drills", "Hunting Pack Drills", "east", Vector2(335, -120), ["e_bleed_barbs", "e_split_arrows"], false, 4, {"food": 40, "gold": 60}, "+12% Retinue Move Speed & +15% Retinue Max HP per level.")
	_add_node("e_precision", "Keen Dark-Elf Sight", "east", Vector2(335, 120), ["e_venom_tips", "e_split_arrows"], false, 4, {"gold": 65, "wood": 40}, "+4% Global Crit Chance & +15 Hero Range per level.")
	_add_node("e_vanguard", "Recruit Blood Vanguard", "east", Vector2(455, -155), ["e_drills"], true, 1, {"gold": 150, "iron": 35, "food": 50}, "HERO UNLOCK: Blood Vanguard + melee-hunting Dread Spearmen.", {"unlock_hero": "vanguard"})
	_add_node("e_corsair", "Recruit Reaver Corsair", "east", Vector2(455, 155), ["e_precision"], true, 1, {"gold": 180, "wood": 50, "food": 50}, "HERO UNLOCK: Reaver Corsair + fast-hunting Chain Raiders.", {"unlock_hero": "corsair"})
	_add_node("e_retinue_cap", "Expand Hunting Retinues", "east", Vector2(455, 0), ["e_drills", "e_precision"], false, 3, {"gold": 200, "food": 90, "iron": 55}, "+1 Active Hunting Retinue soldier per Hero (up to 4) & +25% HP.")
	_add_node("e_ret_plate", "Retinue Steel Plating", "east", Vector2(575, -155), ["e_vanguard", "e_retinue_cap"], false, 4, {"iron": 75, "aluminum": 25, "food": 80}, "+30% Retinue Max HP & +8-16 Retinue Flat Damage per level.")
	_add_node("e_reload", "Rapid Volley Protocols", "east", Vector2(575, 155), ["e_corsair", "e_retinue_cap"], false, 4, {"aluminum": 30, "gold": 180}, "+7% Hero & Retinue Attack Speed per level.")
	_add_node("e_weaver", "Recruit Dread Weaver", "east", Vector2(645, -60), ["e_retinue_cap", "e_ret_plate"], true, 1, {"gold": 340, "crystals": 28, "souls": 15}, "HERO UNLOCK: Dread Weaver arcane AoE caster + Void Acolytes.", {"unlock_hero": "weaver"})
	_add_node("e_advancement", "Hero Class Advancements", "east", Vector2(645, 60), ["e_retinue_cap", "e_reload"], true, 1, {"gold": 440, "aluminum": 35, "crystals": 28}, "Unlocks all 12 Hero Branches & signature upgraded projectiles!")
	_add_node("e_arcane_res", "Arcane Resonance", "east", Vector2(760, -140), ["e_weaver"], false, 4, {"crystals": 35, "souls": 25, "gold": 320}, "+14px AoE Blast Radius & +25-45 Weaver/Retinue Damage per level.")
	_add_node("e_lethal", "Lethal Execution", "east", Vector2(760, 140), ["e_advancement"], false, 4, {"aluminum": 45, "alloys": 20, "gold": 340}, "+5% Global Crit Chance & +20-40 Flat Damage per level.")
	_add_node("e_heavy_caliber", "Darksteel Mastery", "east", Vector2(780, 0), ["e_weaver", "e_advancement"], false, 5, {"alloys": 30, "titanium": 30, "gold": 500}, "+45-85 Flat Damage to all Heroes per level.")
	_add_node("e_veterans", "Veteran Hunting Packs", "east", Vector2(895, -75), ["e_arcane_res", "e_heavy_caliber"], false, 2, {"food": 240, "alloys": 45, "gold": 600}, "+1 Extra Hunting Retinue per Hero (up to 6!) & faster respawn.")
	_add_node("e_mythic_arms", "Mythic Weapon Mastery", "east", Vector2(895, 75), ["e_lethal", "e_heavy_caliber"], false, 4, {"alloys": 55, "titanium": 55, "souls": 40}, "+90-170 Flat Damage to ALL Heroes per level.")
	_add_node("e_overlord_key", "KEYSTONE: Shadow Overlord", "east", Vector2(1015, 0), ["e_veterans", "e_mythic_arms"], true, 1, {"alloys": 140, "souls": 110, "crystals": 110}, "KEYSTONE: +250-500 Global Hero Damage & +25% Global Attack Speed!")

	# SOUTH SPOKE — Corpse Wagons, Food Abattoir, Captives & Slave Market (17 Nodes)
	_add_node("s_pens", "Expand Holding Pens", "south", Vector2(0, 105), ["heart"], false, 6, {"wood": 40, "stone": 35, "food": 25}, "+10 Max Slave Capacity & +1 Hauler Thrall per 2 levels.")
	_add_node("s_wagon_cap", "Reinforced Corpse Wagons", "south", Vector2(0, 210), ["s_pens"], true, 6, {"wood": 35, "iron": 20, "gold": 40}, "CORPSE WAGONS: Increases wagon load capacity from 5 -> 7 -> 10 -> 14 -> 18 -> 24 -> 32 corpses!")
	_add_node("s_wagon_fleet", "Corpse Wagon Fleet", "south", Vector2(-120, 255), ["s_wagon_cap"], true, 4, {"wood": 65, "iron": 35, "gold": 85}, "CORPSE WAGONS: Deploys +1 additional wheeled Corpse Wagon (up to 5) & +15% Wagon Speed!")
	_add_node("s_butchery", "Abattoir Butchery", "south", Vector2(120, 255), ["s_wagon_cap"], false, 5, {"food": 35, "iron": 25, "gold": 55}, "+35% 'Food' harvested from every battlefield corpse & lowers captive 'Food' upkeep.")
	_add_node("s_nets", "Barbed Capture Nets", "south", Vector2(-135, 165), ["s_pens"], false, 5, {"gold": 70, "wood": 40, "iron": 25}, "+3% Enemy Capture Chance per level.")
	_add_node("s_market", "Build Slave Market Post", "south", Vector2(180, 355), ["s_butchery"], true, 1, {"wood": 110, "stone": 90, "gold": 150}, "VISUAL UPGRADE: Builds Slave Market for Permanent Artifact trades.", {"visual_building": "market"})
	_add_node("s_shackles", "Reinforced Iron Shackles", "south", Vector2(-180, 355), ["s_nets", "s_wagon_fleet"], false, 4, {"iron": 60, "gold": 120}, "+2.5% Capture Chance & +15% Hauler/Wagon Speed per level.")
	_add_node("s_discipline", "Taskmaster Discipline", "south", Vector2(0, 345), ["s_wagon_fleet", "s_butchery"], false, 5, {"gold": 110, "food": 65}, "+14% Global Workplace Production per level.")
	_add_node("s_soul", "Build Soul Refinery", "south", Vector2(0, 460), ["s_discipline", "s_market"], true, 1, {"stone": 150, "crystals": 22, "gold": 250}, "VISUAL UPGRADE: Constructs Soul Refinery (Souls & Crystals).", {"visual_building": "soul"})
	_add_node("s_haulers", "Aluminum Hauler Carts", "south", Vector2(-175, 470), ["s_shackles"], false, 4, {"aluminum": 25, "wood": 65, "gold": 140}, "+25% Hauler & Corpse Wagon Speed & +15% Workplace Yield per level.")
	_add_node("s_arbitrage", "Market Arbitrage", "south", Vector2(180, 470), ["s_market"], false, 4, {"gold": 220, "marks": 10}, "+25% Gold & Market Marks when selling captives per level.")
	_add_node("s_deep_drills", "Crystal Cavern Drills", "south", Vector2(-120, 580), ["s_haulers", "s_soul"], false, 4, {"aluminum": 45, "crystals": 25, "gold": 240}, "+25% Crystal & Soul Refinery yield per level.")
	_add_node("s_tithes", "Dark Ritual Tithes", "south", Vector2(120, 580), ["s_soul", "s_arbitrage"], false, 4, {"souls": 25, "gold": 280}, "+20% Passive Gold & +10% Global Workplace Speed per level.")
	_add_node("s_foundry_oc", "Overclocked Foundries", "south", Vector2(-150, 690), ["s_deep_drills"], false, 4, {"titanium": 45, "alloys": 25}, "+25% Aluminum, Titanium & Alloy output per level.")
	_add_node("s_grand_auction", "Grand Auction House", "south", Vector2(150, 690), ["s_tithes"], false, 3, {"gold": 500, "alloys": 30, "marks": 25}, "+35% Captive Sale Value & +20 Max Slave Capacity per level.")
	_add_node("s_thrall_stam", "Alchemical Stamina", "south", Vector2(0, 665), ["s_deep_drills", "s_tithes"], false, 4, {"food": 200, "souls": 35, "crystals": 35}, "+20% All Workplace Yield & +2 Hauler Thralls per level.")
	_add_node("s_empire_key", "KEYSTONE: Empire of Chains", "south", Vector2(0, 795), ["s_foundry_oc", "s_grand_auction", "s_thrall_stam"], true, 1, {"alloys": 120, "souls": 120, "marks": 60}, "KEYSTONE: +100% All Workplace Output & +50 Max Slave Capacity!")

	# WEST SPOKE — World Map Conquest, RNG Loot & Bosses (14 Nodes)
	_add_node("w_scouts", "Realm War-Scouts", "west", Vector2(-120, 0), ["heart"], false, 5, {"gold": 55, "food": 30}, "+20% Gold, Resource Loot & +0.8% RNG Gear Drop Rate per level.")
	_add_node("w_plunder", "Plunder Supply Lines", "west", Vector2(-215, -90), ["w_scouts"], false, 4, {"gold": 80, "wood": 45}, "+15% Gold per enemy defeated per level.")
	_add_node("w_salvage", "Battlefield Salvage", "west", Vector2(-215, 90), ["w_scouts"], false, 4, {"gold": 80, "iron": 30}, "+4% Crate Drop Chance & +25% Gear Salvage Yield per level.")
	_add_node("w_dwarves", "Provoke Mountain Holds", "west", Vector2(-335, -130), ["w_plunder"], true, 1, {"gold": 170, "iron": 40}, "PORTAL UNLOCK: Immediately unlocks Mountain Dwarves & Swamp Cold-Bloods.", {"unlock_faction": "dwarves"})
	_add_node("w_dungeon", "Breach Deep Caverns", "west", Vector2(-335, 130), ["w_salvage"], true, 1, {"gold": 280, "stone": 110, "iron": 65}, "PORTAL UNLOCK: Unlocks the HoMM3-style Subterranean Dungeon realm.", {"unlock_faction": "dungeon"})
	_add_node("w_prospect", "Rare Ore Prospecting", "west", Vector2(-345, 0), ["w_plunder", "w_salvage"], false, 4, {"stone": 90, "iron": 60, "gold": 140}, "Battlefield loot crates also grant bonus Iron, Aluminum & Crystals.")
	_add_node("w_bounties", "Elite Bounty Contracts", "west", Vector2(-470, -110), ["w_dwarves", "w_prospect"], false, 4, {"gold": 260, "aluminum": 25}, "+35% Boss Gold & Crate Rewards per level.")
	_add_node("w_relic_hunt", "Relic Scavengers", "west", Vector2(-470, 110), ["w_dungeon", "w_prospect"], false, 4, {"gold": 280, "crystals": 20}, "+1.2% RNG Gear Drop Rate & +10% Higher Rarity Weight per level.")
	_add_node("w_demons", "Open Demon Rifts", "west", Vector2(-565, 0), ["w_bounties", "w_relic_hunt"], true, 1, {"gold": 480, "crystals": 45, "alloys": 22}, "PORTAL UNLOCK: Unlocks Demon Rifts for Soul & Legendary Void-Alloy drops.", {"unlock_faction": "demons"})
	_add_node("w_trophies", "Boss Trophy Vaults", "west", Vector2(-685, -85), ["w_demons"], false, 3, {"alloys": 38, "souls": 42, "gold": 580}, "+20% Boss Trophy Chance & +25% Bonus RNG Gear Drop Chance from Bosses.")
	_add_node("w_warchest", "War-Chest Multipliers", "west", Vector2(-685, 85), ["w_demons"], false, 4, {"alloys": 35, "gold": 520}, "+30% Global Gold & Loot Multiplier per level.")
	_add_node("w_abyss_exp", "Abyssal Expeditions", "west", Vector2(-800, -55), ["w_trophies"], false, 3, {"souls": 65, "titanium": 60, "alloys": 45}, "Boss kills grant +10 Market Marks & +15 Alloys per level.")
	_add_node("w_leg_drops", "Mythic Drop Tables", "west", Vector2(-800, 55), ["w_warchest"], false, 3, {"crystals": 65, "alloys": 50, "gold": 750}, "+18% Legendary Gear Luck & +25% Loot Multiplier per level.")
	_add_node("w_conqueror_key", "KEYSTONE: Realm Conqueror", "west", Vector2(-925, 0), ["w_abyss_exp", "w_leg_drops"], true, 1, {"alloys": 130, "titanium": 110, "souls": 110}, "KEYSTONE: +100% Gold/Loot Drops & +150-300 Global Damage vs Bosses!")

	# 4 CROSS-SPOKE BRIDGES
	_add_node("x_ne_bridge", "Bridge: Forge-Born Guard", "north", Vector2(360, -290), ["n_foundry", "e_vanguard"], false, 3, {"iron": 90, "aluminum": 30, "gold": 180}, "CROSS-SPOKE: +20% Retinue HP & +15-30 Hero/Retinue Damage per level.")
	_add_node("x_se_bridge", "Bridge: Slaver Warbands", "east", Vector2(360, 290), ["e_corsair", "s_market"], false, 3, {"gold": 190, "wood": 90, "food": 80}, "CROSS-SPOKE: +8% Capture Chance & +10% Hero Attack Speed per level.")
	_add_node("x_sw_bridge", "Bridge: Plunder Convoys", "south", Vector2(-310, 310), ["s_shackles", "w_dungeon"], false, 3, {"stone": 100, "gold": 200, "iron": 60}, "CROSS-SPOKE: +25% Hauler/Wagon Speed & +25% Loot Crate Yield per level.")
	_add_node("x_nw_bridge", "Bridge: Siege Surveyors", "west", Vector2(-310, -310), ["w_dwarves", "n_steel_walls"], false, 3, {"stone": 110, "iron": 90, "gold": 190}, "CROSS-SPOKE: +500 Gate Max HP & +15% Stone/Iron/Titanium Yield per level.")

	# ==========================================================================
	# OUTER GOD-TIER ASCENSION & SKILL EVOLUTION RING (12 Massive Nodes — 89 Total!)
	# ==========================================================================
	# NORTH ASCENSION (Fortress, Wall Tier 5, Tower Overdrive, Orbital Beam & Ion Storm)
	_add_node("n_tower_ascension", "ASCENSION: Tower Overdrive", "north", Vector2(180, -765), ["n_turret_s", "n_aegis_key"], true, 3, {"gold": 12000, "aluminum": 240, "titanium": 180, "alloys": 120}, "MASSIVE VISUAL & EFFECT UPGRADE: Wall Towers gain plasma rings & evolve! Tesla calls Sky-Lightning, Ballista multi-pierces entire lines, Plague drops triple Acid clusters, Frost FLASH-FREEZES enemies solid!", {"ascension": true})
	_add_node("n_skill_storm", "SKILL EVO: Ion Storm Tempest", "north", Vector2(-180, -765), ["n_ti_walls", "n_aegis_key"], true, 2, {"gold": 8500, "crystals": 160, "alloys": 110}, "SKILL [2] EVOLUTION: Overcharge now also blasts the battlefield with 12 / 24 roaring Orbital Sky-Lightning Pillars!", {"ascension": true})
	_add_node("n_void_walls", "ASCENSION: Void-Forged Monolith", "north", Vector2(-110, -890), ["n_aegis_key", "n_skill_storm"], true, 1, {"gold": 38000, "titanium": 450, "alloys": 350, "souls": 220}, "WALL TIER 5 VISUAL OVERHAUL: Rebuilds Curtain Wall in Void-Obsidian + shimmering Energy Barrier (+40,000 Gate HP, +250 Regen/s & Void Lightning Thorns!).", {"visual_wall_tier": 5, "ascension": true})
	_add_node("n_orbital_spire", "GOD-TIER: Heart Orbital Beam", "north", Vector2(110, -890), ["n_aegis_key", "n_tower_ascension"], true, 1, {"gold": 140000, "alloys": 850, "crystals": 650, "souls": 550}, "ULTIMATE CITADEL WEAPON: Every 6s the Citadel Heart fires a colossal sweeping Magenta-White Disintegration Laser across the entire battlefield!", {"ascension": true})

	# EAST ASCENSION (Hero Wings/Halo/Double-Cast, Retinue Immortals & Skill [1]/[3] Evolutions)
	_add_node("e_skill_volley", "SKILL EVO: Sky Cataclysm", "east", Vector2(930, -145), ["e_veterans", "e_overlord_key"], true, 2, {"gold": 9000, "wood": 320, "alloys": 120}, "SKILL [1] EVOLUTION: Volley Salvo fires 15 / 27 explosive meteor-bolts across the battlefield with full Split/Bleed/Poison!", {"ascension": true})
	_add_node("e_skill_rally", "SKILL EVO: Immortal Frenzy", "east", Vector2(930, 145), ["e_mythic_arms", "e_overlord_key"], true, 2, {"gold": 9500, "food": 400, "souls": 130}, "SKILL [3] EVOLUTION: Bloodhorn Rally INSTANTLY REVIVES all fallen Retinues, triggers Crimson Shockwave Novas & grants 2x Attack Speed!", {"ascension": true})
	_add_node("e_ret_ascension", "ASCENSION: Abyssal Immortals", "east", Vector2(1070, -100), ["e_overlord_key", "e_skill_volley"], true, 2, {"gold": 32000, "titanium": 320, "alloys": 260, "souls": 180}, "RETINUE VISUAL EVOLUTION: Equips all Hunting Retinues in Void-Gold Ascended Plate with glowing halos, +150% Max HP & 25% Lifesteal!", {"ascension": true})
	_add_node("e_hero_ascension", "GOD-TIER: Abyssal Hero Avatar", "east", Vector2(1095, 75), ["e_overlord_key", "e_skill_rally"], true, 3, {"gold": 48000, "alloys": 380, "souls": 300, "crystals": 260}, "HERO APPEARANCE & POWER EVOLUTION: Lv1 Spectral Shadow-Flame Wings & Aura -> Lv2 Void-Gold Cuirass & Orbiting Runes -> Lv3 Solar-Eclipse Halo, +25% Scale & DOUBLE-CAST Mirrored Attacks!", {"ascension": true})

	# SOUTH ASCENSION (Dreadnought Crushing Wagons, Soul-Harvester Nets & Blood-Titan Economy)
	_add_node("s_blood_forge", "ASCENSION: Blood-Titan Economy", "south", Vector2(-175, 795), ["s_foundry_oc", "s_empire_key"], true, 5, {"gold": 7500, "alloys": 90, "souls": 85}, "HYPER-SCALING ECONOMY: +120% All Workplace Output & +80% Gold Plunder per level to fund God-Tier Ascensions!", {"ascension": true})
	_add_node("s_skill_nets", "SKILL EVO: Soul-Harvester Chains", "south", Vector2(175, 795), ["s_grand_auction", "s_empire_key"], true, 2, {"gold": 11000, "souls": 140, "alloys": 100}, "SKILL [4] EVOLUTION: Iron Nets root enemies in Void Chains, EXECUTE enemies below 20% HP straight into Wounded Captives & 3x Capture!", {"ascension": true})
	_add_node("s_wagon_juggernaut", "GOD-TIER: Dreadnought Wagons", "south", Vector2(0, 910), ["s_empire_key", "s_blood_forge", "s_skill_nets"], true, 1, {"gold": 55000, "titanium": 320, "alloys": 280, "souls": 180}, "WAGON VISUAL OVERHAUL: Upgrades Corpse Wagons into Blazing Soul-Furnace Dreadnoughts (+60 Capacity, +65% Speed & TRAMPLES enemies in their path!).", {"ascension": true})

	# WEST ASCENSION (Rift Loot Vacuum)
	_add_node("w_rift_vacuum", "GOD-TIER: Abyssal Rift Vacuum", "west", Vector2(-1065, 0), ["w_conqueror_key"], true, 1, {"gold": 75000, "crystals": 480, "alloys": 360, "souls": 260}, "COSMIC LOGISTICS: Every 5s opens purple Void Rifts directly beneath battlefield Loot Crates & RNG Gear Drops, teleporting them straight into your Vault + +150% Legendary Luck!", {"ascension": true})


func fmt_num(val: float) -> String:
	var av: float = absf(val)
	var sign_s: String = "-" if val < 0.0 else ""
	if av >= 1000000000.0:
		return "%s%.2fB" % [sign_s, av / 1000000000.0]
	if av >= 1000000.0:
		return "%s%.2fM" % [sign_s, av / 1000000.0]
	if av >= 10000.0:
		return "%s%.1fK" % [sign_s, av / 1000.0]
	if av >= 1000.0:
		return "%s%.2fK" % [sign_s, av / 1000.0]
	return "%s%d" % [sign_s, int(round(av))]


# Per-Race Anatomical Body Proportion Profiles (independent height, width/bulk, limb thickness, head & leg length)
const RACE_BODY_PROFILES: Dictionary = {
	"humans":    {"height_m": 1.00, "width_m": 1.00, "limb_m": 1.00, "head_m": 1.00, "leg_m": 1.00},
	"halflings": {"height_m": 0.60, "width_m": 0.84, "limb_m": 0.88, "head_m": 0.82, "leg_m": 0.58},
	"orcs":      {"height_m": 1.10, "width_m": 1.42, "limb_m": 1.44, "head_m": 1.02, "leg_m": 1.02},
	"elves":     {"height_m": 1.08, "width_m": 0.84, "limb_m": 0.82, "head_m": 0.94, "leg_m": 1.12},
	"dark_elf":  {"height_m": 1.04, "width_m": 0.92, "limb_m": 0.90, "head_m": 0.96, "leg_m": 1.08},
	"dwarves":   {"height_m": 0.74, "width_m": 1.28, "limb_m": 1.32, "head_m": 0.96, "leg_m": 0.64},
	"lizards":   {"height_m": 1.08, "width_m": 1.26, "limb_m": 1.30, "head_m": 1.02, "leg_m": 0.98},
	"dungeon":   {"height_m": 1.06, "width_m": 1.16, "limb_m": 1.18, "head_m": 1.00, "leg_m": 1.00},
	"demons":    {"height_m": 1.14, "width_m": 1.46, "limb_m": 1.48, "head_m": 1.04, "leg_m": 1.06}
}

const UNIT_BODY_OVERRIDES: Dictionary = {
	"hum_knight":   {"height_m": 1.05, "width_m": 1.18, "limb_m": 1.18, "head_m": 1.00, "leg_m": 1.00},
	"hlf_scout":    {"height_m": 0.58, "width_m": 0.80, "limb_m": 0.84, "head_m": 0.82, "leg_m": 0.56},
	"hlf_guard":    {"height_m": 0.64, "width_m": 0.94, "limb_m": 0.96, "head_m": 0.84, "leg_m": 0.60},
	"orc_gob":      {"height_m": 0.62, "width_m": 0.72, "limb_m": 0.78, "head_m": 0.86, "leg_m": 0.62},
	"orc_shaman":   {"height_m": 0.64, "width_m": 0.76, "limb_m": 0.80, "head_m": 0.88, "leg_m": 0.64},
	"orc_brute":    {"height_m": 1.24, "width_m": 1.62, "limb_m": 1.68, "head_m": 1.08, "leg_m": 1.06},
	"elf_phx":      {"height_m": 1.12, "width_m": 0.94, "limb_m": 0.92, "head_m": 0.96, "leg_m": 1.14},
	"dwf_iron":     {"height_m": 0.76, "width_m": 1.38, "limb_m": 1.42, "head_m": 0.98, "leg_m": 0.64},
	"dwf_rune":     {"height_m": 0.78, "width_m": 1.42, "limb_m": 1.46, "head_m": 1.00, "leg_m": 0.66},
	"liz_skink":    {"height_m": 0.66, "width_m": 0.74, "limb_m": 0.78, "head_m": 0.84, "leg_m": 0.72},
	"liz_krox":     {"height_m": 1.26, "width_m": 1.60, "limb_m": 1.66, "head_m": 1.06, "leg_m": 1.08},
	"dng_harpy":    {"height_m": 0.92, "width_m": 0.82, "limb_m": 0.80, "head_m": 0.92, "leg_m": 0.92},
	"dng_beholder": {"height_m": 1.02, "width_m": 1.02, "limb_m": 1.00, "head_m": 1.00, "leg_m": 1.00},
	"dng_mino":     {"height_m": 1.26, "width_m": 1.60, "limb_m": 1.66, "head_m": 1.10, "leg_m": 1.06},
	"dng_drake":    {"height_m": 1.30, "width_m": 1.52, "limb_m": 1.50, "head_m": 1.12, "leg_m": 1.06},
	"dem_imp":      {"height_m": 0.64, "width_m": 0.78, "limb_m": 0.82, "head_m": 0.86, "leg_m": 0.68},
	"dem_pyro":     {"height_m": 1.08, "width_m": 1.20, "limb_m": 1.22, "head_m": 1.00, "leg_m": 1.02},
	"dem_pit":      {"height_m": 1.34, "width_m": 1.72, "limb_m": 1.76, "head_m": 1.12, "leg_m": 1.10}
}

func get_body_profile(fid: String, arch_id: String = "") -> Dictionary:
	if arch_id != "" and UNIT_BODY_OVERRIDES.has(arch_id):
		return UNIT_BODY_OVERRIDES[arch_id]
	if RACE_BODY_PROFILES.has(fid):
		return RACE_BODY_PROFILES[fid]
	return RACE_BODY_PROFILES["humans"]

func get_node_def(node_id: String) -> Dictionary:
	for n in SPIDERWEB_NODES:
		if str(n["id"]) == node_id: return n
	return {}

func get_artifact_def(art_id: String) -> Dictionary:
	for a in ARTIFACTS:
		if str(a["id"]) == art_id: return a
	return {}
