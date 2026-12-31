class_name MeshFactory
extends RefCounted

## 低多边形程序化网格与共享材质工厂：所有建筑、装饰、道路与依赖流线复用这里的基础几何。

static var _mat_cache: Dictionary = {}


static func flat_material(
	color: Color,
	roughness: float = 0.92,
	emission: float = 0.0,
	unshaded: bool = false,
	transparent: bool = false,
	double_sided: bool = false
) -> StandardMaterial3D:
	var key: String = "%s|%.2f|%.2f|%s|%s|%s" % [
		color.to_html(true), roughness, emission, str(unshaded), str(transparent), str(double_sided),
	]
	if _mat_cache.has(key):
		return _mat_cache[key] as StandardMaterial3D
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	m.metallic = 0.0
	m.metallic_specular = 0.25
	if emission > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = emission
	if unshaded:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if transparent:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.disable_receive_shadows = true
	if double_sided:
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mat_cache[key] = m
	return m


static func clear_material_cache() -> void:
	_mat_cache.clear()


static func box_mesh(size: Vector3) -> BoxMesh:
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = size
	return mesh


static func cylinder_mesh(top_radius: float, bottom_radius: float, height: float, segments: int = 12) -> CylinderMesh:
	var mesh: CylinderMesh = CylinderMesh.new()
	mesh.top_radius = maxf(top_radius, 0.001)
	mesh.bottom_radius = maxf(bottom_radius, 0.001)
	mesh.height = height
	mesh.radial_segments = segments
	mesh.rings = 2
	return mesh


static func cone_mesh(radius: float, height: float, segments: int = 12) -> CylinderMesh:
	var mesh: CylinderMesh = CylinderMesh.new()
	mesh.top_radius = 0.0
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = segments
	mesh.rings = 1
	return mesh


static func sphere_mesh(radius: float, segments: int = 14, rings: int = 7) -> SphereMesh:
	var mesh: SphereMesh = SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = segments
	mesh.rings = rings
	return mesh


static func hemisphere_mesh(radius: float, segments: int = 16, rings: int = 8) -> SphereMesh:
	var mesh: SphereMesh = SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius
	mesh.is_hemisphere = true
	mesh.radial_segments = segments
	mesh.rings = rings
	return mesh


static func torus_mesh(inner_radius: float, outer_radius: float, rings: int = 28, ring_segments: int = 8) -> TorusMesh:
	var mesh: TorusMesh = TorusMesh.new()
	mesh.inner_radius = inner_radius
	mesh.outer_radius = outer_radius
	mesh.rings = rings
	mesh.ring_segments = ring_segments
	return mesh


static func quad_mesh(size: Vector2) -> QuadMesh:
	var mesh: QuadMesh = QuadMesh.new()
	mesh.size = size
	return mesh


static func gable_prism(width: float, height: float, depth: float) -> ArrayMesh:
	## 双坡屋顶三棱柱：屋脊沿 X 轴，三角山墙朝 ±X。
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hw: float = width * 0.5
	var hd: float = depth * 0.5
	var n_front: Vector3 = Vector3(0.0, hd, height).normalized()
	var n_back: Vector3 = Vector3(0.0, hd, -height).normalized()
	# 前坡 (+Z)
	st.set_normal(n_front)
	st.add_vertex(Vector3(-hw, 0.0, hd))
	st.add_vertex(Vector3(hw, 0.0, hd))
	st.add_vertex(Vector3(hw, height, 0.0))
	st.add_vertex(Vector3(-hw, 0.0, hd))
	st.add_vertex(Vector3(hw, height, 0.0))
	st.add_vertex(Vector3(-hw, height, 0.0))
	# 后坡 (-Z)
	st.set_normal(n_back)
	st.add_vertex(Vector3(hw, 0.0, -hd))
	st.add_vertex(Vector3(-hw, 0.0, -hd))
	st.add_vertex(Vector3(-hw, height, 0.0))
	st.add_vertex(Vector3(hw, 0.0, -hd))
	st.add_vertex(Vector3(-hw, height, 0.0))
	st.add_vertex(Vector3(hw, height, 0.0))
	# 左山墙 (-X)
	st.set_normal(Vector3(-1.0, 0.0, 0.0))
	st.add_vertex(Vector3(-hw, 0.0, -hd))
	st.add_vertex(Vector3(-hw, 0.0, hd))
	st.add_vertex(Vector3(-hw, height, 0.0))
	# 右山墙 (+X)
	st.set_normal(Vector3(1.0, 0.0, 0.0))
	st.add_vertex(Vector3(hw, 0.0, hd))
	st.add_vertex(Vector3(hw, 0.0, -hd))
	st.add_vertex(Vector3(hw, height, 0.0))
	# 底面（从下方也封闭，防止仰视漏面）
	st.set_normal(Vector3(0.0, -1.0, 0.0))
	st.add_vertex(Vector3(-hw, 0.0, -hd))
	st.add_vertex(Vector3(hw, 0.0, -hd))
	st.add_vertex(Vector3(hw, 0.0, hd))
	st.add_vertex(Vector3(-hw, 0.0, -hd))
	st.add_vertex(Vector3(hw, 0.0, hd))
	st.add_vertex(Vector3(-hw, 0.0, hd))
	var mesh: ArrayMesh = st.commit()
	return mesh


static func pyramid_roof(width: float, height: float, depth: float) -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hw: float = width * 0.5
	var hd: float = depth * 0.5
	var apex: Vector3 = Vector3(0.0, height, 0.0)
	var p0: Vector3 = Vector3(-hw, 0.0, hd)
	var p1: Vector3 = Vector3(hw, 0.0, hd)
	var p2: Vector3 = Vector3(hw, 0.0, -hd)
	var p3: Vector3 = Vector3(-hw, 0.0, -hd)
	var faces: Array = [[p0, p1], [p1, p2], [p2, p3], [p3, p0]]
	for f: Variant in faces:
		var arr: Array = f as Array
		var a: Vector3 = arr[0] as Vector3
		var b: Vector3 = arr[1] as Vector3
		var normal: Vector3 = (b - a).cross(apex - a).normalized()
		if normal.y < 0.0:
			normal = -normal
		st.set_normal(normal)
		st.add_vertex(a)
		st.add_vertex(b)
		st.add_vertex(apex)
	# 底面
	st.set_normal(Vector3(0.0, -1.0, 0.0))
	st.add_vertex(p3)
	st.add_vertex(p2)
	st.add_vertex(p1)
	st.add_vertex(p3)
	st.add_vertex(p1)
	st.add_vertex(p0)
	return st.commit()


static func flag_triangle(width: float, height: float) -> ArrayMesh:
	## 竖直三角彩旗：底边沿 X、顶点向下（挂旗），双面材质可用。
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3(0.0, 0.0, 1.0))
	st.add_vertex(Vector3(-width * 0.5, 0.0, 0.0))
	st.add_vertex(Vector3(width * 0.5, 0.0, 0.0))
	st.add_vertex(Vector3(0.0, -height, 0.0))
	return st.commit()


static func flat_strip_mesh(points: PackedVector3Array, width: float) -> ArrayMesh:
	## 沿折线生成贴地发光带（依赖流线用），每个线段单独四边形，法线朝上。
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	if points.size() < 2:
		return st.commit()
	for i: int in range(points.size() - 1):
		var a: Vector3 = points[i]
		var b: Vector3 = points[i + 1]
		var dir: Vector3 = b - a
		if dir.length() < 0.001:
			continue
		dir = dir.normalized()
		var perp: Vector3 = Vector3(-dir.z, 0.0, dir.x) * (width * 0.5)
		var a1: Vector3 = a - perp
		var a2: Vector3 = a + perp
		var b1: Vector3 = b - perp
		var b2: Vector3 = b + perp
		st.set_normal(Vector3.UP)
		st.add_vertex(a1)
		st.add_vertex(a2)
		st.add_vertex(b2)
		st.add_vertex(a1)
		st.add_vertex(b2)
		st.add_vertex(b1)
	return st.commit()
