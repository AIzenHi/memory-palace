class_name CityBuilder
extends Node3D

## 程序化城市沙盘场景：暖米白地面、行政区底板与区名牌、16 向 bitmask 道路、
## 斑马线/车道线、路灯、圆冠树、中央市民广场/喷泉/纪念碑、水景公园。
## 全部低多边形基础网格，不含经营模拟。

const LAMP_POSITIONS: Array[Vector2] = [
	Vector2(-45.2, -8.0), Vector2(-45.2, 8.0), Vector2(-39.0, -8.0), Vector2(-39.0, 8.0),
	Vector2(-25.0, -8.0), Vector2(-25.0, 8.0), Vector2(-18.5, -8.0), Vector2(-18.5, 8.0),
	Vector2(-8.0, 20.0), Vector2(8.0, 20.0), Vector2(-8.0, 26.0), Vector2(8.0, 26.0),
	Vector2(-8.0, 36.0), Vector2(8.0, 36.0), Vector2(-8.0, 42.0), Vector2(8.0, 42.0),
	Vector2(24.0, 20.0), Vector2(38.0, 20.0), Vector2(24.0, 26.0), Vector2(38.0, 26.0),
	Vector2(24.0, 36.0), Vector2(38.0, 36.0), Vector2(24.0, 42.0), Vector2(38.0, 42.0),
]

var road_masks: Dictionary = {}
var road_tile_counts: Dictionary = {}
var district_signs: Array[Label3D] = []
var tree_positions: Array[Vector3] = []
var _env: WorldEnvironment = null
var _sun: DirectionalLight3D = null
var _rng: RandomNumberGenerator = null


func build() -> void:
	_rng = RandomNumberGenerator.new()
	_rng.seed = 20261231
	_build_environment()
	_build_ground_and_plates()
	_build_roads()
	_build_plaza()
	_build_parks_and_trees()
	_build_lamps()
	_build_district_signs()


func get_road_mask(gx: int, gz: int) -> int:
	return int(road_masks.get(Vector2i(gx, gz), 0))


func road_cell_count() -> int:
	return road_masks.size()


func total_tree_count() -> int:
	return tree_positions.size()


# ------------------------------------------------------------- environment

func _build_environment() -> void:
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky: Sky = Sky.new()
	var sky_mat: ProceduralSkyMaterial = ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("#8FC3E8")
	sky_mat.sky_horizon_color = Color("#EEF5FB")
	sky_mat.sky_curve = 0.12
	sky_mat.ground_horizon_color = Color("#F3ECDF")
	sky_mat.ground_bottom_color = Color("#E6DCCB")
	sky_mat.sun_angle_max = 10.0
	sky_mat.sun_curve = 0.08
	sky.sky_material = sky_mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#F3F6FC")
	env.ambient_light_energy = 0.46
	env.ambient_light_sky_contribution = 0.0
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.tonemap_exposure = 1.0
	env.glow_enabled = false
	env.ssao_enabled = false
	env.ssr_enabled = false
	env.sdfgi_enabled = false
	env.volumetric_fog_enabled = false
	env.fog_enabled = false
	env.adjustment_enabled = true
	env.adjustment_brightness = 1.0
	env.adjustment_contrast = 1.02
	env.adjustment_saturation = 1.04
	_env = WorldEnvironment.new()
	_env.name = "WorldEnvironment"
	_env.environment = env
	add_child(_env)
	_sun = DirectionalLight3D.new()
	_sun.name = "SunLight"
	_sun.rotation_degrees = Vector3(-52.0, -34.0, 0.0)
	_sun.light_color = Color("#FFF3DE")
	_sun.light_energy = 0.74
	_sun.light_specular = 0.35
	_sun.shadow_enabled = true
	_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	_sun.directional_shadow_max_distance = 135.0
	_sun.directional_shadow_fade_start = 0.85
	_sun.shadow_bias = 0.08
	_sun.shadow_normal_bias = 1.4
	_sun.shadow_blur = 1.1
	add_child(_sun)


func _build_ground_and_plates() -> void:
	# 微缩沙盘底座与外圈
	_add_box(self, "DioramaBase", Vector3(132.0, 0.26, 132.0), Vector3(0.0, -0.62, 0.0), Color("#DED4C2"))
	_add_box(self, "Ground", Vector3(118.0, 0.42, 118.0), Vector3(0.0, -0.29, 0.0), Color("#F1EADC"))
	_add_box(self, "GroundTop", Vector3(104.0, 0.10, 104.0), Vector3(0.0, -0.10, 0.0), Color("#F5EFE3"))
	# 行政区色块底板 + 白色细边框
	for district_id: String in CityConfig.DISTRICT_ORDER:
		var r: Rect2 = CityConfig.district_plate_rect(district_id)
		var cx: float = r.position.x + r.size.x * 0.5
		var cz: float = r.position.y + r.size.y * 0.5
		var base_color: Color = CityConfig.district_ground(district_id)
		_add_box(self, "Plate_" + district_id, Vector3(r.size.x - 0.12, 0.06, r.size.y - 0.12), Vector3(cx, -0.03, cz), base_color)
		var trim_color: Color = Color("#FFFCF5")
		var inset: float = 0.42
		var px0: float = r.position.x + inset
		var px1: float = r.position.x + r.size.x - inset
		var pz0: float = r.position.y + inset
		var pz1: float = r.position.y + r.size.y - inset
		_add_box(self, "PlateBorder_" + district_id, Vector3(px1 - px0, 0.02, 0.14), Vector3(cx, 0.012, pz0), trim_color)
		_add_box(self, "PlateBorder_" + district_id, Vector3(px1 - px0, 0.02, 0.14), Vector3(cx, 0.012, pz1), trim_color)
		_add_box(self, "PlateBorder_" + district_id, Vector3(0.14, 0.02, pz1 - pz0), Vector3(px0, 0.012, cz), trim_color)
		_add_box(self, "PlateBorder_" + district_id, Vector3(0.14, 0.02, pz1 - pz0), Vector3(px1, 0.012, cz), trim_color)
		# 区色小角标
		var accent: Color = CityConfig.district_accent(district_id)
		for sx: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				_add_box(self, "PlateCorner_" + district_id, Vector3(0.5, 0.025, 0.5), Vector3(cx + sx * (r.size.x * 0.5 - 0.62), 0.016, cz + sz * (r.size.y * 0.5 - 0.62)), accent)


func _build_roads() -> void:
	road_masks.clear()
	road_tile_counts.clear()
	var cells: Array[Vector2i] = CityConfig.road_cells()
	var base_xforms: Array[Transform3D] = []
	var asphalt_xforms: Array[Transform3D] = []
	var mark_xforms: Array[Transform3D] = []
	for cell: Vector2i in cells:
		var mask: int = CityConfig.road_neighbor_mask(cell.x, cell.y)
		road_masks[cell] = mask
		var tile_type: String = CityConfig.road_tile_type(mask)
		road_tile_counts[tile_type] = int(road_tile_counts.get(tile_type, 0)) + 1
		var center: Vector3 = CityConfig.grid_to_world(cell)
		base_xforms.append(Transform3D(Basis.IDENTITY.scaled(Vector3(2.38, 0.08, 2.38)), Vector3(center.x, 0.04, center.z)))
		asphalt_xforms.append(Transform3D(Basis.IDENTITY.scaled(Vector3(2.20, 0.075, 2.20)), Vector3(center.x, 0.092, center.z)))
		_append_road_markings(mark_xforms, center, cell, mask)
	_add_multimesh_boxes(self, "RoadSidewalk", Color("#DDD5C7"), base_xforms)
	_add_multimesh_boxes(self, "RoadAsphalt", Color("#596774"), asphalt_xforms, 0.95)
	_add_multimesh_boxes(self, "RoadMarkings", Color("#FFF7E6"), mark_xforms, 0.85)


func _append_road_markings(out: Array[Transform3D], center: Vector3, cell: Vector2i, mask: int) -> void:
	var y_off: float = 0.137
	var n: bool = (mask & 1) != 0
	var e: bool = (mask & 2) != 0
	var s: bool = (mask & 4) != 0
	var w: bool = (mask & 8) != 0
	var degree: int = (1 if n else 0) + (1 if e else 0) + (1 if s else 0) + (1 if w else 0)
	var is_cross: bool = mask == 15
	var is_tee: bool = degree == 3
	var is_corner: bool = degree == 2 and not (mask == 5 or mask == 10)
	# 十字/丁字路口：每个接入方向画斑马线。
	if is_cross or is_tee:
		if n:
			_append_zebra(out, center + Vector3(0.0, 0.0, -0.84), true, y_off)
		if s:
			_append_zebra(out, center + Vector3(0.0, 0.0, 0.84), true, y_off)
		if e:
			_append_zebra(out, center + Vector3(0.84, 0.0, 0.0), false, y_off)
		if w:
			_append_zebra(out, center + Vector3(-0.84, 0.0, 0.0), false, y_off)
		return
	# 直路：中心虚线；转角/端点：从中心向外画短虚线，中心保持干净。
	if mask == 5 or mask == 10:
		out.append(Transform3D(Basis.IDENTITY.scaled(Vector3(0.075, 0.018, 0.38)), Vector3(center.x, y_off, center.z - 0.42)))
		out.append(Transform3D(Basis.IDENTITY.scaled(Vector3(0.075, 0.018, 0.38)), Vector3(center.x, y_off, center.z + 0.42)))
		return
	if is_corner:
		if n:
			out.append(Transform3D(Basis.IDENTITY.scaled(Vector3(0.075, 0.018, 0.3)), Vector3(center.x, y_off, center.z - 0.52)))
		if s:
			out.append(Transform3D(Basis.IDENTITY.scaled(Vector3(0.075, 0.018, 0.3)), Vector3(center.x, y_off, center.z + 0.52)))
		if e:
			out.append(Transform3D(Basis.IDENTITY.scaled(Vector3(0.3, 0.018, 0.075)), Vector3(center.x + 0.52, y_off, center.z)))
		if w:
			out.append(Transform3D(Basis.IDENTITY.scaled(Vector3(0.3, 0.018, 0.075)), Vector3(center.x - 0.52, y_off, center.z)))
		return
	# 端点与孤立块
	if n:
		out.append(Transform3D(Basis.IDENTITY.scaled(Vector3(0.075, 0.018, 0.32)), Vector3(center.x, y_off, center.z - 0.42)))
	if s:
		out.append(Transform3D(Basis.IDENTITY.scaled(Vector3(0.075, 0.018, 0.32)), Vector3(center.x, y_off, center.z + 0.42)))
	if e:
		out.append(Transform3D(Basis.IDENTITY.scaled(Vector3(0.32, 0.018, 0.075)), Vector3(center.x + 0.42, y_off, center.z)))
	if w:
		out.append(Transform3D(Basis.IDENTITY.scaled(Vector3(0.32, 0.018, 0.075)), Vector3(center.x - 0.42, y_off, center.z)))


func _append_zebra(out: Array[Transform3D], arm_center: Vector3, vertical_road: bool, y_off: float) -> void:
	# 斑马线：条纹沿行车方向拉长，横跨路面宽度排 5 条。
	for i: int in range(5):
		var lateral: float = -0.76 + float(i) * 0.38
		if vertical_road:
			out.append(Transform3D(Basis.IDENTITY.scaled(Vector3(0.16, 0.018, 0.5)), Vector3(arm_center.x + lateral, y_off, arm_center.z)))
		else:
			out.append(Transform3D(Basis.IDENTITY.scaled(Vector3(0.5, 0.018, 0.16)), Vector3(arm_center.x, y_off, arm_center.z + lateral)))


func _add_multimesh_boxes(parent: Node3D, node_name: String, color: Color, xforms: Array[Transform3D], roughness: float = 0.9) -> void:
	if xforms.is_empty():
		return
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = MeshFactory.box_mesh(Vector3.ONE)
	mm.instance_count = xforms.size()
	for i: int in range(xforms.size()):
		mm.set_instance_transform(i, xforms[i])
	var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	mmi.name = node_name
	mmi.multimesh = mm
	mmi.material_override = MeshFactory.flat_material(color, roughness)
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mmi)


# ---------------------------------------------------------------- primitives

func _add_box(parent: Node3D, node_name: String, size: Vector3, pos: Vector3, color: Color, roughness: float = 0.9, emission: float = 0.0, unshaded: bool = false, transparent: bool = false) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = MeshFactory.box_mesh(size)
	mi.position = pos
	mi.material_override = MeshFactory.flat_material(color, roughness, emission, unshaded, transparent)
	parent.add_child(mi)
	return mi


func _add_cyl(parent: Node3D, node_name: String, top_r: float, bottom_r: float, height: float, pos: Vector3, color: Color, rot_deg: Vector3 = Vector3.ZERO, emission: float = 0.0, unshaded: bool = false, transparent: bool = false, segments: int = 16) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = MeshFactory.cylinder_mesh(top_r, bottom_r, height, segments)
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.material_override = MeshFactory.flat_material(color, 0.8, emission, unshaded, transparent)
	parent.add_child(mi)
	return mi


func _add_sphere(parent: Node3D, node_name: String, radius: float, pos: Vector3, color: Color, scale: Vector3 = Vector3.ONE, emission: float = 0.0, unshaded: bool = false, segments: int = 12, rings: int = 6) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = MeshFactory.sphere_mesh(radius, segments, rings)
	mi.position = pos
	mi.scale = scale
	mi.material_override = MeshFactory.flat_material(color, 0.82, emission, unshaded)
	parent.add_child(mi)
	return mi


func _add_torus(parent: Node3D, node_name: String, inner_r: float, outer_r: float, pos: Vector3, color: Color, emission: float = 0.0, unshaded: bool = false, transparent: bool = false, rings: int = 40) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = MeshFactory.torus_mesh(inner_r, outer_r, rings, 8)
	mi.position = pos
	mi.material_override = MeshFactory.flat_material(color, 0.8, emission, unshaded, transparent)
	parent.add_child(mi)
	return mi


# --------------------------------------------------------------------- plaza

func _build_plaza() -> void:
	var plaza: Node3D = Node3D.new()
	plaza.name = "CentralPlaza"
	add_child(plaza)
	var cx: float = CityConfig.PLAZA_CENTER.x
	var cz: float = CityConfig.PLAZA_CENTER.y
	# 圆形石材铺装 + 同心环带
	_add_cyl(plaza, "PlazaOuterRing", 6.45, 6.45, 0.08, Vector3(cx, 0.035, cz), Color("#D8CDB9"), Vector3.ZERO, 0.0, false, false, 48).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_add_cyl(plaza, "PlazaPaving", 6.12, 6.12, 0.085, Vector3(cx, 0.048, cz), Color("#F0E7D8"), Vector3.ZERO, 0.0, false, false, 48).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_add_torus(plaza, "PlazaRingA", 5.5, 5.7, Vector3(cx, 0.092, cz), Color("#D6C8B1"))
	_add_torus(plaza, "PlazaRingB", 2.25, 2.4, Vector3(cx, 0.092, cz), Color("#D6C8B1"))
	_add_torus(plaza, "PlazaRingC", 4.05, 4.15, Vector3(cx, 0.092, cz), Color("#E5DAC8"))
	# 放射铺装线
	for i: int in range(8):
		var ang: float = TAU * float(i) / 8.0
		var mid_r: float = 3.95
		var mi: MeshInstance3D = _add_box(plaza, "PlazaSpoke", Vector3(0.08, 0.018, 2.8), Vector3(cx + sin(ang) * mid_r, 0.096, cz + cos(ang) * mid_r), Color("#DED2BF"))
		mi.rotation_degrees = Vector3(0.0, rad_to_deg(ang), 0.0)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# 喷泉
	var fountain: Node3D = Node3D.new()
	fountain.name = "PlazaFountain"
	plaza.add_child(fountain)
	_add_cyl(fountain, "FountainRim", 1.72, 1.82, 0.36, Vector3(cx, 0.23, cz), Color("#D9CEBB"), Vector3.ZERO, 0.0, false, false, 32)
	_add_cyl(fountain, "FountainWater", 1.46, 1.46, 0.07, Vector3(cx, 0.43, cz), Color("#87C9E8"), Vector3.ZERO, 0.22, false, false, 32).material_override = MeshFactory.flat_material(Color("#87C9E8"), 0.18, 0.18, false, false, false)
	_add_cyl(fountain, "FountainPedestal", 0.3, 0.42, 0.62, Vector3(cx, 0.66, cz), Color("#EFE5D4"), Vector3.ZERO, 0.0, false, false, 18)
	_add_cyl(fountain, "FountainBowl", 0.86, 0.3, 0.2, Vector3(cx, 1.04, cz), Color("#F4ECDD"), Vector3.ZERO, 0.0, false, false, 24)
	_add_cyl(fountain, "FountainBowlWater", 0.72, 0.72, 0.05, Vector3(cx, 1.15, cz), Color("#9AD6F0"), Vector3.ZERO, 0.25, false, false, 24)
	_add_sphere(fountain, "FountainOrb", 0.18, Vector3(cx, 1.42, cz), Color("#D9AE52"), Vector3.ONE, 0.3, false, 14, 7)
	_add_cyl(fountain, "FountainJet", 0.045, 0.09, 0.72, Vector3(cx, 1.65, cz), Color("#B4E2F6", 0.78), Vector3.ZERO, 0.6, true, true, 10)
	for i: int in range(6):
		var ang2: float = TAU * float(i) / 6.0
		var jet: MeshInstance3D = _add_cyl(fountain, "FountainSpray", 0.025, 0.06, 0.5, Vector3(cx + sin(ang2) * 0.72, 1.34, cz + cos(ang2) * 0.72), Color("#BEE8F8", 0.72), Vector3(rad_to_deg(ang2) * 0.0, 0.0, 0.0), 0.5, true, true, 8)
		jet.rotation_degrees = Vector3(cos(ang2) * 28.0, 0.0, -sin(ang2) * 28.0)
	# 广场纪念碑（西南侧）
	var mon: Node3D = Node3D.new()
	mon.name = "PlazaMonument"
	plaza.add_child(mon)
	var mx: float = -4.25
	var mz: float = 4.45
	_add_box(mon, "MonumentBase", Vector3(1.2, 0.24, 1.2), Vector3(mx, 0.18, mz), Color("#D8CDBB"))
	_add_box(mon, "MonumentStep", Vector3(0.92, 0.2, 0.92), Vector3(mx, 0.4, mz), Color("#E7DDCD"))
	_add_box(mon, "MonumentPillar", Vector3(0.5, 1.7, 0.5), Vector3(mx, 1.35, mz), Color("#EFE7DA"))
	_add_box(mon, "MonumentPillarCap", Vector3(0.62, 0.14, 0.62), Vector3(mx, 2.25, mz), Color("#D9CEBB"))
	var obelisk: MeshInstance3D = MeshInstance3D.new()
	obelisk.name = "MonumentObelisk"
	obelisk.mesh = MeshFactory.pyramid_roof(0.5, 0.95, 0.5)
	obelisk.position = Vector3(mx, 2.32, mz)
	obelisk.material_override = MeshFactory.flat_material(Color("#EFE7DA"), 0.82, 0.0, false, false, true)
	mon.add_child(obelisk)
	_add_sphere(mon, "MonumentStar", 0.13, Vector3(mx, 3.36, mz), Color("#DDB252"), Vector3.ONE, 0.35, false, 14, 7)
	_add_box(mon, "MonumentPlaque", Vector3(0.42, 0.3, 0.04), Vector3(mx, 1.42, mz + 0.27), Color("#C49A52"))
	# 广场长椅与花坛
	var bench_positions: Array[Vector2] = [Vector2(-2.9, 5.3), Vector2(2.9, 5.3), Vector2(5.45, -0.2), Vector2(-5.45, -0.2)]
	for bp: Vector2 in bench_positions:
		var bench: Node3D = Node3D.new()
		bench.name = "PlazaBench"
		bench.position = Vector3(cx + bp.x, 0.1, cz + bp.y)
		bench.rotation_degrees = Vector3(0.0, rad_to_deg(atan2(bp.x, bp.y)), 0.0)
		plaza.add_child(bench)
		_add_box(bench, "BenchSeat", Vector3(0.86, 0.08, 0.32), Vector3(0.0, 0.24, 0.0), Color("#D7B489"))
		_add_box(bench, "BenchBack", Vector3(0.86, 0.28, 0.07), Vector3(0.0, 0.42, -0.17), Color("#C49B6C"))
		for sx: float in [-1.0, 1.0]:
			_add_box(bench, "BenchLeg", Vector3(0.08, 0.26, 0.34), Vector3(sx * 0.34, 0.11, 0.0), Color("#6C6258"))
	# 花坛灌木
	for i: int in range(8):
		var ang3: float = TAU * float(i) / 8.0 + 0.18
		var fx: float = cx + sin(ang3) * 5.55
		var fz: float = cz + cos(ang3) * 5.55
		_add_cyl(plaza, "PlazaPlanter", 0.3, 0.34, 0.24, Vector3(fx, 0.19, fz), Color("#D9C9B0"), Vector3.ZERO, 0.0, false, false, 12)
		_add_sphere(plaza, "PlazaPlanterShrub", 0.3, Vector3(fx, 0.42, fz), Color("#7DB58A") if i % 2 == 0 else Color("#93C59A"), Vector3(1.0, 0.75, 1.0), 0.0, false, 10, 5)


# ------------------------------------------------------------ parks & trees

func _build_parks_and_trees() -> void:
	tree_positions.clear()
	_build_study_park()
	_build_content_park()
	_build_plaza_greens()
	_build_outer_trees()
	_build_tree_multimeshes()


func _build_study_park() -> void:
	var park: Node3D = Node3D.new()
	park.name = "StudyWaterPark"
	add_child(park)
	# 水景池塘（椭圆）
	var pond_c: Vector3 = Vector3(-41.0, 0.0, 41.0)
	_add_cyl(park, "PondRim", 2.62, 2.72, 0.12, Vector3(pond_c.x, 0.05, pond_c.z), Color("#E3D7C2"), Vector3.ZERO, 0.0, false, false, 32)
	var pond: MeshInstance3D = _add_cyl(park, "PondWater", 1.0, 1.0, 0.07, Vector3(pond_c.x, 0.12, pond_c.z), Color("#83C6E5"), Vector3.ZERO, 0.22, false, false, 36)
	pond.scale = Vector3(2.25, 1.0, 1.7)
	pond.material_override = MeshFactory.flat_material(Color("#83C6E5"), 0.16, 0.2, false, false, false)
	_add_torus(park, "PondRippleA", 1.05, 1.15, Vector3(pond_c.x, 0.16, pond_c.z), Color("#C9EBF7"), 0.25, false, false, 32).scale = Vector3(1.7, 1.0, 1.25)
	_add_torus(park, "PondRippleB", 0.42, 0.5, Vector3(pond_c.x - 0.65, 0.16, pond_c.z + 0.35), Color("#D5F0FA"), 0.25, false, false, 24).scale = Vector3(1.25, 1.0, 1.0)
	# 睡莲 / 荷叶
	for i: int in range(4):
		var lx: float = pond_c.x - 2.6 + float(i) * 1.7
		var lz: float = pond_c.z + 0.9 * sin(float(i) * 1.7)
		_add_cyl(park, "LilyPad", 0.2, 0.2, 0.025, Vector3(lx, 0.165, lz), Color("#82BC8A"), Vector3.ZERO, 0.0, false, false, 10)
	# 石桥/汀步
	for i: int in range(4):
		_add_box(park, "ParkStep", Vector3(0.72, 0.08, 0.42), Vector3(-36.1 - float(i) * 0.55, 0.045, 39.8 - float(i) * 0.42), Color("#EEE4D2"))
	# 小凉亭
	var pav: Node3D = Node3D.new()
	pav.name = "StudyPavilion"
	pav.position = Vector3(-36.0, 0.0, 43.9)
	park.add_child(pav)
	_add_cyl(pav, "PavilionBase", 1.0, 1.05, 0.12, Vector3.ZERO + Vector3(0, 0.06, 0), Color("#E1D4BD"), Vector3.ZERO, 0.0, false, false, 16)
	for i: int in range(4):
		var ang: float = PI * 0.25 + PI * 0.5 * float(i)
		_add_cyl(pav, "PavilionPost", 0.05, 0.06, 1.25, Vector3(sin(ang) * 0.72, 0.72, cos(ang) * 0.72), Color("#B58458"), Vector3.ZERO, 0.0, false, false, 8)
	_add_roof_pyramid_node(pav, 2.0, 2.0, 0.8, Vector3(0.0, 1.34, 0.0), Color("#5B9285"))
	_add_sphere(pav, "PavilionFinial", 0.08, Vector3(0.0, 2.18, 0.0), Color("#DDB252"), Vector3.ONE, 0.3, false, 10, 5)
	# 长椅
	_add_box(park, "ParkBenchSeat", Vector3(0.95, 0.08, 0.34), Vector3(-36.9, 0.25, 43.0), Color("#D7B489"))
	_add_box(park, "ParkBenchBack", Vector3(0.95, 0.28, 0.07), Vector3(-36.9, 0.43, 42.82), Color("#C49B6C"))
	for sx: float in [-1.0, 1.0]:
		_add_box(park, "ParkBenchLeg", Vector3(0.08, 0.26, 0.36), Vector3(-36.9 + sx * 0.36, 0.12, 43.0), Color("#6C6258"))
	# 树
	var spots: Array[Vector2] = [
		Vector2(-46.2, 36.0), Vector2(-44.2, 35.2), Vector2(-45.8, 39.2), Vector2(-43.2, 44.4),
		Vector2(-38.4, 35.6), Vector2(-35.0, 36.3), Vector2(-46.4, 44.6), Vector2(-34.4, 46.2),
		Vector2(-38.8, 46.5), Vector2(-32.0, 37.0), Vector2(-30.0, 40.2), Vector2(-27.0, 35.4),
		Vector2(-24.2, 37.8), Vector2(-21.0, 35.2), Vector2(-18.8, 39.0), Vector2(-29.0, 44.2),
		Vector2(-26.2, 46.3), Vector2(-22.8, 46.0), Vector2(-33.0, 44.8), Vector2(-16.2, 44.0),
	]
	for s: Vector2 in spots:
		tree_positions.append(Vector3(s.x, 0.08, s.y))


func _build_content_park() -> void:
	var park: Node3D = Node3D.new()
	park.name = "ContentGarden"
	add_child(park)
	var pond_c: Vector3 = Vector3(44.4, 0.0, 44.8)
	_add_cyl(park, "GardenPondRim", 1.95, 2.05, 0.12, Vector3(pond_c.x, 0.05, pond_c.z), Color("#E5D8C7"), Vector3.ZERO, 0.0, false, false, 32)
	var pond: MeshInstance3D = _add_cyl(park, "GardenPondWater", 1.0, 1.0, 0.07, Vector3(pond_c.x, 0.12, pond_c.z), Color("#8CCBE8"), Vector3.ZERO, 0.22, false, false, 32)
	pond.scale = Vector3(1.75, 1.0, 1.32)
	pond.material_override = MeshFactory.flat_material(Color("#8CCBE8"), 0.16, 0.2, false, false, false)
	_add_torus(park, "GardenRipple", 0.8, 0.9, Vector3(pond_c.x, 0.16, pond_c.z), Color("#CDEDF9"), 0.25, false, false, 28).scale = Vector3(1.32, 1.0, 1.0)
	# 彩色花圃
	var bed_cols: Array[String] = ["#F0A48F", "#F2CE72", "#9CC9B3", "#D9B2D2", "#F3B98D"]
	for i: int in range(5):
		var bx: float = 34.3 + float(i) * 1.2
		var bz: float = 35.1 + (0.4 if i % 2 == 1 else 0.0)
		_add_box(park, "FlowerBedRim", Vector3(0.86, 0.12, 0.86), Vector3(bx, 0.06, bz), Color("#E8D9C1"))
		_add_sphere(park, "FlowerBed", 0.36, Vector3(bx, 0.24, bz), Color(bed_cols[i % bed_cols.size()]), Vector3(1.0, 0.55, 1.0), 0.0, false, 10, 5)
	# 小路
	for i: int in range(5):
		_add_box(park, "GardenPath", Vector3(0.64, 0.05, 0.5), Vector3(35.0 + float(i) * 0.62, 0.04, 39.0 - float(i) * 0.64), Color("#F1E7D6"))
	# 小木牌
	_add_cyl(park, "GardenSignPost", 0.04, 0.05, 0.95, Vector3(41.8, 0.5, 38.2), Color("#8B6B4E"), Vector3.ZERO, 0.0, false, false, 8)
	_add_box(park, "GardenSignBoard", Vector3(0.8, 0.42, 0.06), Vector3(41.8, 1.0, 38.2), Color("#F6E8D5"))
	_add_box(park, "GardenSignLine", Vector3(0.54, 0.06, 0.03), Vector3(41.8, 1.07, 38.24), Color("#D07F78"))
	_add_box(park, "GardenSignLine2", Vector3(0.4, 0.06, 0.03), Vector3(41.72, 0.93, 38.24), Color("#7FA99D"))
	var spots: Array[Vector2] = [
		Vector2(35.0, 37.4), Vector2(37.6, 38.6), Vector2(47.6, 35.2), Vector2(48.0, 40.6),
		Vector2(38.6, 47.4), Vector2(41.4, 46.6), Vector2(47.2, 47.8), Vector2(35.4, 46.0),
		Vector2(39.4, 35.6), Vector2(46.0, 46.2),
	]
	for s: Vector2 in spots:
		tree_positions.append(Vector3(s.x, 0.08, s.y))


func _build_plaza_greens() -> void:
	var cx: float = CityConfig.PLAZA_CENTER.x
	var cz: float = CityConfig.PLAZA_CENTER.y
	for i: int in range(6):
		var ang: float = TAU * float(i) / 6.0 + 0.52
		var r: float = 7.35
		var tx: float = cx + sin(ang) * r
		var tz: float = cz + cos(ang) * r
		# 只落在市政片区内，避开地标占位
		var gx: int = int(round(tx / CityConfig.CELL_SIZE + CityConfig.CITY_CENTER_CELL))
		var gz: int = int(round(tz / CityConfig.CELL_SIZE + CityConfig.CITY_CENTER_CELL))
		if CityConfig.is_static_reserved(gx, gz):
			continue
		tree_positions.append(Vector3(tx, 0.08, tz))


func _build_outer_trees() -> void:
	var outer: Array[Vector2] = [
		Vector2(-54.0, -42.0), Vector2(-55.0, -20.0), Vector2(-53.6, 4.0), Vector2(-55.0, 26.0), Vector2(-54.0, 45.0),
		Vector2(-42.0, 53.8), Vector2(-20.0, 55.0), Vector2(2.0, 54.0), Vector2(24.0, 55.0), Vector2(44.0, 54.0),
		Vector2(54.4, 38.0), Vector2(55.0, 16.0), Vector2(54.2, -6.0), Vector2(55.0, -28.0), Vector2(54.0, -46.0),
		Vector2(40.0, -54.0), Vector2(18.0, -55.0), Vector2(-4.0, -54.4), Vector2(-26.0, -55.0), Vector2(-46.0, -54.0),
	]
	for s: Vector2 in outer:
		tree_positions.append(Vector3(s.x, -0.02, s.y))


func _build_tree_multimeshes() -> void:
	if tree_positions.is_empty():
		return
	var trunks: Array[Transform3D] = []
	var canopy_a: Array[Transform3D] = []
	var canopy_b: Array[Transform3D] = []
	var conifers: Array[Transform3D] = []
	for i: int in range(tree_positions.size()):
		var p: Vector3 = tree_positions[i]
		var scale_f: float = 0.82 + _rng.randf() * 0.42
		var trunk_h: float = 0.68 * scale_f
		trunks.append(Transform3D(Basis.IDENTITY, Vector3(p.x, p.y + trunk_h * 0.5, p.z)).scaled_local(Vector3(1.0, scale_f, 1.0)))
		if i % 6 == 5:
			# 少量锥形针叶树增加轮廓变化
			conifers.append(Transform3D(Basis.IDENTITY.scaled(Vector3(0.82, 1.05, 0.82) * scale_f), Vector3(p.x, p.y + trunk_h + 0.58 * scale_f, p.z)))
		else:
			var crown_pos: Vector3 = Vector3(p.x, p.y + trunk_h + 0.46 * scale_f, p.z)
			var s: float = scale_f * (0.95 + _rng.randf() * 0.22)
			var xf: Transform3D = Transform3D(Basis.IDENTITY.scaled(Vector3(s, s * 0.88, s)), crown_pos)
			if i % 2 == 0:
				canopy_a.append(xf)
			else:
				canopy_b.append(xf)
	_add_multimesh_mesh(self, "TreeTrunks", MeshFactory.cylinder_mesh(0.075, 0.115, 1.0, 7), Color("#92725A"), trunks)
	_add_multimesh_mesh(self, "TreeCanopyA", MeshFactory.sphere_mesh(0.62, 10, 5), Color("#70A983"), canopy_a)
	_add_multimesh_mesh(self, "TreeCanopyB", MeshFactory.sphere_mesh(0.6, 10, 5), Color("#91C398"), canopy_b)
	_add_multimesh_mesh(self, "TreeConifers", MeshFactory.cone_mesh(0.46, 1.25, 9), Color("#5E9880"), conifers)


func _add_multimesh_mesh(parent: Node3D, node_name: String, mesh: Mesh, color: Color, xforms: Array[Transform3D]) -> MultiMeshInstance3D:
	if xforms.is_empty():
		return null
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	for i: int in range(xforms.size()):
		mm.set_instance_transform(i, xforms[i])
	var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	mmi.name = node_name
	mmi.multimesh = mm
	mmi.material_override = MeshFactory.flat_material(color, 0.88)
	parent.add_child(mmi)
	return mmi


func _add_roof_pyramid_node(parent: Node3D, width: float, depth: float, height: float, pos: Vector3, color: Color) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = "PavilionRoof"
	mi.mesh = MeshFactory.pyramid_roof(width, height, depth)
	mi.position = pos
	mi.material_override = MeshFactory.flat_material(color, 0.84, 0.0, false, false, true)
	parent.add_child(mi)
	return mi


# ---------------------------------------------------------------------- lamps

func _build_lamps() -> void:
	if LAMP_POSITIONS.is_empty():
		return
	var poles: Array[Transform3D] = []
	var lamps: Array[Transform3D] = []
	for p: Vector2 in LAMP_POSITIONS:
		poles.append(Transform3D(Basis.IDENTITY, Vector3(p.x, 0.82, p.y)))
		lamps.append(Transform3D(Basis.IDENTITY, Vector3(p.x, 1.62, p.y)))
	_add_multimesh_mesh(self, "LampPoles", MeshFactory.cylinder_mesh(0.035, 0.06, 1.5, 7), Color("#4F5A66"), poles)
	var bulbs: MultiMeshInstance3D = _add_multimesh_mesh(self, "LampBulbs", MeshFactory.sphere_mesh(0.13, 10, 5), Color("#FFE7AD"), lamps)
	if bulbs != null:
		bulbs.material_override = MeshFactory.flat_material(Color("#FFE7AD"), 0.5, 1.2, true)


# --------------------------------------------------------------- district signs

func _build_district_signs() -> void:
	var placements: Dictionary = {
		"games": Vector2i(4, 12),
		"tools": Vector2i(30, 12),
		"study": Vector2i(10, 36),
		"content": Vector2i(37, 37),
		"civic": Vector2i(20, 24),
	}
	for district_id: String in CityConfig.DISTRICT_ORDER:
		var cell: Vector2i = placements.get(district_id, Vector2i(20, 20)) as Vector2i
		var world: Vector3 = CityConfig.grid_to_world(cell)
		var lbl: Label3D = Label3D.new()
		lbl.name = "DistrictSign_" + district_id
		lbl.text = CityConfig.district_name(district_id)
		lbl.font = FontBook.bold()
		lbl.font_size = 54
		lbl.pixel_size = 0.00028
		lbl.fixed_size = true
		lbl.modulate = CityConfig.district_deep(district_id)
		lbl.outline_modulate = Color("#FFFDF8")
		lbl.outline_size = 14
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl.no_depth_test = true
		lbl.shaded = false
		lbl.double_sided = true
		lbl.position = Vector3(world.x, 1.35, world.z)
		lbl.add_to_group("district_signs")
		add_child(lbl)
		district_signs.append(lbl)
		# 小圆点色标，固定在地面区名牌下方
		_add_cyl(self, "DistrictSignPin_" + district_id, 0.22, 0.3, 0.1, Vector3(world.x, 0.1, world.z), CityConfig.district_accent(district_id), Vector3.ZERO, 0.0, false, false, 16)


func get_district_sign_texts() -> Array[String]:
	var out: Array[String] = []
	for l: Label3D in district_signs:
		out.append(l.text)
	return out


## 正交投影下 Label3D 的 fixed_size 会按距离放大，需切换为世界尺寸并匹配 plan 机位像素密度。
func set_district_sign_ortho(ortho: bool) -> void:
	for lbl: Label3D in district_signs:
		if lbl == null:
			continue
		if ortho:
			lbl.fixed_size = false
			lbl.pixel_size = 0.048
		else:
			lbl.fixed_size = true
			lbl.pixel_size = 0.00028
