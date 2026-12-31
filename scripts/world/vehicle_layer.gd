class_name VehicleLayer
extends Node3D

## 低多边形车辆沿道路匀速行驶 + 项目依赖路线发光流线。
## 流线路径在道路网格上做 BFS 求解；节点名 DepLine_<from>_<to>，数量与 registry.dependency_edges() 一致。

const CAR_COLORS: Array[String] = [
	"#E87860", "#F0BE4A", "#5FAF9A", "#6FA7D2", "#D88AA6", "#F7EEDC", "#82A99A", "#D5A36D",
]
const DIRS: Array[Vector2i] = [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]
const DIR_BITS: Array[int] = [1, 2, 4, 8]
const DRIVE_Y: float = 0.16
const DEP_Y: float = 0.235

var cars: Array[Dictionary] = []
var dep_lines: Dictionary = {}
var flow_beads: Array[Dictionary] = []
var _rng: RandomNumberGenerator = null
var _animation_time: float = 0.0
var _sim_time: float = 0.0
var _animations_paused: bool = false
var _car_nodes: Array[Node3D] = []


func setup(city: CityBuilder) -> void:
	_rng = RandomNumberGenerator.new()
	_rng.seed = 20261231
	_spawn_cars()


func _spawn_cars() -> void:
	for i: int in range(8):
		var start_cells: Array[Vector2i] = [
			Vector2i(14, 8), Vector2i(25, 9), Vector2i(14, 12), Vector2i(25, 19),
			Vector2i(14, 28), Vector2i(25, 31), Vector2i(7, 14), Vector2i(30, 25),
		]
		var cell: Vector2i = start_cells[i % start_cells.size()]
		var neighbors: Array[Vector2i] = _car_neighbors(cell)
		if neighbors.is_empty():
			continue
		var dir: Vector2i = neighbors[i % neighbors.size()]
		var car: Node3D = _make_car_node(Color(CAR_COLORS[i % CAR_COLORS.size()]), i)
		add_child(car)
		_car_nodes.append(car)
		cars.append({
			"node": car,
			"cell": cell,
			"dir": dir,
			"progress": float(i) * 0.11,
			"speed": 2.15 + float(i % 3) * 0.22,
		})
	# 预跑 5 秒，让车辆在截图中自然分散到各路段。
	_simulate(5.0)


func _make_car_node(color: Color, index: int) -> Node3D:
	var node: Node3D = Node3D.new()
	node.name = "Car_%02d" % index
	var body: MeshInstance3D = MeshInstance3D.new()
	body.mesh = MeshFactory.box_mesh(Vector3(0.28, 0.13, 0.46))
	body.position = Vector3(0.0, 0.11, 0.0)
	body.material_override = MeshFactory.flat_material(color, 0.55)
	node.add_child(body)
	var cabin: MeshInstance3D = MeshInstance3D.new()
	cabin.mesh = MeshFactory.box_mesh(Vector3(0.23, 0.12, 0.24))
	cabin.position = Vector3(0.0, 0.23, -0.03)
	cabin.material_override = MeshFactory.flat_material(Color("#D9ECF4"), 0.3, 0.15, false, false, false)
	node.add_child(cabin)
	var base: MeshInstance3D = MeshInstance3D.new()
	base.mesh = MeshFactory.box_mesh(Vector3(0.3, 0.07, 0.5))
	base.position = Vector3(0.0, 0.035, 0.0)
	base.material_override = MeshFactory.flat_material(Color("#3A444E"), 0.85)
	node.add_child(base)
	var light_front: MeshInstance3D = MeshInstance3D.new()
	light_front.mesh = MeshFactory.box_mesh(Vector3(0.18, 0.04, 0.03))
	light_front.position = Vector3(0.0, 0.1, 0.242)
	light_front.material_override = MeshFactory.flat_material(Color("#FFF4CD"), 0.4, 0.9, true)
	node.add_child(light_front)
	return node


func advance_time(delta: float) -> void:
	_simulate(delta)
	_animation_time += delta
	_update_flows()


func set_animations_paused(paused: bool) -> void:
	_animations_paused = paused


func _process(delta: float) -> void:
	if not _animations_paused:
		advance_time(delta)


func _simulate(delta: float) -> void:
	if cars.is_empty() or delta <= 0.0:
		return
	var remaining: float = delta
	var guard: int = 0
	while remaining > 0.0 and guard < 600:
		guard += 1
		var step: float = minf(remaining, 0.05)
		remaining -= step
		_sim_time += step
		for car: Dictionary in cars:
			var cell: Vector2i = car.get("cell") as Vector2i
			var dir: Vector2i = car.get("dir") as Vector2i
			var speed: float = float(car.get("speed", 2.2))
			var prog: float = float(car.get("progress", 0.0)) + step * speed / CityConfig.CELL_SIZE
			if prog >= 1.0:
				var next_cell: Vector2i = cell + dir
				var new_dir: Vector2i = _choose_next_dir(next_cell, dir)
				car["cell"] = next_cell
				car["dir"] = new_dir
				prog -= 1.0
				if prog > 1.0:
					prog = fmod(prog, 1.0)
			car["progress"] = prog
			_apply_car_transform(car)


func _apply_car_transform(car: Dictionary) -> void:
	var node: Node3D = car.get("node") as Node3D
	if node == null:
		return
	var cell: Vector2i = car.get("cell") as Vector2i
	var dir_cell: Vector2i = car.get("dir") as Vector2i
	var prog: float = float(car.get("progress", 0.0))
	var p0: Vector3 = CityConfig.grid_to_world(cell, DRIVE_Y)
	var p1: Vector3 = CityConfig.grid_to_world(cell + dir_cell, DRIVE_Y)
	var dir_world: Vector3 = (p1 - p0).normalized()
	var center: Vector3 = p0.lerp(p1, clampf(prog, 0.0, 1.0))
	var right: Vector3 = Vector3(-dir_world.z, 0.0, dir_world.x)
	var pos: Vector3 = center + right * 0.5
	node.position = pos
	node.rotation.y = atan2(dir_world.x, dir_world.z)


func _road_neighbors(cell: Vector2i) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	var mask: int = CityConfig.road_neighbor_mask(cell.x, cell.y)
	for i: int in range(4):
		if (mask & DIR_BITS[i]) != 0:
			var n: Vector2i = cell + DIRS[i]
			if CityConfig.is_road_cell(n.x, n.y):
				result.append(n)
	return result


func _is_car_cell(cell: Vector2i) -> bool:
	if not CityConfig.is_road_cell(cell.x, cell.y):
		return false
	return cell.x >= 6 and cell.x <= 33 and cell.y >= 6 and cell.y <= 33


func _car_neighbors(cell: Vector2i) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for n: Vector2i in _road_neighbors(cell):
		if _is_car_cell(n):
			result.append(n)
	return result


func _choose_next_dir(cell: Vector2i, prev_dir: Vector2i) -> Vector2i:
	var options: Array[Vector2i] = []
	var neighbors: Array[Vector2i] = _car_neighbors(cell)
	for n: Vector2i in neighbors:
		var d: Vector2i = n - cell
		if d != -prev_dir:
			options.append(d)
	if options.is_empty():
		return -prev_dir
	# 60% 保持直行，避免在路口原地打转。
	if options.has(prev_dir) and _rng.randf() < 0.6:
		return prev_dir
	var idx: int = _rng.randi_range(0, options.size() - 1)
	return options[idx]


func car_count() -> int:
	return cars.size()


# ------------------------------------------------------- dependency lines

func set_dependencies(edges: Array[Dictionary], buildings: Dictionary) -> void:
	for key: Variant in dep_lines.keys():
		var old: Node3D = dep_lines[key] as Node3D
		if old != null and is_instance_valid(old):
			remove_child(old)
			old.queue_free()
	dep_lines.clear()
	for bead: Dictionary in flow_beads:
		var bn: Node3D = bead.get("node") as Node3D
		if bn != null and is_instance_valid(bn):
			remove_child(bn)
			bn.queue_free()
	flow_beads.clear()
	for edge: Dictionary in edges:
		var from_id: String = str(edge.get("from", ""))
		var to_id: String = str(edge.get("to", ""))
		if from_id == "" or to_id == "":
			continue
		var from_b: BuildingVisual = buildings.get(from_id) as BuildingVisual
		var to_b: BuildingVisual = buildings.get(to_id) as BuildingVisual
		if from_b == null or to_b == null:
			continue
		_add_dependency_line(from_id, to_id, from_b, to_b)


func _add_dependency_line(from_id: String, to_id: String, from_b: BuildingVisual, to_b: BuildingVisual) -> void:
	var start: Vector2i = _nearest_road_cell(from_b.position)
	var goal: Vector2i = _nearest_road_cell(to_b.position)
	var path: Array[Vector2i] = _bfs_road_path(start, goal)
	if path.is_empty():
		return
	var pts: PackedVector3Array = PackedVector3Array()
	for c: Vector2i in path:
		var w: Vector3 = CityConfig.grid_to_world(c)
		pts.append(Vector3(w.x, DEP_Y, w.z))
	if pts.size() < 2:
		var p_from: Vector3 = from_b.position
		var p_to: Vector3 = to_b.position
		pts = PackedVector3Array([Vector3(p_from.x, DEP_Y, p_from.z), Vector3(p_to.x, DEP_Y, p_to.z)])
	# 加粗流线 + 浅色底边光带 + 深色高饱和状态色，正交俯视也能清楚读出依赖关系。
	var mesh: ArrayMesh = MeshFactory.flat_strip_mesh(pts, 0.58)
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = "DepLine_%s_%s" % [from_id, to_id]
	mi.mesh = mesh
	var col: Color = StatusMap.deep_color(from_b.status)
	col = col.lightened(0.04)
	mi.material_override = MeshFactory.flat_material(Color(col.r, col.g, col.b, 0.97), 0.45, 0.75, true, true, true)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	var halo: MeshInstance3D = MeshInstance3D.new()
	halo.name = "DepLineHalo"
	halo.mesh = MeshFactory.flat_strip_mesh(pts, 0.9)
	halo.position = Vector3(0.0, -0.014, 0.0)
	halo.material_override = MeshFactory.flat_material(Color(1.0, 0.973, 0.91, 0.7), 0.6, 0.15, true, true, true)
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.add_child(halo)
	dep_lines["%s>%s" % [from_id, to_id]] = mi
	# 流线光点
	var bead_count: int = 3
	for i: int in range(bead_count):
		var bead_node: MeshInstance3D = MeshInstance3D.new()
		bead_node.name = "DepFlow_%s_%s_%d" % [from_id, to_id, i]
		bead_node.mesh = MeshFactory.sphere_mesh(0.18, 10, 5)
		bead_node.material_override = MeshFactory.flat_material(Color("#FFFFFF"), 0.35, 2.5, true, false, false)
		bead_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(bead_node)
		flow_beads.append({
			"node": bead_node,
			"points": pts,
			"offset": float(i) / float(bead_count),
			"speed": 2.6,
		})
	_update_flows()


func _update_flows() -> void:
	if flow_beads.is_empty():
		return
	for bead: Dictionary in flow_beads:
		var node: MeshInstance3D = bead.get("node") as MeshInstance3D
		var pts: PackedVector3Array = bead.get("points") as PackedVector3Array
		if node == null or pts.size() < 2:
			continue
		var total: float = 0.0
		for i: int in range(pts.size() - 1):
			total += pts[i].distance_to(pts[i + 1])
		if total <= 0.001:
			continue
		var speed: float = float(bead.get("speed", 2.5))
		var offset: float = float(bead.get("offset", 0.0))
		var target: float = fposmod(_animation_time * speed / total + offset, 1.0) * total
		var accum: float = 0.0
		for i: int in range(pts.size() - 1):
			var seg: float = pts[i].distance_to(pts[i + 1])
			if accum + seg >= target or i == pts.size() - 2:
				var t: float = 0.0 if seg <= 0.0001 else clampf((target - accum) / seg, 0.0, 1.0)
				node.position = pts[i].lerp(pts[i + 1], t) + Vector3(0.0, 0.06, 0.0)
				break
			accum += seg


func _nearest_road_cell(pos: Vector3) -> Vector2i:
	var best: Vector2i = Vector2i(14, 14)
	var best_d: float = 1.0e20
	for c: Vector2i in CityConfig.road_cells():
		var w: Vector3 = CityConfig.grid_to_world(c)
		var dx: float = w.x - pos.x
		var dz: float = w.z - pos.z
		var d: float = dx * dx + dz * dz
		if d < best_d:
			best_d = d
			best = c
	return best


func _bfs_road_path(start: Vector2i, goal: Vector2i) -> Array[Vector2i]:
	if not CityConfig.is_road_cell(start.x, start.y) or not CityConfig.is_road_cell(goal.x, goal.y):
		return []
	if start == goal:
		return [start]
	var queue: Array[Vector2i] = [start]
	var head: int = 0
	var came_from: Dictionary = {start: start}
	while head < queue.size():
		var cur: Vector2i = queue[head]
		head += 1
		if cur == goal:
			break
		for n: Vector2i in _road_neighbors(cur):
			if not came_from.has(n):
				came_from[n] = cur
				queue.append(n)
	if not came_from.has(goal):
		return []
	var path: Array[Vector2i] = []
	var walk: Vector2i = goal
	var guard: int = 0
	while walk != start and guard < 2000:
		guard += 1
		path.append(walk)
		walk = came_from[walk] as Vector2i
	path.append(start)
	path.reverse()
	return path


func dependency_line_count() -> int:
	return dep_lines.size()


func dependency_line_names() -> Array[String]:
	var out: Array[String] = []
	for key: Variant in dep_lines.keys():
		var n: Node = dep_lines[key] as Node
		if n != null:
			out.append(n.name)
	out.sort()
	return out


func flow_bead_count() -> int:
	return flow_beads.size()
