class_name OrcaItemAdapter
extends ProjectAdapter

## Orca Item 只读适配器：
## - 真实 CLI `orca bot item list --all --json --limit 100` 返回信封
##   {"id": "...", "ok": true, "result": {"botId": "...", "botName": "...", "items": [...], "counts": {...}}, "_meta": {...}}；
##   parse_payload 优先读 result.items，同时兼容旧 items / data / data.items / results / 顶层数组。
## - 真实 Item：uid、number、owner、title、description(null 或字符串)、status(小写下划线)、wait(字典 {text, at} 或 null)、
##   updatedAt(毫秒整数) 等；normalize_item 归一化 id=number、waits_on=wait.text、updated_at=可读时间、owner_name/chat_title。
## - 多 bot：sources.json 的 orca.bots（如 ["示例项目", "示例助手"]）逐个加 --bot 拉取并按 id/number 去重合并；
##   单个 bot 失败不影响其他 bot。默认 ["游戏开发"]，留空数组则只拉当前 bot。
## - 按 match_rules 把多个 Item 归并到同一栋楼；主 Item 定状态，其余进关联事项/里程碑；done 不单独盖楼。
## - manual_overrides.status 存在时不覆盖用户手动锁定的状态；真实同步成功后会清除示例的 is_demo 标记。
## - UI 调用时把 OS.execute 放进 Thread 并带超时保护（见 main.gd）。

func _init() -> void:
	adapter_id = "orca"
	display_name = "Orca 事项同步"


static func _text_or_empty(value: Variant) -> String:
	if value == null:
		return ""
	return str(value)


static func _epoch_ms_to_iso(epoch_ms: int) -> String:
	if epoch_ms <= 0:
		return ""
	return Time.get_datetime_string_from_unix_time(int(epoch_ms / 1000), true)


static func _cmd_quote(text: String) -> String:
	# 批处理包装脚本里 % 会展开环境变量，写成 %% 表示字面 %；双重引号内的裸引号剔除以保持参数边界。
	return "\"" + text.replace("\"", "").replace("%", "%%") + "\""


static func _read_utf8_file(path: String) -> String:
	if not FileAccess.file_exists(path):
		return ""
	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
	if f == null:
		return ""
	var buf: PackedByteArray = f.get_buffer(f.get_length())
	f.close()
	var text: String = buf.get_string_from_utf8()
	if text.begins_with("\uFEFF"):
		text = text.substr(1)
	return text


## 统一执行外部只读命令并捕获 stdout（UTF-8）。
## Windows 上 Godot OS.execute 直接捕获的字符串会按 ANSI 解码，UTF-8 中文会被破坏甚至吞掉 JSON 引号；
## 这里改用 chcp 65001 包装脚本 + 临时 stdout 文件，按原始字节 UTF-8 解码，保证真实中文输出可解析。
static func run_command_utf8(spec: Dictionary) -> Dictionary:
	var cmd: String = str(spec.get("command", "orca"))
	var args: PackedStringArray = spec.get("args", PackedStringArray()) as PackedStringArray
	var t0: int = Time.get_ticks_msec()
	if cmd.contains("\r") or cmd.contains("\n"):
		return {"rc": -1, "output": "", "stderr": "command_contains_newline", "elapsed_ms": Time.get_ticks_msec() - t0}
	for a_check: String in args:
		if a_check.contains("\r") or a_check.contains("\n"):
			return {"rc": -1, "output": "", "stderr": "command_contains_newline", "elapsed_ms": Time.get_ticks_msec() - t0}
	if OS.get_name() != "Windows":
		var output: Array = []
		var rc_other: int = OS.execute(cmd, args, output, true)
		var text_other: String = _text_or_empty(output[0]) if output.size() > 0 else ""
		return {"rc": rc_other, "output": text_other, "stderr": "", "elapsed_ms": Time.get_ticks_msec() - t0}
	var sync_dir: String = OS.get_temp_dir().path_join("mp_orca_%d_%d" % [Time.get_ticks_usec(), randi() % 100000])
	DirAccess.make_dir_recursive_absolute(sync_dir)
	var wrapper_path: String = sync_dir.path_join("run_orca.cmd")
	var out_path: String = sync_dir.path_join("stdout.txt")
	var err_path: String = sync_dir.path_join("stderr.txt")
	var line: String = "@echo off\r\nchcp 65001 >nul\r\n"
	line += _cmd_quote(cmd)
	for a: String in args:
		line += " " + _cmd_quote(a)
	line += " > " + _cmd_quote(out_path) + " 2> " + _cmd_quote(err_path) + "\r\nexit /b %ERRORLEVEL%\r\n"
	var wf: FileAccess = FileAccess.open(wrapper_path, FileAccess.WRITE)
	if wf == null:
		DirAccess.remove_absolute(sync_dir)
		return {"rc": -1, "output": "", "stderr": "wrapper_write_failed", "elapsed_ms": Time.get_ticks_msec() - t0}
	wf.store_string(line)
	wf.close()
	var sink: Array = []
	var rc: int = OS.execute("cmd.exe", PackedStringArray(["/c", wrapper_path]), sink, false)
	var out_text: String = _read_utf8_file(out_path)
	var err_text: String = _read_utf8_file(err_path)
	# 清理临时文件（仅本函数创建的唯一目录；清理失败不影响结果）。
	DirAccess.remove_absolute(out_path)
	DirAccess.remove_absolute(err_path)
	DirAccess.remove_absolute(wrapper_path)
	DirAccess.remove_absolute(sync_dir)
	return {"rc": rc, "output": out_text, "stderr": err_text, "elapsed_ms": Time.get_ticks_msec() - t0}


static func _wait_text(item: Dictionary) -> String:
	var wait_raw: Variant = item.get("wait", null)
	if wait_raw is Dictionary:
		var wt: String = _text_or_empty((wait_raw as Dictionary).get("text", "")).strip_edges()
		if wt != "":
			return wt
	elif wait_raw is String:
		var ws: String = (wait_raw as String).strip_edges()
		if ws != "":
			return ws
	return _text_or_empty(item.get("waits_on", item.get("waitsOn", item.get("waiting_on", "")))).strip_edges()


static func _body_text(item: Dictionary) -> String:
	for key: String in ["body", "description", "summary"]:
		var v: Variant = item.get(key, null)
		if v != null and str(v).strip_edges() != "":
			return str(v)
	return ""


static func _context_text(item: Dictionary) -> String:
	var tags: Array[String] = _tags_of(item)
	return (str(item.get("title", "")) + " " + _body_text(item) + " " + _wait_text(item) + " " + " ".join(PackedStringArray(tags))).to_lower()


static func _item_mapped_status(item: Dictionary) -> String:
	var blob: String = str(item.get("title", "")) + " " + _body_text(item) + " " + _wait_text(item)
	return StatusMap.map_orca_status(str(item.get("status", "")), blob)


## 构造要执行的命令列表：支持多 bot（追加 --bot <name>）；若 args 里已显式带 --bot 则只执行一次。
static func build_commands(config: Dictionary) -> Array[Dictionary]:
	var command: String = str(config.get("command", "orca"))
	var base_args: Array[String] = []
	var raw_args: Variant = config.get("args", ["bot", "item", "list", "--all", "--json", "--limit", "100"])
	if raw_args is Array:
		for a: Variant in (raw_args as Array):
			base_args.append(str(a))
	var bots: Array[String] = []
	var raw_bots: Variant = config.get("bots", [])
	if raw_bots is Array:
		for b: Variant in (raw_bots as Array):
			var name: String = str(b).strip_edges()
			if name != "" and not bots.has(name):
				bots.append(name)
	var specs: Array[Dictionary] = []
	if base_args.has("--bot") or bots.is_empty():
		var args_typed: PackedStringArray = PackedStringArray()
		for a2: String in base_args:
			args_typed.append(a2)
		specs.append({"command": command, "args": args_typed, "bot": ""})
	else:
		for bot_name: String in bots:
			var args_bot: PackedStringArray = PackedStringArray()
			for a3: String in base_args:
				args_bot.append(a3)
			args_bot.append("--bot")
			args_bot.append(bot_name)
			specs.append({"command": command, "args": args_bot, "bot": bot_name})
	return specs


## 多 bot 合并时按数字编号（number -> id）去重；没有 id 的回退到 uid。
static func dedupe_items(items: Array[Dictionary]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var seen: Dictionary = {}
	for raw: Dictionary in items:
		var item: Dictionary = raw.duplicate(true)
		var key: String = ""
		var id_text: String = _item_id_text(item).strip_edges()
		if id_text != "" and id_text != "0":
			key = "id:" + id_text
		else:
			var uid_text: String = _text_or_empty(item.get("uid", "")).strip_edges()
			if uid_text != "":
				key = "uid:" + uid_text
		if key == "":
			key = "idx:%d" % out.size()
		if seen.has(key):
			continue
		seen[key] = true
		out.append(item)
	return out


func fetch(config: Dictionary, registry: Registry) -> Dictionary:
	var base: Dictionary = empty_result()
	if not bool(config.get("enabled", true)):
		base["ok"] = true
		return base
	var commands: Array[Dictionary] = build_commands(config)
	if commands.is_empty():
		base["ok"] = false
		base["errors"] = ["orca_no_commands"]
		return base
	var all_items: Array[Dictionary] = []
	var errors: Array[String] = []
	var warnings: Array[String] = []
	for spec: Dictionary in commands:
		var bot_label: String = str(spec.get("bot", ""))
		var run_res: Dictionary = run_command_utf8(spec)
		var rc: int = int(run_res.get("rc", -1))
		var text: String = str(run_res.get("output", ""))
		if rc != 0:
			# OS.execute 返回进程退出码；失败（含命令不存在 -1）记录后继续其他 bot。
			errors.append("orca_command_error_%d" % rc + (":bot_" + bot_label if bot_label != "" else ""))
			continue
		var parsed: Dictionary = parse_payload(text)
		if not bool(parsed.get("ok", false)):
			var perr: String = str(parsed.get("error", "orca_parse_error"))
			errors.append(perr + (":bot_" + bot_label if bot_label != "" else ""))
			var pw: Variant = parsed.get("warnings", [])
			if pw is Array:
				for w: Variant in (pw as Array):
					warnings.append(str(w))
			continue
		var parsed_items: Array[Dictionary] = parsed.get("items") as Array[Dictionary]
		for it: Dictionary in parsed_items:
			all_items.append(it)
		var pw2: Variant = parsed.get("warnings", [])
		if pw2 is Array:
			for w2: Variant in (pw2 as Array):
				warnings.append(str(w2))
	if all_items.is_empty() and not errors.is_empty():
		base["ok"] = false
		base["errors"] = errors
		for e_err: String in errors:
			if not warnings.has(e_err):
				warnings.append(e_err)
		base["warnings"] = warnings
		return base
	var merged_items: Array[Dictionary] = dedupe_items(all_items)
	var rules: Array = []
	var raw_rules: Variant = config.get("match_rules", [])
	if raw_rules is Array:
		rules = raw_rules as Array
	var agg: Dictionary = aggregate_items(merged_items, registry, rules)
	var agg_errors: Array[String] = []
	for e: String in errors:
		agg_errors.append(e)
	var existing_errors: Variant = agg.get("errors", [])
	if existing_errors is Array:
		for e2: Variant in (existing_errors as Array):
			agg_errors.append(str(e2))
	agg["errors"] = agg_errors
	for e_warn: String in errors:
		if not warnings.has(e_warn):
			warnings.append(e_warn)
	agg["warnings"] = warnings
	agg["bots_requested"] = commands.size()
	agg["ok"] = true
	return agg


static func parse_payload(text: String) -> Dictionary:
	var trimmed: String = text.strip_edges()
	if trimmed == "":
		return {"ok": false, "items": [], "error": "orca_empty_output", "raw_count": 0, "warnings": []}
	var parser: JSON = JSON.new()
	var err: int = parser.parse(trimmed)
	if err != OK:
		return {"ok": false, "items": [], "error": "orca_invalid_json", "raw_count": 0, "warnings": []}
	var data: Variant = parser.data
	var raw_items: Variant = null
	if data is Array:
		raw_items = data
	elif data is Dictionary:
		var doc: Dictionary = data as Dictionary
		if doc.get("ok") is bool and not bool(doc.get("ok", true)):
			var err_obj: Variant = doc.get("error", null)
			var err_msg: String = ""
			if err_obj is Dictionary:
				err_msg = _text_or_empty((err_obj as Dictionary).get("message", ""))
			elif err_obj is String:
				err_msg = err_obj as String
			var envelope_warnings: Array[String] = []
			if err_msg.strip_edges() != "":
				envelope_warnings.append(err_msg)
			return {
				"ok": false,
				"items": [],
				"error": "orca_command_failed",
				"error_message": err_msg,
				"raw_count": 0,
				"warnings": envelope_warnings,
			}
		# 真实 CLI 信封：{"ok": true, "result": {"items": [...], ...}}
		if doc.get("result") is Dictionary and (doc.get("result") as Dictionary).get("items") is Array:
			raw_items = (doc.get("result") as Dictionary).get("items")
		elif doc.get("items") is Array:
			raw_items = doc.get("items")
		elif doc.get("data") is Array:
			raw_items = doc.get("data")
		elif doc.get("data") is Dictionary and (doc.get("data") as Dictionary).get("items") is Array:
			raw_items = (doc.get("data") as Dictionary).get("items")
		elif doc.get("results") is Array:
			raw_items = doc.get("results")
	if not (raw_items is Array):
		return {"ok": false, "items": [], "error": "orca_items_not_array", "raw_count": 0, "warnings": []}
	var items: Array[Dictionary] = []
	var errors: Array[String] = []
	for raw: Variant in (raw_items as Array):
		if raw is Dictionary:
			items.append(normalize_item(raw as Dictionary))
		else:
			errors.append("item_not_object")
	if items.is_empty() and errors.is_empty():
		errors.append("orca_items_empty")
	return {"ok": true, "items": items, "error": "", "raw_count": (raw_items as Array).size(), "warnings": errors}


static func normalize_item(raw: Dictionary) -> Dictionary:
	var out: Dictionary = raw.duplicate(true)
	# 真实 Item 没有数字 id 键：优先用 number（126/129…），否则回退 id / item_id / uid。
	var item_id: Variant = raw.get("number", null)
	if item_id == null or str(item_id).strip_edges() == "":
		item_id = raw.get("id", raw.get("item_id", raw.get("uid", "")))
	if item_id is float and is_equal_approx(float(item_id), roundf(float(item_id))):
		item_id = int(item_id)
	elif item_id is String and (item_id as String).strip_edges().is_valid_int():
		item_id = int((item_id as String).strip_edges())
	out["id"] = item_id
	out["uid"] = _text_or_empty(raw.get("uid", raw.get("id", "")))
	if raw.has("number"):
		var num_raw: Variant = raw.get("number", 0)
		if num_raw is float and is_equal_approx(float(num_raw), roundf(float(num_raw))):
			out["number"] = int(num_raw)
	out["title"] = _text_or_empty(raw.get("title", raw.get("name", "")))
	out["status"] = _text_or_empty(raw.get("status", raw.get("state", ""))).strip_edges()
	out["body"] = _body_text(raw)
	# wait 字典 {"text": "...", "at": ms}（或字符串 / 旧 waits_on 字段）
	out["waits_on"] = _wait_text(raw)
	out["owner_name"] = ""
	var owner_v: Variant = raw.get("owner", null)
	if owner_v is Dictionary:
		out["owner_name"] = _text_or_empty((owner_v as Dictionary).get("name", ""))
	elif owner_v is String:
		out["owner_name"] = owner_v as String
	out["chat_title"] = ""
	var chat_v: Variant = raw.get("chat", null)
	if chat_v is Dictionary:
		out["chat_title"] = _text_or_empty((chat_v as Dictionary).get("title", ""))
	# updatedAt 毫秒整数 -> 可读 UTC 时间字符串；同时保留 updated_at_ms 与原始 updatedAt。
	var upd_ms: int = 0
	var updated_iso: String = ""
	var raw_ms: Variant = raw.get("updatedAt", null)
	if raw_ms is int or raw_ms is float:
		upd_ms = int(raw_ms)
		updated_iso = _epoch_ms_to_iso(upd_ms)
	var raw_upd_text: Variant = raw.get("updated_at", null)
	if raw_upd_text is String and (raw_upd_text as String).strip_edges() != "":
		updated_iso = (raw_upd_text as String).strip_edges()
	elif raw_upd_text is int or raw_upd_text is float:
		upd_ms = int(raw_upd_text)
		updated_iso = _epoch_ms_to_iso(upd_ms)
	out["updated_at"] = updated_iso
	out["updated_at_ms"] = upd_ms
	var wait_at: int = 0
	var wait_val: Variant = raw.get("wait", null)
	if wait_val is Dictionary:
		var wat: Variant = (wait_val as Dictionary).get("at", null)
		if wat is int or wat is float:
			wait_at = int(wat)
	out["wait_at_ms"] = wait_at
	return out


static func _item_id_number(item: Dictionary) -> int:
	var v: Variant = item.get("id", 0)
	if v is int or v is float:
		return int(v)
	var s: String = str(v).strip_edges()
	var digits: String = ""
	for i: int in range(s.length()):
		var ch: String = s.substr(i, 1)
		if ch >= "0" and ch <= "9":
			digits += ch
	if digits == "":
		return 0
	return int(digits)


static func _item_id_text(item: Dictionary) -> String:
	return str(item.get("id", ""))


static func _rule_keywords(rule: Dictionary) -> Array[String]:
	var kws: Array[String] = []
	var raw: Variant = rule.get("keywords", [])
	if raw is Array:
		for k: Variant in (raw as Array):
			var s: String = str(k).strip_edges().to_lower()
			if s != "":
				kws.append(s)
	return kws


static func aggregate_items(items: Array[Dictionary], registry: Registry, match_rules: Array) -> Dictionary:
	var matched: Array[Dictionary] = []
	var errors: Array[String] = []
	var unmatched: Array[Dictionary] = []
	if registry == null:
		return {"discovered": [], "matched": [], "errors": ["registry_null"], "unmatched": [], "total_items": items.size()}
	var work_items: Array[Dictionary] = []
	for raw_item: Dictionary in items:
		work_items.append(raw_item.duplicate(true))
	# 规则按顺序匹配；同一条 Item 只归入第一条命中的规则，避免生成两栋同名楼。
	var groups: Dictionary = {}  # project_id -> {project_key, project, items:[item]}
	for raw_rule: Variant in match_rules:
		if not (raw_rule is Dictionary):
			continue
		var rule: Dictionary = raw_rule as Dictionary
		var project_key: String = str(rule.get("project_key", "")).strip_edges()
		var kws: Array[String] = _rule_keywords(rule)
		if project_key == "" or kws.is_empty():
			continue
		var project: ProjectModel = registry.find_by_orca_key(project_key)
		if project == null:
			continue
		for item: Dictionary in work_items:
			if item.has("_matched_project_key"):
				continue
			var blob: String = _context_text(item)
			var hit: bool = false
			for kw: String in kws:
				if blob.contains(kw):
					hit = true
					break
			if not hit:
				continue
			item["_matched_project_key"] = project_key
			if not groups.has(project.id):
				groups[project.id] = {"project_key": project_key, "project": project, "items": []}
			var group: Dictionary = groups[project.id] as Dictionary
			var group_items: Array = group["items"] as Array
			group_items.append(item)
			group["items"] = group_items
	# 收集未匹配项（复制一份，避免带内部字段）。
	for item2: Dictionary in work_items:
		if not item2.has("_matched_project_key"):
			unmatched.append(item2.duplicate(true))
	var now_text: String = Time.get_datetime_string_from_system()
	for project_id: String in groups.keys():
		var group2: Dictionary = groups[project_id] as Dictionary
		var project2: ProjectModel = group2["project"] as ProjectModel
		var project_key2: String = str(group2["project_key"])
		var raw_group_items: Array = group2["items"] as Array
		var normalized: Array[Dictionary] = []
		for raw_it: Variant in raw_group_items:
			normalized.append((raw_it as Dictionary).duplicate(true))
		# 选择主 Item：优先非 done/archived，再按状态优先级；同优先级取编号最大的最新项。
		var primary_index: int = -1
		var best_rank: int = 99
		var best_num: int = -1
		for i: int in range(normalized.size()):
			var mapped: String = _item_mapped_status(normalized[i])
			var rank: int = StatusMap.priority_rank(mapped)
			var num: int = _item_id_number(normalized[i])
			if primary_index < 0 or rank < best_rank or (rank == best_rank and num > best_num):
				primary_index = i
				best_rank = rank
				best_num = num
		if primary_index < 0:
			continue
		var primary_raw: Dictionary = normalized[primary_index]
		var primary_mapped: String = _item_mapped_status(primary_raw)
		# 示例数据（is_demo=true）：全部项都带 is_demo 才保留示例标记；真实同步覆盖时清除。
		var all_demo: bool = true
		for demo_check: Dictionary in normalized:
			if not bool(demo_check.get("is_demo", false)):
				all_demo = false
				break
		var stored_items: Array[Dictionary] = []
		for i2: int in range(normalized.size()):
			var it: Dictionary = normalized[i2]
			it.erase("_matched_project_key")
			var mapped_i: String = _item_mapped_status(it)
			it["mapped_status"] = mapped_i
			it["status_cn"] = StatusMap.orca_status_cn(str(it.get("status", "")), mapped_i)
			it["role"] = "primary" if i2 == primary_index else "related"
			it["is_milestone"] = mapped_i == "done" and i2 != primary_index
			if not all_demo:
				it.erase("is_demo")
			stored_items.append(it)
		var orca_ext: Dictionary = project2.orca().duplicate(true)
		orca_ext["source_key"] = project_key2
		orca_ext["primary_item_id"] = primary_raw.get("id", "")
		orca_ext["synced_status"] = primary_mapped
		orca_ext["last_sync"] = now_text
		orca_ext["items"] = stored_items
		if all_demo:
			orca_ext["is_demo"] = true
		else:
			orca_ext.erase("is_demo")
		project2.extensions["orca"] = orca_ext
		# 绑定外部 key（不生成新楼）。
		if project2.find_binding("orca", project_key2).is_empty():
			project2.bindings.append({"source": "orca", "external_id": project_key2, "role": "primary"})
		var locked: bool = project2.is_locked("status")
		var applied: bool = false
		if not locked and StatusMap.is_valid(primary_mapped):
			project2.status = primary_mapped
			applied = true
		matched.append({
			"project_id": project2.id,
			"project_name": project2.name,
			"project_key": project_key2,
			"primary_item_id": primary_raw.get("id", ""),
			"synced_status": primary_mapped,
			"status_applied": applied,
			"status_locked": locked,
			"items_count": stored_items.size(),
			"is_demo": all_demo,
		})
	matched.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return str(a.get("project_key", "")) < str(b.get("project_key", ""))
	)
	return {
		"discovered": [],
		"matched": matched,
		"errors": errors,
		"unmatched": unmatched,
		"total_items": items.size(),
	}


static func _tags_of(item: Dictionary) -> Array[String]:
	var out: Array[String] = []
	var raw: Variant = item.get("tags", [])
	if raw is Array:
		for t: Variant in (raw as Array):
			out.append(str(t))
	elif raw is String:
		out.append(raw as String)
	return out


## 供自测、截图与手动注入使用：喂入模拟 JSON 文本，失败不修改已有数据。
func sync_payload_text(payload_text: String, registry: Registry, match_rules: Array) -> Dictionary:
	var parsed: Dictionary = parse_payload(payload_text)
	if not bool(parsed.get("ok", false)):
		return {
			"discovered": [],
			"matched": [],
			"errors": [str(parsed.get("error", "orca_parse_error"))],
			"warnings": parsed.get("warnings", []),
			"unmatched": [],
			"total_items": 0,
		}
	return aggregate_items(parsed.get("items") as Array[Dictionary], registry, match_rules)
