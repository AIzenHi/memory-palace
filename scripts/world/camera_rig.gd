class_name CameraRig
extends Node3D

## 天际线式轨道相机：
## 左键点击/双击（信号交给 main 做拾取）、右键或中键拖动旋转、滚轮平滑缩放、
## WASD/方向键平移、Q/E 旋转 45°、1/2/3 预设机位（总览/正交规划俯视/低角度街区）。
## 所有机位切换通过指数阻尼补间平滑过渡，目标值可被自测断言检查。

signal click_ground(screen_pos: Vector2, is_double: bool)
signal preset_requested(preset_name: String)
signal view_changed(preset_name: String)
signal projection_changed(is_ortho: bool)

const MIN_PITCH: float = 12.0
const MAX_PITCH: float = 89.5
const MOUSE_MAX_PITCH: float = 86.0
const MIN_DIST: float = 12.0
const MAX_DIST: float = 175.0
const MIN_ORTHO: float = 24.0
const MAX_ORTHO: float = 150.0
const FOV_DEG: float = 36.0
const ROTATE_STEP: float = 45.0

const PRESETS: Dictionary = {
	"overview": {
		"focus": Vector3(-8.0, 2.0, 2.0),
		"yaw": 0.0,
		"pitch": 41.0,
		"dist": 126.0,
		"ortho": false,
		"ortho_size": 122.0,
	},
	"plan": {
		# 左侧还有 300px 面板：把正交中心右移/下移，使 40×40 沙盘在可用区域内左右居中。
		"focus": Vector3(-22.0, 0.0, -2.3),
		"yaw": 0.0,
		"pitch": 89.5,
		"dist": 122.0,
		"ortho": true,
		"ortho_size": 122.0,
	},
	"street": {
		"focus": Vector3(-10.0, 2.6, -6.0),
		"yaw": -24.0,
		"pitch": 24.0,
		"dist": 46.0,
		"ortho": false,
		"ortho_size": 66.0,
	},
}

var camera: Camera3D = null
var input_enabled: bool = true

var _cur_focus: Vector3 = Vector3(-3.0, 2.2, 1.0)
var _cur_yaw: float = 0.0
var _cur_pitch: float = 41.0
var _cur_dist: float = 124.0
var _cur_ortho_size: float = 66.0
var _tgt_focus: Vector3 = Vector3(-3.0, 2.2, 1.0)
var _tgt_yaw: float = 0.0
var _tgt_pitch: float = 41.0
var _tgt_dist: float = 124.0
var _tgt_ortho_size: float = 66.0
var _is_ortho: bool = false
var _current_preset: String = "overview"
var _initialized: bool = false
var _last_projection_ortho: bool = false

var _left_down: bool = false
var _left_drag_start: Vector2 = Vector2.ZERO
var _left_dragged: bool = false
var _left_press_ms: int = 0
var _last_click_ms: int = -10000
var _last_click_pos: Vector2 = Vector2.ZERO
var _rotating: bool = false
var _rotate_last: Vector2 = Vector2.ZERO


func _ready() -> void:
	_ensure_camera()
	_apply_camera_transform()


func _ensure_camera() -> void:
	if camera != null and is_instance_valid(camera):
		return
	camera = Camera3D.new()
	camera.name = "CityCamera"
	camera.fov = FOV_DEG
	camera.near = 0.35
	camera.far = 600.0
	camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	add_child(camera)
	# 必须在进入场景树之后再设 current，否则视口可能退回默认视角/不渲染 3D。
	camera.current = true


func apply_preset(preset_name: String, instant: bool = false) -> bool:
	if not PRESETS.has(preset_name):
		return false
	var p: Dictionary = PRESETS[preset_name] as Dictionary
	var f: Vector3 = p.get("focus") as Vector3
	set_view(
		f,
		float(p.get("yaw", 0.0)),
		float(p.get("pitch", 40.0)),
		float(p.get("dist", 110.0)),
		bool(p.get("ortho", false)),
		float(p.get("ortho_size", 66.0)),
		instant
	)
	_current_preset = preset_name
	view_changed.emit(preset_name)
	return true


func set_view(
	focus_pt: Vector3, yaw_deg: float, pitch_deg: float, dist: float,
	ortho: bool = false, ortho_size: float = 66.0, instant: bool = false
) -> void:
	_tgt_focus = _sanitize_focus(focus_pt)
	_tgt_yaw = _finite_or(yaw_deg, 0.0)
	_tgt_pitch = clampf(_finite_or(pitch_deg, 40.0), MIN_PITCH, MAX_PITCH)
	_tgt_dist = clampf(_finite_or(dist, 110.0), MIN_DIST, MAX_DIST)
	_tgt_ortho_size = clampf(_finite_or(ortho_size, 66.0), MIN_ORTHO, MAX_ORTHO)
	_is_ortho = ortho
	_current_preset = "custom"
	if instant:
		_cur_focus = _tgt_focus
		_cur_yaw = _tgt_yaw
		_cur_pitch = _tgt_pitch
		_cur_dist = _tgt_dist
		_cur_ortho_size = _tgt_ortho_size
		_initialized = true
		_apply_camera_transform()


func focus_on_position(
	world_pos: Vector3, distance: float = 34.0, pitch_deg: float = 40.0,
	yaw_deg: float = NAN, ortho: bool = false, instant: bool = false, height_offset: float = 1.4
) -> void:
	var focus_pt: Vector3 = Vector3(world_pos.x, world_pos.y + height_offset, world_pos.z)
	var use_yaw: float = _tgt_yaw if is_nan(yaw_deg) else yaw_deg
	set_view(focus_pt, use_yaw, pitch_deg, distance, ortho, _tgt_ortho_size, instant)


func fly_to_building(building: BuildingVisual, instant: bool = false, distance: float = 34.0, pitch_deg: float = 39.0) -> void:
	if building == null:
		return
	var target_pos: Vector3 = building.position
	var h_off: float = clampf(building.label_height * 0.32, 1.0, 3.0)
	focus_on_position(target_pos, distance, pitch_deg, NAN, false, instant, h_off)
	_current_preset = "focus"


func set_roam_pose(focus_pt: Vector3, yaw_deg: float, pitch_deg: float, dist: float, instant: bool = false) -> void:
	set_view(focus_pt, yaw_deg, pitch_deg, dist, false, _tgt_ortho_size, instant)


func set_input_enabled(enabled: bool) -> void:
	input_enabled = enabled
	if not enabled:
		_left_down = false
		_rotating = false


func rotate_step(delta_deg: float, instant: bool = false) -> void:
	_tgt_yaw = _tgt_yaw + delta_deg
	if instant:
		_cur_yaw = _tgt_yaw
		_apply_camera_transform()


func pan_target(delta_world: Vector3) -> void:
	_tgt_focus = _sanitize_focus(_tgt_focus + delta_world)


func zoom_by(factor: float, instant: bool = false) -> void:
	if _is_ortho:
		_tgt_ortho_size = clampf(_tgt_ortho_size * factor, MIN_ORTHO, MAX_ORTHO)
		if instant:
			_cur_ortho_size = _tgt_ortho_size
	else:
		_tgt_dist = clampf(_tgt_dist * factor, MIN_DIST, MAX_DIST)
		if instant:
			_cur_dist = _tgt_dist
	if instant:
		_apply_camera_transform()


func _process(delta: float) -> void:
	_ensure_camera()
	_handle_pan_keys(delta)
	if not _initialized:
		_cur_focus = _tgt_focus
		_cur_yaw = _tgt_yaw
		_cur_pitch = _tgt_pitch
		_cur_dist = _tgt_dist
		_cur_ortho_size = _tgt_ortho_size
		_initialized = true
		_apply_camera_transform()
		return
	var k_focus: float = 1.0 - exp(-delta * 5.6)
	var k_rot: float = 1.0 - exp(-delta * 8.0)
	var k_zoom: float = 1.0 - exp(-delta * 7.0)
	_cur_focus = _cur_focus.lerp(_tgt_focus, k_focus)
	_cur_yaw = lerpf(_cur_yaw, _tgt_yaw, k_rot)
	_cur_pitch = lerpf(_cur_pitch, _tgt_pitch, k_rot)
	_cur_dist = lerpf(_cur_dist, _tgt_dist, k_zoom)
	_cur_ortho_size = lerpf(_cur_ortho_size, _tgt_ortho_size, k_zoom)
	if _cur_focus.distance_to(_tgt_focus) < 0.008:
		_cur_focus = _tgt_focus
	if absf(_cur_yaw - _tgt_yaw) < 0.02:
		_cur_yaw = _tgt_yaw
	if absf(_cur_pitch - _tgt_pitch) < 0.02:
		_cur_pitch = _tgt_pitch
	if absf(_cur_dist - _tgt_dist) < 0.02:
		_cur_dist = _tgt_dist
	if absf(_cur_ortho_size - _tgt_ortho_size) < 0.02:
		_cur_ortho_size = _tgt_ortho_size
	_apply_camera_transform()


func _handle_pan_keys(delta: float) -> void:
	if not input_enabled:
		return
	var owner: Control = get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	if owner is LineEdit or owner is TextEdit:
		return
	var move_x: float = 0.0
	var move_z: float = 0.0
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		move_z += 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		move_z -= 1.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		move_x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		move_x += 1.0
	if absf(move_x) < 0.01 and absf(move_z) < 0.01:
		return
	var yaw_rad: float = deg_to_rad(_cur_yaw)
	var forward: Vector3 = Vector3(-sin(yaw_rad), 0.0, -cos(yaw_rad))
	var right: Vector3 = Vector3(cos(yaw_rad), 0.0, -sin(yaw_rad))
	var size_metric: float = _cur_ortho_size if _is_ortho else _cur_dist
	var speed: float = maxf(8.0, size_metric * 0.45)
	var delta_move: Vector3 = (forward * move_z + right * move_x).normalized() * speed * delta
	_tgt_focus = _sanitize_focus(_tgt_focus + delta_move)


func _apply_camera_transform() -> void:
	_ensure_camera()
	if camera == null:
		return
	var yaw_rad: float = deg_to_rad(_cur_yaw)
	var pitch_rad: float = deg_to_rad(_cur_pitch)
	var dir: Vector3 = Vector3(sin(yaw_rad) * cos(pitch_rad), sin(pitch_rad), cos(yaw_rad) * cos(pitch_rad))
	var cam_pos: Vector3 = _cur_focus + dir * _cur_dist
	camera.position = cam_pos
	var up_vec: Vector3 = Vector3(0.0, 1.0, 0.0) if _cur_pitch < 87.5 else Vector3(0.0, 0.0, -1.0)
	camera.look_at(_cur_focus, up_vec)
	if _is_ortho:
		camera.projection = Camera3D.PROJECTION_ORTHOGONAL
		camera.size = _cur_ortho_size
		camera.fov = FOV_DEG
	else:
		camera.projection = Camera3D.PROJECTION_PERSPECTIVE
		camera.fov = FOV_DEG
	if _is_ortho != _last_projection_ortho:
		_last_projection_ortho = _is_ortho
		projection_changed.emit(_is_ortho)


func _unhandled_input(event: InputEvent) -> void:
	if not input_enabled:
		return
	if event is InputEventMouseButton:
		_handle_mouse_button(event as InputEventMouseButton)
	elif event is InputEventMouseMotion:
		_handle_mouse_motion(event as InputEventMouseMotion)
	elif event is InputEventKey:
		_handle_key(event as InputEventKey)


func _handle_mouse_button(mb: InputEventMouseButton) -> void:
	if mb.button_index == MOUSE_BUTTON_LEFT:
		if mb.pressed:
			_left_down = true
			_left_drag_start = mb.position
			_left_dragged = false
			_left_press_ms = Time.get_ticks_msec()
		else:
			if _left_down and not _left_dragged:
				var now: int = Time.get_ticks_msec()
				var is_double: bool = (now - _last_click_ms) <= 360 and mb.position.distance_to(_last_click_pos) <= 10.0
				_last_click_ms = now
				_last_click_pos = mb.position
				click_ground.emit(mb.position, is_double)
			_left_down = false
	elif mb.button_index == MOUSE_BUTTON_RIGHT or mb.button_index == MOUSE_BUTTON_MIDDLE:
		_rotating = mb.pressed
		if mb.pressed:
			_rotate_last = mb.position
	elif mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
		zoom_by(0.9)
	elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
		zoom_by(1.1)


func _handle_mouse_motion(mm: InputEventMouseMotion) -> void:
	if _left_down and mm.position.distance_to(_left_drag_start) > 7.0:
		_left_dragged = true
	if _rotating:
		var rel: Vector2 = mm.relative
		_tgt_yaw -= rel.x * 0.26
		_tgt_pitch = clampf(_tgt_pitch + rel.y * 0.2, MIN_PITCH, MOUSE_MAX_PITCH)


func _handle_key(key_event: InputEventKey) -> void:
	if not key_event.pressed or key_event.echo:
		return
	if is_inside_tree():
		var owner: Control = get_viewport().gui_get_focus_owner()
		if owner is LineEdit or owner is TextEdit:
			return
	match key_event.keycode:
		KEY_1:
			apply_preset("overview")
		KEY_2:
			apply_preset("plan")
		KEY_3:
			apply_preset("street")
		KEY_Q:
			rotate_step(-ROTATE_STEP)
		KEY_E:
			rotate_step(ROTATE_STEP)
		_:
			pass


func _sanitize_focus(p: Vector3) -> Vector3:
	var f: Vector3 = p
	if not is_finite(f.x) or not is_finite(f.y) or not is_finite(f.z):
		f = Vector3(0.0, 2.0, 0.0)
	f.x = clampf(f.x, -64.0, 64.0)
	f.z = clampf(f.z, -64.0, 64.0)
	f.y = clampf(f.y, 0.0, 12.0)
	return f


func _finite_or(v: float, fallback: float) -> float:
	if is_finite(v):
		return v
	return fallback


func get_view_state() -> Dictionary:
	var cam_pos: Vector3 = Vector3.ZERO
	if camera != null:
		cam_pos = camera.position
	return {
		"preset": _current_preset,
		"focus": _cur_focus,
		"target_focus": _tgt_focus,
		"yaw": _cur_yaw,
		"target_yaw": _tgt_yaw,
		"pitch": _cur_pitch,
		"target_pitch": _tgt_pitch,
		"distance": _cur_dist,
		"target_distance": _tgt_dist,
		"ortho": _is_ortho,
		"ortho_size": _cur_ortho_size,
		"target_ortho_size": _tgt_ortho_size,
		"projection": "orthogonal" if _is_ortho else "perspective",
		"camera_position": cam_pos,
		"input_enabled": input_enabled,
	}


func state_is_valid() -> bool:
	var st: Dictionary = get_view_state()
	var focus_pt: Vector3 = st.get("focus") as Vector3
	var cam_pos: Vector3 = st.get("camera_position") as Vector3
	if not (is_finite(focus_pt.x) and is_finite(focus_pt.y) and is_finite(focus_pt.z)):
		return false
	if not (is_finite(cam_pos.x) and is_finite(cam_pos.y) and is_finite(cam_pos.z)):
		return false
	var yaw: float = float(st.get("yaw", 0.0))
	var pitch: float = float(st.get("pitch", 0.0))
	var dist: float = float(st.get("distance", 0.0))
	var ortho_size: float = float(st.get("ortho_size", 0.0))
	if not is_finite(yaw) or not is_finite(pitch) or not is_finite(dist) or not is_finite(ortho_size):
		return false
	if pitch < MIN_PITCH - 0.01 or pitch > MAX_PITCH + 0.01:
		return false
	if dist < MIN_DIST - 0.01 or dist > MAX_DIST + 0.01:
		return false
	if ortho_size < MIN_ORTHO - 0.01 or ortho_size > MAX_ORTHO + 0.01:
		return false
	if absf(focus_pt.x) > 64.0 or absf(focus_pt.z) > 64.0 or focus_pt.y < 0.0 or focus_pt.y > 12.0:
		return false
	return true


func get_preset_names() -> Array[String]:
	var names: Array[String] = []
	for k: Variant in PRESETS.keys():
		names.append(str(k))
	return names


func screen_to_ray(screen_pos: Vector2) -> Dictionary:
	if camera == null:
		return {"origin": Vector3.ZERO, "direction": Vector3.FORWARD}
	return {
		"origin": camera.project_ray_origin(screen_pos),
		"direction": camera.project_ray_normal(screen_pos),
	}
