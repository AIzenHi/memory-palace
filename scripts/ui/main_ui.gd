class_name MainUI
extends Control

## 全部中文主界面：顶栏 + 左侧行政区/筛选/搜索/列表 + 右侧详情抽屉 +
## 新发现审批面板 + 新建项目对话框 + 底部图例与操作提示 + Toast。
## 所有数据修改通过信号交给 main.gd 执行并持久化，UI 只负责呈现与交互。

signal project_selected(project_id: String)
signal detail_closed
signal filter_changed(status_filter: String, query: String, matched_ids: Array[String])
signal search_submitted(query: String)
signal preset_requested(preset_name: String)
signal sync_requested
signal roam_toggle_requested
signal district_focus_requested(district_id: String)
signal status_change_requested(project_id: String, new_status: String)
signal progress_change_requested(project_id: String, value: float)
signal project_edit_save_requested(project_id: String, summary: String, next_action: String)
signal action_requested(project_id: String, capability: String)
signal related_project_requested(project_id: String)
signal loci_add_card_requested(project_id: String, prompt: String, content: String)
signal loci_delete_card_requested(project_id: String, card_id: String)
signal discovery_place_requested(item: Dictionary, district_id: String)
signal discovery_ignore_requested(item: Dictionary)
signal create_project_requested(params: Dictionary)
signal modal_state_changed(is_open: bool)
signal toast_requested(text: String, kind: String)

const CHIP_ORDER: Array[String] = ["all", "idea", "active", "waiting", "blocked_you", "done", "paused", "archived"]
const CAPABILITY_LABELS: Dictionary = {
	"open_dir": "打开文件夹",
	"launch_script": "一键启动",
	"open_godot": "Godot 打开",
	"open_url": "打开项目主页",
}
const CAPABILITY_ORDER: Array[String] = ["open_dir", "launch_script", "open_godot", "open_url"]
const DISCOVERY_DISTRICT_KEYS: Array[String] = ["games", "tools", "study", "content"]
const STATUS_ORDER: Array[String] = ["idea", "active", "waiting", "blocked_you", "done", "paused", "archived"]

var registry: Registry = null
var store: CityStore = null
var action_runner: ActionRunner = null
var loci: LociMode = null

var _built: bool = false
var _status_filter: String = "all"
var _query: String = ""
var _matched_ids: Array[String] = []
var _selected_id: String = ""
var _discoveries: Array[Dictionary] = []
var _last_toast_text: String = ""
var _suppress_filters: bool = false
var _updating_detail: bool = false
var _roam_active: bool = false

# 顶栏
var _top_bar: PanelContainer = null
var _stat_total_button: Button = null
var _stat_active_button: Button = null
var _stat_blocked_button: Button = null
var _stat_due_button: Button = null
var _preset_buttons: Dictionary = {}
var _roam_button: Button = null
var _sync_button: Button = null
var _new_project_button: Button = null
var _discovery_button: Button = null
var _top_title_box: Control = null

# 左侧
var _left_panel: PanelContainer = null
var _district_buttons: Dictionary = {}
var _district_counts: Dictionary = {}
var _chip_buttons: Dictionary = {}
var _chip_group: ButtonGroup = null
var _search_edit: LineEdit = null
var _list_header_label: Label = null
var _list_scroll: ScrollContainer = null
var _list_vbox: VBoxContainer = null
var _list_rows: Dictionary = {}
var _left_reset_button: Button = null

# 右侧详情
var _drawer: PanelContainer = null
var _detail_scroll: ScrollContainer = null
var _detail_vbox: VBoxContainer = null
var _summary_edit: TextEdit = null
var _next_edit: TextEdit = null
var _save_hint_label: Label = null
var _progress_value_label: Label = null
var _progress_slider: HSlider = null
var _status_option: OptionButton = null
var _detail_project_id: String = ""
var _detail_status_keys: Array[String] = []
var _card_prompt_edit: LineEdit = null
var _card_content_edit: LineEdit = null
var _card_add_form: VBoxContainer = null
var _card_add_toggle: Button = null
var _detail_orca_is_demo: bool = false

# 底部
var _legend_bar: PanelContainer = null

# Toast
var _toast_box: VBoxContainer = null

# 新发现
var _discovery_root: Control = null
var _discovery_panel: PanelContainer = null
var _discovery_list: VBoxContainer = null
var _discovery_subtitle: Label = null
var _discovery_scroll: ScrollContainer = null
var _discovery_close_button: Button = null

# 新建项目
var _new_project_root: Control = null
var _new_project_panel: PanelContainer = null
var _np_name_edit: LineEdit = null
var _np_kind_option: OptionButton = null
var _np_status_option: OptionButton = null
var _np_district_option: OptionButton = null
var _np_grid_edit: LineEdit = null
var _np_summary_edit: TextEdit = null
var _np_path_edit: LineEdit = null
var _np_error_label: Label = null
var _np_kind_keys: Array[String] = []
var _np_status_keys: Array[String] = []
var _np_district_keys: Array[String] = []


func _ready() -> void:
	_ensure_built()


func setup(p_registry: Registry, p_store: CityStore, p_runner: ActionRunner, p_loci: LociMode) -> void:
	registry = p_registry
	store = p_store
	action_runner = p_runner
	loci = p_loci
	_ensure_built()
	refresh_after_data_change("")


# ================================================================== build UI

func _ensure_built() -> void:
	if _built:
		return
	_built = true
	theme = UiStyle.build_theme()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_top_bar()
	_build_left_panel()
	_build_drawer()
	_build_legend()
	_build_toast_area()
	_build_discovery_panel()
	_build_new_project_dialog()


func _build_top_bar() -> void:
	_top_bar = PanelContainer.new()
	_top_bar.name = "TopBar"
	_top_bar.add_theme_stylebox_override("panel", UiStyle.panel_box(UiStyle.BG_PANEL, 20, UiStyle.BORDER, 1, 14, true))
	_top_bar.anchor_left = 0.0
	_top_bar.anchor_right = 1.0
	_top_bar.anchor_top = 0.0
	_top_bar.anchor_bottom = 0.0
	_top_bar.offset_left = 16.0
	_top_bar.offset_right = -16.0
	_top_bar.offset_top = 14.0
	_top_bar.offset_bottom = 86.0
	add_child(_top_bar)
	var hb: HBoxContainer = HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10)
	_top_bar.add_child(hb)

	# Logo
	var logo: PanelContainer = PanelContainer.new()
	logo.custom_minimum_size = Vector2(42.0, 42.0)
	logo.add_theme_stylebox_override("panel", UiStyle.flat_box(UiStyle.ACCENT, 12, 0, 0))
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var logo_lbl: Label = UiStyle.make_label("宫", 22, Color("#FFFFFF"), "bold")
	logo_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	logo_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	logo.add_child(logo_lbl)
	hb.add_child(logo)

	var title_box: VBoxContainer = VBoxContainer.new()
	title_box.add_theme_constant_override("separation", -2)
	title_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	title_box.name = "TopTitleBox"
	_top_title_box = title_box
	title_box.add_child(UiStyle.make_label("记忆宫殿", 23, UiStyle.TEXT_MAIN, "bold"))
	var subtitle: String = "在线演示版 · 数据保存在本浏览器" if Platform.is_web() else "项目城市沙盘 · 数据驱动"
	title_box.add_child(UiStyle.make_label(subtitle, 11, UiStyle.TEXT_SUB, "regular"))
	hb.add_child(title_box)

	hb.add_child(_make_vgap(6))

	_stat_total_button = _make_stat_button("总项目 0", UiStyle.BLUE, UiStyle.BLUE_SOFT, Color("#C4D8F1"))
	_stat_total_button.tooltip_text = "显示全部项目"
	_stat_total_button.pressed.connect(func() -> void: set_status_filter("all"))
	hb.add_child(_stat_total_button)
	_stat_active_button = _make_stat_button("推进中 0", UiStyle.ACCENT_DEEP, UiStyle.ACCENT_SOFT, Color("#A9D6C9"))
	_stat_active_button.tooltip_text = "只看推进中的项目"
	_stat_active_button.pressed.connect(func() -> void: set_status_filter("active"))
	hb.add_child(_stat_active_button)
	_stat_blocked_button = _make_stat_button("等你拍板 0", Color("#B33A18"), UiStyle.ORANGE_SOFT, Color("#F0B3A0"))
	_stat_blocked_button.tooltip_text = "只看等你拍板/试玩/复核的项目"
	_stat_blocked_button.pressed.connect(func() -> void: set_status_filter("blocked_you"))
	hb.add_child(_stat_blocked_button)
	_stat_due_button = _make_stat_button("待复习 0", Color("#8C651E"), UiStyle.GOLD_SOFT, Color("#E8CF8F"))
	_stat_due_button.tooltip_text = "进入记忆漫游，复习到期记忆卡片"
	_stat_due_button.pressed.connect(func() -> void: roam_toggle_requested.emit())
	hb.add_child(_stat_due_button)

	var spacer: Control = Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(spacer)

	var preset_defs: Array = [["overview", "总览 1"], ["plan", "规划俯视 2"], ["street", "街区 3"]]
	for pd: Variant in preset_defs:
		var arr: Array = pd as Array
		var key: String = str(arr[0])
		var label: String = str(arr[1])
		var pbtn: Button = UiStyle.make_button(label, "soft", 13)
		pbtn.name = "PresetButton_" + key
		pbtn.tooltip_text = "切换到%s视角" % label
		pbtn.pressed.connect(func() -> void: _on_preset_pressed(key))
		_preset_buttons[key] = pbtn
		hb.add_child(pbtn)
	hb.add_child(_make_vgap(2))

	_roam_button = UiStyle.make_button("记忆漫游 R", "blue", 13, 108)
	_roam_button.name = "RoamButton"
	_roam_button.tooltip_text = "沿主街路线漫游记忆桩点（快捷键 R）"
	_roam_button.pressed.connect(func() -> void: roam_toggle_requested.emit())
	hb.add_child(_roam_button)
	_sync_button = UiStyle.make_button("同步数据", "soft", 13, 86)
	_sync_button.name = "SyncButton"
	_sync_button.tooltip_text = "重新扫描本地目录并尝试只读同步 Orca 事项"
	_sync_button.pressed.connect(func() -> void: sync_requested.emit())
	_sync_button.visible = not Platform.is_web()
	hb.add_child(_sync_button)
	_new_project_button = UiStyle.make_button("新建项目", "primary", 13, 92)
	_new_project_button.name = "NewProjectButton"
	_new_project_button.pressed.connect(func() -> void: open_new_project_dialog())
	hb.add_child(_new_project_button)
	_discovery_button = UiStyle.make_button("新发现 (0)", "orange", 13, 106)
	_discovery_button.name = "DiscoveryButton"
	_discovery_button.tooltip_text = "查看可一键安置的在线灵感模板" if Platform.is_web() else "查看本地扫描到、尚未安置的真实项目目录"
	_discovery_button.pressed.connect(func() -> void: toggle_discovery_panel())
	hb.add_child(_discovery_button)


func _make_stat_button(text: String, fg: Color, bg: Color, border: Color) -> Button:
	var btn: Button = Button.new()
	btn.text = text
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.custom_minimum_size = Vector2(0.0, 36.0)
	btn.add_theme_font_override("font", FontBook.medium())
	btn.add_theme_font_size_override("font_size", 14)
	btn.add_theme_stylebox_override("normal", UiStyle._btn_box(bg, border, 17, 13, 6))
	btn.add_theme_stylebox_override("hover", UiStyle._btn_box(bg.lightened(0.05), border.darkened(0.05), 17, 13, 6))
	btn.add_theme_stylebox_override("pressed", UiStyle._btn_box(bg.darkened(0.04), border.darkened(0.15), 17, 13, 6))
	btn.add_theme_stylebox_override("focus", UiStyle._btn_box(Color(1, 1, 1, 0), border, 17, 13, 6))
	UiStyle._set_font_colors(btn, fg, fg, fg, UiStyle.TEXT_MUTED)
	return btn


func _make_vgap(width: float) -> Control:
	var gap: Control = Control.new()
	gap.custom_minimum_size = Vector2(width, 0.0)
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return gap


func _build_left_panel() -> void:
	_left_panel = PanelContainer.new()
	_left_panel.name = "LeftPanel"
	_left_panel.add_theme_stylebox_override("panel", UiStyle.panel_box(UiStyle.BG_PANEL, 20, UiStyle.BORDER, 1, 14, true))
	_left_panel.anchor_left = 0.0
	_left_panel.anchor_right = 0.0
	_left_panel.anchor_top = 0.0
	_left_panel.anchor_bottom = 1.0
	_left_panel.offset_left = 16.0
	_left_panel.offset_right = 322.0
	_left_panel.offset_top = 96.0
	_left_panel.offset_bottom = -62.0
	add_child(_left_panel)
	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	_left_panel.add_child(vb)

	# 行政区
	var dhead: HBoxContainer = HBoxContainer.new()
	vb.add_child(dhead)
	dhead.add_child(UiStyle.make_label("行政区", 15, UiStyle.TEXT_MAIN, "bold"))
	var dsp: Control = Control.new()
	dsp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dhead.add_child(dsp)
	dhead.add_child(UiStyle.make_label("点击飞抵", 11, UiStyle.TEXT_MUTED))
	for district_id: String in CityConfig.DISTRICT_ORDER:
		var dbtn: Button = Button.new()
		dbtn.focus_mode = Control.FOCUS_NONE
		dbtn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		dbtn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		dbtn.custom_minimum_size = Vector2(0.0, 32.0)
		dbtn.add_theme_font_override("font", FontBook.medium())
		dbtn.add_theme_font_size_override("font_size", 13)
		var soft: Color = CityConfig.district_soft(district_id)
		var deep: Color = CityConfig.district_deep(district_id)
		var normal: StyleBoxFlat = UiStyle.flat_box(soft, 10, 12, 5, Color(0, 0, 0, 0), 0)
		var hover: StyleBoxFlat = UiStyle.flat_box(soft.darkened(0.03), 10, 12, 5, CityConfig.district_accent(district_id), 1)
		var pressed_sb: StyleBoxFlat = UiStyle.flat_box(soft.darkened(0.06), 10, 12, 5, CityConfig.district_accent(district_id), 2)
		dbtn.add_theme_stylebox_override("normal", normal)
		dbtn.add_theme_stylebox_override("hover", hover)
		dbtn.add_theme_stylebox_override("pressed", pressed_sb)
		dbtn.add_theme_stylebox_override("focus", UiStyle.flat_box(Color(1, 1, 1, 0), 10, 12, 5, Color(0, 0, 0, 0), 0))
		UiStyle._set_font_colors(dbtn, deep, deep, deep, UiStyle.TEXT_MUTED)
		dbtn.pressed.connect(_on_district_pressed.bind(district_id))
		_district_buttons[district_id] = dbtn
		vb.add_child(dbtn)
		_district_counts[district_id] = 0

	vb.add_child(UiStyle.make_separator())

	# 状态筛选 chips
	var shead: HBoxContainer = HBoxContainer.new()
	vb.add_child(shead)
	shead.add_child(UiStyle.make_label("状态筛选", 14, UiStyle.TEXT_MAIN, "bold"))
	var ssp: Control = Control.new()
	ssp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ssp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shead.add_child(ssp)
	_left_reset_button = UiStyle.make_button("重置", "ghost", 12)
	_left_reset_button.name = "FilterResetButton"
	_left_reset_button.tooltip_text = "清空搜索与状态筛选"
	_left_reset_button.pressed.connect(func() -> void: reset_filters())
	shead.add_child(_left_reset_button)

	_chip_group = ButtonGroup.new()
	var grid: GridContainer = GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 5)
	vb.add_child(grid)
	for status_key: String in CHIP_ORDER:
		var chip: Button = UiStyle.make_button("全部" if status_key == "all" else StatusMap.label(status_key), "chip", 12)
		chip.name = "StatusChip_" + status_key
		chip.toggle_mode = true
		chip.button_group = _chip_group
		chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		chip.custom_minimum_size = Vector2(0.0, 29.0)
		chip.button_pressed = status_key == "all"
		chip.toggled.connect(_on_chip_toggled.bind(status_key))
		if status_key != "all":
			chip.add_theme_color_override("font_pressed_color", StatusMap.deep_color(status_key))
		_chip_buttons[status_key] = chip
		grid.add_child(chip)

	# 搜索
	_search_edit = LineEdit.new()
	_search_edit.name = "SearchEdit"
	_search_edit.placeholder_text = "搜索项目、标签、简介…" if Platform.is_web() else "搜索项目、标签、Orca 事项…"
	_search_edit.clear_button_enabled = true
	_search_edit.custom_minimum_size = Vector2(0.0, 38.0)
	_search_edit.tooltip_text = "输入即时过滤，回车飞往第一个匹配项"
	_search_edit.add_theme_font_override("font", FontBook.regular())
	_search_edit.add_theme_font_size_override("font_size", 14)
	_search_edit.text_changed.connect(_on_search_text_changed)
	_search_edit.text_submitted.connect(_on_search_submitted)
	vb.add_child(_search_edit)

	vb.add_child(UiStyle.make_separator())

	# 项目列表
	_list_header_label = UiStyle.make_label("全部项目 · 0", 13, UiStyle.TEXT_MAIN, "bold")
	vb.add_child(_list_header_label)
	_list_scroll = ScrollContainer.new()
	_list_scroll.name = "ProjectListScroll"
	_list_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_list_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_list_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# 可视高度精确等于 4 张完整卡片：4×46 + 3×5 = 199px，滚动时不会露出半行文字。
	_list_scroll.custom_minimum_size = Vector2(0.0, 199.0)
	_list_scroll.follow_focus = false
	vb.add_child(_list_scroll)
	_list_vbox = VBoxContainer.new()
	_list_vbox.name = "ProjectListRows"
	_list_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_vbox.add_theme_constant_override("separation", 5)
	_list_scroll.add_child(_list_vbox)


func _build_legend() -> void:
	_legend_bar = PanelContainer.new()
	_legend_bar.name = "LegendBar"
	var sb: StyleBoxFlat = UiStyle.flat_box(Color(1.0, 0.992, 0.973, 0.96), 18, 14, 5, UiStyle.BORDER, 1)
	_legend_bar.add_theme_stylebox_override("panel", sb)
	_legend_bar.anchor_left = 0.0
	_legend_bar.anchor_right = 1.0
	_legend_bar.anchor_top = 1.0
	_legend_bar.anchor_bottom = 1.0
	_legend_bar.offset_left = 16.0
	_legend_bar.offset_right = -16.0
	_legend_bar.offset_top = -52.0
	_legend_bar.offset_bottom = -14.0
	add_child(_legend_bar)
	var hb: HBoxContainer = HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10)
	_legend_bar.add_child(hb)
	hb.add_child(UiStyle.make_label("图例", 12, UiStyle.TEXT_MAIN, "bold"))
	for status_key: String in StatusMap.STATUS_ORDER:
		var item: HBoxContainer = HBoxContainer.new()
		item.add_theme_constant_override("separation", 4)
		item.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var dot: Panel = Panel.new()
		dot.custom_minimum_size = Vector2(9.0, 9.0)
		dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		dot.add_theme_stylebox_override("panel", UiStyle.flat_box(StatusMap.color(status_key), 5, 0, 0))
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		item.add_child(dot)
		item.add_child(UiStyle.make_label(StatusMap.label(status_key), 12, UiStyle.TEXT_SUB))
		hb.add_child(item)
	var sep: ColorRect = ColorRect.new()
	sep.color = UiStyle.BORDER
	sep.custom_minimum_size = Vector2(1.0, 16.0)
	sep.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(sep)
	var tip: Label = UiStyle.make_label("左键选择 · 双击聚焦 · 右键/中键旋转 · 滚轮缩放 · WASD 平移 · Q/E 旋转 · 1/2/3 机位 · R 记忆漫游", 11, UiStyle.TEXT_MUTED)
	tip.clip_text = true
	tip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(tip)


func _build_toast_area() -> void:
	_toast_box = VBoxContainer.new()
	_toast_box.name = "ToastBox"
	_toast_box.anchor_left = 0.5
	_toast_box.anchor_right = 0.5
	_toast_box.anchor_top = 0.0
	_toast_box.anchor_bottom = 0.0
	_toast_box.offset_left = -300.0
	_toast_box.offset_right = 300.0
	_toast_box.offset_top = 96.0
	_toast_box.offset_bottom = 300.0
	_toast_box.alignment = BoxContainer.ALIGNMENT_BEGIN
	_toast_box.add_theme_constant_override("separation", 6)
	_toast_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_toast_box)


# ================================================================== drawer shell

func _build_drawer() -> void:
	_drawer = PanelContainer.new()
	_drawer.name = "DetailDrawer"
	_drawer.add_theme_stylebox_override("panel", UiStyle.panel_box(UiStyle.BG_PANEL, 20, UiStyle.BORDER, 1, 12, true))
	_drawer.anchor_left = 1.0
	_drawer.anchor_right = 1.0
	_drawer.anchor_top = 0.0
	_drawer.anchor_bottom = 1.0
	_drawer.offset_left = -436.0
	_drawer.offset_right = -16.0
	_drawer.offset_top = 96.0
	_drawer.offset_bottom = -62.0
	_drawer.visible = false
	add_child(_drawer)
	_detail_scroll = ScrollContainer.new()
	_detail_scroll.name = "DetailScroll"
	_detail_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_detail_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_detail_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_detail_scroll.follow_focus = false
	_drawer.add_child(_detail_scroll)
	_detail_vbox = VBoxContainer.new()
	_detail_vbox.name = "DetailContent"
	_detail_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail_vbox.add_theme_constant_override("separation", 3)
	_detail_scroll.add_child(_detail_vbox)


func _build_discovery_panel() -> void:
	_discovery_root = Control.new()
	_discovery_root.name = "DiscoveryModal"
	_discovery_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_discovery_root.visible = false
	_discovery_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_discovery_root)
	var backdrop: ColorRect = ColorRect.new()
	backdrop.color = Color(0.10, 0.14, 0.19, 0.42)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	_discovery_root.add_child(backdrop)
	_discovery_panel = PanelContainer.new()
	_discovery_panel.name = "DiscoveryPanel"
	_discovery_panel.add_theme_stylebox_override("panel", UiStyle.panel_box(Color("#FFFDF9"), 24, Color("#E3D9CA"), 1, 24, true))
	_discovery_panel.anchor_left = 0.5
	_discovery_panel.anchor_right = 0.5
	_discovery_panel.anchor_top = 0.5
	_discovery_panel.anchor_bottom = 0.5
	_discovery_panel.offset_left = -390.0
	_discovery_panel.offset_right = 390.0
	_discovery_panel.offset_top = -338.0
	_discovery_panel.offset_bottom = 338.0
	_discovery_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_discovery_root.add_child(_discovery_panel)
	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	_discovery_panel.add_child(vb)

	var header: HBoxContainer = HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	vb.add_child(header)
	header.add_child(UiStyle.make_pill("新发现", Color("#B33A18"), UiStyle.ORANGE_SOFT, 13))
	var discovery_title: String = "可一键安置的在线灵感模板" if Platform.is_web() else "待安置的真实项目目录"
	header.add_child(UiStyle.make_label(discovery_title, 21, UiStyle.TEXT_MAIN, "bold"))
	var sp: Control = Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.add_child(sp)
	_discovery_close_button = UiStyle.make_button("关闭", "soft", 13, 68)
	_discovery_close_button.name = "DiscoveryCloseButton"
	_discovery_close_button.pressed.connect(func() -> void: close_discovery_panel())
	header.add_child(_discovery_close_button)

	_discovery_subtitle = UiStyle.make_wrapped_label("", 13, UiStyle.TEXT_SUB)
	vb.add_child(_discovery_subtitle)

	_discovery_scroll = ScrollContainer.new()
	_discovery_scroll.name = "DiscoveryScroll"
	_discovery_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_discovery_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_discovery_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_discovery_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_discovery_scroll.follow_focus = false
	vb.add_child(_discovery_scroll)
	_discovery_list = VBoxContainer.new()
	_discovery_list.name = "DiscoveryList"
	_discovery_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_discovery_list.add_theme_constant_override("separation", 9)
	_discovery_scroll.add_child(_discovery_list)

	var discovery_footer: String = "安置只会占用所选行政区内的最近空地，不会覆盖已有建筑；模板仅用于在线演示。" if Platform.is_web() else "安置只会占用所选行政区内的最近空地，不会覆盖已有建筑；忽略后写入 sources.json 不再出现。"
	var footer: Label = UiStyle.make_label(discovery_footer, 11, UiStyle.TEXT_MUTED)
	footer.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(footer)


func _build_new_project_dialog() -> void:
	_new_project_root = Control.new()
	_new_project_root.name = "NewProjectModal"
	_new_project_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_new_project_root.visible = false
	_new_project_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_new_project_root)
	var backdrop: ColorRect = ColorRect.new()
	backdrop.color = Color(0.10, 0.14, 0.19, 0.42)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	_new_project_root.add_child(backdrop)
	_new_project_panel = PanelContainer.new()
	_new_project_panel.name = "NewProjectPanel"
	_new_project_panel.add_theme_stylebox_override("panel", UiStyle.panel_box(Color("#FFFDF9"), 24, Color("#E3D9CA"), 1, 24, true))
	_new_project_panel.anchor_left = 0.5
	_new_project_panel.anchor_right = 0.5
	_new_project_panel.anchor_top = 0.5
	_new_project_panel.anchor_bottom = 0.5
	_new_project_panel.offset_left = -292.0
	_new_project_panel.offset_right = 292.0
	_new_project_panel.offset_top = -288.0
	_new_project_panel.offset_bottom = 288.0
	_new_project_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_new_project_root.add_child(_new_project_panel)
	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	_new_project_panel.add_child(vb)

	var header: HBoxContainer = HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	vb.add_child(header)
	header.add_child(UiStyle.make_pill("新建项目", Color("#2F67B2"), UiStyle.BLUE_SOFT, 13))
	header.add_child(UiStyle.make_label("给城市添一栋新楼", 21, UiStyle.TEXT_MAIN, "bold"))
	var sp: Control = Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.add_child(sp)
	var close_btn: Button = UiStyle.make_button("关闭", "soft", 13, 64)
	close_btn.name = "NewProjectCloseButton"
	close_btn.pressed.connect(func() -> void: close_new_project_dialog())
	header.add_child(close_btn)

	# 名称
	var name_box: VBoxContainer = VBoxContainer.new()
	name_box.add_theme_constant_override("separation", 4)
	vb.add_child(name_box)
	name_box.add_child(UiStyle.make_label("项目名称", 12, UiStyle.TEXT_SUB, "medium"))
	_np_name_edit = _make_line_edit("例如：我的新项目")
	_np_name_edit.name = "NewProjectNameEdit"
	name_box.add_child(_np_name_edit)

	# 类型 + 状态
	_np_kind_keys = VisualCatalog.KIND_ORDER.duplicate()
	_np_status_keys = STATUS_ORDER.duplicate()
	_np_district_keys = CityConfig.DISTRICT_ORDER.duplicate()
	var row1: HBoxContainer = HBoxContainer.new()
	row1.add_theme_constant_override("separation", 12)
	vb.add_child(row1)
	var kind_box: VBoxContainer = VBoxContainer.new()
	kind_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	kind_box.add_theme_constant_override("separation", 4)
	row1.add_child(kind_box)
	kind_box.add_child(UiStyle.make_label("类型（决定建筑外观）", 12, UiStyle.TEXT_SUB, "medium"))
	_np_kind_option = UiStyle.make_option(_kind_labels(), 0)
	_np_kind_option.name = "NewProjectKindOption"
	_np_kind_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_np_kind_option.item_selected.connect(_on_np_kind_selected)
	kind_box.add_child(_np_kind_option)
	var status_box: VBoxContainer = VBoxContainer.new()
	status_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status_box.add_theme_constant_override("separation", 4)
	row1.add_child(status_box)
	status_box.add_child(UiStyle.make_label("初始状态", 12, UiStyle.TEXT_SUB, "medium"))
	_np_status_option = UiStyle.make_option(_status_labels(), 0)
	_np_status_option.name = "NewProjectStatusOption"
	_np_status_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status_box.add_child(_np_status_option)

	# 所属区 + 坐标
	var row2: HBoxContainer = HBoxContainer.new()
	row2.add_theme_constant_override("separation", 12)
	vb.add_child(row2)
	var district_box: VBoxContainer = VBoxContainer.new()
	district_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	district_box.add_theme_constant_override("separation", 4)
	row2.add_child(district_box)
	district_box.add_child(UiStyle.make_label("所属区（自动分配最近空地）", 12, UiStyle.TEXT_SUB, "medium"))
	_np_district_option = UiStyle.make_option(_district_labels(), 0)
	_np_district_option.name = "NewProjectDistrictOption"
	_np_district_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	district_box.add_child(_np_district_option)
	var grid_box: VBoxContainer = VBoxContainer.new()
	grid_box.custom_minimum_size = Vector2(170.0, 0.0)
	grid_box.add_theme_constant_override("separation", 4)
	row2.add_child(grid_box)
	grid_box.add_child(UiStyle.make_label("地块坐标 gx,gz（可留空）", 12, UiStyle.TEXT_SUB, "medium"))
	_np_grid_edit = _make_line_edit("自动寻找空地")
	_np_grid_edit.name = "NewProjectGridEdit"
	grid_box.add_child(_np_grid_edit)

	# 简介
	var summary_box: VBoxContainer = VBoxContainer.new()
	summary_box.add_theme_constant_override("separation", 4)
	vb.add_child(summary_box)
	summary_box.add_child(UiStyle.make_label("简介", 12, UiStyle.TEXT_SUB, "medium"))
	_np_summary_edit = TextEdit.new()
	_np_summary_edit.name = "NewProjectSummaryEdit"
	_np_summary_edit.placeholder_text = "一句话说明这个项目在做什么…"
	_np_summary_edit.custom_minimum_size = Vector2(0.0, 66.0)
	_np_summary_edit.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	_np_summary_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	summary_box.add_child(_np_summary_edit)

	# 本地路径
	var path_box: VBoxContainer = VBoxContainer.new()
	path_box.add_theme_constant_override("separation", 4)
	vb.add_child(path_box)
	path_box.add_child(UiStyle.make_label("主页链接（可选）" if Platform.is_web() else "本地路径（可选，只读绑定）", 12, UiStyle.TEXT_SUB, "medium"))
	_np_path_edit = _make_line_edit("项目主页链接 https://...（可选）" if Platform.is_web() else "项目文件夹路径（桌面版可选填）")
	_np_path_edit.name = "NewProjectPathEdit"
	path_box.add_child(_np_path_edit)

	_np_error_label = UiStyle.make_label("", 12, UiStyle.DANGER, "medium")
	_np_error_label.visible = false
	_np_error_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(_np_error_label)

	var footer: HBoxContainer = HBoxContainer.new()
	footer.add_theme_constant_override("separation", 8)
	vb.add_child(footer)
	var hint_text: String = "创建后自动分配地块、飞到新楼并保存到浏览器本地存储" if Platform.is_web() else "创建后自动分配地块、飞到新楼并保存到 data/projects.json"
	var hint: Label = UiStyle.make_label(hint_text, 11, UiStyle.TEXT_MUTED)
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint.clip_text = true
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	footer.add_child(hint)
	var cancel_btn: Button = UiStyle.make_button("取消", "soft", 13, 70)
	cancel_btn.pressed.connect(func() -> void: close_new_project_dialog())
	footer.add_child(cancel_btn)
	var create_btn: Button = UiStyle.make_button("创建并飞过去", "primary", 14, 128)
	create_btn.name = "NewProjectCreateButton"
	create_btn.pressed.connect(_on_new_project_submit)
	footer.add_child(create_btn)


func _make_line_edit(placeholder: String) -> LineEdit:
	var le: LineEdit = LineEdit.new()
	le.placeholder_text = placeholder
	le.custom_minimum_size = Vector2(0.0, 38.0)
	le.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return le


func _kind_labels() -> Array[String]:
	var out: Array[String] = []
	for k: String in VisualCatalog.KIND_ORDER:
		out.append(VisualCatalog.kind_label(k))
	return out


func _status_labels() -> Array[String]:
	var out: Array[String] = []
	for s: String in STATUS_ORDER:
		out.append(StatusMap.label(s))
	return out


func _district_labels() -> Array[String]:
	var out: Array[String] = []
	for d: String in CityConfig.DISTRICT_ORDER:
		out.append(CityConfig.district_name(d))
	return out


# ================================================================== public data API

func refresh_after_data_change(selected_id: String = "") -> void:
	_ensure_built()
	if registry == null:
		return
	if selected_id != "":
		_selected_id = selected_id
	elif _selected_id != "" and not registry.contains(_selected_id):
		_selected_id = ""
	_refresh_stats_and_districts()
	_update_discovery_button()
	_apply_filters_and_notify(false)
	if _selected_id != "":
		show_detail_for(_selected_id)
	else:
		hide_detail()


func _refresh_stats_and_districts() -> void:
	if registry == null:
		return
	var counts: Dictionary = registry.summary_counts()
	var total: int = int(counts.get("total", 0))
	var active: int = int(counts.get("active", 0))
	var blocked: int = int(counts.get("blocked_you", 0))
	_stat_total_button.text = "总项目 %d" % total
	_stat_active_button.text = "推进中 %d" % active
	_stat_blocked_button.text = "等你拍板 %d" % blocked
	var due: int = 0
	if loci != null:
		due = loci.due_card_count()
	_stat_due_button.text = "待复习 %d" % due
	for district_id: String in CityConfig.DISTRICT_ORDER:
		var n: int = 0
		for m: ProjectModel in registry.all_models():
			if m.district_id == district_id:
				n += 1
		_district_counts[district_id] = n
		var btn: Button = _district_buttons.get(district_id) as Button
		if btn != null:
			btn.text = "%s   ·   %d 栋" % [CityConfig.district_name(district_id), n]
	# 给等待拍板的统计胶囊加一点脉动提示色（数量 > 0 时更醒目）
	if blocked > 0:
		_stat_blocked_button.add_theme_color_override("font_color", Color("#B33A18"))
		_stat_blocked_button.add_theme_color_override("font_hover_color", Color("#B33A18"))
		_stat_blocked_button.add_theme_color_override("font_pressed_color", Color("#B33A18"))
		_stat_blocked_button.add_theme_color_override("font_focus_color", Color("#B33A18"))


func _update_discovery_button() -> void:
	if _discovery_button == null:
		return
	_discovery_button.text = ("灵感模板 (%d)" if Platform.is_web() else "新发现 (%d)") % _discoveries.size()
	if _discoveries.is_empty():
		_discovery_button.add_theme_stylebox_override("normal", UiStyle._btn_box(Color("#F1EEE9"), Color("#E2DBD0"), 10, 14, 7))
		UiStyle._set_font_colors(_discovery_button, UiStyle.TEXT_SUB, UiStyle.TEXT_MAIN, UiStyle.TEXT_SUB, UiStyle.TEXT_MUTED)
	else:
		UiStyle.apply_button_variant(_discovery_button, "orange")
		UiStyle._set_font_colors(_discovery_button, UiStyle.WHITE, UiStyle.WHITE, UiStyle.WHITE, Color("#F2D6CB"))


# ================================================================== filters & list

func get_filter_state() -> Dictionary:
	return {"status": _status_filter, "query": _query, "matched_ids": _matched_ids.duplicate()}


func get_status_filter() -> String:
	return _status_filter


func get_query() -> String:
	return _query


func get_matched_ids() -> Array[String]:
	return _matched_ids.duplicate()


func get_selected_project_id() -> String:
	return _selected_id


func is_drawer_visible() -> bool:
	return _drawer != null and _drawer.visible


func set_status_filter(status_key: String) -> void:
	if status_key != "all" and not StatusMap.is_valid(status_key):
		status_key = "all"
	_status_filter = status_key
	_suppress_filters = true
	for key: String in CHIP_ORDER:
		var chip: Button = _chip_buttons.get(key) as Button
		if chip != null:
			chip.button_pressed = key == status_key
	_suppress_filters = false
	_apply_filters_and_notify(true)


func set_search_query(text: String) -> void:
	if _search_edit == null:
		return
	_suppress_filters = true
	_search_edit.text = text
	_suppress_filters = false
	_query = text.strip_edges()
	_apply_filters_and_notify(true)


func reset_filters() -> void:
	_suppress_filters = true
	_status_filter = "all"
	_query = ""
	if _search_edit != null:
		_search_edit.text = ""
	for key: String in CHIP_ORDER:
		var chip: Button = _chip_buttons.get(key) as Button
		if chip != null:
			chip.button_pressed = key == "all"
	_suppress_filters = false
	_apply_filters_and_notify(true)


func _apply_filters_and_notify(fly_on_enter_only: bool = false) -> void:
	if registry == null:
		return
	var filtered: Array[ProjectModel] = registry.filter_models(_query, _status_filter)
	_matched_ids = []
	for m: ProjectModel in filtered:
		_matched_ids.append(m.id)
	_rebuild_list(filtered)
	filter_changed.emit(_status_filter, _query, _matched_ids.duplicate())


func _rebuild_list(filtered_override: Array[ProjectModel] = []) -> void:
	if _list_vbox == null:
		return
	for child: Node in _list_vbox.get_children():
		_list_vbox.remove_child(child)
		child.queue_free()
	_list_rows.clear()
	var filtered: Array[ProjectModel] = filtered_override
	if filtered.is_empty() and registry != null:
		var total_models: Array[ProjectModel] = registry.all_models()
		if total_models.size() != 0 or _query != "" or _status_filter != "all":
			filtered = registry.filter_models(_query, _status_filter)
	if filtered.is_empty():
		if _status_filter == "all" and _query == "":
			_list_header_label.text = "全部项目 · 0"
		elif _status_filter != "all" and _query != "":
			_list_header_label.text = "“%s” · %s · 0 项" % [_query, StatusMap.label(_status_filter)]
		elif _status_filter != "all":
			_list_header_label.text = "%s · 0 项" % StatusMap.label(_status_filter)
		else:
			_list_header_label.text = "“%s” · 0 项" % _query
		var empty_lbl: Label = UiStyle.make_label("没有匹配的项目\n试试换个关键词或清空筛选", 12, UiStyle.TEXT_MUTED)
		empty_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty_lbl.custom_minimum_size = Vector2(0.0, 80.0)
		_list_vbox.add_child(empty_lbl)
		return
	if _status_filter == "all" and _query == "":
		_list_header_label.text = "全部项目 · %d" % filtered.size()
	elif _status_filter != "all" and _query != "":
		_list_header_label.text = "“%s” · %s · %d 项" % [_query, StatusMap.label(_status_filter), filtered.size()]
	elif _status_filter != "all":
		_list_header_label.text = "%s · %d 项" % [StatusMap.label(_status_filter), filtered.size()]
	else:
		_list_header_label.text = "“%s” · %d 项" % [_query, filtered.size()]
	for m: ProjectModel in filtered:
		var row: Button = _make_project_row(m)
		_list_vbox.add_child(row)
		_list_rows[m.id] = row
	_update_row_selection_styles()


func _make_project_row(model: ProjectModel) -> Button:
	var btn: Button = Button.new()
	btn.name = "ProjectRow_" + model.id
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.custom_minimum_size = Vector2(0.0, 46.0)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.tooltip_text = model.name
	btn.add_theme_stylebox_override("normal", _row_box(model.id == _selected_id, false))
	btn.add_theme_stylebox_override("hover", _row_box(model.id == _selected_id, true))
	btn.add_theme_stylebox_override("pressed", _row_box(true, true))
	btn.add_theme_stylebox_override("focus", UiStyle.flat_box(Color(1, 1, 1, 0.0), 10, 0, 0))
	btn.pressed.connect(_on_row_pressed.bind(model.id))
	var content: HBoxContainer = HBoxContainer.new()
	content.set_anchors_preset(Control.PRESET_FULL_RECT)
	content.offset_left = 10.0
	content.offset_right = -10.0
	content.offset_top = 5.0
	content.offset_bottom = -5.0
	content.add_theme_constant_override("separation", 8)
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(content)
	var dot: Panel = Panel.new()
	dot.custom_minimum_size = Vector2(9.0, 9.0)
	dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dot.add_theme_stylebox_override("panel", UiStyle.flat_box(StatusMap.color(model.status), 5, 0, 0))
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(dot)
	var texts: VBoxContainer = VBoxContainer.new()
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.add_theme_constant_override("separation", -2)
	texts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(texts)
	var name_lbl: Label = UiStyle.make_label(model.display_short_name(10), 14, UiStyle.TEXT_MAIN, "medium")
	name_lbl.clip_text = true
	texts.add_child(name_lbl)
	var sub_text: String = "%s · %s" % [CityConfig.district_name(model.district_id), StatusMap.label(model.status)]
	var sub_lbl: Label = UiStyle.make_label(sub_text, 11, UiStyle.TEXT_SUB)
	sub_lbl.clip_text = true
	texts.add_child(sub_lbl)
	return btn


func _row_box(selected: bool, hover: bool) -> StyleBoxFlat:
	if selected:
		return UiStyle.flat_box(UiStyle.ACCENT_SOFT, 10, 0, 0, Color("#8BC2B4"), 1)
	if hover:
		return UiStyle.flat_box(Color("#F5F1E8"), 10, 0, 0, Color("#E3DACE"), 1)
	return UiStyle.flat_box(Color("#FAF7F1"), 10, 0, 0, Color("#EEE8DD"), 1)


func _update_row_selection_styles() -> void:
	for key: Variant in _list_rows.keys():
		var pid: String = str(key)
		var row: Button = _list_rows[key] as Button
		if row != null:
			row.add_theme_stylebox_override("normal", _row_box(pid == _selected_id, false))
			row.add_theme_stylebox_override("hover", _row_box(pid == _selected_id, true))


func _on_chip_toggled(pressed: bool, status_key: String) -> void:
	if _suppress_filters or not pressed:
		return
	_status_filter = status_key
	_apply_filters_and_notify(true)


func _on_search_text_changed(new_text: String) -> void:
	if _suppress_filters:
		return
	_query = new_text.strip_edges()
	_apply_filters_and_notify(false)


func _on_search_submitted(submitted_text: String) -> void:
	_query = submitted_text.strip_edges()
	_apply_filters_and_notify(false)
	search_submitted.emit(_query)


func _on_district_pressed(district_id: String) -> void:
	district_focus_requested.emit(district_id)


func _on_row_pressed(project_id: String) -> void:
	project_selected.emit(project_id)


func _on_preset_pressed(preset_name: String) -> void:
	preset_requested.emit(preset_name)


# ================================================================== discovery panel

func set_discoveries(items: Array[Dictionary]) -> void:
	_discoveries = []
	for raw: Dictionary in items:
		_discoveries.append(raw.duplicate(true))
	_update_discovery_button()
	if is_discovery_open():
		_rebuild_discovery_list()


func get_discovery_count() -> int:
	return _discoveries.size()


func get_discoveries() -> Array[Dictionary]:
	return _discoveries.duplicate(true)


func is_discovery_open() -> bool:
	return _discovery_root != null and _discovery_root.visible


func toggle_discovery_panel() -> void:
	if is_discovery_open():
		close_discovery_panel()
	else:
		open_discovery_panel()


func open_discovery_panel() -> void:
	_ensure_built()
	_new_project_root.visible = false
	_discovery_root.visible = true
	_rebuild_discovery_list()
	_refresh_modal_state()


func close_discovery_panel() -> void:
	if _discovery_root != null:
		_discovery_root.visible = false
	_refresh_modal_state()


func _rebuild_discovery_list() -> void:
	if _discovery_list == null:
		return
	for child: Node in _discovery_list.get_children():
		_discovery_list.remove_child(child)
		child.queue_free()
	var n: int = _discoveries.size()
	if Platform.is_web():
		_discovery_subtitle.text = "共 %d 个在线灵感模板，点「安置」即可把它们盖成新楼，体验新建与记忆卡玩法。" % n
	else:
		_discovery_subtitle.text = "共扫描到 %d 个尚未盖楼的真实目录。确认安置后再生成新建筑；正式启动绝不自动乱盖楼。" % n
	if n == 0:
		var empty_text: String = "暂时没有灵感模板了。\n刷新页面可重新载入示例模板。" if Platform.is_web() else "暂时没有新发现。\n点击顶栏「同步数据」重新扫描本地目录；如果目录已绑定或已被忽略，就不会再出现。"
		var empty_lbl: Label = UiStyle.make_label(empty_text, 14, UiStyle.TEXT_SUB)
		empty_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty_lbl.custom_minimum_size = Vector2(0.0, 160.0)
		_discovery_list.add_child(empty_lbl)
		return
	for item: Dictionary in _discoveries:
		_discovery_list.add_child(_make_discovery_row(item))


func _make_discovery_row(item: Dictionary) -> PanelContainer:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "DiscoveryRow_" + str(item.get("name", "item"))
	panel.add_theme_stylebox_override("panel", UiStyle.panel_box(Color("#FAF7F1"), 14, Color("#EBE3D6"), 1, 12, false))
	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	panel.add_child(vb)

	var top: HBoxContainer = HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	vb.add_child(top)
	var name_lbl: Label = UiStyle.make_label(str(item.get("name", "未命名目录")), 16, UiStyle.TEXT_MAIN, "bold")
	top.add_child(name_lbl)
	var kind_key: String = str(item.get("kind", "software"))
	if not VisualCatalog.is_valid_kind(kind_key):
		kind_key = "software"
	top.add_child(UiStyle.make_pill(VisualCatalog.kind_label(kind_key), UiStyle.BLUE, UiStyle.BLUE_SOFT, 11, 8, 3))
	var sug: String = str(item.get("district_id", "tools"))
	if not CityConfig.DISTRICTS.has(sug) or sug == "civic":
		sug = "tools"
	top.add_child(UiStyle.make_pill("建议：" + CityConfig.district_name(sug), CityConfig.district_deep(sug), CityConfig.district_soft(sug), 11, 8, 3))
	var sp: Control = Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(sp)
	var markers_raw: Variant = item.get("markers", [])
	var markers_text: String = ""
	if markers_raw is Array and not (markers_raw as Array).is_empty():
		var mm: Array[String] = []
		for mk: Variant in (markers_raw as Array):
			mm.append(str(mk))
		markers_text = "识别标记：" + " / ".join(PackedStringArray(mm))
		markers_text = markers_text.left(26)
	top.add_child(UiStyle.make_label(markers_text, 11, UiStyle.TEXT_MUTED))

	var path_str: String = str(item.get("path", ""))
	var path_lbl: Label = UiStyle.make_label(path_str, 12, UiStyle.TEXT_SUB)
	path_lbl.clip_text = true
	path_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	path_lbl.tooltip_text = path_str
	path_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(path_lbl)

	var bottom: HBoxContainer = HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 7)
	vb.add_child(bottom)
	var place_btn: Button = UiStyle.make_button("安置到建议地块 · %s" % CityConfig.district_name(sug), "primary", 13, 212)
	place_btn.name = "DiscoveryPlaceButton_" + str(item.get("name", "item"))
	place_btn.pressed.connect(_on_discovery_place_pressed.bind(item, sug))
	bottom.add_child(place_btn)
	var alt_opt: OptionButton = OptionButton.new()
	alt_opt.focus_mode = Control.FOCUS_NONE
	alt_opt.add_theme_font_override("font", FontBook.medium())
	alt_opt.add_theme_font_size_override("font_size", 13)
	alt_opt.custom_minimum_size = Vector2(128.0, 0.0)
	var sug_idx: int = 0
	for i: int in range(DISCOVERY_DISTRICT_KEYS.size()):
		var dk: String = DISCOVERY_DISTRICT_KEYS[i]
		alt_opt.add_item(CityConfig.district_name(dk), i)
		if dk == sug:
			sug_idx = i
	alt_opt.select(sug_idx)
	alt_opt.tooltip_text = "选择其他行政区后点右侧「换区安置」"
	bottom.add_child(alt_opt)
	var alt_btn: Button = UiStyle.make_button("换区安置", "soft", 13, 86)
	alt_btn.name = "DiscoveryAltPlaceButton_" + str(item.get("name", "item"))
	alt_btn.pressed.connect(_on_discovery_alt_place_pressed.bind(item, alt_opt))
	bottom.add_child(alt_btn)
	var ignore_btn: Button = UiStyle.make_button("忽略", "ghost", 13, 56)
	ignore_btn.name = "DiscoveryIgnoreButton_" + str(item.get("name", "item"))
	ignore_btn.tooltip_text = "忽略后写入 sources.json，不再出现在新发现"
	ignore_btn.pressed.connect(func() -> void: discovery_ignore_requested.emit(item))
	bottom.add_child(ignore_btn)
	return panel


func _on_discovery_place_pressed(item: Dictionary, district_id: String) -> void:
	discovery_place_requested.emit(item, district_id)


func _on_discovery_alt_place_pressed(item: Dictionary, option: OptionButton) -> void:
	var idx: int = option.get_selected_id()
	if idx < 0 or idx >= DISCOVERY_DISTRICT_KEYS.size():
		return
	discovery_place_requested.emit(item, DISCOVERY_DISTRICT_KEYS[idx])


# ================================================================== new project dialog

func is_new_project_open() -> bool:
	return _new_project_root != null and _new_project_root.visible


func is_modal_open() -> bool:
	return is_discovery_open() or is_new_project_open()


func open_new_project_dialog() -> void:
	_ensure_built()
	_discovery_root.visible = false
	_reset_new_project_form()
	_new_project_root.visible = true
	_refresh_modal_state()


func close_new_project_dialog() -> void:
	if _new_project_root != null:
		_new_project_root.visible = false
	_refresh_modal_state()


func close_modal() -> void:
	if _discovery_root != null:
		_discovery_root.visible = false
	if _new_project_root != null:
		_new_project_root.visible = false
	_refresh_modal_state()


func _reset_new_project_form() -> void:
	_np_name_edit.text = ""
	_np_grid_edit.text = ""
	_np_summary_edit.text = ""
	_np_path_edit.text = ""
	_np_error_label.visible = false
	_np_error_label.text = ""
	_np_kind_option.select(0)
	_np_status_option.select(0)
	_np_district_option.select(0)


func debug_fill_new_project_form(project_name: String, kind_key: String, status_key: String, district_id: String, summary_text: String, path_text: String = "", grid_text: String = "") -> void:
	_ensure_built()
	_np_name_edit.text = project_name
	var ki: int = _np_kind_keys.find(kind_key)
	if ki >= 0:
		_np_kind_option.select(ki)
	var si: int = _np_status_keys.find(status_key)
	if si >= 0:
		_np_status_option.select(si)
	var di: int = _np_district_keys.find(district_id)
	if di >= 0:
		_np_district_option.select(di)
	_np_summary_edit.text = summary_text
	_np_path_edit.text = path_text
	_np_grid_edit.text = grid_text


func _on_np_kind_selected(index: int) -> void:
	if index < 0 or index >= _np_kind_keys.size():
		return
	var kind_key: String = _np_kind_keys[index]
	var district: String = VisualCatalog.kind_suggested_district(kind_key)
	var di: int = _np_district_keys.find(district)
	if di >= 0:
		_np_district_option.select(di)


func _on_new_project_submit() -> void:
	var pname: String = _np_name_edit.text.strip_edges()
	if pname == "":
		_show_np_error("请先填写项目名称")
		return
	var kind_idx: int = _np_kind_option.get_selected_id()
	var status_idx: int = _np_status_option.get_selected_id()
	var district_idx: int = _np_district_option.get_selected_id()
	if kind_idx < 0 or kind_idx >= _np_kind_keys.size():
		kind_idx = 0
	if status_idx < 0 or status_idx >= _np_status_keys.size():
		status_idx = 0
	if district_idx < 0 or district_idx >= _np_district_keys.size():
		district_idx = 0
	var params: Dictionary = {
		"name": pname,
		"kind": _np_kind_keys[kind_idx],
		"status": _np_status_keys[status_idx],
		"district_id": _np_district_keys[district_idx],
		"summary": _np_summary_edit.text.strip_edges(),
	}
	var path_or_url: String = _np_path_edit.text.strip_edges()
	if Platform.is_web():
		if path_or_url != "":
			if not (path_or_url.begins_with("http://") or path_or_url.begins_with("https://")):
				_show_np_error("主页链接需以 https:// 开头，或留空")
				return
			params["url"] = path_or_url
	else:
		params["path"] = path_or_url
	var grid_text: String = _np_grid_edit.text.strip_edges()
	if grid_text != "":
		var cleaned: String = grid_text.replace("，", ",").replace(" ", ",").replace("　", ",")
		var parts: PackedStringArray = cleaned.split(",", false)
		if parts.size() != 2 or not parts[0].is_valid_int() or not parts[1].is_valid_int():
			_show_np_error("坐标格式应为 gx,gz（例如 5,8），或留空由系统自动找空地")
			return
		params["grid_pos"] = [int(parts[0]), int(parts[1])]
	_np_error_label.visible = false
	create_project_requested.emit(params)


func _show_np_error(text: String) -> void:
	if _np_error_label != null:
		_np_error_label.text = text
		_np_error_label.visible = true
	toast_requested.emit(text, "error")


# ================================================================== modal / roam state

func _refresh_modal_state() -> void:
	var open: bool = is_modal_open()
	modal_state_changed.emit(open)


func set_roam_active(active: bool) -> void:
	_roam_active = active
	if _left_panel != null:
		_left_panel.visible = not active
	if _legend_bar != null:
		_legend_bar.visible = not active
	if active:
		_drawer.visible = false
		close_modal_silent()
	else:
		if _selected_id != "" and registry != null and registry.contains(_selected_id):
			show_detail_for(_selected_id)
	if _roam_button != null:
		_roam_button.text = "退出漫游 R" if active else "记忆漫游 R"
		UiStyle.apply_button_variant(_roam_button, "orange" if active else "blue")
		UiStyle._set_font_colors(_roam_button, Color("#FFFFFF"), Color("#FFFFFF"), Color("#FFFFFF"), Color("#F2D6CB" if active else Color("#D7E5F6")))


func set_chrome_visible(left_visible: bool, top_visible: bool, legend_visible: bool) -> void:
	if _left_panel != null and not _roam_active:
		_left_panel.visible = left_visible
	if _top_bar != null:
		_top_bar.visible = top_visible
	if _legend_bar != null and not _roam_active:
		_legend_bar.visible = legend_visible


func close_modal_silent() -> void:
	if _discovery_root != null:
		_discovery_root.visible = false
	if _new_project_root != null:
		_new_project_root.visible = false


func set_sync_busy(busy: bool) -> void:
	if _sync_button == null:
		return
	_sync_button.disabled = busy
	_sync_button.text = ("同步中…" if busy else "同步数据")


# ================================================================== detail drawer

func show_detail_for(project_id: String) -> void:
	_ensure_built()
	if registry == null:
		return
	var model: ProjectModel = registry.get_project(project_id)
	if model == null:
		hide_detail()
		return
	_selected_id = project_id
	_drawer.visible = true
	_detail_project_id = project_id
	_build_detail_content(model)
	_update_row_selection_styles()


func hide_detail() -> void:
	_selected_id = ""
	if _drawer != null:
		_drawer.visible = false
	if _detail_vbox != null:
		for child: Node in _detail_vbox.get_children():
			_detail_vbox.remove_child(child)
			child.queue_free()
	_update_row_selection_styles()


func refresh_detail() -> void:
	if _selected_id != "" and registry != null and registry.contains(_selected_id):
		_detail_project_id = _selected_id
		_drawer.visible = not _roam_active
		_build_detail_content(registry.get_project(_selected_id))


func mark_detail_saved() -> void:
	if _save_hint_label != null:
		_save_hint_label.text = "已保存到浏览器本地存储" if Platform.is_web() else "已保存到 data/projects.json"
		_save_hint_label.add_theme_color_override("font_color", UiStyle.ACCENT_DEEP)


func _build_detail_content(model: ProjectModel) -> void:
	for child: Node in _detail_vbox.get_children():
		_detail_vbox.remove_child(child)
		child.queue_free()
	_summary_edit = null
	_next_edit = null
	_save_hint_label = null
	_progress_slider = null
	_progress_value_label = null
	_status_option = null
	_card_prompt_edit = null
	_card_content_edit = null
	_card_add_form = null
	_card_add_toggle = null
	_detail_orca_is_demo = false
	_updating_detail = true

	# 标题行
	var title_row: HBoxContainer = HBoxContainer.new()
	title_row.add_theme_constant_override("separation", 6)
	_detail_vbox.add_child(title_row)
	var title_lbl: Label = UiStyle.make_label(model.name, 21, UiStyle.TEXT_MAIN, "bold")
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_lbl.clip_text = true
	title_lbl.tooltip_text = model.name
	title_row.add_child(title_lbl)
	var close_btn: Button = UiStyle.make_button("×", "ghost", 20, 30)
	close_btn.name = "DetailCloseButton"
	close_btn.tooltip_text = "关闭详情"
	close_btn.pressed.connect(func() -> void: _on_detail_close())
	title_row.add_child(close_btn)

	# 徽章行
	var badge_row: HBoxContainer = HBoxContainer.new()
	badge_row.add_theme_constant_override("separation", 6)
	_detail_vbox.add_child(badge_row)
	badge_row.add_child(UiStyle.make_pill(CityConfig.district_name(model.district_id), CityConfig.district_deep(model.district_id), CityConfig.district_soft(model.district_id), 12, 9, 4))
	badge_row.add_child(UiStyle.make_pill(VisualCatalog.kind_label(model.kind), UiStyle.BLUE, UiStyle.BLUE_SOFT, 12, 9, 4))
	badge_row.add_child(UiStyle.make_pill(StatusMap.label(model.status), StatusMap.deep_color(model.status), StatusMap.soft_color(model.status), 12, 9, 4))
	if model.is_locked("status"):
		badge_row.add_child(UiStyle.make_pill("状态已手动锁定", Color("#7A5A20"), Color("#FBF0D7"), 11, 8, 4))

	# 状态切换 + 进度
	var ctrl_row: HBoxContainer = HBoxContainer.new()
	ctrl_row.add_theme_constant_override("separation", 7)
	_detail_vbox.add_child(ctrl_row)
	ctrl_row.add_child(UiStyle.make_label("状态", 12, UiStyle.TEXT_SUB, "medium"))
	_detail_status_keys = STATUS_ORDER.duplicate()
	var status_labels: Array[String] = _status_labels()
	_status_option = UiStyle.make_option(status_labels, _detail_status_keys.find(model.status))
	_status_option.name = "DetailStatusOption"
	_status_option.custom_minimum_size = Vector2(118.0, 34.0)
	_status_option.tooltip_text = "切换后立即更新建筑外观、记录 manual_overrides.status 并保存"
	_status_option.item_selected.connect(_on_detail_status_selected.bind(model.id))
	ctrl_row.add_child(_status_option)
	ctrl_row.add_child(_make_vgap(2))
	ctrl_row.add_child(UiStyle.make_label("进度", 12, UiStyle.TEXT_SUB, "medium"))
	_progress_slider = HSlider.new()
	_progress_slider.name = "DetailProgressSlider"
	_progress_slider.min_value = 0.0
	_progress_slider.max_value = 100.0
	_progress_slider.step = 1.0
	_progress_slider.value = model.progress_value()
	_progress_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_progress_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_progress_slider.custom_minimum_size = Vector2(110.0, 28.0)
	_progress_slider.tooltip_text = "拖动调整进度并自动保存"
	_progress_slider.value_changed.connect(_on_progress_slider_changed.bind(model.id))
	ctrl_row.add_child(_progress_slider)
	_progress_value_label = UiStyle.make_label("%d%%" % int(model.progress_value()) if model.has_progress() else "—", 12, UiStyle.TEXT_MAIN, "medium")
	_progress_value_label.custom_minimum_size = Vector2(38.0, 0.0)
	_progress_value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	ctrl_row.add_child(_progress_value_label)

	# 简介
	_detail_vbox.add_child(UiStyle.make_label("简介", 12, UiStyle.TEXT_SUB, "medium"))
	_summary_edit = _make_detail_text_edit(model.summary, "一句话说明这个项目在做什么…")
	_summary_edit.name = "DetailSummaryEdit"
	_detail_vbox.add_child(_summary_edit)

	# 下一步行动
	var next_head: HBoxContainer = HBoxContainer.new()
	_detail_vbox.add_child(next_head)
	next_head.add_child(UiStyle.make_label("下一步行动", 12, UiStyle.TEXT_SUB, "medium"))
	var nh_sp: Control = Control.new()
	nh_sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nh_sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	next_head.add_child(nh_sp)
	next_head.add_child(UiStyle.make_label("橙色=等你拍板，绿色=推进中", 10, UiStyle.TEXT_MUTED))
	_next_edit = _make_detail_text_edit(model.next_action, "接下来最重要的一步是什么？")
	_next_edit.name = "DetailNextActionEdit"
	_detail_vbox.add_child(_next_edit)

	# 保存行
	var save_row: HBoxContainer = HBoxContainer.new()
	save_row.add_theme_constant_override("separation", 8)
	_detail_vbox.add_child(save_row)
	var save_btn: Button = UiStyle.make_button("保存简介与下一步", "primary", 13, 148)
	save_btn.name = "DetailSaveButton"
	save_btn.pressed.connect(_on_detail_save_pressed.bind(model.id))
	save_row.add_child(save_btn)
	_save_hint_label = UiStyle.make_label("修改后点保存", 12, Color("#5F6E7B"), "medium")
	_save_hint_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_save_hint_label.clip_text = true
	save_row.add_child(_save_hint_label)

	# 能力动作按钮
	var caps: Array[String] = []
	if action_runner != null:
		caps = action_runner.capabilities_for(model)
	var act_row: HBoxContainer = HBoxContainer.new()
	act_row.add_theme_constant_override("separation", 6)
	_detail_vbox.add_child(act_row)
	if caps.is_empty():
		var no_cap_text: String = "未绑定项目主页链接，暂无快捷操作" if Platform.is_web() else "未绑定本地目录或链接，暂无快捷操作"
		var no_cap: Label = UiStyle.make_label(no_cap_text, 12, UiStyle.TEXT_MUTED)
		no_cap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		act_row.add_child(no_cap)
	else:
		for cap: String in CAPABILITY_ORDER:
			if not caps.has(cap):
				continue
			var cap_label: String = str(CAPABILITY_LABELS.get(cap, cap))
			var variant: String = "primary" if cap == "launch_script" else "soft"
			var abtn: Button = UiStyle.make_button(cap_label, variant, 13)
			abtn.name = "ActionButton_" + cap
			abtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			abtn.tooltip_text = "在新标签页打开项目主页" if cap == "open_url" else "调用能力动作：%s（只读 dry_run 关闭）" % cap
			abtn.pressed.connect(_on_action_pressed.bind(model.id, cap))
			act_row.add_child(abtn)

	_detail_vbox.add_child(UiStyle.make_separator())

	# Orca 事项
	var orca_items: Array[Dictionary] = model.orca_items()
	_detail_orca_is_demo = model.orca_is_demo()
	var orca_head: HBoxContainer = HBoxContainer.new()
	_detail_vbox.add_child(orca_head)
	orca_head.add_child(UiStyle.make_label("关联 Orca 事项", 13, UiStyle.TEXT_MAIN, "bold"))
	orca_head.add_child(UiStyle.make_label("  %d 项" % orca_items.size(), 12, UiStyle.TEXT_MUTED))
	var orca_sp: Control = Control.new()
	orca_sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	orca_sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	orca_head.add_child(orca_sp)
	if _detail_orca_is_demo:
		var demo_pill: PanelContainer = UiStyle.make_pill("示例", Color("#8C651E"), UiStyle.GOLD_SOFT, 10, 7, 2)
		demo_pill.tooltip_text = "种子/截图中预填的示例 Orca 事项；真实同步成功后会被真实事项覆盖并移除「示例」标记"
		orca_head.add_child(demo_pill)
	if not orca_items.is_empty():
		var sync_tag: String = "只读同步"
		if not Platform.is_web() or not _detail_orca_is_demo:
			orca_head.add_child(UiStyle.make_pill(sync_tag, UiStyle.TEXT_SUB, Color("#F1EEE8"), 10, 7, 2))
	if orca_items.is_empty():
		var orca_empty_text: String = "网页演示版不启用 Orca 同步；桌面版可在 sources.json 中开启。" if Platform.is_web() else "暂未同步到 Orca 事项；点顶栏「同步数据」试试，失败时会保留现有本地数据。"
		_detail_vbox.add_child(UiStyle.make_wrapped_label(orca_empty_text, 12, UiStyle.TEXT_MUTED))
	else:
		var primary_id: String = str(model.orca().get("primary_item_id", ""))
		var shown: int = 0
		for it: Dictionary in orca_items:
			if shown >= 3:
				break
			shown += 1
			_detail_vbox.add_child(_make_orca_item_row(it, primary_id, model))
		if orca_items.size() > 3:
			_detail_vbox.add_child(UiStyle.make_label("+ 还有 %d 项关联事项 / 里程碑" % (orca_items.size() - 3), 11, UiStyle.TEXT_MUTED))

	# 本地绑定
	var fs_path: String = model.fs_path()
	if fs_path != "":
		var path_lbl: Label = UiStyle.make_label("目录绑定  " + fs_path, 11, UiStyle.TEXT_SUB)
		path_lbl.clip_text = true
		path_lbl.tooltip_text = fs_path
		path_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_detail_vbox.add_child(path_lbl)
	var fs_url: String = str(model.fs().get("url", "")).strip_edges()
	if fs_url != "":
		var url_lbl: Label = UiStyle.make_label("项目主页  " + fs_url, 11, UiStyle.TEXT_SUB)
		url_lbl.clip_text = true
		url_lbl.tooltip_text = fs_url
		url_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_detail_vbox.add_child(url_lbl)

	# 标签与截止日
	var tags_flow: HFlowContainer = HFlowContainer.new()
	tags_flow.add_theme_constant_override("h_separation", 5)
	tags_flow.add_theme_constant_override("v_separation", 4)
	_detail_vbox.add_child(tags_flow)
	if model.due_date != "":
		tags_flow.add_child(UiStyle.make_pill("截止 " + model.due_date, Color("#8C651E"), UiStyle.GOLD_SOFT, 11, 8, 3))
	for tag: String in model.tags:
		if tag.strip_edges() == "":
			continue
		tags_flow.add_child(UiStyle.make_pill("#" + tag.strip_edges(), UiStyle.TEXT_SUB, Color("#F2EFE9"), 11, 8, 3))
	if model.due_date == "" and model.tags.is_empty():
		tags_flow.add_child(UiStyle.make_label("暂无标签与截止日", 11, UiStyle.TEXT_MUTED))

	# 关联项目（依赖 + 被依赖）
	var related: Array[ProjectModel] = []
	var seen_rel: Dictionary = {}
	for dep_id: String in model.dependencies:
		if dep_id != model.id and not seen_rel.has(dep_id):
			var dm: ProjectModel = registry.get_project(dep_id)
			if dm != null:
				seen_rel[dep_id] = true
				related.append(dm)
	for m2: ProjectModel in registry.all_models():
		if m2.id != model.id and m2.dependencies.has(model.id) and not seen_rel.has(m2.id):
			seen_rel[m2.id] = true
			related.append(m2)
	if not related.is_empty():
		var rel_flow: HFlowContainer = HFlowContainer.new()
		rel_flow.add_theme_constant_override("h_separation", 5)
		rel_flow.add_theme_constant_override("v_separation", 4)
		_detail_vbox.add_child(rel_flow)
		var rel_title: Label = UiStyle.make_label("关联项目", 12, UiStyle.TEXT_SUB, "medium")
		rel_title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		rel_flow.add_child(rel_title)
		for rm: ProjectModel in related:
			var rbtn: Button = UiStyle.make_button("→ " + rm.display_short_name(8), "soft", 12)
			rbtn.name = "RelatedButton_" + rm.id
			rbtn.tooltip_text = "飞往关联项目：" + rm.name
			rbtn.pressed.connect(_on_related_pressed.bind(rm.id))
			rel_flow.add_child(rbtn)

	_detail_vbox.add_child(UiStyle.make_separator())

	# 记忆桩点
	_build_loci_section(model)
	_updating_detail = false


func _make_detail_text_edit(initial_text: String, placeholder: String) -> TextEdit:
	var te: TextEdit = TextEdit.new()
	te.text = initial_text
	te.placeholder_text = placeholder
	te.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	te.custom_minimum_size = Vector2(0.0, 66.0)
	te.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	te.scroll_fit_content_height = false
	te.add_theme_font_override("font", FontBook.regular())
	te.add_theme_font_size_override("font_size", 13)
	return te


func _make_orca_item_row(item: Dictionary, primary_id: String, model: ProjectModel) -> PanelContainer:
	var row: PanelContainer = PanelContainer.new()
	row.add_theme_stylebox_override("panel", UiStyle.flat_box(Color("#FAF7F1"), 9, 9, 4, Color("#EEE7DB"), 1))
	var hb: HBoxContainer = HBoxContainer.new()
	hb.add_theme_constant_override("separation", 6)
	row.add_child(hb)
	var iid: String = format_item_id(item.get("id", ""))
	var id_lbl: Label = UiStyle.make_label("#" + iid, 12, UiStyle.BLUE, "bold")
	id_lbl.custom_minimum_size = Vector2(38.0, 0.0)
	hb.add_child(id_lbl)
	var raw_status: String = str(item.get("status", ""))
	var blob: String = str(item.get("title", "")) + " " + str(item.get("body", "")) + " " + str(item.get("waits_on", ""))
	var mapped: String = str(item.get("mapped_status", ""))
	if mapped == "" or not StatusMap.is_valid(mapped):
		mapped = StatusMap.map_orca_status(raw_status, blob)
	var title: Label = UiStyle.make_label(str(item.get("title", "未命名事项")), 12, UiStyle.TEXT_MAIN, "medium")
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.clip_text = true
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title.tooltip_text = str(item.get("title", "")) + ("\n" + str(item.get("body", "")) if str(item.get("body", "")) != "" else "")
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(title)
	var is_primary: bool = iid == format_item_id(primary_id) and primary_id != ""
	var status_text: String = str(item.get("status_cn", ""))
	if status_text == "":
		status_text = StatusMap.orca_status_cn(raw_status, mapped)
	if mapped == "done" and not is_primary:
		status_text = "里程碑"
	var pill: PanelContainer = UiStyle.make_pill(("主 · " if is_primary else "") + status_text, StatusMap.deep_color(mapped), StatusMap.soft_color(mapped), 10, 7, 2)
	hb.add_child(pill)
	return row


static func format_item_id(raw: Variant) -> String:
	if raw is int or raw is float:
		var f: float = float(raw)
		if is_equal_approx(f, roundf(f)):
			return str(int(f))
		return str(f)
	return str(raw)


func _build_loci_section(model: ProjectModel) -> void:
	var head: HBoxContainer = HBoxContainer.new()
	_detail_vbox.add_child(head)
	head.add_child(UiStyle.make_label("记忆桩点", 13, UiStyle.TEXT_MAIN, "bold"))
	var cards: Array[Dictionary] = []
	if loci != null:
		cards = loci.cards_for_project(model.id)
	head.add_child(UiStyle.make_label("  %d 张" % cards.size(), 12, UiStyle.TEXT_MUTED))
	var sp: Control = Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(sp)
	head.add_child(UiStyle.make_label("进入记忆漫游复习", 10, UiStyle.TEXT_MUTED))
	if cards.is_empty():
		_detail_vbox.add_child(UiStyle.make_label("还没有记忆卡片，在下面写一张，它就会出现在漫游路线里。", 11, UiStyle.TEXT_SUB))
	for card: Dictionary in cards:
		var row: PanelContainer = PanelContainer.new()
		row.add_theme_stylebox_override("panel", UiStyle.flat_box(Color("#FBF6E9"), 9, 9, 4, Color("#EDE2C8"), 1))
		var hb: HBoxContainer = HBoxContainer.new()
		hb.add_theme_constant_override("separation", 6)
		row.add_child(hb)
		var tb: VBoxContainer = VBoxContainer.new()
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tb.add_theme_constant_override("separation", -2)
		hb.add_child(tb)
		var p: Label = UiStyle.make_label(str(card.get("prompt", "未命名卡片")), 12, UiStyle.TEXT_MAIN, "medium")
		p.clip_text = true
		p.tooltip_text = str(card.get("note", ""))
		tb.add_child(p)
		var review: Dictionary = card.get("review", {}) as Dictionary
		var sub: String = "复习 %d 次 · 下次 %s" % [int(review.get("review_count", 0)), str(review.get("next_review", "未安排"))]
		var note: String = str(card.get("note", ""))
		if note != "":
			sub += " · " + note
		var sub_lbl: Label = UiStyle.make_label(sub, 10, Color("#8C651E"))
		sub_lbl.clip_text = true
		tb.add_child(sub_lbl)
		var del_btn: Button = UiStyle.make_button("删除", "ghost", 11, 40)
		del_btn.name = "DeleteCardButton_" + str(card.get("id", ""))
		del_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		del_btn.pressed.connect(_on_delete_card_pressed.bind(model.id, str(card.get("id", ""))))
		hb.add_child(del_btn)
		_detail_vbox.add_child(row)
	# 添加卡片：默认折叠，点击「＋ 添加记忆桩点」展开，避免长表单把首屏内容顶出滚动区。
	_card_add_toggle = UiStyle.make_button("＋ 添加记忆桩点", "soft", 12, 132)
	_card_add_toggle.name = "AddCardToggleButton"
	_card_add_toggle.pressed.connect(_on_toggle_add_card_form)
	_detail_vbox.add_child(_card_add_toggle)
	_card_add_form = VBoxContainer.new()
	_card_add_form.name = "CardAddForm"
	_card_add_form.add_theme_constant_override("separation", 4)
	_card_add_form.visible = false
	_detail_vbox.add_child(_card_add_form)
	_card_prompt_edit = _make_line_edit("记忆桩点标题（如：案例分析审题三步）")
	_card_prompt_edit.name = "NewCardPromptEdit"
	_card_prompt_edit.custom_minimum_size = Vector2(0.0, 34.0)
	_card_add_form.add_child(_card_prompt_edit)
	_card_content_edit = _make_line_edit("背面内容（翻面后显示）")
	_card_content_edit.name = "NewCardContentEdit"
	_card_content_edit.custom_minimum_size = Vector2(0.0, 34.0)
	_card_add_form.add_child(_card_content_edit)
	var add_row: HBoxContainer = HBoxContainer.new()
	add_row.add_theme_constant_override("separation", 6)
	_card_add_form.add_child(add_row)
	var add_btn: Button = UiStyle.make_button("添加记忆卡片", "soft", 12, 118)
	add_btn.name = "AddCardButton"
	add_btn.pressed.connect(_on_add_card_pressed.bind(model.id))
	add_row.add_child(add_btn)
	add_row.add_child(UiStyle.make_label("保存后可在漫游中翻面复习", 10, UiStyle.TEXT_MUTED))


func _on_detail_close() -> void:
	hide_detail()
	detail_closed.emit()


func _on_toggle_add_card_form() -> void:
	if _card_add_form == null or _card_add_toggle == null:
		return
	_card_add_form.visible = not _card_add_form.visible
	_card_add_toggle.text = "收起添加表单" if _card_add_form.visible else "＋ 添加记忆桩点"


func _on_action_pressed(project_id: String, capability: String) -> void:
	action_requested.emit(project_id, capability)


func _on_related_pressed(project_id: String) -> void:
	related_project_requested.emit(project_id)


func _on_delete_card_pressed(project_id: String, card_id: String) -> void:
	loci_delete_card_requested.emit(project_id, card_id)


func _on_detail_status_selected(index: int, project_id: String) -> void:
	if _updating_detail:
		return
	if index < 0 or index >= _detail_status_keys.size():
		return
	status_change_requested.emit(project_id, _detail_status_keys[index])


func _on_progress_slider_changed(value: float, project_id: String) -> void:
	if _updating_detail:
		return
	if _progress_value_label != null:
		_progress_value_label.text = "%d%%" % int(roundf(value))
	progress_change_requested.emit(project_id, value)


func _on_detail_save_pressed(project_id: String) -> void:
	if _summary_edit == null or _next_edit == null:
		return
	if _save_hint_label != null:
		_save_hint_label.text = "正在保存…"
		_save_hint_label.add_theme_color_override("font_color", UiStyle.TEXT_MUTED)
	project_edit_save_requested.emit(project_id, _summary_edit.text.strip_edges(), _next_edit.text.strip_edges())


func _on_add_card_pressed(project_id: String) -> void:
	if _card_prompt_edit == null or _card_content_edit == null:
		return
	var prompt: String = _card_prompt_edit.text.strip_edges()
	if prompt == "":
		toast_requested.emit("请先填写记忆桩点的提示词标题", "error")
		return
	loci_add_card_requested.emit(project_id, prompt, _card_content_edit.text.strip_edges())


# ================================================================== toasts

func show_toast(text: String, kind: String = "info") -> void:
	_last_toast_text = text
	if _toast_box == null:
		return
	if _toast_box.get_child_count() >= 3:
		var oldest: Node = _toast_box.get_child(0)
		_toast_box.remove_child(oldest)
		oldest.queue_free()
	var bg: Color = Color("#FFFFFF")
	var fg: Color = UiStyle.TEXT_MAIN
	var border: Color = UiStyle.BORDER
	match kind:
		"success":
			bg = Color("#E6F5EE")
			fg = UiStyle.ACCENT_DEEP
			border = Color("#9ACDBF")
		"error":
			bg = Color("#FDE7E1")
			fg = Color("#A23A1E")
			border = Color("#EAB29F")
		"warning":
			bg = Color("#FBF1D8")
			fg = Color("#8C651E")
			border = Color("#E8CF8F")
		_:
			pass
	var pill: PanelContainer = PanelContainer.new()
	pill.add_theme_stylebox_override("panel", UiStyle.panel_box(bg, 16, border, 1, 12, true))
	pill.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var lbl: Label = UiStyle.make_label(text, 13, fg, "medium")
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pill.add_child(lbl)
	_toast_box.add_child(pill)
	if is_inside_tree():
		var timer: SceneTreeTimer = get_tree().create_timer(3.0)
		timer.timeout.connect(_remove_toast.bind(pill))


func _remove_toast(pill: PanelContainer) -> void:
	if pill == null or not is_instance_valid(pill):
		return
	if pill.get_parent() == _toast_box:
		_toast_box.remove_child(pill)
	pill.queue_free()


func clear_toasts() -> void:
	if _toast_box == null:
		return
	for child: Node in _toast_box.get_children():
		_toast_box.remove_child(child)
		child.queue_free()


func get_last_toast_text() -> String:
	return _last_toast_text


# ================================================================== inspection helpers

func is_detail_visible() -> bool:
	return _drawer != null and _drawer.visible


func get_detail_controls() -> Dictionary:
	return {
		"status_option": _status_option,
		"progress_slider": _progress_slider,
		"progress_label": _progress_value_label,
		"summary_edit": _summary_edit,
		"next_edit": _next_edit,
		"save_hint": _save_hint_label,
		"card_prompt_edit": _card_prompt_edit,
		"card_content_edit": _card_content_edit,
	}


func count_action_buttons() -> int:
	var n: int = 0
	for child: Node in _detail_vbox.get_children():
		if child is HBoxContainer:
			for sub: Node in child.get_children():
				if sub is Button and str(sub.name).begins_with("ActionButton_"):
					n += 1
	return n


func get_action_button_texts() -> Array[String]:
	var out: Array[String] = []
	for child: Node in _detail_vbox.get_children():
		if child is HBoxContainer:
			for sub: Node in child.get_children():
				if sub is Button and str(sub.name).begins_with("ActionButton_"):
					out.append((sub as Button).text)
	return out


func get_action_buttons() -> Array[Button]:
	var out: Array[Button] = []
	for child: Node in _detail_vbox.get_children():
		if child is HBoxContainer:
			for sub: Node in child.get_children():
				if sub is Button and str(sub.name).begins_with("ActionButton_"):
					out.append(sub as Button)
	return out


func get_discovery_buttons() -> Array[Button]:
	var out: Array[Button] = []
	if _discovery_list == null:
		return out
	for row: Node in _discovery_list.get_children():
		for child: Node in row.get_children():
			if child is VBoxContainer:
				for sub: Node in child.get_children():
					if sub is HBoxContainer:
						for s2: Node in sub.get_children():
							if s2 is Button:
								out.append(s2 as Button)
	return out


func get_ui_state() -> Dictionary:
	return {
		"status_filter": _status_filter,
		"query": _query,
		"matched_ids": _matched_ids.duplicate(),
		"selected_id": _selected_id,
		"drawer_visible": is_drawer_visible(),
		"discovery_open": is_discovery_open(),
		"new_project_open": is_new_project_open(),
		"roam_active": _roam_active,
		"discovery_count": _discoveries.size(),
		"last_toast": _last_toast_text,
		"top_bar_visible": _top_bar != null and _top_bar.visible,
		"left_panel_visible": _left_panel != null and _left_panel.visible,
		"legend_visible": _legend_bar != null and _legend_bar.visible,
	}


func refresh_stats_only() -> void:
	_refresh_stats_and_districts()


func get_list_row_count() -> int:
	return _list_rows.size()


func get_list_header_text() -> String:
	return _list_header_label.text if _list_header_label != null else ""


func get_stat_texts() -> Array[String]:
	var out: Array[String] = []
	if _stat_total_button != null:
		out.append(_stat_total_button.text)
	if _stat_active_button != null:
		out.append(_stat_active_button.text)
	if _stat_blocked_button != null:
		out.append(_stat_blocked_button.text)
	if _stat_due_button != null:
		out.append(_stat_due_button.text)
	return out


func get_discovery_button_text() -> String:
	return _discovery_button.text if _discovery_button != null else ""


func get_discovery_button_texts() -> Array[String]:
	var out: Array[String] = []
	for b: Button in get_discovery_buttons():
		out.append(b.text)
	return out


func get_detail_snapshot() -> Dictionary:
	var orca_rows: int = 0
	if _detail_vbox != null:
		for child: Node in _detail_vbox.get_children():
			if child is PanelContainer:
				for sub: Node in child.get_children():
					if sub is HBoxContainer:
						for sub2: Node in sub.get_children():
							if sub2 is Label and (sub2 as Label).text.begins_with("#"):
								orca_rows += 1
	# DeleteCardButton 实际嵌在记忆卡片行 PanelContainer 内
	var del_ids: Array[String] = []
	for b2: Button in _find_buttons_recursive(_detail_vbox, "DeleteCardButton_"):
		del_ids.append(str(b2.name))
	var card_rows: int = del_ids.size()
	var status_text: String = ""
	if _status_option != null and _status_option.selected >= 0:
		status_text = _status_option.get_item_text(_status_option.selected)
	return {
		"project_id": _detail_project_id,
		"visible": is_drawer_visible(),
		"title": _selected_id,
		"action_texts": get_action_button_texts(),
		"orca_rows": orca_rows,
		"card_rows": card_rows,
		"status_text": status_text,
		"summary_text": _summary_edit.text if _summary_edit != null else "",
		"next_text": _next_edit.text if _next_edit != null else "",
		"progress_text": _progress_value_label.text if _progress_value_label != null else "",
		"save_hint": _save_hint_label.text if _save_hint_label != null else "",
		"orca_is_demo": _detail_orca_is_demo,
	}


func _find_buttons_recursive(root: Node, name_prefix: String) -> Array[Button]:
	var out: Array[Button] = []
	if root == null:
		return out
	for child: Node in root.get_children():
		if child is Button and str(child.name).begins_with(name_prefix):
			out.append(child as Button)
		out.append_array(_find_buttons_recursive(child, name_prefix))
	return out


func get_new_project_form_state() -> Dictionary:
	return {
		"visible": is_new_project_open(),
		"error_visible": _np_error_label != null and _np_error_label.visible,
		"error_text": _np_error_label.text if _np_error_label != null else "",
		"name": _np_name_edit.text if _np_name_edit != null else "",
		"kind_key": _np_kind_keys[_np_kind_option.get_selected_id()] if _np_kind_option != null and _np_kind_option.get_selected_id() >= 0 and _np_kind_option.get_selected_id() < _np_kind_keys.size() else "",
		"status_key": _np_status_keys[_np_status_option.get_selected_id()] if _np_status_option != null and _np_status_option.get_selected_id() >= 0 and _np_status_option.get_selected_id() < _np_status_keys.size() else "",
		"district_key": _np_district_keys[_np_district_option.get_selected_id()] if _np_district_option != null and _np_district_option.get_selected_id() >= 0 and _np_district_option.get_selected_id() < _np_district_keys.size() else "",
		"summary": _np_summary_edit.text if _np_summary_edit != null else "",
		"path": _np_path_edit.text if _np_path_edit != null else "",
		"grid": _np_grid_edit.text if _np_grid_edit != null else "",
	}


## 给 LabelLayer 的屏幕遮挡矩形：可见的顶栏/左侧/右侧抽屉/底部图例，以及模态全屏。
## 标签整组矩形与这些区域相交即隐藏，避免从面板缝隙漏出半个字。
func get_label_blocking_rects() -> Array[Rect2]:
	var rects: Array[Rect2] = []
	if is_modal_open():
		rects.append(Rect2(0.0, 0.0, 1600.0, 900.0))
		return rects
	if _top_bar != null and _top_bar.visible:
		rects.append(_top_bar.get_global_rect())
	if _left_panel != null and _left_panel.visible:
		rects.append(_left_panel.get_global_rect())
	if _drawer != null and _drawer.visible:
		rects.append(_drawer.get_global_rect())
	if _legend_bar != null and _legend_bar.visible:
		rects.append(_legend_bar.get_global_rect())
	return rects


func audit_layout() -> Array[String]:
	return UiStyle.audit_visible_controls(self, Vector2(1600.0, 900.0), ["TopBar", "LeftPanel", "DetailDrawer", "LegendBar", "DiscoveryPanel", "NewProjectPanel"])
