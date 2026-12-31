class_name Platform
extends RefCounted

## 运行平台判定集中入口：Web 版与桌面版共用同一套场景/逻辑，仅按平台降级
## 本地目录扫描、桌面能力按钮与 Orca 同步；自测可用 web_mode_override 模拟 Web。

static var web_mode_override: Variant = null


static func is_web() -> bool:
	if web_mode_override != null:
		return bool(web_mode_override)
	return OS.has_feature("web")


## 导出包（Web 或桌面导出）使用 user://data；源码从编辑器运行时继续用工程 data/。
static func uses_user_data_dir() -> bool:
	if OS.has_feature("web"):
		return true
	return not OS.has_feature("editor")
