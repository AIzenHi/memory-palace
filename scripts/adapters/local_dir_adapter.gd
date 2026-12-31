class_name LocalDirAdapter
extends ProjectAdapter

## 本地目录扫描适配器（只读）。
## 严格黑名单 + glob 排除；已绑定目录走增量匹配；未绑定且未忽略的目录只进「新发现」队列。

const DEFAULT_EXCLUDE_NAMES: Array[String] = [
	"_archive", "_verify", "__pycache__", ".git", "node_modules", ".godot", "记忆宫殿", "记忆宫殿沙盘",
]
const DEFAULT_EXCLUDE_GLOBS: Array[String] = [
	"KEmulator*", "*backup*", "*备份*", "*_verify*", "*_archive*", "_*", "~*", "*.tmp",
]

const CONTENT_HINTS: Array[String] = [
	"小说", "笑话", "comic", "video", "weibo", "xhs", "短片", "讲解", "舞蹈", "内容",
	"reel", "intro", "动画", "国富论", "理想国", "小狗钱钱", "血酬", "鬼谷子", "聊斋", "寓言",
]
const TOOL_HINTS: Array[String] = [
	"tool", "工具", "sentinel", "server", "infra", "bridge", "proxy", "cli", "编辑器", "改造",
]
const STUDY_HINTS: Array[String] = ["study", "learn", "exam", "知识", "学习", "笔记", "课程"]


func _init() -> void:
	adapter_id = "local_dir"
	display_name = "本地目录扫描"


func fetch(config: Dictionary, registry: Registry) -> Dictionary:
	var result: Dictionary = empty_result()
	if not bool(config.get("enabled", true)):
		return result
	var discovered: Array[Dictionary] = []
	var matched: Array[Dictionary] = []
	var errors: Array[String] = []
	var exclude_names: Array[String] = _to_string_array(config.get("exclude_names", DEFAULT_EXCLUDE_NAMES))
	var exclude_globs: Array[String] = _to_string_array(config.get("exclude_globs", DEFAULT_EXCLUDE_GLOBS))
	var ignored: Array[String] = _to_string_array(config.get("ignored", []))
	var roots_raw: Variant = config.get("roots", [])
	var roots: Array[String] = []
	if roots_raw is Array:
		for r: Variant in (roots_raw as Array):
			if r is String:
				roots.append(r as String)
			elif r is Dictionary:
				var rp: String = str((r as Dictionary).get("path", ""))
				if rp != "":
					roots.append(rp)
	for root: String in roots:
		var clean_root: String = root.strip_edges()
		if clean_root == "":
			continue
		if not DirAccess.dir_exists_absolute(clean_root):
			errors.append("root_missing:%s" % clean_root)
			continue
		var dir: DirAccess = DirAccess.open(clean_root)
		if dir == null:
			errors.append("root_open_failed:%s" % clean_root)
			continue
		var child_dirs: Array[String] = []
		dir.list_dir_begin()
		var entry: String = dir.get_next()
		while entry != "":
			if dir.current_is_dir() and not entry.begins_with("."):
				child_dirs.append(entry)
			entry = dir.get_next()
		dir.list_dir_end()
		child_dirs.sort()
		for child: String in child_dirs:
			var child_path: String = clean_root.path_join(child)
			if is_excluded_name(child, exclude_names, exclude_globs):
				continue
			if is_ignored_path(child, child_path, ignored):
				continue
			var fs_info: Dictionary = Capabilities.probe_directory(child_path)
			if not bool(fs_info.get("exists", false)):
				continue
			var suggestion: Dictionary = suggest_kind(child, fs_info)
			var bound: ProjectModel = null
			if registry != null:
				bound = registry.find_by_binding("local_dir", child_path)
			if bound != null:
				matched.append({
					"project_id": bound.id,
					"project_name": bound.name,
					"name": child,
					"path": child_path,
					"kind": bound.kind,
					"fs": fs_info,
					"source_root": clean_root,
					"dirty": false,
				})
				continue
			discovered.append({
				"name": child,
				"path": child_path,
				"kind": str(suggestion.get("kind", "software")),
				"district_id": str(suggestion.get("district_id", "tools")),
				"fs": fs_info,
				"markers": fs_info.get("markers", []),
				"capabilities": fs_info.get("capabilities", []),
				"source_root": clean_root,
			})
	result["discovered"] = discovered
	result["matched"] = matched
	result["errors"] = errors
	return result


static func _to_string_array(value: Variant) -> Array[String]:
	var arr: Array[String] = []
	if value is Array:
		for v: Variant in (value as Array):
			arr.append(str(v))
	return arr


static func is_excluded_name(item_name: String, exclude_names: Array[String], exclude_globs: Array[String]) -> bool:
	var low: String = item_name.to_lower()
	for n: String in exclude_names:
		if low == n.to_lower():
			return true
	for pattern: String in exclude_globs:
		if pattern == "":
			continue
		if item_name.matchn(pattern) or low.matchn(pattern.to_lower()):
			return true
	return false


static func is_ignored_path(item_name: String, full_path: String, ignored: Array[String]) -> bool:
	var norm_path: String = full_path.replace("/", "\\").strip_edges().to_lower()
	for raw: String in ignored:
		var ig: String = raw.strip_edges()
		if ig == "":
			continue
		var low: String = ig.to_lower()
		if low == item_name.to_lower():
			return true
		if low.replace("/", "\\") == norm_path:
			return true
	return false


static func suggest_kind(item_name: String, fs_info: Dictionary) -> Dictionary:
	var low: String = item_name.to_lower()
	var kind: String = "software"
	if bool(fs_info.get("has_godot", false)):
		kind = "game"
	else:
		var found_tool: bool = false
		for hint: String in TOOL_HINTS:
			if low.contains(hint):
				found_tool = true
				break
		var found_content: bool = false
		for hint: String in CONTENT_HINTS:
			if low.contains(hint):
				found_content = true
				break
		var found_study: bool = false
		for hint: String in STUDY_HINTS:
			if low.contains(hint):
				found_study = true
				break
		if found_study:
			kind = "study"
		elif found_content:
			kind = "content"
		elif found_tool:
			kind = "tool"
		elif bool(fs_info.get("has_package", false)):
			kind = "software"
		else:
			kind = "software"
	var district: String = "tools"
	match kind:
		"game":
			district = "games"
		"study":
			district = "study"
		"content":
			district = "content"
		_:
			district = "tools"
	return {"kind": kind, "district_id": district}
