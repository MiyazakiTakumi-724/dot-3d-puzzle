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
	if f:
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
			"best": int(d.get("best", 0)), "par": int(d.get("par", 0)), "theme": str(d.get("theme", "grass")),
			"created": int(d.get("created", 0))})
	out.sort_custom(func(a, b): return a["created"] > b["created"])
	return out

const SHARE_PREFIX := "HKP1:"

## ステージ辞書をクリップボード共有用の短い文字列にする。
static func export_code(d: Dictionary) -> String:
	var copy := d.duplicate(true)
	copy.erase("created")
	copy.erase("updated")
	return SHARE_PREFIX + Marshalls.raw_to_base64(JSON.stringify(copy).to_utf8_buffer())

## 共有文字列（HKP1:...）または JSON 文字列を読み込み、妥当なカスタムステージなら辞書を返す（不正なら {}）。
static func import_code(text: String) -> Dictionary:
	var raw := text.strip_edges()
	if raw == "":
		return {}
	var json_str := raw
	if raw.begins_with(SHARE_PREFIX):
		var bytes := Marshalls.base64_to_raw(raw.substr(SHARE_PREFIX.length()).strip_edges())
		if bytes.is_empty():
			return {}
		json_str = bytes.get_string_from_utf8()
	var json := JSON.new()
	if json.parse(json_str) != OK or typeof(json.data) != TYPE_DICTIONARY:
		return {}
	var d: Dictionary = json.data
	if not d.has("heights") or not d.has("objects") or not (d["heights"] is Array) or not (d["objects"] is Array):
		return {}
	var rows: Array = d["heights"]
	var objs: Array = d["objects"]
	var n := rows.size()
	if n < StageEdit.MIN_SIZE or n > StageEdit.MAX_SIZE or objs.size() != n:
		return {}
	for y in n:
		if not (rows[y] is String) or not (objs[y] is String):
			return {}
		if (rows[y] as String).length() != n or (objs[y] as String).length() != n:
			return {}
		for x in n:
			var hc: String = rows[y][x]
			if hc != "." and (not hc.is_valid_int() or int(hc) < 0 or int(hc) > StageEdit.MAX_H):
				return {}
			var oc: String = objs[y][x]
			if not oc in [".", "T", "R", "~", "F", "G", "@"]:
				return {}
	var ents = d.get("entities", [])
	if not (ents is Array):
		return {}
	for e in ents:
		if not (e is Dictionary) or not e.has("type"):
			return {}
		var t: String = str(e["type"])
		if t in ["slime", "turtle"]:
			if not (e.get("path") is Array) or (e["path"] as Array).is_empty():
				return {}
		elif t in ["lift", "teleport", "crumble", "platform", "ice", "crate", "slope"]:
			if not (e.get("cells") is Array) or (e["cells"] as Array).is_empty():
				return {}
		elif t in ["archer", "boar", "wolf", "shadow", "plate", "crystal", "gate", "spring", "mirror", "magnet", "item", "ball"]:
			if not (e.get("cell") is Array) or (e["cell"] as Array).size() < 2:
				return {}
		else:
			return {}
	var out := StageEdit.blank(n).d
	out["name"] = str(d.get("name", "もらったステージ")).substr(0, 16)
	if out["name"] == "":
		out["name"] = "もらったステージ"
	out["points"] = str(d.get("points", "")).substr(0, 48)
	var theme := str(d.get("theme", "grass"))
	out["theme"] = theme if theme in ["grass", "hill", "mist", "lava", "tower"] else "grass"
	out["hero_ball"] = bool(d.get("hero_ball", true))
	var sdir := str(d.get("start_dir", "S"))
	out["start_dir"] = sdir if sdir in StageEdit.DIR_NAMES else "S"
	out["start_ladders"] = clampi(int(d.get("start_ladders", 0)), 0, 3)
	out["start_ropes"] = clampi(int(d.get("start_ropes", 0)), 0, 3)
	var valid_objs: Array = []
	for o in d.get("objectives", ["goal"]):
		if o in ["goal", "defeat"] and not valid_objs.has(o):
			valid_objs.append(o)
	if valid_objs.is_empty():
		valid_objs = ["goal"]
	out["objectives"] = valid_objs
	out["heights"] = rows.duplicate()
	out["objects"] = objs.duplicate()
	out["entities"] = (ents as Array).duplicate(true)
	out["best"] = maxi(0, int(d.get("best", 0)))
	out["par"] = clampi(int(d.get("par", 20)), maxi(1, int(out["best"])), 99)
	var sol_raw: Variant = d.get("solution", [])
	if sol_raw is Array:
		var sol: Array = []
		for step in sol_raw as Array:
			if step is String and (step as String).length() <= 16 and sol.size() < 200:
				sol.append(step as String)
		if not sol.is_empty():
			out["solution"] = sol
	if StageEdit.from(out).problem() != "":
		return {}
	return out
