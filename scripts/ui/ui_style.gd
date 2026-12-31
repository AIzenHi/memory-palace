class_name UiStyle
extends RefCounted

## 现代清爽浅色卡片风 UI 设计系统：颜色、圆角、字体、按钮/面板/输入框主题统一于此。

const BG_PANEL: Color = Color("#FFFDF9")
const BG_PANEL_SOFT: Color = Color("#F8F4EC")
const BG_CARD: Color = Color("#FFFFFF")
const BG_HOVER: Color = Color("#F4F0E7")
const TEXT_MAIN: Color = Color("#263746")
const TEXT_SUB: Color = Color("#667787")
const TEXT_MUTED: Color = Color("#96A3AE")
const ACCENT: Color = Color("#2F8F7B")
const ACCENT_DEEP: Color = Color("#1F7563")
const ACCENT_SOFT: Color = Color("#DFF2EB")
const BLUE: Color = Color("#4A8FD9")
const BLUE_SOFT: Color = Color("#E4EEFB")
const ORANGE: Color = Color("#E4572E")
const ORANGE_SOFT: Color = Color("#FDE5DC")
const GOLD: Color = Color("#D9A21F")
const GOLD_SOFT: Color = Color("#FAF0D2")
const DANGER: Color = Color("#C94B4B")
const BORDER: Color = Color("#E7E0D4")
const BORDER_STRONG: Color = Color("#D5CCBD")
const SHADOW: Color = Color(0.16, 0.21, 0.27, 0.12)
const WHITE: Color = Color("#FFFFFF")


static func build_theme() -> Theme:
	var th: Theme = Theme.new()
	th.default_font = FontBook.regular()
	th.default_font_size = 15
	# Label 默认
	th.set_color("font_color", "Label", TEXT_MAIN)
	th.set_font("font", "Label", FontBook.regular())
	th.set_font_size("font_size", "Label", 15)
	# Button
	_set_button_theme(th, "Button", "default")
	th.set_font("font", "Button", FontBook.medium())
	th.set_font_size("font_size", "Button", 14)
	# OptionButton
	th.set_font("font", "OptionButton", FontBook.medium())
	th.set_font_size("font_size", "OptionButton", 14)
	th.set_stylebox("normal", "OptionButton", _btn_box(Color("#FFFFFF"), BORDER_STRONG, 10, 12, 7))
	th.set_stylebox("hover", "OptionButton", _btn_box(Color("#F8F5EF"), Color("#C9BFAF"), 10, 12, 7))
	th.set_stylebox("pressed", "OptionButton", _btn_box(ACCENT_SOFT, Color("#9ACDBF"), 10, 12, 7))
	th.set_stylebox("focus", "OptionButton", _btn_box(Color(1, 1, 1, 0.0), Color("#8FC4B5"), 10, 12, 7))
	th.set_stylebox("disabled", "OptionButton", _btn_box(Color("#F5F2EC"), Color("#E8E2D8"), 10, 12, 7))
	th.set_color("font_color", "OptionButton", TEXT_MAIN)
	th.set_color("font_hover_color", "OptionButton", TEXT_MAIN)
	th.set_color("font_pressed_color", "OptionButton", ACCENT_DEEP)
	th.set_color("font_focus_color", "OptionButton", TEXT_MAIN)
	th.set_color("font_disabled_color", "OptionButton", TEXT_MUTED)
	# PopupMenu（OptionButton 下拉）
	th.set_stylebox("panel", "PopupMenu", _panel_box(Color("#FFFDF9"), 14, BORDER_STRONG, 1, 8, true))
	th.set_stylebox("hover", "PopupMenu", flat_box(ACCENT_SOFT, 8, 8, 6))
	th.set_color("font_color", "PopupMenu", TEXT_MAIN)
	th.set_color("font_hover_color", "PopupMenu", ACCENT_DEEP)
	th.set_font("font", "PopupMenu", FontBook.regular())
	th.set_font_size("font_size", "PopupMenu", 14)
	# LineEdit
	th.set_font("font", "LineEdit", FontBook.regular())
	th.set_font_size("font_size", "LineEdit", 15)
	th.set_stylebox("normal", "LineEdit", _line_edit_box(Color("#F9F6F0"), Color("#E1D9CC")))
	th.set_stylebox("focus", "LineEdit", _line_edit_box(Color("#FFFFFF"), ACCENT))
	th.set_stylebox("read_only", "LineEdit", _line_edit_box(Color("#F3F0EA"), Color("#E8E2D8")))
	th.set_color("font_color", "LineEdit", TEXT_MAIN)
	th.set_color("font_placeholder_color", "LineEdit", Color("#9AA6B0"))
	th.set_color("caret_color", "LineEdit", ACCENT_DEEP)
	th.set_color("selection_color", "LineEdit", Color(0.18, 0.56, 0.48, 0.24))
	# TextEdit (multi-line)
	th.set_font("font", "TextEdit", FontBook.regular())
	th.set_font_size("font_size", "TextEdit", 14)
	th.set_stylebox("normal", "TextEdit", _line_edit_box(Color("#F9F6F0"), Color("#E1D9CC"), 8))
	th.set_stylebox("focus", "TextEdit", _line_edit_box(Color("#FFFFFF"), ACCENT, 8))
	th.set_color("font_color", "TextEdit", TEXT_MAIN)
	th.set_color("font_placeholder_color", "TextEdit", Color("#9AA6B0"))
	th.set_color("caret_color", "TextEdit", ACCENT_DEEP)
	# PanelContainer
	th.set_stylebox("panel", "PanelContainer", panel_box())
	# HSlider
	th.set_stylebox("slider", "HSlider", flat_box(Color("#EAE4D9"), 4, 0, 4))
	th.set_stylebox("grabber_area", "HSlider", flat_box(ACCENT, 4, 0, 4))
	th.set_stylebox("grabber_area_highlight", "HSlider", flat_box(Color("#48AD96"), 4, 0, 4))
	# ProgressBar
	th.set_stylebox("background", "ProgressBar", flat_box(Color("#EFE9DF"), 5, 0, 5))
	th.set_stylebox("fill", "ProgressBar", flat_box(ACCENT, 5, 0, 5))
	th.set_color("font_color", "ProgressBar", TEXT_MAIN)
	th.set_font_size("font_size", "ProgressBar", 13)
	# TooltipPanel / TooltipLabel
	th.set_stylebox("panel", "TooltipPanel", _panel_box(Color("#283746"), 10, Color("#283746"), 0, 10, false))
	th.set_color("font_color", "TooltipLabel", Color("#FFFDF8"))
	th.set_font_size("font_size", "TooltipLabel", 13)
	return th


static func _set_button_theme(th: Theme, type_name: String, variant: String) -> void:
	var normal: StyleBoxFlat = _btn_box(Color("#FFFFFF"), BORDER_STRONG, 10, 14, 7)
	var hover: StyleBoxFlat = _btn_box(Color("#F7F4ED"), Color("#C7BCA9"), 10, 14, 7)
	var pressed: StyleBoxFlat = _btn_box(ACCENT_SOFT, Color("#8CC4B5"), 10, 14, 7)
	var disabled: StyleBoxFlat = _btn_box(Color("#F4F1EA"), Color("#E9E3D9"), 10, 14, 7)
	var focus: StyleBoxFlat = _btn_box(Color(1, 1, 1, 0.0), Color("#8FC4B5"), 10, 14, 7)
	th.set_stylebox("normal", type_name, normal)
	th.set_stylebox("hover", type_name, hover)
	th.set_stylebox("pressed", type_name, pressed)
	th.set_stylebox("disabled", type_name, disabled)
	th.set_stylebox("focus", type_name, focus)
	th.set_color("font_color", type_name, TEXT_MAIN)
	th.set_color("font_hover_color", type_name, TEXT_MAIN)
	th.set_color("font_pressed_color", type_name, ACCENT_DEEP)
	th.set_color("font_focus_color", type_name, TEXT_MAIN)
	th.set_color("font_hover_pressed_color", type_name, ACCENT_DEEP)
	th.set_color("font_disabled_color", type_name, Color("#A8AFB6"))


static func flat_box(bg: Color, radius: int = 10, pad_h: int = 12, pad_v: int = 6, border_color: Color = Color(0, 0, 0, 0), border_width: int = 0) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.corner_radius_top_left = radius
	sb.corner_radius_top_right = radius
	sb.corner_radius_bottom_left = radius
	sb.corner_radius_bottom_right = radius
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	sb.border_color = border_color
	sb.border_width_left = border_width
	sb.border_width_right = border_width
	sb.border_width_top = border_width
	sb.border_width_bottom = border_width
	return sb


static func _btn_box(bg: Color, border: Color, radius: int = 10, pad_h: int = 14, pad_v: int = 7) -> StyleBoxFlat:
	var sb: StyleBoxFlat = flat_box(bg, radius, pad_h, pad_v, border, 1)
	sb.anti_aliasing = true
	return sb


static func _line_edit_box(bg: Color, border: Color, radius: int = 11) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.corner_radius_top_left = radius
	sb.corner_radius_top_right = radius
	sb.corner_radius_bottom_left = radius
	sb.corner_radius_bottom_right = radius
	sb.border_color = border
	sb.border_width_left = 1
	sb.border_width_right = 1
	sb.border_width_top = 1
	sb.border_width_bottom = 1
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	sb.anti_aliasing = true
	return sb


static func panel_box(bg: Color = BG_PANEL, radius: int = 18, border: Color = BORDER, border_width: int = 1, margin: int = 16, shadow: bool = true) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.corner_radius_top_left = radius
	sb.corner_radius_top_right = radius
	sb.corner_radius_bottom_left = radius
	sb.corner_radius_bottom_right = radius
	sb.border_color = border
	sb.border_width_left = border_width
	sb.border_width_right = border_width
	sb.border_width_top = border_width
	sb.border_width_bottom = border_width
	sb.content_margin_left = margin
	sb.content_margin_right = margin
	sb.content_margin_top = margin
	sb.content_margin_bottom = margin
	sb.anti_aliasing = true
	if shadow:
		sb.shadow_color = SHADOW
		sb.shadow_size = 12
		sb.shadow_offset = Vector2(0, 4)
	return sb


static func _panel_box(bg: Color, radius: int, border: Color, border_width: int, margin: int, shadow: bool) -> StyleBoxFlat:
	return panel_box(bg, radius, border, border_width, margin, shadow)


static func make_label(text: String, size: int = 15, color: Color = TEXT_MAIN, role: String = "regular") -> Label:
	var lbl: Label = Label.new()
	lbl.text = text
	lbl.add_theme_font_override("font", FontBook.for_role(role))
	lbl.add_theme_font_size_override("font_size", size)
	lbl.add_theme_color_override("font_color", color)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return lbl


static func make_wrapped_label(text: String, size: int = 14, color: Color = TEXT_SUB, role: String = "regular") -> Label:
	var lbl: Label = make_label(text, size, color, role)
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return lbl


static func make_button(text: String, variant: String = "default", font_size: int = 14, min_width: int = 0) -> Button:
	var btn: Button = Button.new()
	btn.text = text
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.add_theme_font_override("font", FontBook.medium())
	btn.add_theme_font_size_override("font_size", font_size)
	if min_width > 0:
		btn.custom_minimum_size.x = min_width
	apply_button_variant(btn, variant)
	return btn


static func apply_button_variant(btn: Button, variant: String) -> void:
	if btn == null:
		return
	match variant:
		"primary":
			btn.add_theme_stylebox_override("normal", _btn_box(ACCENT, ACCENT, 10, 14, 8))
			btn.add_theme_stylebox_override("hover", _btn_box(Color("#3AA28C"), Color("#3AA28C"), 10, 14, 8))
			btn.add_theme_stylebox_override("pressed", _btn_box(ACCENT_DEEP, ACCENT_DEEP, 10, 14, 8))
			btn.add_theme_stylebox_override("focus", _btn_box(Color(1, 1, 1, 0), Color("#8FC4B5"), 10, 14, 8))
			_set_font_colors(btn, WHITE, WHITE, WHITE, Color("#D8E8E2"))
		"orange":
			btn.add_theme_stylebox_override("normal", _btn_box(ORANGE, ORANGE, 10, 14, 8))
			btn.add_theme_stylebox_override("hover", _btn_box(Color("#EE6B43"), Color("#EE6B43"), 10, 14, 8))
			btn.add_theme_stylebox_override("pressed", _btn_box(Color("#C44822"), Color("#C44822"), 10, 14, 8))
			btn.add_theme_stylebox_override("focus", _btn_box(Color(1, 1, 1, 0), Color("#F4A88F"), 10, 14, 8))
			_set_font_colors(btn, WHITE, WHITE, WHITE, Color("#F2D6CB"))
		"blue":
			btn.add_theme_stylebox_override("normal", _btn_box(BLUE, BLUE, 10, 14, 8))
			btn.add_theme_stylebox_override("hover", _btn_box(Color("#5E9DE2"), Color("#5E9DE2"), 10, 14, 8))
			btn.add_theme_stylebox_override("pressed", _btn_box(Color("#3978BF"), Color("#3978BF"), 10, 14, 8))
			btn.add_theme_stylebox_override("focus", _btn_box(Color(1, 1, 1, 0), Color("#A8CAF0"), 10, 14, 8))
			_set_font_colors(btn, WHITE, WHITE, WHITE, Color("#D7E5F6"))
		"ghost":
			btn.add_theme_stylebox_override("normal", _btn_box(Color(1, 1, 1, 0), Color(0, 0, 0, 0), 10, 12, 7))
			btn.add_theme_stylebox_override("hover", _btn_box(Color("#EDF4F0"), Color(0, 0, 0, 0), 10, 12, 7))
			btn.add_theme_stylebox_override("pressed", _btn_box(ACCENT_SOFT, Color(0, 0, 0, 0), 10, 12, 7))
			btn.add_theme_stylebox_override("focus", _btn_box(Color(1, 1, 1, 0), Color("#8FC4B5"), 10, 12, 7))
			_set_font_colors(btn, ACCENT_DEEP, ACCENT_DEEP, ACCENT_DEEP, Color("#A8AFB6"))
		"soft":
			btn.add_theme_stylebox_override("normal", _btn_box(Color("#F4F0E8"), Color("#ECE5DA"), 10, 13, 7))
			btn.add_theme_stylebox_override("hover", _btn_box(Color("#ECE7DD"), Color("#DDD3C3"), 10, 13, 7))
			btn.add_theme_stylebox_override("pressed", _btn_box(ACCENT_SOFT, Color("#A8D3C6"), 10, 13, 7))
			btn.add_theme_stylebox_override("focus", _btn_box(Color(1, 1, 1, 0), Color("#8FC4B5"), 10, 13, 7))
			_set_font_colors(btn, TEXT_MAIN, TEXT_MAIN, ACCENT_DEEP, Color("#A8AFB6"))
		"chip":
			btn.add_theme_stylebox_override("normal", _btn_box(Color("#FFFFFF"), Color("#E4DCCF"), 15, 11, 5))
			btn.add_theme_stylebox_override("hover", _btn_box(Color("#F8F4EC"), Color("#D4C9B8"), 15, 11, 5))
			btn.add_theme_stylebox_override("pressed", _btn_box(ACCENT_SOFT, Color("#7FBDAE"), 15, 11, 5))
			btn.add_theme_stylebox_override("focus", _btn_box(Color(1, 1, 1, 0), Color("#8FC4B5"), 15, 11, 5))
			_set_font_colors(btn, TEXT_SUB, TEXT_MAIN, ACCENT_DEEP, Color("#A8AFB6"))
		"remember":
			btn.add_theme_stylebox_override("normal", _btn_box(Color("#BFE9D9"), Color("#4AAE92"), 11, 14, 8))
			btn.add_theme_stylebox_override("hover", _btn_box(Color("#ABE1CD"), Color("#2F8F7B"), 11, 14, 8))
			btn.add_theme_stylebox_override("pressed", _btn_box(Color("#96D8C1"), Color("#1F7563"), 11, 14, 8))
			btn.add_theme_stylebox_override("disabled", _btn_box(Color("#F2F0EA"), Color("#E6E0D5"), 11, 14, 8))
			_set_font_colors(btn, Color("#0F5A4A"), Color("#0F5A4A"), Color("#0B493C"), Color("#A8AFB6"))
		"fuzzy":
			btn.add_theme_stylebox_override("normal", _btn_box(Color("#FBE4A8"), Color("#D7A63C"), 11, 14, 8))
			btn.add_theme_stylebox_override("hover", _btn_box(Color("#F7D98B"), Color("#C79224"), 11, 14, 8))
			btn.add_theme_stylebox_override("pressed", _btn_box(Color("#F2CB6E"), Color("#B4811A"), 11, 14, 8))
			btn.add_theme_stylebox_override("disabled", _btn_box(Color("#F2F0EA"), Color("#E6E0D5"), 11, 14, 8))
			_set_font_colors(btn, Color("#714B0C"), Color("#714B0C"), Color("#5D3D08"), Color("#A8AFB6"))
		"forgot":
			btn.add_theme_stylebox_override("normal", _btn_box(Color("#FAD0C5"), Color("#DA7C63"), 11, 14, 8))
			btn.add_theme_stylebox_override("hover", _btn_box(Color("#F6BEB0"), Color("#C9634A"), 11, 14, 8))
			btn.add_theme_stylebox_override("pressed", _btn_box(Color("#F0AA99"), Color("#B85138"), 11, 14, 8))
			btn.add_theme_stylebox_override("disabled", _btn_box(Color("#F2F0EA"), Color("#E6E0D5"), 11, 14, 8))
			_set_font_colors(btn, Color("#832912"), Color("#832912"), Color("#6F200D"), Color("#A8AFB6"))
		_:
			pass


static func _set_font_colors(btn: Button, normal: Color, hover: Color, pressed: Color, disabled: Color) -> void:
	btn.add_theme_color_override("font_color", normal)
	btn.add_theme_color_override("font_hover_color", hover)
	btn.add_theme_color_override("font_pressed_color", pressed)
	btn.add_theme_color_override("font_focus_color", hover)
	btn.add_theme_color_override("font_hover_pressed_color", pressed)
	btn.add_theme_color_override("font_disabled_color", disabled)


static func make_pill(text: String, fg: Color, bg: Color, font_size: int = 12, pad_h: int = 10, pad_v: int = 4) -> PanelContainer:
	var pc: PanelContainer = PanelContainer.new()
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb: StyleBoxFlat = flat_box(bg, 12, pad_h, pad_v)
	pc.add_theme_stylebox_override("panel", sb)
	var lbl: Label = make_label(text, font_size, fg, "medium")
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pc.add_child(lbl)
	return pc


static func make_card_panel(bg: Color = BG_CARD, radius: int = 14, margin: int = 14, border: Color = BORDER, shadow: bool = false) -> PanelContainer:
	var pc: PanelContainer = PanelContainer.new()
	pc.add_theme_stylebox_override("panel", panel_box(bg, radius, border, 1, margin, shadow))
	return pc


static func make_option(items: Array[String], selected_idx: int = 0) -> OptionButton:
	var ob: OptionButton = OptionButton.new()
	ob.focus_mode = Control.FOCUS_NONE
	ob.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	ob.add_theme_font_override("font", FontBook.medium())
	ob.add_theme_font_size_override("font_size", 14)
	for it: String in items:
		ob.add_item(it)
	if selected_idx >= 0 and selected_idx < ob.item_count:
		ob.select(selected_idx)
	return ob


static func make_separator(color: Color = BORDER) -> ColorRect:
	var line: ColorRect = ColorRect.new()
	line.color = color
	line.custom_minimum_size = Vector2(0, 1)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return line


static func apply_status_badge(pill: PanelContainer, status: String) -> void:
	if pill == null:
		return
	var lbl: Label = pill.get_child(0) as Label
	if lbl != null:
		lbl.text = StatusMap.label(status)
		lbl.add_theme_color_override("font_color", StatusMap.deep_color(status))
	pill.add_theme_stylebox_override("panel", flat_box(StatusMap.soft_color(status), 12, 10, 4))


## 无头布局审计：在 1600x900 逻辑坐标系检查可见控件是否出现文字溢出、越界或压扁。
## 只报告真实问题，用于自测和截图前预检，不依赖渲染。
static func audit_visible_controls(root: Node, vp_size: Vector2, named_panels: Array[String]) -> Array[String]:
	var issues: Array[String] = []
	if root == null:
		return issues
	_audit_walk(root, vp_size, named_panels, issues)
	return issues


static func _audit_walk(node: Node, vp_size: Vector2, named_panels: Array[String], issues: Array[String]) -> void:
	if node is CanvasItem and not (node as CanvasItem).visible:
		return
	if node is Control:
		var c: Control = node as Control
		if c.is_visible_in_tree():
			var rect: Rect2 = c.get_global_rect()
			var tag_name: String = "%s(%s)" % [str(c.name), c.get_class()]
			if c is Button:
				var btn: Button = c as Button
				if btn.text.strip_edges() != "":
					var fs: int = btn.get_theme_font_size("font_size")
					var f: Font = btn.get_theme_font("font")
					if f == null:
						f = FontBook.medium()
					var tw: float = f.get_string_size(btn.text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fs).x
					var pad: float = 24.0
					if btn.size.x < tw + pad - 1.0:
						issues.append("BUTTON_TEXT_OVERFLOW %s text='%s' need=%.1f width=%.1f" % [tag_name, btn.text, tw + pad, btn.size.x])
					if btn.size.x < 8.0 or btn.size.y < 8.0:
						issues.append("BUTTON_TINY %s size=%s" % [tag_name, str(btn.size)])
			elif c is Label:
				var lbl: Label = c as Label
				if lbl.text.strip_edges() != "" and lbl.autowrap_mode == TextServer.AUTOWRAP_OFF and not lbl.clip_text:
					var fs2: int = lbl.get_theme_font_size("font_size")
					var f2: Font = lbl.get_theme_font("font")
					if f2 == null:
						f2 = FontBook.regular()
					var tw2: float = f2.get_string_size(lbl.text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fs2).x
					if lbl.size.x > 1.0 and tw2 > lbl.size.x + 2.0:
						issues.append("LABEL_TEXT_OVERFLOW %s text='%s' need=%.1f width=%.1f" % [tag_name, lbl.text, tw2, lbl.size.x])
			elif c is OptionButton:
				var ob: OptionButton = c as OptionButton
				var sel: int = ob.selected
				if sel >= 0 and sel < ob.item_count:
					var item_text: String = ob.get_item_text(sel)
					var fs3: int = ob.get_theme_font_size("font_size")
					var f3: Font = ob.get_theme_font("font")
					if f3 == null:
						f3 = FontBook.medium()
					var tw3: float = f3.get_string_size(item_text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fs3).x + 34.0
					if ob.size.x < tw3 - 1.0:
						issues.append("OPTION_TEXT_OVERFLOW %s text='%s' need=%.1f width=%.1f" % [tag_name, item_text, tw3, ob.size.x])
			# 重要交互控件必须在 1600x900 视口内，且在所属命名面板内（滚动区域除外）
			if c is BaseButton or c is OptionButton:
				var anc: Node = c.get_parent()
				var in_scroll: bool = false
				var panel_anc: Control = null
				while anc != null:
					if anc is ScrollContainer:
						in_scroll = true
					if anc is PanelContainer and named_panels.has(str(anc.name)):
						panel_anc = anc as PanelContainer
						break
					anc = anc.get_parent()
				if not in_scroll and (rect.position.x < -1.0 or rect.position.y < -1.0 or rect.end.x > vp_size.x + 1.0 or rect.end.y > vp_size.y + 1.0):
					issues.append("CONTROL_OUTSIDE_VIEWPORT %s rect=%s" % [tag_name, str(rect)])
				if panel_anc != null and not in_scroll:
					var pr: Rect2 = panel_anc.get_global_rect()
					if not pr.grow(1.5).encloses(rect):
						issues.append("CONTROL_OUTSIDE_PANEL %s in=%s rect=%s panel=%s" % [tag_name, str(panel_anc.name), str(rect), str(pr)])
	for child: Node in node.get_children():
		_audit_walk(child, vp_size, named_panels, issues)
