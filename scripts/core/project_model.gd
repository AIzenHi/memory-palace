class_name ProjectModel
extends RefCounted

## 统一项目模型（UPM）。所有字段显式类型；未知顶层字段进入 extra_fields，
## 反序列化后再序列化原样保留，供后续版本与外部适配器扩展。

const KIND_FALLBACK: String = "game"
const STATUS_FALLBACK: String = "idea"
const KNOWN_KEYS: Array[String] = [
	"id", "name", "short_name", "kind", "status", "district_id", "grid_pos",
	"summary", "next_action", "progress", "tags", "due_date", "dependencies",
	"manual_overrides", "extensions", "bindings",
]

var id: String = ""
var name: String = ""
var short_name: String = ""
var kind: String = "game"
var status: String = "idea"
var district_id: String = "games"
var grid_pos: Array[int] = [0, 0]
var summary: String = ""
var next_action: String = ""
var progress: Variant = null
var tags: Array[String] = []
var due_date: String = ""
var dependencies: Array[String] = []
var manual_overrides: Dictionary = {}
var extensions: Dictionary = {}
var bindings: Array[Dictionary] = []
var extra_fields: Dictionary = {}
var load_errors: Array[String] = []


static func from_dict(raw: Dictionary) -> ProjectModel:
	var m: ProjectModel = ProjectModel.new()
	m.load_errors.clear()
	m.id = str(raw.get("id", ""))
	m.name = str(raw.get("name", ""))
	m.short_name = str(raw.get("short_name", ""))
	m.kind = str(raw.get("kind", KIND_FALLBACK))
	m.status = str(raw.get("status", STATUS_FALLBACK))
	m.district_id = str(raw.get("district_id", ""))
	m.summary = str(raw.get("summary", ""))
	m.next_action = str(raw.get("next_action", ""))
	m.progress = raw.get("progress", null)
	m.due_date = str(raw.get("due_date", ""))
	m.tags = _to_string_array(raw.get("tags", []))
	m.dependencies = _to_string_array(raw.get("dependencies", []))
	m.manual_overrides = _to_dict(raw.get("manual_overrides", {}))
	m.extensions = _to_dict(raw.get("extensions", {}))
	m.extra_fields = {}
	for key: Variant in raw.keys():
		var k: String = str(key)
		if not KNOWN_KEYS.has(k):
			var v: Variant = raw.get(key)
			if v is Dictionary or v is Array:
				m.extra_fields[k] = (v as Variant).duplicate(true)
			else:
				m.extra_fields[k] = v
	# grid_pos: 允许 JSON 数字（int/float）并归一化为 2 个 int。
	var gp: Variant = raw.get("grid_pos", null)
	var parsed: Array[int] = []
	var grid_ok: bool = false
	if gp is Array:
		var arr: Array = gp as Array
		if arr.size() == 2 and _is_number(arr[0]) and _is_number(arr[1]):
			parsed.append(int(arr[0]))
			parsed.append(int(arr[1]))
			grid_ok = true
	if grid_ok:
		m.grid_pos = parsed
	else:
		m.grid_pos = [0, 0]
		if gp != null:
			m.load_errors.append("grid_pos_invalid")
	# tags: also accept comma-separated string for hand-edited files.
	if raw.get("tags", null) is String:
		var tag_str: String = str(raw.get("tags", ""))
		var split_tags: Array[String] = []
		for part: String in tag_str.split(",", false):
			var t: String = part.strip_edges()
			if t != "":
				split_tags.append(t)
		m.tags = split_tags
	# bindings: keep dictionaries only, unknown keys inside preserved.
	var raw_bindings: Variant = raw.get("bindings", [])
	var parsed_bindings: Array[Dictionary] = []
	if raw_bindings is Array:
		for b: Variant in (raw_bindings as Array):
			if b is Dictionary:
				parsed_bindings.append((b as Dictionary).duplicate(true))
			else:
				m.load_errors.append("binding_not_object")
	else:
		m.load_errors.append("bindings_not_array")
	m.bindings = parsed_bindings
	_normalize_orca_numbers(m.extensions)
	if m.tags.size() > 0 and raw.get("tags", null) is String:
		pass
	return m


## JSON 解析会把整数读成 float；Orca 的 Item 编号统一回 int，界面显示与断言都更干净。
static func _normalize_orca_numbers(ext: Dictionary) -> void:
	if not ext.has("orca"):
		return
	var raw_orca: Variant = ext.get("orca")
	if not (raw_orca is Dictionary):
		return
	var orca: Dictionary = raw_orca as Dictionary
	var pid: Variant = orca.get("primary_item_id", null)
	if pid is float and is_equal_approx(float(pid), roundf(float(pid))):
		orca["primary_item_id"] = int(pid)
	var raw_items: Variant = orca.get("items", [])
	if raw_items is Array:
		for raw_it: Variant in (raw_items as Array):
			if raw_it is Dictionary:
				var it: Dictionary = raw_it as Dictionary
				var iid: Variant = it.get("id", null)
				if iid is float and is_equal_approx(float(iid), roundf(float(iid))):
					it["id"] = int(iid)


static func _is_number(v: Variant) -> bool:
	return v is int or v is float


static func _to_string_array(value: Variant) -> Array[String]:
	var result: Array[String] = []
	if value is Array:
		for item: Variant in (value as Array):
			if item is String:
				result.append(item as String)
			else:
				result.append(str(item))
	return result


static func _to_dict(value: Variant) -> Dictionary:
	if value is Dictionary:
		return (value as Dictionary).duplicate(true)
	return {}


func to_dict() -> Dictionary:
	var out: Dictionary = {}
	# 未知顶层字段先写入，已知字段覆盖；未知字段内部保持原值与结构。
	for key: Variant in extra_fields.keys():
		var k: String = str(key)
		var v: Variant = extra_fields[key]
		if v is Dictionary or v is Array:
			out[k] = (v as Variant).duplicate(true)
		else:
			out[k] = v
	out["id"] = id
	out["name"] = name
	out["short_name"] = short_name
	out["kind"] = kind
	out["status"] = status
	out["district_id"] = district_id
	out["grid_pos"] = grid_pos.duplicate()
	out["summary"] = summary
	out["next_action"] = next_action
	out["progress"] = progress
	out["tags"] = tags.duplicate()
	out["due_date"] = due_date
	out["dependencies"] = dependencies.duplicate()
	out["manual_overrides"] = manual_overrides.duplicate(true)
	out["extensions"] = extensions.duplicate(true)
	var bindings_copy: Array = []
	for b: Dictionary in bindings:
		bindings_copy.append(b.duplicate(true))
	out["bindings"] = bindings_copy
	return out


func validate() -> Array[String]:
	var errors: Array[String] = []
	for e: String in load_errors:
		errors.append(e)
	if id.strip_edges() == "":
		errors.append("id_empty")
	elif not id.begins_with("prj_"):
		errors.append("id_prefix_invalid")
	if name.strip_edges() == "":
		errors.append("name_empty")
	if not VisualCatalog.is_valid_kind(kind):
		errors.append("kind_invalid")
	if not StatusMap.is_valid(status):
		errors.append("status_invalid")
	if district_id == "" or not CityConfig.DISTRICTS.has(district_id):
		errors.append("district_invalid")
	if grid_pos.size() != 2:
		errors.append("grid_pos_size")
	else:
		if grid_pos[0] < 0 or grid_pos[0] >= CityConfig.GRID_SIZE or grid_pos[1] < 0 or grid_pos[1] >= CityConfig.GRID_SIZE:
			errors.append("grid_pos_out_of_bounds")
	if progress != null:
		if not _is_number(progress):
			errors.append("progress_not_number")
		else:
			var p: float = float(progress)
			if p < 0.0 or p > 100.0:
				errors.append("progress_out_of_range")
	if due_date != "" and not _looks_like_date(due_date):
		errors.append("due_date_invalid")
	if manual_overrides is Dictionary:
		pass
	else:
		errors.append("manual_overrides_not_object")
	if extensions is Dictionary:
		pass
	else:
		errors.append("extensions_not_object")
	var seen_dep: Dictionary = {}
	for dep: String in dependencies:
		if dep == id:
			errors.append("dependency_self")
		if seen_dep.has(dep):
			errors.append("dependency_duplicate")
		seen_dep[dep] = true
	return errors


static func _looks_like_date(text: String) -> bool:
	var re: RegEx = RegEx.new()
	if re.compile("^\\d{4}-\\d{2}-\\d{2}$") != OK:
		return false
	if re.search(text) == null:
		return false
	var parts: PackedStringArray = text.split("-")
	var y: int = int(parts[0])
	var mo: int = int(parts[1])
	var d: int = int(parts[2])
	if mo < 1 or mo > 12 or d < 1 or d > 31:
		return false
	if y < 2000 or y > 2100:
		return false
	return true


func is_valid() -> bool:
	return validate().is_empty()


func display_short_name(max_len: int = 8) -> String:
	var base: String = short_name.strip_edges()
	if base == "":
		base = name.strip_edges()
	if base.length() > max_len:
		return base.left(max_len)
	return base


func has_progress() -> bool:
	return progress != null and _is_number(progress)


func progress_value() -> float:
	if has_progress():
		return clampf(float(progress), 0.0, 100.0)
	return 0.0


func set_progress(value: Variant, manual: bool = true) -> void:
	if value == null:
		progress = null
	elif _is_number(value):
		progress = clampf(float(value), 0.0, 100.0)
	else:
		return
	if manual:
		manual_overrides["progress"] = true


func set_status(new_status: String, manual: bool = true) -> bool:
	if not StatusMap.is_valid(new_status):
		return false
	status = new_status
	if manual:
		manual_overrides["status"] = true
	return true


func set_next_action(text: String, manual: bool = true) -> void:
	next_action = text
	if manual:
		manual_overrides["next_action"] = true


func set_summary(text: String, manual: bool = true) -> void:
	summary = text
	if manual:
		manual_overrides["summary"] = true


func is_locked(field: String) -> bool:
	return manual_overrides.has(field)


func clear_lock(field: String) -> void:
	manual_overrides.erase(field)


func find_binding(source: String, external_id: String = "") -> Dictionary:
	var wanted: String = _norm_path(external_id) if source == "local_dir" else external_id
	for b: Dictionary in bindings:
		if str(b.get("source", "")) != source:
			continue
		var eid: String = str(b.get("external_id", ""))
		if external_id == "":
			return b
		if source == "local_dir":
			if _norm_path(eid) == wanted:
				return b
		elif eid == external_id:
			return b
	return {}


static func _norm_path(path: String) -> String:
	var p: String = path.replace("/", "\\").strip_edges()
	while p.ends_with("\\") and p.length() > 3:
		p = p.left(p.length() - 1)
	return p.to_lower()


func fs() -> Dictionary:
	var raw: Variant = extensions.get("fs", {})
	if raw is Dictionary:
		return raw as Dictionary
	return {}


func fs_path() -> String:
	return str(fs().get("path", ""))


func visual_variant() -> String:
	var vis: Variant = extensions.get("visual", {})
	if vis is Dictionary:
		return str((vis as Dictionary).get("variant", ""))
	return ""


func orca() -> Dictionary:
	var raw: Variant = extensions.get("orca", {})
	if raw is Dictionary:
		return raw as Dictionary
	return {}


func orca_items() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var raw: Variant = orca().get("items", [])
	if raw is Array:
		for item: Variant in (raw as Array):
			if item is Dictionary:
				result.append(item as Dictionary)
	return result


## 种子/截图预填的示例 Orca 数据（is_demo=true）在 UI 上显示「示例」徽章；
## 真实 Orca 同步成功后 aggregate_items 会清除该标记。
func orca_is_demo() -> bool:
	var o: Dictionary = orca()
	if bool(o.get("is_demo", false)):
		return true
	for item: Dictionary in orca_items():
		if bool(item.get("is_demo", false)):
			return true
	return false


func set_fs_info(info: Dictionary) -> void:
	var current: Dictionary = fs().duplicate(true)
	current.merge(info, true)
	extensions["fs"] = current


func primary_orca_binding() -> Dictionary:
	return find_binding("orca")


func to_json_text() -> String:
	return JSON.stringify(to_dict(), "  ")
