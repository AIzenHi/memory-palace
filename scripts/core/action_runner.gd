class_name ActionRunner
extends RefCounted

## 能力动作执行器。dry_run=true 时只返回成功结构并记录调用，绝不启动任何外部进程。
## 自测与截图模式由 main.gd 强制 dry_run=true。

var dry_run: bool = false
var calls: Array[Dictionary] = []
var godot_executable_override: String = ""
const LAUNCH_UNSAFE_CHARS: Array[String] = ["&", "|", "^", "%", "<", ">", "\"", "\r", "\n"]


func capabilities_for(project: ProjectModel, web_mode_override: int = -1) -> Array[String]:
	if project == null:
		return []
	var web: bool = Platform.is_web() if web_mode_override < 0 else web_mode_override == 1
	var caps: Array[String] = Capabilities.detect(project.fs(), web)
	# 防止手改 extensions.fs.capabilities 与事实不符：始终以字段重新推导。
	return caps


func can(project: ProjectModel, capability: String, web_mode_override: int = -1) -> bool:
	return capabilities_for(project, web_mode_override).has(capability)


func run_capability(project: ProjectModel, capability: String) -> Dictionary:
	match capability:
		"open_dir":
			return open_dir(project)
		"open_url":
			return open_url(project)
		"launch_script":
			return launch_script(project)
		"open_godot":
			return open_godot(project)
		_:
			return _fail(capability, "", "unknown_capability")


func open_dir(project: ProjectModel) -> Dictionary:
	var action_name: String = "open_dir"
	if project == null:
		return _fail(action_name, "", "project_null")
	if not can(project, action_name):
		return _fail(action_name, project.id, "capability_missing")
	var path: String = project.fs_path()
	if path.strip_edges() == "":
		return _fail(action_name, project.id, "path_missing")
	if dry_run:
		return _record_ok(action_name, project.id, path)
	if not DirAccess.dir_exists_absolute(path):
		return _fail(action_name, project.id, "path_not_found")
	var err: int = OS.shell_open(path)
	if err != OK:
		return _fail(action_name, project.id, "shell_open_failed_%d" % err)
	return _record_ok(action_name, project.id, path)


func open_url(project: ProjectModel) -> Dictionary:
	var action_name: String = "open_url"
	if project == null:
		return _fail(action_name, "", "project_null")
	if not can(project, action_name):
		return _fail(action_name, project.id, "capability_missing")
	var url: String = str(project.fs().get("url", ""))
	if dry_run:
		return _record_ok(action_name, project.id, url)
	var err: int = OS.shell_open(url)
	if err != OK:
		return _fail(action_name, project.id, "shell_open_failed_%d" % err)
	return _record_ok(action_name, project.id, url)


## 纯函数：构造 cmd /c start "" /D <dir> cmd.exe /c <script> 启动脚本所需的命令与参数，并拦截 cmd 元字符。
## 显式让脚本在外层 start 内的 cmd /c 子壳中运行、退出即关窗，避免衍生 cmd /K 驻留。
## 对含 & | ^ % < > " 或换行符的路径直接拒绝（unsupported_path_chars）。
func build_launch_command(project: ProjectModel) -> Dictionary:
	if project == null:
		return {"ok": false, "error": "project_null", "command": "", "args": PackedStringArray(), "working_dir": "", "script_abs": ""}
	var info: Dictionary = project.fs()
	var directory: String = str(info.get("path", ""))
	var script_name: String = str(info.get("launch_script", ""))
	if directory.strip_edges() == "" or script_name.strip_edges() == "":
		return {"ok": false, "error": "launch_fields_missing", "command": "", "args": PackedStringArray(), "working_dir": "", "script_abs": ""}
	var script_abs: String = script_name
	if not script_abs.is_absolute_path() and not script_abs.contains(":\\"):
		script_abs = directory.path_join(script_name)
	for bad: String in LAUNCH_UNSAFE_CHARS:
		if directory.contains(bad) or script_abs.contains(bad):
			return {
				"ok": false,
				"error": "unsupported_path_chars",
				"command": "",
				"args": PackedStringArray(),
				"working_dir": directory,
				"script_abs": script_abs,
			}
	var args: PackedStringArray = PackedStringArray(["/c", "start", "", "/D", directory, "cmd.exe", "/c", script_abs])
	return {
		"ok": true,
		"error": "",
		"command": "cmd.exe",
		"args": args,
		"working_dir": directory,
		"script_abs": script_abs,
	}


func launch_script(project: ProjectModel) -> Dictionary:
	var action_name: String = "launch_script"
	if project == null:
		return _fail(action_name, "", "project_null")
	if not can(project, action_name):
		return _fail(action_name, project.id, "capability_missing")
	var invocation: Dictionary = build_launch_command(project)
	if not bool(invocation.get("ok", false)):
		return _fail(action_name, project.id, str(invocation.get("error", "launch_build_failed")))
	var directory: String = str(invocation.get("working_dir", ""))
	var script_abs: String = str(invocation.get("script_abs", ""))
	if dry_run:
		return _record_ok(action_name, project.id, script_abs)
	if not FileAccess.file_exists(script_abs):
		return _fail(action_name, project.id, "script_not_found")
	var args: PackedStringArray = invocation.get("args") as PackedStringArray
	var output: Array = []
	var code: int = OS.execute(str(invocation.get("command", "cmd.exe")), args, output, false)
	if code != 0:
		return _fail(action_name, project.id, "cmd_start_failed_%d" % code)
	return _record_ok(action_name, project.id, "%s /D %s cmd.exe /c %s" % [str(invocation.get("command", "cmd.exe")), directory, script_abs])


func open_godot(project: ProjectModel) -> Dictionary:
	var action_name: String = "open_godot"
	if project == null:
		return _fail(action_name, "", "project_null")
	if not can(project, action_name):
		return _fail(action_name, project.id, "capability_missing")
	var path: String = project.fs_path()
	if dry_run:
		return _record_ok(action_name, project.id, path)
	if not DirAccess.dir_exists_absolute(path):
		return _fail(action_name, project.id, "path_not_found")
	var exe: String = godot_executable_override
	if exe == "":
		exe = OS.get_executable_path()
	var args: PackedStringArray = PackedStringArray(["--path", path, "--editor"])
	var pid: int = OS.create_process(exe, args, false)
	if pid <= 0:
		return _fail(action_name, project.id, "create_process_failed")
	return _record_ok(action_name, project.id, "%s --path %s --editor" % [exe, path])


func _record_ok(action_name: String, project_id: String, detail: String) -> Dictionary:
	var rec: Dictionary = {
		"ok": true,
		"dry_run": dry_run,
		"action": action_name,
		"project_id": project_id,
		"detail": detail,
		"error": "",
	}
	calls.append(rec)
	return rec


func _fail(action_name: String, project_id: String, error: String) -> Dictionary:
	var rec: Dictionary = {
		"ok": false,
		"dry_run": dry_run,
		"action": action_name,
		"project_id": project_id,
		"detail": "",
		"error": error,
	}
	calls.append(rec)
	return rec


func last_call() -> Dictionary:
	if calls.is_empty():
		return {}
	return calls[calls.size() - 1] as Dictionary
