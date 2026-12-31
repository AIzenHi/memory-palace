class_name LabelLayer
extends Node3D

## 建筑头顶 Label3D 名称层：短名 ≤8 字 + 状态小标签，billboard + fixed_size。
## 关键布局约束：
## - 每栋楼以 BuildingVisual.label_top_height（含塔吊斜拉索/信标光球/旗杆顶）为参考点，
##   名称与状态标签在参考点上方按“屏幕像素”叠放（主名中心 +39.5px，状态标签 +15.5px），
##   因此任何机位/缩放下都不会被吊臂、光柱球或圆环压住。
## - 标签整体顶边落入顶栏安全区或底边进入底部图例区时直接隐藏，绝不在 UI 缝隙露半截。
## - 左右超出屏幕安全区的标签隐藏；屏幕空间碰撞避让（焦点 > 选中 > 搜索匹配 > 近者优先）。

const NAME_LIFT_PX: float = 39.5
const TAG_LIFT_PX: float = 15.5
const STACK_TOP_EXTENT_PX: float = 52.0
const STACK_BOTTOM_EXTENT_PX: float = 8.0
const SAFE_TOP_Y: float = 96.0
const SAFE_BOTTOM_Y: float = 842.0
const SAFE_SIDE_MARGIN: float = 2.0
const NAME_TEXT_COLOR: Color = Color("#1F2E3B")
const NAME_OUTLINE_COLOR: Color = Color("#FFFDF6")

var labels_enabled: bool = true
var focus_only_project_id: String = ""
var selected_project_id: String = ""
var _entries: Dictionary = {}
var _dimmed_ids: Dictionary = {}
var _matched_ids: Dictionary = {}
var _collision_hidden: Dictionary = {}
var _camera: Camera3D = null
var _viewport_size: Vector2 = Vector2(1600.0, 900.0)
var _layout_dirty: bool = true
var _blocked_rects: Array[Rect2] = []


func set_camera(camera: Camera3D) -> void:
	_camera = camera
	_layout_dirty = true


func set_viewport_size(size: Vector2) -> void:
	if size.x > 1.0 and size.y > 1.0 and size != _viewport_size:
		_viewport_size = size
		_layout_dirty = true


## 主程序每帧传入当前可见的 UI 面板矩形（顶栏/左侧/右侧抽屉/底部图例/模态全屏）。
## 标签整组矩形与任一 UI 面板相交时直接隐藏，避免从面板缝隙漏出半个字。
func set_blocked_rects(rects: Array[Rect2]) -> void:
	if rects == _blocked_rects:
		return
	_blocked_rects = rects.duplicate()
	_layout_dirty = true


func build_for_buildings(buildings: Dictionary) -> void:
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	_entries.clear()
	_collision_hidden.clear()
	for key: Variant in buildings.keys():
		var bid: String = str(key)
		var building: BuildingVisual = buildings[key] as BuildingVisual
		if building == null:
			continue
		_add_entry(bid, building)
	_layout_dirty = true
	_apply_all_visibility()


func _add_entry(project_id: String, building: BuildingVisual) -> void:
	var model: ProjectModel = building.model
	if model == null:
		return
	var top_h: float = maxf(building.label_top_height, building.label_height)
	var ref_point: Vector3 = building.position + Vector3(0.0, top_h, 0.0)
	var main: Label3D = Label3D.new()
	main.name = "NameLabel_" + project_id
	main.text = model.display_short_name(8)
	main.font = FontBook.bold()
	main.font_size = 46
	# fixed_size 下屏幕字高 ≈ font_size × pixel_size × 1260（900px 高视口实测标定）。
	main.pixel_size = 0.000365
	main.fixed_size = true
	main.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	main.no_depth_test = true
	main.shaded = false
	main.double_sided = true
	main.outline_size = 20
	main.outline_modulate = NAME_OUTLINE_COLOR
	main.modulate = NAME_TEXT_COLOR
	main.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	main.position = ref_point + Vector3(0.0, 0.9, 0.0)
	main.add_to_group("building_labels")
	add_child(main)

	var tag: Label3D = Label3D.new()
	tag.name = "StatusLabel_" + project_id
	tag.text = "· " + StatusMap.label(model.status)
	tag.font = FontBook.medium()
	tag.font_size = 28
	tag.pixel_size = 0.000385
	tag.fixed_size = true
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.no_depth_test = true
	tag.shaded = false
	tag.double_sided = true
	tag.outline_size = 16
	tag.outline_modulate = NAME_OUTLINE_COLOR
	tag.modulate = StatusMap.deep_color(model.status)
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag.position = ref_point + Vector3(0.0, 0.25, 0.0)
	tag.add_to_group("building_labels")
	add_child(tag)

	_entries[project_id] = {
		"main": main,
		"tag": tag,
		"project_id": project_id,
		"status": model.status,
		"text": main.text,
		"tag_text": tag.text,
		"ref": ref_point,
		"anchor": ref_point,
	}
	_update_modulate(project_id)
	_update_tag_offset(project_id, 900.0)


func get_label_texts() -> Array[String]:
	var out: Array[String] = []
	for key: Variant in _entries.keys():
		var e: Dictionary = _entries[key] as Dictionary
		out.append(str(e.get("text", "")))
		out.append(str(e.get("tag_text", "")))
	return out


func entry_count() -> int:
	return _entries.size()


func get_main_label(project_id: String) -> Label3D:
	if _entries.has(project_id):
		return (_entries[project_id] as Dictionary).get("main") as Label3D
	return null


func get_tag_label(project_id: String) -> Label3D:
	if _entries.has(project_id):
		return (_entries[project_id] as Dictionary).get("tag") as Label3D
	return null


func all_labels_visible() -> bool:
	if _entries.is_empty():
		return false
	for key: Variant in _entries.keys():
		var e: Dictionary = _entries[key] as Dictionary
		var main: Label3D = e.get("main") as Label3D
		if main != null and not main.visible:
			return false
	return true


func labels_visible_count() -> int:
	var n: int = 0
	for key: Variant in _entries.keys():
		var e: Dictionary = _entries[key] as Dictionary
		var main: Label3D = e.get("main") as Label3D
		if main != null and main.visible:
			n += 1
	return n


func set_all_visible(value: bool) -> void:
	labels_enabled = value
	if not value:
		focus_only_project_id = ""
	_apply_all_visibility()


func set_focus_only(project_id: String) -> void:
	labels_enabled = true
	focus_only_project_id = project_id
	_layout_dirty = true
	_apply_all_visibility()


func clear_focus_only() -> void:
	focus_only_project_id = ""
	_layout_dirty = true
	_apply_all_visibility()


func set_selected(project_id: String) -> void:
	selected_project_id = project_id
	_layout_dirty = true
	_apply_all_visibility()


func set_dimmed(project_id: String, dimmed: bool) -> void:
	if dimmed:
		_dimmed_ids[project_id] = true
	else:
		_dimmed_ids.erase(project_id)
	_update_modulate(project_id)
	_apply_all_visibility()


func clear_dimmed() -> void:
	var keys: Array = _dimmed_ids.keys()
	_dimmed_ids.clear()
	for k: Variant in keys:
		_update_modulate(str(k))
	_layout_dirty = true
	_apply_all_visibility()


func set_matched_ids(ids: Array[String]) -> void:
	_matched_ids.clear()
	for id: String in ids:
		_matched_ids[id] = true
	_layout_dirty = true
	_apply_all_visibility()


func update_status(project_id: String, status: String, status_text_override: String = "") -> void:
	if not _entries.has(project_id):
		return
	var e: Dictionary = _entries[project_id] as Dictionary
	e["status"] = status
	if status_text_override != "":
		e["tag_text"] = status_text_override
	else:
		e["tag_text"] = "· " + StatusMap.label(status)
	var tag: Label3D = e.get("tag") as Label3D
	if tag != null:
		tag.text = str(e["tag_text"])
	_update_modulate(project_id)
	_layout_dirty = true
	_apply_all_visibility()


func _update_modulate(project_id: String) -> void:
	if not _entries.has(project_id):
		return
	var e: Dictionary = _entries[project_id] as Dictionary
	var main: Label3D = e.get("main") as Label3D
	var tag: Label3D = e.get("tag") as Label3D
	var is_dim: bool = _dimmed_ids.has(project_id)
	if main != null:
		if is_dim:
			# 淡化但保持可读：≥0.45 透明度 + 浅灰字 + 亮描边，不把非匹配标签淡到看不见。
			main.modulate = Color(0.43, 0.48, 0.53, 0.60)
			main.outline_modulate = Color(1.0, 0.992, 0.965, 0.86)
		else:
			main.modulate = NAME_TEXT_COLOR
			main.outline_modulate = Color(1.0, 0.992, 0.965, 1.0)
	if tag != null:
		var tc: Color = StatusMap.deep_color(str(e.get("status", "idea")))
		if is_dim:
			tag.modulate = Color(0.45, 0.50, 0.55, 0.58)
			tag.outline_modulate = Color(1.0, 0.992, 0.965, 0.82)
		else:
			tag.modulate = Color(tc.r, tc.g, tc.b, 1.0)
			tag.outline_modulate = Color(1.0, 0.992, 0.965, 1.0)


func _apply_all_visibility() -> void:
	for key: Variant in _entries.keys():
		var pid: String = str(key)
		var e: Dictionary = _entries[key] as Dictionary
		var allowed: bool = labels_enabled
		if focus_only_project_id != "" and pid != focus_only_project_id:
			allowed = false
		if bool(_collision_hidden.get(pid, false)):
			allowed = false
		var main: Label3D = e.get("main") as Label3D
		var tag: Label3D = e.get("tag") as Label3D
		if main != null:
			main.visible = allowed
		if tag != null:
			tag.visible = allowed


func _process(_delta: float) -> void:
	if _camera == null or not is_instance_valid(_camera):
		return
	if not is_inside_tree() or not _camera.is_inside_tree():
		return
	_update_collision_layout()
	if _layout_dirty:
		_apply_all_visibility()
		_layout_dirty = false


func _update_collision_layout() -> void:
	_collision_hidden.clear()
	if _entries.is_empty() or not labels_enabled:
		_layout_dirty = false
		return
	var vp_size: Vector2 = _viewport_size
	if is_inside_tree():
		var vp: Viewport = get_viewport()
		if vp != null:
			var vis: Vector2 = vp.get_visible_rect().size
			if vis.x > 1.0 and vis.y > 1.0:
				vp_size = vis
	var vp_h: float = maxf(1.0, vp_size.y)
	var cam_pos: Vector3 = _camera.global_position
	var candidates: Array[Dictionary] = []
	for key: Variant in _entries.keys():
		var pid: String = str(key)
		var e: Dictionary = _entries[key] as Dictionary
		_update_tag_offset(pid, vp_h)
		if focus_only_project_id != "" and pid != focus_only_project_id:
			continue
		var main: Label3D = e.get("main") as Label3D
		if main == null:
			continue
		var ref_pos: Vector3 = e.get("ref") as Vector3
		if _camera.is_position_behind(ref_pos):
			_collision_hidden[pid] = true
			continue
		var sp: Vector2 = _camera.unproject_position(ref_pos)
		var name_text: String = str(e.get("text", ""))
		var tag_text: String = str(e.get("tag_text", ""))
		var w: float = maxf(_estimate_label_width(name_text, false), _estimate_label_width(tag_text, true))
		var half_w: float = w * 0.5 + 3.0
		# 左右超出安全区直接隐藏，避免只露半个字。
		if sp.x - half_w < SAFE_SIDE_MARGIN or sp.x + half_w > vp_size.x - SAFE_SIDE_MARGIN:
			_collision_hidden[pid] = true
			continue
		# 整组标签（主名+状态标签）必须完整落在顶栏下方、底部图例上方，否则直接隐藏。
		var top_y: float = sp.y - STACK_TOP_EXTENT_PX
		var bottom_y: float = sp.y - STACK_BOTTOM_EXTENT_PX
		if top_y < SAFE_TOP_Y or bottom_y > SAFE_BOTTOM_Y:
			_collision_hidden[pid] = true
			continue
		var rect: Rect2 = Rect2(sp.x - half_w, sp.y - STACK_TOP_EXTENT_PX, w + 6.0, STACK_TOP_EXTENT_PX - STACK_BOTTOM_EXTENT_PX)
		if _intersects_blocked_rect(rect):
			_collision_hidden[pid] = true
			continue
		var priority: int = 0
		if pid == focus_only_project_id:
			priority = 100
		elif pid == selected_project_id:
			priority = 90
		elif _matched_ids.has(pid):
			priority = 80
		if _dimmed_ids.has(pid):
			priority -= 20
		var dist: float = cam_pos.distance_to(ref_pos)
		candidates.append({"pid": pid, "screen": sp, "priority": priority, "dist": dist, "rect": rect})
	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var pa: int = int(a.get("priority", 0))
		var pb: int = int(b.get("priority", 0))
		if pa != pb:
			return pa > pb
		return float(a.get("dist", 0.0)) < float(b.get("dist", 0.0))
	)
	var placed: Array[Rect2] = []
	for c: Dictionary in candidates:
		var pid2: String = str(c.get("pid", ""))
		var rect2: Rect2 = c.get("rect") as Rect2
		var blocked: bool = false
		if pid2 != focus_only_project_id and pid2 != selected_project_id:
			for pr: Rect2 in placed:
				if rect2.intersects(pr):
					blocked = true
					break
		if blocked:
			_collision_hidden[pid2] = true
		else:
			placed.append(rect2)
	_layout_dirty = true


func _intersects_blocked_rect(label_rect: Rect2) -> bool:
	for blocked: Rect2 in _blocked_rects:
		if blocked.grow(3.0).intersects(label_rect):
			return true
	return false


func _estimate_label_width(text: String, is_tag: bool = false) -> float:
	if is_tag:
		var sz_t: Vector2 = FontBook.measure(text, 14, "medium")
		return maxf(34.0, sz_t.x + 2.0)
	var sz: Vector2 = FontBook.measure(text, 21, "bold")
	return maxf(42.0, sz.x + 2.0)


func _update_tag_offset(project_id: String, vp_h: float = 900.0) -> void:
	if not _entries.has(project_id):
		return
	var e: Dictionary = _entries[project_id] as Dictionary
	var main: Label3D = e.get("main") as Label3D
	var tag: Label3D = e.get("tag") as Label3D
	var ref_point: Vector3 = e.get("ref") as Vector3
	if main == null or tag == null:
		return
	if _camera == null or not is_instance_valid(_camera) or not _camera.is_inside_tree():
		main.position = ref_point + Vector3(0.0, 0.9, 0.0)
		tag.position = ref_point + Vector3(0.0, 0.25, 0.0)
		return
	var depth: float = maxf(0.1, (ref_point - _camera.global_position).dot(-_camera.global_transform.basis.z))
	var world_per_px: float = 0.0
	if _camera.projection == Camera3D.PROJECTION_ORTHOGONAL:
		world_per_px = _camera.size / maxf(1.0, vp_h)
	else:
		world_per_px = 2.0 * depth * tan(deg_to_rad(_camera.fov * 0.5)) / maxf(1.0, vp_h)
	var up_world: Vector3 = _camera.global_transform.basis.y
	main.position = ref_point + up_world * (NAME_LIFT_PX * world_per_px)
	tag.position = ref_point + up_world * (TAG_LIFT_PX * world_per_px)
