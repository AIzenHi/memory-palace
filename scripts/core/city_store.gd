class_name CityStore
extends RefCounted

## 数据存取层：读写 data/ 下 JSON；维护 schema_version 迁移入口；
## 原子写（先写 .tmp 再改名，保留 .bak 失败回滚）；种子初始化只补缺失、不覆盖已有数据。

const CURRENT_SCHEMA: int = 1
const SEED_DIR: String = "res://seed_data"
const SEED_FILES: Array[String] = ["projects.json", "sources.json", "loci.json"]
const DISCOVERIES_FILE: String = "discoveries.json"

var data_dir: String = ""
var init_errors: Array[String] = []
var last_write_path: String = ""


static func resolve_data_dir(override: String) -> String:
	if override.strip_edges() == "":
		if Platform.uses_user_data_dir():
			return "user://data"
		return ProjectSettings.globalize_path("res://data").simplify_path()
	var raw: String = override.strip_edges()
	if raw.begins_with("res://") or raw.begins_with("user://"):
		if OS.has_feature("web"):
			return raw
		return ProjectSettings.globalize_path(raw).simplify_path()
	if raw.is_absolute_path() or raw.contains(":\\") or raw.contains(":/"):
		return raw.simplify_path()
	if Platform.uses_user_data_dir():
		return "user://" + raw
	return ProjectSettings.globalize_path("res://").path_join(raw).simplify_path()


func _init(dir_path: String = "") -> void:
	data_dir = dir_path
	if data_dir == "":
		data_dir = resolve_data_dir("")


func file_path(file_name: String) -> String:
	return data_dir.path_join(file_name)


func exists(file_name: String) -> bool:
	return FileAccess.file_exists(file_path(file_name))


func seed_file_text(file_name: String) -> String:
	var path: String = SEED_DIR.path_join(file_name)
	if not FileAccess.file_exists(path):
		return ""
	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
	if f == null:
		return ""
	var text: String = f.get_as_text()
	f.close()
	return text


static func parse_json_text(text: String) -> Dictionary:
	var parser: JSON = JSON.new()
	var err: int = parser.parse(text)
	if err != OK:
		return {
			"ok": false,
			"data": null,
			"error": "json_parse_error_line_%d: %s" % [parser.get_error_line(), parser.get_error_message()],
		}
	return {"ok": true, "data": parser.data, "error": ""}


func validate_schema(doc: Variant, file_kind: String = "") -> Dictionary:
	if not (doc is Dictionary):
		return {"ok": false, "version": -1, "error": "%s_root_not_object" % file_kind}
	var raw: Variant = (doc as Dictionary).get("schema_version", null)
	if raw == null:
		return {"ok": true, "version": 0, "error": "", "needs_migration": true}
	if not (raw is int or raw is float):
		return {"ok": false, "version": -1, "error": "%s_schema_version_not_number" % file_kind}
	var ver: int = int(raw)
	if ver > CURRENT_SCHEMA:
		return {
			"ok": false,
			"version": ver,
			"error": "%s_schema_version_future_%d_gt_%d" % [file_kind, ver, CURRENT_SCHEMA],
		}
	if ver < 1:
		return {"ok": true, "version": ver, "error": "", "needs_migration": true}
	return {"ok": true, "version": ver, "error": "", "needs_migration": false}


## 迁移入口：目前只有 schema 0/缺失 -> 1。未来版本只升不降；无法识别时拒绝加载且不覆盖原文件。
func migrate_document(doc: Variant, file_kind: String = "") -> Dictionary:
	var check: Dictionary = validate_schema(doc, file_kind)
	if not bool(check.get("ok", false)):
		return {"ok": false, "document": null, "migrated": false, "error": str(check.get("error", "schema_invalid"))}
	var working: Dictionary = (doc as Dictionary).duplicate(true)
	var migrated: bool = false
	var version: int = int(check.get("version", 1))
	if version < CURRENT_SCHEMA:
		working["schema_version"] = CURRENT_SCHEMA
		migrated = true
	return {"ok": true, "document": working, "migrated": migrated, "error": "", "from_version": version}


## 种子初始化：只复制缺失文件，不覆盖已有数据；损坏/未来版本文件保持原样并记录错误。
func initialize() -> Dictionary:
	init_errors.clear()
	if not FileAccess.file_exists(SEED_DIR.path_join("projects.json")):
		init_errors.append("seed_dir_missing")
	var mk_err: int = DirAccess.make_dir_recursive_absolute(data_dir)
	if mk_err != OK and not DirAccess.dir_exists_absolute(data_dir):
		init_errors.append("data_dir_create_failed_%d" % mk_err)
	var copied: Array[String] = []
	var skipped: Array[String] = []
	for file_name: String in SEED_FILES:
		var dest: String = file_path(file_name)
		if FileAccess.file_exists(dest) and not _file_is_empty(dest):
			skipped.append(file_name)
			continue
		var text: String = seed_file_text(file_name)
		if text == "":
			init_errors.append("seed_missing_%s" % file_name)
			continue
		var err: int = _atomic_write_text(dest, text)
		if err != OK:
			init_errors.append("seed_copy_failed_%s_%d" % [file_name, err])
		else:
			copied.append(file_name)
	if not FileAccess.file_exists(file_path(DISCOVERIES_FILE)):
		var empty: Dictionary = {"schema_version": CURRENT_SCHEMA, "items": [], "updated_at": ""}
		_atomic_write_text(file_path(DISCOVERIES_FILE), JSON.stringify(empty, "  ") + "\n")
	# 读取检查 schema，不自动覆盖未来版本。
	for file_name: String in SEED_FILES:
		var loaded: Dictionary = load_document(file_name)
		if not bool(loaded.get("ok", false)):
			init_errors.append(str(loaded.get("error", "load_failed_%s" % file_name)))
	return {"ok": init_errors.is_empty(), "copied": copied, "skipped": skipped, "errors": init_errors.duplicate()}


func _file_is_empty(path: String) -> bool:
	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
	if f == null:
		return true
	var size: int = f.get_length()
	f.close()
	return size == 0


func load_document(file_name: String) -> Dictionary:
	var path: String = file_path(file_name)
	if not FileAccess.file_exists(path):
		return {"ok": false, "document": null, "error": "file_missing_%s" % file_name}
	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {"ok": false, "document": null, "error": "file_open_failed_%s_%d" % [file_name, FileAccess.get_open_error()]}
	var text: String = f.get_as_text()
	f.close()
	var parsed: Dictionary = parse_json_text(text)
	if not bool(parsed.get("ok", false)):
		return {"ok": false, "document": null, "error": "%s: %s" % [file_name, str(parsed.get("error", "parse_error"))]}
	var raw_doc: Variant = parsed.get("data")
	var kind: String = file_name.get_basename()
	return migrate_document(raw_doc, kind)


func save_document(file_name: String, doc: Dictionary) -> int:
	doc["schema_version"] = CURRENT_SCHEMA
	var err: int = _atomic_write_json(file_path(file_name), doc)
	if err != OK:
		return err
	last_write_path = file_path(file_name)
	return OK


func _atomic_write_json(abs_path: String, doc: Dictionary) -> int:
	var text: String = JSON.stringify(doc, "  ") + "\n"
	return _atomic_write_text(abs_path, text)


func _atomic_write_text(abs_path: String, text: String) -> int:
	var parent: String = abs_path.get_base_dir()
	var mk: int = DirAccess.make_dir_recursive_absolute(parent)
	if mk != OK and not DirAccess.dir_exists_absolute(parent):
		return mk
	var tmp: String = abs_path + ".tmp"
	var f: FileAccess = FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_string(text)
	f.flush()
	f.close()
	var bak: String = abs_path + ".bak"
	if FileAccess.file_exists(abs_path):
		if FileAccess.file_exists(bak):
			DirAccess.remove_absolute(bak)
		var bk_err: int = DirAccess.rename_absolute(abs_path, bak)
		if bk_err != OK:
			DirAccess.remove_absolute(tmp)
			return bk_err
	var ren_err: int = DirAccess.rename_absolute(tmp, abs_path)
	if ren_err != OK:
		# 回滚旧文件，避免数据丢失。
		if FileAccess.file_exists(bak):
			DirAccess.rename_absolute(bak, abs_path)
		if FileAccess.file_exists(tmp):
			DirAccess.remove_absolute(tmp)
		return ren_err
	if FileAccess.file_exists(bak):
		DirAccess.remove_absolute(bak)
	return OK


func load_projects_document() -> Dictionary:
	var loaded: Dictionary = load_document("projects.json")
	if not bool(loaded.get("ok", false)):
		return {"ok": false, "models": [], "errors": [str(loaded.get("error", "load_failed"))], "document": null}
	var doc: Dictionary = loaded.get("document") as Dictionary
	var raw_projects: Variant = doc.get("projects", null)
	if not (raw_projects is Array):
		return {"ok": false, "models": [], "errors": ["projects_field_not_array"], "document": doc}
	var models: Array[ProjectModel] = []
	var errors: Array[String] = []
	var index: int = 0
	for raw: Variant in (raw_projects as Array):
		if not (raw is Dictionary):
			errors.append("project_%d_not_object" % index)
			index += 1
			continue
		var model: ProjectModel = ProjectModel.from_dict(raw as Dictionary)
		var model_errors: Array[String] = model.validate()
		if not model_errors.is_empty():
			for me: String in model_errors:
				errors.append("project_%d(%s):%s" % [index, model.id, me])
		models.append(model)
		index += 1
	var seen: Dictionary = {}
	for m: ProjectModel in models:
		if seen.has(m.id):
			errors.append("duplicate_project_id:%s" % m.id)
		seen[m.id] = true
	return {
		"ok": errors.is_empty(),
		"models": models,
		"errors": errors,
		"document": doc,
		"migrated": bool(loaded.get("migrated", false)),
	}


func save_projects(models: Array[ProjectModel]) -> int:
	var doc: Dictionary = {"schema_version": CURRENT_SCHEMA, "projects": []}
	# 保留 meta / 未知顶层字段，避免以后扩展字段在保存时被抹掉。
	var old_loaded: Dictionary = load_document("projects.json")
	if bool(old_loaded.get("ok", false)):
		var old_doc: Dictionary = old_loaded.get("document") as Dictionary
		for key: Variant in old_doc.keys():
			var k: String = str(key)
			if k != "projects" and k != "schema_version":
				doc[k] = old_doc[key]
	var raw_list: Array = []
	for m: ProjectModel in models:
		raw_list.append(m.to_dict())
	doc["projects"] = raw_list
	doc["meta"] = {
		"updated_at": Time.get_datetime_string_from_system(),
		"count": models.size(),
		"app": "记忆宫殿",
	}
	return save_document("projects.json", doc)


func load_json_file(file_name: String) -> Dictionary:
	return load_document(file_name)


func save_json_file(file_name: String, doc: Dictionary) -> int:
	return save_document(file_name, doc)


func load_loci() -> Dictionary:
	var loaded: Dictionary = load_document("loci.json")
	if not bool(loaded.get("ok", false)):
		return {"ok": false, "cards": [], "errors": [str(loaded.get("error", "loci_load_failed"))], "document": null}
	var doc: Dictionary = loaded.get("document") as Dictionary
	var raw_cards: Variant = doc.get("cards", [])
	var cards: Array[Dictionary] = []
	var errors: Array[String] = []
	if raw_cards is Array:
		for raw: Variant in (raw_cards as Array):
			if raw is Dictionary:
				cards.append(_normalize_card(raw as Dictionary))
			else:
				errors.append("card_not_object")
	else:
		errors.append("cards_not_array")
	return {"ok": errors.is_empty(), "cards": cards, "errors": errors, "document": doc}


static func _normalize_card(raw: Dictionary) -> Dictionary:
	var card: Dictionary = raw.duplicate(true)
	card["id"] = str(card.get("id", ""))
	card["project_id"] = str(card.get("project_id", ""))
	card["prompt"] = str(card.get("prompt", ""))
	card["content"] = str(card.get("content", ""))
	card["note"] = str(card.get("note", ""))
	var review_raw: Variant = card.get("review", {})
	var review: Dictionary = {}
	if review_raw is Dictionary:
		review = (review_raw as Dictionary).duplicate(true)
	review["next_review"] = str(review.get("next_review", ""))
	review["interval_days"] = int(review.get("interval_days", 1))
	review["review_count"] = int(review.get("review_count", 0))
	review["last_rating"] = str(review.get("last_rating", ""))
	card["review"] = review
	return card


func save_loci(cards: Array[Dictionary]) -> int:
	var old_loaded: Dictionary = load_document("loci.json")
	var doc: Dictionary = {"schema_version": CURRENT_SCHEMA, "cards": cards}
	if bool(old_loaded.get("ok", false)):
		var old_doc: Dictionary = old_loaded.get("document") as Dictionary
		for key: Variant in old_doc.keys():
			var k: String = str(key)
			if k != "cards" and k != "schema_version":
				doc[k] = old_doc[key]
	doc["meta"] = {
		"updated_at": Time.get_datetime_string_from_system(),
		"count": cards.size(),
		"rating_rules": {"remember": 7, "fuzzy": 3, "forgot": 1},
	}
	return save_document("loci.json", doc)


func load_sources() -> Dictionary:
	var loaded: Dictionary = load_document("sources.json")
	if not bool(loaded.get("ok", false)):
		return {"ok": false, "document": {}, "errors": [str(loaded.get("error", "sources_load_failed"))]}
	return {"ok": true, "document": loaded.get("document") as Dictionary, "errors": []}


func save_sources(doc: Dictionary) -> int:
	return save_document("sources.json", doc)


func load_discoveries() -> Array[Dictionary]:
	var loaded: Dictionary = load_document(DISCOVERIES_FILE)
	var result: Array[Dictionary] = []
	if not bool(loaded.get("ok", false)):
		return result
	var doc: Dictionary = loaded.get("document") as Dictionary
	var raw_items: Variant = doc.get("items", [])
	if raw_items is Array:
		for raw: Variant in (raw_items as Array):
			if raw is Dictionary:
				result.append((raw as Dictionary).duplicate(true))
	return result


func save_discoveries(items: Array[Dictionary]) -> int:
	var doc: Dictionary = {
		"schema_version": CURRENT_SCHEMA,
		"updated_at": Time.get_datetime_string_from_system(),
		"items": items,
	}
	return save_document(DISCOVERIES_FILE, doc)
