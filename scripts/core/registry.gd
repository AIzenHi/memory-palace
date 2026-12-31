class_name Registry
extends RefCounted

## 项目注册表：稳定内部 ID、外部绑定分离、多来源匹配、网格占位与最近空地分配、依赖图查询。

const GRID: int = CityConfig.GRID_SIZE

var models: Array[ProjectModel] = []
var errors: Array[String] = []
var _by_id: Dictionary = {}
var _occupancy: Dictionary = {}


func load_models(loaded: Array[ProjectModel]) -> Array[String]:
	models = []
	_by_id = {}
	_occupancy = {}
	errors = []
	for m: ProjectModel in loaded:
		if m == null:
			continue
		var m_errors: Array[String] = m.validate()
		for e: String in m_errors:
			errors.append("%s:%s" % [m.id, e])
		if m.id == "":
			continue
		if _by_id.has(m.id):
			errors.append("duplicate_id:%s" % m.id)
			continue
		models.append(m)
		_by_id[m.id] = m
	_rebuild_occupancy()
	return errors.duplicate()


func _rebuild_occupancy() -> void:
	_occupancy = {}
	for m: ProjectModel in models:
		var cells: Array[Vector2i] = cells_for_model(m)
		for c: Vector2i in cells:
			if not _occupancy.has(c):
				_occupancy[c] = m.id


func cells_for_model(m: ProjectModel) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	if m == null or m.grid_pos.size() != 2:
		return cells
	var base: Vector2i = Vector2i(m.grid_pos[0], m.grid_pos[1])
	cells.append(base)
	if CityConfig.LANDMARK_BLOCKS.has(m.id):
		for c: Vector2i in CityConfig.landmark_cells(m.id):
			if not cells.has(c):
				cells.append(c)
	return cells


func count() -> int:
	return models.size()


func all_models() -> Array[ProjectModel]:
	return models.duplicate()


func contains(project_id: String) -> bool:
	return _by_id.has(project_id)


func get_project(project_id: String) -> ProjectModel:
	if _by_id.has(project_id):
		return _by_id[project_id] as ProjectModel
	return null


func models_in_district(district_id: String) -> Array[ProjectModel]:
	var result: Array[ProjectModel] = []
	for m: ProjectModel in models:
		if m.district_id == district_id:
			result.append(m)
	return result


func add_model(model: ProjectModel, bypass_placement: bool = false) -> Dictionary:
	if model == null:
		return {"ok": false, "error": "model_null"}
	var v_errors: Array[String] = model.validate()
	if not v_errors.is_empty():
		return {"ok": false, "error": "invalid:" + ",".join(PackedStringArray(v_errors))}
	if _by_id.has(model.id):
		return {"ok": false, "error": "duplicate_id"}
	if not CityConfig.DISTRICTS.has(model.district_id):
		return {"ok": false, "error": "district_invalid"}
	var base: Vector2i = Vector2i(model.grid_pos[0], model.grid_pos[1])
	if not CityConfig.district_contains(model.district_id, base):
		return {"ok": false, "error": "grid_outside_district"}
	if not bypass_placement:
		if not is_cell_free(base.x, base.y, model.district_id):
			return {"ok": false, "error": "cell_occupied_or_reserved"}
	models.append(model)
	_by_id[model.id] = model
	for c: Vector2i in cells_for_model(model):
		if not _occupancy.has(c):
			_occupancy[c] = model.id
	return {"ok": true, "error": "", "model": model}


func remove_model(project_id: String) -> bool:
	if not _by_id.has(project_id):
		return false
	var removed: ProjectModel = _by_id[project_id] as ProjectModel
	models.erase(removed)
	_by_id.erase(project_id)
	for m: ProjectModel in models:
		m.dependencies.erase(project_id)
	_rebuild_occupancy()
	return true


func is_cell_free(gx: int, gz: int, district_id: String = "") -> bool:
	if not CityConfig.cell_valid(gx, gz):
		return false
	if CityConfig.is_static_reserved(gx, gz):
		return false
	if _occupancy.has(Vector2i(gx, gz)):
		return false
	if district_id != "":
		if not CityConfig.DISTRICTS.has(district_id):
			return false
		if not CityConfig.district_contains(district_id, Vector2i(gx, gz)):
			return false
	return true


func occupant_at(gx: int, gz: int) -> String:
	var cell: Vector2i = Vector2i(gx, gz)
	if _occupancy.has(cell):
		return str(_occupancy[cell])
	return ""


func find_nearest_free(district_id: String, preferred: Vector2i = Vector2i(-1, -1)) -> Array[int]:
	if not CityConfig.DISTRICTS.has(district_id):
		return [-1, -1]
	var rects: Array[Rect2i] = CityConfig.district_rects(district_id)
	var anchor: Vector2i = preferred
	if not CityConfig.district_contains(district_id, anchor):
		anchor = CityConfig.district_center(district_id)
	var candidates: Array[Vector2i] = []
	for rect: Rect2i in rects:
		for gz: int in range(rect.position.y, rect.position.y + rect.size.y):
			for gx: int in range(rect.position.x, rect.position.x + rect.size.x):
				if CityConfig.district_for_cell(gx, gz) != district_id:
					continue
				if is_cell_free(gx, gz, district_id):
					candidates.append(Vector2i(gx, gz))
	if candidates.is_empty():
		return [-1, -1]
	candidates.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		var da: int = (a.x - anchor.x) * (a.x - anchor.x) + (a.y - anchor.y) * (a.y - anchor.y)
		var db: int = (b.x - anchor.x) * (b.x - anchor.x) + (b.y - anchor.y) * (b.y - anchor.y)
		if da != db:
			return da < db
		if a.y != b.y:
			return a.y < b.y
		return a.x < b.x
	)
	var chosen: Vector2i = candidates[0]
	return [chosen.x, chosen.y]


func free_cell_count(district_id: String) -> int:
	var n: int = 0
	for rect: Rect2i in CityConfig.district_rects(district_id):
		for gz: int in range(rect.position.y, rect.position.y + rect.size.y):
			for gx: int in range(rect.position.x, rect.position.x + rect.size.x):
				if is_cell_free(gx, gz, district_id):
					n += 1
	return n


func generate_id() -> String:
	var crypto: Crypto = Crypto.new()
	var bytes: PackedByteArray = crypto.generate_random_bytes(6)
	var suffix: String = bytes.hex_encode()
	var candidate: String = "prj_" + suffix
	var guard: int = 0
	while _by_id.has(candidate) and guard < 32:
		guard += 1
		bytes = crypto.generate_random_bytes(6)
		candidate = "prj_" + bytes.hex_encode()
	while _by_id.has(candidate) or _reserved_id(candidate):
		guard += 1
		candidate = "prj_" + crypto.generate_random_bytes(6).hex_encode() + str(guard)
	return candidate


func _reserved_id(candidate: String) -> bool:
	return candidate == "prj_3f8a1c6d9b20" or candidate == "prj_9b2e5d7a1c40" or candidate == "prj_5c7d2e9f4a10"


func _as_string_array(value: Variant) -> Array[String]:
	var arr: Array[String] = []
	if value is Array:
		for v: Variant in (value as Array):
			arr.append(str(v))
	return arr


func create_project(params: Dictionary) -> Dictionary:
	var project_name: String = str(params.get("name", "")).strip_edges()
	if project_name == "":
		return {"ok": false, "error": "name_empty", "model": null}
	var project_kind: String = str(params.get("kind", "software"))
	if not VisualCatalog.is_valid_kind(project_kind):
		return {"ok": false, "error": "kind_invalid", "model": null}
	var project_status: String = str(params.get("status", "idea"))
	if not StatusMap.is_valid(project_status):
		return {"ok": false, "error": "status_invalid", "model": null}
	var district: String = str(params.get("district_id", VisualCatalog.kind_suggested_district(project_kind)))
	if not CityConfig.DISTRICTS.has(district):
		return {"ok": false, "error": "district_invalid", "model": null}
	var chosen: Array[int] = [-1, -1]
	var has_explicit: bool = params.has("grid_pos") and params.get("grid_pos") != null
	if has_explicit:
		var raw_grid: Variant = params.get("grid_pos")
		if raw_grid is Array and (raw_grid as Array).size() == 2:
			var g: Array = raw_grid as Array
			var gx: int = int(g[0])
			var gz: int = int(g[1])
			if CityConfig.district_contains(district, Vector2i(gx, gz)) and is_cell_free(gx, gz, district):
				chosen = [gx, gz]
	if chosen[0] < 0:
		var preferred: Vector2i = Vector2i(-1, -1)
		if params.has("preferred_grid"):
			var pg: Variant = params.get("preferred_grid")
			if pg is Vector2i:
				preferred = pg as Vector2i
		chosen = find_nearest_free(district, preferred)
	if chosen[0] < 0:
		return {"ok": false, "error": "no_free_cell", "model": null}
	var m: ProjectModel = ProjectModel.new()
	m.id = generate_id()
	m.name = project_name
	m.short_name = str(params.get("short_name", project_name.left(8))).strip_edges()
	if m.short_name == "":
		m.short_name = project_name.left(8)
	m.kind = project_kind
	m.status = project_status
	m.district_id = district
	m.grid_pos = [chosen[0], chosen[1]]
	m.summary = str(params.get("summary", ""))
	m.next_action = str(params.get("next_action", ""))
	m.progress = params.get("progress", null)
	m.tags = _as_string_array(params.get("tags", []))
	m.due_date = str(params.get("due_date", ""))
	m.dependencies = _as_string_array(params.get("dependencies", []))
	m.manual_overrides = {}
	if bool(params.get("manual_status", false)):
		m.manual_overrides["status"] = true
	var variant: String = str(params.get("variant", ""))
	if variant != "":
		m.extensions["visual"] = {"variant": variant}
	var path: String = str(params.get("path", "")).strip_edges()
	var url: String = str(params.get("url", "")).strip_edges()
	if path.begins_with("http://") or path.begins_with("https://"):
		if url == "":
			url = path
		path = ""
	if url != "" and not (url.begins_with("http://") or url.begins_with("https://")):
		return {"ok": false, "error": "url_invalid", "model": null}
	var bindings_in: Array = params.get("bindings", []) as Array
	for b: Variant in bindings_in:
		if b is Dictionary:
			var bd: Dictionary = (b as Dictionary).duplicate(true)
			var src: String = str(bd.get("source", ""))
			var eid: String = str(bd.get("external_id", ""))
			if src != "" and eid != "" and find_by_binding(src, eid) == null:
				m.bindings.append(bd)
	if path != "":
		if find_by_binding("local_dir", path) != null:
			return {"ok": false, "error": "path_already_bound", "model": null}
		m.extensions["fs"] = Capabilities.probe_directory(path)
	var has_local_binding: bool = false
	for b: Dictionary in m.bindings:
		if str(b.get("source", "")) == "local_dir":
			has_local_binding = true
	if path != "" and not has_local_binding:
		m.bindings.append({"source": "local_dir", "external_id": path})
	if url != "":
		var fs_info: Dictionary = {}
		var raw_fs: Variant = m.extensions.get("fs", null)
		if raw_fs is Dictionary:
			fs_info = (raw_fs as Dictionary).duplicate(true)
		fs_info["url"] = url
		if not fs_info.has("path"):
			fs_info["path"] = ""
		fs_info["capabilities"] = Capabilities.detect(fs_info, Platform.is_web())
		m.extensions["fs"] = fs_info
	var add_res: Dictionary = add_model(m)
	if not bool(add_res.get("ok", false)):
		return {"ok": false, "error": str(add_res.get("error", "add_failed")), "model": null}
	return {"ok": true, "error": "", "model": m}


func create_from_discovery(item: Dictionary, district_override: String = "") -> Dictionary:
	var path: String = str(item.get("path", "")).strip_edges()
	var is_virtual: bool = bool(item.get("virtual", false))
	if not is_virtual and path != "" and find_by_binding("local_dir", path) != null:
		return {"ok": false, "error": "already_bound", "model": null}
	var kind: String = str(item.get("kind", "software"))
	if not VisualCatalog.is_valid_kind(kind):
		kind = "software"
	if kind == "landmark":
		kind = "software"
	var district: String = district_override.strip_edges()
	if district == "":
		district = str(item.get("district_id", ""))
	if district == "" or not CityConfig.DISTRICTS.has(district):
		district = VisualCatalog.kind_suggested_district(kind)
	if district == "civic":
		# 新发现默认落到工具区，不占用市政中枢；用户可在换区下拉中明确选其他区。
		district = "tools"
	var name_text: String = str(item.get("name", "新项目")).strip_edges()
	if name_text == "":
		name_text = "新项目"
	var summary_text: String = ("来自在线灵感模板：%s。安置后可补充简介与下一步行动。" if is_virtual else "由本地目录扫描发现的真实项目：%s。安置后请补充简介与下一步行动。") % name_text
	var params: Dictionary = {
		"name": name_text,
		"short_name": name_text.left(8),
		"kind": kind,
		"status": "idea",
		"district_id": district,
		"summary": summary_text,
		"next_action": "确认项目定位，补充简介与下一步行动",
		"progress": null,
		"tags": ["灵感模板"] if is_virtual else ["本地发现"],
		"path": "" if is_virtual else path,
		"bindings": [] if is_virtual else [{"source": "local_dir", "external_id": path}],
	}
	if item.has("url") and str(item.get("url", "")).strip_edges() != "":
		params["url"] = str(item.get("url", "")).strip_edges()
	if item.get("fs") is Dictionary:
		params["fs"] = (item.get("fs") as Dictionary).duplicate(true)
	var res: Dictionary = create_project(params)
	if bool(res.get("ok", false)):
		var created: ProjectModel = res.get("model") as ProjectModel
		if item.get("fs") is Dictionary:
			created.set_fs_info(item.get("fs") as Dictionary)
			# 让 fs 能力以目录事实重新推导，避免 fixture 与字段矛盾。
			created.fs()["capabilities"] = Capabilities.detect(created.fs(), Platform.is_web())
		_rebuild_occupancy()
	return res


func rename_project(project_id: String, new_name: String, new_short_name: String = "") -> bool:
	var m: ProjectModel = get_project(project_id)
	if m == null:
		return false
	var clean_name: String = new_name.strip_edges()
	if clean_name == "":
		return false
	m.name = clean_name
	if new_short_name.strip_edges() != "":
		m.short_name = new_short_name.strip_edges()
	else:
		m.short_name = clean_name.left(8)
	m.manual_overrides["name"] = true
	return true


func find_by_binding(source: String, external_id: String) -> ProjectModel:
	var wanted: String = _norm_path(external_id) if source == "local_dir" else external_id
	for m: ProjectModel in models:
		for b: Dictionary in m.bindings:
			if str(b.get("source", "")) != source:
				continue
			var eid: String = str(b.get("external_id", ""))
			if source == "local_dir":
				if _norm_path(eid) == wanted:
					return m
			elif eid == external_id:
				return m
	return null


func find_by_orca_key(project_key: String) -> ProjectModel:
	var direct: ProjectModel = find_by_binding("orca", project_key)
	if direct != null:
		return direct
	# 兼容旧数据：从 extensions.orca.source_key 反查。
	for m: ProjectModel in models:
		var orca: Dictionary = m.orca()
		if str(orca.get("source_key", "")) == project_key:
			return m
	return null


static func _norm_path(path: String) -> String:
	var p: String = path.replace("/", "\\").strip_edges()
	while p.ends_with("\\") and p.length() > 3:
		p = p.left(p.length() - 1)
	return p.to_lower()


func add_dependency(from_id: String, to_id: String) -> bool:
	if from_id == to_id or not contains(from_id) or not contains(to_id):
		return false
	var m: ProjectModel = get_project(from_id)
	if m == null or m.dependencies.has(to_id):
		return false
	m.dependencies.append(to_id)
	return true


func remove_dependency(from_id: String, to_id: String) -> bool:
	var m: ProjectModel = get_project(from_id)
	if m == null or not m.dependencies.has(to_id):
		return false
	m.dependencies.erase(to_id)
	return true


func dependency_edges() -> Array[Dictionary]:
	var edges: Array[Dictionary] = []
	var seen: Dictionary = {}
	for m: ProjectModel in models:
		for dep: String in m.dependencies:
			if dep == m.id or not contains(dep):
				continue
			var key: String = "%s>%s" % [m.id, dep]
			if seen.has(key):
				continue
			seen[key] = true
			edges.append({"from": m.id, "to": dep})
	return edges


func summary_counts() -> Dictionary:
	var counts: Dictionary = {"total": models.size()}
	for status: String in StatusMap.STATUS_ORDER:
		counts[status] = 0
	for m: ProjectModel in models:
		if counts.has(m.status):
			counts[m.status] = int(counts[m.status]) + 1
	return counts


func filter_models(query: String, status_filter: String = "all") -> Array[ProjectModel]:
	var q: String = query.strip_edges().to_lower()
	var result: Array[ProjectModel] = []
	for m: ProjectModel in models:
		if status_filter != "" and status_filter != "all" and m.status != status_filter:
			continue
		if q == "":
			result.append(m)
			continue
		var haystack: String = (m.name + " " + m.short_name + " " + m.summary + " " + m.next_action + " " + " ".join(PackedStringArray(m.tags)) + " " + VisualCatalog.kind_label(m.kind) + " " + CityConfig.district_name(m.district_id)).to_lower()
		for it: Dictionary in m.orca_items():
			haystack += " " + str(it.get("title", "")) + " " + str(it.get("body", ""))
		if haystack.contains(q):
			result.append(m)
	return result


func save_to_store(store: CityStore) -> int:
	return store.save_projects(models)


func load_from_store(store: CityStore) -> Array[String]:
	var doc: Dictionary = store.load_projects_document()
	if not bool(doc.get("ok", false)):
		var errs: Array[String] = []
		var raw_errs: Variant = doc.get("errors", [])
		if raw_errs is Array:
			for e: Variant in (raw_errs as Array):
				errs.append(str(e))
		errors = errs.duplicate()
		return errs
	var loaded_raw: Variant = doc.get("models", [])
	var loaded_models: Array[ProjectModel] = []
	if loaded_raw is Array:
		for raw: Variant in (loaded_raw as Array):
			if raw is ProjectModel:
				loaded_models.append(raw as ProjectModel)
	var errs2: Array[String] = load_models(loaded_models)
	return errs2
