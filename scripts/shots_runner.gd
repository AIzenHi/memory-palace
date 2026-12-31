class_name ShotsRunner
extends Node

## 云机截图驱动（Vulkan SwiftShader，1600x900）：
##   Godot --path <proj> --rendering-driver vulkan --resolution 1600x900 -- --shots --shot-out=<目录> --data-dir=<临时目录>
## 使用独立临时 data-dir，预置 Orca 模拟同步与在线灵感模板 fixture；绝不污染工程根目录真实 data/。
## 固定相机机位与动画时间，等字体/布局/绘制稳定后逐张截图并校验平均亮度。

const ID_CITY_HALL: String = "prj_3f8a1c6d9b20"
const ID_CLOCK: String = "prj_9b2e5d7a1c40"
const ID_NEON: String = "prj_1d7c3e9a5b60"
const SHOT_NAMES: Dictionary = {
	1: "01_overview_city.png",
	2: "02_scenic_angle.png",
	3: "03_topdown_plan.png",
	4: "04_district_games.png",
	5: "05_selected_detail.png",
	6: "06_blocked_civic.png",
	7: "07_discovery_inbox.png",
	8: "08_new_project_dialog.png",
	9: "09_memory_roam.png",
	10: "10_search_filter.png",
}

var _out_dir: String = ""
var _captured: int = 0
var _failed: int = 0
var _main: Node = null
var _anim_time: float = 1.35
var _disc_fixture_items: Array[Dictionary] = []
var _t0_ms: int = 0


func run(main_node: Node, args: Dictionary) -> int:
	_main = main_node
	_t0_ms = Time.get_ticks_msec()
	Engine.max_fps = 60
	var data_dir: String = str(args.get("data_dir", "")).strip_edges()
	if data_dir == "":
		data_dir = OS.get_environment("TEMP").path_join("mp_shots_%d" % Time.get_ticks_msec())
	DirAccess.make_dir_recursive_absolute(data_dir)
	_clean_data_dir(data_dir)
	_out_dir = str(args.get("shot_out", "")).strip_edges()
	if _out_dir == "":
		_out_dir = ProjectSettings.globalize_path("res://reports/shots")
	DirAccess.make_dir_recursive_absolute(_out_dir)
	var shot_only: int = int(args.get("shot_only", -1))
	print("SHOTS BEGIN data_dir=%s out_dir=%s shot_only=%d" % [data_dir, _out_dir, shot_only])

	# 1) 数据引导与截图专用 fixtures
	var ok: bool = _main.bootstrap_data(data_dir, false)
	if not ok:
		printerr("SHOTS: bootstrap_data failed")
		return 1
	_apply_shot_fixtures()
	# 2) 组装真实场景与 UI（正式同一套代码）
	_main.build_scene()
	await get_tree().process_frame
	_main.ui.set_discoveries(_disc_fixture_items)
	print("SHOTS TIMING scene_built_ms=%d" % (Time.get_ticks_msec() - _t0_ms))
	# 3) 强制窗口渲染尺寸 1600x900
	var win: Window = get_window()
	win.borderless = true
	win.size = Vector2i(1600, 900)
	await get_tree().process_frame
	win.size = Vector2i(1600, 900)
	await get_tree().process_frame
	print("SHOTS WINDOW size=%s viewport=%s screen=%s" % [str(win.size), str(get_viewport().get_visible_rect().size), str(DisplayServer.screen_get_size())])
	var active_cam: Camera3D = get_viewport().get_camera_3d()
	print("SHOTS CAMERA active=%s rig_current=%s pos=%s" % [active_cam.name if active_cam != null else "null", str(_main.camera_rig.camera.current), str(active_cam.global_position) if active_cam != null else "null"])
	# 4) 固定车辆与建筑动画时间，避免截图帧间漂移
	_main.vehicle_layer.set_animations_paused(true)
	for key: Variant in _main.buildings.keys():
		var b: BuildingVisual = _main.buildings[key] as BuildingVisual
		if b != null:
			b.set_animation_paused(true)
			b.set_animation_time(_anim_time)
	# 5) 字体/布局预热
	for i: int in range(2):
		await get_tree().process_frame
	await get_tree().create_timer(0.2).timeout
	print("SHOTS TIMING warmup_done_ms=%d" % (Time.get_ticks_msec() - _t0_ms))

	var numbers: Array[int] = []
	if shot_only >= 1 and shot_only <= 10:
		numbers = [shot_only]
	else:
		numbers = [1, 2, 3, 4, 5, 6, 7, 8, 9, 10]
	for n: int in numbers:
		print("SHOT_START %02d %s" % [n, str(SHOT_NAMES.get(n, ""))])
		var captured_ok: bool = await _run_shot(n)
		print("SHOTS TIMING shot_%02d_done_ms=%d" % [n, Time.get_ticks_msec() - _t0_ms])
		if captured_ok:
			_captured += 1
		else:
			_failed += 1
	print("SHOTS SUMMARY: captured=%d failed=%d out_dir=%s" % [_captured, _failed, _out_dir])
	return 0 if _failed == 0 else 1


func _clean_data_dir(dir: String) -> void:
	for name: String in ["projects.json", "sources.json", "loci.json", "discoveries.json", "projects.json.tmp", "projects.json.bak", "sources.json.tmp", "sources.json.bak", "loci.json.tmp", "loci.json.bak", "discoveries.json.tmp", "discoveries.json.bak"]:
		var p: String = dir.path_join(name)
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)


func _apply_shot_fixtures() -> void:
	# Orca 模拟同步：让 Neon Dash / 市政厅 等详情页展示示例关联事项
	var mock_path: String = ProjectSettings.globalize_path("res://tests/fixtures/orca_mock.json")
	var mock_text: String = FileAccess.get_file_as_string(mock_path)
	var adapter: OrcaItemAdapter = OrcaItemAdapter.new()
	var rules: Array = _main._match_rules()
	var agg: Dictionary = adapter.sync_payload_text(mock_text, _main.registry, rules)
	print("SHOTS ORCA_FIXTURE matched=%d errors=%s" % [(agg.get("matched", []) as Array).size(), str(agg.get("errors", []))])
	_main.store.save_projects(_main.registry.models)
	# 新发现：4 个通用在线灵感模板（截图临时数据）
	var disc_path: String = ProjectSettings.globalize_path("res://seed_data/shot_discoveries.json")
	var disc_items: Array[Dictionary] = []
	if FileAccess.file_exists(disc_path):
		var parsed: Dictionary = CityStore.parse_json_text(FileAccess.get_file_as_string(disc_path))
		if bool(parsed.get("ok", false)):
			var doc: Dictionary = parsed.get("data") as Dictionary
			var raw: Variant = doc.get("items", [])
			if raw is Array:
				for it: Variant in (raw as Array):
					if it is Dictionary:
						disc_items.append(it as Dictionary)
	_main.store.save_discoveries(disc_items)
	_disc_fixture_items = disc_items


func _run_shot(n: int) -> bool:
	_reset_ui_state()
	var flavor: String = ""
	match n:
		1:
			flavor = "overview_city"
			_main.camera_rig.set_view(Vector3(-8.0, 2.0, 2.0), 0.0, 41.0, 126.0, false, 122.0, true)
		2:
			flavor = "scenic_angle"
			_main.ui.set_chrome_visible(false, true, false)
			_main.camera_rig.set_view(Vector3(0.0, 4.0, -2.0), 22.0, 18.0, 42.0, false, 122.0, true)
		3:
			flavor = "topdown_plan"
			_main.label_layer.set_all_visible(false)
			_main.camera_rig.set_view(Vector3(-22.0, 0.0, -2.3), 0.0, 89.5, 122.0, true, 122.0, true)
		4:
			flavor = "district_games"
			_main.camera_rig.set_view(Vector3(-35.5, 2.4, -29.5), 18.0, 34.0, 41.0, false, 122.0, true)
		5:
			flavor = "selected_detail"
			_main.select_project(ID_NEON, false, true, true)
			_main.camera_rig.set_view(Vector3(-37.6, 2.4, -22.8), 24.0, 36.0, 30.0, false, 122.0, true)
		6:
			flavor = "blocked_civic"
			_main.ui.set_status_filter("blocked_you")
			_main.select_project(ID_CITY_HALL, false, true, true)
			_main.camera_rig.set_view(Vector3(0.5, 2.8, -1.5), 14.0, 33.0, 43.0, false, 122.0, true)
		7:
			flavor = "discovery_inbox"
			_main.camera_rig.set_view(Vector3(-8.0, 2.0, 2.0), 0.0, 41.0, 126.0, false, 122.0, true)
			_main.ui.open_discovery_panel()
		8:
			flavor = "new_project_dialog"
			_main.camera_rig.set_view(Vector3(-8.0, 2.0, 2.0), 0.0, 41.0, 126.0, false, 122.0, true)
			_main.ui.open_new_project_dialog()
			_main.ui.debug_fill_new_project_form(
				"旅行手账", "content", "active", "content",
				"把每段旅程做成可以翻阅的手账卡片，串联照片、路线与心情。", "", ""
			)
		9:
			flavor = "memory_roam"
			_main.ui.set_chrome_visible(true, true, true)
			var started: bool = _main.loci_mode.start_roam(true, 3)
			if not started:
				printerr("SHOTS: memory roam start failed")
			_main.loci_mode.toggle_card()
			# 记忆漫游底部卡片展示教案；建筑位于卡片上方
			print("SHOTS ROAM current=%s flipped=%s" % [_main.loci_mode.current_project_id(), str(_main.loci_mode.flipped)])
		10:
			flavor = "search_filter"
			_main.ui.set_search_query("灵感")
			_main.camera_rig.set_view(Vector3(18.0, 2.2, 29.0), 18.0, 35.0, 42.0, false, 122.0, true)
		_:
			return false
	# 固定动画时间、取消所有 Toast
	_main.ui.clear_toasts()
	for key: Variant in _main.buildings.keys():
		var b: BuildingVisual = _main.buildings[key] as BuildingVisual
		if b != null:
			b.set_animation_time(_anim_time)
	var path: String = _out_dir.path_join(str(SHOT_NAMES.get(n, "shot_%02d.png" % n)))
	var ok: bool = await _capture(path, n, flavor)
	return ok


func _reset_ui_state() -> void:
	if _main == null:
		return
	if _main.loci_mode != null and _main.loci_mode.active:
		_main.loci_mode.exit_roam()
	if _main.ui != null:
		_main.ui.close_modal_silent()
		_main.ui.set_roam_active(false)
		_main.ui.set_chrome_visible(true, true, true)
		_main.ui.reset_filters()
		_main.ui.close_modal()
		_main.ui.clear_toasts()
	_main.deselect_project()
	_main.camera_rig.set_input_enabled(true)
	_main.label_layer.clear_focus_only()
	_main.label_layer.clear_dimmed()
	_main.label_layer.set_all_visible(true)


func _capture(path: String, number: int, flavor: String) -> bool:
	# 等布局、字体和至少 4 帧绘制稳定，再在 frame_post_draw 后抓取，避免半加载/黑屏。
	for i: int in range(2):
		await get_tree().process_frame
	await get_tree().create_timer(0.1).timeout
	await RenderingServer.frame_post_draw
	var vp: Viewport = get_viewport()
	var img: Image = vp.get_texture().get_image()
	if img == null:
		printerr("SHOT_FAIL %02d no image" % number)
		return false
	var size: Vector2i = img.get_size()
	if size != Vector2i(1600, 900):
		print("SHOT_WARN %02d image size=%s (expected 1600x900); resizing output" % [number, str(size)])
		img.resize(1600, 900, Image.INTERPOLATE_LANCZOS)
	var save_err: int = img.save_png(path)
	if save_err != OK:
		printerr("SHOT_FAIL %02d save_png err=%d path=%s" % [number, save_err, path])
		return false
	var file_size: int = 0
	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
	if f != null:
		file_size = f.get_length()
		f.close()
	var stats: Dictionary = _image_stats(img)
	var mean: float = float(stats.get("mean", 0.0))
	var variance: float = float(stats.get("variance", 0.0))
	var distinct: int = int(stats.get("distinct", 0))
	var ok: bool = save_err == OK and file_size > 30000 and mean >= 0.12 and distinct >= 24
	if ok:
		print("SHOT_OK %02d %s flavor=%s bytes=%d size=%dx%d mean=%.3f variance=%.4f distinct=%d" % [number, path, flavor, file_size, 1600, 900, mean, variance, distinct])
	else:
		printerr("SHOT_FAIL %02d %s bytes=%d mean=%.3f variance=%.4f distinct=%d" % [number, path, file_size, mean, variance, distinct])
	return ok


func _image_stats(img: Image) -> Dictionary:
	var w: int = img.get_width()
	var h: int = img.get_height()
	var step_x: int = maxi(1, w / 40)
	var step_y: int = maxi(1, h / 24)
	var sum: float = 0.0
	var sum2: float = 0.0
	var n: int = 0
	var colors: Dictionary = {}
	for y: int in range(0, h, step_y):
		for x: int in range(0, w, step_x):
			var c: Color = img.get_pixel(x, y)
			var lum: float = 0.299 * c.r + 0.587 * c.g + 0.114 * c.b
			sum += lum
			sum2 += lum * lum
			n += 1
			colors[c.to_rgba32()] = true
	if n == 0:
		return {"mean": 0.0, "variance": 0.0, "distinct": 0}
	var mean: float = sum / float(n)
	var var_value: float = maxf(0.0, sum2 / float(n) - mean * mean)
	return {"mean": mean, "variance": var_value, "distinct": colors.size()}
