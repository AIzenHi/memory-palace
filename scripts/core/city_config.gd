class_name CityConfig
extends RefCounted

## 城市网格、行政区、道路网与保留地块的唯一配置源。

const GRID_SIZE: int = 40
const CELL_SIZE: float = 2.4
const CITY_CENTER_CELL: float = 19.5
const PLAZA_CENTER: Vector2 = Vector2(0.0, 1.2)
const PLAZA_RADIUS: float = 6.0

const DISTRICT_ORDER: Array[String] = ["games", "tools", "study", "content", "civic"]

const DISTRICTS: Dictionary = {
	"games": {
		"name": "游戏研发区",
		"english": "GAME DEV",
		"color": "#DDF2E3",
		"accent": "#4F9E85",
		"soft": "#EDF8F1",
		"deep": "#2F7A65",
		"rects": [[0, 0, 14, 14], [15, 0, 10, 14]],
		"center": [12, 6],
	},
	"tools": {
		"name": "工具与改造区",
		"english": "TOOLS & MODS",
		"color": "#F4E2D2",
		"accent": "#C48355",
		"soft": "#FBF0E7",
		"deep": "#98603B",
		"rects": [[26, 0, 14, 14], [26, 15, 14, 10]],
		"center": [33, 12],
	},
	"study": {
		"name": "学习与知识区",
		"english": "STUDY HALL",
		"color": "#F4E8C9",
		"accent": "#C39A3F",
		"soft": "#FBF4E0",
		"deep": "#8E6E26",
		"rects": [[0, 26, 14, 14], [0, 15, 14, 10]],
		"center": [6, 27],
	},
	"content": {
		"name": "内容创作区",
		"english": "CREATIVE STUDIO",
		"color": "#F6DEDA",
		"accent": "#D07F78",
		"soft": "#FCF0EE",
		"deep": "#A4524C",
		"rects": [[26, 26, 14, 14], [15, 26, 10, 14]],
		"center": [27, 33],
	},
	"civic": {
		"name": "市政与记忆中枢",
		"english": "CIVIC & MEMORY",
		"color": "#E3E9EF",
		"accent": "#7C93AA",
		"soft": "#F1F5F8",
		"deep": "#546C84",
		"rects": [[15, 15, 10, 10]],
		"center": [20, 19],
	},
}

## 三个地标的多格占位，避免自动安置或新建项目压到地标台阶/基座。
const LANDMARK_BLOCKS: Dictionary = {
	"prj_3f8a1c6d9b20": [Rect2i(18, 15, 4, 3)],
	"prj_9b2e5d7a1c40": [Rect2i(22, 19, 3, 3)],
	"prj_5c7d2e9f4a10": [Rect2i(15, 21, 3, 3)],
}

## 中央广场铺装与喷泉范围，自动安置时避开。
const PLAZA_CELLS: Array[Vector2i] = [
	Vector2i(17, 19), Vector2i(17, 20), Vector2i(17, 21),
	Vector2i(18, 18), Vector2i(18, 19), Vector2i(18, 20), Vector2i(18, 21), Vector2i(18, 22),
	Vector2i(19, 18), Vector2i(19, 19), Vector2i(19, 20), Vector2i(19, 21), Vector2i(19, 22),
	Vector2i(20, 18), Vector2i(20, 19), Vector2i(20, 20), Vector2i(20, 21), Vector2i(20, 22),
	Vector2i(21, 18), Vector2i(21, 19), Vector2i(21, 20), Vector2i(21, 21), Vector2i(21, 22),
	Vector2i(22, 19), Vector2i(22, 20), Vector2i(22, 21),
]

## 预留公园/水景地块，自动安置时避开，保证城区有呼吸感。
const PARK_CELLS: Array[Vector2i] = [
	Vector2i(0, 34), Vector2i(1, 34), Vector2i(2, 34), Vector2i(3, 34), Vector2i(4, 34), Vector2i(5, 34),
	Vector2i(0, 35), Vector2i(1, 35), Vector2i(2, 35), Vector2i(3, 35), Vector2i(4, 35), Vector2i(5, 35),
	Vector2i(0, 36), Vector2i(1, 36), Vector2i(2, 36), Vector2i(3, 36), Vector2i(4, 36), Vector2i(5, 36),
	Vector2i(0, 37), Vector2i(1, 37), Vector2i(2, 37), Vector2i(3, 37), Vector2i(4, 37), Vector2i(5, 37),
	Vector2i(0, 38), Vector2i(1, 38), Vector2i(2, 38), Vector2i(3, 38), Vector2i(4, 38), Vector2i(5, 38),
	Vector2i(0, 39), Vector2i(1, 39), Vector2i(2, 39), Vector2i(3, 39), Vector2i(4, 39), Vector2i(5, 39),
	Vector2i(7, 34), Vector2i(8, 34), Vector2i(9, 34), Vector2i(10, 34), Vector2i(11, 34), Vector2i(12, 34), Vector2i(13, 34),
	Vector2i(7, 35), Vector2i(8, 35), Vector2i(9, 35), Vector2i(10, 35), Vector2i(11, 35), Vector2i(12, 35), Vector2i(13, 35),
	Vector2i(7, 36), Vector2i(8, 36), Vector2i(9, 36), Vector2i(10, 36), Vector2i(11, 36), Vector2i(12, 36), Vector2i(13, 36),
	Vector2i(7, 37), Vector2i(8, 37), Vector2i(9, 37), Vector2i(10, 37), Vector2i(11, 37), Vector2i(12, 37), Vector2i(13, 37),
	Vector2i(7, 38), Vector2i(8, 38), Vector2i(9, 38), Vector2i(10, 38), Vector2i(11, 38), Vector2i(12, 38), Vector2i(13, 38),
	Vector2i(7, 39), Vector2i(8, 39), Vector2i(9, 39), Vector2i(10, 39), Vector2i(11, 39), Vector2i(12, 39), Vector2i(13, 39),
	Vector2i(34, 34), Vector2i(35, 34), Vector2i(36, 34), Vector2i(37, 34), Vector2i(38, 34), Vector2i(39, 34),
	Vector2i(34, 35), Vector2i(35, 35), Vector2i(36, 35), Vector2i(37, 35), Vector2i(38, 35), Vector2i(39, 35),
	Vector2i(34, 36), Vector2i(35, 36), Vector2i(36, 36), Vector2i(37, 36), Vector2i(38, 36), Vector2i(39, 36),
	Vector2i(34, 37), Vector2i(35, 37), Vector2i(36, 37), Vector2i(37, 37), Vector2i(38, 37), Vector2i(39, 37),
	Vector2i(34, 38), Vector2i(35, 38), Vector2i(36, 38), Vector2i(37, 38), Vector2i(38, 38), Vector2i(39, 38),
	Vector2i(34, 39), Vector2i(35, 39), Vector2i(36, 39), Vector2i(37, 39), Vector2i(38, 39), Vector2i(39, 39),
]


static func district_ids() -> Array[String]:
	return DISTRICT_ORDER.duplicate()


static func district_ids_without_civic() -> Array[String]:
	var ids: Array[String] = ["games", "tools", "study", "content"]
	return ids


static func district_info(district_id: String) -> Dictionary:
	return DISTRICTS.get(district_id, DISTRICTS["civic"]) as Dictionary


static func district_name(district_id: String) -> String:
	return str(district_info(district_id).get("name", "未分区"))


static func district_accent(district_id: String) -> Color:
	return Color(str(district_info(district_id).get("accent", "#7C93AA")))


static func district_soft(district_id: String) -> Color:
	return Color(str(district_info(district_id).get("soft", "#F1F5F8")))


static func district_ground(district_id: String) -> Color:
	return Color(str(district_info(district_id).get("color", "#E3E9EF")))


static func district_deep(district_id: String) -> Color:
	return Color(str(district_info(district_id).get("deep", "#546C84")))


static func district_rect(district_id: String) -> Rect2i:
	var rects: Array[Rect2i] = district_rects(district_id)
	if rects.is_empty():
		return Rect2i(15, 15, 10, 10)
	return rects[0]


static func district_rects(district_id: String) -> Array[Rect2i]:
	var info: Dictionary = district_info(district_id)
	var raw: Variant = info.get("rects", [[15, 15, 10, 10]])
	var result: Array[Rect2i] = []
	if raw is Array:
		for r: Variant in (raw as Array):
			if r is Array:
				var arr: Array = r as Array
				if arr.size() == 4:
					result.append(Rect2i(int(arr[0]), int(arr[1]), int(arr[2]), int(arr[3])))
	return result


static func district_contains(district_id: String, cell: Vector2i) -> bool:
	for r: Rect2i in district_rects(district_id):
		if r.has_point(cell):
			return true
	return false


static func district_center(district_id: String) -> Vector2i:
	var info: Dictionary = district_info(district_id)
	var c: Array = info.get("center", [20, 19]) as Array
	return Vector2i(int(c[0]), int(c[1]))


static func district_for_cell(gx: int, gz: int) -> String:
	var cell: Vector2i = Vector2i(gx, gz)
	for id: String in DISTRICT_ORDER:
		if district_contains(id, cell):
			return id
	return ""


static func cell_valid(gx: int, gz: int) -> bool:
	return gx >= 0 and gx < GRID_SIZE and gz >= 0 and gz < GRID_SIZE


static func is_road_cell(gx: int, gz: int) -> bool:
	if not cell_valid(gx, gz):
		return false
	if gx == 14 or gx == 25:
		return true
	if gz == 14 or gz == 25:
		return true
	if (gx == 6 or gx == 33) and ((gz >= 6 and gz <= 13) or (gz >= 26 and gz <= 33)):
		return true
	if (gz == 6 or gz == 33) and ((gx >= 6 and gx <= 13) or (gx >= 26 and gx <= 33)):
		return true
	return false


static func road_neighbor_mask(gx: int, gz: int) -> int:
	if not is_road_cell(gx, gz):
		return 0
	var mask: int = 0
	if is_road_cell(gx, gz - 1):
		mask |= 1
	if is_road_cell(gx + 1, gz):
		mask |= 2
	if is_road_cell(gx, gz + 1):
		mask |= 4
	if is_road_cell(gx - 1, gz):
		mask |= 8
	return mask


static func road_tile_type(mask: int) -> String:
	var table: Dictionary = {
		0: "isolated",
		1: "end", 4: "end", 2: "end", 8: "end",
		5: "straight", 10: "straight",
		3: "corner", 6: "corner", 9: "corner", 12: "corner",
		7: "tee", 11: "tee", 13: "tee", 14: "tee",
		15: "cross",
	}
	return str(table.get(mask, "other"))


static func road_cells() -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for gz: int in range(GRID_SIZE):
		for gx: int in range(GRID_SIZE):
			if is_road_cell(gx, gz):
				cells.append(Vector2i(gx, gz))
	return cells


static func grid_to_world(grid: Vector2i, y: float = 0.0) -> Vector3:
	var x: float = (float(grid.x) - CITY_CENTER_CELL) * CELL_SIZE
	var z: float = (float(grid.y) - CITY_CENTER_CELL) * CELL_SIZE
	return Vector3(x, y, z)


static func world_to_grid(world: Vector3) -> Vector2i:
	var gx: int = int(round(world.x / CELL_SIZE + CITY_CENTER_CELL))
	var gz: int = int(round(world.z / CELL_SIZE + CITY_CENTER_CELL))
	return Vector2i(gx, gz)


static func landmark_cells(project_id: String) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	var blocks: Array = LANDMARK_BLOCKS.get(project_id, []) as Array
	for b: Variant in blocks:
		if b is Rect2i:
			var r: Rect2i = b as Rect2i
			for gz: int in range(r.position.y, r.position.y + r.size.y):
				for gx: int in range(r.position.x, r.position.x + r.size.x):
					cells.append(Vector2i(gx, gz))
	return cells


static func is_plaza_cell(gx: int, gz: int) -> bool:
	return PLAZA_CELLS.has(Vector2i(gx, gz))


static func is_park_cell(gx: int, gz: int) -> bool:
	return PARK_CELLS.has(Vector2i(gx, gz))


static func is_static_reserved(gx: int, gz: int) -> bool:
	if is_road_cell(gx, gz) or is_plaza_cell(gx, gz) or is_park_cell(gx, gz):
		return true
	for pid: String in LANDMARK_BLOCKS.keys():
		for c: Vector2i in landmark_cells(pid):
			if c.x == gx and c.y == gz:
				return true
	return false


static func district_plate_rect(district_id: String) -> Rect2:
	match district_id:
		"games":
			return Rect2(-49.2, -49.2, 62.4, 36.0)
		"tools":
			return Rect2(13.2, -49.2, 36.0, 62.4)
		"study":
			return Rect2(-49.2, -13.2, 36.0, 62.4)
		"content":
			return Rect2(-13.2, 13.2, 62.4, 36.0)
		"civic":
			return Rect2(-13.2, -13.2, 26.4, 26.4)
		_:
			return Rect2(-12.0, -12.0, 24.0, 24.0)
