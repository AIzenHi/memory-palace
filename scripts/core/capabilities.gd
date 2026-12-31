class_name Capabilities
extends RefCounted

## 能力检测：只根据真实目录标记推断可执行动作。
## 有启动脚本才有 launch_script；有 project.godot 才有 open_godot；无路径就没有 open_dir。

const ALL: Array[String] = ["open_dir", "launch_script", "open_godot", "open_url"]
const LAUNCH_BAD_PARTS: Array[String] = [
	"shots", "selftest", "test", "build", "install", "deploy", "stop", "kill", "restart", "uninstall", "clean",
]
const LAUNCH_GOOD_PARTS: Array[String] = ["开始", "启动", "start", "play", "launch", "game", "游戏"]


static func detect(fs: Dictionary, web_mode: bool = false) -> Array[String]:
	var result: Array[String] = []
	var path: String = str(fs.get("path", "")).strip_edges()
	# Web 版没有本机目录/进程，只保留纯 URL 能力（open_url）。
	if not web_mode:
		if path != "":
			result.append("open_dir")
		if bool(fs.get("has_godot", false)) and path != "":
			result.append("open_godot")
		if str(fs.get("launch_script", "")).strip_edges() != "" and path != "":
			result.append("launch_script")
	if str(fs.get("url", "")).strip_edges() != "":
		result.append("open_url")
	return result


static func detect_all() -> Array[String]:
	return ALL.duplicate()


static func pick_launch_script(names: Array[String]) -> String:
	var scored: Array[Dictionary] = []
	for n: String in names:
		var low: String = n.to_lower()
		var bad: bool = false
		for b: String in LAUNCH_BAD_PARTS:
			if low.contains(b):
				bad = true
				break
		if bad:
			continue
		var score: int = 0
		if low.contains("开始游戏"):
			score += 120
		elif low.contains("开始"):
			score += 100
		if low.begins_with("启动"):
			score += 95
		elif low.contains("启动"):
			score += 85
		if low == "start.bat" or low == "start.cmd" or low.begins_with("start_"):
			score += 80
		elif low.begins_with("start") or low.contains("launch"):
			score += 60
		if low.contains("play") or low.contains("game") or low.contains("游戏"):
			score += 40
		var has_other_good: bool = false
		for g: String in LAUNCH_GOOD_PARTS:
			if low.contains(g):
				has_other_good = true
				break
		if score == 0 and has_other_good:
			score = 30
		scored.append({"name": n, "score": score})
	if scored.is_empty():
		return ""
	scored.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var sa: int = int(a.get("score", 0))
		var sb: int = int(b.get("score", 0))
		if sa != sb:
			return sa > sb
		return str(a.get("name", "")) < str(b.get("name", ""))
	)
	return str((scored[0] as Dictionary).get("name", ""))


static func probe_directory(path: String) -> Dictionary:
	var clean_path: String = path.strip_edges()
	var info: Dictionary = {
		"path": clean_path,
		"exists": false,
		"size_mb": 0.0,
		"has_godot": false,
		"has_git": false,
		"has_package": false,
		"launch_script": "",
		"markers": [],
		"capabilities": [],
	}
	if clean_path == "":
		return info
	var exists: bool = DirAccess.dir_exists_absolute(clean_path)
	info["exists"] = exists
	if not exists:
		return info
	var markers: Array[String] = []
	var file_checks: Array[String] = ["project.godot", "package.json", "README.md", "index.html"]
	for f: String in file_checks:
		var full: String = clean_path.path_join(f)
		if FileAccess.file_exists(full):
			markers.append(f)
	if DirAccess.dir_exists_absolute(clean_path.path_join(".git")) or FileAccess.file_exists(clean_path.path_join(".git")):
		markers.append(".git")
	info["has_git"] = markers.has(".git")
	info["has_godot"] = markers.has("project.godot")
	info["has_package"] = markers.has("package.json")
	var scripts: Array[String] = []
	var dir: DirAccess = DirAccess.open(clean_path)
	if dir != null:
		dir.list_dir_begin()
		var entry: String = dir.get_next()
		while entry != "":
			if not dir.current_is_dir():
				var low_ext: String = entry.get_extension().to_lower()
				if low_ext == "cmd" or low_ext == "bat":
					scripts.append(entry)
			entry = dir.get_next()
		dir.list_dir_end()
	var launch: String = pick_launch_script(scripts)
	if launch != "":
		info["launch_script"] = launch
		markers.append(launch)
	info["markers"] = markers
	info["capabilities"] = detect(info)
	return info


static func refresh_project_fs(project: ProjectModel) -> Dictionary:
	if project == null:
		return {}
	var old_fs: Dictionary = project.fs()
	var path: String = str(old_fs.get("path", ""))
	if path == "":
		# 无本地路径的项目允许保留纯 URL 能力，但不臆造 open_dir。
		var minimal: Dictionary = {
			"path": "",
			"exists": false,
			"has_godot": false,
			"launch_script": "",
		}
		if old_fs.has("url"):
			minimal["url"] = old_fs.get("url")
		minimal["capabilities"] = detect(minimal, Platform.is_web())
		return minimal
	var probed: Dictionary = probe_directory(path)
	probed["capabilities"] = detect(probed, Platform.is_web())
	project.set_fs_info(probed)
	return probed
