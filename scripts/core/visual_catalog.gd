class_name VisualCatalog
extends RefCounted

## 项目类型（kind）与建筑外观配置表：BuildingVisual 按 form 驱动程序化组合，
## 新增类型或造型只需在这里加配置，不在业务代码里堆 if 链。

const KIND_ORDER: Array[String] = ["game", "software", "tool", "study", "knowledge", "content", "landmark"]

const KINDS: Dictionary = {
	"game": {
		"label": "游戏项目",
		"short": "游戏",
		"english": "GAME",
		"style": "game_tower",
		"district": "games",
		"blurb": "可玩的游戏与互动原型",
	},
	"software": {
		"label": "软件代码",
		"short": "软件",
		"english": "SOFTWARE",
		"style": "software_slab",
		"district": "tools",
		"blurb": "应用、脚本与工程代码",
	},
	"tool": {
		"label": "工具工坊",
		"short": "工具",
		"english": "TOOL",
		"style": "tool_workshop",
		"district": "tools",
		"blurb": "编辑器、改造器与效率工具",
	},
	"study": {
		"label": "知识学府",
		"short": "学习",
		"english": "STUDY",
		"style": "study_academy",
		"district": "study",
		"blurb": "课程、知识与技能计划",
	},
	"knowledge": {
		"label": "知识宫殿",
		"short": "知识",
		"english": "KNOWLEDGE",
		"style": "knowledge_hall",
		"district": "study",
		"blurb": "结构化知识与记忆卡",
	},
	"content": {
		"label": "内容创作坊",
		"short": "内容",
		"english": "CONTENT",
		"style": "content_studio",
		"district": "content",
		"blurb": "写作、漫画、视频与 IP",
	},
	"landmark": {
		"label": "城市地标",
		"short": "地标",
		"english": "LANDMARK",
		"style": "city_hall",
		"district": "civic",
		"blurb": "市政厅、记忆钟楼与图书馆",
	},
}

## form 驱动建筑视觉：维度、配色、屋顶、附加细节全在表里。
const STYLES: Dictionary = {
	"game_tower": {
		"form": "tower",
		"body": "#F8EDD8", "trim": "#FFF9EF", "roof": "#5B9E96", "accent": "#E8A967",
		"window": "#FFE7A9", "plinth": "#E6D9C3", "width": 2.0, "depth": 1.8, "base_h": 1.55,
		"floors": 3, "roof_type": "gable", "roof_h": 0.72, "select_radius": 1.65,
		"extras": ["antenna", "roof_tank"],
	},
	"game_pagoda": {
		"form": "pagoda",
		"body": "#F5E8D0", "trim": "#FFF9EF", "roof": "#4D8B84", "accent": "#C96B54",
		"window": "#FFDFA0", "plinth": "#DCC9AA", "width": 2.0, "depth": 1.9, "base_h": 1.3,
		"floors": 4, "roof_type": "pagoda", "roof_h": 0.5, "select_radius": 1.7,
		"extras": ["lanterns", "finial"],
	},
	"game_arcade": {
		"form": "arcade",
		"body": "#DEDAF6", "trim": "#FFFFFF", "roof": "#D7768F", "accent": "#5AB6C8",
		"window": "#FFE3B0", "plinth": "#C9C3E2", "width": 2.1, "depth": 1.85, "base_h": 1.45,
		"floors": 2, "roof_type": "dome_cap", "roof_h": 0.62, "select_radius": 1.7,
		"extras": ["marquee", "neon_dots"],
	},
	"game_loft": {
		"form": "loft",
		"body": "#F4E1D2", "trim": "#FFF8F0", "roof": "#7D9CA8", "accent": "#E4B45F",
		"window": "#FFE4AA", "plinth": "#D9C3AF", "width": 2.05, "depth": 1.8, "base_h": 1.05,
		"floors": 2, "roof_type": "gable", "roof_h": 0.66, "select_radius": 1.65,
		"extras": ["big_window", "skylight", "antenna"],
	},
	"software_slab": {
		"form": "slab",
		"body": "#D9E7F2", "trim": "#FFFFFF", "roof": "#607D96", "accent": "#7FB5D6",
		"window": "#A9D8EE", "plinth": "#C8D5DF", "width": 2.0, "depth": 1.75, "base_h": 1.9,
		"floors": 4, "roof_type": "flat", "roof_h": 0.22, "select_radius": 1.65,
		"extras": ["roof_garden", "sign_band"],
	},
	"tool_workshop": {
		"form": "workshop",
		"body": "#EBC8A8", "trim": "#FFF4E4", "roof": "#B96E4D", "accent": "#D89A5D",
		"window": "#FFE2A6", "plinth": "#C9A17F", "width": 2.1, "depth": 1.85, "base_h": 1.35,
		"floors": 2, "roof_type": "sawtooth", "roof_h": 0.62, "select_radius": 1.7,
		"extras": ["chimney", "gear_sign"],
	},
	"tool_editor": {
		"form": "editor",
		"body": "#F0D9C2", "trim": "#FFF6EA", "roof": "#A96544", "accent": "#E38B52",
		"window": "#FFD98F", "plinth": "#CFAF92", "width": 2.0, "depth": 1.8, "base_h": 1.7,
		"floors": 3, "roof_type": "flat", "roof_h": 0.24, "select_radius": 1.65,
		"extras": ["billboard", "pipes"],
	},
	"tool_lab": {
		"form": "lab",
		"body": "#F2E7D8", "trim": "#FFFFFF", "roof": "#7C9E93", "accent": "#E0A574",
		"window": "#BFE3E0", "plinth": "#D8C6B4", "width": 2.05, "depth": 1.8, "base_h": 1.65,
		"floors": 3, "roof_type": "flat", "roof_h": 0.22, "select_radius": 1.65,
		"extras": ["dome_glass", "antenna"],
	},
	"tool_stack": {
		"form": "stack",
		"body": "#D9CEC1", "trim": "#F8F2E9", "roof": "#6D7A86", "accent": "#B58B66",
		"window": "#F0D59F", "plinth": "#BDB2A5", "width": 1.95, "depth": 1.8, "base_h": 1.25,
		"floors": 2, "roof_type": "flat", "roof_h": 0.2, "select_radius": 1.6,
		"extras": ["crates", "sign_band"],
	},
	"study_academy": {
		"form": "academy",
		"body": "#F5E7C4", "trim": "#FFF9EC", "roof": "#C99E4A", "accent": "#B47F3C",
		"window": "#FFE8A8", "plinth": "#D9C397", "width": 2.25, "depth": 1.9, "base_h": 1.65,
		"floors": 3, "roof_type": "gable", "roof_h": 0.82, "select_radius": 1.75,
		"extras": ["bell_cupola", "columns", "banner"],
	},
	"knowledge_hall": {
		"form": "knowledge",
		"body": "#F6E8D2", "trim": "#FFFFFF", "roof": "#6C8FA8", "accent": "#D9B36C",
		"window": "#FFE4A3", "plinth": "#DCCAB0", "width": 2.15, "depth": 1.9, "base_h": 1.8,
		"floors": 2, "roof_type": "dome", "roof_h": 0.7, "select_radius": 1.75,
		"extras": ["columns", "book_emblem"],
	},
	"content_studio": {
		"form": "studio",
		"body": "#F5D6D1", "trim": "#FFF7F3", "roof": "#C77D80", "accent": "#E3A05C",
		"window": "#FFE2B0", "plinth": "#DFB8B2", "width": 2.15, "depth": 1.85, "base_h": 1.55,
		"floors": 2, "roof_type": "gable", "roof_h": 0.68, "select_radius": 1.7,
		"extras": ["big_window", "awning", "roof_garden"],
	},
	"content_market": {
		"form": "market",
		"body": "#F3C9C0", "trim": "#FFF8F1", "roof": "#D58E6A", "accent": "#6FB3A4",
		"window": "#FFE5B5", "plinth": "#DFB4A6", "width": 2.1, "depth": 1.85, "base_h": 1.4,
		"floors": 2, "roof_type": "flat", "roof_h": 0.24, "select_radius": 1.7,
		"extras": ["awning", "fish_sign", "bunting_static"],
	},
	"city_hall": {
		"form": "city_hall",
		"body": "#F1EADF", "trim": "#FFFFFF", "roof": "#66809A", "accent": "#D6A84F",
		"window": "#FFE2A1", "plinth": "#CFC5B5", "width": 8.2, "depth": 4.0, "base_h": 2.7,
		"floors": 2, "roof_type": "pediment", "roof_h": 0.95, "select_radius": 5.2,
		"extras": ["columns", "dome", "flag"],
	},
	"clock_tower": {
		"form": "clock_tower",
		"body": "#EFE6D6", "trim": "#FFFFFF", "roof": "#4E8C86", "accent": "#D7A84B",
		"window": "#FFE2A1", "plinth": "#CFC3AD", "width": 2.4, "depth": 2.4, "base_h": 7.6,
		"floors": 4, "roof_type": "spire", "roof_h": 2.2, "select_radius": 2.2,
		"extras": ["clock_faces", "balcony"],
	},
	"library": {
		"form": "library",
		"body": "#F4E7D2", "trim": "#FFFFFF", "roof": "#7C9AB0", "accent": "#D7A95A",
		"window": "#FFE2A1", "plinth": "#D5C5AE", "width": 6.8, "depth": 4.4, "base_h": 2.6,
		"floors": 2, "roof_type": "dome", "roof_h": 1.0, "select_radius": 4.4,
		"extras": ["columns", "wings", "steps"],
	},
}


static func is_valid_kind(kind: String) -> bool:
	return KINDS.has(kind)


static func kind_label(kind: String) -> String:
	var info: Dictionary = KINDS.get(kind, KINDS["game"]) as Dictionary
	return str(info.get("label", "游戏项目"))


static func kind_short(kind: String) -> String:
	var info: Dictionary = KINDS.get(kind, KINDS["game"]) as Dictionary
	return str(info.get("short", "游戏"))


static func kind_english(kind: String) -> String:
	var info: Dictionary = KINDS.get(kind, KINDS["game"]) as Dictionary
	return str(info.get("english", "GAME"))


static func kind_default_style(kind: String) -> String:
	var info: Dictionary = KINDS.get(kind, KINDS["game"]) as Dictionary
	return str(info.get("style", "game_tower"))


static func kind_suggested_district(kind: String) -> String:
	var info: Dictionary = KINDS.get(kind, KINDS["game"]) as Dictionary
	return str(info.get("district", "games"))


static func style_chain(kind: String, variant: String) -> Array[String]:
	var chain: Array[String] = []
	if variant != "" and STYLES.has(variant):
		chain.append(variant)
	var default_style: String = kind_default_style(kind)
	if not chain.has(default_style):
		chain.append(default_style)
	if not chain.has("game_tower"):
		chain.append("game_tower")
	return chain


static func resolve_style(kind: String, variant: String) -> Dictionary:
	var chain: Array[String] = style_chain(kind, variant)
	for key: String in chain:
		if STYLES.has(key):
			return STYLES[key] as Dictionary
	return STYLES["game_tower"] as Dictionary
