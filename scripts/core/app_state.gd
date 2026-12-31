extends Node

## 精简全局状态 Autoload：只保存运行模式、数据目录覆盖与少量跨模块信号。
## 业务逻辑均留在 core / adapters / world / modes / ui 模块中，禁止堆进单例。

signal mode_changed(mode: String)
signal data_changed()
signal toast_requested(text: String, kind: String)

var dry_run: bool = false
var mode: String = "mayor"
var data_dir_override: String = ""
var is_selftest: bool = false
var is_shots: bool = false


func set_mode(mode_name: String) -> void:
	mode = mode_name
	mode_changed.emit(mode_name)


func notify_data_changed() -> void:
	data_changed.emit()


func push_toast(text: String, kind: String = "info") -> void:
	toast_requested.emit(text, kind)
