class_name LociMode
extends Node

## 记忆宫殿漫游（Method of Loci）：
## R 进入，镜头沿固定主街路线依次飞往有记忆卡的地标/建筑；隐藏其他建筑名牌防剧透；
## 底部卡片先显示提示词，翻面显示内容；三档评级「记得 / 模糊 / 忘了」写回 data/loci.json，
## 并按 7 / 3 / 1 天简化规则计算下次复习日期。Esc 退出回市长视角。

signal toast_requested(text: String, kind: String)
signal roam_started
signal roam_finished
signal card_changed
signal card_rated(project_id: String, rating: String, next_review: String)

const RATING_INTERVALS: Dictionary = {"remember": 7, "fuzzy": 3, "forgot": 1}
const RATING_LABELS: Dictionary = {"remember": "记得", "fuzzy": "模糊", "forgot": "忘了"}
const CATEGORY_ORDER: Dictionary = {"civic": 0, "games": 1, "tools": 2, "study": 3, "content": 4}

var store: CityStore = null
var registry: Registry = null
var camera: CameraRig = null
var buildings: Dictionary = {}
var label_layer: LabelLayer = null

var cards: Array[Dictionary] = []
var route: Array[Dictionary] = []
var active: bool = false
var current_index: int = 0
var flipped: bool = false
var rated_current: bool = false

var _card_layer: CanvasLayer = null
var _overlay: Control = null
var _card_panel: PanelContainer = null
var _progress_label: Label = null
var _project_label: Label = null
var _project_pill: PanelContainer = null
var _note_pill: PanelContainer = null
var _note_label: Label = null
var _prompt_label: Label = null
var _content_label: Label = null
var _flip_button: Button = null
var _prev_button: Button = null
var _next_button: Button = null
var _remember_button: Button = null
var _fuzzy_button: Button = null
var _forgot_button: Button = null
var _exit_button: Button = null
var _pending_pose: Dictionary = {}
var _pending_delay: float = 0.0
var _ui_built: bool = false


func setup(p_store: CityStore, p_registry: Registry, p_camera: CameraRig, p_buildings: Dictionary, p_label_layer: LabelLayer) -> void:
	store = p_store
	registry = p_registry
	camera = p_camera
	buildings = p_buildings
	label_layer = p_label_layer
	_ensure_ui()
	reload_cards()


func _ready() -> void:
	_ensure_ui()
	set_process(true)


func _ensure_ui() -> void:
	if _ui_built:
		return
	_ui_built = true
	_card_layer = CanvasLayer.new()
	_card_layer.name = "LociCardLayer"
	_card_layer.layer = 30
	add_child(_card_layer)
	_overlay = Control.new()
	_overlay.name = "LociOverlay"
	_overlay.theme = UiStyle.build_theme()
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.visible = false
	_card_layer.add_child(_overlay)

	_card_panel = PanelContainer.new()
	_card_panel.name = "LociCard"
	_card_panel.add_theme_stylebox_override("panel", UiStyle.panel_box(Color("#FFFDF9"), 22, Color("#E5DCCD"), 1, 18, true))
	_card_panel.anchor_left = 0.5
	_card_panel.anchor_right = 0.5
	_card_panel.anchor_top = 1.0
	_card_panel.anchor_bottom = 1.0
	_card_panel.offset_left = -446.0
	_card_panel.offset_right = 446.0
	_card_panel.offset_top = -300.0
	_card_panel.offset_bottom = -22.0
	_card_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_overlay.add_child(_card_panel)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 9)
	_card_panel.add_child(vbox)

	# 顶行：模式标识 + 进度 + 项目 + 备注 + 退出
	var header: HBoxContainer = HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	vbox.add_child(header)
	var mode_pill: PanelContainer = UiStyle.make_pill("记忆漫游", Color("#1D6F5D"), Color("#DFF2EB"), 12)
	header.add_child(mode_pill)
	_progress_label = UiStyle.make_label("第 1 / 1 站", 13, UiStyle.TEXT_SUB, "medium")
	header.add_child(_progress_label)
	_project_pill = UiStyle.make_pill("项目", Color("#2F67B2"), Color("#E4EEFB"), 13)
	_project_label = _project_pill.get_child(0) as Label
	header.add_child(_project_pill)
	_note_pill = UiStyle.make_pill("", Color("#8C651E"), Color("#FBF1D8"), 12)
	_note_label = _note_pill.get_child(0) as Label
	_note_pill.visible = false
	header.add_child(_note_pill)
	var spacer: Control = Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.add_child(spacer)
	_exit_button = UiStyle.make_button("退出漫游 (Esc)", "ghost", 13)
	_exit_button.name = "LociExitButton"
	_exit_button.pressed.connect(_on_exit_pressed)
	header.add_child(_exit_button)

	# 提示词标题
	_prompt_label = UiStyle.make_label("", 25, UiStyle.TEXT_MAIN, "bold")
	_prompt_label.name = "LociPromptLabel"
	_prompt_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(_prompt_label)

	# 翻面内容区
	var content_box: PanelContainer = PanelContainer.new()
	content_box.name = "LociContentBox"
	content_box.add_theme_stylebox_override("panel", UiStyle.panel_box(Color("#F8F4EC"), 14, Color("#ECE4D8"), 1, 12, false))
	content_box.custom_minimum_size = Vector2(0.0, 80.0)
	vbox.add_child(content_box)
	_content_label = UiStyle.make_wrapped_label("", 15, UiStyle.TEXT_SUB, "regular")
	_content_label.name = "LociContentLabel"
	_content_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_content_label.custom_minimum_size = Vector2(0.0, 54.0)
	content_box.add_child(_content_label)

	# 底部操作行
	var bottom: HBoxContainer = HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 8)
	vbox.add_child(bottom)
	_flip_button = UiStyle.make_button("翻面看内容（空格）", "primary", 14, 154)
	_flip_button.name = "LociFlipButton"
	_flip_button.pressed.connect(_on_flip_pressed)
	bottom.add_child(_flip_button)
	_prev_button = UiStyle.make_button("← 上一站", "soft", 13, 84)
	_prev_button.name = "LociPrevButton"
	_prev_button.pressed.connect(_on_prev_pressed)
	bottom.add_child(_prev_button)
	_next_button = UiStyle.make_button("下一站 →", "soft", 13, 88)
	_next_button.name = "LociNextButton"
	_next_button.pressed.connect(_on_next_pressed)
	bottom.add_child(_next_button)
	var spacer2: Control = Control.new()
	spacer2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer2.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom.add_child(spacer2)
	# 评级按钮单独成组：浅底圆角托盘 + 更强绿/金/红区分，与左侧翻面/上下站导航拉开层级。
	var rating_group: PanelContainer = PanelContainer.new()
	rating_group.name = "LociRatingGroup"
	rating_group.add_theme_stylebox_override("panel", UiStyle.flat_box(Color("#F5F1E9"), 15, 5, 5, Color("#E7DED0"), 1))
	var rating_row: HBoxContainer = HBoxContainer.new()
	rating_row.add_theme_constant_override("separation", 6)
	rating_group.add_child(rating_row)
	bottom.add_child(rating_group)
	_remember_button = UiStyle.make_button("记得 · 7 天", "remember", 14, 118)
	_remember_button.name = "RatingRememberButton"
	_remember_button.pressed.connect(func() -> void: rate_current("remember"))
	rating_row.add_child(_remember_button)
	_fuzzy_button = UiStyle.make_button("模糊 · 3 天", "fuzzy", 14, 118)
	_fuzzy_button.name = "RatingFuzzyButton"
	_fuzzy_button.pressed.connect(func() -> void: rate_current("fuzzy"))
	rating_row.add_child(_fuzzy_button)
	_forgot_button = UiStyle.make_button("忘了 · 1 天", "forgot", 14, 118)
	_forgot_button.name = "RatingForgotButton"
	_forgot_button.pressed.connect(func() -> void: rate_current("forgot"))
	rating_row.add_child(_forgot_button)


# ------------------------------------------------------------------ data / route

func reload_cards() -> void:
	cards = []
	if store == null:
		route.clear()
		return
	var loaded: Dictionary = store.load_loci()
	var raw_cards: Variant = loaded.get("cards", [])
	if raw_cards is Array:
		for raw: Variant in (raw_cards as Array):
			if raw is Dictionary:
				cards.append(raw as Dictionary)
	_build_route()


func _build_route() -> void:
	route.clear()
	if label_layer == null:
		return
	for i: int in range(cards.size()):
		var card: Dictionary = cards[i]
		var pid: String = str(card.get("project_id", ""))
		var building: BuildingVisual = buildings.get(pid) as BuildingVisual
		if building == null or building.model == null:
			continue
		var district: String = building.model.district_id
		var cat: int = int(CATEGORY_ORDER.get(district, 9))
		var pos: Vector3 = building.position
		var dist: float = Vector2(pos.x, pos.z).length()
		route.append({
			"card_index": i,
			"project_id": pid,
			"cat": cat,
			"order": i,
			"center_dist": dist,
		})
	route.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var ca: int = int(a.get("cat", 9))
		var cb: int = int(b.get("cat", 9))
		if ca != cb:
			return ca < cb
		var oa: int = int(a.get("order", 0))
		var ob: int = int(b.get("order", 0))
		return oa < ob
	)


func route_length() -> int:
	return route.size()


func get_route_cards() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for entry: Dictionary in route:
		var ci: int = int(entry.get("card_index", 0))
		if ci >= 0 and ci < cards.size():
			out.append(cards[ci])
	return out


func get_current_route_entry() -> Dictionary:
	if current_index >= 0 and current_index < route.size():
		return route[current_index]
	return {}


func get_current_card() -> Dictionary:
	var entry: Dictionary = get_current_route_entry()
	if entry.is_empty():
		return {}
	var ci: int = int(entry.get("card_index", 0))
	if ci >= 0 and ci < cards.size():
		return cards[ci]
	return {}


func get_current_project() -> ProjectModel:
	var pid: String = current_project_id()
	if registry == null or pid == "":
		return null
	return registry.get_project(pid)


func current_project_id() -> String:
	var entry: Dictionary = get_current_route_entry()
	return str(entry.get("project_id", ""))


# ------------------------------------------------------------------ roam flow

func start_roam(instant: bool = false, start_index: int = 0) -> bool:
	_ensure_ui()
	if store == null or camera == null or label_layer == null:
		return false
	reload_cards()
	if route.is_empty():
		toast_requested.emit("还没有可漫游的记忆卡片，先在右侧详情里添加一张吧", "info")
		return false
	active = true
	camera.set_input_enabled(false)
	_overlay.visible = true
	roam_started.emit()
	go_to_index(start_index, instant)
	return true


func exit_roam() -> void:
	if not active:
		return
	active = false
	_pending_pose = {}
	_pending_delay = 0.0
	if _overlay != null:
		_overlay.visible = false
	if label_layer != null:
		label_layer.clear_focus_only()
		label_layer.set_all_visible(true)
	if camera != null:
		camera.set_input_enabled(true)
		camera.apply_preset("overview", false)
	roam_finished.emit()


func go_to_index(index: int, instant: bool = false) -> void:
	if route.is_empty():
		return
	current_index = clampi(index, 0, route.size() - 1)
	flipped = false
	rated_current = false
	_pending_pose = {}
	_pending_delay = 0.0
	var entry: Dictionary = route[current_index] as Dictionary
	var pid: String = str(entry.get("project_id", ""))
	if label_layer != null:
		label_layer.set_focus_only(pid)
	_update_card_ui()
	var building: BuildingVisual = buildings.get(pid) as BuildingVisual
	if building == null or camera == null:
		return
	var pose: Dictionary = _roam_pose_for(building)
	var focus_pt: Vector3 = pose.get("focus") as Vector3
	var yaw: float = float(pose.get("yaw", 22.0))
	var pitch: float = float(pose.get("pitch", 36.0))
	var dist: float = float(pose.get("dist", 30.0))
	if instant:
		camera.set_roam_pose(focus_pt, yaw, pitch, dist, true)
	else:
		# 先抬升到主街中段上空，再滑入目标建筑，形成沿主街巡游的过渡。
		var state: Dictionary = camera.get_view_state()
		var cur_focus: Vector3 = state.get("focus", Vector3.ZERO) as Vector3
		var mid: Vector3 = (cur_focus + focus_pt) * 0.5
		mid.y = 4.2
		var transit_pitch: float = clampf(maxf(pitch + 8.0, 38.0), 20.0, 70.0)
		camera.set_roam_pose(mid, yaw, transit_pitch, 76.0, false)
		_pending_pose = {"focus": focus_pt, "yaw": yaw, "pitch": pitch, "dist": dist}
		_pending_delay = 0.85
	card_changed.emit()


func next_stop() -> void:
	if not active or route.is_empty():
		return
	if current_index + 1 < route.size():
		go_to_index(current_index + 1, false)
	else:
		toast_requested.emit("已经巡游完最后一个记忆桩点，按 Esc 回到市长视角", "info")


func prev_stop() -> void:
	if not active or route.is_empty():
		return
	if current_index > 0:
		go_to_index(current_index - 1, false)


func set_card_flipped(value: bool) -> void:
	if not active:
		return
	flipped = value
	_update_card_ui()


func toggle_card() -> void:
	if not active:
		return
	flipped = not flipped
	_update_card_ui()
	card_changed.emit()


func rate_current(rating_key: String) -> bool:
	if not active or not flipped or store == null:
		return false
	if not RATING_INTERVALS.has(rating_key):
		return false
	var entry: Dictionary = get_current_route_entry()
	if entry.is_empty():
		return false
	var card_index: int = int(entry.get("card_index", -1))
	if card_index < 0 or card_index >= cards.size():
		return false
	var card: Dictionary = cards[card_index]
	var interval: int = int(RATING_INTERVALS[rating_key])
	var next_date: String = next_review_date(interval)
	var review: Dictionary = card.get("review", {}) as Dictionary
	review["interval_days"] = interval
	review["next_review"] = next_date
	review["review_count"] = int(review.get("review_count", 0)) + 1
	review["last_rating"] = rating_key
	review["last_reviewed_at"] = Time.get_date_string_from_system()
	card["review"] = review
	cards[card_index] = card
	rated_current = true
	var err: int = store.save_loci(cards)
	var pid: String = str(card.get("project_id", ""))
	if err != OK:
		toast_requested.emit("复习记录保存失败（错误 %d）" % err, "error")
		return false
	toast_requested.emit("已保存复习记录：%s · %d 天后复习" % [str(RATING_LABELS[rating_key]), interval], "success")
	card_rated.emit(pid, rating_key, next_date)
	_update_card_ui()
	return true


static func next_review_date(interval_days: int, base_unix: int = -1) -> String:
	var base: int = base_unix
	if base < 0:
		base = int(Time.get_unix_time_from_system())
	var future: int = base + interval_days * 86400
	return Time.get_date_string_from_unix_time(future)


func upsert_card_for_project(project_id: String, prompt: String, content: String, note: String = "手动添加的记忆卡片") -> Dictionary:
	if store == null or project_id == "" or prompt.strip_edges() == "":
		return {}
	var card: Dictionary = {
		"id": "loc_%s" % Time.get_ticks_usec(),
		"project_id": project_id,
		"prompt": prompt.strip_edges(),
		"content": content.strip_edges(),
		"note": note,
		"created_at": Time.get_date_string_from_system(),
		"review": {
			"next_review": Time.get_date_string_from_system(),
			"interval_days": 1,
			"review_count": 0,
			"last_rating": "",
		},
	}
	cards.append(card)
	var err: int = store.save_loci(cards)
	if err != OK:
		return {}
	reload_cards()
	return card


func delete_cards_by_id(card_id: String) -> int:
	var new_cards: Array[Dictionary] = []
	var removed: int = 0
	for c: Dictionary in cards:
		if str(c.get("id", "")) == card_id:
			removed += 1
		else:
			new_cards.append(c)
	if removed == 0 or store == null:
		return 0
	cards = new_cards
	store.save_loci(cards)
	reload_cards()
	return removed


func cards_for_project(project_id: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for c: Dictionary in cards:
		if str(c.get("project_id", "")) == project_id:
			out.append(c)
	return out


func due_card_count(today: String = "") -> int:
	var day: String = today
	if day == "":
		day = Time.get_date_string_from_system()
	var n: int = 0
	for c: Dictionary in cards:
		var review: Dictionary = c.get("review", {}) as Dictionary
		var next_day: String = str(review.get("next_review", ""))
		if next_day == "" or next_day <= day:
			n += 1
	return n


# ------------------------------------------------------------------ pose helpers

func _roam_pose_for(building: BuildingVisual) -> Dictionary:
	var model: ProjectModel = building.model
	var grid: Vector2i = CityConfig.world_to_grid(building.position)
	var yaw: float = 22.0
	if grid.x < 19:
		yaw = 24.0
	elif grid.x > 21:
		yaw = -24.0
	var focus_y: float = 2.0
	var dist: float = 29.0
	var pitch: float = 36.0
	if model != null and model.kind == "landmark":
		yaw = 20.0
		match building.model.visual_variant():
			"clock_tower":
				focus_y = 4.15
				dist = 40.0
				pitch = 31.0
			"city_hall":
				focus_y = 2.7
				dist = 42.0
				pitch = 33.0
			"library":
				focus_y = 2.9
				dist = 40.0
				pitch = 33.0
			_:
				focus_y = 2.8
				dist = 40.0
				pitch = 34.0
	else:
		var form: String = str(building.style.get("form", ""))
		if form == "clock_tower":
			focus_y = 4.15
			dist = 40.0
			pitch = 31.0
		elif form == "city_hall":
			focus_y = 2.7
			dist = 42.0
			pitch = 33.0
		elif form == "library":
			focus_y = 2.9
			dist = 40.0
			pitch = 33.0
		elif form == "pagoda":
			focus_y = 2.0
			dist = 30.0
			pitch = 35.0
		else:
			focus_y = 2.0
			dist = 29.0
			pitch = 36.0
	var focus_pt: Vector3 = building.position + Vector3(0.0, focus_y, 0.0)
	return {"focus": focus_pt, "yaw": yaw, "pitch": pitch, "dist": dist}


# ------------------------------------------------------------------ input

func _unhandled_input(event: InputEvent) -> void:
	if not active:
		return
	if event is InputEventKey:
		var ke: InputEventKey = event as InputEventKey
		if not ke.pressed or ke.echo:
			return
		match ke.keycode:
			KEY_SPACE:
				toggle_card()
				get_viewport().set_input_as_handled()
			KEY_ESCAPE:
				exit_roam()
				get_viewport().set_input_as_handled()
			KEY_RIGHT:
				next_stop()
				get_viewport().set_input_as_handled()
			KEY_LEFT:
				prev_stop()
				get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if not active:
		return
	if _pending_delay > 0.0 and not _pending_pose.is_empty():
		_pending_delay -= delta
		if _pending_delay <= 0.0:
			var pose: Dictionary = _pending_pose
			_pending_pose = {}
			if camera != null:
				camera.set_roam_pose(
					pose.get("focus") as Vector3,
					float(pose.get("yaw", 22.0)),
					float(pose.get("pitch", 36.0)),
					float(pose.get("dist", 30.0)),
					false
				)


# ------------------------------------------------------------------ UI handlers

func _on_flip_pressed() -> void:
	toggle_card()


func _on_prev_pressed() -> void:
	prev_stop()


func _on_next_pressed() -> void:
	next_stop()


func _on_exit_pressed() -> void:
	exit_roam()


func _update_card_ui() -> void:
	if not _ui_built or _card_panel == null:
		return
	var entry: Dictionary = get_current_route_entry()
	if entry.is_empty():
		_content_label.text = "当前没有可用的记忆卡片"
		return
	var card: Dictionary = get_current_card()
	var project: ProjectModel = get_current_project()
	_progress_label.text = "第 %d / %d 站" % [current_index + 1, route.size()]
	var project_text: String = "未知项目"
	if project != null:
		project_text = "%s · %s" % [project.display_short_name(8), CityConfig.district_name(project.district_id)]
	_project_label.text = project_text
	var note: String = str(card.get("note", ""))
	_note_pill.visible = note.strip_edges() != ""
	if _note_pill.visible:
		_note_label.text = note.strip_edges()
	_prompt_label.text = str(card.get("prompt", "未命名记忆桩点"))
	var review: Dictionary = card.get("review", {}) as Dictionary
	if flipped:
		_content_label.text = str(card.get("content", "（这张卡片还没有背面内容）"))
		_content_label.add_theme_color_override("font_color", UiStyle.TEXT_MAIN)
		_flip_button.text = "看提示（空格）"
	else:
		_content_label.text = "正面：先在脑中回想一遍，再点「翻面看内容」或按空格核对答案。"
		_content_label.add_theme_color_override("font_color", UiStyle.TEXT_SUB)
		_flip_button.text = "翻面看内容（空格）"
	_remember_button.disabled = not flipped
	_fuzzy_button.disabled = not flipped
	_forgot_button.disabled = not flipped
	_prev_button.disabled = current_index <= 0
	_next_button.disabled = current_index >= route.size() - 1
	_remember_button.tooltip_text = "记得：%d 天后复习（当前已复习 %d 次）" % [int(RATING_INTERVALS["remember"]), int(review.get("review_count", 0))]
	_fuzzy_button.tooltip_text = "模糊：%d 天后复习" % int(RATING_INTERVALS["fuzzy"])
	_forgot_button.tooltip_text = "忘了：%d 天后复习" % int(RATING_INTERVALS["forgot"])


# ------------------------------------------------------------------ state inspection

func get_card_ui_state() -> Dictionary:
	return {
		"active": active,
		"visible": _overlay != null and _overlay.visible,
		"current_index": current_index,
		"route_size": route.size(),
		"flipped": flipped,
		"prompt_text": _prompt_label.text if _prompt_label != null else "",
		"content_text": _content_label.text if _content_label != null else "",
		"project_label": _project_label.text if _project_label != null else "",
		"flip_button_text": _flip_button.text if _flip_button != null else "",
		"rating_enabled": _remember_button != null and not _remember_button.disabled,
		"rating_buttons": [
			_remember_button.text if _remember_button != null else "",
			_fuzzy_button.text if _fuzzy_button != null else "",
			_forgot_button.text if _forgot_button != null else "",
		],
	}


func audit_layout() -> Array[String]:
	if _card_panel == null or _overlay == null or not _overlay.visible:
		return []
	var issues: Array[String] = UiStyle.audit_visible_controls(_card_panel, Vector2(1600.0, 900.0), ["LociCard"])
	if _card_panel.get_global_rect().position.y < 0.0 or _card_panel.get_global_rect().end.y > 901.0:
		issues.append("LOCI_CARD_OUTSIDE_VIEWPORT rect=" + str(_card_panel.get_global_rect()))
	return issues
