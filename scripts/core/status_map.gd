class_name StatusMap
extends RefCounted

## 7 种归一化状态：中文名、颜色、外部状态（Orca）映射规则集中在此。

const STATUS_ORDER: Array[String] = [
	"idea", "active", "waiting", "blocked_you", "done", "paused", "archived",
]

const STATUS_DEFS: Dictionary = {
	"idea": {
		"label": "构想",
		"english": "IDEA",
		"color": "#5B8FD9",
		"soft": "#E3EEFC",
		"deep": "#2F67B2",
		"description": "还在蓝图阶段的点子，只有地基与木架。",
	},
	"active": {
		"label": "推进中",
		"english": "ACTIVE",
		"color": "#2F9B82",
		"soft": "#DDF3EC",
		"deep": "#1E7561",
		"description": "正在施工推进，塔吊与脚手架可见。",
	},
	"waiting": {
		"label": "等待外部",
		"english": "WAITING",
		"color": "#D49A2A",
		"soft": "#FBF0D7",
		"deep": "#9F7118",
		"description": "卡在外部依赖或额度，等待信号灯呼吸。",
	},
	"blocked_you": {
		"label": "等你拍板",
		"english": "NEEDS YOU",
		"color": "#E4572E",
		"soft": "#FDE3D9",
		"deep": "#B33A18",
		"description": "需要你试玩、复核或拍板，橙色信标正在闪。",
	},
	"done": {
		"label": "已完成",
		"english": "DONE",
		"color": "#D9A21F",
		"soft": "#F9EFD0",
		"deep": "#A37410",
		"description": "已竣工，挂上彩旗与金色顶饰。",
	},
	"paused": {
		"label": "已暂停",
		"english": "PAUSED",
		"color": "#7F8A99",
		"soft": "#E8ECF0",
		"deep": "#596371",
		"description": "暂时停工，建筑整体灰化降饱和。",
	},
	"archived": {
		"label": "已归档",
		"english": "ARCHIVED",
		"color": "#9A8FA7",
		"soft": "#EEE9F2",
		"deep": "#6F637D",
		"description": "收进档案箱的旧项目，退回低饱和紫灰色。",
	},
}

const NEEDS_OWNER_KEYWORDS: Array[String] = ["试玩", "拍板", "复核", "你确认"]

## 外部状态映射表：Orca status 小写值 -> 归一化状态。
const ORCA_STATUS_MAP: Dictionary = {
	"in_progress": "active",
	"in progress": "active",
	"active": "active",
	"doing": "active",
	"needs-you": "blocked_you",
	"needs_you": "blocked_you",
	"needs you": "blocked_you",
	"blocked": "blocked_you",
	"waiting": "waiting",
	"done": "done",
	"completed": "done",
	"complete": "done",
	"idea": "idea",
	"todo": "idea",
	"planned": "idea",
	"paused": "paused",
	"archived": "archived",
}


static func is_valid(status: String) -> bool:
	return STATUS_DEFS.has(status)


static func label(status: String) -> String:
	var def: Dictionary = STATUS_DEFS.get(status, STATUS_DEFS["idea"]) as Dictionary
	return str(def.get("label", "构想"))


static func english(status: String) -> String:
	var def: Dictionary = STATUS_DEFS.get(status, STATUS_DEFS["idea"]) as Dictionary
	return str(def.get("english", "IDEA"))


static func color(status: String) -> Color:
	var def: Dictionary = STATUS_DEFS.get(status, STATUS_DEFS["idea"]) as Dictionary
	return Color(str(def.get("color", "#5B8FD9")))


static func soft_color(status: String) -> Color:
	var def: Dictionary = STATUS_DEFS.get(status, STATUS_DEFS["idea"]) as Dictionary
	return Color(str(def.get("soft", "#E3EEFC")))


static func deep_color(status: String) -> Color:
	var def: Dictionary = STATUS_DEFS.get(status, STATUS_DEFS["idea"]) as Dictionary
	return Color(str(def.get("deep", "#2F67B2")))


static func description(status: String) -> String:
	var def: Dictionary = STATUS_DEFS.get(status, STATUS_DEFS["idea"]) as Dictionary
	return str(def.get("description", ""))


static func priority_rank(status: String) -> int:
	match status:
		"active":
			return 0
		"blocked_you":
			return 1
		"waiting":
			return 2
		"idea":
			return 3
		"paused":
			return 4
		"done":
			return 5
		"archived":
			return 6
		_:
			return 9


static func map_orca_status(raw_status: String, context_text: String = "") -> String:
	var key: String = raw_status.strip_edges().to_lower()
	if key == "waiting":
		for kw: String in NEEDS_OWNER_KEYWORDS:
			if context_text.contains(kw):
				return "blocked_you"
		return "waiting"
	if key == "done" or key == "completed" or key == "complete":
		return "done"
	return str(ORCA_STATUS_MAP.get(key, "waiting"))


static func orca_status_cn(raw_status: String, mapped: String = "") -> String:
	var key: String = raw_status.strip_edges().to_lower()
	match key:
		"in_progress", "in progress":
			return "进行中"
		"needs-you", "needs_you", "needs you":
			return "等你处理"
		"waiting":
			return "等待中"
		"done", "completed":
			return "已完成"
		"todo", "idea":
			return "待开始"
		_:
			return label(mapped) if is_valid(mapped) else "等待中"
