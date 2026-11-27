class_name CustomStages
extends RefCounted
## カスタムのステージの保存と一覧（2026-11-27）。user://custom/ に1つずつ JSON で置く。
## ほかの人のステージを見るには、置き場（サーバーか Steam ワークショップ）が要るので、今はこの PC で作ったものだけ。

const DIR := "user://custom"

## 保存する。id が "" なら新しく作る。返り値は id（ファイルの名前）。
static func save(d: Dictionary, id := "", dir := DIR) -> String:
	DirAccess.make_dir_recursive_absolute(dir)
	if id == "":
		id = "s%d_%d" % [int(Time.get_unix_time_from_system()), randi() % 1000]
		d["created"] = int(Time.get_unix_time_from_system())
	d["updated"] = int(Time.get_unix_time_from_system())
	var f := FileAccess.open("%s/%s.json" % [dir, id], FileAccess.WRITE)
	f.store_string(JSON.stringify(d, "  "))
	f.close()
	return id

static func load_dict(id: String, dir := DIR) -> Dictionary:
	var path := "%s/%s.json" % [dir, id]
	if not FileAccess.file_exists(path):
		return {}
	var v = JSON.parse_string(FileAccess.get_file_as_string(path))
	return v if typeof(v) == TYPE_DICTIONARY else {}

static func remove(id: String, dir := DIR) -> void:
	DirAccess.remove_absolute("%s/%s.json" % [dir, id])

## 一覧（新しい順）：[{id, name, size, best, par, created}]
static func list(dir := DIR) -> Array:
	var out: Array = []
	var da := DirAccess.open(dir)
	if da == null:
		return out
	for n in da.get_files():
		if not n.ends_with(".json"):
			continue
		var id := n.get_basename()
		var d := load_dict(id, dir)
		if d.is_empty():
			continue
		out.append({"id": id, "name": d.get("name", ""), "size": d.get("heights", []).size(),
			"best": int(d.get("best", 0)), "par": int(d.get("par", 0)), "created": int(d.get("created", 0))})
	out.sort_custom(func(a, b): return a["created"] > b["created"])
	return out
