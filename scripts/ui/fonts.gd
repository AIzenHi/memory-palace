class_name FontBook
extends RefCounted

## 中文字体统一入口：内嵌 NotoSansSC 子集（覆盖 GB2312 全部 6763 汉字 + 源码/种子字符）。
## 优先走 Godot 资源加载（导出 PCK 时 `.fontdata` 会被打包，load() 在 Web 上同样可靠）；
## 只有未导入的纯目录调试环境才回退到 load_dynamic_font。
## fallbacks 第一顺位是独立实例化的内嵌子集 FontFile，桌面端再追加 SystemFont 兜底；
## Web 端不依赖 SystemFont，避免浏览器沙箱内满屏豆腐块。

const REGULAR_FILE: String = "NotoSansSC-Regular.ttf"
const MEDIUM_FILE: String = "NotoSansSC-Medium.ttf"
const BOLD_FILE: String = "NotoSansSC-Bold.ttf"
const FALLBACK_FILE: String = "NotoSansSC-Regular.ttf"
const FONT_DIR: String = "res://assets/fonts/"

static var _cache: Dictionary = {}
static var _fallback: Font = null
static var _last_error: String = ""


static func reset_cache() -> void:
	_cache = {}
	_fallback = null
	_last_error = ""


static func _system_fallback() -> Font:
	var sf: SystemFont = SystemFont.new()
	sf.font_names = PackedStringArray(["Microsoft YaHei", "SimHei"])
	sf.font_weight = 500
	sf.allow_system_fallback = true
	return sf


## 独立 FontFile 回退实例：复制内嵌子集的二进制数据，避免与主字体共享同一资源实例形成循环。
static func fallback_font() -> Font:
	if _fallback != null:
		return _fallback
	var res_path: String = FONT_DIR + FALLBACK_FILE
	var loaded: FontFile = null
	if ResourceLoader.exists(res_path):
		var res: Resource = load(res_path)
		if res is FontFile:
			var base: FontFile = res as FontFile
			var copy: FontFile = FontFile.new()
			copy.data = base.data
			if not copy.data.is_empty():
				loaded = copy
		elif res is Font:
			_fallback = res
			return _fallback
	if loaded == null:
		var dyn: FontFile = FontFile.new()
		var abs_path: String = ProjectSettings.globalize_path(res_path)
		var err: int = dyn.load_dynamic_font(abs_path)
		if err == OK and not dyn.data.is_empty():
			loaded = dyn
		else:
			_last_error = "fallback load failed: %s (%d)" % [res_path, err]
	if loaded == null:
		_fallback = _system_fallback()
		return _fallback
	if not Platform.is_web():
		loaded.fallbacks = [_system_fallback()]
	_fallback = loaded
	return _fallback


static func _build_fallbacks() -> Array[Font]:
	var out: Array[Font] = []
	var embedded: Font = fallback_font()
	if embedded != null:
		out.append(embedded)
	if not Platform.is_web():
		out.append(_system_fallback())
	return out


static func _load_font_file(file_name: String) -> Font:
	if _cache.has(file_name):
		return _cache[file_name] as Font
	var res_path: String = FONT_DIR + file_name
	var font: Font = null
	if ResourceLoader.exists(res_path):
		var res: Resource = load(res_path)
		if res is Font:
			font = res as Font
	if font == null:
		# 仅用于未导入资源的纯目录调试：编辑器构建的原始 TTF 回退。
		var abs_path: String = ProjectSettings.globalize_path(res_path)
		var ff: FontFile = FontFile.new()
		var err: int = ff.load_dynamic_font(abs_path)
		if err == OK and not ff.data.is_empty():
			font = ff
		else:
			_last_error = "font load failed: %s (%d)" % [res_path, err]
			_cache[file_name] = fallback_font()
			return fallback_font()
	font.fallbacks = _build_fallbacks()
	_cache[file_name] = font
	return font


static func regular() -> Font:
	return _load_font_file(REGULAR_FILE)


static func medium() -> Font:
	return _load_font_file(MEDIUM_FILE)


static func bold() -> Font:
	return _load_font_file(BOLD_FILE)


static func for_role(role: String) -> Font:
	match role:
		"regular":
			return regular()
		"medium":
			return medium()
		"bold":
			return bold()
		_:
			return regular()


static func label_font() -> Font:
	return bold()


static func last_error() -> String:
	return _last_error


## 是否存在内嵌的 CJK 子集 FontFile 回退（Web 上也可靠，不依赖 SystemFont）。
static func has_cjk_fallback(font: Font) -> bool:
	if font == null:
		return false
	var fbs: Array[Font] = font.fallbacks
	for f: Font in fbs:
		if f is FontFile:
			var ff: FontFile = f as FontFile
			if not ff.data.is_empty() and ff.has_char("记".unicode_at(0)):
				return true
	return false


## 是否存在桌面 SystemFont 第二顺位回退（Web 端要求不依赖它）。
static func has_system_fallback(font: Font) -> bool:
	if font == null:
		return false
	var fbs: Array[Font] = font.fallbacks
	for f: Font in fbs:
		if f is SystemFont:
			var names: PackedStringArray = (f as SystemFont).font_names
			if names.has("Microsoft YaHei") and names.has("SimHei"):
				return true
	return false


static func measure(text: String, size: int, role: String = "regular") -> Vector2:
	var f: Font = for_role(role)
	return f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, size)


static func text_renders_nonempty(text: String, size: int = 18) -> bool:
	if text.is_empty():
		return false
	var f: Font = regular()
	var sz: Vector2 = f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, size)
	return sz.x > 0.0 and sz.y > 0.0
