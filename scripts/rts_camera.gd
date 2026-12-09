class_name RTSCamera
extends Node3D

@export var min_zoom := 14.0
@export var max_zoom := 115.0
@export var default_zoom := 62.0
@export var pan_speed := 36.0
@export var map_bounds := Rect2(4.0, 2.0, 52.0, 38.0)

var target_pos := Vector3(27.0, 0.0, 20.0)
var target_zoom := 62.0
var _current_zoom := 62.0
var _map_w := 54.0
var _map_h := 36.0
var _overview_pos := Vector3(27.0, 0.0, 20.0)
var _overview_zoom := 62.0
var _dragging := false
var _menu_orbit := false
var _input_locked := false
var _orbit_time := 0.0
var _cam: Camera3D
var _touch_points: Dictionary = {}
var _last_pinch_dist := 0.0
var _touch_drag_total := 0.0
var _touch_was_drag := false


func _ready() -> void:
	_cam = Camera3D.new()
	_cam.fov = 45.0
	_cam.near = 0.5
	_cam.far = 460.0
	add_child(_cam)
	get_viewport().size_changed.connect(_on_viewport_resized)
	_apply_transform(1.0)


func get_camera() -> Camera3D:
	return _cam


func set_menu_orbit(enabled: bool) -> void:
	_menu_orbit = enabled
	if enabled:
		target_zoom = clampf(_overview_zoom * 0.85, min_zoom, max_zoom)


func set_input_locked(locked: bool) -> void:
	_input_locked = locked
	if locked:
		_dragging = false
		_touch_points.clear()
		_last_pinch_dist = 0.0


func was_recent_touch_drag() -> bool:
	return _touch_was_drag


func configure_for_map(map_w: float, map_h: float) -> void:
	_map_w = map_w
	_map_h = map_h
	map_bounds = Rect2(3.0, 2.0, maxf(10.0, map_w - 6.0), maxf(10.0, map_h - 4.0))
	_recompute_overview()
	fit_entire_map(true)


func _recompute_overview() -> void:
	var vp_size := get_viewport().get_visible_rect().size
	var is_portrait := vp_size.y > vp_size.x
	var aspect := clampf(vp_size.x / maxf(1.0, vp_size.y), 0.42, 2.4)
	_overview_pos = Vector3(_map_w * 0.5, 0.0, _map_h * 0.5 + _map_h * (0.10 if is_portrait else 0.13))
	var zoom_v := _map_h * (1.85 if is_portrait else 1.56)
	var zoom_h := (_map_w * (1.18 if is_portrait else 1.32)) / aspect
	_overview_zoom = clampf(maxf(zoom_v, zoom_h), 44.0, 210.0 if is_portrait else 185.0)
	max_zoom = _overview_zoom * 1.15
	min_zoom = 14.0
	default_zoom = _overview_zoom


func _on_viewport_resized() -> void:
	var was_full := absf(target_zoom - _overview_zoom) < 2.5
	_recompute_overview()
	if was_full and not _menu_orbit:
		fit_entire_map(false)


func fit_entire_map(instant: bool = false) -> void:
	_recompute_overview()
	if instant:
		snap_to(_overview_pos, _overview_zoom)
	else:
		target_pos = _overview_pos
		target_zoom = _overview_zoom


func zoom_step(delta_amount: float) -> void:
	target_zoom = clampf(target_zoom + delta_amount, min_zoom, max_zoom)


func set_zoom_ratio(ratio_0_to_1: float) -> void:
	target_zoom = lerpf(min_zoom, max_zoom, clampf(ratio_0_to_1, 0.0, 1.0))


func get_zoom_ratio() -> float:
	return clampf((target_zoom - min_zoom) / maxf(1.0, max_zoom - min_zoom), 0.0, 1.0)


func focus_on(world_pos: Vector3, zoom_dist: float = -1.0) -> void:
	target_pos.x = clampf(world_pos.x, map_bounds.position.x, map_bounds.end.x)
	target_pos.z = clampf(world_pos.z, map_bounds.position.y, map_bounds.end.y)
	if zoom_dist > 0.0:
		target_zoom = clampf(zoom_dist, min_zoom, max_zoom)


func snap_to(world_pos: Vector3, zoom_dist: float) -> void:
	target_pos.x = clampf(world_pos.x, map_bounds.position.x, map_bounds.end.x + 8.0)
	target_pos.z = clampf(world_pos.z, map_bounds.position.y, map_bounds.end.y + 12.0)
	target_zoom = clampf(zoom_dist, min_zoom, max_zoom)
	global_position = Vector3(target_pos.x, 0.0, target_pos.z)
	_current_zoom = target_zoom
	_apply_transform(1.0)


func get_view_rect_world() -> Rect2:
	var half_h := _current_zoom * 0.48
	var half_w := half_h * 1.55
	return Rect2(global_position.x - half_w, global_position.z - half_h, half_w * 2.0, half_h * 2.0)


func _unhandled_input(event: InputEvent) -> void:
	if _menu_orbit or _input_locked:
		return
	var focus_owner := get_viewport().gui_get_focus_owner()
	if focus_owner is LineEdit:
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			zoom_step(-3.8)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			zoom_step(3.8)
		elif mb.button_index == MOUSE_BUTTON_MIDDLE:
			_dragging = mb.pressed
	elif event is InputEventMouseMotion and _dragging:
		var mm := event as InputEventMouseMotion
		var scale_pan := _current_zoom * 0.0018
		target_pos.x -= mm.relative.x * scale_pan
		target_pos.z -= mm.relative.y * scale_pan
		_clamp_target()
	elif event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			if _touch_points.is_empty():
				_touch_drag_total = 0.0
				_touch_was_drag = false
			_touch_points[st.index] = st.position
			if _touch_points.size() == 2:
				var pts := _touch_points.values()
				_last_pinch_dist = (pts[0] as Vector2).distance_to(pts[1] as Vector2)
		else:
			_touch_points.erase(st.index)
			if _touch_points.size() < 2:
				_last_pinch_dist = 0.0
	elif event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		_touch_points[sd.index] = sd.position
		if _touch_points.size() == 1:
			_touch_drag_total += sd.relative.length()
			if _touch_drag_total >= 10.0:
				_touch_was_drag = true
			var scale_pan := _current_zoom * 0.0022
			target_pos.x -= sd.relative.x * scale_pan
			target_pos.z -= sd.relative.y * scale_pan
			_clamp_target()
		elif _touch_points.size() == 2:
			_touch_was_drag = true
			var pts := _touch_points.values()
			var d := (pts[0] as Vector2).distance_to(pts[1] as Vector2)
			if _last_pinch_dist > 1.0:
				zoom_step((_last_pinch_dist - d) * 0.14)
			_last_pinch_dist = d
	elif event is InputEventMagnifyGesture:
		var mg := event as InputEventMagnifyGesture
		zoom_step((1.0 - mg.factor) * 40.0)


func _process(delta: float) -> void:
	var unscaled_dt := delta / maxf(0.05, Engine.time_scale)
	if _menu_orbit:
		_orbit_time += unscaled_dt * 0.28
		target_pos = Vector3(
			_map_w * 0.5 + sin(_orbit_time) * (_map_w * 0.14),
			0.0,
			_map_h * 0.5 + cos(_orbit_time * 0.7) * (_map_h * 0.10)
		)
		_apply_transform(minf(1.0, unscaled_dt * 4.0))
		return
	if _input_locked:
		return
	var focus_owner := get_viewport().gui_get_focus_owner()
	if focus_owner is LineEdit:
		_apply_transform(minf(1.0, unscaled_dt * 10.0))
		return

	var move := Vector2.ZERO
	if Input.is_action_pressed("cam_left"):
		move.x -= 1.0
	if Input.is_action_pressed("cam_right"):
		move.x += 1.0
	if Input.is_action_pressed("cam_up"):
		move.y -= 1.0
	if Input.is_action_pressed("cam_down"):
		move.y += 1.0
	if move.length_squared() > 0.0:
		move = move.normalized()
		var speed_factor := _current_zoom / maxf(1.0, default_zoom * 0.65)
		target_pos.x += move.x * pan_speed * speed_factor * unscaled_dt
		target_pos.z += move.y * pan_speed * speed_factor * unscaled_dt
		_clamp_target()

	_apply_transform(minf(1.0, unscaled_dt * 10.0))


func _clamp_target() -> void:
	target_pos.x = clampf(target_pos.x, map_bounds.position.x, map_bounds.end.x + 6.0)
	target_pos.z = clampf(target_pos.z, map_bounds.position.y, map_bounds.end.y + 10.0)


func _apply_transform(t: float) -> void:
	global_position = global_position.lerp(Vector3(target_pos.x, 0.0, target_pos.z), t)
	_current_zoom = lerpf(_current_zoom, target_zoom, t)
	var ratio := clampf((_current_zoom - min_zoom) / maxf(1.0, max_zoom - min_zoom), 0.0, 1.0)
	var pitch_deg := lerpf(42.0, 58.0, ratio)
	var pitch_rad := deg_to_rad(pitch_deg)
	var y_off := sin(pitch_rad) * _current_zoom
	var z_off := cos(pitch_rad) * _current_zoom
	_cam.position = Vector3(0.0, y_off, z_off)
	_cam.look_at(global_position + Vector3(0.0, 0.6, 0.0), Vector3.UP)
