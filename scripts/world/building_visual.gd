class_name BuildingVisual
extends Node3D

## 单个项目建筑节点：按 VisualCatalog 的 form 程序化组合低多边形体块，
## 按 status 生成状态装饰（塔吊/脚手架/黄旗/橙红信标/彩旗/蓝图木架/灰化/档案箱），
## 支持 set_dimmed 筛选淡化与选中高亮环。

const BASE_Y: float = 0.16
const DECOR_FLAG_COLORS: Array[String] = ["#E87860", "#F0BE4A", "#5FAF9A", "#6FA7D2", "#D88AA6", "#F2D58B"]

var project_id: String = ""
var model: ProjectModel = null
var status: String = ""
var style: Dictionary = {}
var dimmed: bool = false
var selected: bool = false
var label_height: float = 3.4
## 标签锚点参考的“视觉最高点”：包含塔吊顶部斜拉索、信标光球、地标旗杆等，
## LabelLayer 在其上方按屏幕像素叠放主名与状态标签，避免被吊臂/光柱/圆球压住。
var label_top_height: float = 3.4
var ring_radius: float = 1.65

var _visual_root: Node3D = null
var _select_ring: Node3D = null
var _crane_jib: Node3D = null
var _waiting_light: MeshInstance3D = null
var _beacon_ring: MeshInstance3D = null
var _flags_node: Node3D = null
var _dim_overlay: StandardMaterial3D = null
var _animation_time: float = 0.0
var _animations_paused: bool = false
var _built: bool = false
var _top_y: float = 2.6
var _last_body_top: float = 2.6


func _ready() -> void:
	set_process(true)


func _process(delta: float) -> void:
	if _built and not _animations_paused:
		advance_time(delta)


func advance_time(delta: float) -> void:
	_animation_time += delta
	_apply_animation_pose()


func set_animation_paused(paused: bool) -> void:
	_animations_paused = paused


func set_animation_time(time_value: float) -> void:
	_animation_time = time_value
	_apply_animation_pose()


func _apply_animation_pose() -> void:
	if _crane_jib != null and is_instance_valid(_crane_jib):
		_crane_jib.rotation.y = _animation_time * 0.24
	if _waiting_light != null and is_instance_valid(_waiting_light):
		var pulse: float = 1.0 + 0.12 * sin(_animation_time * 3.2)
		_waiting_light.scale = Vector3(pulse, pulse, pulse)
	if _beacon_ring != null and is_instance_valid(_beacon_ring):
		var phase: float = fmod(_animation_time * 0.55, 1.0)
		var s: float = 1.0 + phase * 0.32
		_beacon_ring.scale = Vector3(s, 1.0, s)
		var mat: StandardMaterial3D = _beacon_ring.material_override as StandardMaterial3D
		if mat != null:
			pass
	if _flags_node != null and is_instance_valid(_flags_node):
		_flags_node.rotation.z = sin(_animation_time * 1.4) * 0.018


func build(project: ProjectModel) -> void:
	model = project
	project_id = project.id
	status = project.status
	style = VisualCatalog.resolve_style(project.kind, project.visual_variant())
	ring_radius = float(style.get("select_radius", 1.6))
	name = "Building_" + project.id
	if _visual_root != null and is_instance_valid(_visual_root):
		if _visual_root.get_parent() == self:
			remove_child(_visual_root)
		_visual_root.queue_free()
	_visual_root = Node3D.new()
	_visual_root.name = "Visual"
	add_child(_visual_root)
	_reset_anim_refs()
	_top_y = BASE_Y + 2.4
	_build_plinth(float(style.get("width", 2.0)), float(style.get("depth", 1.8)))
	var form: String = str(style.get("form", "tower"))
	match form:
		"tower":
			_build_form_tower()
		"pagoda":
			_build_form_pagoda()
		"arcade":
			_build_form_arcade()
		"loft":
			_build_form_loft()
		"slab":
			_build_form_slab()
		"workshop":
			_build_form_workshop()
		"editor":
			_build_form_editor()
		"lab":
			_build_form_lab()
		"stack":
			_build_form_stack()
		"academy":
			_build_form_academy()
		"knowledge":
			_build_form_knowledge()
		"studio":
			_build_form_studio()
		"market":
			_build_form_market()
		"city_hall":
			_build_form_city_hall()
		"clock_tower":
			_build_form_clock_tower()
		"library":
			_build_form_library()
		_:
			_build_form_tower()
	_build_status_decor()
	label_top_height = maxf(label_top_height, label_height)
	_build_select_ring()
	_built = true
	if dimmed:
		_apply_overlay(_visual_root, true)
	_apply_animation_pose()
	if _select_ring != null:
		_select_ring.visible = selected and not dimmed


func _reset_anim_refs() -> void:
	_crane_jib = null
	_waiting_light = null
	_beacon_ring = null
	_flags_node = null
	_top_y = BASE_Y + 2.4
	label_top_height = 3.2


# ------------------------------------------------------------------ colors

func _c(key: String, fallback: String = "#FFFFFF") -> Color:
	var raw: Color = Color(str(style.get(key, fallback)))
	if status == "paused":
		return _muted(raw, 0.86, 0.92)
	if status == "archived":
		return _muted(raw, 0.90, 0.80).lerp(Color("#9A90A8"), 0.18)
	return raw


func _muted(color: Color, amount: float, brightness: float) -> Color:
	var lum: float = 0.299 * color.r + 0.587 * color.g + 0.114 * color.b
	var gray: Color = Color(lum * 0.96 + 0.04, lum * 0.98 + 0.04, lum * 1.02 + 0.04)
	var out: Color = color.lerp(gray, amount)
	return Color(clampf(out.r * brightness, 0.0, 1.0), clampf(out.g * brightness, 0.0, 1.0), clampf(out.b * brightness, 0.0, 1.0))


func _status_accent() -> Color:
	var col: Color = StatusMap.color(status)
	if status == "paused" or status == "archived":
		return _muted(col, 0.85, 0.9)
	return col


# --------------------------------------------------------------- primitives

func _add_box(
	parent: Node3D, size: Vector3, pos: Vector3, color: Color, node_name: String = "",
	roughness: float = 0.92, emission: float = 0.0, unshaded: bool = false,
	transparent: bool = false, double_sided: bool = false
) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = MeshFactory.box_mesh(size)
	mi.position = pos
	mi.material_override = MeshFactory.flat_material(color, roughness, emission, unshaded, transparent, double_sided)
	if node_name != "":
		mi.name = node_name
	parent.add_child(mi)
	return mi


func _add_cyl(
	parent: Node3D, top_r: float, bottom_r: float, height: float, pos: Vector3, color: Color,
	node_name: String = "", segments: int = 12, rot_deg: Vector3 = Vector3.ZERO,
	emission: float = 0.0, unshaded: bool = false, transparent: bool = false
) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = MeshFactory.cylinder_mesh(top_r, bottom_r, height, segments)
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.material_override = MeshFactory.flat_material(color, 0.85, emission, unshaded, transparent, false)
	if node_name != "":
		mi.name = node_name
	parent.add_child(mi)
	return mi


func _add_sphere(
	parent: Node3D, radius: float, pos: Vector3, color: Color, node_name: String = "",
	scale: Vector3 = Vector3.ONE, emission: float = 0.0, unshaded: bool = false,
	segments: int = 14, rings: int = 7, transparent: bool = false
) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = MeshFactory.sphere_mesh(radius, segments, rings)
	mi.position = pos
	mi.scale = scale
	mi.material_override = MeshFactory.flat_material(color, 0.82, emission, unshaded, transparent, false)
	if node_name != "":
		mi.name = node_name
	parent.add_child(mi)
	return mi


func _add_hemisphere(
	parent: Node3D, radius: float, pos: Vector3, color: Color, node_name: String = "",
	scale: Vector3 = Vector3.ONE, emission: float = 0.0, unshaded: bool = false
) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	# 用完整低模球体，下半球埋入屋顶/鼓座内部，只露出上半球形成干净的穹顶。
	mi.mesh = MeshFactory.sphere_mesh(radius, 18, 10)
	mi.position = pos
	mi.scale = scale
	mi.material_override = MeshFactory.flat_material(color, 0.8, emission, unshaded, false, true)
	if node_name != "":
		mi.name = node_name
	parent.add_child(mi)
	return mi


func _add_torus(
	parent: Node3D, inner_r: float, outer_r: float, pos: Vector3, color: Color, node_name: String = "",
	emission: float = 0.0, unshaded: bool = false, transparent: bool = false, rings: int = 28
) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = MeshFactory.torus_mesh(inner_r, outer_r, rings, 8)
	mi.position = pos
	mi.material_override = MeshFactory.flat_material(color, 0.7, emission, unshaded, transparent, false)
	if node_name != "":
		mi.name = node_name
	parent.add_child(mi)
	return mi


func _add_roof_gable(
	parent: Node3D, span_x: float, span_z: float, height: float, pos: Vector3, color: Color,
	ridge_along_z: bool = false, node_name: String = ""
) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	if ridge_along_z:
		mi.mesh = MeshFactory.gable_prism(span_z, height, span_x)
		mi.rotation_degrees = Vector3(0.0, 90.0, 0.0)
	else:
		mi.mesh = MeshFactory.gable_prism(span_x, height, span_z)
	mi.position = pos
	mi.material_override = MeshFactory.flat_material(color, 0.86, 0.0, false, false, true)
	if node_name != "":
		mi.name = node_name
	parent.add_child(mi)
	return mi


func _add_roof_pyramid(
	parent: Node3D, width: float, depth: float, height: float, pos: Vector3, color: Color,
	node_name: String = ""
) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = MeshFactory.pyramid_roof(width, height, depth)
	mi.position = pos
	mi.material_override = MeshFactory.flat_material(color, 0.84, 0.0, false, false, true)
	if node_name != "":
		mi.name = node_name
	parent.add_child(mi)
	return mi


func _add_windows(
	parent: Node3D, center: Vector3, block_size: Vector3, rows: int, front_cols: int, side_cols: int,
	color: Color, win_size: Vector2 = Vector2(0.24, 0.30), skip_front_col: int = -1, skip_row0_front: bool = false
) -> void:
	if rows <= 0 or front_cols <= 0:
		return
	var transforms: Array[Transform3D] = []
	var lower: float = center.y - block_size.y * 0.5 + 0.30
	var upper: float = center.y + block_size.y * 0.5 - 0.20
	if upper <= lower:
		lower = center.y
		upper = center.y + 0.01
	for row: int in range(rows):
		var frac: float = (float(row) + 0.5) / float(rows)
		var y: float = lerpf(lower, upper, frac)
		for col: int in range(front_cols):
			if row == 0 and skip_front_col == col:
				continue
			if row == 0 and skip_row0_front and col == front_cols / 2:
				continue
			var x: float = _col_offset(block_size.x, front_cols, col)
			# 正面 (+Z) 与背面 (-Z)
			transforms.append(Transform3D(Basis.IDENTITY, Vector3(center.x + x, y, center.z + block_size.z * 0.5 + 0.012)))
			transforms.append(Transform3D(Basis(Vector3.UP, PI), Vector3(center.x + x, y, center.z - block_size.z * 0.5 - 0.012)))
		for col2: int in range(side_cols):
			var z: float = _col_offset(block_size.z, side_cols, col2)
			transforms.append(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(center.x + block_size.x * 0.5 + 0.012, y, center.z + z)))
			transforms.append(Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(center.x - block_size.x * 0.5 - 0.012, y, center.z + z)))
	if transforms.is_empty():
		return
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = MeshFactory.quad_mesh(win_size)
	mm.instance_count = transforms.size()
	for i: int in range(transforms.size()):
		mm.set_instance_transform(i, transforms[i])
	var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = MeshFactory.flat_material(color, 0.4, 0.35, true, false, true)
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.name = "Windows"
	parent.add_child(mmi)


func _col_offset(total: float, cols: int, index: int) -> float:
	var spacing: float = total / float(cols + 1)
	return -total * 0.5 + spacing * float(index + 1)


func _build_plinth(w: float, d: float) -> void:
	_add_box(_visual_root, Vector3(w + 0.24, 0.16, d + 0.24), Vector3(0.0, 0.08, 0.0), _c("plinth"), "Plinth")
	_add_box(_visual_root, Vector3(minf(0.95, w * 0.46), 0.08, 0.24), Vector3(0.0, 0.04, d * 0.5 + 0.18), _c("trim"), "Step")


func _add_entrance(parent: Node3D, w: float, d: float, color: Color, awning: Color, height: float = 0.64) -> void:
	var front_z: float = d * 0.5
	_add_box(parent, Vector3(0.58, height + 0.14, 0.04), Vector3(0.0, BASE_Y + (height + 0.14) * 0.5, front_z + 0.015), _c("trim"), "DoorFrame")
	_add_box(parent, Vector3(0.42, height, 0.07), Vector3(0.0, BASE_Y + height * 0.5, front_z + 0.04), color, "Door")
	_add_box(parent, Vector3(0.78, 0.07, 0.26), Vector3(0.0, BASE_Y + height + 0.20, front_z + 0.15), awning, "DoorAwning")
	_add_box(parent, Vector3(0.86, 0.07, 0.3), Vector3(0.0, 0.04, front_z + 0.25), _c("trim"), "DoorStep")
	_add_sphere(parent, 0.035, Vector3(0.13, BASE_Y + height * 0.5, front_z + 0.085), _c("accent", "#D7A84B"), "DoorKnob", Vector3.ONE, 0.3, true, 8, 4)


func _add_trim_band(parent: Node3D, w: float, d: float, y: float, color: Color, thickness: float = 0.08) -> void:
	_add_box(parent, Vector3(w + 0.06, thickness, d + 0.06), Vector3(0.0, y, 0.0), color, "TrimBand")


# -------------------------------------------------------------------- forms

func _build_form_tower() -> void:
	var w: float = float(style.get("width", 2.0))
	var d: float = float(style.get("depth", 1.8))
	var bh: float = float(style.get("base_h", 1.55))
	var rh: float = float(style.get("roof_h", 0.72))
	var body: Color = _c("body")
	var trim: Color = _c("trim")
	var roof: Color = _c("roof")
	var accent: Color = _c("accent")
	var win: Color = _c("window")
	# 裙楼
	var podium_h: float = 0.78
	_add_box(_visual_root, Vector3(w, podium_h, d), Vector3(0.0, BASE_Y + podium_h * 0.5, 0.0), body, "Podium")
	_add_trim_band(_visual_root, w, d, BASE_Y + podium_h + 0.02, trim, 0.09)
	_add_windows(_visual_root, Vector3(0.0, BASE_Y + podium_h * 0.5, 0.0), Vector3(w, podium_h, d), 1, 3, 2, win, Vector2(0.24, 0.26), 1)
	_add_entrance(_visual_root, w, d, _c("roof"), accent, 0.56)
	# 主塔
	var tw: float = w * 0.68
	var td: float = d * 0.72
	var tower_y: float = BASE_Y + podium_h
	_add_box(_visual_root, Vector3(tw, bh, td), Vector3(0.0, tower_y + bh * 0.5, -0.06), body, "TowerBody")
	_add_trim_band(_visual_root, tw, td, tower_y + bh - 0.04, trim, 0.1)
	_add_windows(_visual_root, Vector3(0.0, tower_y + bh * 0.5, -0.06), Vector3(tw, bh, td), 3, 2, 2, win, Vector2(0.22, 0.28))
	# 双坡屋顶（山墙朝前）
	var eave_y: float = tower_y + bh
	_add_roof_gable(_visual_root, tw + 0.14, td + 0.18, rh, Vector3(0.0, eave_y, -0.06), roof, true, "Roof")
	_add_roof_gable(_visual_root, tw + 0.16, td + 0.22, rh + 0.03, Vector3(0.0, eave_y + 0.005, -0.06), roof, true, "RoofInner")
	_top_y = eave_y + rh
	# 屋顶细节：天线、水箱
	_add_cyl(_visual_root, 0.03, 0.04, 0.9, Vector3(tw * 0.28, _top_y + 0.42, -0.06), _c("trim"), "Antenna", 8)
	_add_sphere(_visual_root, 0.075, Vector3(tw * 0.28, _top_y + 0.9, -0.06), accent, "AntennaBeacon", Vector3.ONE, 0.6, true, 10, 5)
	_add_cyl(_visual_root, 0.19, 0.2, 0.42, Vector3(-w * 0.36, BASE_Y + podium_h + 0.24, d * 0.28), trim, "RoofTank", 12)
	_add_cyl(_visual_root, 0.22, 0.22, 0.07, Vector3(-w * 0.36, BASE_Y + podium_h + 0.47, d * 0.28), accent, "TankCap", 12)
	_add_box(_visual_root, Vector3(0.05, 0.28, 0.05), Vector3(-w * 0.36, BASE_Y + podium_h + 0.12, d * 0.28), _c("plinth"), "TankLeg")
	# 裙楼花箱
	_add_box(_visual_root, Vector3(0.42, 0.16, 0.22), Vector3(-w * 0.34, BASE_Y + 0.08, d * 0.5 + 0.2), accent, "Planter")
	_add_sphere(_visual_root, 0.14, Vector3(-w * 0.34, BASE_Y + 0.28, d * 0.5 + 0.2), _c("roof"), "PlanterShrub", Vector3(1.3, 0.8, 0.9), 0.0, false, 10, 5)
	label_height = _top_y + 0.85


func _build_form_pagoda() -> void:
	var w: float = float(style.get("width", 2.0))
	var d: float = float(style.get("depth", 1.9))
	var body: Color = _c("body")
	var trim: Color = _c("trim")
	var roof: Color = _c("roof")
	var accent: Color = _c("accent")
	var win: Color = _c("window")
	var tier_w: Array[float] = [w, w * 0.82, w * 0.66, w * 0.48]
	var tier_d: Array[float] = [d, d * 0.82, d * 0.64, d * 0.48]
	var tier_h: Array[float] = [0.66, 0.56, 0.5, 0.44]
	var y: float = BASE_Y
	for i: int in range(4):
		var tw: float = tier_w[i]
		var td: float = tier_d[i]
		var th: float = tier_h[i]
		_add_box(_visual_root, Vector3(tw, th, td), Vector3(0.0, y + th * 0.5, 0.0), body, "Tier%d" % (i + 1))
		# 腰檐：外挑的薄屋面板 + 四角起翘
		var eave_w: float = tw + 0.36
		var eave_d: float = td + 0.36
		_add_box(_visual_root, Vector3(eave_w, 0.12, eave_d), Vector3(0.0, y + th + 0.03, 0.0), roof, "Eave%d" % (i + 1))
		_add_box(_visual_root, Vector3(eave_w - 0.34, 0.1, eave_d - 0.34), Vector3(0.0, y + th + 0.12, 0.0), roof, "EaveTop%d" % (i + 1))
		for cx: float in [-1.0, 1.0]:
			for cz: float in [-1.0, 1.0]:
				_add_box(_visual_root, Vector3(0.2, 0.06, 0.2), Vector3(cx * (eave_w * 0.5 - 0.06), y + th + 0.12, cz * (eave_d * 0.5 - 0.06)), accent, "EaveTip")
		if i == 0:
			_add_windows(_visual_root, Vector3(0.0, y + th * 0.5, 0.0), Vector3(tw, th, td), 1, 3, 2, win, Vector2(0.22, 0.28), 1)
			_add_entrance(_visual_root, tw, td, _c("accent"), _c("roof"), 0.52)
		elif i == 1:
			_add_windows(_visual_root, Vector3(0.0, y + th * 0.5, 0.0), Vector3(tw, th, td), 1, 2, 1, win, Vector2(0.18, 0.24))
		else:
			_add_windows(_visual_root, Vector3(0.0, y + th * 0.5, 0.0), Vector3(tw, th, td), 1, 1, 1, win, Vector2(0.16, 0.22))
		y += th + 0.16
	# 顶部攒尖与金顶
	_add_roof_pyramid(_visual_root, 1.1, 1.0, 0.72, Vector3(0.0, y, 0.0), roof, "PagodaSpire")
	_top_y = y + 0.72
	_add_cyl(_visual_root, 0.035, 0.06, 0.5, Vector3(0.0, _top_y + 0.25, 0.0), accent, "Finial", 8)
	_add_sphere(_visual_root, 0.1, Vector3(0.0, _top_y + 0.55, 0.0), _c("accent", "#E2B34F"), "FinialOrb", Vector3.ONE, 0.4, false, 12, 6)
	# 灯笼
	for sx: float in [-1.0, 1.0]:
		_add_sphere(_visual_root, 0.13, Vector3(sx * (w * 0.42), BASE_Y + 0.86, d * 0.5 + 0.16), accent, "Lantern", Vector3(0.85, 1.1, 0.85), 0.8, true, 12, 6)
		_add_cyl(_visual_root, 0.012, 0.012, 0.24, Vector3(sx * (w * 0.42), BASE_Y + 1.06, d * 0.5 + 0.16), _c("trim"), "LanternString", 6)
	label_height = _top_y + 0.55


func _build_form_arcade() -> void:
	var w: float = float(style.get("width", 2.1))
	var d: float = float(style.get("depth", 1.85))
	var bh: float = float(style.get("base_h", 1.45))
	var body: Color = _c("body")
	var trim: Color = _c("trim")
	var roof: Color = _c("roof")
	var accent: Color = _c("accent")
	var win: Color = _c("window")
	_add_box(_visual_root, Vector3(w, bh, d), Vector3(0.0, BASE_Y + bh * 0.5, 0.0), body, "ArcadeBody")
	_add_trim_band(_visual_root, w, d, BASE_Y + 0.18, trim, 0.1)
	_add_trim_band(_visual_root, w, d, BASE_Y + bh - 0.02, trim, 0.12)
	_add_windows(_visual_root, Vector3(0.0, BASE_Y + bh * 0.5, 0.0), Vector3(w, bh, d), 1, 3, 2, win, Vector2(0.28, 0.34), 1)
	_add_entrance(_visual_root, w, d, _c("roof"), accent, 0.66)
	# 霓虹拱形屋顶
	var dome: MeshInstance3D = _add_hemisphere(_visual_root, 1.0, Vector3(0.0, BASE_Y + bh + 0.05, 0.0), roof, "ArcadeDome", Vector3(w * 0.43, 0.52, d * 0.42), 0.0, false)
	dome.name = "ArcadeDome"
	_top_y = BASE_Y + bh + 0.06 + 0.52
	# 霓虹招牌
	_add_box(_visual_root, Vector3(w * 0.72, 0.36, 0.07), Vector3(0.0, BASE_Y + bh + 0.12, d * 0.5 + 0.12), _c("roof"), "Marquee")
	_add_box(_visual_root, Vector3(w * 0.62, 0.22, 0.05), Vector3(0.0, BASE_Y + bh + 0.12, d * 0.5 + 0.16), Color("#FFF4DC"), "MarqueeFace")
	var neon_cols: Array[Color] = [Color("#FF8CA8"), Color("#7BE0E8"), Color("#FFD166")]
	for i: int in range(5):
		var nx: float = -w * 0.25 + float(i) * w * 0.125
		_add_box(_visual_root, Vector3(0.11, 0.11, 0.04), Vector3(nx, BASE_Y + bh + 0.12, d * 0.5 + 0.195), neon_cols[i % 3], "NeonDot", 0.4, 1.1, true)
	# 两侧霓虹柱
	for sx: float in [-1.0, 1.0]:
		_add_cyl(_visual_root, 0.035, 0.035, 0.75, Vector3(sx * (w * 0.44), BASE_Y + 0.4, d * 0.5 + 0.12), accent, "NeonPillar", 8, Vector3.ZERO, 0.9, true)
	label_height = _top_y + 0.45


func _build_form_loft() -> void:
	var w: float = float(style.get("width", 2.05))
	var d: float = float(style.get("depth", 1.8))
	var bh: float = float(style.get("base_h", 1.05))
	var rh: float = float(style.get("roof_h", 0.66))
	var body: Color = _c("body")
	var trim: Color = _c("trim")
	var roof: Color = _c("roof")
	var accent: Color = _c("accent")
	var win: Color = _c("window")
	_add_box(_visual_root, Vector3(w, bh, d), Vector3(0.0, BASE_Y + bh * 0.5, 0.0), body, "LoftBody")
	_add_trim_band(_visual_root, w, d, BASE_Y + 0.15, trim, 0.1)
	_add_windows(_visual_root, Vector3(0.0, BASE_Y + bh * 0.5, 0.0), Vector3(w, bh, d), 1, 2, 2, win, Vector2(0.24, 0.28), 0)
	# 大画窗
	_add_box(_visual_root, Vector3(0.82, 0.58, 0.06), Vector3(w * 0.18, BASE_Y + 0.62, d * 0.5 + 0.04), _c("trim"), "BigWindowFrame")
	_add_box(_visual_root, Vector3(0.7, 0.46, 0.05), Vector3(w * 0.18, BASE_Y + 0.62, d * 0.5 + 0.075), win, "BigWindow", 0.4, 0.4, true)
	_add_box(_visual_root, Vector3(0.035, 0.46, 0.04), Vector3(w * 0.18, BASE_Y + 0.62, d * 0.5 + 0.10), _c("trim"), "MullionV")
	_add_box(_visual_root, Vector3(0.7, 0.035, 0.04), Vector3(w * 0.18, BASE_Y + 0.62, d * 0.5 + 0.10), _c("trim"), "MullionH")
	_add_entrance(_visual_root, w, d, _c("roof"), accent, 0.58)
	var eave_y: float = BASE_Y + bh
	_add_roof_gable(_visual_root, w + 0.16, d + 0.18, rh, Vector3(0.0, eave_y, 0.0), roof, true, "Roof")
	_top_y = eave_y + rh
	# 天窗
	_add_box(_visual_root, Vector3(0.42, 0.06, 0.58), Vector3(-0.38, eave_y + rh * 0.42, 0.34), win, "Skylight", 0.4, 0.35, true)
	_add_cyl(_visual_root, 0.025, 0.035, 0.72, Vector3(-w * 0.28, _top_y + 0.36, -0.07), trim, "Antenna", 8)
	label_height = _top_y + 0.5


func _build_form_slab() -> void:
	var w: float = float(style.get("width", 2.0))
	var d: float = float(style.get("depth", 1.75))
	var bh: float = float(style.get("base_h", 1.9))
	var body: Color = _c("body")
	var trim: Color = _c("trim")
	var roof: Color = _c("roof")
	var accent: Color = _c("accent")
	var win: Color = _c("window")
	_add_box(_visual_root, Vector3(w, bh, d), Vector3(0.0, BASE_Y + bh * 0.5, 0.0), body, "SlabBody")
	for i: int in range(4):
		_add_trim_band(_visual_root, w, d, BASE_Y + 0.25 + float(i) * (bh - 0.3) * 0.3, trim, 0.05)
	_add_box(_visual_root, Vector3(0.32, bh + 0.1, 0.12), Vector3(-w * 0.36, BASE_Y + bh * 0.5, d * 0.5 + 0.02), accent, "AccentStripe")
	_add_windows(_visual_root, Vector3(0.0, BASE_Y + bh * 0.5, 0.0), Vector3(w, bh, d), 4, 3, 2, win, Vector2(0.24, 0.28), 1)
	_add_entrance(_visual_root, w, d, _c("roof"), accent, 0.62)
	_add_box(_visual_root, Vector3(w + 0.14, 0.14, d + 0.14), Vector3(0.0, BASE_Y + bh + 0.07, 0.0), roof, "RoofCap")
	_top_y = BASE_Y + bh + 0.14
	# 屋顶花园
	_add_box(_visual_root, Vector3(0.76, 0.07, 0.64), Vector3(w * 0.2, _top_y + 0.045, 0.1), _c("plinth"), "RoofGardenBed")
	_add_sphere(_visual_root, 0.17, Vector3(w * 0.24, _top_y + 0.22, 0.12), Color("#7FB98B"), "RoofShrub", Vector3(1.3, 0.8, 1.0), 0.0, false, 10, 5)
	_add_sphere(_visual_root, 0.13, Vector3(w * 0.08, _top_y + 0.19, 0.2), Color("#9AC79B"), "RoofShrub2", Vector3(1.2, 0.8, 1.0), 0.0, false, 10, 5)
	_add_box(_visual_root, Vector3(0.56, 0.32, 0.05), Vector3(-w * 0.22, BASE_Y + bh - 0.35, d * 0.5 + 0.03), accent, "SignBand")
	label_height = _top_y + 0.55


func _build_form_workshop() -> void:
	var w: float = float(style.get("width", 2.1))
	var d: float = float(style.get("depth", 1.85))
	var bh: float = float(style.get("base_h", 1.35))
	var rh: float = float(style.get("roof_h", 0.62))
	var body: Color = _c("body")
	var trim: Color = _c("trim")
	var roof: Color = _c("roof")
	var accent: Color = _c("accent")
	var win: Color = _c("window")
	_add_box(_visual_root, Vector3(w, bh, d), Vector3(0.0, BASE_Y + bh * 0.5, 0.0), body, "WorkshopBody")
	_add_trim_band(_visual_root, w, d, BASE_Y + 0.18, trim, 0.1)
	_add_windows(_visual_root, Vector3(0.0, BASE_Y + bh * 0.5, 0.0), Vector3(w, bh, d), 1, 2, 1, win, Vector2(0.26, 0.3), 0)
	# 卷帘门 + 齿轮招牌
	_add_box(_visual_root, Vector3(0.68, 0.72, 0.07), Vector3(-w * 0.14, BASE_Y + 0.37, d * 0.5 + 0.03), _c("roof"), "RollerDoor")
	for i: int in range(4):
		_add_box(_visual_root, Vector3(0.62, 0.025, 0.03), Vector3(-w * 0.14, BASE_Y + 0.12 + float(i) * 0.16, d * 0.5 + 0.075), trim, "RollerSlat")
	_add_torus(_visual_root, 0.14, 0.23, Vector3(w * 0.28, BASE_Y + bh - 0.26, d * 0.5 + 0.09), accent, "GearSign")
	_add_cyl(_visual_root, 0.07, 0.07, 0.06, Vector3(w * 0.28, BASE_Y + bh - 0.26, d * 0.5 + 0.11), _c("roof"), "GearHub", 10, Vector3(90, 0, 0))
	_add_sphere(_visual_root, 0.075, Vector3(w * 0.28, BASE_Y + bh - 0.26, d * 0.5 + 0.145), trim, "GearPin", Vector3.ONE, 0.0, false, 8, 4)
	# 双锯齿屋顶
	var eave_y: float = BASE_Y + bh + 0.02
	var seg_w: float = (w + 0.16) * 0.5
	_add_roof_gable(_visual_root, seg_w, d + 0.18, rh, Vector3(-seg_w * 0.5, eave_y, 0.0), roof, true, "SawtoothA")
	_add_roof_gable(_visual_root, seg_w, d + 0.18, rh, Vector3(seg_w * 0.5, eave_y, 0.0), roof, true, "SawtoothB")
	_top_y = eave_y + rh
	# 烟囱
	_add_box(_visual_root, Vector3(0.3, 1.55, 0.3), Vector3(-w * 0.34, _top_y + 0.3, -d * 0.25), _c("accent"), "Chimney")
	_add_box(_visual_root, Vector3(0.4, 0.12, 0.4), Vector3(-w * 0.34, _top_y + 1.08, -d * 0.25), _c("trim"), "ChimneyCap")
	_add_box(_visual_root, Vector3(0.44, 0.1, 0.44), Vector3(-w * 0.34, _top_y + 0.12, -d * 0.25), _c("roof"), "ChimneyBase")
	# 门前小货箱
	_add_box(_visual_root, Vector3(0.3, 0.26, 0.3), Vector3(w * 0.34, BASE_Y + 0.13, d * 0.5 + 0.24), accent, "Crate")
	label_height = _top_y + 0.85


func _build_form_editor() -> void:
	var w: float = float(style.get("width", 2.0))
	var d: float = float(style.get("depth", 1.8))
	var bh: float = float(style.get("base_h", 1.7))
	var body: Color = _c("body")
	var trim: Color = _c("trim")
	var roof: Color = _c("roof")
	var accent: Color = _c("accent")
	var win: Color = _c("window")
	_add_box(_visual_root, Vector3(w, bh, d), Vector3(0.0, BASE_Y + bh * 0.5, 0.0), body, "EditorBody")
	_add_trim_band(_visual_root, w, d, BASE_Y + 0.2, trim, 0.1)
	_add_trim_band(_visual_root, w, d, BASE_Y + bh - 0.02, trim, 0.1)
	_add_windows(_visual_root, Vector3(0.0, BASE_Y + bh * 0.5, 0.0), Vector3(w, bh, d), 3, 3, 2, win, Vector2(0.24, 0.28), 1)
	_add_entrance(_visual_root, w, d, _c("roof"), accent, 0.62)
	_add_box(_visual_root, Vector3(w + 0.14, 0.12, d + 0.14), Vector3(0.0, BASE_Y + bh + 0.06, 0.0), roof, "RoofCap")
	_top_y = BASE_Y + bh + 0.12
	# 屋顶广告牌
	_add_cyl(_visual_root, 0.04, 0.04, 0.62, Vector3(-0.5, _top_y + 0.31, -0.1), _c("plinth"), "BillboardPostL", 8)
	_add_cyl(_visual_root, 0.04, 0.04, 0.62, Vector3(0.5, _top_y + 0.31, -0.1), _c("plinth"), "BillboardPostR", 8)
	_add_box(_visual_root, Vector3(1.36, 0.68, 0.08), Vector3(0.0, _top_y + 0.84, -0.1), _c("roof"), "BillboardBoard")
	_add_box(_visual_root, Vector3(1.2, 0.52, 0.05), Vector3(0.0, _top_y + 0.84, -0.045), Color("#FFF3DC"), "BillboardFace")
	var cols: Array[Color] = [Color("#E38B52"), Color("#5D8F7E"), Color("#D7A84B")]
	for i: int in range(3):
		_add_box(_visual_root, Vector3(0.28, 0.12, 0.03), Vector3(-0.34 + float(i) * 0.34, _top_y + 0.94, -0.012), cols[i], "BillboardLine")
		_add_box(_visual_root, Vector3(0.28, 0.08, 0.03), Vector3(-0.34 + float(i) * 0.34, _top_y + 0.74, -0.012), cols[(i + 1) % 3], "BillboardLine2")
	# 侧边管道
	_add_cyl(_visual_root, 0.05, 0.05, bh * 0.82, Vector3(w * 0.5 + 0.08, BASE_Y + bh * 0.42, d * 0.16), _c("accent"), "Pipe", 8)
	_add_cyl(_visual_root, 0.07, 0.07, 0.08, Vector3(w * 0.5 + 0.08, BASE_Y + bh * 0.84, d * 0.16), _c("trim"), "PipeCap", 8)
	label_height = _top_y + 1.28


func _build_form_lab() -> void:
	var w: float = float(style.get("width", 2.05))
	var d: float = float(style.get("depth", 1.8))
	var bh: float = float(style.get("base_h", 1.65))
	var body: Color = _c("body")
	var trim: Color = _c("trim")
	var roof: Color = _c("roof")
	var accent: Color = _c("accent")
	var win: Color = _c("window")
	# 前低后高的现代体块
	var lower_h: float = bh * 0.58
	_add_box(_visual_root, Vector3(w, lower_h, d), Vector3(0.0, BASE_Y + lower_h * 0.5, 0.0), body, "LabBase")
	_add_windows(_visual_root, Vector3(0.0, BASE_Y + lower_h * 0.5, 0.0), Vector3(w, lower_h, d), 1, 3, 2, win, Vector2(0.28, 0.3), 1)
	_add_entrance(_visual_root, w, d, _c("accent"), _c("roof"), 0.56)
	var upper_w: float = w * 0.78
	var upper_d: float = d * 0.68
	var upper_h: float = bh - lower_h
	var upper_y: float = BASE_Y + lower_h
	_add_box(_visual_root, Vector3(upper_w, upper_h, upper_d), Vector3(0.0, upper_y + upper_h * 0.5, -d * 0.14), body, "LabUpper")
	_add_windows(_visual_root, Vector3(0.0, upper_y + upper_h * 0.5, -d * 0.14), Vector3(upper_w, upper_h, upper_d), 2, 2, 2, win, Vector2(0.24, 0.24))
	_add_box(_visual_root, Vector3(upper_w + 0.12, 0.1, upper_d + 0.12), Vector3(0.0, upper_y + upper_h + 0.05, -d * 0.14), trim, "LabRoofCap")
	_top_y = upper_y + upper_h + 0.1
	# 屋顶玻璃穹顶
	_add_cyl(_visual_root, 0.34, 0.36, 0.16, Vector3(-0.18, _top_y + 0.08, -d * 0.14), trim, "DomeDrum", 14)
	_add_hemisphere(_visual_root, 0.36, Vector3(-0.18, _top_y + 0.16, -d * 0.14), roof, "GlassDome", Vector3(1.0, 0.72, 1.0), 0.25, false)
	_add_cyl(_visual_root, 0.025, 0.03, 0.62, Vector3(w * 0.28, _top_y + 0.31, -d * 0.1), _c("plinth"), "DishMast", 8)
	_add_sphere(_visual_root, 0.1, Vector3(w * 0.28, _top_y + 0.64, -d * 0.1), accent, "DishOrb", Vector3(1.0, 0.8, 1.0), 0.3, false, 10, 5)
	_add_box(_visual_root, Vector3(0.34, 0.26, 0.03), Vector3(0.3, _top_y + 0.3, d * 0.24), accent, "SolarPanel", 0.3, 0.0, false)
	label_height = _top_y + 0.75


func _build_form_stack() -> void:
	var w: float = float(style.get("width", 1.95))
	var d: float = float(style.get("depth", 1.8))
	var bh: float = float(style.get("base_h", 1.25))
	var body: Color = _c("body")
	var trim: Color = _c("trim")
	var roof: Color = _c("roof")
	var accent: Color = _c("accent")
	var win: Color = _c("window")
	# 三个错位堆叠的模块
	_add_box(_visual_root, Vector3(w * 0.92, 0.66, d * 0.94), Vector3(-0.04, BASE_Y + 0.33, 0.0), body, "StackBase")
	_add_windows(_visual_root, Vector3(-0.04, BASE_Y + 0.33, 0.0), Vector3(w * 0.92, 0.66, d * 0.94), 1, 2, 1, win, Vector2(0.24, 0.24), 0)
	_add_box(_visual_root, Vector3(w * 0.78, 0.62, d * 0.72), Vector3(0.1, BASE_Y + 0.97, -0.08), accent, "StackMid")
	_add_windows(_visual_root, Vector3(0.1, BASE_Y + 0.97, -0.08), Vector3(w * 0.78, 0.62, d * 0.72), 1, 2, 1, _c("trim"), Vector2(0.2, 0.22))
	_add_box(_visual_root, Vector3(w * 0.58, 0.5, d * 0.58), Vector3(-0.14, BASE_Y + 1.53, 0.06), roof, "StackTop")
	_add_windows(_visual_root, Vector3(-0.14, BASE_Y + 1.53, 0.06), Vector3(w * 0.58, 0.5, d * 0.58), 1, 1, 1, win, Vector2(0.2, 0.22))
	_top_y = BASE_Y + 1.78
	_add_box(_visual_root, Vector3(w * 0.58 + 0.08, 0.08, d * 0.58 + 0.08), Vector3(-0.14, _top_y + 0.04, 0.06), trim, "StackCap")
	_add_box(_visual_root, Vector3(w * 0.92, 0.07, d * 0.94), Vector3(-0.04, BASE_Y + 0.69, 0.0), trim, "StackBand")
	# 入口与小货箱
	_add_entrance(_visual_root, w, d, _c("roof"), accent, 0.5)
	_add_box(_visual_root, Vector3(0.32, 0.28, 0.32), Vector3(w * 0.36, BASE_Y + 0.14, d * 0.5 + 0.24), accent, "CrateA")
	_add_box(_visual_root, Vector3(0.26, 0.22, 0.26), Vector3(w * 0.36 + 0.12, BASE_Y + 0.39, d * 0.5 + 0.22), trim, "CrateB")
	_add_box(_visual_root, Vector3(0.5, 0.26, 0.05), Vector3(-w * 0.18, BASE_Y + 0.78, d * 0.5 + 0.02), roof, "SignBand")
	label_height = _top_y + 0.55


func _build_form_academy() -> void:
	var w: float = float(style.get("width", 2.25))
	var d: float = float(style.get("depth", 1.9))
	var bh: float = float(style.get("base_h", 1.65))
	var rh: float = float(style.get("roof_h", 0.82))
	var body: Color = _c("body")
	var trim: Color = _c("trim")
	var roof: Color = _c("roof")
	var accent: Color = _c("accent")
	var win: Color = _c("window")
	# 主楼与两侧侧翼
	_add_box(_visual_root, Vector3(w * 0.72, bh, d), Vector3(0.0, BASE_Y + bh * 0.5, 0.0), body, "AcademyMain")
	for sx: float in [-1.0, 1.0]:
		_add_box(_visual_root, Vector3(w * 0.24, bh * 0.78, d * 0.82), Vector3(sx * (w * 0.4), BASE_Y + bh * 0.39, 0.0), _c("body"), "AcademyWing")
		_add_box(_visual_root, Vector3(w * 0.26, 0.09, d * 0.84), Vector3(sx * (w * 0.4), BASE_Y + bh * 0.78 + 0.04, 0.0), trim, "WingCap")
		_add_windows(_visual_root, Vector3(sx * (w * 0.4), BASE_Y + bh * 0.39, 0.0), Vector3(w * 0.24, bh * 0.78, d * 0.82), 2, 1, 1, win, Vector2(0.2, 0.26))
	_add_trim_band(_visual_root, w * 0.72, d, BASE_Y + 0.22, trim, 0.1)
	_add_windows(_visual_root, Vector3(0.0, BASE_Y + bh * 0.5, 0.0), Vector3(w * 0.72, bh, d), 2, 2, 2, win, Vector2(0.24, 0.3), 0)
	_add_entrance(_visual_root, w * 0.72, d, _c("roof"), accent, 0.62)
	# 门前立柱
	for cx: float in [-0.36, -0.12, 0.12, 0.36]:
		_add_cyl(_visual_root, 0.055, 0.07, bh * 0.82, Vector3(cx, BASE_Y + 0.16 + bh * 0.41, d * 0.5 + 0.1), trim, "Column", 10)
	_add_box(_visual_root, Vector3(w * 0.62, 0.1, 0.32), Vector3(0.0, BASE_Y + bh * 0.82 + 0.2, d * 0.5 + 0.1), trim, "PorticoLintel")
	# 前山墙主屋顶
	var eave_y: float = BASE_Y + bh * 0.82 + 0.2
	_add_roof_gable(_visual_root, w * 0.78, d + 0.18, rh, Vector3(0.0, eave_y, 0.0), roof, true, "AcademyRoof")
	_top_y = eave_y + rh
	# 钟形小穹顶
	_add_box(_visual_root, Vector3(0.34, 0.28, 0.34), Vector3(0.0, _top_y + 0.08, 0.0), trim, "Cupola")
	_add_roof_pyramid(_visual_root, 0.52, 0.52, 0.42, Vector3(0.0, _top_y + 0.22, 0.0), roof, "CupolaRoof")
	_add_sphere(_visual_root, 0.07, Vector3(0.0, _top_y + 0.66, 0.0), accent, "CupolaBell", Vector3.ONE, 0.4, true, 10, 5)
	# 垂幅
	_add_box(_visual_root, Vector3(0.16, 0.72, 0.04), Vector3(-w * 0.24, BASE_Y + bh * 0.5 + 0.18, d * 0.5 + 0.12), accent, "Banner")
	_add_box(_visual_root, Vector3(0.16, 0.12, 0.05), Vector3(-w * 0.24, BASE_Y + bh * 0.5 - 0.14, d * 0.5 + 0.125), trim, "BannerTrim")
	_top_y += 0.62
	label_height = _top_y + 0.45


func _build_form_knowledge() -> void:
	var w: float = float(style.get("width", 2.15))
	var d: float = float(style.get("depth", 1.9))
	var bh: float = float(style.get("base_h", 1.8))
	var body: Color = _c("body")
	var trim: Color = _c("trim")
	var roof: Color = _c("roof")
	var accent: Color = _c("accent")
	var win: Color = _c("window")
	_add_box(_visual_root, Vector3(w, bh, d), Vector3(0.0, BASE_Y + bh * 0.5, 0.0), body, "KnowledgeBody")
	_add_trim_band(_visual_root, w, d, BASE_Y + 0.22, trim, 0.12)
	_add_trim_band(_visual_root, w, d, BASE_Y + bh - 0.02, trim, 0.14)
	_add_windows(_visual_root, Vector3(0.0, BASE_Y + bh * 0.5, 0.0), Vector3(w, bh, d), 2, 3, 2, win, Vector2(0.22, 0.3), 1)
	_add_entrance(_visual_root, w, d, _c("roof"), accent, 0.66)
	# 门廊立柱
	for cx: float in [-0.54, -0.18, 0.18, 0.54]:
		_add_cyl(_visual_root, 0.06, 0.075, bh * 0.76, Vector3(cx, BASE_Y + 0.2 + bh * 0.38, d * 0.5 + 0.16), trim, "Column", 10)
	_add_box(_visual_root, Vector3(1.42, 0.12, 0.38), Vector3(0.0, BASE_Y + bh * 0.76 + 0.22, d * 0.5 + 0.16), trim, "PorticoTop")
	# 山花 + 穹顶
	var eave_y: float = BASE_Y + bh * 0.76 + 0.28
	_add_roof_gable(_visual_root, w + 0.12, d + 0.18, 0.62, Vector3(0.0, eave_y, 0.0), roof, true, "KnowledgeRoof")
	var dome_y: float = eave_y + 0.5
	_add_cyl(_visual_root, 0.52, 0.58, 0.3, Vector3(0.0, dome_y + 0.15, -0.05), roof, "DomeDrum", 18)
	_add_hemisphere(_visual_root, 0.58, Vector3(0.0, dome_y + 0.3, -0.05), roof, "KnowledgeDome", Vector3(1.0, 0.8, 1.0), 0.0, false)
	_top_y = dome_y + 0.3 + 0.46
	_add_cyl(_visual_root, 0.03, 0.035, 0.34, Vector3(0.0, _top_y + 0.15, -0.05), accent, "DomeFinial", 8)
	_add_sphere(_visual_root, 0.07, Vector3(0.0, _top_y + 0.34, -0.05), _c("accent"), "DomeOrb", Vector3.ONE, 0.3, false, 10, 5)
	# 书本徽记
	_add_box(_visual_root, Vector3(0.46, 0.3, 0.05), Vector3(0.0, BASE_Y + bh * 0.76 + 0.68, d * 0.5 + 0.05), _c("roof"), "BookFrame")
	for sx: float in [-1.0, 1.0]:
		_add_box(_visual_root, Vector3(0.18, 0.22, 0.04), Vector3(sx * 0.095, BASE_Y + bh * 0.76 + 0.68, d * 0.5 + 0.085), Color("#FFF8E8"), "BookPage")
		_add_box(_visual_root, Vector3(0.025, 0.22, 0.05), Vector3(sx * 0.01, BASE_Y + bh * 0.76 + 0.68, d * 0.5 + 0.09), accent, "BookSpine")
	label_height = _top_y + 0.55


func _build_form_studio() -> void:
	var w: float = float(style.get("width", 2.15))
	var d: float = float(style.get("depth", 1.85))
	var bh: float = float(style.get("base_h", 1.55))
	var rh: float = float(style.get("roof_h", 0.68))
	var body: Color = _c("body")
	var trim: Color = _c("trim")
	var roof: Color = _c("roof")
	var accent: Color = _c("accent")
	var win: Color = _c("window")
	_add_box(_visual_root, Vector3(w, bh, d), Vector3(0.0, BASE_Y + bh * 0.5, 0.0), body, "StudioBody")
	_add_trim_band(_visual_root, w, d, BASE_Y + 0.18, trim, 0.1)
	_add_windows(_visual_root, Vector3(0.0, BASE_Y + bh * 0.5, 0.0), Vector3(w, bh, d), 2, 2, 2, win, Vector2(0.22, 0.28), 0)
	# 大画窗与雨棚
	_add_box(_visual_root, Vector3(0.84, 0.62, 0.06), Vector3(-w * 0.16, BASE_Y + 0.72, d * 0.5 + 0.04), _c("trim"), "StudioWindowFrame")
	_add_box(_visual_root, Vector3(0.72, 0.5, 0.05), Vector3(-w * 0.16, BASE_Y + 0.72, d * 0.5 + 0.075), win, "StudioWindow", 0.4, 0.4, true)
	_add_box(_visual_root, Vector3(0.035, 0.5, 0.04), Vector3(-w * 0.16, BASE_Y + 0.72, d * 0.5 + 0.10), _c("trim"), "StudioMullion")
	for i: int in range(4):
		var stripe: Color = roof if i % 2 == 0 else trim
		_add_box(_visual_root, Vector3(0.21, 0.06, 0.34), Vector3(-w * 0.16 - 0.32 + float(i) * 0.21, BASE_Y + 1.1, d * 0.5 + 0.2), stripe, "AwningStripe")
	_add_entrance(_visual_root, w, d, _c("roof"), accent, 0.58)
	# 屋顶与露台花园
	var eave_y: float = BASE_Y + bh
	_add_roof_gable(_visual_root, w + 0.14, d + 0.16, rh, Vector3(0.0, eave_y, 0.0), roof, true, "StudioRoof")
	_top_y = eave_y + rh
	_add_box(_visual_root, Vector3(0.7, 0.1, 0.44), Vector3(w * 0.22, eave_y + 0.26, 0.34), _c("plinth"), "RoofTerrace")
	_add_box(_visual_root, Vector3(0.56, 0.2, 0.3), Vector3(w * 0.22, eave_y + 0.42, 0.34), Color("#7FB98B"), "TerraceHedge")
	_add_sphere(_visual_root, 0.14, Vector3(w * 0.06, eave_y + 0.5, 0.34), Color("#8DC79A"), "TerraceShrub", Vector3(1.2, 0.9, 1.0), 0.0, false, 10, 5)
	_add_box(_visual_root, Vector3(0.36, 0.42, 0.36), Vector3(-w * 0.36, BASE_Y + 0.21, d * 0.5 + 0.22), accent, "PaintBox")
	label_height = _top_y + 0.5


func _build_form_market() -> void:
	var w: float = float(style.get("width", 2.1))
	var d: float = float(style.get("depth", 1.85))
	var bh: float = float(style.get("base_h", 1.4))
	var body: Color = _c("body")
	var trim: Color = _c("trim")
	var roof: Color = _c("roof")
	var accent: Color = _c("accent")
	var win: Color = _c("window")
	_add_box(_visual_root, Vector3(w, bh, d), Vector3(0.0, BASE_Y + bh * 0.5, 0.0), body, "MarketBody")
	_add_trim_band(_visual_root, w, d, BASE_Y + 0.18, trim, 0.1)
	_add_windows(_visual_root, Vector3(0.0, BASE_Y + bh * 0.5, 0.0), Vector3(w, bh, d), 1, 3, 2, win, Vector2(0.25, 0.3), 1)
	_add_entrance(_visual_root, w, d, _c("roof"), accent, 0.6)
	# 条纹大雨棚
	for i: int in range(7):
		var stripe: Color = roof if i % 2 == 0 else trim
		_add_box(_visual_root, Vector3((w * 0.86) / 7.0, 0.07, 0.44), Vector3(-w * 0.43 + (float(i) + 0.5) * (w * 0.86 / 7.0), BASE_Y + bh * 0.72, d * 0.5 + 0.25), stripe, "MarketAwning")
	_add_box(_visual_root, Vector3(w + 0.14, 0.12, d + 0.14), Vector3(0.0, BASE_Y + bh + 0.06, 0.0), roof, "MarketRoofCap")
	_top_y = BASE_Y + bh + 0.12
	# 屋顶大肥鱼招牌
	_add_box(_visual_root, Vector3(0.74, 0.1, 0.42), Vector3(-w * 0.2, _top_y + 0.05, 0.05), accent, "FishPlinth")
	_add_sphere(_visual_root, 0.31, Vector3(-w * 0.2, _top_y + 0.38, 0.05), accent, "FishBody", Vector3(1.25, 0.78, 0.72), 0.0, false, 14, 7)
	_add_cyl(_visual_root, 0.0, 0.2, 0.28, Vector3(-w * 0.2 + 0.38, _top_y + 0.42, 0.05), _c("roof"), "FishTail", 8, Vector3(0, 0, -70), 0.0, false)
	_add_sphere(_visual_root, 0.045, Vector3(-w * 0.2 - 0.24, _top_y + 0.47, 0.32), Color("#2F3A42"), "FishEye", Vector3.ONE, 0.0, false, 8, 4)
	_add_sphere(_virtual_root_or_self(), 0.03, Vector3(-w * 0.2 - 0.13, _top_y + 0.3, 0.36), Color("#FFF2E0"), "FishCheek")
	# 彩旗横挂
	_add_cyl(_visual_root, 0.018, 0.018, w * 0.86, Vector3(0.0, BASE_Y + bh * 0.72 + 0.34, d * 0.5 + 0.4), _c("trim"), "FlagLine", 6, Vector3(0, 0, 90))
	for i: int in range(6):
		var fx: float = -w * 0.36 + float(i) * (w * 0.72 / 5.0)
		_add_box(_visual_root, Vector3(0.14, 0.18, 0.03), Vector3(fx, BASE_Y + bh * 0.72 + 0.22, d * 0.5 + 0.4), Color(DECOR_FLAG_COLORS[i % DECOR_FLAG_COLORS.size()]), "StaticFlag")
	_add_box(_visual_root, Vector3(0.34, 0.24, 0.3), Vector3(w * 0.34, BASE_Y + 0.12, d * 0.5 + 0.4), accent, "FruitCrate")
	_add_sphere(_visual_root, 0.09, Vector3(w * 0.34, BASE_Y + 0.29, d * 0.5 + 0.4), win, "Fruit", Vector3(1.2, 0.8, 1.0), 0.0, false, 10, 5)
	label_height = _top_y + 0.85


func _virtual_root_or_self() -> Node3D:
	return _visual_root


func _build_form_city_hall() -> void:
	var w: float = float(style.get("width", 8.2))
	var d: float = float(style.get("depth", 4.0))
	var bh: float = float(style.get("base_h", 2.7))
	var body: Color = _c("body")
	var trim: Color = _c("trim")
	var roof: Color = _c("roof")
	var accent: Color = _c("accent")
	var win: Color = _c("window")
	var main_w: float = w * 0.82
	# 主楼与两翼
	_add_box(_visual_root, Vector3(main_w, bh, d * 0.78), Vector3(0.0, BASE_Y + bh * 0.5, -d * 0.06), body, "HallMain")
	for sx: float in [-1.0, 1.0]:
		_add_box(_visual_root, Vector3(w * 0.17, bh * 0.78, d * 0.62), Vector3(sx * (w * 0.43), BASE_Y + bh * 0.39, -d * 0.02), body, "HallWing")
		_add_box(_visual_root, Vector3(w * 0.19, 0.12, d * 0.64), Vector3(sx * (w * 0.43), BASE_Y + bh * 0.78 + 0.06, -d * 0.02), trim, "WingRoof")
		_add_windows(_visual_root, Vector3(sx * (w * 0.43), BASE_Y + bh * 0.39, -d * 0.02), Vector3(w * 0.17, bh * 0.78, d * 0.62), 2, 2, 2, win, Vector2(0.3, 0.38))
	_add_trim_band(_visual_root, main_w, d * 0.78, BASE_Y + 0.24, trim, 0.12)
	_add_trim_band(_visual_root, main_w, d * 0.78, BASE_Y + bh - 0.02, trim, 0.16)
	_add_windows(_visual_root, Vector3(0.0, BASE_Y + bh * 0.5, -d * 0.06), Vector3(main_w, bh, d * 0.78), 2, 5, 2, win, Vector2(0.34, 0.42), 2)
	# 主入口与台阶
	var front_z: float = d * 0.5
	_add_box(_visual_root, Vector3(1.5, 1.5, 0.08), Vector3(0.0, BASE_Y + 0.75, d * 0.28 + 0.05), _c("roof"), "HallPortal")
	_add_box(_visual_root, Vector3(1.18, 1.34, 0.07), Vector3(0.0, BASE_Y + 0.67, d * 0.28 + 0.1), Color("#3F5A62"), "HallDoor")
	_add_box(_visual_root, Vector3(1.26, 0.1, 0.08), Vector3(0.0, BASE_Y + 1.42, d * 0.28 + 0.12), accent, "HallDoorLintel")
	for i: int in range(3):
		_add_box(_visual_root, Vector3(2.8 - float(i) * 0.4, 0.1, 0.48), Vector3(0.0, BASE_Y - 0.02 - float(i) * 0.06, d * 0.28 + 0.3 + float(i) * 0.34), trim, "HallStep")
	# 门廊柱
	var portico_z: float = d * 0.28 + 0.32
	for i: int in range(6):
		var cx: float = -main_w * 0.36 + float(i) * (main_w * 0.72 / 5.0)
		_add_cyl(_visual_root, 0.11, 0.14, bh * 0.84, Vector3(cx, BASE_Y + 0.2 + bh * 0.42, portico_z), trim, "HallColumn", 12)
		_add_box(_visual_root, Vector3(0.34, 0.1, 0.34), Vector3(cx, BASE_Y + 0.16, portico_z), trim, "ColumnBase")
		_add_box(_visual_root, Vector3(0.36, 0.12, 0.36), Vector3(cx, BASE_Y + 0.2 + bh * 0.84, portico_z), trim, "ColumnCap")
	# 门廊顶与山花
	var port_y: float = BASE_Y + 0.2 + bh * 0.86
	_add_box(_visual_root, Vector3(main_w * 0.82, 0.18, 0.86), Vector3(0.0, port_y, portico_z), trim, "PorticoLintel")
	_add_roof_gable(_visual_root, main_w * 0.88, 1.0, 0.92, Vector3(0.0, port_y + 0.09, portico_z), roof, true, "HallPediment")
	_add_sphere(_visual_root, 0.18, Vector3(0.0, port_y + 0.55, portico_z + 0.1), accent, "PedimentMedallion", Vector3(1.0, 1.0, 0.35), 0.4, true, 12, 6)
	# 主屋顶与中央穹顶
	_add_box(_visual_root, Vector3(main_w + 0.12, 0.14, d * 0.8 + 0.12), Vector3(0.0, BASE_Y + bh + 0.07, -d * 0.06), roof, "HallRoof")
	var dome_base_y: float = BASE_Y + bh + 0.14
	_add_cyl(_visual_root, 1.05, 1.18, 0.6, Vector3(0.0, dome_base_y + 0.3, -d * 0.06), trim, "HallDrum", 20)
	_add_hemisphere(_visual_root, 1.18, Vector3(0.0, dome_base_y + 0.56, -d * 0.06), roof, "HallDome", Vector3(1.0, 0.82, 1.0), 0.0, false)
	_top_y = dome_base_y + 0.56 + 0.95
	_add_cyl(_visual_root, 0.06, 0.085, 0.7, Vector3(0.0, _top_y + 0.35, -d * 0.06), accent, "FlagPole", 10)
	_add_sphere(_visual_root, 0.11, Vector3(0.0, _top_y + 0.72, -d * 0.06), _c("accent"), "FlagOrb", Vector3.ONE, 0.3, false, 12, 6)
	_add_box(_visual_root, Vector3(0.62, 0.36, 0.035), Vector3(0.34, _top_y + 0.56, -d * 0.06), Color("#D9584C"), "HallFlag")
	_add_box(_visual_root, Vector3(0.2, 0.12, 0.045), Vector3(0.2, _top_y + 0.56, -d * 0.06), Color("#F3C64B"), "HallFlagEmblem")
	# 裙楼花坛
	for sx: float in [-1.0, 1.0]:
		_add_box(_visual_root, Vector3(0.7, 0.2, 0.34), Vector3(sx * main_w * 0.42, BASE_Y + 0.1, front_z - 0.3), accent, "HallPlanter")
		_add_sphere(_visual_root, 0.22, Vector3(sx * main_w * 0.42, BASE_Y + 0.34, front_z - 0.3), Color("#7FB68B"), "HallShrub", Vector3(1.4, 0.8, 1.0), 0.0, false, 10, 5)
	label_height = _top_y + 1.25


func _build_form_clock_tower() -> void:
	var body: Color = _c("body")
	var trim: Color = _c("trim")
	var roof: Color = _c("roof")
	var accent: Color = _c("accent")
	var win: Color = _c("window")
	var y: float = BASE_Y
	# 基座
	_add_box(_visual_root, Vector3(2.3, 0.95, 2.3), Vector3(0.0, y + 0.475, 0.0), _c("plinth"), "ClockBase")
	_add_trim_band(_visual_root, 2.3, 2.3, y + 0.95, trim, 0.14)
	_add_windows(_visual_root, Vector3(0.0, y + 0.47, 0.0), Vector3(2.3, 0.95, 2.3), 1, 1, 1, win, Vector2(0.42, 0.5), 0)
	_add_entrance(_visual_root, 2.3, 2.3, _c("roof"), accent, 0.58)
	y += 1.02
	# 塔身
	_add_box(_visual_root, Vector3(1.7, 4.35, 1.7), Vector3(0.0, y + 2.175, 0.0), body, "ClockShaft")
	_add_trim_band(_visual_root, 1.7, 1.7, y + 0.08, trim, 0.12)
	_add_trim_band(_visual_root, 1.7, 1.7, y + 2.2, trim, 0.1)
	_add_trim_band(_visual_root, 1.7, 1.7, y + 4.28, trim, 0.14)
	_add_windows(_visual_root, Vector3(0.0, y + 2.1, 0.0), Vector3(1.7, 4.2, 1.7), 4, 1, 1, win, Vector2(0.2, 0.42))
	# 钟楼小阳台
	_add_box(_visual_root, Vector3(2.12, 0.14, 2.12), Vector3(0.0, y + 4.38, 0.0), trim, "ClockBalcony")
	y += 4.46
	# 钟室
	_add_box(_visual_root, Vector3(1.96, 1.38, 1.96), Vector3(0.0, y + 0.69, 0.0), body, "ClockChamber")
	_add_trim_band(_visual_root, 2.04, 2.04, y + 1.36, trim, 0.12)
	# 四面钟
	var face_y: float = y + 0.7
	var face_z: float = 1.04
	_add_cyl(_visual_root, 0.53, 0.53, 0.07, Vector3(0.0, face_y, face_z), _c("roof"), "ClockRimFront", 24, Vector3(90, 0, 0))
	_add_cyl(_visual_root, 0.43, 0.43, 0.075, Vector3(0.0, face_y, face_z + 0.01), Color("#FFF4D6"), "ClockFaceFront", 24, Vector3(90, 0, 0), 0.35, true)
	_add_cyl(_visual_root, 0.53, 0.53, 0.07, Vector3(0.0, face_y, -face_z), _c("roof"), "ClockRimBack", 24, Vector3(90, 0, 0))
	_add_cyl(_virtual_root_or_self(), 0.43, 0.43, 0.075, Vector3(0.0, face_y, -face_z - 0.01), Color("#FFF4D6"), "ClockFaceBack", 24, Vector3(90, 0, 0), 0.35, true)
	_add_cyl(_visual_root, 0.53, 0.53, 0.07, Vector3(face_z, face_y, 0.0), _c("roof"), "ClockRimRight", 24, Vector3(0, 0, 90))
	_add_cyl(_visual_root, 0.43, 0.43, 0.075, Vector3(face_z + 0.01, face_y, 0.0), Color("#FFF4D6"), "ClockFaceRight", 24, Vector3(0, 0, 90), 0.35, true)
	_add_cyl(_visual_root, 0.53, 0.53, 0.07, Vector3(-face_z, face_y, 0.0), _c("roof"), "ClockRimLeft", 24, Vector3(0, 0, 90))
	_add_cyl(_visual_root, 0.43, 0.43, 0.075, Vector3(-face_z - 0.01, face_y, 0.0), Color("#FFF4D6"), "ClockFaceLeft", 24, Vector3(0, 0, 90), 0.35, true)
	# 指针
	_add_box(_visual_root, Vector3(0.045, 0.3, 0.035), Vector3(0.0, face_y + 0.11, face_z + 0.065), Color("#31434C"), "ClockHandHour")
	_add_box(_visual_root, Vector3(0.32, 0.045, 0.035), Vector3(0.12, face_y + 0.04, face_z + 0.07), Color("#31434C"), "ClockHandMinute")
	_add_sphere(_visual_root, 0.055, Vector3(0.0, face_y, face_z + 0.09), accent, "ClockHub", Vector3.ONE, 0.2, false, 10, 5)
	# 钟室顶檐与尖塔
	y += 1.4
	_add_box(_visual_root, Vector3(2.26, 0.12, 2.26), Vector3(0.0, y, 0.0), trim, "ClockEave")
	_add_roof_pyramid(_visual_root, 2.3, 2.3, 2.35, Vector3(0.0, y + 0.06, 0.0), roof, "ClockSpire")
	_top_y = y + 2.41
	_add_cyl(_visual_root, 0.035, 0.05, 0.64, Vector3(0.0, _top_y + 0.32, 0.0), accent, "WeatherVanePole", 8)
	_add_box(_visual_root, Vector3(0.46, 0.05, 0.05), Vector3(0.0, _top_y + 0.55, 0.0), accent, "WeatherVaneArrow")
	_add_sphere(_visual_root, 0.085, Vector3(0.0, _top_y + 0.64, 0.0), accent, "WeatherVaneOrb", Vector3.ONE, 0.3, false, 10, 5)
	# 基座花坛
	for sx: float in [-1.0, 1.0]:
		_add_box(_visual_root, Vector3(0.46, 0.18, 0.46), Vector3(sx * 1.35, BASE_Y + 0.09, 0.85), accent, "ClockPlanter")
		_add_sphere(_visual_root, 0.17, Vector3(sx * 1.35, BASE_Y + 0.29, 0.85), Color("#7FB68B"), "ClockShrub", Vector3(1.1, 0.9, 1.0), 0.0, false, 10, 5)
	label_height = _top_y + 0.85


func _build_form_library() -> void:
	var w: float = float(style.get("width", 6.8))
	var d: float = float(style.get("depth", 4.4))
	var bh: float = float(style.get("base_h", 2.6))
	var body: Color = _c("body")
	var trim: Color = _c("trim")
	var roof: Color = _c("roof")
	var accent: Color = _c("accent")
	var win: Color = _c("window")
	var main_w: float = w * 0.64
	_add_box(_visual_root, Vector3(main_w, bh, d * 0.82), Vector3(0.0, BASE_Y + bh * 0.5, -d * 0.02), body, "LibraryMain")
	for sx: float in [-1.0, 1.0]:
		_add_box(_visual_root, Vector3(w * 0.2, bh * 0.78, d * 0.7), Vector3(sx * (w * 0.38), BASE_Y + bh * 0.39, -d * 0.03), body, "LibraryWing")
		_add_box(_visual_root, Vector3(w * 0.21, 0.12, d * 0.72), Vector3(sx * (w * 0.38), BASE_Y + bh * 0.78 + 0.06, -d * 0.03), trim, "LibraryWingCap")
		_add_windows(_visual_root, Vector3(sx * (w * 0.38), BASE_Y + bh * 0.39, -d * 0.03), Vector3(w * 0.2, bh * 0.78, d * 0.7), 2, 2, 2, win, Vector2(0.3, 0.4))
	_add_trim_band(_visual_root, main_w, d * 0.82, BASE_Y + 0.24, trim, 0.14)
	_add_trim_band(_visual_root, main_w, d * 0.82, BASE_Y + bh - 0.02, trim, 0.16)
	_add_windows(_visual_root, Vector3(0.0, BASE_Y + bh * 0.5, -d * 0.02), Vector3(main_w, bh, d * 0.82), 2, 4, 2, win, Vector2(0.34, 0.42), 1)
	# 门廊
	var port_z: float = d * 0.5 - 0.3
	_add_box(_visual_root, Vector3(1.5, 1.46, 0.08), Vector3(0.0, BASE_Y + 0.73, d * 0.36 + 0.05), _c("roof"), "LibraryPortal")
	_add_box(_visual_root, Vector3(1.16, 1.3, 0.07), Vector3(0.0, BASE_Y + 0.65, d * 0.36 + 0.1), Color("#35545C"), "LibraryDoor")
	_add_box(_visual_root, Vector3(1.24, 0.1, 0.08), Vector3(0.0, BASE_Y + 1.39, d * 0.36 + 0.12), accent, "LibraryDoorLintel")
	for i: int in range(3):
		_add_box(_visual_root, Vector3(2.6 - float(i) * 0.36, 0.1, 0.46), Vector3(0.0, BASE_Y - 0.02 - float(i) * 0.06, d * 0.36 + 0.32 + float(i) * 0.32), trim, "LibraryStep")
	for i: int in range(4):
		var cx: float = -main_w * 0.34 + float(i) * (main_w * 0.68 / 3.0)
		_add_cyl(_visual_root, 0.1, 0.125, bh * 0.82, Vector3(cx, BASE_Y + 0.2 + bh * 0.41, port_z), trim, "LibraryColumn", 12)
		_add_box(_visual_root, Vector3(0.3, 0.1, 0.3), Vector3(cx, BASE_Y + 0.16, port_z), trim, "LibraryColumnBase")
		_add_box(_visual_root, Vector3(0.32, 0.1, 0.32), Vector3(cx, BASE_Y + 0.2 + bh * 0.82, port_z), trim, "LibraryColumnCap")
	var port_y: float = BASE_Y + 0.2 + bh * 0.84
	_add_box(_visual_root, Vector3(main_w * 0.8, 0.16, 0.72), Vector3(0.0, port_y, port_z), trim, "LibraryLintel")
	_add_roof_gable(_visual_root, main_w * 0.86, 0.86, 0.82, Vector3(0.0, port_y + 0.08, port_z), roof, true, "LibraryPediment")
	_add_sphere(_visual_root, 0.16, Vector3(0.0, port_y + 0.48, port_z + 0.08), accent, "LibraryMedallion", Vector3(1.0, 1.0, 0.35), 0.35, true, 12, 6)
	# 屋顶与穹顶
	_add_box(_visual_root, Vector3(main_w + 0.12, 0.14, d * 0.84 + 0.12), Vector3(0.0, BASE_Y + bh + 0.07, -d * 0.02), roof, "LibraryRoof")
	var dome_y: float = BASE_Y + bh + 0.14
	_add_cyl(_visual_root, 1.18, 1.32, 0.62, Vector3(0.0, dome_y + 0.31, -d * 0.02), trim, "LibraryDrum", 22)
	_add_hemisphere(_visual_root, 1.32, Vector3(0.0, dome_y + 0.56, -d * 0.02), roof, "LibraryDome", Vector3(1.0, 0.82, 1.0), 0.0, false)
	_top_y = dome_y + 0.56 + 1.05
	_add_cyl(_visual_root, 0.055, 0.08, 0.6, Vector3(0.0, _top_y + 0.3, -d * 0.02), accent, "LibraryFinial", 10)
	_add_sphere(_visual_root, 0.12, Vector3(0.0, _top_y + 0.64, -d * 0.02), _c("accent"), "LibraryOrb", Vector3.ONE, 0.25, false, 12, 6)
	# 两侧花坛
	for sx: float in [-1.0, 1.0]:
		_add_box(_visual_root, Vector3(0.64, 0.2, 0.34), Vector3(sx * main_w * 0.42, BASE_Y + 0.1, d * 0.45), accent, "LibraryPlanter")
		_add_sphere(_visual_root, 0.2, Vector3(sx * main_w * 0.42, BASE_Y + 0.32, d * 0.45), Color("#7FB68B"), "LibraryShrub", Vector3(1.3, 0.8, 1.0), 0.0, false, 10, 5)
	label_height = _top_y + 1.0


# ------------------------------------------------------------ status decor

func _build_status_decor() -> void:
	match status:
		"active":
			_build_active_decor()
		"waiting":
			_build_waiting_decor()
		"blocked_you":
			_build_blocked_decor()
		"done":
			_build_done_decor()
		"idea":
			_build_idea_decor()
		"paused":
			_build_paused_decor()
		"archived":
			_build_archived_decor()
		_:
			pass


func _is_landmark_kind() -> bool:
	return model != null and model.kind == "landmark"


func _build_active_decor() -> void:
	if _is_landmark_kind():
		var pole_y: float = label_height + 0.15
		_add_cyl(_visual_root, 0.022, 0.03, 1.05, Vector3(float(style.get("width", 2.0)) * 0.28, pole_y + 0.52, 0.0), Color("#54646E"), "ActivePennantPole", 8)
		_add_box(_visual_root, Vector3(0.48, 0.28, 0.04), Vector3(float(style.get("width", 2.0)) * 0.28 + 0.25, pole_y + 0.92, 0.0), StatusMap.color("active"), "ActivePennant")
		label_top_height = maxf(label_top_height, label_height + 1.25)
		return
	var w: float = float(style.get("width", 2.0))
	var d: float = float(style.get("depth", 1.8))
	_build_tower_crane(w, d)
	_build_scaffold(w, d)
	label_height = maxf(label_height, 3.65)


func _build_tower_crane(w: float, d: float) -> void:
	var crane: Node3D = Node3D.new()
	crane.name = "TowerCrane"
	_visual_root.add_child(crane)
	var mast_x: float = w * 0.34
	var mast_z: float = -d * 0.32
	var crane_h: float = maxf(4.6, _top_y + 1.1)
	var yellow: Color = Color("#E5B348")
	var dark: Color = Color("#4A5560")
	var half: float = 0.13
	var base_y: float = 0.1
	# 桁架立柱
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			_add_box(crane, Vector3(0.045, crane_h, 0.045), Vector3(mast_x + sx * half, base_y + crane_h * 0.5, mast_z + sz * half), yellow, "CranePost")
	var frame_count: int = 7
	for i: int in range(frame_count):
		var fy: float = base_y + 0.25 + float(i) * ((crane_h - 0.5) / float(frame_count - 1))
		for sz2: float in [-1.0, 1.0]:
			_add_box(crane, Vector3(half * 2.0 + 0.045, 0.035, 0.035), Vector3(mast_x, fy, mast_z + sz2 * half), yellow, "CraneTieX")
		for sx2: float in [-1.0, 1.0]:
			_add_box(crane, Vector3(0.035, 0.035, half * 2.0 + 0.045), Vector3(mast_x + sx2 * half, fy, mast_z), yellow, "CraneTieZ")
	# 基础与司机室
	_add_box(crane, Vector3(0.52, 0.14, 0.52), Vector3(mast_x, 0.07, mast_z), dark, "CraneFooting")
	_add_box(crane, Vector3(0.38, 0.42, 0.34), Vector3(mast_x + 0.12, base_y + crane_h + 0.05, mast_z), Color("#F7EFDC"), "CraneCab")
	_add_box(crane, Vector3(0.24, 0.16, 0.03), Vector3(mast_x + 0.12, base_y + crane_h + 0.1, mast_z + 0.185), Color("#8EC6DE"), "CraneCabWindow", 0.4, 0.4, true)
	_add_sphere(crane, 0.07, Vector3(mast_x, base_y + crane_h + 0.42, mast_z), Color("#E4572E"), "CraneTopLight", Vector3.ONE, 1.2, true, 8, 4)
	# 回转吊臂
	var jib: Node3D = Node3D.new()
	jib.name = "CraneJib"
	jib.position = Vector3(mast_x, base_y + crane_h + 0.2, mast_z)
	crane.add_child(jib)
	_crane_jib = jib
	_add_box(jib, Vector3(2.55, 0.075, 0.085), Vector3(1.02, 0.0, 0.0), yellow, "CraneJibArm")
	_add_box(jib, Vector3(0.95, 0.065, 0.075), Vector3(-0.42, 0.0, 0.0), yellow, "CraneCounterJib")
	_add_box(jib, Vector3(0.34, 0.3, 0.24), Vector3(-0.72, -0.08, 0.0), dark, "CraneCounterWeight")
	_add_box(jib, Vector3(0.26, 0.12, 0.2), Vector3(0.1, 0.14, 0.0), dark, "CraneSlew")
	# 吊臂斜拉索与吊索
	_add_cyl(jib, 0.012, 0.012, 1.55, Vector3(0.86, 0.5, 0.0), dark, "CraneTieRod", 6, Vector3(0, 0, 56))
	_add_cyl(jib, 0.012, 0.012, 1.1, Vector3(1.95, 0.52, 0.0), dark, "CraneTieRodFront", 6, Vector3(0, 0, 112))
	_add_cyl(jib, 0.014, 0.014, 1.65, Vector3(1.9, -0.82, 0.0), dark, "CraneCable", 6)
	_add_box(jib, Vector3(0.16, 0.16, 0.12), Vector3(1.9, -1.72, 0.0), Color("#D9A43A"), "CraneHook")
	_add_box(jib, Vector3(0.34, 0.16, 0.28), Vector3(-0.98, -0.24, 0.0), Color("#F7EFDC"), "CraneCounterCab")
	# 最高点：吊臂斜拉索顶部（回转中心上方约 1.1）+ 余量。
	label_top_height = maxf(label_top_height, base_y + crane_h + 1.2)


func _build_scaffold(w: float, d: float) -> void:
	var scaffold: Node3D = Node3D.new()
	scaffold.name = "Scaffold"
	_visual_root.add_child(scaffold)
	var wood: Color = Color("#D7B27A")
	var metal: Color = Color("#A9987E")
	var sx: float = w * 0.5 + 0.22
	var z0: float = -d * 0.32
	var z1: float = d * 0.34
	var top_s: float = 2.55
	for zz: float in [z0, z1]:
		_add_cyl(scaffold, 0.03, 0.03, top_s, Vector3(sx, 0.12 + top_s * 0.5, zz), metal, "ScaffoldPole", 6)
	for yy: float in [0.85, 1.65, 2.45]:
		_add_box(scaffold, Vector3(0.055, 0.055, absf(z1 - z0) + 0.16), Vector3(sx, yy, (z0 + z1) * 0.5), wood, "ScaffoldRail")
	for zz2: float in [z0 + 0.25, z1 - 0.25]:
		_add_box(scaffold, Vector3(0.42, 0.05, 0.2), Vector3(sx + 0.18, 1.67, zz2), wood, "ScaffoldPlank")
	_add_box(scaffold, Vector3(0.035, 2.25, 0.035), Vector3(sx + 0.02, 1.35, (z0 + z1) * 0.5), metal, "ScaffoldBrace")
	_add_box(scaffold, Vector3(0.3, 0.045, 0.045), Vector3(sx - 0.08, 2.1, z1 - 0.1), metal, "ScaffoldArm")


func _build_waiting_decor() -> void:
	var w: float = float(style.get("width", 2.0))
	var d: float = float(style.get("depth", 1.8))
	var group: Node3D = Node3D.new()
	group.name = "WaitingFlag"
	_visual_root.add_child(group)
	var px: float = w * 0.5 + 0.18
	var pz: float = d * 0.5 - 0.1
	var pole_h: float = 2.55
	_add_cyl(group, 0.032, 0.042, pole_h, Vector3(px, BASE_Y + pole_h * 0.5, pz), Color("#53616B"), "FlagPole", 8)
	_add_cyl(group, 0.11, 0.13, 0.08, Vector3(px, BASE_Y + 0.04, pz), Color("#D4C7B2"), "FlagBase", 10)
	# 三角旗
	var flag: MeshInstance3D = MeshInstance3D.new()
	flag.mesh = MeshFactory.flag_triangle(0.62, 0.4)
	flag.position = Vector3(px + 0.04, BASE_Y + pole_h - 0.05, pz)
	flag.material_override = MeshFactory.flat_material(Color("#F4C23E"), 0.8, 0.25, false, false, true)
	flag.name = "SignalFlag"
	group.add_child(flag)
	# 呼吸信号灯
	var light: MeshInstance3D = _add_sphere(group, 0.19, Vector3(px, BASE_Y + pole_h + 0.16, pz), Color("#FFCC45"), "WaitingBreathLight", Vector3.ONE, 1.8, true, 14, 7)
	light.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_waiting_light = light
	_add_torus(group, 0.28, 0.36, Vector3(px, BASE_Y + pole_h + 0.16, pz), Color("#FFD45A"), "WaitingHalo", 1.3, true, true, 20)
	# 地面等待环
	_add_torus(group, ring_radius + 0.2, ring_radius + 0.3, Vector3(0.0, 0.14, 0.0), Color("#F3C33C"), "WaitingGroundRing", 0.8, true, true, 28)
	label_height = maxf(label_height, BASE_Y + pole_h + 0.5)
	label_top_height = maxf(label_top_height, BASE_Y + pole_h + 0.62)


func _build_blocked_decor() -> void:
	var w: float = float(style.get("width", 2.0))
	var d: float = float(style.get("depth", 1.8))
	var group: Node3D = Node3D.new()
	group.name = "BlockedBeacon"
	_visual_root.add_child(group)
	var bx: float = w * 0.34
	var bz: float = -d * 0.10
	var beam_h: float = maxf(label_height + 2.2, 7.4)
	var base_y: float = 0.18
	var hot: Color = Color("#FF5A2C")
	# 地面临时底座
	_add_cyl(group, 0.25, 0.34, 0.14, Vector3(bx, 0.13, bz), Color("#FF8A55"), "BeaconBase", 14)
	# 外晕与内芯光柱
	var outer: MeshInstance3D = _add_cyl(group, 0.34, 0.42, beam_h, Vector3(bx, base_y + beam_h * 0.5, bz), Color("#FF6B38", 0.22), "BeaconGlow", 14, Vector3.ZERO, 1.6, true, true)
	outer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var core: MeshInstance3D = _add_cyl(group, 0.12, 0.2, beam_h, Vector3(bx, base_y + beam_h * 0.5, bz), Color("#FF9A64", 0.76), "BeaconColumn", 12, Vector3.ZERO, 2.4, true, true)
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_add_sphere(group, 0.24, Vector3(bx, base_y + beam_h, bz), Color("#FF7A45"), "BeaconTop", Vector3.ONE, 2.2, true, 14, 7)
	_add_torus(group, 0.36, 0.5, Vector3(bx, base_y + beam_h - 0.1, bz), Color("#FFD0A8"), "BeaconTopHalo", 1.6, true, true, 20)
	# 地面脉冲环（动态）与静态柔环
	var ring: MeshInstance3D = _add_torus(group, ring_radius + 0.42, ring_radius + 0.62, Vector3(0.0, 0.15, 0.0), Color("#FF6A38", 0.9), "BeaconPulseRing", 2.0, true, true, 36)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_beacon_ring = ring
	_add_torus(group, ring_radius + 0.14, ring_radius + 0.26, Vector3(0.0, 0.12, 0.0), Color("#FF8A5A", 0.55), "BeaconGroundRing", 1.0, true, true, 36)
	var disc: MeshInstance3D = _add_cyl(group, ring_radius + 0.3, ring_radius + 0.3, 0.012, Vector3(0.0, 0.095, 0.0), Color("#FF7A48", 0.10), "BeaconGroundDisc", 32, Vector3.ZERO, 0.0, true, true)
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	label_height = maxf(label_height + 0.35, 3.7)
	label_top_height = maxf(label_top_height, base_y + beam_h + 0.62)


func _build_done_decor() -> void:
	var w: float = float(style.get("width", 2.0))
	var d: float = float(style.get("depth", 1.8))
	var group: Node3D = Node3D.new()
	group.name = "FestivalFlags"
	_visual_root.add_child(group)
	_flags_node = group
	var line_y: float = _top_y + 0.16
	var line_z: float = d * 0.5 + 0.16
	var span: float = minf(w * 0.86, 5.6)
	var x0: float = -span * 0.5
	# 旗杆
	for sx: float in [-1.0, 1.0]:
		_add_cyl(group, 0.026, 0.03, 1.25, Vector3(sx * span * 0.5, _top_y - 0.45, line_z), Color("#6B5A48"), "FlagPole", 8)
		_add_sphere(group, 0.06, Vector3(sx * span * 0.5, _top_y + 0.22, line_z), Color("#E7B84C"), "FlagPoleFinial", Vector3.ONE, 0.3, false, 8, 4)
	# 旗绳
	_add_cyl(group, 0.012, 0.012, span + 0.1, Vector3(0.0, line_y, line_z), Color("#6B5A48"), "FlagRope", 6, Vector3(0, 0, 90))
	# 彩色三角旗
	var count: int = 8 if w < 3.0 else 13
	for i: int in range(count):
		var fx: float = x0 + (float(i) + 0.5) * (span / float(count))
		var flag: MeshInstance3D = MeshInstance3D.new()
		flag.mesh = MeshFactory.flag_triangle(0.2, 0.28)
		flag.position = Vector3(fx, line_y, line_z + 0.02)
		flag.material_override = MeshFactory.flat_material(Color(DECOR_FLAG_COLORS[i % DECOR_FLAG_COLORS.size()]), 0.82, 0.15, false, false, true)
		flag.name = "Pennant_%02d" % i
		group.add_child(flag)
	# 金色星顶
	if model != null and model.kind == "landmark":
		_add_sphere(group, 0.22, Vector3(0.0, _top_y + 0.2, -d * 0.04), Color("#EABC4F"), "GoldenStarOrb", Vector3(1.0, 1.0, 1.0), 0.4, false, 14, 7)
	else:
		_add_sphere(group, 0.15, Vector3(0.0, _top_y + 0.24, 0.0), Color("#EABC4F"), "GoldenTop", Vector3(1.0, 1.0, 1.0), 0.45, false, 12, 6)
	label_height = maxf(label_height, _top_y + 0.55)


func _build_idea_decor() -> void:
	var w: float = float(style.get("width", 2.0))
	var d: float = float(style.get("depth", 1.8))
	var group: Node3D = Node3D.new()
	group.name = "BlueprintFrame"
	_visual_root.add_child(group)
	var wood: Color = Color("#C89560")
	var wood_dark: Color = Color("#A97845")
	var blue: Color = Color("#5E9ED6")
	# 蓝图地基
	var pad: MeshInstance3D = _add_box(group, Vector3(w + 0.8, 0.04, d + 0.8), Vector3(0.0, 0.125, 0.0), Color("#8DC0EA", 0.55), "BlueprintPad", 0.7, 0.2, true, true)
	pad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_add_box(group, Vector3(w + 0.8, 0.02, 0.035), Vector3(0.0, 0.15, 0.0), Color("#F4FAFF", 0.7), "BlueprintGridA", 0.6, 0.1, true, true)
	_add_box(group, Vector3(0.035, 0.02, d + 0.8), Vector3(0.0, 0.15, 0.0), Color("#F4FAFF", 0.7), "BlueprintGridB", 0.6, 0.1, true, true)
	# 木架四柱与横梁
	var hx: float = w * 0.5 + 0.3
	var hz: float = d * 0.5 + 0.3
	var post_h: float = 0.95
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			_add_box(group, Vector3(0.075, post_h, 0.075), Vector3(sx * hx, 0.14 + post_h * 0.5, sz * hz), wood, "FramePost")
		_add_box(group, Vector3(0.09, 0.09, hz * 2.0 + 0.16), Vector3(sx * hx, 0.14 + post_h, 0.0), wood_dark, "FrameBeamZ")
	for sz2: float in [-1.0, 1.0]:
		_add_box(group, Vector3(hx * 2.0 + 0.16, 0.09, 0.09), Vector3(0.0, 0.14 + post_h, sz2 * hz), wood_dark, "FrameBeamX")
	# 斜撑
	var brace: MeshInstance3D = _add_box(group, Vector3(0.065, 1.25, 0.065), Vector3(hx, 0.14 + post_h * 0.5, hz), wood, "FrameBrace")
	brace.rotation_degrees = Vector3(0.0, 0.0, 24.0)
	var brace2: MeshInstance3D = _add_box(group, Vector3(1.25, 0.065, 0.065), Vector3(0.0, 0.14 + post_h, -hz), wood, "FrameBraceTop")
	brace2.rotation_degrees = Vector3(0.0, 0.0, 0.0)
	# 斜靠的蓝图板
	var board: Node3D = Node3D.new()
	board.name = "BlueprintBoard"
	board.position = Vector3(-hx - 0.25, 0.78, hz - 0.25)
	board.rotation_degrees = Vector3(-10.0, 18.0, 0.0)
	group.add_child(board)
	_add_box(board, Vector3(0.72, 0.56, 0.045), Vector3(0.0, 0.0, 0.0), Color("#FFF7E8"), "BoardBacking")
	_add_box(board, Vector3(0.62, 0.46, 0.04), Vector3(0.0, 0.0, 0.032), blue, "BoardSheet", 0.7, 0.2, true)
	for i: int in range(3):
		_add_box(board, Vector3(0.42 - float(i) * 0.08, 0.025, 0.02), Vector3(-0.03, 0.12 - float(i) * 0.12, 0.056), Color("#F6FBFF"), "BoardLine", 0.6, 0.15, true)
	_add_box(board, Vector3(0.12, 0.12, 0.022), Vector3(-0.2, -0.14, 0.056), Color("#FFE39A"), "BoardNote", 0.6, 0.15, true)
	label_height = maxf(label_height, 3.3)


func _build_paused_decor() -> void:
	var w: float = float(style.get("width", 2.0))
	var d: float = float(style.get("depth", 1.8))
	var group: Node3D = Node3D.new()
	group.name = "PausedLook"
	_visual_root.add_child(group)
	var px: float = w * 0.5 + 0.12
	var pz: float = d * 0.5 + 0.05
	_add_cyl(group, 0.028, 0.036, 1.2, Vector3(px, BASE_Y + 0.6, pz), Color("#6C747D"), "PausedPole", 8)
	_add_box(group, Vector3(0.56, 0.36, 0.04), Vector3(px, BASE_Y + 1.3, pz + 0.03), Color("#8D959E"), "PausedSign")
	_add_box(group, Vector3(0.34, 0.07, 0.05), Vector3(px, BASE_Y + 1.37, pz + 0.055), Color("#D9DDE1"), "PausedSignMarkA")
	_add_box(group, Vector3(0.34, 0.07, 0.05), Vector3(px, BASE_Y + 1.24, pz + 0.055), Color("#D9DDE1"), "PausedSignMarkB")
	label_height = maxf(label_height, 3.4)


func _build_archived_decor() -> void:
	var w: float = float(style.get("width", 2.0))
	var d: float = float(style.get("depth", 1.8))
	var group: Node3D = Node3D.new()
	group.name = "ArchiveCrate"
	_visual_root.add_child(group)
	var cx: float = w * 0.5 - 0.25
	var cz: float = d * 0.5 + 0.36
	_add_box(group, Vector3(0.52, 0.42, 0.48), Vector3(cx, BASE_Y + 0.21, cz), Color("#B7ABBE"), "CrateA")
	_add_box(group, Vector3(0.58, 0.06, 0.54), Vector3(cx, BASE_Y + 0.45, cz), Color("#9A8EA6"), "CrateLidA")
	_add_box(group, Vector3(0.38, 0.3, 0.36), Vector3(cx - 0.08, BASE_Y + 0.62, cz), Color("#C8BFD0"), "CrateB")
	_add_box(group, Vector3(0.24, 0.1, 0.03), Vector3(cx, BASE_Y + 0.22, cz + 0.25), Color("#F4F0F7"), "CrateLabel")
	label_height = maxf(label_height, 3.5)


# ------------------------------------------------------------ selection/dim

func _build_select_ring() -> void:
	if _select_ring != null and is_instance_valid(_select_ring):
		if _select_ring.get_parent() == self:
			remove_child(_select_ring)
		_select_ring.queue_free()
	_select_ring = Node3D.new()
	_select_ring.name = "SelectionRing"
	add_child(_select_ring)
	var rr: float = ring_radius + 0.52
	var ring: MeshInstance3D = MeshInstance3D.new()
	ring.mesh = MeshFactory.torus_mesh(rr, rr + 0.3, 40, 8)
	ring.position = Vector3(0.0, 0.16, 0.0)
	ring.material_override = MeshFactory.flat_material(Color("#42D2FF"), 0.4, 2.6, true, false, false)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.name = "SelectRingTorus"
	_select_ring.add_child(ring)
	var glow: MeshInstance3D = MeshInstance3D.new()
	glow.mesh = MeshFactory.torus_mesh(rr + 0.05, rr + 0.62, 40, 6)
	glow.position = Vector3(0.0, 0.155, 0.0)
	glow.material_override = MeshFactory.flat_material(Color("#7FE2FF", 0.22), 0.4, 1.2, true, true, false)
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	glow.name = "SelectRingGlow"
	_select_ring.add_child(glow)
	var disc: MeshInstance3D = MeshInstance3D.new()
	disc.mesh = MeshFactory.cylinder_mesh(rr, rr, 0.015, 36)
	disc.position = Vector3(0.0, 0.11, 0.0)
	disc.material_override = MeshFactory.flat_material(Color("#8FE6FF", 0.16), 0.4, 0.8, true, true, false)
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	disc.name = "SelectRingDisc"
	_select_ring.add_child(disc)
	_select_ring.visible = selected and not dimmed


func set_selected(value: bool) -> void:
	selected = value
	if _select_ring != null:
		_select_ring.visible = selected and not dimmed


func set_dimmed(value: bool) -> void:
	dimmed = value
	if _visual_root != null:
		_apply_overlay(_visual_root, value)
	if _select_ring != null:
		_select_ring.visible = selected and not dimmed


func _apply_overlay(node: Node, on: bool) -> void:
	if node == null:
		return
	if node is GeometryInstance3D:
		var gi: GeometryInstance3D = node as GeometryInstance3D
		if on:
			if _dim_overlay == null:
				_dim_overlay = MeshFactory.flat_material(Color(0.78, 0.80, 0.83, 0.72), 1.0, 0.0, true, true, true)
			gi.material_overlay = _dim_overlay
		else:
			gi.material_overlay = null
	for child: Node in node.get_children():
		_apply_overlay(child, on)


func is_paused_look() -> bool:
	return status == "paused"


func has_node_named(node_name: String) -> bool:
	return find_child(node_name, true, false) != null


func get_status_decor_summary() -> Dictionary:
	return {
		"status": status,
		"crane_visible": _crane_jib != null,
		"waiting_visible": _waiting_light != null,
		"beacon_visible": _beacon_ring != null,
		"flags_visible": _flags_node != null,
		"blueprint_visible": has_node_named("BlueprintFrame"),
		"paused_look": status == "paused",
		"dimmed": dimmed,
		"selected": selected,
		"label_height": label_height,
	}
