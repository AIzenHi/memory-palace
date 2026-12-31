extends Node

## 记忆宫殿主入口：解析命令行、初始化数据、组装世界/UI、处理交互与同步。
## 渲染安全：Engine.max_fps = 60；本机只做数据与轻量脚本，渲染截图均在云机执行。

const DEFAULT_VIEWPORT: Vector2 = Vector2(1600.0, 900.0)

var store: CityStore = null
var registry: Registry = null
var action_runner: ActionRunner = null
var sources_doc: Dictionary = {}
var data_dir: String = ""

var world_root: Node3D = null
var city_builder: CityBuilder = null
var label_layer: LabelLayer = null
var vehicle_layer: VehicleLayer = null
var camera_rig: CameraRig = null
var loci_mode: LociMode = null
var ui_layer: CanvasLayer = null
var ui: MainUI = null
var buildings: Dictionary = {}

var _selected_id: String = ""
var _pre_roam_selected: String = ""
var _roam_active: bool = false
var _sync_thread: Thread = null
var _sync_running: bool = false
var _sync_started_ms: int = 0
var _sync_timeout_ms: int = 8000
var _sync_holder: Dictionary = {}
var _sync_manual: bool = false
var _sync_auto: bool = false
var _stale_threads: Array[Thread] = []
var _ui_ready: bool = false
var _plan_labels_auto_hidden: bool = false


func _ready() -> void:
	Engine.max_fps = 60
	var args: Dictionary = _parse_args()
	AppState.is_selftest = bool(args.get("selftest", false))
	AppState.is_shots = bool(args.get("shots", false))
	AppState.dry_run = AppState.is_selftest or AppState.is_shots
	AppState.data_dir_override = str(args.get("data_dir", ""))
	if AppState.is_selftest:
		var st: SelftestRunner = SelftestRunner.new()
		add_child(st)
		var code: int = await st.run(args)
		get_tree().quit(code)
		return
	if AppState.is_shots:
		var sr: ShotsRunner = ShotsRunner.new()
		add_child(sr)
		var code2: int = await sr.run(self, args)
		get_tree().quit(code2)
		return
	await _start_normal(args)


func _process(delta: float) -> void:
	_poll_orca_sync(delta)
	_sync_label_blockers()


func _sync_label_blockers() -> void:
	if ui == null or label_layer == null:
		return
	label_layer.set_blocked_rects(ui.get_label_blocking_rects())


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var ke: InputEventKey = event as InputEventKey
		if not ke.pressed or ke.echo:
			return
		if ui != null and ui.is_modal_open():
			if ke.keycode == KEY_ESCAPE:
				ui.close_modal()
				get_viewport().set_input_as_handled()
			return
		if ke.keycode == KEY_ESCAPE and _roam_active and loci_mode != null:
			loci_mode.exit_roam()
			get_viewport().set_input_as_handled()
			return
		var owner: Control = get_viewport().gui_get_focus_owner()
		if owner is LineEdit or owner is TextEdit:
			return
		if ke.keycode == KEY_R:
			_toggle_roam()
			get_viewport().set_input_as_handled()


func _parse_args() -> Dictionary:
	var out: Dictionary = {
		"selftest": false,
		"shots": false,
		"data_dir": "",
		"shot_out": "",
		"shot_only": -1,
	}
	for raw: Variant in OS.get_cmdline_user_args():
		var a: String = str(raw)
		if a == "--selftest":
			out["selftest"] = true
		elif a == "--shots":
			out["shots"] = true
		elif a.begins_with("--data-dir="):
			out["data_dir"] = a.substr("--data-dir=".length())
		elif a.begins_with("--shot-out="):
			out["shot_out"] = a.substr("--shot-out=".length())
		elif a.begins_with("--shot-only="):
			out["shot_only"] = int(a.substr("--shot-only=".length()))
	return out


# ================================================================== data bootstrap

func bootstrap_data(dir_path: String, refresh_fs: bool) -> bool:
	data_dir = dir_path
	store = CityStore.new(data_dir)
	var init_res: Dictionary = store.initialize()
	if not bool(init_res.get("ok", false)):
		push_warning("CityStore init warnings: %s" % str(init_res.get("errors", [])))
	registry = Registry.new()
	var load_errs: Array[String] = registry.load_from_store(store)
	if not load_errs.is_empty():
		push_warning("Registry load warnings: %s" % str(load_errs))
	action_runner = ActionRunner.new()
	action_runner.dry_run = AppState.is_selftest or AppState.is_shots
	if refresh_fs:
		var changed: bool = false
		for m: ProjectModel in registry.all_models():
			var old_path: String = m.fs_path()
			if old_path.strip_edges() != "":
				Capabilities.refresh_project_fs(m)
				changed = true
		if changed:
			store.save_projects(registry.models)
	_load_sources_config()
	return registry.count() > 0


func _load_sources_config() -> void:
	if store == null:
		return
	var loaded: Dictionary = store.load_sources()
	if bool(loaded.get("ok", false)):
		sources_doc = (loaded.get("document") as Dictionary).duplicate(true)
	else:
		sources_doc = {}


func _local_cfg() -> Dictionary:
	var cfg: Variant = sources_doc.get("local_dir", {})
	if cfg is Dictionary:
		return cfg as Dictionary
	return {}


func _orca_cfg() -> Dictionary:
	var cfg: Variant = sources_doc.get("orca", {})
	if cfg is Dictionary:
		return cfg as Dictionary
	return {}


func _match_rules() -> Array:
	var raw: Variant = _orca_cfg().get("match_rules", [])
	if raw is Array:
		return raw as Array
	return []


# ================================================================== scene construction

func build_scene() -> void:
	world_root = Node3D.new()
	world_root.name = "World"
	add_child(world_root)

	city_builder = CityBuilder.new()
	city_builder.name = "CityBuilder"
	world_root.add_child(city_builder)
	city_builder.build()

	label_layer = LabelLayer.new()
	label_layer.name = "LabelLayer"
	world_root.add_child(label_layer)

	vehicle_layer = VehicleLayer.new()
	vehicle_layer.name = "VehicleLayer"
	world_root.add_child(vehicle_layer)
	vehicle_layer.setup(city_builder)

	camera_rig = CameraRig.new()
	camera_rig.name = "CameraRig"
	world_root.add_child(camera_rig)
	if camera_rig.camera != null:
		camera_rig.camera.current = true
	camera_rig.click_ground.connect(_on_camera_click_ground)
	camera_rig.projection_changed.connect(_on_camera_projection_changed)

	_create_building_nodes()
	label_layer.set_camera(camera_rig.camera)
	label_layer.set_viewport_size(DEFAULT_VIEWPORT)
	label_layer.build_for_buildings(buildings)
	vehicle_layer.set_dependencies(registry.dependency_edges(), buildings)

	loci_mode = LociMode.new()
	loci_mode.name = "LociMode"
	add_child(loci_mode)
	loci_mode.setup(store, registry, camera_rig, buildings, label_layer)
	loci_mode.toast_requested.connect(_on_loci_toast)
	loci_mode.roam_started.connect(_on_roam_started)
	loci_mode.roam_finished.connect(_on_roam_finished)
	loci_mode.card_rated.connect(_on_card_rated)

	ui_layer = CanvasLayer.new()
	ui_layer.name = "UILayer"
	ui_layer.layer = 10
	add_child(ui_layer)
	ui = MainUI.new()
	ui.name = "MainUI"
	ui_layer.add_child(ui)
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.theme = UiStyle.build_theme()
	_connect_ui_signals()
	ui.setup(registry, store, action_runner, loci_mode)
	_ui_ready = true

	camera_rig.apply_preset("overview", true)
	if city_builder != null:
		city_builder.set_district_sign_ortho(false)
	_apply_filter_visuals(ui.get_filter_state())


func _create_building_nodes() -> void:
	for m: ProjectModel in registry.all_models():
		var bv: BuildingVisual = BuildingVisual.new()
		bv.position = CityConfig.grid_to_world(Vector2i(m.grid_pos[0], m.grid_pos[1]))
		world_root.add_child(bv)
		bv.build(m)
		buildings[m.id] = bv


func _rebuild_all_buildings() -> void:
	if world_root == null:
		return
	for key: Variant in buildings.keys():
		var old: BuildingVisual = buildings[key] as BuildingVisual
		if old != null and is_instance_valid(old):
			if old.get_parent() == world_root:
				world_root.remove_child(old)
			old.queue_free()
	buildings.clear()
	_create_building_nodes()
	label_layer.build_for_buildings(buildings)
	label_layer.set_camera(camera_rig.camera)
	_restore_selection_visuals()
	vehicle_layer.set_dependencies(registry.dependency_edges(), buildings)
	if ui != null:
		_apply_filter_visuals(ui.get_filter_state())


func _add_building_node(model: ProjectModel) -> BuildingVisual:
	var bv: BuildingVisual = BuildingVisual.new()
	bv.position = CityConfig.grid_to_world(Vector2i(model.grid_pos[0], model.grid_pos[1]))
	world_root.add_child(bv)
	bv.build(model)
	buildings[model.id] = bv
	return bv


func _connect_ui_signals() -> void:
	ui.project_selected.connect(_on_ui_project_selected)
	ui.detail_closed.connect(_on_ui_detail_closed)
	ui.filter_changed.connect(_on_ui_filter_changed)
	ui.search_submitted.connect(_on_ui_search_submitted)
	ui.preset_requested.connect(_on_ui_preset_requested)
	ui.sync_requested.connect(_on_ui_sync_requested)
	ui.roam_toggle_requested.connect(_toggle_roam)
	ui.district_focus_requested.connect(_on_ui_district_focus)
	ui.status_change_requested.connect(_on_ui_status_change)
	ui.progress_change_requested.connect(_on_ui_progress_change)
	ui.project_edit_save_requested.connect(_on_ui_edit_save)
	ui.action_requested.connect(_on_ui_action_requested)
	ui.related_project_requested.connect(_on_ui_related_project)
	ui.loci_add_card_requested.connect(_on_ui_add_card)
	ui.loci_delete_card_requested.connect(_on_ui_delete_card)
	ui.discovery_place_requested.connect(_on_ui_discovery_place)
	ui.discovery_ignore_requested.connect(_on_ui_discovery_ignore)
	ui.create_project_requested.connect(_on_ui_create_project)
	ui.modal_state_changed.connect(_on_modal_state_changed)
	ui.toast_requested.connect(_on_ui_toast)


# ================================================================== normal startup

func _start_normal(args: Dictionary) -> void:
	var dir: String = CityStore.resolve_data_dir(str(args.get("data_dir", "")))
	AppState.data_dir_override = dir
	var ok: bool = bootstrap_data(dir, true)
	build_scene()
	if not ok:
		if ui != null:
			ui.show_toast("数据加载异常，已进入空城市，请检查 data/ 目录", "error")
	var saved_discoveries: Array[Dictionary] = store.load_discoveries()
	if Platform.is_web():
		# Web 演示版：不扫描本机目录、不启动 Orca 线程，展示可一键安置的在线灵感模板。
		var templates: Array[Dictionary] = _load_web_templates()
		store.save_discoveries(templates)
		ui.set_discoveries(templates)
	else:
		ui.set_discoveries(saved_discoveries)
		# 首次正式启动自动扫描一次本地目录（纯目录列举，很快）。
		if bool(_local_cfg().get("scan_on_start", true)):
			_run_local_scan(true)
		# 首次启动异步尝试拉取 Orca 一次，失败静默 Toast，不阻塞进入城市。
		if not AppState.dry_run and bool(_orca_cfg().get("enabled", true)) and bool(_orca_cfg().get("sync_on_start", true)):
			_start_orca_sync(false, true)
	if ui != null:
		ui.refresh_after_data_change("")


func _load_web_templates() -> Array[Dictionary]:
	var items: Array[Dictionary] = []
	var path: String = "res://seed_data/shot_discoveries.json"
	if FileAccess.file_exists(path):
		var parsed: Dictionary = CityStore.parse_json_text(FileAccess.get_file_as_string(path))
		if bool(parsed.get("ok", false)):
			var doc: Dictionary = parsed.get("data") as Dictionary
			var raw_items: Variant = doc.get("items", [])
			if raw_items is Array:
				var local_cfg: Dictionary = _local_cfg()
				var ignored_raw: Variant = local_cfg.get("ignored", [])
				var ignored: Array[String] = []
				if ignored_raw is Array:
					for ig: Variant in (ignored_raw as Array):
						ignored.append(str(ig))
				for raw: Variant in (raw_items as Array):
					if not (raw is Dictionary):
						continue
					var item: Dictionary = (raw as Dictionary).duplicate(true)
					item["virtual"] = true
					if not ignored.has(str(item.get("path", ""))):
						items.append(item)
	return items


# ================================================================== local scan

func _run_local_scan(show_toast_when_manual: bool = false) -> Dictionary:
	if Platform.is_web():
		return {"ok": false, "discovered": 0, "matched": 0, "missing_roots": true, "web_disabled": true}
	if store == null or registry == null:
		return {"ok": false, "discovered": 0, "matched": 0, "missing_roots": true}
	_load_sources_config()
	var cfg: Dictionary = _local_cfg()
	if not bool(cfg.get("enabled", true)):
		return {"ok": true, "discovered": 0, "matched": 0, "missing_roots": false}
	var any_root_exists: bool = false
	var roots_raw: Variant = cfg.get("roots", [])
	if roots_raw is Array:
		for r: Variant in (roots_raw as Array):
			var rp: String = ""
			if r is String:
				rp = r as String
			elif r is Dictionary:
				rp = str((r as Dictionary).get("path", ""))
			if rp != "" and DirAccess.dir_exists_absolute(rp):
				any_root_exists = true
				break
	if not any_root_exists:
		return {"ok": false, "discovered": 0, "matched": 0, "missing_roots": true}
	var adapter: LocalDirAdapter = LocalDirAdapter.new()
	var result: Dictionary = adapter.fetch(cfg, registry)
	var errors: Array = result.get("errors", []) as Array
	var matched_raw: Variant = result.get("matched", [])
	var matched: Array[Dictionary] = []
	if matched_raw is Array:
		for raw: Variant in (matched_raw as Array):
			if raw is Dictionary:
				matched.append(raw as Dictionary)
		if not matched.is_empty():
			for item: Dictionary in matched:
				var pid: String = str(item.get("project_id", ""))
				var project: ProjectModel = registry.get_project(pid)
				if project == null:
					continue
				var fs_info: Variant = item.get("fs")
				if fs_info is Dictionary:
					project.set_fs_info(fs_info as Dictionary)
			store.save_projects(registry.models)
	var discovered: Array[Dictionary] = []
	var disc_raw: Variant = result.get("discovered", [])
	if disc_raw is Array:
		for raw2: Variant in (disc_raw as Array):
			if raw2 is Dictionary:
				discovered.append(raw2 as Dictionary)
	store.save_discoveries(discovered)
	if ui != null:
		ui.set_discoveries(discovered)
	# 更新已绑定目录的能力按钮
	if ui != null and _selected_id != "" and registry.contains(_selected_id):
		ui.refresh_detail()
	if show_toast_when_manual and ui != null:
		if errors.is_empty():
			ui.show_toast("本地目录已同步 · 新发现 %d 个 · 已绑定 %d 个" % [discovered.size(), matched.size()], "success")
		else:
			ui.show_toast("本地目录已同步（部分扫描源不可用）· 新发现 %d 个" % discovered.size(), "warning")
	return {"ok": true, "discovered": discovered.size(), "matched": matched.size(), "errors": errors, "missing_roots": false}


# ================================================================== Orca sync (thread + timeout)

func _start_orca_sync(manual: bool, auto_start: bool = false) -> bool:
	if Platform.is_web():
		return false
	if _sync_running:
		return false
	_load_sources_config()
	var cfg: Dictionary = _orca_cfg()
	if not bool(cfg.get("enabled", true)) or AppState.dry_run:
		return false
	var commands: Array[Dictionary] = OrcaItemAdapter.build_commands(cfg)
	if commands.is_empty():
		return false
	_sync_running = true
	_sync_manual = manual
	_sync_auto = auto_start
	_sync_started_ms = Time.get_ticks_msec()
	_sync_timeout_ms = maxi(1200, int(float(cfg.get("timeout_sec", 8.0)) * 1000.0))
	_sync_holder = {"results": []}
	_sync_thread = Thread.new()
	var start_err: int = _sync_thread.start(_orca_thread_worker.bind(commands, _sync_holder))
	if start_err != OK:
		_sync_thread = null
		_sync_running = false
		if ui != null and manual:
			ui.set_sync_busy(false)
		return false
	if ui != null:
		ui.set_sync_busy(true)
	return true


func _orca_thread_worker(commands: Array[Dictionary], holder: Dictionary) -> void:
	var results: Array[Dictionary] = []
	for spec: Dictionary in commands:
		var bot_label: String = str(spec.get("bot", ""))
		var run_res: Dictionary = OrcaItemAdapter.run_command_utf8(spec)
		results.append({
			"bot": bot_label,
			"command": str(spec.get("command", "orca")),
			"rc": int(run_res.get("rc", -1)),
			"output": str(run_res.get("output", "")),
			"stderr": str(run_res.get("stderr", "")),
			"elapsed_ms": int(run_res.get("elapsed_ms", -1)),
		})
	holder["results"] = results


func _poll_orca_sync(_delta: float) -> void:
	# 回收已经结束但曾被超时放弃的线程，避免 Thread 对象泄漏。
	# 超时不会强杀子进程；子进程返回后 run_command_utf8 会自行删除 mp_orca_* 临时目录，
	# 线程退出后在这里 wait_to_finish 回收 Thread 对象（若子进程永久挂起则保留到其退出/进程结束）。
	for i: int in range(_stale_threads.size() - 1, -1, -1):
		var t: Thread = _stale_threads[i]
		if t != null and not t.is_alive():
			t.wait_to_finish()
			_stale_threads.remove_at(i)
	if not _sync_running or _sync_thread == null:
		return
	if not _sync_thread.is_alive():
		_sync_thread.wait_to_finish()
		_sync_thread = null
		_sync_running = false
		var raw_results: Variant = _sync_holder.get("results", [])
		var results: Array[Dictionary] = []
		if raw_results is Array:
			for raw_r: Variant in (raw_results as Array):
				if raw_r is Dictionary:
					results.append(raw_r as Dictionary)
		_sync_holder = {}
		var was_auto: bool = _sync_auto
		_sync_auto = false
		_sync_manual = false
		if ui != null:
			ui.set_sync_busy(false)
		_finish_orca_sync(results, was_auto)
		return
	if Time.get_ticks_msec() - _sync_started_ms > _sync_timeout_ms:
		var stale: Thread = _sync_thread
		_sync_thread = null
		_stale_threads.append(stale)
		_sync_running = false
		var was_auto2: bool = _sync_auto
		_sync_auto = false
		_sync_manual = false
		if ui != null:
			ui.set_sync_busy(false)
		if was_auto2:
			if ui != null:
				ui.show_toast("Orca 暂不可用，已使用本地数据", "warning")
		else:
			if ui != null:
				ui.show_toast("Orca 同步超时，已保留本地数据", "warning")


## 纯函数：根据本次原始执行结果、匹配栋数与是否启动自动同步，决定 Toast 级别与文案。
## 合法空列表 / 成功返回但无可匹配项（any_ok=true）一律 info，绝不报「暂不可用」；
## 仅所有请求都失败或解析失败（any_ok=false）才按 auto_start 报「暂不可用」/「同步失败」。
static func _compute_orca_toast(results: Array[Dictionary], matched_count: int, auto_start: bool) -> Dictionary:
	if matched_count > 0:
		return {"level": "success", "text": "Orca 同步完成 · 更新 %d 栋楼" % matched_count}
	var any_ok: bool = false
	for res: Dictionary in results:
		if int(res.get("rc", -1)) != 0:
			continue
		var parsed: Dictionary = OrcaItemAdapter.parse_payload(str(res.get("output", "")))
		if bool(parsed.get("ok", false)):
			any_ok = true
			break
	if any_ok:
		return {"level": "info", "text": "Orca 同步完成，未匹配到可关联事项，已保留本地数据"}
	return {
		"level": "warning",
		"text": "Orca 暂不可用，已使用本地数据" if auto_start else "Orca 同步失败，已保留本地数据",
	}


func _finish_orca_sync(results: Array[Dictionary], auto_start: bool) -> void:
	if store == null or registry == null:
		return
	var items: Array[Dictionary] = []
	var errors: Array[String] = []
	var any_ok: bool = false
	for res: Dictionary in results:
		var rc: int = int(res.get("rc", -1))
		var bot_label: String = str(res.get("bot", ""))
		var out_text: String = str(res.get("output", ""))
		if rc != 0:
			errors.append("orca_command_error_%d" % rc + (":bot_" + bot_label if bot_label != "" else ""))
			continue
		var parsed_one: Dictionary = OrcaItemAdapter.parse_payload(out_text)
		if not bool(parsed_one.get("ok", false)):
			errors.append(str(parsed_one.get("error", "orca_parse_error")) + (":bot_" + bot_label if bot_label != "" else ""))
			continue
		any_ok = true
		var raw_items: Variant = parsed_one.get("items", [])
		if raw_items is Array:
			for it: Variant in (raw_items as Array):
				if it is Dictionary:
					items.append(it as Dictionary)
	if not any_ok:
		var fail_toast: Dictionary = _compute_orca_toast(results, 0, auto_start)
		if ui != null:
			ui.show_toast(str(fail_toast.get("text", "")), str(fail_toast.get("level", "warning")))
		return
	items = OrcaItemAdapter.dedupe_items(items)
	var adapter: OrcaItemAdapter = OrcaItemAdapter.new()
	var rules: Array = _match_rules()
	var agg: Dictionary = adapter.aggregate_items(items, registry, rules)
	var matched_raw: Variant = agg.get("matched", [])
	var matched_count: int = 0
	if matched_raw is Array:
		matched_count = (matched_raw as Array).size()
	var done_toast: Dictionary = _compute_orca_toast(results, matched_count, auto_start)
	if matched_count > 0:
		store.save_projects(registry.models)
		if _roam_active and loci_mode != null:
			loci_mode.exit_roam()
		_rebuild_all_buildings()
		if ui != null:
			ui.refresh_after_data_change(_selected_id)
	if ui != null:
		ui.show_toast(str(done_toast.get("text", "")), str(done_toast.get("level", "info")))


# ================================================================== selection & camera

func _restore_selection_visuals() -> void:
	for key: Variant in buildings.keys():
		var b: BuildingVisual = buildings[key] as BuildingVisual
		if b != null:
			b.set_selected(str(key) == _selected_id)
	if label_layer != null:
		label_layer.set_selected(_selected_id)


func select_project(project_id: String, fly: bool = true, instant: bool = false, show_detail: bool = true) -> bool:
	if registry == null or not registry.contains(project_id):
		return false
	var b: BuildingVisual = buildings.get(project_id) as BuildingVisual
	if b == null:
		return false
	_selected_id = project_id
	_restore_selection_visuals()
	if show_detail and ui != null:
		ui.show_detail_for(project_id)
	if fly and camera_rig != null:
		camera_rig.fly_to_building(b, instant)
	return true


func deselect_project() -> void:
	if _selected_id != "":
		var old_b: BuildingVisual = buildings.get(_selected_id) as BuildingVisual
		if old_b != null:
			old_b.set_selected(false)
	_selected_id = ""
	_restore_selection_visuals()
	if ui != null:
		ui.hide_detail()


func _on_camera_click_ground(screen_pos: Vector2, is_double: bool) -> void:
	if ui != null and ui.is_modal_open():
		return
	if _roam_active or camera_rig == null or camera_rig.camera == null:
		return
	var hit_id: String = _pick_building_at(screen_pos)
	if hit_id == "":
		if not is_double:
			deselect_project()
		return
	if is_double:
		select_project(hit_id, true, false, true)
	else:
		select_project(hit_id, false, false, true)


func _pick_building_at(screen_pos: Vector2) -> String:
	if camera_rig == null or camera_rig.camera == null:
		return ""
	var cam: Camera3D = camera_rig.camera
	var best_id: String = ""
	var best_dist: float = 78.0
	for key: Variant in buildings.keys():
		var b: BuildingVisual = buildings[key] as BuildingVisual
		if b == null:
			continue
		var anchor: Vector3 = b.position + Vector3(0.0, clampf(b.label_height * 0.30, 1.2, 2.4), 0.0)
		if cam.is_position_behind(anchor):
			continue
		var sp: Vector2 = cam.unproject_position(anchor)
		var d: float = sp.distance_to(screen_pos)
		if d < best_dist:
			best_dist = d
			best_id = str(key)
	return best_id


func _district_focus(district_id: String) -> void:
	if camera_rig == null:
		return
	var focus_pos: Vector3 = Vector3.ZERO
	var yaw: float = 0.0
	var dist: float = 58.0
	match district_id:
		"games":
			focus_pos = Vector3(-16.0, 2.2, -29.0)
			yaw = 0.0
			dist = 54.0
		"tools":
			focus_pos = Vector3(29.0, 2.2, -14.0)
			yaw = 0.0
			dist = 54.0
		"study":
			focus_pos = Vector3(-27.0, 2.2, 14.0)
			yaw = 0.0
			dist = 54.0
		"content":
			focus_pos = Vector3(16.0, 2.2, 29.0)
			yaw = 0.0
			dist = 54.0
		_:
			focus_pos = Vector3(0.0, 2.0, 0.0)
			yaw = 0.0
			dist = 44.0
	camera_rig.set_view(focus_pos, yaw, 38.0, dist, false, 66.0, false)


func _toggle_roam() -> void:
	if loci_mode == null:
		return
	if _roam_active:
		loci_mode.exit_roam()
	else:
		_pre_roam_selected = _selected_id
		loci_mode.start_roam(false)


# ================================================================== filter / dim

func _apply_filter_visuals(state: Dictionary) -> void:
	if label_layer == null:
		return
	var status_filter: String = str(state.get("status", "all"))
	var query: String = str(state.get("query", ""))
	var raw_ids: Variant = state.get("matched_ids", [])
	var matched: Dictionary = {}
	if raw_ids is Array:
		for idv: Variant in (raw_ids as Array):
			matched[str(idv)] = true
	var active: bool = query != "" or status_filter != "all"
	for key: Variant in buildings.keys():
		var pid: String = str(key)
		var b: BuildingVisual = buildings[key] as BuildingVisual
		if b == null:
			continue
		var dim: bool = active and not matched.has(pid)
		b.set_dimmed(dim)
		label_layer.set_dimmed(pid, dim)
	var ids_typed: Array[String] = []
	for k: Variant in matched.keys():
		ids_typed.append(str(k))
	label_layer.set_matched_ids(ids_typed)
	# 若被选中的项目已不匹配当前筛选，保持详情但建筑变灰即可；选择环在 dim 下自动隐藏。


func _on_ui_filter_changed(status_filter: String, query: String, matched_ids: Array[String]) -> void:
	_apply_filter_visuals({"status": status_filter, "query": query, "matched_ids": matched_ids})


func _on_ui_search_submitted(query: String) -> void:
	if ui == null:
		return
	var ids: Array[String] = ui.get_matched_ids()
	if ids.is_empty():
		ui.show_toast("没有找到匹配“%s”的项目" % query, "info")
		return
	select_project(ids[0], true, false, true)


func _on_ui_project_selected(project_id: String) -> void:
	select_project(project_id, true, false, true)


func _on_ui_detail_closed() -> void:
	if _selected_id != "":
		var b: BuildingVisual = buildings.get(_selected_id) as BuildingVisual
		if b != null:
			b.set_selected(false)
	_selected_id = ""
	_restore_selection_visuals()


func _on_ui_preset_requested(preset_name: String) -> void:
	if camera_rig == null:
		return
	camera_rig.apply_preset(preset_name, false)


func _on_camera_projection_changed(is_ortho: bool) -> void:
	if city_builder != null:
		city_builder.set_district_sign_ortho(is_ortho)
	if label_layer == null:
		return
	if is_ortho:
		# 正交俯视时建筑名牌 fixed_size 会失真：临时隐藏，回到透视视角恢复。
		_plan_labels_auto_hidden = label_layer.labels_enabled and not _roam_active
		if _plan_labels_auto_hidden:
			label_layer.set_all_visible(false)
	elif _plan_labels_auto_hidden:
		_plan_labels_auto_hidden = false
		label_layer.set_all_visible(true)


func _on_ui_district_focus(district_id: String) -> void:
	_district_focus(district_id)


# ================================================================== project mutations

func _on_ui_status_change(project_id: String, new_status: String) -> void:
	if registry == null:
		return
	var model: ProjectModel = registry.get_project(project_id)
	if model == null or not model.set_status(new_status, true):
		return
	var err: int = registry.save_to_store(store)
	if err != OK:
		_show_toast("保存失败，状态未写入磁盘", "error")
		return
	_refresh_project_visuals(project_id)
	if ui != null:
		ui.refresh_after_data_change(project_id)
		_apply_filter_visuals(ui.get_filter_state())
		ui.show_toast("状态已切换为「%s」，已记录手动锁定并保存" % StatusMap.label(new_status), "success")


func _refresh_project_visuals(project_id: String) -> void:
	var b: BuildingVisual = buildings.get(project_id) as BuildingVisual
	var model: ProjectModel = registry.get_project(project_id)
	if b == null or model == null:
		return
	b.build(model)
	if label_layer != null:
		label_layer.build_for_buildings(buildings)
		label_layer.set_camera(camera_rig.camera)
		_restore_selection_visuals()
		_apply_filter_visuals(ui.get_filter_state() if ui != null else {})
	if vehicle_layer != null:
		vehicle_layer.set_dependencies(registry.dependency_edges(), buildings)


func _on_ui_progress_change(project_id: String, value: float) -> void:
	var model: ProjectModel = registry.get_project(project_id)
	if model == null:
		return
	if model.has_progress() and int(roundf(model.progress_value())) == int(roundf(value)):
		return
	model.set_progress(value, true)
	store.save_projects(registry.models)


func _on_ui_edit_save(project_id: String, summary_text: String, next_action_text: String) -> void:
	var model: ProjectModel = registry.get_project(project_id)
	if model == null:
		return
	model.set_summary(summary_text, true)
	model.set_next_action(next_action_text, true)
	var err: int = store.save_projects(registry.models)
	if err != OK:
		_show_toast("保存失败，简介未写入磁盘", "error")
		return
	if ui != null:
		ui.mark_detail_saved()
		ui.show_toast("简介与下一步行动已保存", "success")


func _on_ui_action_requested(project_id: String, capability: String) -> void:
	var model: ProjectModel = registry.get_project(project_id)
	if model == null or action_runner == null:
		return
	var res: Dictionary = action_runner.run_capability(model, capability)
	if bool(res.get("ok", false)):
		var text: String = ""
		match capability:
			"open_dir":
				text = "已打开目录" if not action_runner.dry_run else "已模拟打开目录（dry_run）"
			"launch_script":
				text = "已请求启动外部脚本" if not action_runner.dry_run else "已模拟一键启动（dry_run，不启动进程）"
			"open_godot":
				text = "已请求用 Godot 打开项目" if not action_runner.dry_run else "已模拟用 Godot 打开（dry_run）"
			"open_url":
				text = "已打开项目主页" if not action_runner.dry_run else "已模拟打开项目主页（dry_run）"
			_:
				text = "操作已完成"
		_show_toast(text, "success")
	else:
		_show_toast("操作未执行：%s" % str(res.get("error", "未知错误")), "error")


func _on_ui_related_project(project_id: String) -> void:
	select_project(project_id, true, false, true)


func _on_ui_add_card(project_id: String, prompt: String, content: String) -> void:
	if loci_mode == null:
		return
	var card: Dictionary = loci_mode.upsert_card_for_project(project_id, prompt, content)
	if card.is_empty():
		_show_toast("添加记忆卡片失败，请检查提示词是否为空", "error")
		return
	if ui != null:
		ui.refresh_after_data_change(_selected_id)
		ui.show_toast("已添加记忆桩点，可在记忆漫游中复习", "success")


func _on_ui_delete_card(project_id: String, card_id: String) -> void:
	if loci_mode == null:
		return
	var removed: int = loci_mode.delete_cards_by_id(card_id)
	if removed > 0:
		if ui != null:
			ui.refresh_after_data_change(_selected_id)
			ui.show_toast("已删除记忆卡片", "success")


func _on_ui_discovery_place(item: Dictionary, district_id: String) -> void:
	if registry == null:
		return
	var res: Dictionary = registry.create_from_discovery(item, district_id)
	if not bool(res.get("ok", false)):
		var err_text: String = str(res.get("error", "unknown"))
		if err_text == "already_bound":
			_show_toast("该目录已经绑定到现有建筑，无需重复安置", "warning")
			_remove_discovery_item(item)
		else:
			_show_toast("安置失败：%s" % err_text, "error")
		return
	var model: ProjectModel = res.get("model") as ProjectModel
	var save_err: int = store.save_projects(registry.models)
	if save_err != OK:
		_show_toast("新建筑已创建但保存失败，请检查磁盘", "error")
	_remove_discovery_item(item)
	_add_building_node(model)
	if label_layer != null:
		label_layer.build_for_buildings(buildings)
		label_layer.set_camera(camera_rig.camera)
		_restore_selection_visuals()
	if vehicle_layer != null:
		vehicle_layer.set_dependencies(registry.dependency_edges(), buildings)
	if ui != null:
		ui.refresh_after_data_change(_selected_id)
		_apply_filter_visuals(ui.get_filter_state())
		ui.show_toast("已把「%s」安置到%s (%d,%d)，未覆盖任何已有建筑" % [model.name, CityConfig.district_name(model.district_id), model.grid_pos[0], model.grid_pos[1]], "success")


func _remove_discovery_item(item: Dictionary) -> void:
	var path_key: String = str(item.get("path", ""))
	var kept: Array[Dictionary] = []
	for d: Dictionary in ui.get_discoveries():
		if str(d.get("path", "")) != path_key:
			kept.append(d)
	store.save_discoveries(kept)
	ui.set_discoveries(kept)


func _on_ui_discovery_ignore(item: Dictionary) -> void:
	var path_str: String = str(item.get("path", ""))
	if path_str == "":
		return
	_load_sources_config()
	var doc: Dictionary = sources_doc.duplicate(true)
	var local: Dictionary = (doc.get("local_dir", {}) as Dictionary).duplicate(true)
	var ignored: Array = local.get("ignored", []) as Array
	var exists: bool = false
	for ig: Variant in ignored:
		if str(ig) == path_str:
			exists = true
			break
	if not exists:
		ignored.append(path_str)
	local["ignored"] = ignored
	doc["local_dir"] = local
	sources_doc = doc
	store.save_sources(doc)
	_remove_discovery_item(item)
	if ui != null:
		ui.show_toast("已忽略「%s」，不再出现在新发现" % str(item.get("name", "")), "info")


func _on_ui_create_project(params: Dictionary) -> void:
	if registry == null:
		return
	var res: Dictionary = registry.create_project(params)
	if not bool(res.get("ok", false)):
		var err_text: String = str(res.get("error", "unknown"))
		if err_text == "path_already_bound":
			err_text = "这个本地路径已绑定到其他项目，请换一个路径或留空"
		_show_toast("创建失败：%s" % err_text, "error")
		return
	var model: ProjectModel = res.get("model") as ProjectModel
	var save_err: int = store.save_projects(registry.models)
	if save_err != OK:
		_show_toast("项目已创建但保存失败，请检查磁盘", "error")
	_add_building_node(model)
	if label_layer != null:
		label_layer.build_for_buildings(buildings)
		label_layer.set_camera(camera_rig.camera)
	if vehicle_layer != null:
		vehicle_layer.set_dependencies(registry.dependency_edges(), buildings)
	if ui != null:
		ui.close_new_project_dialog()
		if ui.get_status_filter() != "all" or ui.get_query() != "":
			ui.reset_filters()
		ui.refresh_after_data_change(model.id)
		select_project(model.id, true, false, true)
		ui.show_toast("已创建「%s」，落在%s (%d,%d)" % [model.name, CityConfig.district_name(model.district_id), model.grid_pos[0], model.grid_pos[1]], "success")


# ================================================================== sync request

func _on_ui_sync_requested() -> void:
	if Platform.is_web():
		if ui != null:
			ui.show_toast("网页版为独立演示模式，不支持桌面 Orca 同步", "info")
		return
	if _sync_running:
		if ui != null:
			ui.show_toast("同步正在进行中，请稍候…", "info")
		return
	if ui != null:
		ui.set_sync_busy(true)
	_run_local_scan(true)
	if AppState.dry_run:
		if ui != null:
			ui.set_sync_busy(false)
		return
	var started: bool = _start_orca_sync(true, false)
	if not started:
		if ui != null:
			ui.set_sync_busy(false)
			ui.show_toast("本地数据已刷新；Orca 同步未启用", "info")


# ================================================================== modal / roam handlers

func _on_modal_state_changed(is_open: bool) -> void:
	if camera_rig != null:
		camera_rig.set_input_enabled(not is_open and not _roam_active)


func _on_ui_toast(text: String, kind: String) -> void:
	if ui != null:
		ui.show_toast(text, kind)


func _show_toast(text: String, kind: String = "info") -> void:
	if ui != null:
		ui.show_toast(text, kind)


func _on_loci_toast(text: String, kind: String) -> void:
	_show_toast(text, kind)


func _on_roam_started() -> void:
	_roam_active = true
	if ui != null:
		ui.set_roam_active(true)
	if label_layer != null:
		label_layer.set_selected("")
	if camera_rig != null:
		camera_rig.set_input_enabled(false)
	# 清除旧选中环，避免漫游时抢戏；退出时恢复。
	for key: Variant in buildings.keys():
		var b: BuildingVisual = buildings[key] as BuildingVisual
		if b != null:
			b.set_selected(false)


func _on_roam_finished() -> void:
	_roam_active = false
	_selected_id = ""
	if registry != null and _pre_roam_selected != "" and registry.contains(_pre_roam_selected):
		_selected_id = _pre_roam_selected
	if ui != null:
		ui.set_roam_active(false)
		ui.refresh_after_data_change(_selected_id)
	if label_layer != null:
		label_layer.clear_focus_only()
		label_layer.set_all_visible(true)
	if camera_rig != null:
		camera_rig.set_input_enabled(true)
	_restore_selection_visuals()
	if ui != null:
		_apply_filter_visuals(ui.get_filter_state())


func _on_card_rated(_project_id: String, _rating: String, _next_review: String) -> void:
	if ui != null:
		ui.refresh_stats_only()
