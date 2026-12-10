class_name Arenas
extends RefCounted
## Arenas por troféus, lidas de balance.json (seção "arenas").


static func _list() -> Array:
	var conf := Balance.section("arenas")
	var lst: Variant = conf.get("list", [])
	return lst if typeof(lst) == TYPE_ARRAY else []


static func index_for(trophies: int) -> int:
	var found := 0
	var list := _list()
	for i in range(list.size()):
		if trophies >= int(list[i].get("min_trophies", 0)):
			found = i
	return found


static func for_trophies(trophies: int) -> Dictionary:
	var list := _list()
	if list.is_empty():
		return {}
	return list[index_for(trophies)]
