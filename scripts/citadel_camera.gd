extends Camera2D

@export var pan_speed: float = 620.0
@export var max_zoom: float = 2.0
@export var zoom_step: float = 0.12
@export var map_bounds: Rect2 = Rect2(0, 0, 2816, 1280)

var _dragging: bool = false
var _drag_moved: bool = false
var _drag_btn: int = -1
var input_blocked: bool = false
var _shake_trauma: float = 0.0

var _gliding: bool = false
var _glide_pos: Vector2 = Vector2(1180, 640)
var _glide_zoom: float = 0.75

func _ready() -> void:
	limit_left = int(map_bounds.position.x)
	limit_top = int(map_bounds.position.y)
	limit_right = int(map_bounds.end.x)
	limit_bottom = int(map_bounds.end.y)
	get_viewport().size_changed.connect(_on_viewport_resized)
	_set_zoom_level(maxf(0.75, get_fit_min_zoom()))
	position = Vector2(1180, 640)
	_glide_pos = position
	_glide_zoom = zoom.x
	_clamp_position()

func _on_viewport_resized() -> void:
	_set_zoom_level(zoom.x)

func get_fit_min_zoom() -> float:
	var vp: Vector2 = get_viewport_rect().size
	if vp.x <= 1.0 or vp.y <= 1.0:
		return 0.58
	var zx: float = vp.x / map_bounds.size.x
	var zy: float = vp.y / map_bounds.size.y
	return maxf(zx, zy) * 1.006

func add_shake(amount: float) -> void:
	_shake_trauma = minf(1.0, _shake_trauma + amount)

func was_recent_drag() -> bool:
	return _drag_moved

func _unhandled_input(event: InputEvent) -> void:
	if input_blocked:
		_dragging = false
		_drag_btn = -1
		return
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if mb.button_index == MOUSE_BUTTON_LEFT or mb.button_index == MOUSE_BUTTON_RIGHT or mb.button_index == MOUSE_BUTTON_MIDDLE:
			if mb.pressed:
				_dragging = true
				_drag_moved = false
				_drag_btn = mb.button_index
				_gliding = false
			elif _dragging and mb.button_index == _drag_btn:
				_dragging = false
				_drag_btn = -1
		elif mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			_gliding = false
			_set_zoom_level(zoom.x + zoom_step)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_gliding = false
			_set_zoom_level(zoom.x - zoom_step)
	elif event is InputEventMouseMotion and _dragging:
		var mm: InputEventMouseMotion = event
		if mm.relative.length() > 1.5:
			_drag_moved = true
		_gliding = false
		position -= mm.relative / zoom
		_clamp_position()

func _process(delta: float) -> void:
	if _shake_trauma > 0.0:
		_shake_trauma = maxf(0.0, _shake_trauma - delta * 2.8)
		var mag: float = _shake_trauma * _shake_trauma * 10.0
		offset = Vector2(randf_range(-mag, mag), randf_range(-mag, mag))
	elif offset != Vector2.ZERO:
		offset = Vector2.ZERO

	if input_blocked: return

	var dir: Vector2 = Vector2.ZERO
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP): dir.y -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN): dir.y += 1.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT): dir.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT): dir.x += 1.0
	if dir != Vector2.ZERO:
		_gliding = false
		position += dir.normalized() * (pan_speed / zoom.x) * delta
		_clamp_position()
	elif _gliding:
		var blend_t: float = minf(1.0, delta * 8.5)
		var nz: float = lerpf(zoom.x, _glide_zoom, blend_t)
		zoom = Vector2(nz, nz)
		position = position.lerp(_glide_pos, blend_t)
		_clamp_position()
		if position.distance_to(_glide_pos) < 4.0 and absf(zoom.x - _glide_zoom) < 0.008:
			position = _glide_pos
			_set_zoom_level(_glide_zoom)
			_gliding = false

func jump_to(target_pos: Vector2, target_zoom: float = -1.0, instant: bool = false) -> void:
	var min_z: float = get_fit_min_zoom()
	var z: float = clampf(target_zoom if target_zoom > 0.0 else zoom.x, min_z, max_zoom)
	if instant:
		_gliding = false
		position = target_pos
		_set_zoom_level(z)
	else:
		_glide_pos = target_pos
		_glide_zoom = z
		_gliding = true

func jump_fit_all() -> void:
	_glide_pos = map_bounds.get_center()
	_glide_zoom = get_fit_min_zoom()
	_gliding = true

func _set_zoom_level(new_zoom: float) -> void:
	var min_z: float = get_fit_min_zoom()
	var clamped: float = clampf(new_zoom, min_z, max_zoom)
	zoom = Vector2(clamped, clamped)
	_clamp_position()

func _clamp_position() -> void:
	var vp: Vector2 = get_viewport_rect().size
	var half_w: float = (vp.x * 0.5) / maxf(0.1, zoom.x)
	var half_h: float = (vp.y * 0.5) / maxf(0.1, zoom.y)
	var min_x: float = map_bounds.position.x + half_w
	var max_x: float = map_bounds.end.x - half_w
	var min_y: float = map_bounds.position.y + half_h
	var max_y: float = map_bounds.end.y - half_h
	if min_x <= max_x:
		position.x = clampf(position.x, min_x, max_x)
	else:
		position.x = map_bounds.get_center().x
	if min_y <= max_y:
		position.y = clampf(position.y, min_y, max_y)
	else:
		position.y = map_bounds.get_center().y
