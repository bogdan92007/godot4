extends Node

var _cache: Dictionary = {}

func get_tex(sprite_name: String) -> Texture2D:
	if _cache.has(sprite_name):
		return _cache[sprite_name]
	var path: String = "res://assets/sprites/%s.png" % sprite_name
	var tex: Texture2D = null
	if ResourceLoader.exists(path):
		var loaded = load(path)
		if loaded is Texture2D:
			tex = loaded
	if tex == null:
		var abs_path: String = ProjectSettings.globalize_path(path)
		if FileAccess.file_exists(abs_path):
			var img: Image = Image.new()
			if img.load(abs_path) == OK:
				tex = ImageTexture.create_from_image(img)
	if tex == null:
		var fallback: Image = Image.create(32, 32, false, Image.FORMAT_RGBA8)
		fallback.fill(Color("#d946ef"))
		tex = ImageTexture.create_from_image(fallback)
	_cache[sprite_name] = tex
	return tex

func get_part(part_name: String) -> Texture2D:
	return get_tex("parts/" + part_name)

func get_gear_icon(icon_name: String) -> Texture2D:
	return get_tex("gear/" + icon_name)

func get_prop(prop_name: String) -> Texture2D:
	return get_tex("props/" + prop_name)

func get_critter(critter_name: String) -> Texture2D:
	return get_tex("critters/" + critter_name)

func get_enemy_head(faction_id: String, tier: int) -> Texture2D:
	var t: int = clampi(tier, 1, 4)
	return get_part("head_%s_t%d" % [faction_id, t])
