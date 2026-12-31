class_name ProjectAdapter
extends RefCounted

## 数据来源适配器基类：约定 adapter_id / display_name / fetch(config, registry)。
## fetch 必须返回 {"discovered": Array, "matched": Array, "errors": Array}。

var adapter_id: String = "base"
var display_name: String = "适配器基类"


func fetch(_config: Dictionary, _registry: Registry) -> Dictionary:
	return {
		"discovered": [],
		"matched": [],
		"errors": ["not_implemented"],
	}


static func empty_result() -> Dictionary:
	return {"discovered": [], "matched": [], "errors": []}
