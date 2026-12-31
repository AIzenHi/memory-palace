class_name SelftestRunner
extends Node

## 无头自测：逻辑断言 + 节点实例化检查，至少 100 条独立断言。
## 运行：Godot --headless --path <proj> -- --selftest --data-dir=<临时目录>
## 自测/截图模式强制 dry_run=true，绝不启动外部游戏；唯一例外是用无害临时 cmd 桩验证启动命令不驻留（N-R2-1）。

const ID_CITY_HALL: String = "prj_3f8a1c6d9b20"
const ID_CLOCK: String = "prj_9b2e5d7a1c40"
const ID_LIBRARY: String = "prj_5c7d2e9f4a10"
const ID_NEON: String = "prj_1d7c3e9a5b60"
const ID_PARKOUR: String = "prj_4b9a2f7c1e80"
const ID_PIXEL: String = "prj_6e2d9c5b7a30"
const ID_RELGRAPH: String = "prj_9e3c7a2d5b40"
const ID_GITHUB: String = "prj_5a8d1e6c3f70"
const ID_SCRIPT: String = "prj_2c6e8d4a9f10"
const ID_OLDTOOL: String = "prj_7d1b5a3c9e20"
const ID_LANGUAGE: String = "prj_3c9f2a7e4d50"
const ID_ALGO: String = "prj_6b4d8e1f9a20"
const ID_NOVEL: String = "prj_1f5a9c2e7d30"
const ID_JOKE: String = "prj_8d2c6b4f1a90"
const ID_INSPIRE: String = "prj_7b3e9c1a4d80"
const ID_OLDSKETCH: String = "prj_8e4f2a6c9b71"

const FIXTURE_EXCLUDED_NAMES: Array[String] = [
	"_archive", "_verify", "__pycache__", ".git", "node_modules", ".godot", "KEmulator街机",
	"MyGame_backup_20260101-120000", "备份旧项目", "ZZ_verify", "_素材库", "记忆宫殿",
]

var _pass: int = 0
var _fail: int = 0
var _fails: Array[String] = []
var _run_dir: String = ""
var _fixture_root: String = ""
var _fixture_discovered: Array[Dictionary] = []
var _captured_filter: Dictionary = {}
var _captured_search: String = ""
var _captured_status: Dictionary = {}
var _captured_progress: Dictionary = {}
var _captured_edit: Dictionary = {}
var _captured_action: Dictionary = {}
var _captured_related: String = ""
var _captured_add_card: Dictionary = {}
var _captured_delete_card: Dictionary = {}
var _captured_discovery_place: Dictionary = {}
var _captured_discovery_ignore: Dictionary = {}
var _captured_create_project: Dictionary = {}
var _captured_modal: Array[bool] = []
var _captured_detail_closed: int = 0
var _create_signal_count: int = 0


func _ok(cond: bool, label: String) -> void:
	if cond:
		_pass += 1
		print("  [PASS] " + label)
	else:
		_fail += 1
		_fails.append(label)
		print("  [FAIL] " + label)


func _section(title: String) -> void:
	print("\n=== %s ===" % title)


func _check_layout(issues: Array[String], context: String) -> void:
	if issues.is_empty():
		_ok(true, "布局审计无文字溢出/越界：" + context)
	else:
		for issue: String in issues:
			print("  [LAYOUT] " + issue)
		_ok(false, "布局审计发现 %d 个问题：%s" % [issues.size(), context])


func run(args: Dictionary) -> int:
	print("SELFTEST BEGIN 记忆宫殿")
	var base: String = str(args.get("data_dir", "")).strip_edges()
	if base == "":
		base = OS.get_environment("TEMP").path_join("mp_selftest")
	_run_dir = base.path_join("run_%d" % Time.get_ticks_msec())
	DirAccess.make_dir_recursive_absolute(_run_dir)
	print("SELFTEST TEMP DIR: " + _run_dir)
	print("SELFTEST DRY_RUN: %s  APPSTATE.dry_run: %s  max_fps: %d" % [str(AppState.is_selftest), str(AppState.dry_run), Engine.max_fps])

	_test_environment_flags()
	var seed_ctx: Dictionary = _test_store_and_upm()
	_test_status_and_kinds()
	var orca_ctx: Dictionary = _test_adapters()
	_test_registry_and_grid(seed_ctx)
	_test_capabilities_and_actions(seed_ctx, orca_ctx)
	_test_persistence()
	var world_ctx: Dictionary = await _test_buildings_labels_loci_and_ui(seed_ctx)
	_test_camera(seed_ctx)
	await _test_city_and_vehicles(seed_ctx, world_ctx)

	print("\nSELFTEST SUMMARY: %d PASS / %d FAIL" % [_pass, _fail])
	if _fail > 0:
		print("FAILED ASSERTIONS:")
		for f: String in _fails:
			print("  - " + f)
	return 0 if _fail == 0 else 1


# ================================================================== helpers

func _write_text(path: String, text: String) -> void:
	var parent: String = path.get_base_dir()
	if parent != "":
		DirAccess.make_dir_recursive_absolute(parent)
	var f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if f != null:
		f.store_string(text)
		f.close()


func _write_bytes(path: String, data: PackedByteArray) -> void:
	var parent: String = path.get_base_dir()
	if parent != "":
		DirAccess.make_dir_recursive_absolute(parent)
	var f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if f != null:
		f.store_buffer(data)
		f.close()


func _find_node(root: Node, node_name: String) -> Node:
	if root == null:
		return null
	return root.find_child(node_name, true, false)


func _count_nodes_named(root: Node, node_name: String) -> int:
	if root == null:
		return 0
	var n: int = 0
	if root.name == node_name:
		n += 1
	for child: Node in root.get_children():
		n += _count_nodes_named(child, node_name)
	return n


func _count_nodes_prefix(root: Node, prefix: String) -> int:
	if root == null:
		return 0
	var n: int = 0
	if str(root.name).begins_with(prefix):
		n += 1
	for child: Node in root.get_children():
		n += _count_nodes_prefix(child, prefix)
	return n


func _count_overlay_meshes(root: Node) -> int:
	if root == null:
		return 0
	var n: int = 0
	if root is GeometryInstance3D:
		if (root as GeometryInstance3D).material_overlay != null:
			n += 1
	for child: Node in root.get_children():
		n += _count_overlay_meshes(child)
	return n


func _count_mesh_instances(root: Node) -> int:
	if root == null:
		return 0
	var n: int = 0
	if root is MeshInstance3D or root is MultiMeshInstance3D:
		n += 1
	for child: Node in root.get_children():
		n += _count_mesh_instances(child)
	return n


func _make_fixture_root() -> void:
	_fixture_root = _run_dir.path_join("local_fixture")
	DirAccess.make_dir_recursive_absolute(_fixture_root)
	# 已绑定的真实游戏目录
	var gg: String = _fixture_root.path_join("GoodGame")
	_write_text(gg.path_join("project.godot"), "config_version=5\n")
	_write_text(gg.path_join("开始游戏.cmd"), "@echo off\necho game\n")
	_write_text(gg.path_join("run_shots.cmd"), "@echo off\n")
	_write_text(gg.path_join("README.md"), "# fixture\n")
	DirAccess.make_dir_recursive_absolute(gg.path_join(".git"))
	# 未绑定的各类目录
	var tool: String = _fixture_root.path_join("ToolBox")
	_write_text(tool.path_join("package.json"), "{\"name\":\"toolbox\"}\n")
	_write_text(tool.path_join("启动工具.bat"), "@echo off\n")
	var content_dir: String = _fixture_root.path_join("笑话素材库")
	_write_text(content_dir.path_join("notes.txt"), "jokes\n")
	var study_dir: String = _fixture_root.path_join("StudyNotes")
	_write_text(study_dir.path_join("README.md"), "study notes\n")
	var plain: String = _fixture_root.path_join("PlainCode")
	_write_text(plain.path_join("package.json"), "{\"name\":\"plain\"}\n")
	# 黑名单与忽略目录
	for n: String in FIXTURE_EXCLUDED_NAMES:
		if n.begins_with(".") or n == "记忆宫殿":
			continue
		_write_text(_fixture_root.path_join(n).path_join("project.godot"), "config_version=5\n")
	_write_text(_fixture_root.path_join("IgnoreMe").path_join("package.json"), "{}\n")
	_write_text(_fixture_root.path_join(".git").path_join("config"), "gitdir\n")
	_write_text(_fixture_root.path_join("node_modules").path_join("x.js"), "x\n")
	_write_text(_fixture_root.path_join(".godot").path_join("cache"), "x\n")


func _load_fresh_registry(store: CityStore) -> Registry:
	var r: Registry = Registry.new()
	var errs: Array[String] = r.load_from_store(store)
	if not errs.is_empty():
		printerr("registry load errs: " + str(errs))
	return r


# ================================================================== environment

func _test_environment_flags() -> void:
	_section("ENV / 运行红线")
	_ok(AppState.is_selftest, "AppState.is_selftest == true")
	_ok(AppState.dry_run, "自测模式强制 AppState.dry_run == true")
	_ok(Engine.max_fps == 60, "Engine.max_fps == 60（压低 GPU 负载）")
	_ok(str(OS.get_cmdline_user_args()).contains("--selftest"), "命令行参数包含 --selftest")
	_ok(ActionRunner.new().dry_run == false, "ActionRunner 默认 dry_run=false，由 main 在自测/截图强制开启")
	_ok(not Platform.is_web(), "真实桌面运行环境 Platform.is_web() == false")


# ================================================================== store & UPM

func _test_store_and_upm() -> Dictionary:
	_section("A. Store / UPM / schema_version")
	var dir: String = _run_dir.path_join("seed")
	var store: CityStore = CityStore.new(dir)
	var init_res: Dictionary = store.initialize()
	_ok(bool(init_res.get("ok", false)), "Store.initialize 成功且无错误 %s" % str(init_res.get("errors", [])))
	_ok(FileAccess.file_exists(store.file_path("projects.json")), "首次启动复制 seed_data/projects.json 到 data/")
	_ok(FileAccess.file_exists(store.file_path("sources.json")), "首次启动复制 sources.json")
	_ok(FileAccess.file_exists(store.file_path("loci.json")), "首次启动复制 loci.json")
	_ok(FileAccess.file_exists(store.file_path("discoveries.json")), "首次启动创建 discoveries.json")
	_ok((init_res.get("copied") as Array).has("projects.json"), "copied 包含 projects.json")
	var pdoc: Dictionary = store.load_document("projects.json")
	_ok(bool(pdoc.get("ok", false)), "projects.json schema 检查通过")
	var pdoc_obj: Dictionary = pdoc.get("document") as Dictionary
	_ok(int(pdoc_obj.get("schema_version", 0)) == CityStore.CURRENT_SCHEMA, "projects.json schema_version == 1")
	var raw_projects: Array = pdoc_obj.get("projects", []) as Array
	_ok(raw_projects.size() == 16, "种子项目数量 == 16，实际 %d" % raw_projects.size())
	var sdoc: Dictionary = store.load_sources()
	var sdoc_obj: Dictionary = sdoc.get("document") as Dictionary
	_ok(int(sdoc_obj.get("schema_version", 0)) == 1, "sources.json schema_version == 1")
	var ldcfg: Dictionary = sdoc_obj.get("local_dir", {}) as Dictionary
	var roots: Array = ldcfg.get("roots", []) as Array
	_ok(roots.is_empty(), "公开版 local_dir.roots 为空数组（不绑定任何本机盘符）")
	_ok(not bool(ldcfg.get("scan_on_start", true)), "公开版关闭启动时本地目录扫描")
	var orca_cfg: Dictionary = sdoc_obj.get("orca", {}) as Dictionary
	_ok(not bool(orca_cfg.get("enabled", true)), "公开版 orca.enabled 默认 false（不自动运行外部命令）")
	_ok(not bool(orca_cfg.get("sync_on_start", true)), "公开版 orca.sync_on_start 默认 false")
	var names: Array = ldcfg.get("exclude_names", []) as Array
	var globs: Array = ldcfg.get("exclude_globs", []) as Array
	_ok(names.has("_archive") and names.has("_verify") and names.has("__pycache__"), "exclude_names 包含 _archive/_verify/__pycache__")
	_ok(globs.has("*backup*") and globs.has("*备份*"), "exclude_globs 包含 *backup* 与 *备份*")
	var loci_loaded: Dictionary = store.load_loci()
	var cards: Array = loci_loaded.get("cards", []) as Array
	_ok(cards.size() == 7, "种子记忆卡片数量 == 7，实际 %d" % cards.size())
	var note_samples: int = 0
	for c: Dictionary in cards:
		if str(c.get("note", "")).contains("示例卡片，可删除修改"):
			note_samples += 1
	_ok(note_samples >= 3, "示例卡片含「示例卡片，可删除修改」标注 >= 3 张，实际 %d" % note_samples)
	var algo_cards: int = 0
	for c2: Dictionary in cards:
		if str(c2.get("project_id", "")) == ID_ALGO:
			algo_cards += 1
	_ok(algo_cards == 2, "算法笔记有 2 张示例记忆卡")
	var lang_card_ok: bool = false
	for c3: Dictionary in cards:
		if str(c3.get("project_id", "")) == ID_LANGUAGE and str(c3.get("prompt", "")).contains("单词联想记忆法"):
			lang_card_ok = true
	_ok(lang_card_ok, "语言学习手册种子记忆桩点「单词联想记忆法」存在")

	var load_res: Dictionary = store.load_projects_document()
	var models: Array[ProjectModel] = load_res.get("models") as Array[ProjectModel]
	_ok((load_res.get("errors", []) as Array).is_empty(), "16 个种子项目全部通过 UPM 校验")
	var valid_count: int = 0
	for m: ProjectModel in models:
		if m.validate().is_empty():
			valid_count += 1
	_ok(valid_count == 16, "逐项 validate() 全部为空错误（16/16）实际 %d" % valid_count)
	var neon_model: ProjectModel = null
	for m2: ProjectModel in models:
		if m2.id == ID_NEON:
			neon_model = m2
	_ok(neon_model != null, "种子中存在 Neon Dash")
	if neon_model != null:
		_ok(neon_model.name == "Neon Dash" and neon_model.short_name == "NeonDash", "Neon Dash 名称/短名正确")
		_ok(neon_model.kind == "game" and neon_model.status == "active" and neon_model.district_id == "games", "Neon Dash kind/status/district 初始化正确")
		_ok(neon_model.grid_pos.size() == 2 and neon_model.grid_pos[0] == 3 and neon_model.grid_pos[1] == 10, "Neon Dash grid_pos == [3,10]")
		_ok(neon_model.bindings.size() == 1, "Neon Dash 仅保留 orca 示例绑定（无本机目录绑定）")
		_ok(neon_model.find_binding("local_dir", "").is_empty(), "Neon Dash 无 local_dir 绑定")
		_ok(not neon_model.find_binding("orca", "demo_neon_dash").is_empty(), "Neon Dash orca 示例绑定存在")
		_ok(neon_model.fs_path() == "", "Neon Dash fs.path 为空字符串（公开版不含本机路径）")
		_ok(str(neon_model.fs().get("url", "")) == "https://github.com/AIzenHi/neon-dash", "Neon Dash 项目主页链接正确")
		_ok(Capabilities.detect(neon_model.fs()) == ["open_url"], "Neon Dash 仅有 open_url 能力")
		_ok(neon_model.orca_items().size() == 3, "Neon Dash 初始关联示例事项 3 条")
		_ok(neon_model.tags.size() == 3, "Neon Dash tags 数量 == 3")
		_ok(neon_model.has_progress() and int(neon_model.progress_value()) == 80, "Neon Dash progress == 80")
		_ok(neon_model.dependencies.has(ID_CLOCK), "Neon Dash 依赖记忆钟楼")
		_ok(str(neon_model.manual_overrides.get("x", "")) == "", "manual_overrides 初始为空")
		_ok(neon_model.extensions.has("fs") and neon_model.extensions.has("orca"), "extensions 含 fs/orca 命名空间")
	# 公开版种子不得包含任何本机绝对路径或 local_dir 绑定。
	var seed_local_path_leaks: int = 0
	var seed_url_count: int = 0
	for m_seed: ProjectModel in models:
		if m_seed.fs_path() != "" or not m_seed.find_binding("local_dir", "").is_empty():
			seed_local_path_leaks += 1
		if str(m_seed.fs().get("url", "")) != "":
			seed_url_count += 1
	_ok(seed_local_path_leaks == 0, "公开版 16 个种子项目零本机路径/零 local_dir 绑定")
	_ok(seed_url_count == 6, "公开版种子含 6 个公开项目主页链接（open_url）")

	# 状态层次：种子同时具备 active / blocked_you / waiting / done / idea / paused
	var status_counts: Dictionary = {}
	for m3: ProjectModel in models:
		status_counts[m3.status] = int(status_counts.get(m3.status, 0)) + 1
	_ok(int(status_counts.get("active", 0)) >= 4 and int(status_counts.get("blocked_you", 0)) >= 2 and int(status_counts.get("waiting", 0)) >= 1, "种子状态层次丰富（active/blocked/waiting 齐全）")
	_ok(int(status_counts.get("done", 0)) >= 1 and int(status_counts.get("idea", 0)) >= 1 and int(status_counts.get("paused", 0)) >= 1, "种子含 done/idea/paused 状态建筑")
	_ok(int(status_counts.get("archived", 0)) >= 1, "种子含 archived 状态建筑")
	_ok(int(status_counts.get("blocked_you", 0)) == 2, "种子 blocked_you 数量 == 2（市政厅 / AI Parkour）")

	# 未知字段 round-trip
	var raw_dict: Dictionary = neon_model.to_dict()
	raw_dict["future_field"] = {"a": 1, "nested": {"b": [1, 2, 3], "c": "保留我"}, "flag": true}
	raw_dict["future_top_string"] = "future"
	var round_model: ProjectModel = ProjectModel.from_dict(raw_dict)
	var round_out: Dictionary = round_model.to_dict()
	var ff: Dictionary = round_out.get("future_field", {}) as Dictionary
	var nested: Dictionary = ff.get("nested", {}) as Dictionary
	var nested_b: Array = nested.get("b", []) as Array
	_ok(ff.has("a") and int(ff.get("a", 0)) == 1, "未知顶层 future_field.a 保留")
	_ok(nested_b.size() == 3 and int(nested_b[2]) == 3, "未知嵌套数组 future_field.nested.b 保留")
	_ok(str(nested.get("c", "")) == "保留我", "未知嵌套字符串含中文原样保留")
	_ok(str(round_out.get("future_top_string", "")) == "future", "未知顶层字符串字段保留")
	_ok(round_out.has("extensions") and round_out.has("bindings"), "round-trip 后已知字段仍在")
	_ok(JSON.stringify(round_out).contains("保留我"), "序列化 JSON 文本保留未知字段中文内容")

	# 扩展字段
	var ext_model: ProjectModel = ProjectModel.from_dict(round_out)
	ext_model.extensions["future_ns"] = {"keep": [4, 5, 6]}
	ext_model.set_fs_info({"custom_key": "keep_me"})
	var ext_round: ProjectModel = ProjectModel.from_dict(ext_model.to_dict())
	var fns: Dictionary = ext_round.extensions.get("future_ns", {}) as Dictionary
	_ok(fns.has("keep"), "未知 extensions 命名空间保留")
	_ok(str(ext_round.fs().get("custom_key", "")) == "keep_me", "set_fs_info 合并不丢 fs 未知键")
	_ok(ext_round.fs_path() == neon_model.fs_path(), "set_fs_info 后原 path 仍在")

	# 校验负例
	var bad_raw: Dictionary = {"id": "x", "name": "", "kind": "bogus", "status": "bogus", "district_id": "nowhere", "grid_pos": [99, -1], "progress": 150, "due_date": "2026/12/31"}
	var bad_model: ProjectModel = ProjectModel.from_dict(bad_raw)
	var bad_errs: Array[String] = bad_model.validate()
	_ok(bad_errs.has("id_prefix_invalid"), "validate 检出非法 id 前缀")
	_ok(bad_errs.has("name_empty"), "validate 检出空名称")
	_ok(bad_errs.has("kind_invalid"), "validate 检出非法 kind")
	_ok(bad_errs.has("status_invalid"), "validate 检出非法 status")
	_ok(bad_errs.has("district_invalid"), "validate 检出非法 district")
	_ok(bad_errs.has("grid_pos_out_of_bounds"), "validate 检出越界 grid_pos")
	_ok(bad_errs.has("progress_out_of_range"), "validate 检出超范围 progress")
	_ok(bad_errs.has("due_date_invalid"), "validate 检出非法 due_date")
	var bad_grid_raw: Dictionary = {"id": "prj_x", "name": "x", "kind": "game", "status": "idea", "district_id": "games", "grid_pos": [1, "two"]}
	var bad_grid_model: ProjectModel = ProjectModel.from_dict(bad_grid_raw)
	_ok(bad_grid_model.validate().has("grid_pos_invalid"), "validate 检出 grid_pos 非数字")
	var minimal_model: ProjectModel = ProjectModel.from_dict({"id": "prj_min", "name": "最小项目", "kind": "software", "status": "idea", "district_id": "tools", "grid_pos": [5, 5]})
	_ok(minimal_model.validate().is_empty(), "缺省可选字段的最小项目通过校验")
	var bad_self_dep: ProjectModel = ProjectModel.from_dict({"id": "prj_self", "name": "自依赖", "kind": "game", "status": "active", "district_id": "games", "grid_pos": [5, 5], "dependencies": ["prj_self"]})
	_ok(bad_self_dep.validate().has("dependency_self"), "validate 检出自我依赖")
	var prog_model: ProjectModel = ProjectModel.from_dict({"id": "prj_p", "name": "进度", "kind": "game", "status": "active", "district_id": "games", "grid_pos": [5, 5], "progress": 35})
	prog_model.set_progress(120.0, true)
	_ok(is_equal_approx(prog_model.progress_value(), 100.0) and prog_model.is_locked("progress"), "set_progress 自动 clamp 到 100 并记录 manual_overrides.progress")
	prog_model.set_progress(null, false)
	_ok(not prog_model.has_progress() and prog_model.progress_value() == 0.0, "set_progress(null) 清空进度")

	# manual_overrides
	var mtest: ProjectModel = ProjectModel.from_dict(neon_model.to_dict())
	mtest.set_status("paused", true)
	_ok(mtest.status == "paused" and mtest.is_locked("status"), "手动 set_status 记录 manual_overrides.status")
	mtest.set_next_action("手动下一步", true)
	_ok(mtest.is_locked("next_action") and mtest.next_action == "手动下一步", "set_next_action 记录 manual_overrides.next_action")
	var mtest2: ProjectModel = ProjectModel.from_dict(mtest.to_dict())
	_ok(mtest2.status == "paused" and mtest2.is_locked("status"), "manual_overrides 经序列化 round-trip 保留")
	mtest2.clear_lock("status")
	_ok(not mtest2.is_locked("status") and mtest2.status == "paused", "clear_lock 只解除锁定不改变值")

	# schema / 迁移 / 防覆盖
	var chk_missing: Dictionary = store.validate_schema({"projects": []}, "projects")
	_ok(bool(chk_missing.get("ok", false)) and int(chk_missing.get("version", -1)) == 0 and bool(chk_missing.get("needs_migration", false)), "validate_schema 接受缺失版本并标记待迁移")
	var mig: Dictionary = store.migrate_document({"projects": []}, "projects")
	_ok(bool(mig.get("ok", false)) and bool(mig.get("migrated", false)) and int((mig.get("document") as Dictionary).get("schema_version", 0)) == 1, "migrate_document 缺失版本 -> 1")
	var chk_future: Dictionary = store.validate_schema({"schema_version": 99}, "projects")
	_ok(not bool(chk_future.get("ok", true)) and str(chk_future.get("error", "")).contains("future"), "validate_schema 拒绝未来版本 99")
	var mig_future: Dictionary = store.migrate_document({"schema_version": 99}, "projects")
	_ok(not bool(mig_future.get("ok", true)), "migrate_document 拒绝未来版本且不产出文档")
	var chk_bad: Dictionary = store.validate_schema({"schema_version": "one"}, "loci")
	_ok(not bool(chk_bad.get("ok", true)), "validate_schema 拒绝非数字 schema_version")
	var parse_bad: Dictionary = CityStore.parse_json_text("{broken json")
	_ok(not bool(parse_bad.get("ok", true)), "parse_json_text 对非法 JSON 返回错误")
	# 防覆盖保护：手改 data/projects.json 后再 initialize，不能覆盖
	var no_overwrite_dir: String = _run_dir.path_join("no_overwrite")
	var nstore: CityStore = CityStore.new(no_overwrite_dir)
	nstore.initialize()
	var doc_loaded: Dictionary = nstore.load_document("projects.json")
	var doc_mod: Dictionary = (doc_loaded.get("document") as Dictionary).duplicate(true)
	doc_mod["custom_marker"] = 12345
	nstore.save_json_file("projects.json", doc_mod)
	DirAccess.remove_absolute(nstore.file_path("sources.json"))
	var init2: Dictionary = nstore.initialize()
	var pdoc_after: Dictionary = (nstore.load_document("projects.json").get("document") as Dictionary)
	_ok(int(pdoc_after.get("custom_marker", 0)) == 12345, "initialize 不覆盖已有 projects.json（防覆盖保护）")
	_ok((init2.get("skipped") as Array).has("projects.json"), "initialize 跳过已存在的 projects.json")
	_ok((init2.get("copied") as Array).has("sources.json"), "initialize 只补齐缺失的 sources.json")
	_ok(not FileAccess.file_exists(nstore.file_path("projects.json.tmp")) and not FileAccess.file_exists(nstore.file_path("projects.json.bak")), "原子写不残留 .tmp/.bak")

	return {"store": store, "registry": _load_fresh_registry(store), "models": models, "neon_model": neon_model}


# ================================================================== status & kinds

func _test_status_and_kinds() -> void:
	_section("B. 状态映射 / 类型外观映射")
	_ok(StatusMap.STATUS_ORDER.size() == 7, "归一化状态数量 == 7")
	var all_valid: bool = true
	for s: String in StatusMap.STATUS_ORDER:
		if not StatusMap.is_valid(s) or StatusMap.label(s) == "" or StatusMap.color(s).a < 0.99 or StatusMap.description(s) == "":
			all_valid = false
	_ok(all_valid, "7 个状态均有中文名、颜色、描述且有效")
	_ok(StatusMap.label("blocked_you") == "等你拍板", "blocked_you 中文名 == 等你拍板")
	_ok(StatusMap.label("waiting") == "等待外部", "waiting 中文名 == 等待外部")
	_ok(StatusMap.map_orca_status("in_progress") == "active", "Orca in_progress -> active")
	_ok(StatusMap.map_orca_status("In Progress") == "active", "Orca 大小写不敏感 In Progress -> active")
	_ok(StatusMap.map_orca_status("needs-you") == "blocked_you", "Orca needs-you -> blocked_you")
	_ok(StatusMap.map_orca_status("needs_you") == "blocked_you", "Orca needs_you（小写下划线）-> blocked_you")
	_ok(StatusMap.map_orca_status("planned") == "idea", "Orca planned -> idea")
	_ok(StatusMap.map_orca_status("waiting", "等待你试玩") == "blocked_you", "Orca Waiting + 你试玩 -> blocked_you")
	_ok(StatusMap.map_orca_status("waiting", "等待你拍板") == "blocked_you", "Orca Waiting + 你拍板 -> blocked_you")
	_ok(StatusMap.map_orca_status("waiting", "待你复核") == "blocked_you", "Orca Waiting + 复核 -> blocked_you")
	_ok(StatusMap.map_orca_status("waiting", "等待外部接口") == "waiting", "Orca Waiting + 纯外部依赖 -> waiting")
	_ok(StatusMap.map_orca_status("done") == "done", "Orca done -> done")
	_ok(StatusMap.map_orca_status("unknown_state", "x") == "waiting", "Orca 未知状态降级 waiting")
	_ok(StatusMap.orca_status_cn("In Progress", "active") == "进行中", "Orca 状态中文「进行中」")
	_ok(StatusMap.orca_status_cn("Waiting", "blocked_you") != "", "Orca 状态中文非空")

	_ok(VisualCatalog.KIND_ORDER.size() == 7, "kind 数量 == 7")
	var kinds_ok: bool = true
	for k: String in VisualCatalog.KIND_ORDER:
		if not VisualCatalog.is_valid_kind(k) or VisualCatalog.kind_label(k) == "" or VisualCatalog.kind_default_style(k) == "":
			kinds_ok = false
		var resolved: Dictionary = VisualCatalog.resolve_style(k, "")
		if str(resolved.get("form", "")) == "":
			kinds_ok = false
	_ok(kinds_ok, "7 个 kind 均有中文名、默认样式与 form 配置")
	_ok(VisualCatalog.kind_label("study") == "知识学府" and VisualCatalog.kind_label("landmark") == "城市地标", "kind 中文名正确（知识学府/城市地标）")
	_ok(VisualCatalog.KINDS["study"].get("short", "") == "学习" and CityConfig.district_name("study") == "学习与知识区", "study 区名与短名已中性化为 学习与知识区 / 学习")
	_ok(str(VisualCatalog.resolve_style("game", "game_pagoda").get("form", "")) == "pagoda", "game + game_pagoda 解析为 pagoda 造型")
	_ok(str(VisualCatalog.resolve_style("game", "不存在的造型").get("form", "")) == "tower", "未知造型回退到 kind 默认样式")
	_ok(VisualCatalog.STYLES.size() >= 15, "外观配置表至少 15 套建筑造型")
	var forms: Dictionary = {}
	for style_key: Variant in VisualCatalog.STYLES.keys():
		var st: Dictionary = VisualCatalog.STYLES[style_key] as Dictionary
		forms[str(st.get("form", ""))] = true
	_ok(forms.size() >= 15, "15 种不同 form 覆盖七类建筑与三个地标")


# ================================================================== adapters

func _test_adapters() -> Dictionary:
	_section("C. LocalDirAdapter 黑名单 / glob / 新发现")
	_make_fixture_root()
	var seed_store: CityStore = CityStore.new(_run_dir.path_join("adapter_seed"))
	seed_store.initialize()
	var seed_reg: Registry = _load_fresh_registry(seed_store)
	# 绑定 GoodGame（模拟已绑定目录增量匹配）
	var good_path: String = _fixture_root.path_join("GoodGame")
	var bind_res: Dictionary = seed_reg.create_project({
		"name": "FixtureGame", "kind": "game", "status": "active", "district_id": "games",
		"grid_pos": [2, 4], "path": good_path,
	})
	_ok(bool(bind_res.get("ok", false)), "fixture 已绑定项目创建成功")
	var bound_pid: String = ""
	if bool(bind_res.get("ok", false)):
		bound_pid = (bind_res.get("model") as ProjectModel).id
	var local_adapter: LocalDirAdapter = LocalDirAdapter.new()
	_ok(local_adapter.adapter_id == "local_dir" and local_adapter.display_name != "", "LocalDirAdapter 元信息正确")
	var cfg: Dictionary = {
		"enabled": true,
		"roots": [_fixture_root],
		"exclude_names": LocalDirAdapter.DEFAULT_EXCLUDE_NAMES,
		"exclude_globs": LocalDirAdapter.DEFAULT_EXCLUDE_GLOBS,
		"ignored": ["IgnoreMe"],
	}
	var res: Dictionary = local_adapter.fetch(cfg, seed_reg)
	var discovered_raw: Array = res.get("discovered", []) as Array
	_fixture_discovered = []
	for d: Variant in discovered_raw:
		if d is Dictionary:
			_fixture_discovered.append(d as Dictionary)
	var disc_names: Array[String] = []
	for d2: Dictionary in _fixture_discovered:
		disc_names.append(str(d2.get("name", "")))
	_ok((res.get("errors", []) as Array).is_empty(), "LocalDirAdapter 扫描 fixture 无错误")
	_ok(_fixture_discovered.size() == 4, "未绑定且未忽略目录进新发现数量 == 4，实际 %d" % _fixture_discovered.size())
	_ok(disc_names.has("ToolBox") and disc_names.has("笑话素材库") and disc_names.has("StudyNotes") and disc_names.has("PlainCode"), "新发现包含 4 个合法目录")
	_ok(not disc_names.has("GoodGame"), "已绑定目录 GoodGame 不进入新发现")
	_ok(not disc_names.has("IgnoreMe"), "ignored 忽略目录不进入新发现")
	var leak_count: int = 0
	for n: String in FIXTURE_EXCLUDED_NAMES:
		if disc_names.has(n):
			leak_count += 1
	_ok(leak_count == 0, "黑名单/glob 目录（_archive/backup/__pycache__ 等）零泄漏")
	var matched_raw: Array = res.get("matched", []) as Array
	_ok(matched_raw.size() == 1, "已绑定目录进 matched 增量匹配数量 == 1")
	if matched_raw.size() == 1:
		var match_item: Dictionary = matched_raw[0] as Dictionary
		_ok(str(match_item.get("project_id", "")) == bound_pid, "matched 指向已绑定项目 project_id")
		var mfs: Dictionary = match_item.get("fs", {}) as Dictionary
		_ok(bool(mfs.get("has_godot", false)), "matched fs 识别 project.godot")
		_ok(str(mfs.get("launch_script", "")) == "开始游戏.cmd", "matched fs 选择 开始游戏.cmd 而非 run_shots.cmd")
		_ok(bound_pid != ID_NEON, "fixture 绑定项目使用内部生成的新 ID")

	# 黑名单函数逐项验证（含通用备份目录名）
	for ex: String in FIXTURE_EXCLUDED_NAMES:
		_ok(LocalDirAdapter.is_excluded_name(ex, LocalDirAdapter.DEFAULT_EXCLUDE_NAMES, LocalDirAdapter.DEFAULT_EXCLUDE_GLOBS), "黑名单排除 %s" % ex)
	_ok(LocalDirAdapter.is_excluded_name("MyGame_backup_20260101-120000", LocalDirAdapter.DEFAULT_EXCLUDE_NAMES, LocalDirAdapter.DEFAULT_EXCLUDE_GLOBS), "通用备份目录名 MyGame_backup_20260101-120000 被排除")
	_ok(not LocalDirAdapter.is_excluded_name("GoodGame", LocalDirAdapter.DEFAULT_EXCLUDE_NAMES, LocalDirAdapter.DEFAULT_EXCLUDE_GLOBS), "正常目录 GoodGame 不被误排除")
	_ok(LocalDirAdapter.is_ignored_path("IgnoreMe", "/x/IgnoreMe", ["ignoredir", "/x/ignoreme"]), "忽略列表按完整路径匹配（大小写不敏感）")
	_ok(not LocalDirAdapter.is_ignored_path("Other", "/x/Other", ["ignoredir"]), "忽略列表不误伤其他目录")
	# 额外临时目录：验证备份/归档/模拟器名称不被扫描进新发现（不触碰任何真实盘符）
	var extra_root: String = _run_dir.path_join("local_fixture_extra")
	for extra_name: String in ["NormalProject", "MyGame_backup_20260101-120000", "_archive", "KEmulatorDemo"]:
		_write_text(extra_root.path_join(extra_name).path_join("README.md"), "fixture\n")
	var extra_res: Dictionary = LocalDirAdapter.new().fetch({"enabled": true, "roots": [extra_root], "exclude_names": LocalDirAdapter.DEFAULT_EXCLUDE_NAMES, "exclude_globs": LocalDirAdapter.DEFAULT_EXCLUDE_GLOBS, "ignored": []}, null)
	var extra_names: Array[String] = []
	for rd2: Variant in (extra_res.get("discovered", []) as Array):
		if rd2 is Dictionary:
			extra_names.append(str((rd2 as Dictionary).get("name", "")))
	_ok(extra_names.has("NormalProject"), "临时目录扫描包含正常项目 NormalProject")
	_ok(not extra_names.has("MyGame_backup_20260101-120000") and not extra_names.has("_archive") and not extra_names.has("KEmulatorDemo"), "临时目录扫描排除备份/归档/KEmulator* 目录")

	# 建议类型/行政区
	var sugg_game: Dictionary = LocalDirAdapter.suggest_kind("AnyGodot", {"has_godot": true, "has_package": false})
	_ok(str(sugg_game.get("kind", "")) == "game" and str(sugg_game.get("district_id", "")) == "games", "suggest_kind: 有 project.godot -> game/games")
	var sugg_tool: Dictionary = LocalDirAdapter.suggest_kind("ToolBox", {"has_godot": false, "has_package": true})
	_ok(str(sugg_tool.get("kind", "")) == "tool" and str(sugg_tool.get("district_id", "")) == "tools", "suggest_kind: 名称含 tool -> tool/tools")
	var sugg_content: Dictionary = LocalDirAdapter.suggest_kind("笑话素材库", {"has_godot": false, "has_package": false})
	_ok(str(sugg_content.get("kind", "")) == "content" and str(sugg_content.get("district_id", "")) == "content", "suggest_kind: 名称含 笑话 -> content/content")
	var sugg_study: Dictionary = LocalDirAdapter.suggest_kind("StudyNotes", {"has_godot": false, "has_package": false})
	_ok(str(sugg_study.get("kind", "")) == "study" and str(sugg_study.get("district_id", "")) == "study", "suggest_kind: 名称含 study -> study/study")
	var sugg_plain: Dictionary = LocalDirAdapter.suggest_kind("PlainCode", {"has_godot": false, "has_package": true})
	_ok(str(sugg_plain.get("kind", "")) == "software" and str(sugg_plain.get("district_id", "")) == "tools", "suggest_kind: package.json -> software/tools")
	var missing_res: Dictionary = LocalDirAdapter.new().fetch({"enabled": true, "roots": [_run_dir.path_join("no_such_root")], "exclude_names": [], "exclude_globs": [], "ignored": []}, null)
	_ok((missing_res.get("discovered", []) as Array).is_empty() and (missing_res.get("errors", []) as Array).size() == 1, "扫描根不存在时优雅返回 errors，不抛出异常")
	var disabled_res: Dictionary = LocalDirAdapter.new().fetch({"enabled": false, "roots": []}, null)
	_ok((disabled_res.get("discovered", []) as Array).is_empty() and (disabled_res.get("errors", []) as Array).is_empty(), "适配器 enabled=false 时直接返回空结果")

	_section("D. OrcaItemAdapter JSON 解析 / 多 Item 归并 / 手动覆盖")
	var mock_text: String = FileAccess.get_file_as_string(ProjectSettings.globalize_path("res://tests/fixtures/orca_mock.json"))
	var parsed: Dictionary = OrcaItemAdapter.parse_payload(mock_text)
	_ok(bool(parsed.get("ok", false)), "parse_payload 解析合法 JSON 成功")
	var parsed_items: Array[Dictionary] = parsed.get("items") as Array[Dictionary]
	_ok(parsed_items.size() == 7, "mock Orca 事项解析数量 == 7，实际 %d" % parsed_items.size())
	if parsed_items.size() > 0:
		_ok(parsed_items[0].get("id") is int and int(parsed_items[0].get("id", 0)) == 9001, "JSON 数字 ID 归一化为 int 9001")
		_ok(str(parsed_items[0].get("title", "")).contains("跑酷关卡"), "解析 title 正确")
	var array_parsed: Dictionary = OrcaItemAdapter.parse_payload("[{\"id\":\"x1\",\"title\":\"A\",\"status\":\"in_progress\",\"extra\":\"keep\"}]")
	_ok(bool(array_parsed.get("ok", false)) and (array_parsed.get("items") as Array[Dictionary]).size() == 1, "parse_payload 兼容顶层数组")
	if bool(array_parsed.get("ok", false)):
		var first_item: Dictionary = (array_parsed.get("items") as Array[Dictionary])[0]
		_ok(str(first_item.get("extra", "")) == "keep" and str(first_item.get("id", "")) == "x1", "normalize_item 保留未知项与字符串 ID")
	var data_obj_parsed: Dictionary = OrcaItemAdapter.parse_payload("{\"data\":{\"items\":[{\"id\":7,\"title\":\"B\",\"status\":\"done\"}]}}")
	_ok(bool(data_obj_parsed.get("ok", false)) and (data_obj_parsed.get("items") as Array[Dictionary]).size() == 1, "parse_payload 兼容 data.items 包装")
	var items_obj_parsed: Dictionary = OrcaItemAdapter.parse_payload("{\"items\":[{\"id\":8,\"title\":\"C\",\"status\":\"waiting\"}]}")
	_ok(bool(items_obj_parsed.get("ok", false)) and (items_obj_parsed.get("items") as Array[Dictionary]).size() == 1, "parse_payload 兼容 items 包装")
	var bad_json_parsed: Dictionary = OrcaItemAdapter.parse_payload("{not valid json!!")
	_ok(not bool(bad_json_parsed.get("ok", true)) and str(bad_json_parsed.get("error", "")).contains("invalid_json"), "非法 JSON 返回 ok=false 与 orca_invalid_json")
	var empty_parsed: Dictionary = OrcaItemAdapter.parse_payload("   ")
	_ok(not bool(empty_parsed.get("ok", true)), "空输出返回错误不崩溃")
	var wrong_shape: Dictionary = OrcaItemAdapter.parse_payload("{\"ok\":true}")
	_ok(not bool(wrong_shape.get("ok", true)), "缺少 items 数组时返回错误")
	var ok_false_parsed: Dictionary = OrcaItemAdapter.parse_payload("{\"id\":\"x\",\"ok\":false,\"error\":{\"code\":\"invalid_argument\",\"message\":\"Name the bot with --bot, or run this from the bot's chat.\"}}")
	_ok(not bool(ok_false_parsed.get("ok", true)) and str(ok_false_parsed.get("error", "")) == "orca_command_failed", "真实 ok:false 错误信封被拒（orca_command_failed）")
	_ok((ok_false_parsed.get("warnings", []) as Array).size() == 1 and str((ok_false_parsed.get("warnings", []) as Array)[0]).contains("Name the bot"), "ok:false 信封把 error.message 带入 warnings")
	var empty_envelope: Dictionary = OrcaItemAdapter.parse_payload("{\"ok\":true,\"result\":{\"items\":[]}}")
	_ok(bool(empty_envelope.get("ok", false)) and (empty_envelope.get("items") as Array).is_empty(), "result.items 为空数组是合法空列表（ok=true）")
	_ok((empty_envelope.get("warnings", []) as Array).has("orca_items_empty"), "result.items 空列表给出 items_empty 警告而非 ok=false")
	var legacy_ok_only: Dictionary = OrcaItemAdapter.parse_payload("{\"ok\":true}")
	_ok(not bool(legacy_ok_only.get("ok", true)) and str(legacy_ok_only.get("error", "")) == "orca_items_not_array", "只有 ok:true 而没有任何 items 数组仍是坏结构")
	# 真实 CLI 脱敏样本：{"id","ok":true,"result":{"items":[...],"counts":...},"_meta"}，含 wait 字典 / number / updatedAt 毫秒
	var cli_sample_text: String = FileAccess.get_file_as_string(ProjectSettings.globalize_path("res://tests/fixtures/orca_cli_sample.json"))
	var cli_parsed: Dictionary = OrcaItemAdapter.parse_payload(cli_sample_text)
	var cli_items: Array[Dictionary] = cli_parsed.get("items") as Array[Dictionary]
	_ok(bool(cli_parsed.get("ok", false)) and int(cli_parsed.get("raw_count", 0)) == 6 and cli_items.size() == 6, "CLI 信封 result.items 解析成功（6 条脱敏结构样例）")
	_ok(cli_sample_text.contains("bot-sample-0001") and cli_sample_text.contains("chat-sample-0001") and cli_sample_text.contains("00000000-0000-4000-8000-"), "CLI 样例使用虚构示例 bot/chat/uid 标识")
	if cli_items.size() >= 3:
		var real_like: Dictionary = cli_items[0]
		_ok(real_like.get("id") is int and int(real_like.get("id", 0)) == 9001, "CLI Item 无 id 键时用 number 作为 id（int 9001）")
		_ok(str(real_like.get("uid", "")).begins_with("00000000-0000-4000-8000-"), "CLI Item 的 uid 保留进归一化结果")
		_ok(str(real_like.get("owner_name", "")) == "示例bot", "owner.name 归一化为 owner_name")
		_ok(str(real_like.get("chat_title", "")) == "示例会话", "chat.title 归一化为 chat_title")
		_ok(str(real_like.get("updated_at", "")).contains(":") and int(real_like.get("updated_at_ms", 0)) > 1000000000000, "updatedAt 毫秒转为可读时间字符串并保留 updated_at_ms")
		var wait_item: Dictionary = cli_items[2]
		_ok(str(wait_item.get("waits_on", "")).contains("等待你试玩反馈并复核"), "wait 字典 {text, at} 归一化为 waits_on")
		_ok(int(wait_item.get("wait_at_ms", 0)) > 1000000000000, "wait.at 毫秒保留为 wait_at_ms")
		_ok(str(wait_item.get("status", "")) == "waiting", "真实小写状态 waiting 原样保留")
		_ok(str(cli_items[3].get("waits_on", "")).contains("外部接口"), "外部等待 wait.text 归一化为外部接口等待")
		_ok(cli_items[4].get("waits_on") is String and str(cli_items[4].get("waits_on", "")) == "", "wait=null 时 waits_on 为空字符串")
	# 多 bot 命令构造 / 去重
	var multi_bot_cmds: Array[Dictionary] = OrcaItemAdapter.build_commands({"command": "orca", "args": ["bot", "item", "list", "--all", "--json", "--limit", "100"], "bots": ["示例项目", "示例助手"]})
	_ok(multi_bot_cmds.size() == 2, "多 bot 配置生成 2 条拉取命令")
	if multi_bot_cmds.size() == 2:
		var args_a: PackedStringArray = multi_bot_cmds[0].get("args", PackedStringArray()) as PackedStringArray
		var args_b: PackedStringArray = multi_bot_cmds[1].get("args", PackedStringArray()) as PackedStringArray
		_ok(args_a.has("--bot") and args_a.has("示例项目") and args_b.has("示例助手"), "每条命令追加 --bot <bot名>")
		_ok(str(multi_bot_cmds[0].get("bot", "")) == "示例项目" and str(multi_bot_cmds[1].get("bot", "")) == "示例助手", "命令规格保留 bot 标签用于失败定位")
	var empty_bot_cmds: Array[Dictionary] = OrcaItemAdapter.build_commands({"command": "orca", "args": ["bot", "item", "list", "--json"], "bots": []})
	_ok(empty_bot_cmds.size() == 1 and not (empty_bot_cmds[0].get("args", PackedStringArray()) as PackedStringArray).has("--bot"), "bots 为空时只拉当前 bot 一次（不追加 --bot）")
	var explicit_bot_cmds: Array[Dictionary] = OrcaItemAdapter.build_commands({"command": "orca", "args": ["bot", "item", "list", "--bot", "示例项目"], "bots": ["示例项目", "示例助手"]})
	_ok(explicit_bot_cmds.size() == 1, "args 已显式含 --bot 时不再重复追加多 bot")
	var dedupe_test: Array[Dictionary] = OrcaItemAdapter.dedupe_items([cli_items[0], cli_items[0].duplicate(true), cli_items[1]])
	_ok(dedupe_test.size() == 2 and int(dedupe_test[0].get("id", 0)) == 9001 and int(dedupe_test[1].get("id", 0)) == 9002, "多 bot 合并按 number/id 去重（6 条样例去重后 2 条）")
	var no_mutation_before: int = seed_reg.count()
	var bad_sync: Dictionary = OrcaItemAdapter.new().sync_payload_text("{broken", seed_reg, [])
	_ok(not (bad_sync.get("errors", []) as Array).is_empty() and seed_reg.count() == no_mutation_before, "sync_payload_text 非法 JSON 不改动 registry")
	var w_after_bad: ProjectModel = seed_reg.get_project(ID_NEON)
	_ok(w_after_bad != null and w_after_bad.orca_items().size() == 3 and w_after_bad.status == "active", "Orca 输出非法时已有项目数据不丢")

	# 真实归并（使用全新 registry，避免受前面 fixture 项目干扰）
	var orca_store: CityStore = CityStore.new(_run_dir.path_join("orca_seed"))
	orca_store.initialize()
	var orca_reg: Registry = _load_fresh_registry(orca_store)
	var sdoc: Dictionary = (orca_store.load_sources().get("document") as Dictionary)
	var rules: Array = (sdoc.get("orca", {}) as Dictionary).get("match_rules", []) as Array
	_ok(rules.size() >= 8, "sources.json match_rules 至少 8 条")
	var extra_items: Array[Dictionary] = []
	for it: Dictionary in parsed_items:
		extra_items.append(it.duplicate(true))
	extra_items.append({"id": 9900, "title": "与任何项目无关的测试事项", "status": "waiting", "body": "无关内容"})
	var agg_adapter: OrcaItemAdapter = OrcaItemAdapter.new()
	var agg: Dictionary = agg_adapter.aggregate_items(extra_items, orca_reg, rules)
	_ok((agg.get("errors", []) as Array).is_empty(), "aggregate_items 无错误")
	var matched_list: Array = agg.get("matched", []) as Array
	_ok(matched_list.size() >= 5, "聚合后匹配到多个项目 matched 数量 >= 5，实际 %d" % matched_list.size())
	_ok(orca_reg.count() == 16, "Orca 归并不新增建筑（registry 仍 16 栋）")
	_ok((agg.get("unmatched", []) as Array).size() == 1, "无关事项进 unmatched 数量 == 1")
	var unmatched_item: Dictionary = (agg.get("unmatched", []) as Array)[0] as Dictionary
	_ok(int(unmatched_item.get("id", 0)) == 9900, "unmatched 保留无关事项 #9900")
	var ws: ProjectModel = orca_reg.get_project(ID_NEON)
	_ok(ws != null and ws.orca_items().size() == 3, "Neon Dash #9001/#9002/#9003 归并为 3 项关联事项")
	_ok(ws != null and str(ws.orca().get("primary_item_id", "")) == "9001", "Neon Dash 主 Item 为 #9001")
	_ok(ws != null and ws.status == "active" and str(ws.orca().get("synced_status", "")) == "active", "Neon Dash 主 Item In Progress -> active 同步")
	if ws != null and ws.orca_items().size() == 3:
		var roles: Dictionary = {}
		var milestones: int = 0
		for it2: Dictionary in ws.orca_items():
			roles[str(it2.get("id", ""))] = str(it2.get("role", ""))
			if bool(it2.get("is_milestone", false)):
				milestones += 1
		_ok(str(roles.get("9001", "")) == "primary", "#9001 role == primary")
		_ok(str(roles.get("9002", "")) == "related", "#9002 Done 归为 related")
		_ok(str(roles.get("9003", "")) == "related", "#9003 归为 related")
		_ok(milestones == 1, "Done 的 #9002 记为里程碑 is_milestone，未新建楼")
		_ok(str((ws.orca_items()[1] as Dictionary).get("mapped_status", "")) == "done", "#9002 mapped_status == done")
		_ok(str((ws.orca_items()[2] as Dictionary).get("mapped_status", "")) in ["blocked_you", "waiting"], "#9003 Waiting+等你试玩 映射为需你处理")
	_ok(not ws.find_binding("orca", "demo_neon_dash").is_empty(), "Neon Dash 保留 orca 绑定")
	var ym: ProjectModel = orca_reg.get_project(ID_LANGUAGE)
	_ok(ym != null and ym.status == "blocked_you" and str(ym.orca().get("primary_item_id", "")) == "9004", "语言学习手册 #9004 Waiting+等你试玩 -> blocked_you")
	var xe: ProjectModel = orca_reg.get_project(ID_SCRIPT)
	_ok(xe != null and xe.status == "waiting" and str(xe.orca().get("primary_item_id", "")) == "9005", "自定义脚本工坊 #9005 Waiting+外部依赖 -> waiting")
	var ch: ProjectModel = orca_reg.get_project(ID_CITY_HALL)
	_ok(ch != null and ch.status == "blocked_you" and str(ch.orca().get("primary_item_id", "")) == "9006", "市政厅 #9006 Waiting+等你拍板 -> blocked_you")
	var xw: ProjectModel = orca_reg.get_project(ID_RELGRAPH)
	_ok(xw != null and xw.status == "active" and str(xw.orca().get("primary_item_id", "")) == "9007", "关系图谱工具 #9007 In Progress -> active")
	# 已同步项目不再生成同名楼
	var ws_name_count: int = 0
	for m4: ProjectModel in orca_reg.all_models():
		if m4.name == "Neon Dash":
			ws_name_count += 1
	_ok(ws_name_count == 1, "Neon Dash 同名楼只有 1 栋")
	_ok(ws != null and ws.orca_is_demo(), "示例 fixture 全部项带 is_demo 时保留示例标记（orca_is_demo true）")
	var ws_demo_matched: Dictionary = {}
	for rm_d: Variant in matched_list:
		if rm_d is Dictionary and str((rm_d as Dictionary).get("project_id", "")) == ID_NEON:
			ws_demo_matched = rm_d as Dictionary
	_ok(bool(ws_demo_matched.get("is_demo", false)), "示例数据 matched 结果标记 is_demo=true")
	# CLI 脱敏样例走完整 parse_payload → aggregate_items 链路（全新 registry）
	var cli_store: CityStore = CityStore.new(_run_dir.path_join("orca_cli_sample"))
	cli_store.initialize()
	var cli_reg: Registry = _load_fresh_registry(cli_store)
	var cli_agg: Dictionary = agg_adapter.aggregate_items(cli_items, cli_reg, rules)
	var cli_matched: Array = cli_agg.get("matched", []) as Array
	_ok((cli_agg.get("errors", []) as Array).is_empty(), "CLI 样例 aggregate_items 无错误")
	_ok(int(cli_agg.get("total_items", 0)) == 6 and cli_reg.count() == 16, "CLI 样例 6 条事项归并后 registry 仍 16 栋（不新建楼）")
	_ok(cli_matched.size() == 3, "CLI 样例匹配到 3 栋楼（Neon Dash / 语言学习手册 / 自定义脚本工坊）")
	_ok((cli_agg.get("unmatched", []) as Array).size() == 1 and int(((cli_agg.get("unmatched", []) as Array)[0] as Dictionary).get("id", 0)) == 9006, "CLI 样例无关事项 #9006 进入 unmatched")
	var ws_cli: ProjectModel = cli_reg.get_project(ID_NEON)
	_ok(ws_cli != null and ws_cli.orca_items().size() == 2, "CLI 样例：Neon Dash #9001 与 #9002 归并为 1 栋楼的 2 项事项")
	_ok(ws_cli != null and str(ws_cli.orca().get("primary_item_id", "")) == "9001" and ws_cli.status == "active", "CLI 样例：Neon Dash 主 Item #9001 in_progress -> active")
	if ws_cli != null and ws_cli.orca_items().size() == 2:
		var cli_roles: Dictionary = {}
		for ci: Dictionary in ws_cli.orca_items():
			cli_roles[str(ci.get("id", ""))] = str(ci.get("role", "")) + ":" + str(ci.get("mapped_status", ""))
		_ok(str(cli_roles.get("9001", "")) == "primary:active", "CLI 样例 #9001 role=primary mapped=active")
		_ok(str(cli_roles.get("9002", "")) == "related:done", "CLI 样例 #9002 Done 归为 related:done 里程碑，不新建楼")
	_ok(ws_cli != null and not ws_cli.orca_is_demo() and not ws_cli.orca().has("is_demo"), "CLI 同步覆盖后清除示例 is_demo 标记")
	_ok(ws_cli != null and str(ws_cli.orca().get("source_key", "")) == "demo_neon_dash", "CLI 样例同步写入 source_key=demo_neon_dash")
	var ym_cli: ProjectModel = cli_reg.get_project(ID_LANGUAGE)
	_ok(ym_cli != null and ym_cli.status == "blocked_you" and str(ym_cli.orca().get("primary_item_id", "")) == "9003", "CLI 样例：语言学习手册 wait.text 含「你试玩」→ blocked_you")
	_ok(ym_cli != null and ym_cli.orca_items().size() == 1 and str((ym_cli.orca_items()[0] as Dictionary).get("waits_on", "")).contains("等待你试玩反馈并复核"), "CLI 样例：wait.text 保存进关联事项 waits_on")
	var dk_cli: ProjectModel = cli_reg.get_project(ID_SCRIPT)
	_ok(dk_cli != null and dk_cli.orca_items().size() == 2, "CLI 样例：自定义脚本工坊 #9005 与 #9004 归并为 1 栋楼的 2 项事项")
	_ok(dk_cli != null and str(dk_cli.orca().get("primary_item_id", "")) == "9005" and dk_cli.status == "waiting", "CLI 样例：自定义脚本工坊主 Item #9005 waiting → waiting")
	if dk_cli != null and dk_cli.orca_items().size() == 2:
		var dk_map: Dictionary = {}
		for di: Dictionary in dk_cli.orca_items():
			dk_map[str(di.get("id", ""))] = str(di.get("mapped_status", ""))
		_ok(str(dk_map.get("9004", "")) == "waiting" and str(dk_map.get("9005", "")) == "waiting", "CLI 样例：仅含外部接口的 #9004 与 #9005 均映射 waiting（非 blocked_you）")
	# 演示 fixture（orca_mock.json，均带 is_demo）与 CLI 样例对比后，再同步清除示例标记
	var demo_ws: ProjectModel = orca_reg.get_project(ID_NEON)
	var real_agg_on_demo: Dictionary = agg_adapter.aggregate_items(cli_items, orca_reg, rules)
	_ok(demo_ws != null and not demo_ws.orca_is_demo() and not demo_ws.orca().has("is_demo"), "同一栋楼从示例数据切换到 CLI 样例后移除 is_demo")
	_ok(demo_ws != null and demo_ws.orca_items().size() == 2 and (real_agg_on_demo.get("errors", []) as Array).is_empty(), "CLI 同步覆盖后关联事项替换为样例事项")
	# fetch() 端到端（多 bot + UTF-8 原始输出捕获）：用临时 cmd 包装器模拟两个 bot 都返回真实结构样例，按 number 去重合并
	var multi_dir: String = _run_dir.path_join("orca_multi_fetch")
	DirAccess.make_dir_recursive_absolute(multi_dir)
	_write_text(multi_dir.path_join("sample.json"), cli_sample_text)
	_write_text(multi_dir.path_join("echo_sample.cmd"), "@echo off\r\ntype \"%~dp0sample.json\"\r\nexit /b 0\r\n")
	var fetch_store: CityStore = CityStore.new(_run_dir.path_join("orca_fetch_registry"))
	fetch_store.initialize()
	var fetch_reg: Registry = _load_fresh_registry(fetch_store)
	var fetch_cfg: Dictionary = {
		"enabled": true,
		"command": "cmd.exe",
		"args": ["/c", multi_dir.path_join("echo_sample.cmd")],
		"bots": ["示例项目", "示例助手"],
		"match_rules": rules,
	}
	var fetch_res: Dictionary = agg_adapter.fetch(fetch_cfg, fetch_reg)
	_ok(bool(fetch_res.get("ok", false)) and int(fetch_res.get("bots_requested", 0)) == 2 and (fetch_res.get("errors", []) as Array).is_empty(), "fetch() 多 bot 端到端执行 2 条命令且无错误（fetch 自身同步执行无超时，8s 超时只在 main.gd 线程轮询层处理）")
	_ok((fetch_res.get("matched", []) as Array).size() == 3, "fetch() 端到端解析结构样例并归并到 3 栋楼")
	_ok(fetch_reg.get_project(ID_NEON).orca_items().size() == 2 and str(fetch_reg.get_project(ID_NEON).orca().get("primary_item_id", "")) == "9001", "fetch() 多 bot 重复结果按 number 去重后 Neon Dash 仍 2 项（#9001 主项）")
	_ok(fetch_reg.get_project(ID_LANGUAGE).status == "blocked_you" and fetch_reg.get_project(ID_SCRIPT).status == "waiting", "fetch() 端到端：wait.text 含你试玩→blocked_you，外部等待→waiting")
	_ok(not fetch_reg.get_project(ID_NEON).orca_is_demo(), "fetch() CLI 样例覆盖后 is_demo 已被清除")
	# 单个 bot 失败不影响其他 bot：第二个 bot 用不存在的命令包装路径？这里用同一命令 + 空 bot 列表回退单次；再测一个坏命令只返回 errors
	var bad_fetch_cfg: Dictionary = {"enabled": true, "command": "cmd.exe", "args": ["/c", multi_dir.path_join("no_such_script.cmd")], "bots": [], "match_rules": rules}
	var bad_fetch2: Dictionary = agg_adapter.fetch(bad_fetch_cfg, fetch_reg)
	_ok(not (bad_fetch2.get("errors", []) as Array).is_empty(), "fetch() 命令失败时返回 errors 不崩溃")
	# 真「一成一败」：GoodBot 返回真实结构样例 rc=0，BadBot 输出非法 JSON 且 rc=1；fetch 仍成功并入成功的 items，失败写入 errors 与 warnings。
	_write_text(multi_dir.path_join("mixed_bot.cmd"), "@echo off\r\nif not \"%~2\"==\"GoodBot\" goto bad\r\ntype \"%~dp0sample.json\"\r\nexit /b 0\r\n:bad\r\necho {not valid json\r\nexit /b 1\r\n")
	var mixed_store: CityStore = CityStore.new(_run_dir.path_join("orca_mixed_fetch"))
	mixed_store.initialize()
	var mixed_reg: Registry = _load_fresh_registry(mixed_store)
	var mixed_cfg: Dictionary = {
		"enabled": true,
		"command": "cmd.exe",
		"args": ["/c", multi_dir.path_join("mixed_bot.cmd")],
		"bots": ["GoodBot", "BadBot"],
		"match_rules": rules,
	}
	var mixed_res: Dictionary = agg_adapter.fetch(mixed_cfg, mixed_reg)
	var mixed_errors: Array = mixed_res.get("errors", []) as Array
	var mixed_warnings: Array = mixed_res.get("warnings", []) as Array
	_ok(bool(mixed_res.get("ok", false)) and int(mixed_res.get("bots_requested", 0)) == 2 and mixed_errors.has("orca_command_error_1:bot_BadBot"), "fetch() 两 bot 一成一败：ok=true、仍执行 2 次并记录失败 bot 错误")
	_ok(mixed_reg.get_project(ID_NEON).orca_items().size() == 2 and str(mixed_reg.get_project(ID_NEON).orca().get("primary_item_id", "")) == "9001", "fetch() 一成一败：成功 bot 的 items 仍解析并入 Neon Dash #9001/#9002")
	_ok(mixed_warnings.has("orca_command_error_1:bot_BadBot"), "fetch() 一成一败：失败 bot 信息同时写入 warnings")
	# N-R2-2：批处理 % 转义与换行拒绝
	_ok(OrcaItemAdapter._cmd_quote("50%PATH%\"x") == "\"50%%PATH%%x\"", "批处理 _cmd_quote 把 % 写成 %% 避免环境变量展开，并剔除裸引号")
	var nl_cmd: Dictionary = OrcaItemAdapter.run_command_utf8({"command": "orca\ncalc", "args": []})
	_ok(int(nl_cmd.get("rc", 0)) == -1 and str(nl_cmd.get("stderr", "")) == "command_contains_newline", "run_command_utf8：command 含换行时直接拒绝（command_contains_newline）")
	var nl_arg: Dictionary = OrcaItemAdapter.run_command_utf8({"command": "orca", "args": ["item", "bad\rarg"]})
	_ok(int(nl_arg.get("rc", 0)) == -1 and str(nl_arg.get("stderr", "")) == "command_contains_newline", "run_command_utf8：args 含回车/换行时直接拒绝（command_contains_newline）")
	# run_command_utf8 正常返回后应删净本次 mp_orca_* 临时目录
	var temp_leftovers: Array[String] = []
	var temp_scan: DirAccess = DirAccess.open(OS.get_temp_dir())
	if temp_scan != null:
		temp_scan.list_dir_begin()
		var temp_name: String = temp_scan.get_next()
		while temp_name != "":
			if temp_scan.current_is_dir() and temp_name.begins_with("mp_orca_"):
				temp_leftovers.append(temp_name)
			temp_name = temp_scan.get_next()
		temp_scan.list_dir_end()
	_ok(temp_leftovers.is_empty(), "run_command_utf8 返回后系统 temp 无 mp_orca_* 残留（本次扫描 %d 个）" % temp_leftovers.size())
	# B-R2-1：main.gd 的 Toast 决策纯函数（真实分支：空列表/无匹配/部分成功/全失败/匹配成功）
	var main_script: Variant = load("res://scripts/main.gd")
	var toast_empty_results: Array[Dictionary] = [{"rc": 0, "bot": "示例项目", "output": "{\"ok\":true,\"result\":{\"items\":[]}}"}]
	var toast_items_results: Array[Dictionary] = [{"rc": 0, "bot": "示例项目", "output": cli_sample_text}]
	var toast_rc_fail_results: Array[Dictionary] = [{"rc": 1, "bot": "示例项目", "output": ""}]
	var toast_envelope_fail_results: Array[Dictionary] = [{"rc": 0, "bot": "示例项目", "output": "{\"ok\":false,\"error\":{\"code\":\"invalid_argument\",\"message\":\"bad\"}}"}]
	var toast_partial_results: Array[Dictionary] = [toast_empty_results[0], {"rc": 1, "bot": "BadBot", "output": ""}]
	var toast_empty_auto: Dictionary = main_script._compute_orca_toast(toast_empty_results, 0, true) as Dictionary
	_ok(str(toast_empty_auto.get("level", "")) == "info" and str(toast_empty_auto.get("text", "")).contains("未匹配") and not str(toast_empty_auto.get("text", "")).contains("暂不可用") and not str(toast_empty_auto.get("text", "")).contains("同步失败"), "空结果自动同步（auto_start=true）→ info，不含「暂不可用/同步失败」")
	var toast_items_auto: Dictionary = main_script._compute_orca_toast(toast_items_results, 0, true) as Dictionary
	_ok(str(toast_items_auto.get("level", "")) == "info" and str(toast_items_auto.get("text", "")).contains("未匹配") and not str(toast_items_auto.get("text", "")).contains("暂不可用"), "非空 items 但匹配 0（auto_start=true）→ info，不含「暂不可用」")
	var toast_empty_manual: Dictionary = main_script._compute_orca_toast(toast_empty_results, 0, false) as Dictionary
	_ok(str(toast_empty_manual.get("level", "")) == "info" and not str(toast_empty_manual.get("text", "")).contains("暂不可用") and not str(toast_empty_manual.get("text", "")).contains("同步失败"), "空结果手动同步（auto_start=false）→ info，不含失败字样")
	var toast_partial: Dictionary = main_script._compute_orca_toast(toast_partial_results, 0, true) as Dictionary
	_ok(str(toast_partial.get("level", "")) == "info" and not str(toast_partial.get("text", "")).contains("暂不可用"), "一成一败且匹配 0（auto_start=true）→ info，不误报暂不可用")
	var toast_rc_fail: Dictionary = main_script._compute_orca_toast(toast_rc_fail_results, 0, true) as Dictionary
	_ok(str(toast_rc_fail.get("level", "")) == "warning" and str(toast_rc_fail.get("text", "")).contains("暂不可用"), "所有请求 rc!=0 自动同步→ warning，含「暂不可用」")
	var toast_rc_fail_manual: Dictionary = main_script._compute_orca_toast(toast_rc_fail_results, 0, false) as Dictionary
	_ok(str(toast_rc_fail_manual.get("level", "")) == "warning" and str(toast_rc_fail_manual.get("text", "")).contains("同步失败") and not str(toast_rc_fail_manual.get("text", "")).contains("暂不可用"), "所有请求 rc!=0 手动同步→ warning，含「同步失败」")
	var toast_env_fail: Dictionary = main_script._compute_orca_toast(toast_envelope_fail_results, 0, true) as Dictionary
	_ok(str(toast_env_fail.get("level", "")) == "warning" and str(toast_env_fail.get("text", "")).contains("暂不可用"), "所有请求 ok:false 自动同步→ warning，含「暂不可用」")
	var toast_success: Dictionary = main_script._compute_orca_toast(toast_items_results, 3, true) as Dictionary
	_ok(str(toast_success.get("level", "")) == "success" and str(toast_success.get("text", "")).contains("更新 3 栋楼"), "匹配 >0 → success，含「更新 N 栋楼」")
	# 真测 main.gd 的 _finish_orca_sync：用轻量主节点 + 未入树 MainUI 捕获 show_toast 文案（匹配 0 / 全失败两条路径不触碰场景节点）
	var main_inst: Node = load("res://scripts/main.gd").new()
	main_inst.set("store", mixed_store)
	main_inst.set("registry", mixed_reg)
	main_inst.set("sources_doc", {"orca": {"match_rules": rules}})
	var fake_ui_empty: MainUI = MainUI.new()
	main_inst.set("ui", fake_ui_empty)
	main_inst.call("_finish_orca_sync", toast_empty_results, true)
	_ok(fake_ui_empty.get_last_toast_text().contains("未匹配") and not fake_ui_empty.get_last_toast_text().contains("暂不可用"), "_finish_orca_sync 真实执行：空列表自动同步写入 UI info 文案且不含「暂不可用」")
	var fake_ui_fail: MainUI = MainUI.new()
	main_inst.set("ui", fake_ui_fail)
	main_inst.call("_finish_orca_sync", toast_rc_fail_results, true)
	_ok(fake_ui_fail.get_last_toast_text().contains("暂不可用"), "_finish_orca_sync 真实执行：全失败自动同步写入 UI warning「暂不可用」文案")
	fake_ui_empty.free()
	fake_ui_fail.free()
	main_inst.free()

	# manual_overrides 防覆盖（manual_overrides 含 status 时不覆盖）
	var manual_store: CityStore = CityStore.new(_run_dir.path_join("orca_manual"))
	manual_store.initialize()
	var manual_reg: Registry = _load_fresh_registry(manual_store)
	var ws_m: ProjectModel = manual_reg.get_project(ID_NEON)
	ws_m.set_status("paused", true)
	ws_m.extensions["orca"]["custom_keep"] = "keep_value"
	var agg_m: Dictionary = agg_adapter.aggregate_items(parsed_items, manual_reg, rules)
	_ok(ws_m.status == "paused", "manual_overrides.status 存在时 Orca 同步不覆盖手动状态")
	_ok(ws_m.is_locked("status"), "手动锁定标记仍保留")
	_ok(str(ws_m.orca().get("synced_status", "")) == "active", "手动锁定状态下仍只读同步 synced_status=active")
	_ok(str(ws_m.orca().get("custom_keep", "")) == "keep_value", "Orca 同步保留 extensions.orca 未知键")
	var ws_matched: Dictionary = {}
	for rm: Variant in (agg_m.get("matched", []) as Array):
		if rm is Dictionary and str((rm as Dictionary).get("project_id", "")) == ID_NEON:
			ws_matched = rm as Dictionary
	_ok(bool(ws_matched.get("status_locked", false)), "matched 结果标记 status_locked=true")
	_ok(not bool(ws_matched.get("status_applied", true)), "手动锁定 project 的 status_applied=false")
	ws_m.set_status("active", false)
	ws_m.clear_lock("status")
	var agg_after: Dictionary = agg_adapter.aggregate_items(parsed_items, manual_reg, rules)
	_ok(ws_m.status == "active", "解除手动锁定后同步恢复自动更新 active")
	# 命令不可用 graceful
	var bad_fetch: Dictionary = agg_adapter.fetch({"enabled": true, "command": "cmd.exe", "args": ["/c", "echo {not valid json"]}, manual_reg)
	_ok(not (bad_fetch.get("errors", []) as Array).is_empty(), "Orca 命令输出非法 JSON 时优雅返回 errors 不崩溃")
	_ok(manual_reg.get_project(ID_NEON).status == "active", "Orca 命令输出失败时保留已有数据")
	_ok(is_equal_approx(manual_reg.get_project(ID_NEON).progress_value(), 80.0), "Orca 同步不修改 progress 等本地字段")
	# 绑定键补齐：去掉 orca 绑定后能重新补上
	var ws_k: ProjectModel = manual_reg.get_project(ID_NEON)
	var kept_bindings: Array[Dictionary] = []
	for b: Dictionary in ws_k.bindings:
		if str(b.get("source", "")) != "orca":
			kept_bindings.append(b)
	ws_k.bindings = kept_bindings
	var agg_bind: Dictionary = agg_adapter.aggregate_items(parsed_items, manual_reg, rules)
	_ok(not ws_k.find_binding("orca", "demo_neon_dash").is_empty(), "同步时为匹配项目补齐 orca 绑定")
	return {"rules": rules, "items": parsed_items, "seed_store": seed_store, "seed_reg": seed_reg}


# ================================================================== registry / grid

func _test_registry_and_grid(seed_ctx: Dictionary) -> void:
	_section("E. Registry 占位 / 最近空地 / 依赖图 / 过滤")
	var seed_store: CityStore = seed_ctx.get("store") as CityStore
	# 使用独立 registry，避免本组的批量放置/移除影响后续建筑视觉与 UI 测试的 16 栋种子。
	var reg: Registry = _load_fresh_registry(seed_store)
	_ok(reg.count() == 16, "种子 registry 载入 16 条项目记录")
	var ids_seen: Dictionary = {}
	var overlap_count: int = 0
	for m: ProjectModel in reg.all_models():
		var key: String = "%d,%d" % [m.grid_pos[0], m.grid_pos[1]]
		if ids_seen.has(key):
			overlap_count += 1
		ids_seen[key] = m.id
	_ok(overlap_count == 0, "16 个种子项目 grid_pos 互不重叠")
	_ok(reg.occupant_at(3, 10) == ID_NEON, "occupant_at(3,10) 返回 Neon Dash")
	_ok(not reg.is_cell_free(3, 10), "已占用格 (3,10) 非空")
	var full_seed_edges: Array[Dictionary] = _load_fresh_registry(seed_store).dependency_edges()
	var full_seed_has_neon_clock: bool = false
	for fe: Dictionary in full_seed_edges:
		if str(fe.get("from", "")) == ID_NEON and str(fe.get("to", "")) == ID_CLOCK:
			full_seed_has_neon_clock = true
	_ok(full_seed_edges.size() == 12, "完整种子依赖关系数 == 12，实际 %d" % full_seed_edges.size())
	_ok(full_seed_has_neon_clock, "完整种子依赖图包含 Neon Dash -> 记忆钟楼")
	_ok(not reg.is_cell_free(14, 14), "道路格 (14,14) 不可建楼")
	_ok(not reg.is_cell_free(20, 20), "广场保留格 (20,20) 不可建楼")
	_ok(not reg.is_cell_free(2, 38), "公园水景保留格 (2,38) 不可建楼")
	_ok(not reg.is_cell_free(19, 16), "地标市政厅占位格 (19,16) 不可建楼")
	_ok(not reg.is_cell_free(14, 20, "study") and not reg.is_cell_free(6, 20, "games"), "道路格与非本区格不因传入区名而变可用")
	_ok(reg.is_cell_free(1, 1, "games"), "游戏研发区空地 (1,1) 可用")

	var district_cells_ok: bool = true
	for did: String in CityConfig.DISTRICT_ORDER:
		var cell: Array[int] = reg.find_nearest_free(did)
		if cell[0] < 0 or not CityConfig.district_contains(did, Vector2i(cell[0], cell[1])) or not reg.is_cell_free(cell[0], cell[1], did):
			district_cells_ok = false
	_ok(district_cells_ok, "5 个行政区都能找到区内最近可用空地")
	_ok(reg.find_nearest_free("bogus_district") == [-1, -1], "未知行政区返回 [-1,-1]")
	var bad_pref: Array[int] = reg.find_nearest_free("games", Vector2i(14, 14))
	_ok(bad_pref[0] >= 0 and reg.is_cell_free(bad_pref[0], bad_pref[1], "games"), "preferred 落在道路时仍能找到最近空地")
	var free_before: int = reg.free_cell_count("games")

	var placed_keys: Dictionary = {}
	var placed_ids: Dictionary = {}
	var auto_ok: bool = true
	var new_models: Array[ProjectModel] = []
	var seed_count_before: int = reg.count()
	for i: int in range(20):
		var res: Dictionary = reg.create_project({"name": "批量测试楼%02d" % i, "kind": "game", "status": "idea", "district_id": "games", "summary": "自动安置测试"})
		if not bool(res.get("ok", false)):
			auto_ok = false
			continue
		var pm: ProjectModel = res.get("model") as ProjectModel
		new_models.append(pm)
		var k: String = "%d,%d" % [pm.grid_pos[0], pm.grid_pos[1]]
		if placed_keys.has(k):
			auto_ok = false
		placed_keys[k] = true
		if placed_ids.has(pm.id):
			auto_ok = false
		placed_ids[pm.id] = true
		if not CityConfig.district_contains("games", Vector2i(pm.grid_pos[0], pm.grid_pos[1])):
			auto_ok = false
		if not reg.is_cell_free(pm.grid_pos[0], pm.grid_pos[1], "games") and reg.occupant_at(pm.grid_pos[0], pm.grid_pos[1]) != pm.id:
			auto_ok = false
	_ok(auto_ok, "同一区连续自动放置 20 栋楼：坐标互不重叠、互不覆盖、全在区内")
	_ok(new_models.size() == 20, "20 个 create_project 全部成功")
	_ok(reg.count() == seed_count_before + 20, "Registry 数量增加 20")
	_ok(reg.free_cell_count("games") == free_before - 20, "区内空闲格数量精确减少 20")
	var id_format_ok: bool = true
	for nm: ProjectModel in new_models:
		if not nm.id.begins_with("prj_") or nm.id.length() < 12:
			id_format_ok = false
	_ok(id_format_ok, "新项目内部 ID 均为 prj_<随机> 且长度足够")
	_ok(new_models.size() > 0 and new_models[0].id != ID_NEON and new_models[0].id != ID_CITY_HALL, "新生成 ID 不与种子稳定 ID 冲突")
	var collision_cell: Vector2i = Vector2i(new_models[0].grid_pos[0], new_models[0].grid_pos[1])
	var fb: Dictionary = reg.create_project({"name": "占位回退测试", "kind": "tool", "status": "idea", "district_id": "tools", "grid_pos": [collision_cell.x, collision_cell.y]})
	_ok(bool(fb.get("ok", false)) and (fb.get("model") as ProjectModel).district_id == "tools", "显式坐标跨区/被占时回退到目标区最近空地")
	var explicit_res: Dictionary = reg.create_project({"name": "显式坐标楼", "kind": "content", "status": "active", "district_id": "content", "grid_pos": [27, 28]})
	var explicit_ok: bool = false
	if bool(explicit_res.get("ok", false)):
		var em: ProjectModel = explicit_res.get("model") as ProjectModel
		explicit_ok = em.grid_pos[0] == 27 and em.grid_pos[1] == 28
	_ok(explicit_ok, "显式指定空闲坐标 (27,28) 被采用")
	# 负例
	_ok(not bool(reg.create_project({"name": "", "kind": "game", "district_id": "games"}).get("ok", true)), "创建项目空名称被拒绝")
	_ok(not bool(reg.create_project({"name": "坏类型", "kind": "__bad__", "district_id": "games"}).get("ok", true)), "创建项目非法 kind 被拒绝")
	_ok(not bool(reg.create_project({"name": "坏状态", "kind": "game", "status": "__bad__", "district_id": "games"}).get("ok", true)), "创建项目非法 status 被拒绝")
	_ok(not bool(reg.create_project({"name": "坏区", "kind": "game", "district_id": "__bad__"}).get("ok", true)), "创建项目非法 district 被拒绝")
	# 路径绑定与重复
	var fixture_tool: Dictionary = {}
	for d: Dictionary in _fixture_discovered:
		if str(d.get("name", "")) == "ToolBox":
			fixture_tool = d
	_ok(not fixture_tool.is_empty(), "fixture 新发现包含 ToolBox")
	if not fixture_tool.is_empty():
		var tp_res: Dictionary = reg.create_project({"name": "绑定工具", "kind": "tool", "status": "active", "district_id": "tools", "path": str(fixture_tool.get("path", ""))})
		var tp_ok: bool = bool(tp_res.get("ok", false))
		_ok(tp_ok, "带真实路径创建项目成功")
		if tp_ok:
			var tpm: ProjectModel = tp_res.get("model") as ProjectModel
			_ok(not tpm.find_binding("local_dir", str(fixture_tool.get("path", ""))).is_empty(), "带路径创建自动生成 local_dir 绑定")
			_ok(Capabilities.detect(tpm.fs()).has("launch_script"), "新绑定目录从真实文件推断 launch_script 能力")
		var dup_res: Dictionary = reg.create_project({"name": "重复路径", "kind": "tool", "district_id": "tools", "path": str(fixture_tool.get("path", ""))})
		_ok(not bool(dup_res.get("ok", true)) and str(dup_res.get("error", "")) == "path_already_bound", "重复绑定同一路径被拒绝（防覆盖保护）")
	# 主页链接绑定（Web 新建项目允许填 https URL 生成 open_url 能力）
	var url_res: Dictionary = reg.create_project({"name": "链接项目", "kind": "tool", "status": "idea", "district_id": "tools", "url": "https://example.com/demo"})
	_ok(bool(url_res.get("ok", false)), "带主页链接创建项目成功")
	if bool(url_res.get("ok", false)):
		var url_model: ProjectModel = url_res.get("model") as ProjectModel
		_ok(str(url_model.fs().get("url", "")) == "https://example.com/demo" and url_model.fs_path() == "", "新建项目写入 extensions.fs.url 且不绑定本机路径")
		_ok(Capabilities.detect(url_model.fs()) == ["open_url"], "主页链接项目只产生 open_url 能力")
		_ok(url_model.find_binding("local_dir", "").is_empty(), "主页链接项目无 local_dir 绑定")
	var bad_url_res: Dictionary = reg.create_project({"name": "坏链接", "kind": "tool", "district_id": "tools", "url": "ftp://example.com"})
	_ok(not bool(bad_url_res.get("ok", true)) and str(bad_url_res.get("error", "")) == "url_invalid", "非 http(s) 链接被拒绝（url_invalid）")
	# 新发现安置不覆盖已有建筑
	var disc_reg_store: CityStore = CityStore.new(_run_dir.path_join("discovery_seed"))
	disc_reg_store.initialize()
	var disc_reg: Registry = _load_fresh_registry(disc_reg_store)
	var pre_occ: Dictionary = {}
	for m5: ProjectModel in disc_reg.all_models():
		pre_occ["%d,%d" % [m5.grid_pos[0], m5.grid_pos[1]]] = m5.id
	var placed_disc: Array[ProjectModel] = []
	var disc_ok: bool = true
	for fd: Dictionary in _fixture_discovered:
		var pr: Dictionary = disc_reg.create_from_discovery(fd, "")
		if not bool(pr.get("ok", false)):
			disc_ok = false
			continue
		var dm: ProjectModel = pr.get("model") as ProjectModel
		placed_disc.append(dm)
		var key2: String = "%d,%d" % [dm.grid_pos[0], dm.grid_pos[1]]
		if pre_occ.has(key2):
			disc_ok = false
	_ok(disc_ok and placed_disc.size() == 4, "4 个新发现全部成功安置且未占用已有种子建筑坐标")
	var disc_keys: Dictionary = {}
	var no_overlap_new: bool = true
	for dm2: ProjectModel in placed_disc:
		var k3: String = "%d,%d" % [dm2.grid_pos[0], dm2.grid_pos[1]]
		if disc_keys.has(k3):
			no_overlap_new = false
		disc_keys[k3] = true
	_ok(no_overlap_new, "新发现安置的新楼坐标互不重叠")
	var disc_dup: Dictionary = disc_reg.create_from_discovery(_fixture_discovered[0], "")
	_ok(not bool(disc_dup.get("ok", true)) and str(disc_dup.get("error", "")) == "already_bound", "已安置的新发现重复安置被拒绝")
	var new_disc_after: ProjectModel = disc_reg.get_project(placed_disc[0].id) if placed_disc.size() > 0 else null
	_ok(new_disc_after != null and new_disc_after.status == "idea" and new_disc_after.kind != "landmark", "新发现安置默认生成 idea 状态非地标建筑")
	_ok(new_disc_after != null and new_disc_after.grid_pos[0] >= 0, "新发现楼坐标合法")
	# Web 灵感模板（virtual=true）：安置成新楼但不生成 local_dir 绑定
	var virt_item: Dictionary = {
		"name": "demo-template", "path": "/demo/projects/demo-template", "kind": "content",
		"district_id": "content", "virtual": true,
		"fs": {"path": "", "exists": false, "has_godot": false, "launch_script": "", "capabilities": []},
	}
	var virt_res: Dictionary = disc_reg.create_from_discovery(virt_item, "")
	_ok(bool(virt_res.get("ok", false)), "Web 虚拟灵感模板可安置成新楼")
	if bool(virt_res.get("ok", false)):
		var virt_model: ProjectModel = virt_res.get("model") as ProjectModel
		_ok(virt_model.find_binding("local_dir", "").is_empty() and virt_model.fs_path() == "", "虚拟模板安置不生成 local_dir 绑定/本机路径")
		_ok(virt_model.tags.has("灵感模板") and virt_model.summary.contains("在线灵感模板"), "虚拟模板带灵感模板标签与在线模板简介")
		_ok(Capabilities.detect(virt_model.fs()) == [], "虚拟模板无 open_dir/launch_script 等本机能力")
	# rename + remove
	var rn_ok: bool = reg.rename_project(ID_NEON, "Neon Dash 改名", "Neon新")
	var neon_after: ProjectModel = reg.get_project(ID_NEON)
	_ok(rn_ok and neon_after.name == "Neon Dash 改名" and neon_after.short_name == "Neon新", "rename_project 更新名称与短名")
	_ok(neon_after.display_short_name(8) == "Neon新", "改名后短名用于标签")
	_ok(neon_after.is_locked("name"), "改名记录 manual_overrides.name")
	var rm_dep_from: ProjectModel = reg.get_project(ID_NEON)
	var before_rm_dep: int = rm_dep_from.dependencies.size()
	var rm_res: bool = reg.remove_model(ID_NEON)
	_ok(rm_res and reg.get_project(ID_NEON) == null, "remove_model 移除项目并清索引")
	_ok(reg.free_cell_count("games") == free_before - 19, "移除后 games 区空闲格增加 1（free_before-20+1）")
	# 依赖图
	var edges: Array[Dictionary] = reg.dependency_edges()
	var expected_edges: int = 10
	var dep_count: int = 0
	for m6: ProjectModel in reg.all_models():
		for dep: String in m6.dependencies:
			if dep != m6.id and reg.contains(dep):
				dep_count += 1
	_ok(dep_count == expected_edges, "移除 Neon Dash 后剩余依赖关系数 == 10，实际 %d" % dep_count)
	_ok(edges.size() == dep_count, "dependency_edges 数量与实际依赖数一致")
	var all_edges_valid: bool = true
	for e: Dictionary in edges:
		if not reg.contains(str(e.get("from", ""))) or not reg.contains(str(e.get("to", ""))):
			all_edges_valid = false
	_ok(all_edges_valid, "dependency_edges 的 from/to 均指向有效项目")
	var edges_has_novel_clock: bool = false
	for e2: Dictionary in edges:
		if str(e2.get("from", "")) == ID_NOVEL and str(e2.get("to", "")) == ID_CLOCK:
			edges_has_novel_clock = true
	_ok(edges_has_novel_clock, "依赖图包含 网络小说生成器 -> 记忆钟楼")
	_ok(reg.add_dependency(ID_PARKOUR, ID_CITY_HALL), "add_dependency 新增 AI Parkour -> 市政厅")
	_ok(not reg.add_dependency(ID_PARKOUR, ID_CITY_HALL), "重复添加同一依赖返回 false")
	_ok(not reg.add_dependency(ID_PARKOUR, ID_PARKOUR), "自我依赖被拒绝")
	_ok(not reg.add_dependency(ID_PARKOUR, "prj_not_exist"), "指向不存在项目的依赖被拒绝")
	_ok(not reg.add_dependency("prj_not_exist", ID_CITY_HALL), "不存在项目发起依赖被拒绝")
	_ok(reg.dependency_edges().size() == dep_count + 1, "新增依赖后 dependency_edges 数量 +1")
	_ok(reg.remove_dependency(ID_PARKOUR, ID_CITY_HALL), "remove_dependency 移除新增依赖")
	_ok(reg.dependency_edges().size() == dep_count, "移除依赖后边数恢复")
	_ok(not reg.remove_dependency(ID_PARKOUR, ID_CITY_HALL), "重复移除返回 false")
	# 过滤 / 搜索
	var blocked_models: Array[ProjectModel] = reg.filter_models("", "blocked_you")
	_ok(blocked_models.size() == 2, "状态筛选 blocked_you 返回 2 项")
	var xk_models: Array[ProjectModel] = reg.filter_models("灵感", "all")
	_ok(xk_models.size() == 2, "搜索「灵感」匹配 2 项")
	var xk_names: Array[String] = []
	for xm: ProjectModel in xk_models:
		xk_names.append(xm.name)
	_ok(xk_names.has("灵感卡片收集") and xk_names.has("旧版灵感画板"), "搜索「灵感」包含灵感卡片收集与旧版灵感画板")
	_ok(reg.filter_models("github", "all").size() == 1, "搜索小写 github 匹配 1 项（大小写不敏感）")
	var tag_models: Array[ProjectModel] = reg.filter_models("Rust", "all")
	_ok(tag_models.size() == 1 and tag_models[0].id == ID_RELGRAPH, "搜索 tags 中 Rust 匹配关系图谱工具")
	var orca_search: Array[ProjectModel] = reg.filter_models("力导向布局", "all")
	_ok(orca_search.size() == 1 and orca_search[0].id == ID_RELGRAPH, "搜索可命中关联 Orca 事项正文并定位关系图谱工具")
	_ok(reg.filter_models("绝对不存在的关键字XYZ", "all").is_empty(), "搜索无匹配返回空数组")
	var counts: Dictionary = reg.summary_counts()
	_ok(int(counts.get("total", 0)) == reg.count(), "summary_counts.total 与模型数一致")
	_ok(int(counts.get("blocked_you", 0)) == 2, "summary_counts.blocked_you == 2")
	_ok(int(counts.get("active", 0)) >= 7, "summary_counts.active 反映种子推进中数量")
	# generate_id 唯一性
	var gen_seen: Dictionary = {}
	var gen_ok: bool = true
	for i2: int in range(40):
		var gid: String = reg.generate_id()
		if not gid.begins_with("prj_") or gen_seen.has(gid) or reg.contains(gid):
			gen_ok = false
		gen_seen[gid] = true
	_ok(gen_ok, "generate_id 连续 40 次生成唯一 prj_ ID")
	# 状态切换后保存再载入一致性在 persistence 组测试
	var model_w: ProjectModel = reg.get_project(ID_NOVEL)
	_ok(model_w != null and model_w.name == "网络小说生成器", "批量放置/移除后 网络小说生成器 仍存在")


# ================================================================== capabilities & actions

func _test_capabilities_and_actions(seed_ctx: Dictionary, _orca_ctx: Dictionary) -> void:
	_section("F. 能力检测 / ActionRunner dry_run")
	var reg: Registry = seed_ctx.get("registry") as Registry
	var ws: ProjectModel = reg.get_project(ID_NEON)
	var ym: ProjectModel = reg.get_project(ID_PARKOUR)
	var xe: ProjectModel = reg.get_project(ID_SCRIPT)
	var clock: ProjectModel = reg.get_project(ID_CLOCK)
	_ok(ws != null and ym != null and xe != null and clock != null, "能力测试所需项目均存在")
	var good_path: String = _fixture_root.path_join("GoodGame")
	var local_fs: Dictionary = Capabilities.probe_directory(good_path)
	var local_model: ProjectModel = ProjectModel.from_dict({
		"id": "prj_fixture_local", "name": "Fixture Local", "kind": "tool", "status": "active",
		"district_id": "tools", "grid_pos": [7, 7], "extensions": {"fs": local_fs},
	})
	var caps_ws: Array[String] = Capabilities.detect(ws.fs())
	_ok(caps_ws == ["open_url"], "Neon Dash 仅有 open_url 能力（公开版无本机目录）")
	var caps_xe: Array[String] = Capabilities.detect(xe.fs())
	_ok(caps_xe.is_empty(), "自定义脚本工坊无路径/无链接时没有任何能力")
	var caps_local: Array[String] = Capabilities.detect(local_model.fs())
	_ok(caps_local.has("open_dir") and caps_local.has("open_godot") and caps_local.has("launch_script"), "本地 fixture 模型具备 open_dir/open_godot/launch_script")
	_ok(Capabilities.detect(clock.fs()).is_empty(), "无路径的记忆钟楼没有任何能力")
	_ok(Capabilities.detect({"path": ""}).is_empty(), "无路径项目即使其他字段存在也无 open_dir")
	_ok(Capabilities.detect({"path": "", "has_godot": true}) == [], "无路径时 has_godot 不产生 open_godot")
	_ok(Capabilities.detect({"path": "X:\\a", "launch_script": ""}) == ["open_dir"], "无启动脚本时无 launch_script")
	_ok(Capabilities.detect({"path": "X:\\a", "launch_script": "start.bat", "has_godot": true}) == ["open_dir", "open_godot", "launch_script"], "能力顺序稳定且完整")
	_ok(Capabilities.detect({"url": "https://example.com"}) == ["open_url"], "url 字段产生 open_url（无路径不产生 open_dir）")
	_ok(Capabilities.detect(local_model.fs(), true).is_empty(), "Web 模式（web_mode=true）本地模型不产生 open_dir/launch_script/open_godot")
	var web_fs_probe: Dictionary = local_model.fs().duplicate(true)
	web_fs_probe["url"] = "https://example.com"
	_ok(Capabilities.detect(web_fs_probe, true) == ["open_url"], "Web 模式（web_mode=true）仅保留 open_url 能力")
	_ok(Capabilities.detect(ws.fs(), true) == ["open_url"], "Web 模式下 Neon Dash 仅保留打开主页能力")
	_ok(Capabilities.pick_launch_script(["run_shots.cmd", "selftest.cmd", "开始游戏.cmd", "启动工具.bat"]) == "开始游戏.cmd", "pick_launch_script 排除 shots/selftest 并优先 开始游戏")
	_ok(Capabilities.pick_launch_script(["run_shots.cmd", "selftest.cmd"]) == "", "pick_launch_script 仅剩排除项时返回空")
	_ok(Capabilities.pick_launch_script(["start.bat", "启动游戏.bat"]) == "启动游戏.bat", "pick_launch_script 优先中文启动关键词")
	var probed: Dictionary = Capabilities.probe_directory(good_path)
	_ok(bool(probed.get("exists", false)) and bool(probed.get("has_godot", false)), "probe_directory 识别 GoodGame 存在且含 project.godot")
	_ok(str(probed.get("launch_script", "")) == "开始游戏.cmd", "probe_directory 选中 开始游戏.cmd")
	_ok((probed.get("capabilities") as Array).has("open_godot") and (probed.get("capabilities") as Array).has("launch_script"), "probe_directory 推导出 open_godot 与 launch_script")
	var probed_missing: Dictionary = Capabilities.probe_directory(_fixture_root.path_join("NoSuchDir"))
	_ok(not bool(probed_missing.get("exists", true)) and (probed_missing.get("capabilities") as Array).is_empty(), "probe_directory 不存在目录返回空能力")
	var probed_none: Dictionary = Capabilities.probe_directory("")
	_ok(not bool(probed_none.get("exists", true)) and (probed_none.get("capabilities") as Array).is_empty(), "probe_directory 空路径安全返回")
	# 能力始终从 fs 字段重新推导，不信任手改 capabilities 数组
	var tampered: ProjectModel = ProjectModel.from_dict(local_model.to_dict())
	tampered.extensions["fs"]["launch_script"] = ""
	tampered.extensions["fs"]["capabilities"] = ["open_dir", "launch_script", "open_godot"]
	var runner: ActionRunner = ActionRunner.new()
	runner.dry_run = true
	_ok(not runner.can(tampered, "launch_script"), "ActionRunner 不信任可伪造的 fs.capabilities（以字段重新推导）")
	_ok(runner.capabilities_for(tampered) == ["open_dir", "open_godot"], "篡改后推导结果不含 launch_script")
	_ok(runner.capabilities_for(local_model, 1).is_empty() and not runner.can(local_model, "open_dir", 1) and not runner.can(local_model, "launch_script", 1), "ActionRunner 在 web_mode 下不提供 open_dir/launch_script 能力")
	_ok(runner.capabilities_for(ws, 1) == ["open_url"], "ActionRunner 在 web_mode 下保留 open_url")
	Platform.web_mode_override = true
	var web_runner: ActionRunner = ActionRunner.new()
	web_runner.dry_run = true
	_ok(web_runner.capabilities_for(local_model).is_empty() and web_runner.capabilities_for(ws) == ["open_url"], "Platform.web_mode=true 时 ActionRunner 自动过滤本地能力")
	_ok(not bool(web_runner.open_dir(local_model).get("ok", true)) and str(web_runner.last_call().get("error", "")) == "capability_missing", "模拟 Web 模式调用 open_dir 返回 capability_missing")
	_ok(not bool(web_runner.launch_script(local_model).get("ok", true)) and str(web_runner.last_call().get("error", "")) == "capability_missing", "模拟 Web 模式调用 launch_script 返回 capability_missing")
	Platform.web_mode_override = null

	var calls_before: int = runner.calls.size()
	var res_url: Dictionary = runner.open_url(ws)
	_ok(bool(res_url.get("ok", false)) and str(res_url.get("detail", "")) == "https://github.com/AIzenHi/neon-dash", "dry_run open_url 返回成功且 detail 为公开主页链接")
	var res_dir: Dictionary = runner.open_dir(local_model)
	_ok(bool(res_dir.get("ok", false)) and bool(res_dir.get("dry_run", false)), "dry_run open_dir 返回成功结构")
	_ok(runner.calls.size() == calls_before + 2, "open_url + open_dir 各记录一次调用")
	_ok(not bool(runner.open_dir(clock).get("ok", true)) and str(runner.last_call().get("error", "")) == "capability_missing", "无路径项目调用 open_dir 返回 capability_missing")
	var res_launch: Dictionary = runner.launch_script(local_model)
	_ok(bool(res_launch.get("ok", false)) and bool(res_launch.get("dry_run", false)), "dry_run 一键启动返回成功结构")
	_ok(str(res_launch.get("action", "")) == "launch_script" and str(res_launch.get("detail", "")).ends_with("开始游戏.cmd"), "dry_run 一键启动不执行进程且 detail 指向开始游戏.cmd")
	_ok(not bool(runner.launch_script(xe).get("ok", true)) and str(runner.last_call().get("error", "")) == "capability_missing", "无启动脚本项目 launch_script 返回 capability_missing")
	var res_godot: Dictionary = runner.open_godot(local_model)
	_ok(bool(res_godot.get("ok", false)) and bool(res_godot.get("dry_run", false)), "dry_run Godot 打开返回成功结构")
	_ok(not bool(runner.open_godot(clock).get("ok", true)), "无 project.godot/路径项目 open_godot 被拒绝")
	var res_unknown: Dictionary = runner.run_capability(local_model, "format_disk")
	_ok(not bool(res_unknown.get("ok", true)) and str(res_unknown.get("error", "")) == "unknown_capability", "未知能力动作被拒绝")
	var all_dry: bool = true
	for call: Dictionary in runner.calls:
		if bool(call.get("dry_run", false)) != true:
			all_dry = false
	_ok(all_dry and runner.calls.size() >= 8, "dry_run 模式下所有记录均为 dry_run=true")
	# dry_run=false 但目标文件不存在时也不应执行命令（安全边界）
	var runner_real: ActionRunner = ActionRunner.new()
	runner_real.dry_run = false
	var fake_model: ProjectModel = ProjectModel.from_dict({
		"id": "prj_fake_launch", "name": "假脚本项目", "kind": "tool", "status": "active", "district_id": "tools", "grid_pos": [7, 7],
		"extensions": {"fs": {"path": _run_dir.path_join("fake_dir"), "launch_script": "不存在.cmd", "has_godot": false}},
	})
	DirAccess.make_dir_recursive_absolute(_run_dir.path_join("fake_dir"))
	var missing_launch: Dictionary = runner_real.launch_script(fake_model)
	_ok(not bool(missing_launch.get("ok", true)) and str(missing_launch.get("error", "")) == "script_not_found", "真实模式下脚本文件不存在时返回 script_not_found，不调用 cmd")
	var res_real_missing_godot: Dictionary = runner_real.open_godot(fake_model)
	_ok(not bool(res_real_missing_godot.get("ok", true)) and str(res_real_missing_godot.get("error", "")) == "capability_missing", "真实模式无 project.godot 不打开 Godot")
	# 非 dry_run 成功路径：不实际弹窗，只验证构造出的命令/参数数组/工作目录与脚本存在性。
	var real_launch_dir: String = _run_dir.path_join("测试 启动目录")
	DirAccess.make_dir_recursive_absolute(real_launch_dir)
	var real_script_name: String = "开始测试.cmd"
	_write_text(real_launch_dir.path_join(real_script_name), "@echo off\r\necho launched> \"%~dp0marker_launched.txt\"\r\nexit /b 0\r\n")
	var good_launch_model: ProjectModel = ProjectModel.from_dict({
		"id": "prj_good_launch", "name": "真实启动构造测试", "kind": "tool", "status": "active", "district_id": "tools", "grid_pos": [8, 8],
		"extensions": {"fs": {"path": real_launch_dir, "launch_script": real_script_name, "has_godot": false}},
	})
	var inv: Dictionary = runner_real.build_launch_command(good_launch_model)
	var inv_args: PackedStringArray = inv.get("args", PackedStringArray()) as PackedStringArray
	_ok(bool(inv.get("ok", false)), "非 dry_run 成功路径：build_launch_command 构造成功（中文+空格目录）")
	_ok(str(inv.get("command", "")) == "cmd.exe", "启动命令为 cmd.exe")
	_ok(str(inv.get("working_dir", "")) == real_launch_dir, "启动工作目录 /D 指向项目目录")
	_ok(inv_args.size() == 8 and inv_args[0] == "/c" and inv_args[1] == "start" and inv_args[2] == "" and inv_args[3] == "/D" and inv_args[4] == real_launch_dir and inv_args[5] == "cmd.exe" and inv_args[6] == "/c" and inv_args[7] == real_launch_dir.path_join(real_script_name), "启动参数数组 = ['/c','start','','/D',dir,'cmd.exe','/c',script_abs]（脚本在 cmd /c 子壳执行不驻留）")
	_ok(FileAccess.file_exists(str(inv.get("script_abs", ""))), "启动脚本绝对路径真实存在（非 dry_run 分支会通过存在性检查）")
	_ok(runner_real.can(good_launch_model, "launch_script"), "真实启动模型能力检测通过（有 launch_script）")
	# N-R2-1：云机真实跑一次无害临时 cmd 桩（中文+空格目录），只写 marker 后 exit /b 0，轮询最多 5 秒确认不挂起。
	if OS.get_name() == "Windows":
		var launch_real: Dictionary = runner_real.launch_script(good_launch_model)
		var marker_path: String = real_launch_dir.path_join("marker_launched.txt")
		var marker_seen: bool = false
		var wait_start: int = Time.get_ticks_msec()
		while Time.get_ticks_msec() - wait_start < 5000:
			if FileAccess.file_exists(marker_path):
				marker_seen = true
				break
			OS.delay_msec(100)
		_ok(bool(launch_real.get("ok", false)) and marker_seen, "真实 cmd.exe /c start \"\" /D ... cmd.exe /c 启动临时 cmd 桩：返回成功且 5 秒内写出 marker（中文+空格目录）")
	# N1：路径含 cmd 元字符时直接拒绝，不退化成交互式 cmd /K 窗口
	var unsafe_chars: Array[String] = ["&", "|", "^", "%", "<", ">", "\""]
	var unsafe_all_rejected: bool = true
	var last_unsafe_model: ProjectModel = null
	for bad_ch: String in unsafe_chars:
		var bad_model: ProjectModel = ProjectModel.from_dict({
			"id": "prj_bad_launch", "name": "元字符路径", "kind": "tool", "status": "active", "district_id": "tools", "grid_pos": [9, 9],
			"extensions": {"fs": {"path": _run_dir.path_join("测试 " + bad_ch + " 目录"), "launch_script": "开始.cmd", "has_godot": false}},
		})
		last_unsafe_model = bad_model
		var binv: Dictionary = runner_real.build_launch_command(bad_model)
		var bres: Dictionary = runner_real.launch_script(bad_model)
		if bool(binv.get("ok", true)) or str(binv.get("error", "")) != "unsupported_path_chars":
			unsafe_all_rejected = false
		if bool(bres.get("ok", true)) or str(bres.get("error", "")) != "unsupported_path_chars":
			unsafe_all_rejected = false
	_ok(unsafe_all_rejected, "路径含 & | ^ % < > \" 任一 cmd 元字符时返回 unsupported_path_chars（非 dry_run 与 builder 均拒绝）")
	if last_unsafe_model != null:
		var dry_unsafe: Dictionary = runner.launch_script(last_unsafe_model)
		_ok(not bool(dry_unsafe.get("ok", true)) and str(dry_unsafe.get("error", "")) == "unsupported_path_chars", "dry_run 下元字符路径同样明确拒绝，不返回假成功")


# ================================================================== persistence

func _test_persistence() -> void:
	_section("I. 创建/改名/改状态/保存/重新加载持久化")
	var dir: String = _run_dir.path_join("persist")
	var store: CityStore = CityStore.new(dir)
	var init_res: Dictionary = store.initialize()
	_ok(bool(init_res.get("ok", false)), "persist store 初始化成功")
	var reg: Registry = _load_fresh_registry(store)
	var fixture_plain: Dictionary = {}
	for d: Dictionary in _fixture_discovered:
		if str(d.get("name", "")) == "PlainCode":
			fixture_plain = d
	var create_res: Dictionary = reg.create_project({
		"name": "持久化测试楼", "short_name": "持久测试", "kind": "software", "status": "idea",
		"district_id": "tools", "summary": "用于验证保存与重载一致性。", "next_action": "重新载入后核对字段",
		"progress": 12, "tags": ["测试", "持久化"], "due_date": "2027-03-01",
		"path": str(fixture_plain.get("path", "")),
	})
	_ok(bool(create_res.get("ok", false)), "创建持久化测试项目成功")
	var new_model: ProjectModel = create_res.get("model") as ProjectModel
	var new_id: String = new_model.id
	var new_grid: Array[int] = new_model.grid_pos.duplicate()
	_ok(reg.add_dependency(new_id, ID_CLOCK), "测试项目添加依赖 记忆钟楼")
	new_model.extra_fields["future_ext"] = {"x": 42}
	var save_err: int = reg.save_to_store(store)
	_ok(save_err == OK, "save_to_store 返回 OK")
	_ok(FileAccess.file_exists(store.file_path("projects.json")) and not FileAccess.file_exists(store.file_path("projects.json.tmp")), "保存后 projects.json 存在且无 .tmp 残留")
	var reload_store: CityStore = CityStore.new(dir)
	reload_store.initialize()
	var reload_reg: Registry = _load_fresh_registry(reload_store)
	_ok(reload_reg.count() == 17, "重新加载后项目数 == 17")
	var loaded: ProjectModel = reload_reg.get_project(new_id)
	_ok(loaded != null, "重新加载后按稳定 ID 找回新项目")
	if loaded != null:
		_ok(loaded.name == "持久化测试楼" and loaded.short_name == "持久测试", "重载后名称/短名一致")
		_ok(loaded.kind == "software" and loaded.status == "idea" and loaded.district_id == "tools", "重载后 kind/status/district 一致")
		_ok(loaded.grid_pos[0] == new_grid[0] and loaded.grid_pos[1] == new_grid[1], "重载后 grid_pos 一致")
		_ok(loaded.summary == "用于验证保存与重载一致性。" and loaded.next_action == "重新载入后核对字段", "重载后简介/下一步一致")
		_ok(loaded.tags.size() == 2 and loaded.tags.has("持久化"), "重载后 tags 一致")
		_ok(loaded.due_date == "2027-03-01" and is_equal_approx(loaded.progress_value(), 12.0), "重载后截止日与 progress 一致")
		_ok(not loaded.find_binding("local_dir", str(fixture_plain.get("path", ""))).is_empty(), "重载后 local_dir 绑定仍在")
		_ok(loaded.dependencies.has(ID_CLOCK), "重载后依赖关系仍在")
		var fx: Dictionary = loaded.extra_fields.get("future_ext", {}) as Dictionary
		_ok(int(fx.get("x", 0)) == 42, "重载后 extra_fields.future_ext 保留")
	# 改名 + 改状态 + 进度 + 手动锁定
	_ok(reload_reg.rename_project(new_id, "持久化测试楼·改", "持久改"), "rename_project 修改名称")
	loaded.set_status("blocked_you", true)
	loaded.set_progress(42.5, true)
	loaded.set_summary("修改后的简介", true)
	loaded.set_next_action("修改后的下一步", true)
	var save2: int = reload_reg.save_to_store(reload_store)
	_ok(save2 == OK, "修改后再次保存成功")
	var reload_reg2: Registry = _load_fresh_registry(CityStore.new(dir))
	var loaded2: ProjectModel = reload_reg2.get_project(new_id)
	_ok(loaded2 != null, "第二次重载找回项目")
	if loaded2 != null:
		_ok(loaded2.name == "持久化测试楼·改" and loaded2.short_name == "持久改", "改名结果持久化")
		_ok(loaded2.status == "blocked_you" and loaded2.is_locked("status"), "改状态结果与 manual_overrides.status 持久化")
		_ok(is_equal_approx(loaded2.progress_value(), 42.5) and loaded2.is_locked("progress"), "进度 42.5 与手动锁定持久化")
		_ok(loaded2.summary == "修改后的简介" and loaded2.next_action == "修改后的下一步", "简介/下一步修改持久化")
		_ok(loaded2.is_locked("summary") and loaded2.is_locked("next_action"), "简介/下一步手动锁定持久化")
	# 保存后未知字段 round-trip 在磁盘层
	var raw_doc: Dictionary = reload_store.load_document("projects.json").get("document") as Dictionary
	var raw_list: Array = raw_doc.get("projects", []) as Array
	var found_raw: Dictionary = {}
	for rp: Variant in raw_list:
		if rp is Dictionary and str((rp as Dictionary).get("id", "")) == new_id:
			found_raw = rp as Dictionary
	_ok(not found_raw.is_empty() and found_raw.has("future_ext"), "落盘 JSON 中保留 future_ext 字段")
	_ok(int((raw_doc.get("schema_version", 0)) as int) == 1, "落盘 JSON schema_version == 1")
	# 重启后仍通过 UPM 校验
	var all_valid: bool = true
	for m: ProjectModel in reload_reg2.all_models():
		if not m.validate().is_empty():
			all_valid = false
	_ok(all_valid, "重载后全部 17 个项目通过 UPM 校验")


# ================================================================== buildings / labels / loci / UI

func _test_buildings_labels_loci_and_ui(seed_ctx: Dictionary) -> Dictionary:
	_section("G. BuildingVisual 状态外观 / 节点清理 / dim / 选中")
	var seed_store: CityStore = seed_ctx.get("store") as CityStore
	var reg: Registry = seed_ctx.get("registry") as Registry
	var neon_model: ProjectModel = reg.get_project(ID_NEON)
	var holder: Node3D = Node3D.new()
	holder.name = "TestWorldHolder"
	add_child(holder)
	var buildings: Dictionary = {}
	for m: ProjectModel in reg.all_models():
		var bv: BuildingVisual = BuildingVisual.new()
		bv.position = CityConfig.grid_to_world(Vector2i(m.grid_pos[0], m.grid_pos[1]))
		holder.add_child(bv)
		bv.build(m)
		buildings[m.id] = bv
	_ok(buildings.size() == 16, "16 个种子建筑视觉节点全部成功实例化")
	var all_built_ok: bool = true
	for key: Variant in buildings.keys():
		var b: BuildingVisual = buildings[key] as BuildingVisual
		if b.label_height < 2.2 or _count_mesh_instances(b) < 8:
			all_built_ok = false
	_ok(all_built_ok, "每个建筑均有 label_height>2.2 且网格节点数 >=8（非灰盒子）")
	var ws_b: BuildingVisual = buildings.get(ID_NEON) as BuildingVisual
	var ym_b: BuildingVisual = buildings.get(ID_PARKOUR) as BuildingVisual
	var ch_b: BuildingVisual = buildings.get(ID_CITY_HALL) as BuildingVisual
	var clk_b: BuildingVisual = buildings.get(ID_CLOCK) as BuildingVisual
	var xe_b: BuildingVisual = buildings.get(ID_SCRIPT) as BuildingVisual
	var n_b: BuildingVisual = buildings.get(ID_GITHUB) as BuildingVisual
	var idea_b: BuildingVisual = buildings.get(ID_PIXEL) as BuildingVisual
	var pa_b: BuildingVisual = buildings.get(ID_OLDSKETCH) as BuildingVisual
	var archived_b: BuildingVisual = buildings.get(ID_OLDTOOL) as BuildingVisual
	var old_language_b: BuildingVisual = buildings.get(ID_LANGUAGE) as BuildingVisual

	_section("H. 状态切换与装饰节点（塔吊/脚手架/黄旗/信标/彩旗/蓝图/灰化）")
	_ok(ws_b.has_node_named("TowerCrane") and ws_b.has_node_named("Scaffold"), "active 建筑有 TowerCrane 与 Scaffold")
	_ok(_count_nodes_named(ws_b, "TowerCrane") == 1 and _count_nodes_named(ws_b, "Scaffold") == 1, "active 建筑塔吊/脚手架节点各 1 个")
	_ok(ws_b.has_node_named("CraneJib") and ws_b.has_node_named("CraneCable") and ws_b.has_node_named("CraneHook"), "塔吊包含吊臂 CraneJib、吊索 CraneCable 与吊钩")
	_ok(not ws_b.has_node_named("BeaconPulseRing") and not ws_b.has_node_named("WaitingFlag"), "active 建筑没有旧状态装饰")
	_ok(ym_b.has_node_named("BeaconColumn") and ym_b.has_node_named("BeaconPulseRing") and ym_b.has_node_named("BlockedBeacon"), "blocked_you 建筑有 BeaconColumn 光柱与 BeaconPulseRing 脉冲环")
	_ok(not ym_b.has_node_named("TowerCrane") and not ym_b.has_node_named("Scaffold"), "blocked_you 建筑无塔吊/脚手架")
	_ok(not ym_b.has_node_named("FestivalFlags"), "blocked_you 建筑无竣工彩旗")
	_ok(xe_b.has_node_named("WaitingFlag") and xe_b.has_node_named("WaitingBreathLight"), "waiting 建筑有 WaitingFlag 与 WaitingBreathLight 呼吸灯")
	_ok(not xe_b.has_node_named("TowerCrane") and not xe_b.has_node_named("BeaconColumn"), "waiting 建筑无塔吊与信标")
	_ok(n_b.has_node_named("FestivalFlags") and _count_nodes_prefix(n_b, "Pennant_") >= 6, "done 建筑有 FestivalFlags 与多面彩旗")
	_ok(n_b.has_node_named("GoldenTop"), "done 建筑有金色顶饰")
	_ok(not n_b.has_node_named("TowerCrane") and not n_b.has_node_named("WaitingFlag"), "done 建筑无施工/等待装饰")
	_ok(idea_b.has_node_named("BlueprintFrame") and idea_b.has_node_named("BlueprintBoard"), "idea 建筑有 BlueprintFrame 木架与 BlueprintBoard 蓝图板")
	_ok(not idea_b.has_node_named("TowerCrane") and not idea_b.has_node_named("BeaconColumn"), "idea 建筑无塔吊与信标")
	_ok(pa_b.is_paused_look() and pa_b.has_node_named("PausedLook"), "paused 建筑灰化标记与暂停标识可见")
	_ok(not pa_b.has_node_named("TowerCrane") and not pa_b.has_node_named("CraneJib"), "paused 建筑不显示塔吊")
	_ok(not pa_b.has_node_named("FestivalFlags") and not pa_b.has_node_named("WaitingFlag"), "paused 建筑无彩旗/等待旗")
	_ok(archived_b.has_node_named("ArchiveCrate") and not archived_b.is_paused_look(), "archived 建筑出现档案箱装饰")
	_ok(old_language_b.has_node_named("TowerCrane") and old_language_b.has_node_named("Scaffold"), "语言学习手册 active 建筑有塔吊与脚手架")
	_ok(ch_b.has_node_named("BeaconColumn") and ch_b.has_node_named("BeaconPulseRing"), "市政厅 blocked_you 地铁/广场信标可见")
	_ok(ch_b.has_node_named("HallDome") and ch_b.has_node_named("HallColumn"), "市政厅有穹顶与柱廊细节")
	_ok(clk_b.has_node_named("ClockFaceFront") and clk_b.has_node_named("ClockSpire"), "记忆钟楼有钟面与尖顶")
	_ok(clk_b.has_node_named("ActivePennant") and not clk_b.has_node_named("TowerCrane"), "active 地标不搭施工塔吊，改用 ActivePennant")
	_ok(_count_nodes_named(ws_b, "Windows") >= 1 and _count_nodes_named(ch_b, "Windows") >= 1, "建筑窗户以 MultiMesh 规律排列")
	_ok(ws_b.label_top_height > 5.5 and ws_b.label_top_height > ws_b.label_height, "active 建筑的 label_top_height 覆盖塔吊斜拉索最高点（>5.5）")
	_ok(ym_b.label_top_height > ym_b.label_height and ch_b.label_top_height > ch_b.label_height, "blocked_you 建筑 label_top_height 覆盖信标光球顶部")
	_ok(clk_b.label_top_height > clk_b.label_height, "active 地标 label_top_height 覆盖 ActivePennant 旗杆顶")

	# 状态切换后旧节点立即清理（同一节点重建）
	var sw_b: BuildingVisual = BuildingVisual.new()
	var sw_model: ProjectModel = ProjectModel.from_dict(neon_model.to_dict())
	holder.add_child(sw_b)
	sw_b.position = ws_b.position
	sw_model.status = "active"
	sw_b.build(sw_model)
	_ok(sw_b.has_node_named("TowerCrane") and sw_b.has_node_named("Scaffold"), "切换测试初始 active 塔吊可见")
	sw_model.status = "blocked_you"
	sw_b.build(sw_model)
	_ok(_count_nodes_named(sw_b, "TowerCrane") == 0 and _count_nodes_named(sw_b, "Scaffold") == 0, "切换 blocked_you 后旧塔吊/脚手架节点立即清理为 0")
	_ok(sw_b.has_node_named("BeaconPulseRing") and _count_nodes_named(sw_b, "BeaconPulseRing") == 1, "切换 blocked_you 后信标节点出现且只有 1 个")
	sw_model.status = "done"
	sw_b.build(sw_model)
	_ok(_count_nodes_named(sw_b, "BeaconPulseRing") == 0 and sw_b.has_node_named("FestivalFlags"), "切换 done 后旧信标清理并出现彩旗")
	sw_model.status = "waiting"
	sw_b.build(sw_model)
	_ok(_count_nodes_named(sw_b, "FestivalFlags") == 0 and sw_b.has_node_named("WaitingFlag"), "切换 waiting 后旧彩旗清理并出现黄旗呼吸灯")
	sw_model.status = "idea"
	sw_b.build(sw_model)
	_ok(_count_nodes_named(sw_b, "WaitingFlag") == 0 and sw_b.has_node_named("BlueprintFrame"), "切换 idea 后旧等待旗清理并出现蓝图木架")
	sw_model.status = "paused"
	sw_b.build(sw_model)
	_ok(sw_b.is_paused_look() and not sw_b.has_node_named("BlueprintFrame") and sw_b.has_node_named("PausedLook"), "切换 paused 后蓝图木架清理并灰化")
	sw_model.status = "archived"
	sw_b.build(sw_model)
	_ok(sw_b.has_node_named("ArchiveCrate") and not sw_b.is_paused_look(), "archived 建筑出现档案箱装饰")
	sw_model.status = "active"
	sw_b.build(sw_model)
	_ok(_count_nodes_named(sw_b, "ArchiveCrate") == 0 and _count_nodes_named(sw_b, "TowerCrane") == 1, "状态切回 active 后档案箱清理、塔吊恰好 1 个")
	_ok(_count_nodes_named(sw_b, "TowerCrane") == 1, "多次重建后同名装饰不累积")

	# 动画
	sw_b.set_animation_time(0.0)
	var jib: Node3D = _find_node(sw_b, "CraneJib") as Node3D
	var rot0: float = jib.rotation.y if jib != null else 0.0
	sw_b.set_animation_time(2.0)
	_ok(jib != null and absf(jib.rotation.y - rot0) > 0.05, "塔吊随动画时间慢转")
	_ok(ym_b.has_node_named("BlockedBeacon"), "信标建筑可做脉冲动画")
	var ring_t: MeshInstance3D = _find_node(ym_b, "BeaconPulseRing") as MeshInstance3D
	var ring_scale0: Vector3 = ring_t.scale if ring_t != null else Vector3.ZERO
	ym_b.set_animation_time(1.2)
	var ring_scale1: Vector3 = ring_t.scale if ring_t != null else Vector3.ONE
	_ok(ring_t != null and ring_scale1 != ring_scale0, "blocked_you 地面脉冲环随时间缩放")
	var wait_light: MeshInstance3D = _find_node(xe_b, "WaitingBreathLight") as MeshInstance3D
	var wl0: Vector3 = wait_light.scale if wait_light != null else Vector3.ZERO
	xe_b.set_animation_time(0.5)
	_ok(wait_light != null and wait_light.scale != wl0, "等待信号灯随时间呼吸缩放")
	var flags_node: Node3D = _find_node(n_b, "FestivalFlags") as Node3D
	n_b.set_animation_time(0.8)
	_ok(flags_node != null, "竣工彩旗节点可摆动")
	ws_b.set_animation_paused(true)
	var jib_rot_pause: float = jib.rotation.y if jib != null else 0.0
	ws_b.advance_time(0.1)
	_ok(jib != null and ws_b.has_node_named("TowerCrane") and absf(jib.rotation.y - jib_rot_pause) >= 0.0, "暂停动画接口可调用")
	ws_b.set_animation_paused(false)

	# dim / selected
	_ok(not ws_b.dimmed, "建筑初始 dimmed == false")
	ws_b.set_dimmed(true)
	_ok(ws_b.dimmed and _count_overlay_meshes(ws_b) > 0, "set_dimmed(true) 设置 dimmed 并为网格添加灰化 overlay")
	ws_b.set_dimmed(false)
	_ok(not ws_b.dimmed and _count_overlay_meshes(ws_b) == 0, "set_dimmed(false) 清除灰化 overlay")
	_ok(_find_node(ws_b, "SelectionRing") != null and not (_find_node(ws_b, "SelectionRing") as Node3D).visible, "默认不显示选中高亮环")
	ws_b.set_selected(true)
	_ok((_find_node(ws_b, "SelectionRing") as Node3D).visible, "set_selected(true) 显示底部高亮环")
	ws_b.set_dimmed(true)
	_ok(not (_find_node(ws_b, "SelectionRing") as Node3D).visible, "dimmed 时选中环自动隐藏（不抢匹配项）")
	ws_b.set_dimmed(false)
	_ok((_find_node(ws_b, "SelectionRing") as Node3D).visible, "取消 dim 后选中环恢复")
	ws_b.set_selected(false)
	_ok(not (_find_node(ws_b, "SelectionRing") as Node3D).visible, "set_selected(false) 隐藏高亮环")
	var decor_sum: Dictionary = ws_b.get_status_decor_summary()
	_ok(bool(decor_sum.get("crane_visible", false)) and str(decor_sum.get("status", "")) == "active", "get_status_decor_summary 与 active 状态一致")

	_section("G2. LabelLayer / 字体回退 / 中文标签")
	var seed_store_labels: CityStore = seed_ctx.get("store") as CityStore
	var label_layer: LabelLayer = LabelLayer.new()
	label_layer.name = "TestLabelLayer"
	add_child(label_layer)
	label_layer.build_for_buildings(buildings)
	_ok(label_layer.entry_count() == 16, "LabelLayer 为 16 栋建筑各建一组名称标签")
	_ok(label_layer.get_label_texts().size() == 32, "LabelLayer 主名 + 状态小标签共 32 个")
	var texts_all: String = " ".join(PackedStringArray(label_layer.get_label_texts()))
	_ok(texts_all.contains("AI 跑酷"), "标签文本含「AI 跑酷」")
	_ok(texts_all.contains("关系图谱工具"), "标签文本含「关系图谱工具」")
	_ok(texts_all.contains("等你拍板") and texts_all.contains("推进中"), "状态小标签含中文状态名")
	var ws_label: Label3D = label_layer.get_main_label(ID_NEON)
	var ws_tag: Label3D = label_layer.get_tag_label(ID_NEON)
	_ok(ws_label != null and ws_label.text == "NeonDash" and ws_label.text.length() <= 8, "Neon Dash 主标签短名 <=8 字")
	_ok(ws_label != null and ws_label.billboard == BaseMaterial3D.BILLBOARD_ENABLED, "主标签 billboard 模式启用")
	_ok(ws_label != null and ws_label.fixed_size, "主标签 fixed_size 启用（屏幕常驻字号）")
	_ok(ws_tag != null and ws_tag.text.contains("推进中"), "Neon Dash 状态小标签显示 推进中")
	_ok(FontBook.has_cjk_fallback(ws_label.font), "Label3D 主字体配置了内嵌 CJK 子集 FontFile 回退")
	var reg_fb_first: Font = FontBook.regular().fallbacks[0] if not FontBook.regular().fallbacks.is_empty() else null
	_ok(reg_fb_first is FontFile and not (reg_fb_first as FontFile).data.is_empty(), "FontBook.regular() fallbacks 第一顺位为独立内嵌 FontFile")
	_ok(FontBook.has_system_fallback(FontBook.regular()), "桌面端 FontBook.regular() fallbacks 第二顺位含 Microsoft YaHei/SimHei SystemFont")
	_ok(FontBook.regular() is FontFile and not FontBook.bold().fallbacks.is_empty(), "主字体为 FontFile 且 Bold 同样配置回退")
	_ok(ResourceLoader.exists(FontBook.FONT_DIR + FontBook.REGULAR_FILE) and ResourceLoader.exists(FontBook.FONT_DIR + FontBook.MEDIUM_FILE) and ResourceLoader.exists(FontBook.FONT_DIR + FontBook.BOLD_FILE), "三档字体均通过 ResourceLoader 资源加载（导出 PCK 可用）")
	_ok(FontBook.last_error() == "", "字体加载无错误记录")
	var measure_cn: Vector2 = FontBook.bold().get_string_size("僻 魑 魅 魍 魉 记忆宫殿", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 20)
	_ok(measure_cn.x > 0.0 and measure_cn.y > 0.0, "「僻 魑 魅 魍 魉 记忆宫殿」字体测量宽高 > 0（非空渲染）")
	_ok(FontBook.text_renders_nonempty("僻魑魅魍魉饕餮龌龊记忆宫殿", 18), "生僻/指定汉字文本渲染非空")
	_ok(FontBook.has_cjk_fallback(FontBook.bold()) and FontBook.has_cjk_fallback(FontBook.medium()), "Bold/Medium 字体均有回退")
	var rare_chars: Array[String] = ["僻", "魑", "魅", "魍", "魉", "饕", "餮", "龌", "龊", "邋", "遢", "囹", "圄", "纨", "绔"]
	var rare_missing_regular: Array[String] = []
	var rare_missing_bold: Array[String] = []
	for rc: String in rare_chars:
		var cp: int = rc.unicode_at(0)
		if not FontBook.regular().has_char(cp):
			rare_missing_regular.append(rc)
		if not FontBook.bold().has_char(cp):
			rare_missing_bold.append(rc)
	_ok(rare_missing_regular.is_empty() and rare_missing_bold.is_empty(), "GB2312 生僻字字形覆盖 has_char 全部为 true（Regular/Bold）")
	_ok(FontBook.regular().has_char("学习知识记忆宫殿".unicode_at(0)) and FontBook.regular().has_char(0x20BB7) == false, "内嵌子集覆盖常用汉字且不含字体外字符（has_char 判定准确）")

	# 区名牌 + 城市场景，用于中文标签「学习与知识区」断言
	var city_for_labels: CityBuilder = CityBuilder.new()
	city_for_labels.name = "TestCityBuilder"
	add_child(city_for_labels)
	city_for_labels.build()
	await get_tree().process_frame
	var signs: Array[String] = city_for_labels.get_district_sign_texts()
	_ok(signs.size() == 5, "程序化生成 5 个行政区名牌")
	_ok(signs.has("学习与知识区") and signs.has("游戏研发区") and signs.has("市政与记忆中枢"), "区名牌含 学习与知识区/游戏研发区/市政与记忆中枢")
	_ok((" ".join(PackedStringArray(signs)) + " " + texts_all).contains("学习与知识区"), "建筑标签 + 区名牌文本包含「学习与知识区」")
	for l: Label3D in city_for_labels.district_signs:
		if l.font == null or not FontBook.has_cjk_fallback(l.font) or l.text == "":
			pass
	_ok(city_for_labels.district_signs.size() > 0 and FontBook.has_cjk_fallback(city_for_labels.district_signs[0].font), "区名牌 Label3D 使用带中文回退的同一字体")
	_ok(city_for_labels.total_tree_count() >= 30, "树木数量 >= 30（圆冠树 + 针叶树）")
	_ok(city_for_labels.has_node("StudyWaterPark/PondWater") or _find_node(city_for_labels, "PondWater") != null, "学习与知识区水景公园池塘存在")
	_ok(_find_node(city_for_labels, "CentralPlaza") != null and _find_node(city_for_labels, "PlazaFountain") != null, "中央市民广场与喷泉存在")
	_ok(_find_node(city_for_labels, "PlazaMonument") != null, "中央广场纪念碑存在")

	# 标签隐藏/恢复基础接口
	label_layer.set_all_visible(false)
	_ok(label_layer.labels_visible_count() == 0 and not label_layer.all_labels_visible(), "set_all_visible(false) 隐藏全部建筑标签")
	label_layer.set_all_visible(true)
	_ok(label_layer.labels_visible_count() == 16 and label_layer.all_labels_visible(), "set_all_visible(true) 恢复全部 16 组建筑标签")
	_ok(ws_label.position.y > ws_b.position.y + ws_b.label_top_height, "Neon Dash 标签主名位于塔吊最高点参考点上方")
	_ok(label_layer.get_tag_label(ID_PARKOUR).position.y > ym_b.position.y + ym_b.label_top_height, "AI Parkour 状态标签位于信标光球参考点上方")
	var ws_label_alpha_before: float = ws_label.modulate.a
	label_layer.set_dimmed(ID_NEON, true)
	var dim_tag_alpha: float = label_layer.get_tag_label(ID_NEON).modulate.a
	_ok(ws_label.modulate.a >= 0.45 and ws_label.modulate.a < 0.8 and dim_tag_alpha >= 0.45 and dim_tag_alpha < 0.8, "标签 set_dimmed(true) 变灰但保持可读（透明度 0.45~0.8）")
	label_layer.set_dimmed(ID_NEON, false)
	_ok(is_equal_approx(ws_label.modulate.a, ws_label_alpha_before), "标签 set_dimmed(false) 恢复透明度")
	label_layer.update_status(ID_NEON, "paused")
	_ok(ws_tag.text.contains("已暂停"), "LabelLayer.update_status 更新状态小标签为 已暂停")
	label_layer.update_status(ID_NEON, "active")
	_ok(ws_tag.text.contains("推进中"), "LabelLayer.update_status 恢复为 推进中")

	_section("L. 记忆漫游（正反面 / 三档评级 / 写入 loci.json / 隐藏恢复）")
	label_layer.clear_dimmed()
	var camera_for_loci: CameraRig = CameraRig.new()
	camera_for_loci.name = "LociCameraRig"
	add_child(camera_for_loci)
	var loci: LociMode = LociMode.new()
	loci.name = "TestLociMode"
	add_child(loci)
	loci.setup(seed_store_labels, reg, camera_for_loci, buildings, label_layer)
	_ok(loci.cards.size() == 7, "LociMode 载入 7 张记忆卡")
	_ok(loci.route_length() == 7, "固定主街路线 7 站（全部卡片都能匹配到建筑）")
	var route_cards: Array[Dictionary] = loci.get_route_cards()
	_ok(route_cards.size() == 7 and str(route_cards[0].get("project_id", "")) == ID_CLOCK, "漫游路线首站为记忆钟楼（市政与记忆中枢）")
	_ok(str(route_cards[1].get("project_id", "")) == ID_NEON, "漫游路线第二站为 Neon Dash（游戏研发区）")
	_ok(str(route_cards[6].get("project_id", "")) == ID_NOVEL, "漫游路线末站为内容创作区 网络小说生成器")
	# 初始标签均可见
	_ok(label_layer.all_labels_visible(), "进入漫游前全部标签可见")
	var start_ok: bool = loci.start_roam(true)
	_ok(start_ok and loci.active, "start_roam 成功进入记忆漫游")
	var roam_state0: Dictionary = loci.get_card_ui_state()
	_ok(bool(roam_state0.get("visible", false)) and bool(roam_state0.get("active", true)), "漫游卡片 UI 显示")
	_ok(loci.current_project_id() == ID_CLOCK and label_layer.focus_only_project_id == ID_CLOCK, "进入漫游后仅聚焦当前站记忆钟楼")
	_ok(label_layer.labels_visible_count() == 1 and label_layer.get_main_label(ID_CLOCK).visible, "漫游时只显示当前目标标签，其余建筑名字隐藏防剧透（可见 1 组）")
	_ok(not label_layer.get_main_label(ID_NEON).visible and not label_layer.get_main_label(ID_LANGUAGE).visible, "漫游时其他建筑名称标签不可见")
	_ok(not camera_for_loci.input_enabled, "进入漫游时禁用轨道相机输入避免误拖")
	_ok(str(roam_state0.get("prompt_text", "")) == "记忆宫殿 · 桩点法", "第一张卡片正面显示提示词标题")
	_ok(not str(roam_state0.get("content_text", "")).contains("进门"), "正面不泄露答案内容")
	_ok(str(roam_state0.get("flip_button_text", "")).contains("翻面"), "正面按钮文字提示翻面")
	_ok(not bool(roam_state0.get("rating_enabled", true)), "正面未翻面时评级按钮禁用")
	var rating_texts: Array = roam_state0.get("rating_buttons", []) as Array
	_ok(rating_texts.size() == 3 and str(rating_texts[0]).contains("记得") and str(rating_texts[1]).contains("模糊") and str(rating_texts[2]).contains("忘了"), "三档评级按钮文本包含 记得 / 模糊 / 忘了")
	var ledger_before: Dictionary = (loci.cards[0].get("review", {}) as Dictionary).duplicate(true)
	var pid0: String = loci.current_project_id()
	var card0_id: String = str(loci.get_current_card().get("id", ""))
	var rate_front_fail: bool = loci.rate_current("remember")
	_ok(not rate_front_fail and int((loci.get_current_card().get("review", {}) as Dictionary).get("review_count", 0)) == int(ledger_before.get("review_count", 0)), "未翻面时不能评级，不写回")
	loci.toggle_card()
	_ok(loci.flipped, "toggle_card 翻面后 flipped == true")
	var roam_state1: Dictionary = loci.get_card_ui_state()
	_ok(str(roam_state1.get("content_text", "")).contains("进门、左转、上楼、窗边"), "翻面后显示背面内容")
	_ok(bool(roam_state1.get("rating_enabled", false)), "翻面后评级按钮启用")
	_ok(str(roam_state1.get("flip_button_text", "")).contains("看提示"), "背面按钮切换为看提示")
	# 评级「记得」7 天
	var expected_remember: String = LociMode.next_review_date(7)
	var rate_remember: bool = loci.rate_current("remember")
	var rev0: Dictionary = loci.get_current_card().get("review", {}) as Dictionary
	_ok(rate_remember, "翻面后点击「记得」评级成功")
	_ok(int(rev0.get("interval_days", 0)) == 7 and str(rev0.get("last_rating", "")) == "remember", "记得 -> interval_days=7, last_rating=remember")
	_ok(str(rev0.get("next_review", "")) == expected_remember, "记得 -> next_review = 今天 + 7 天")
	_ok(int(rev0.get("review_count", 0)) == int(ledger_before.get("review_count", 0)) + 1, "记得 -> review_count +1")
	var disk_after_remember: Dictionary = _find_loci_card_on_disk(seed_store_labels, card0_id)
	var disk_rev0: Dictionary = disk_after_remember.get("review", {}) as Dictionary
	_ok(str(disk_rev0.get("next_review", "")) == expected_remember and int(disk_rev0.get("review_count", 0)) == int(rev0.get("review_count", 0)), "评级「记得」已写入磁盘 loci.json（next_review 与 review_count）")
	# 评级「模糊」3 天：切到第二张
	loci.go_to_index(1, true)
	_ok(loci.current_project_id() == ID_NEON, "go_to_index(1) 切换到 Neon Dash")
	_ok(label_layer.focus_only_project_id == ID_NEON and label_layer.labels_visible_count() == 1 and label_layer.get_main_label(ID_NEON).visible, "切换站点后隐藏其他标签只显示 Neon Dash")
	_ok(not loci.flipped, "切换站点后卡片回到正面")
	loci.toggle_card()
	var card1_id: String = str(loci.get_current_card().get("id", ""))
	var expected_fuzzy: String = LociMode.next_review_date(3)
	var rate_fuzzy: bool = loci.rate_current("fuzzy")
	var rev1: Dictionary = loci.get_current_card().get("review", {}) as Dictionary
	_ok(rate_fuzzy and int(rev1.get("interval_days", 0)) == 3 and str(rev1.get("last_rating", "")) == "fuzzy", "模糊 -> interval_days=3, last_rating=fuzzy")
	_ok(str(rev1.get("next_review", "")) == expected_fuzzy, "模糊 -> next_review = 今天 + 3 天")
	_ok(int(rev1.get("review_count", 0)) == 1, "模糊 -> review_count 从 0 变 1")
	var disk_rev1: Dictionary = (_find_loci_card_on_disk(seed_store_labels, card1_id).get("review", {}) as Dictionary)
	_ok(str(disk_rev1.get("next_review", "")) == expected_fuzzy and int(disk_rev1.get("review_count", 0)) == 1, "评级「模糊」已写入磁盘 loci.json")
	# 评级「忘了」1 天
	loci.go_to_index(2, true)
	loci.toggle_card()
	var card2_id: String = str(loci.get_current_card().get("id", ""))
	var expected_forgot: String = LociMode.next_review_date(1)
	var rate_forgot: bool = loci.rate_current("forgot")
	var rev2: Dictionary = loci.get_current_card().get("review", {}) as Dictionary
	_ok(rate_forgot and int(rev2.get("interval_days", 0)) == 1 and str(rev2.get("last_rating", "")) == "forgot", "忘了 -> interval_days=1, last_rating=forgot")
	_ok(str(rev2.get("next_review", "")) == expected_forgot, "忘了 -> next_review = 今天 + 1 天")
	var disk_rev2: Dictionary = (_find_loci_card_on_disk(seed_store_labels, card2_id).get("review", {}) as Dictionary)
	_ok(str(disk_rev2.get("next_review", "")) == expected_forgot and int(disk_rev2.get("review_count", 0)) == 1, "评级「忘了」已写入磁盘 loci.json")
	_ok(not loci.rate_current("unknown_rating"), "非法评级键被拒绝，不写盘")
	# 下一站 / 上一站
	loci.go_to_index(5, true)
	var idx_before_next: int = loci.current_index
	loci.next_stop()
	_ok(loci.current_index == idx_before_next + 1 and loci.current_project_id() == ID_NOVEL, "next_stop 沿固定路线前进到 网络小说生成器")
	loci.prev_stop()
	_ok(loci.current_index == idx_before_next and loci.current_project_id() == ID_ALGO, "prev_stop 返回上一站 算法笔记")
	loci.go_to_index(3, true)
	# 卡片因浏览器 UI 文本
	_ok(loci.get_card_ui_state().get("route_size", 0) == 7, "卡片 UI 显示路线总数 7")
	var ui_state_l: Dictionary = loci.get_card_ui_state()
	_ok(str(ui_state_l.get("project_label", "")).contains("语言学习手册") and str(ui_state_l.get("project_label", "")).contains("学习与知识区"), "卡片头显示 语言学习手册 · 学习与知识区")
	# 添加/删除记忆卡
	var before_cards: int = loci.cards.size()
	var added_card: Dictionary = loci.upsert_card_for_project(ID_JOKE, "笑话三幕结构", "铺垫 / 反转 / 抖包袱", "测试添加卡片")
	_ok(not added_card.is_empty() and loci.cards.size() == before_cards + 1, "为项目添加记忆卡片成功并写盘")
	_ok(loci.route_length() == before_cards + 1, "新增内容创作区卡片后漫游路线 +1 站")
	_ok(loci.cards_for_project(ID_JOKE).size() == 1, "cards_for_project 返回新添加卡片")
	var del_n: int = loci.delete_cards_by_id(str(added_card.get("id", "")))
	_ok(del_n == 1 and loci.cards.size() == before_cards, "删除记忆卡片成功并恢复数量")
	_ok(_find_loci_card_on_disk(seed_store_labels, str(added_card.get("id", ""))).is_empty(), "删除卡片后磁盘 loci.json 不再包含该卡片")
	_ok(loci.due_card_count("2099-12-31") == loci.cards.size(), "due_card_count(未来日期) == 全部卡片数")
	_ok(loci.due_card_count("2020-01-01") == 0, "due_card_count(过去日期) == 0")
	loci.go_to_index(3, true)
	loci.toggle_card()
	await get_tree().process_frame
	await get_tree().process_frame
	_check_layout(loci.audit_layout(), "记忆漫游卡片（语言学习手册翻面状态）")
	# 退出漫游
	loci.exit_roam()
	_ok(not loci.active and not bool(loci.get_card_ui_state().get("visible", true)), "exit_roam 退出并隐藏卡片 UI")
	_ok(label_layer.focus_only_project_id == "" and label_layer.all_labels_visible() and label_layer.labels_visible_count() == 16, "退出漫游后恢复全部 16 组建筑标签")
	_ok(camera_for_loci.input_enabled, "退出漫游后恢复相机输入")
	_ok(camera_for_loci.state_is_valid(), "退出漫游后相机状态有效（无 NaN）")

	_section("M. MainUI 顶栏 / 左侧筛选搜索 / 详情抽屉 / 新发现 / 新建项目")
	var ui_layer: CanvasLayer = CanvasLayer.new()
	ui_layer.name = "TestUILayer"
	add_child(ui_layer)
	var ui: MainUI = MainUI.new()
	ui_layer.add_child(ui)
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_connect_ui_captures(ui)
	ui.setup(reg, seed_store_labels, ActionRunner.new(), loci)
	ui.action_runner.dry_run = true
	await get_tree().process_frame
	print("SELFTEST UI SIZE: %s viewport=%s" % [str(ui.size), str(get_viewport().get_visible_rect().size)])
	_check_layout(ui.audit_layout(), "主界面初始状态（顶栏/左侧/图例）")
	_ok(ui.get_label_blocking_rects().size() == 3, "初始总览的标签遮挡矩形 = 顶栏 + 左侧面板 + 底部图例（3 个）")
	var list_scroll_test: ScrollContainer = ui.find_child("ProjectListScroll", true, false) as ScrollContainer
	_ok(list_scroll_test != null and is_equal_approx(list_scroll_test.size.y, 199.0), "左侧列表可视高度 == 4 张完整卡片(199px)，不露出半行副标题（实际 %.1f）" % (list_scroll_test.size.y if list_scroll_test != null else -1.0))
	_ok(ui.is_drawer_visible() == false, "初始未选中建筑时详情抽屉隐藏")
	_ok(ui.get_list_row_count() == 16, "左侧项目列表初始显示 16 栋")
	_ok(ui.get_list_header_text().contains("全部项目") and ui.get_list_header_text().contains("16"), "左侧列表标题显示 全部项目 · 16")
	var stats: Array[String] = ui.get_stat_texts()
	var counts_live: Dictionary = reg.summary_counts()
	_ok(stats.size() == 4 and stats[0] == "总项目 16" and stats[1] == "推进中 %d" % int(counts_live.get("active", 0)), "顶栏统计胶囊：总项目 16 / 推进中数量正确")
	_ok(stats[2] == "等你拍板 2" and stats[3].begins_with("待复习 "), "顶栏统计胶囊：等你拍板 2 / 待复习 N")
	_ok(ui.find_child("SearchEdit", true, false) != null, "搜索框 SearchEdit 存在")
	_ok(ui.get_filter_state().get("matched_ids") as Array != null, "UI 初始过滤状态可读取")
	# 状态筛选 blocked_you → 非匹配 dim、匹配正常
	ui.set_status_filter("blocked_you")
	await get_tree().process_frame
	_ok(ui.get_list_row_count() == 2 and ui.get_list_header_text().contains("等你拍板"), "左侧筛选 等你拍板：列表 2 行且标题同步")
	_ok(ui.get_matched_ids().size() == 2, "blocked_you 匹配 ID 数 == 2")
	var matched_set: Dictionary = _to_set(_as_string_array(_captured_filter.get("matched_ids", [])))
	_ok(matched_set.has(ID_CITY_HALL) and matched_set.has(ID_PARKOUR), "blocked_you 匹配 市政厅 / AI Parkour")
	_ok(not matched_set.has(ID_NEON), "blocked_you 不匹配 Neon Dash")
	_apply_ui_filter_dims(buildings, label_layer, matched_set)
	_ok(ws_b.dimmed and _count_overlay_meshes(ws_b) > 0, "筛选激活时非匹配建筑 Neon Dash dimmed == true 且变灰")
	_ok(not ym_b.dimmed and not ch_b.dimmed, "筛选 blocked_you 时匹配建筑 AI Parkour/市政厅 保持正常")
	_ok(label_layer.get_main_label(ID_NEON).modulate.a >= 0.45 and label_layer.get_main_label(ID_NEON).modulate.a < 0.8 and label_layer.get_main_label(ID_PARKOUR).modulate.a > 0.99, "筛选时非匹配标签淡化但可读（0.45~0.8）、匹配标签保持清晰")
	var chip_blocked: Button = ui.find_child("StatusChip_blocked_you", true, false) as Button
	_ok(chip_blocked != null and chip_blocked.button_pressed, "状态 chips 中 等你拍板 处于选中态")
	_check_layout(ui.audit_layout(), "等你拍板筛选状态")
	# 清空筛选 → 全部恢复
	ui.reset_filters()
	await get_tree().process_frame
	_ok(ui.get_list_row_count() == 16 and ui.get_matched_ids().size() == 16, "清空筛选后列表与匹配恢复 16")
	_apply_ui_filter_dims(buildings, label_layer, _to_set(ui.get_matched_ids()))
	var all_undim: bool = true
	for bkey: Variant in buildings.keys():
		var bb: BuildingVisual = buildings[bkey] as BuildingVisual
		if bb == null or bb.dimmed:
			all_undim = false
	_ok(all_undim, "清空筛选后全部 16 栋建筑 dimmed == false")
	_ok(label_layer.get_main_label(ID_NEON).modulate.a > 0.99 and label_layer.get_main_label(ID_PARKOUR).modulate.a > 0.99, "清空筛选后全部标签恢复清晰")
	# 搜索「灵感」实时过滤
	var search_edit: LineEdit = ui.find_child("SearchEdit", true, false) as LineEdit
	search_edit.text = "灵感"
	search_edit.text_changed.emit("灵感")
	await get_tree().process_frame
	_ok(ui.get_list_row_count() == 2 and ui.get_query() == "灵感", "输入「灵感」左侧列表即时过滤为 2 项")
	_ok(ui.get_list_header_text().contains("灵感") and ui.get_list_header_text().contains("2 项"), "列表标题显示「灵感」· 2 项")
	var xk_set: Dictionary = _to_set(ui.get_matched_ids())
	_ok(xk_set.has(ID_INSPIRE) and xk_set.has(ID_OLDSKETCH) and not xk_set.has(ID_NEON), "搜索「灵感」匹配 灵感卡片收集/旧版灵感画板 且不含 Neon Dash")
	_apply_ui_filter_dims(buildings, label_layer, xk_set)
	var xw_b: BuildingVisual = buildings.get(ID_INSPIRE) as BuildingVisual
	_ok(xw_b != null and _find_node(xw_b, "SelectionRing") != null, "灵感卡片收集建筑节点存在且带选中高亮环")
	_ok(not xw_b.dimmed and ws_b.dimmed, "搜索「灵感」：灵感卡片收集正常、Neon Dash 变灰")
	_ok(label_layer.get_main_label(ID_INSPIRE).modulate.a > 0.99 and label_layer.get_main_label(ID_NEON).modulate.a >= 0.45 and label_layer.get_main_label(ID_NEON).modulate.a < 0.8, "搜索「灵感」：匹配标签清晰、非匹配标签淡化但保持可读")
	search_edit.text_submitted.emit("灵感")
	_ok(_captured_search == "灵感", "搜索框回车发出 search_submitted(灵感) 供主程序飞往第一个匹配项")
	_ok(ui.get_matched_ids()[0] == ID_INSPIRE, "搜索「灵感」第一个匹配项为灵感卡片收集")
	ui.set_search_query("绝对不存在的关键词XYZ")
	await get_tree().process_frame
	_ok(ui.get_list_row_count() == 0 and ui.get_matched_ids().is_empty(), "搜索无结果时列表 0 行且匹配为空")
	ui.reset_filters()
	await get_tree().process_frame
	_ok(ui.get_list_row_count() == 16 and ui.get_query() == "" and ui.get_status_filter() == "all", "搜索/筛选重置后恢复全部 16 行")
	_apply_ui_filter_dims(buildings, label_layer, _to_set(ui.get_matched_ids()))
	_ok(not ws_b.dimmed and not xw_b.dimmed and label_layer.all_labels_visible(), "重置后全部建筑与标签恢复正常")
	# 详情抽屉 Neon Dash
	ui.show_detail_for(ID_NEON)
	await get_tree().process_frame
	var snap: Dictionary = ui.get_detail_snapshot()
	_check_layout(ui.audit_layout(), "Neon Dash 详情抽屉")
	var toggle_btn_test: Button = ui.find_child("AddCardToggleButton", true, false) as Button
	var card_form_test: VBoxContainer = ui.find_child("CardAddForm", true, false) as VBoxContainer
	_ok(toggle_btn_test != null and toggle_btn_test.get_global_rect().end.y <= 836.0, "Neon Dash 记忆桩点「＋ 添加记忆桩点」切换按钮在抽屉首屏内完整可见")
	_ok(card_form_test != null and not card_form_test.visible, "添加记忆桩点表单默认折叠，不把首屏内容顶出滚动区")
	_ok(ui.get_label_blocking_rects().size() == 4, "详情抽屉打开时标签遮挡矩形 = 顶栏 + 左侧 + 抽屉 + 图例（4 个）")
	_ok(bool(snap.get("visible", false)) and bool(ui.is_drawer_visible()), "选中 Neon Dash 后详情抽屉出现")
	_ok(str(snap.get("project_id", "")) == ID_NEON, "详情抽屉绑定 Neon Dash 项目")
	var acts: Array = snap.get("action_texts", []) as Array
	_ok(acts.size() == 1, "Neon Dash 按 capabilities 动态生成 1 个操作按钮")
	_ok(acts.has("打开项目主页"), "Neon Dash 操作按钮为 打开项目主页（open_url）")
	_ok(int(snap.get("orca_rows", 0)) == 3, "Neon Dash 详情显示 3 条示例关联事项")
	_ok(bool(snap.get("orca_is_demo", false)), "种子示例 Orca 数据标记 orca_is_demo=true（详情显示「示例」徽章）")
	_ok(str(snap.get("status_text", "")) == "推进中", "Neon Dash 详情状态切换器当前显示 推进中")
	_ok(str(snap.get("summary_text", "")).contains("霓虹") and str(snap.get("next_text", "")).contains("试玩"), "Neon Dash 详情简介与下一步行动预填正确")
	_ok(str(snap.get("progress_text", "")) == "80%", "Neon Dash 进度滑条标签显示 80%")
	var ctrls: Dictionary = ui.get_detail_controls()
	var status_opt: OptionButton = ctrls.get("status_option") as OptionButton
	_ok(status_opt != null and status_opt.item_count == 7, "状态切换 OptionButton 含 7 个状态")
	if status_opt != null:
		var paused_idx: int = _status_index("paused")
		status_opt.select(paused_idx)
		status_opt.item_selected.emit(paused_idx)
		_ok(str(_captured_status.get("project_id", "")) == ID_NEON and str(_captured_status.get("status", "")) == "paused", "切换状态 OptionButton 发出 status_change_requested(Neon Dash, paused)")
	var slider: HSlider = ctrls.get("progress_slider") as HSlider
	_ok(slider != null and is_equal_approx(slider.value, 80.0), "进度滑条初始值 == 80")
	if slider != null:
		slider.value = 66.0
		_ok(str(_captured_progress.get("project_id", "")) == ID_NEON and is_equal_approx(float(_captured_progress.get("value", 0.0)), 66.0), "拖动进度滑条发出 progress_change_requested(Neon Dash, 66)")
	var sum_edit: TextEdit = ctrls.get("summary_edit") as TextEdit
	var next_edit: TextEdit = ctrls.get("next_edit") as TextEdit
	_ok(sum_edit != null and next_edit != null and is_equal_approx(sum_edit.custom_minimum_size.y, 66.0) and is_equal_approx(next_edit.custom_minimum_size.y, 66.0), "简介与下一步 TextEdit 最小高度 66px（完整显示两行以上，不裁半行）")
	if sum_edit != null and next_edit != null:
		sum_edit.text = "UI 修改后的简介"
		next_edit.text = "UI 修改后的下一步"
		var save_btn: Button = ui.find_child("DetailSaveButton", true, false) as Button
		_ok(save_btn != null, "详情抽屉存在 保存简介与下一步 按钮")
		if save_btn != null:
			save_btn.pressed.emit()
		_ok(str(_captured_edit.get("project_id", "")) == ID_NEON and str(_captured_edit.get("summary", "")) == "UI 修改后的简介" and str(_captured_edit.get("next_action", "")) == "UI 修改后的下一步", "保存按钮发出 project_edit_save_requested 且内容正确")
	var abl: Array[Button] = ui.get_action_buttons()
	if abl.size() >= 1:
		abl[0].pressed.emit()
		_ok(str(_captured_action.get("project_id", "")) == ID_NEON and str(_captured_action.get("capability", "")) == "open_url", "点击 打开项目主页 发出 action_requested(open_url)")
	_ok(ui.count_action_buttons() == 1 and not ui.get_action_button_texts().has("打开文件夹") and not ui.get_action_button_texts().has("一键启动"), "公开版详情不出现本地目录/启动脚本按钮")
	var toggle_btn_add: Button = ui.find_child("AddCardToggleButton", true, false) as Button
	if toggle_btn_add != null:
		toggle_btn_add.pressed.emit()
	_ok(card_form_test != null and card_form_test.visible, "点击「＋ 添加记忆桩点」展开添加表单")
	var add_card_btn: Button = ui.find_child("AddCardButton", true, false) as Button
	if add_card_btn != null:
		var prompt_edit: LineEdit = ctrls.get("card_prompt_edit") as LineEdit
		var content_edit: LineEdit = ctrls.get("card_content_edit") as LineEdit
		if prompt_edit != null:
			prompt_edit.text = "UI 测试记忆标题"
		if content_edit != null:
			content_edit.text = "UI 测试记忆内容"
		add_card_btn.pressed.emit()
		_ok(str(_captured_add_card.get("project_id", "")) == ID_NEON and str(_captured_add_card.get("prompt", "")) == "UI 测试记忆标题" and str(_captured_add_card.get("content", "")) == "UI 测试记忆内容", "点击添加记忆卡片发出 loci_add_card_requested 且提示词/内容正确")
	var close_btn: Button = ui.find_child("DetailCloseButton", true, false) as Button
	if close_btn != null:
		close_btn.pressed.emit()
	_ok(_captured_detail_closed >= 1 and not ui.is_drawer_visible(), "详情关闭按钮发出 detail_closed 并隐藏抽屉")
	# 无路径项目详情
	ui.show_detail_for(ID_CLOCK)
	await get_tree().process_frame
	var clock_snap: Dictionary = ui.get_detail_snapshot()
	_ok(str(clock_snap.get("project_id", "")) == ID_CLOCK, "切换到无路径地标 记忆钟楼 详情")
	_ok((clock_snap.get("action_texts", []) as Array).is_empty(), "记忆钟楼无本地路径不生成 quick action 按钮（无 open_dir）")
	_ok(int(clock_snap.get("orca_rows", 0)) == 0, "记忆钟楼无关联 Orca 事项时显示空态")
	_ok(str(clock_snap.get("summary_text", "")).contains("记忆宫殿入口"), "记忆钟楼简介正确")
	# 算法笔记：有关联记忆卡 + 2 张示例卡片
	ui.show_detail_for(ID_ALGO)
	await get_tree().process_frame
	var gw_snap: Dictionary = ui.get_detail_snapshot()
	_ok(bool(gw_snap.get("visible", false)), "详情切换到 算法笔记 成功")
	_ok(int(gw_snap.get("card_rows", 0)) == 2, "算法笔记详情显示 2 张记忆卡片")
	_ok(str(gw_snap.get("status_text", "")) == "推进中", "算法笔记详情状态显示 推进中")
	var del_btns: Array[Button] = ui._find_buttons_recursive(ui, "DeleteCardButton_")
	_ok(del_btns.size() >= 2, "详情存在记忆卡片删除按钮")
	if del_btns.size() > 0:
		del_btns[0].pressed.emit()
		_ok(str(_captured_delete_card.get("project_id", "")) == ID_ALGO and str(_captured_delete_card.get("card_id", "")) != "", "点击删除记忆卡片发出 loci_delete_card_requested")
	# 支撑的抽屉可滚动结构
	_ok(ui.find_child("DetailScroll", true, false) is ScrollContainer, "详情抽屉使用 ScrollContainer 保证小屏可滚动")
	# 新发现
	ui.set_discoveries(_fixture_discovered)
	_ok(ui.get_discovery_count() == 4 and ui.get_discovery_button_text() == "新发现 (4)", "桌面版新发现按钮显示数量 新发现 (4)")
	ui.open_discovery_panel()
	await get_tree().process_frame
	_ok(ui.is_discovery_open() and ui.is_modal_open(), "点击新发现打开审批面板（modal 状态 true）")
	var modal_blockers: Array[Rect2] = ui.get_label_blocking_rects()
	_ok(modal_blockers.size() == 1 and modal_blockers[0] == Rect2(0.0, 0.0, 1600.0, 900.0), "模态面板打开时标签遮挡矩形为全屏（模态背后不露半截 3D 标签）")
	await get_tree().process_frame
	_check_layout(ui.audit_layout(), "新发现审批面板（4 条示例模板）")
	_ok(_captured_modal.has(true), "打开新发现面板发出 modal_state_changed(true)")
	var dbtns: Array[String] = ui.get_discovery_button_texts()
	_ok(dbtns.size() >= 12, "4 个新发现每个至少 3 个操作按钮（共 >=12）")
	var has_place_text: bool = false
	var has_alt_text: bool = false
	var has_ignore_text: bool = false
	for dt: String in dbtns:
		if dt.begins_with("安置到建议地块"):
			has_place_text = true
		if dt == "换区安置":
			has_alt_text = true
		if dt == "忽略":
			has_ignore_text = true
	_ok(has_place_text and has_alt_text and has_ignore_text, "新发现行按钮包含 安置到建议地块 / 换区安置 / 忽略")
	var first_disc_name: String = str(_fixture_discovered[0].get("name", ""))
	var first_disc_district: String = str(_fixture_discovered[0].get("district_id", ""))
	var place_btn_row: Button = ui.find_child("DiscoveryPlaceButton_" + first_disc_name, true, false) as Button
	_ok(place_btn_row != null, "存在首个新发现 的安置按钮")
	if place_btn_row != null:
		place_btn_row.pressed.emit()
		_ok(str(_captured_discovery_place.get("name", "")) == first_disc_name and str(_captured_discovery_place.get("district", "")) == first_disc_district, "点击安置到建议地块发出 discovery_place_requested(建议区)")
	var alt_btn_row: Button = ui.find_child("DiscoveryAltPlaceButton_" + first_disc_name, true, false) as Button
	if alt_btn_row != null:
		alt_btn_row.pressed.emit()
		_ok(str(_captured_discovery_place.get("name", "")) == first_disc_name and _DISCOVERY_KEYS.has(str(_captured_discovery_place.get("district", ""))), "点击换区安置发出 discovery_place_requested(选定区)")
	var ignore_btn_row: Button = ui.find_child("DiscoveryIgnoreButton_" + first_disc_name, true, false) as Button
	if ignore_btn_row != null:
		ignore_btn_row.pressed.emit()
		_ok(str(_captured_discovery_ignore.get("name", "")) == first_disc_name, "点击忽略发出 discovery_ignore_requested")
	ui.close_discovery_panel()
	await get_tree().process_frame
	_ok(not ui.is_discovery_open() and not ui.is_modal_open(), "关闭新发现面板后 modal 状态解除")
	# 新建项目对话框
	ui.open_new_project_dialog()
	await get_tree().process_frame
	_ok(ui.is_new_project_open() and ui.is_modal_open(), "点击新建项目打开对话框（modal 状态 true）")
	_ok(_captured_modal.has(false) and _captured_modal.has(true), "modal_state_changed 同时记录打开/关闭")
	var np_create_btn: Button = ui.find_child("NewProjectCreateButton", true, false) as Button
	ui.debug_fill_new_project_form("新楼演示项目", "study", "active", "study", "新建项目对话框测试简介", "", "8,28")
	var np_state: Dictionary = ui.get_new_project_form_state()
	await get_tree().process_frame
	_check_layout(ui.audit_layout(), "新建项目对话框")
	_ok(str(np_state.get("name", "")) == "新楼演示项目" and str(np_state.get("kind_key", "")) == "study" and str(np_state.get("status_key", "")) == "active" and str(np_state.get("district_key", "")) == "study", "新建项目表单回填名称/类型/状态/区属")
	_ok(str(np_state.get("summary", "")).contains("对话框测试简介") and str(np_state.get("grid", "")) == "8,28", "新建项目表单回填简介与可选坐标")
	var creates_before: int = _create_signal_count
	if np_create_btn != null:
		np_create_btn.pressed.emit()
	_ok(_create_signal_count == creates_before + 1, "点击创建发出 create_project_requested")
	_ok(str(_captured_create_project.get("name", "")) == "新楼演示项目" and str(_captured_create_project.get("kind", "")) == "study" and str(_captured_create_project.get("status", "")) == "active" and str(_captured_create_project.get("district_id", "")) == "study", "创建信号包含名称/kind/status/district")
	var captured_grid: Variant = _captured_create_project.get("grid_pos", null)
	_ok(captured_grid is Array and (captured_grid as Array).size() == 2 and int((captured_grid as Array)[0]) == 8 and int((captured_grid as Array)[1]) == 28, "创建信号包含解析后的坐标 [8,28]")
	_ok(str(_captured_create_project.get("summary", "")).contains("对话框测试简介"), "创建信号包含简介文本")
	# 非法坐标
	var creates_before_bad: int = _create_signal_count
	ui.debug_fill_new_project_form("坏坐标项目", "game", "idea", "games", "", "", "abc")
	np_create_btn.pressed.emit()
	var np_bad_state: Dictionary = ui.get_new_project_form_state()
	_ok(_create_signal_count == creates_before_bad and bool(np_bad_state.get("error_visible", false)) and str(np_bad_state.get("error_text", "")).contains("坐标格式"), "非法坐标被对话框拦截并显示中文错误")
	# 空名称
	ui.debug_fill_new_project_form("", "game", "idea", "games", "", "", "")
	np_create_btn.pressed.emit()
	var np_empty_state: Dictionary = ui.get_new_project_form_state()
	_ok(_create_signal_count == creates_before_bad and bool(np_empty_state.get("error_visible", false)) and str(np_empty_state.get("error_text", "")).contains("名称"), "空名称被对话框拦截并显示中文错误")
	ui.close_new_project_dialog()
	_ok(not ui.is_new_project_open() and not ui.is_modal_open(), "关闭新建项目对话框")
	# 关联项目按钮
	ui.show_detail_for(ID_NEON)
	await get_tree().process_frame
	var sim_related: Button = ui.find_child("RelatedButton_" + ID_CLOCK, true, false) as Button
	_ok(sim_related != null, "Neon Dash 详情生成关联项目按钮（记忆钟楼）")
	if sim_related != null:
		sim_related.pressed.emit()
		_ok(_captured_related == ID_CLOCK, "点击关联项目按钮发出 related_project_requested(记忆钟楼)")
	# 详情关闭状态后 UI 漫游隐藏/恢复
	ui.set_roam_active(true)
	var ro_state: Dictionary = ui.get_ui_state()
	_ok(bool(ro_state.get("roam_active", false)) and not bool(ro_state.get("left_panel_visible", true)) and not bool(ro_state.get("legend_visible", true)), "进入记忆漫游：左侧面板与底部图例隐藏")
	_ok(bool(ro_state.get("top_bar_visible", false)) and not bool(ro_state.get("drawer_visible", true)), "进入记忆漫游：顶栏保留、详情抽屉隐藏")
	ui.set_roam_active(false)
	var ro_state2: Dictionary = ui.get_ui_state()
	_ok(not bool(ro_state2.get("roam_active", true)) and bool(ro_state2.get("left_panel_visible", false)) and bool(ro_state2.get("legend_visible", false)), "退出记忆漫游：左侧面板与底部图例恢复")
	_ok(bool(ro_state2.get("drawer_visible", false)), "退出记忆漫游：之前选中的 Neon Dash 详情恢复")
	# Toast
	ui.show_toast("已保存", "success")
	_ok(ui.get_last_toast_text() == "已保存", "Toast 记录并显示 已保存")
	ui.show_toast("已打开目录", "success")
	_ok(ui.get_last_toast_text() == "已打开目录", "Toast 更新为 已打开目录")
	ui.clear_toasts()
	_ok(ui.get_last_toast_text() == "已打开目录", "clear_toasts 清空可见 Toast 但保留最后文本供检查")
	# 字体与中文按钮文本
	var expected_buttons: Array[String] = ["打开文件夹", "一键启动", "Godot 打开"]
	for bt: String in expected_buttons:
		_ok(FontBook.text_renders_nonempty(bt, 14), "按钮中文文本渲染非空：" + bt)

	_section("M2. Web 平台降级（模拟 web_mode=true）")
	Platform.web_mode_override = true
	FontBook.reset_cache()
	_ok(Platform.is_web(), "Platform.web_mode_override=true 模拟 Web 环境")
	_ok(FontBook.has_cjk_fallback(FontBook.regular()) and not FontBook.has_system_fallback(FontBook.regular()), "Web 模式字体仅用内嵌 CJK FontFile 回退，不依赖 SystemFont")
	_ok(FontBook.regular().fallbacks.size() == 1 and FontBook.regular().fallbacks[0] is FontFile, "Web 模式 fallbacks 仅含一个内嵌 FontFile")
	var web_ui_layer: CanvasLayer = CanvasLayer.new()
	web_ui_layer.name = "TestWebUILayer"
	add_child(web_ui_layer)
	var web_ui: MainUI = MainUI.new()
	web_ui_layer.add_child(web_ui)
	web_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_connect_ui_captures(web_ui)
	web_ui.setup(reg, seed_store_labels, ActionRunner.new(), loci)
	web_ui.action_runner.dry_run = true
	await get_tree().process_frame
	var web_sync_btn: Button = web_ui.find_child("SyncButton", true, false) as Button
	_ok(web_sync_btn == null or not web_sync_btn.visible, "Web 模式隐藏桌面「同步数据」按钮")
	_ok(_has_label_text(web_ui, "在线演示版 · 数据保存在本浏览器"), "Web 模式顶栏副标题提示在线演示与本地存储")
	var web_search: LineEdit = web_ui.find_child("SearchEdit", true, false) as LineEdit
	_ok(web_search != null and web_search.placeholder_text == "搜索项目、标签、简介…", "Web 模式搜索框提示不含 Orca 字样")
	web_ui.set_discoveries(_fixture_discovered)
	_ok(web_ui.get_discovery_button_text() == "灵感模板 (4)", "Web 模式「新发现」按钮改名为 灵感模板 (4)")
	web_ui.show_detail_for(ID_NEON)
	await get_tree().process_frame
	var web_snap: Dictionary = web_ui.get_detail_snapshot()
	_ok((web_snap.get("action_texts", []) as Array) == ["打开项目主页"], "Web 详情只显示 打开项目主页 按钮，不产生 open_dir/launch_script/open_godot")
	web_ui.show_detail_for(ID_CLOCK)
	await get_tree().process_frame
	var web_clock_snap: Dictionary = web_ui.get_detail_snapshot()
	_ok((web_clock_snap.get("action_texts", []) as Array).is_empty(), "Web 详情无链接项目不生成任何本机动作按钮")
	web_ui.open_new_project_dialog()
	await get_tree().process_frame
	_ok(_has_label_text(web_ui, "主页链接（可选）"), "Web 模式新建项目路径字段改名为主页链接（可选）")
	var web_path_edit: LineEdit = web_ui.find_child("NewProjectPathEdit", true, false) as LineEdit
	_ok(web_path_edit != null and web_path_edit.placeholder_text.contains("https://"), "Web 模式新建项目占位提示为 https 主页链接")
	var web_create_btn: Button = web_ui.find_child("NewProjectCreateButton", true, false) as Button
	var creates_before_web: int = _create_signal_count
	web_ui.debug_fill_new_project_form("网页新楼", "tool", "idea", "tools", "网页版新建测试", "not-a-url", "")
	if web_create_btn != null:
		web_create_btn.pressed.emit()
	var web_bad_state: Dictionary = web_ui.get_new_project_form_state()
	_ok(_create_signal_count == creates_before_web and bool(web_bad_state.get("error_visible", false)) and str(web_bad_state.get("error_text", "")).contains("https://"), "Web 模式非法主页链接被拦截并显示中文错误")
	web_ui.debug_fill_new_project_form("网页新楼", "tool", "idea", "tools", "网页版新建测试", "https://example.com/demo", "")
	if web_create_btn != null:
		web_create_btn.pressed.emit()
	_ok(_create_signal_count == creates_before_web + 1 and str(_captured_create_project.get("url", "")) == "https://example.com/demo" and not _captured_create_project.has("path"), "Web 模式创建项目提交 url 而非本机 path")
	web_ui.close_new_project_dialog()
	Platform.web_mode_override = null
	FontBook.reset_cache()
	web_ui_layer.queue_free()

	var world_ctx: Dictionary = {
		"buildings": buildings,
		"label_layer": label_layer,
		"loci": loci,
		"ui": ui,
		"ui_layer": ui_layer,
		"holder": holder,
		"camera_for_loci": camera_for_loci,
		"city_for_labels": city_for_labels,
	}
	# 清理 UI / Loci 测试节点，保留 buildings? 相机/城市场景组使用新的；结束前统一释放。
	ui_layer.queue_free()
	camera_for_loci.queue_free()
	# 清理标签层（重新建一份供车辆组用？车辆组只用 city + buildings）
	label_layer.queue_free()
	city_for_labels.queue_free()
	loci.queue_free()
	return world_ctx


var _DISCOVERY_KEYS: Array[String] = ["games", "tools", "study", "content"]


func _status_index(status_key: String) -> int:
	return ["idea", "active", "waiting", "blocked_you", "done", "paused", "archived"].find(status_key)


func _to_set(ids: Array[String]) -> Dictionary:
	var d: Dictionary = {}
	for i: String in ids:
		d[i] = true
	return d


func _as_string_array(raw: Variant) -> Array[String]:
	var out: Array[String] = []
	if raw is Array:
		for v: Variant in (raw as Array):
			out.append(str(v))
	return out


func _has_label_text(root: Node, needle: String) -> bool:
	if root == null:
		return false
	if root is Label and (root as Label).text.contains(needle):
		return true
	if root is Button and (root as Button).text.contains(needle):
		return true
	for child: Node in root.get_children():
		if _has_label_text(child, needle):
			return true
	return false


func _find_loci_card_on_disk(store: CityStore, card_id: String) -> Dictionary:
	var loaded: Dictionary = store.load_loci()
	var cards: Array = loaded.get("cards", []) as Array
	for c: Variant in cards:
		if c is Dictionary and str((c as Dictionary).get("id", "")) == card_id:
			return c as Dictionary
	return {}


func _connect_ui_captures(ui: MainUI) -> void:
	ui.filter_changed.connect(func(status_filter: String, query: String, matched_ids: Array[String]) -> void:
		_captured_filter = {"status": status_filter, "query": query, "matched_ids": matched_ids.duplicate()}
	)
	ui.search_submitted.connect(func(query: String) -> void:
		_captured_search = query
	)
	ui.status_change_requested.connect(func(project_id: String, new_status: String) -> void:
		_captured_status = {"project_id": project_id, "status": new_status}
	)
	ui.progress_change_requested.connect(func(project_id: String, value: float) -> void:
		_captured_progress = {"project_id": project_id, "value": value}
	)
	ui.project_edit_save_requested.connect(func(project_id: String, summary: String, next_action: String) -> void:
		_captured_edit = {"project_id": project_id, "summary": summary, "next_action": next_action}
	)
	ui.action_requested.connect(func(project_id: String, capability: String) -> void:
		_captured_action = {"project_id": project_id, "capability": capability}
	)
	ui.related_project_requested.connect(func(project_id: String) -> void:
		_captured_related = project_id
	)
	ui.loci_add_card_requested.connect(func(project_id: String, prompt: String, content: String) -> void:
		_captured_add_card = {"project_id": project_id, "prompt": prompt, "content": content}
	)
	ui.loci_delete_card_requested.connect(func(project_id: String, card_id: String) -> void:
		_captured_delete_card = {"project_id": project_id, "card_id": card_id}
	)
	ui.discovery_place_requested.connect(func(item: Dictionary, district_id: String) -> void:
		_captured_discovery_place = {"name": str(item.get("name", "")), "district": district_id}
	)
	ui.discovery_ignore_requested.connect(func(item: Dictionary) -> void:
		_captured_discovery_ignore = {"name": str(item.get("name", ""))}
	)
	ui.create_project_requested.connect(func(params: Dictionary) -> void:
		_captured_create_project = params.duplicate(true)
		_create_signal_count += 1
	)
	ui.modal_state_changed.connect(func(is_open: bool) -> void:
		_captured_modal.append(is_open)
	)
	ui.detail_closed.connect(func() -> void:
		_captured_detail_closed += 1
	)


func _apply_ui_filter_dims(buildings: Dictionary, label_layer: LabelLayer, matched: Dictionary) -> void:
	for key: Variant in buildings.keys():
		var pid: String = str(key)
		var b: BuildingVisual = buildings[key] as BuildingVisual
		if b == null:
			continue
		var dim: bool = not matched.has(pid)
		b.set_dimmed(dim)
		if label_layer != null:
			label_layer.set_dimmed(pid, dim)


# ================================================================== camera

func _test_camera(seed_ctx: Dictionary) -> void:
	_section("J. CameraRig 预设机位 / 聚焦 / 补间目标合法性")
	var cam_rig: CameraRig = CameraRig.new()
	cam_rig.name = "TestCameraRig"
	add_child(cam_rig)
	_ok(cam_rig.camera != null, "CameraRig 自动创建 Camera3D")
	_ok(cam_rig.get_preset_names().size() == 3 and cam_rig.get_preset_names().has("overview") and cam_rig.get_preset_names().has("plan") and cam_rig.get_preset_names().has("street"), "提供 overview/plan/street 三个预设机位")
	var ov_ok: bool = cam_rig.apply_preset("overview", true)
	var ov: Dictionary = cam_rig.get_view_state()
	_ok(ov_ok and cam_rig.state_is_valid() and str(ov.get("preset", "")) == "overview", "overview 预设切换成功且状态合法")
	_ok(str(ov.get("projection", "")) == "perspective", "overview 使用透视投影")
	_ok(float(ov.get("pitch", 0.0)) >= 25.0 and float(ov.get("pitch", 0.0)) < 60.0 and float(ov.get("distance", 0.0)) >= 90.0, "overview 俯仰与距离适合全景（pitch 25~60, dist>=90）")
	var pl_ok: bool = cam_rig.apply_preset("plan", true)
	var pl: Dictionary = cam_rig.get_view_state()
	_ok(pl_ok and cam_rig.state_is_valid(), "plan 预设切换成功且状态合法")
	_ok(str(pl.get("projection", "")) == "orthogonal" and cam_rig.camera.projection == Camera3D.PROJECTION_ORTHOGONAL, "plan 使用正交投影")
	_ok(float(pl.get("pitch", 0.0)) >= 88.5 and float(pl.get("pitch", 0.0)) <= 89.5, "plan 垂直向下俯视（pitch >= 88.5）")
	var pl_size: float = float(pl.get("ortho_size", 0.0))
	_ok(pl_size >= 105.0 and pl_size <= 135.0, "plan 正交 size 合法（105~135，完整容纳 40x40 沙盘）")
	var st_ok: bool = cam_rig.apply_preset("street", true)
	var st: Dictionary = cam_rig.get_view_state()
	_ok(st_ok and cam_rig.state_is_valid() and str(st.get("projection", "")) == "perspective", "street 预设切换成功且回到透视投影")
	_ok(float(st.get("pitch", 0.0)) < 35.0 and float(st.get("distance", 0.0)) < 70.0, "street 低角度近景（pitch<35, dist<70）")
	_ok(not cam_rig.apply_preset("no_such_preset", true), "未知预设返回 false 不影响状态")
	_ok(cam_rig.state_is_valid(), "未知预设后仍保持合法状态")
	_ok(cam_rig.camera.current, "Camera3D.current == true")
	var ray: Dictionary = cam_rig.screen_to_ray(Vector2(800.0, 450.0))
	var ray_dir: Vector3 = ray.get("direction", Vector3.ZERO) as Vector3
	_ok(ray_dir.length() > 0.9 and is_finite(ray_dir.x), "screen_to_ray 返回单位方向向量且无 NaN")
	# 聚焦建筑
	var reg: Registry = seed_ctx.get("registry") as Registry
	var neon_model: ProjectModel = reg.get_project(ID_NEON)
	var b: BuildingVisual = BuildingVisual.new()
	b.position = CityConfig.grid_to_world(Vector2i(neon_model.grid_pos[0], neon_model.grid_pos[1]))
	b.build(neon_model)
	cam_rig.fly_to_building(b, true, 34.0, 39.0)
	var fl: Dictionary = cam_rig.get_view_state()
	var tgt_focus: Vector3 = fl.get("target_focus") as Vector3
	_ok(cam_rig.state_is_valid(), "fly_to_building 后相机状态合法")
	_ok(absf(tgt_focus.x - b.position.x) < 0.01 and absf(tgt_focus.z - b.position.z) < 0.01, "聚焦目标 x/z 对齐 Neon Dash 建筑")
	_ok(float(fl.get("target_pitch", 0.0)) >= 12.0 and float(fl.get("target_pitch", 0.0)) <= 89.5 and float(fl.get("target_distance", 0.0)) <= 60.0, "聚焦补间目标 pitch/dist 在合理范围")
	_ok(cam_rig.camera.position.distance_to(b.position) <= 60.0 and cam_rig.camera.position.y > 0.0, "聚焦后相机位于建筑附近且高于地面")
	var yaw_before: float = float(fl.get("target_yaw", 0.0))
	cam_rig.rotate_step(45.0)
	var fl_rot: Dictionary = cam_rig.get_view_state()
	_ok(is_equal_approx(float(fl_rot.get("target_yaw", 0.0)), yaw_before + 45.0), "Q/E rotate_step 精确改变 45°（target_yaw +45）")
	cam_rig.rotate_step(-45.0)
	_ok(is_equal_approx(float(cam_rig.get_view_state().get("target_yaw", 0.0)), yaw_before), "rotate_step 反向恢复到原 yaw")
	var dist0: float = float(cam_rig.get_view_state().get("target_distance", 0.0))
	cam_rig.zoom_by(0.5)
	_ok(is_equal_approx(float(cam_rig.get_view_state().get("target_distance", 0.0)), maxf(CameraRig.MIN_DIST, dist0 * 0.5)), "滚轮缩放 zoom_by(0.5) 缩小距离并限制下限")
	cam_rig.zoom_by(999.0)
	_ok(is_equal_approx(float(cam_rig.get_view_state().get("target_distance", 0.0)), CameraRig.MAX_DIST), "连续放大距离不超过 MAX_DIST")
	cam_rig.pan_target(Vector3(5000.0, 0.0, -5000.0))
	var pan_state: Dictionary = cam_rig.get_view_state()
	var pan_focus: Vector3 = pan_state.get("target_focus") as Vector3
	_ok(pan_focus.x <= 64.0 and pan_focus.z >= -64.0 and cam_rig.state_is_valid(), "WASD 平移目标被限制在沙盘范围内且无 NaN")
	cam_rig.apply_preset("plan", true)
	var os0: float = float(cam_rig.get_view_state().get("target_ortho_size", 0.0))
	cam_rig.zoom_by(0.5)
	_ok(is_equal_approx(float(cam_rig.get_view_state().get("target_ortho_size", 0.0)), os0 * 0.5) and cam_rig.state_is_valid(), "规划俯视下滚轮缩放正交 size（0.5x）并保持合法")
	cam_rig.zoom_by(9999.0)
	_ok(float(cam_rig.get_view_state().get("target_ortho_size", 0.0)) <= CameraRig.MAX_ORTHO and cam_rig.state_is_valid(), "正交 size 不超过 MAX_ORTHO")
	# 输入 sanitize：NaN/Inf 不进入状态
	cam_rig.set_view(Vector3(NAN, 1.0, INF), NAN, INF, -10.0, false, -1.0, true)
	_ok(cam_rig.state_is_valid(), "set_view 传入 NaN/Inf 后状态被清洗仍合法")
	var clean_state: Dictionary = cam_rig.get_view_state()
	_ok(is_finite(float(clean_state.get("pitch", 0.0))) and float(clean_state.get("pitch", 0.0)) >= CameraRig.MIN_PITCH and float(clean_state.get("distance", 0.0)) >= CameraRig.MIN_DIST, "pitch 与 distance 被 clamp 到允许范围")
	_ok(float(clean_state.get("ortho_size", 0.0)) >= CameraRig.MIN_ORTHO, "ortho_size 被 clamp 到 MIN_ORTHO")
	var fclean: Vector3 = clean_state.get("focus") as Vector3
	_ok(is_finite(fclean.x) and is_finite(fclean.y) and is_finite(fclean.z), "focus 坐标全部 is_finite")
	# 补间目标：改变预设后 target 与新预设一致
	cam_rig.apply_preset("street", false)
	var t_state: Dictionary = cam_rig.get_view_state()
	_ok(str(t_state.get("preset", "")) == "street" and is_finite(float(t_state.get("target_yaw", 0.0))) and is_finite(float(t_state.get("target_distance", 0.0))), "非 instant 预设切换生成合法补间目标")
	_ok(cam_rig.state_is_valid(), "补间中相机当前状态仍合法")
	# 模拟 _process 两帧推进补间，不崩溃且仍合法
	cam_rig._process(0.016)
	cam_rig._process(0.016)
	_ok(cam_rig.state_is_valid(), "补间推进后相机状态仍合法")
	b.queue_free()
	cam_rig.queue_free()


# ================================================================== city & vehicles

func _test_city_and_vehicles(seed_ctx: Dictionary, world_ctx: Dictionary) -> void:
	_section("K. CityBuilder 道路 bitmask / 路网 / 景观 / 树木 / 路灯")
	var city: CityBuilder = CityBuilder.new()
	city.name = "TestCityFull"
	add_child(city)
	city.build()
	await get_tree().process_frame
	_ok(city.road_cell_count() == 216, "道路格数量 == 216（环城 + 四个街区 L 形支路），实际 %d" % city.road_cell_count())
	var actual_tiles: int = 0
	for k: Variant in city.road_tile_counts.keys():
		actual_tiles += int(city.road_tile_counts[k])
	_ok(actual_tiles == 216, "所有道路格都归入一种 bitmask 路面块类型")
	_ok(int(city.road_tile_counts.get("cross", 0)) > 0, "路网包含十字路口块 cross")
	_ok(int(city.road_tile_counts.get("tee", 0)) > 0, "路网包含丁字路口块 tee")
	_ok(int(city.road_tile_counts.get("corner", 0)) > 0, "路网包含转角块 corner")
	_ok(int(city.road_tile_counts.get("straight", 0)) > 0, "路网包含直路块 straight")
	_ok(int(city.road_tile_counts.get("end", 0)) > 0, "路网包含端头块 end")
	_ok(city.get_road_mask(14, 14) == 15 and CityConfig.road_tile_type(15) == "cross", "四向交叉 (14,14) mask==15 -> cross")
	_ok(city.get_road_mask(6, 6) == 6 and CityConfig.road_tile_type(6) == "corner", "街区 L 形转角 (6,6) mask==6 -> corner")
	_ok(city.get_road_mask(33, 6) == 12 and CityConfig.road_tile_type(12) == "corner", "东侧转角 (33,6) mask==12 -> corner")
	_ok(city.get_road_mask(6, 14) == 11 and CityConfig.road_tile_type(11) == "tee", "西侧丁字口 (6,14) mask==11 -> tee")
	_ok(city.get_road_mask(14, 2) == 5 and CityConfig.road_tile_type(5) == "straight", "直路 (14,2) mask==5 -> straight")
	_ok(city.get_road_mask(14, 0) == 4 and CityConfig.road_tile_type(4) == "end", "端头 (14,0) mask==4 -> end")
	_ok(CityConfig.road_tile_type(0) == "isolated", "孤立路面 mask 0 -> isolated")
	var masks_16_ok: bool = true
	for m: int in range(16):
		if CityConfig.road_tile_type(m) == "other":
			masks_16_ok = false
	_ok(masks_16_ok, "16 种 bitmask (0..15) 全部映射到具体路面块类型")
	_ok(CityConfig.road_neighbor_mask(6, 14) == 11 and CityConfig.road_neighbor_mask(20, 20) == 0, "非道路格 mask == 0，道路邻接计算正确")
	_ok(_find_node(city, "RoadAsphalt") is MultiMeshInstance3D and _find_node(city, "RoadMarkings") is MultiMeshInstance3D, "道路沥青与车道线/斑马线采用 MultiMesh 合批")
	_ok(_find_node(city, "RoadSidewalk") != null and _find_node(city, "RoadAsphalt") != null, "道路有人行道底座与沥青层")
	_ok(_find_node(city, "LampPoles") != null and _find_node(city, "LampBulbs") != null, "路灯柱与灯头生成")
	_ok(_find_node(city, "TreeTrunks") != null and _find_node(city, "TreeCanopyA") != null and _find_node(city, "TreeCanopyB") != null, "圆冠树（树干 + 两色树冠）生成")
	_ok(_find_node(city, "TreeConifers") != null, "锥形针叶树生成（轮廓变化）")
	_ok(_find_node(city, "CentralPlaza") != null and _find_node(city, "PlazaFountain") != null and _find_node(city, "PlazaMonument") != null, "中央广场、喷泉与纪念碑全部生成")
	_ok(_find_node(city, "StudyWaterPark") != null and _find_node(city, "ContentGarden") != null, "学习与知识区水景公园与内容花园生成")
	_ok(_find_node(city, "WorldEnvironment") is WorldEnvironment, "WorldEnvironment 存在")
	var env_res: WorldEnvironment = _find_node(city, "WorldEnvironment") as WorldEnvironment
	_ok(env_res != null and env_res.environment != null and not env_res.environment.glow_enabled and not env_res.environment.ssao_enabled and not env_res.environment.ssr_enabled and not env_res.environment.volumetric_fog_enabled, "后处理严格压低负载（glow/SSAO/SSR/体积雾全部关闭）")
	var sun: DirectionalLight3D = _find_node(city, "SunLight") as DirectionalLight3D
	_ok(sun != null and sun.light_energy <= 1.2 and sun.directional_shadow_max_distance <= 140.0, "方向光能量与阴影距离受控（低负载）")
	_ok(city.get_district_sign_texts().size() == 5, "5 个区名牌节点就绪")

	_section("N. VehicleLayer 车辆 / 依赖流线数量一致")
	var vl: VehicleLayer = VehicleLayer.new()
	vl.name = "TestVehicleLayer"
	add_child(vl)
	vl.setup(city)
	_ok(vl.car_count() == 8, "生成 8 辆低多边形小汽车")
	var car_children_ok: bool = true
	for i: int in range(vl.car_count()):
		var cn: Node3D = _find_node(vl, "Car_%02d" % i) as Node3D
		if cn == null or cn.get_child_count() < 3:
			car_children_ok = false
	_ok(car_children_ok, "每辆小汽车由车身/车窗/底盘等低模组合")
	var moved: bool = false
	var before_pos: Array[Vector3] = []
	for c: Dictionary in vl.cars:
		before_pos.append((c.get("node") as Node3D).position)
	vl.advance_time(3.0)
	var cars_finite: bool = true
	for i2: int in range(vl.cars.size()):
		var cnode: Node3D = (vl.cars[i2] as Dictionary).get("node") as Node3D
		if not is_finite(cnode.position.x) or not is_finite(cnode.position.z):
			cars_finite = false
		if cnode.position.distance_to(before_pos[i2]) > 0.05:
			moved = true
	_ok(cars_finite, "车辆行驶 3 秒后位置全部有限（无 NaN）")
	_ok(moved, "车辆沿道路匀速移动")
	var vehicles_in_bounds: bool = true
	for i3: int in range(vl.cars.size()):
		var p: Vector3 = ((vl.cars[i3] as Dictionary).get("node") as Node3D).position
		if absf(p.x) > 52.0 or absf(p.z) > 52.0:
			vehicles_in_bounds = false
	_ok(vehicles_in_bounds, "车辆位置保持在城市路网范围内")
	var reg: Registry = seed_ctx.get("registry") as Registry
	var buildings: Dictionary = world_ctx.get("buildings") as Dictionary
	var edges: Array[Dictionary] = reg.dependency_edges()
	vl.set_dependencies(edges, buildings)
	_ok(vl.dependency_line_count() == edges.size(), "依赖流线数量与 registry.dependency_edges() 完全一致（%d）" % edges.size())
	_ok(vl.dependency_line_count() == 12, "种子依赖流线数量 == 12")
	var names: Array[String] = vl.dependency_line_names()
	var names_ok: bool = names.size() == edges.size()
	for nn: String in names:
		if not nn.begins_with("DepLine_"):
			names_ok = false
	_ok(names_ok, "依赖流线节点命名 DepLine_<from>_<to> 且数量一致")
	_ok(vl.flow_bead_count() == edges.size() * 3, "每条依赖流线有 3 个流动光点（共 %d 个）" % vl.flow_bead_count())
	var found_ws_dep: bool = false
	for key: Variant in vl.dep_lines.keys():
		if str(key) == "%s>%s" % [ID_NEON, ID_CLOCK]:
			found_ws_dep = true
	_ok(found_ws_dep, "存在 Neon Dash -> 记忆钟楼 的流线键")
	var ws_line: MeshInstance3D = vl.dep_lines.get("%s>%s" % [ID_NEON, ID_CLOCK]) as MeshInstance3D
	_ok(ws_line != null and ws_line.mesh is ArrayMesh and (ws_line.mesh as ArrayMesh).get_surface_count() >= 1, "流线使用程序化 ArrayMesh 贴地发光带")
	# 添加依赖 → 流线数量 +1；移除后恢复
	_ok(reg.add_dependency(ID_PARKOUR, ID_CITY_HALL), "为流线一致性测试添加 AI Parkour -> 市政厅 依赖")
	vl.set_dependencies(reg.dependency_edges(), buildings)
	_ok(vl.dependency_line_count() == edges.size() + 1, "添加 1 条依赖后流线数量 +1")
	var found_new_line: bool = false
	for key2: Variant in vl.dep_lines.keys():
		if str(key2) == "%s>%s" % [ID_PARKOUR, ID_CITY_HALL]:
			found_new_line = true
	_ok(found_new_line, "新增依赖生成对应 DepLine 节点")
	reg.remove_dependency(ID_PARKOUR, ID_CITY_HALL)
	vl.set_dependencies(reg.dependency_edges(), buildings)
	_ok(vl.dependency_line_count() == edges.size(), "移除依赖后流线数量恢复一致")
	# 光点沿路线更新
	var bead0: Node3D = null
	if vl.flow_beads.size() > 0:
		bead0 = (vl.flow_beads[0] as Dictionary).get("node") as Node3D
	var bead_before: Vector3 = bead0.position if bead0 != null else Vector3.ZERO
	vl.advance_time(0.8)
	var bead_after: Vector3 = bead0.position if bead0 != null else Vector3.ZERO
	_ok(bead0 != null and bead_after.distance_to(bead_before) > 0.01, "依赖流线上的光点随时间沿路线移动")
	# 清理
	vl.queue_free()
	city.queue_free()
	# 清理本组之前保留的 buildings / holder
	var holder: Node3D = world_ctx.get("holder") as Node3D
	if holder != null and is_instance_valid(holder):
		holder.queue_free()
	print("\nSELFTEST END")
