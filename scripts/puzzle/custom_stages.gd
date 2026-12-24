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
	Progress.write_json("%s/%s.json" % [dir, id], d, false)
	return id

## 遊ぶ中身（地形・置いた物・目標・持ち物）が同じか。変わっていたら前の自己ベストは使えない。
static func same_play(a: Dictionary, b: Dictionary) -> bool:
	for k in ["heights", "objects", "entities", "objectives", "start_ladders", "start_ropes", "start_dir", "hero_ball"]:
		var def = StageEdit.PLAY_DEFAULTS.get(k)
		if _norm(a.get(k, def)) != _norm(b.get(k, def)):
			return false
	return true

## 保存して読み直した形（数は小数になる）にそろえて比べる。
static func _norm(v) -> String:
	return JSON.stringify(JSON.parse_string(JSON.stringify(v)), "", true)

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
const MAX_ENTITIES := 200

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
	var raw_ents = d.get("entities", [])
	if not (raw_ents is Array) or (raw_ents as Array).size() > MAX_ENTITIES:
		return {}
	var ents: Array = []
	for e in raw_ents:
		var ce := _clean_entity(e, n)
		if ce.is_empty():
			return {}
		ents.append(ce)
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
	out["entities"] = ents
	out["best"] = maxi(0, int(d.get("best", 0)))
	out["par"] = clampi(int(d.get("par", 20)), maxi(1, int(out["best"])), 99)
	var sol_raw: Variant = d.get("solution", [])
	if sol_raw is Array:
		var sol: Array = []
		for step in sol_raw as Array:
			if step is String and (step as String).length() <= 16 and sol.size() < 200:
				sol.append(step as String)
		out["solution"] = sol
	if StageEdit.from(out).problem() != "":
		return {}
	# 手順が本当にクリアできるものか確かめる（合わなければ最短の記録も捨てる。お手本が途中で止まってしまうため。2026-12-24）
	var probe := StageData.from_dict(out)
	probe.par = 0
	var end := PuzzleSolver.replay(probe, out.get("solution", []))
	if end.result == PuzzleState.Result.CLEARED and end.turn == (out["solution"] as Array).size():
		out["best"] = end.turn
		out["par"] = maxi(int(out["par"]), end.turn)
	else:
		out["best"] = 0
		out.erase("solution")
	return out

## もらったコードの物1つを、遊べる形に直す（マスが地図の中か・数が範囲の中か。だめなら {}）。
## 直さずに読むと、撃つ間が 0 の射手や地図の外の敵で止まってしまう（2026-12-24）。
static func _clean_entity(e, n: int) -> Dictionary:
	if not (e is Dictionary):
		return {}
	var t := str(e.get("type", ""))
	var out := {"type": t}
	if t in StageEdit.WALKERS:
		var path := _clean_cells(e.get("path"), n)
		if path.is_empty():
			return {}
		out["path"] = path
		out["mode"] = "loop" if str(e.get("mode", "")) == "loop" else "pingpong"
		out["start"] = clampi(_int(e.get("start"), 0), 0, path.size() - 1)
		return out
	if t in ["lift", "teleport", "crumble", "platform", "ice", "crate", "slope"]:
		var cells := _clean_cells(e.get("cells"), n)
		if cells.is_empty():
			return {}
		out["cells"] = cells
	elif t == "item" or t in StageEdit.SINGLE:
		var one := _clean_cells([e.get("cell")], n)
		if one.is_empty():
			return {}
		out["cell"] = one[0]
	else:
		return {}
	match t:
		"archer":
			out["dir"] = _dir(e)
			out["period"] = clampi(_int(e.get("period"), 2), 1, 4)
			out["phase"] = clampi(_int(e.get("phase"), 0), 0, int(out["period"]) - 1)
			out["rotate"] = clampi(_int(e.get("rotate"), 0), -1, 1)
		"boar", "slope":
			out["dir"] = _dir(e)
		"shadow":
			out["mirror"] = e.get("mirror") == true
		"mirror":
			out["kind"] = "\\" if str(e.get("kind", "/")) == "\\" else "/"
		"gate":
			out["invert"] = e.get("invert") == true
		"lift":
			out["low"] = clampi(_int(e.get("low"), 0), 0, StageEdit.MAX_H - 1)
			out["high"] = clampi(_int(e.get("high"), 1), int(out["low"]) + 1, StageEdit.MAX_H)
		"platform":
			out["h"] = clampi(_int(e.get("h"), 2), 1, StageEdit.MAX_H + 2)
		"item":
			var kind := str(e.get("kind", "ladder"))
			if not kind in StageEdit.ITEMS:
				return {}
			out["kind"] = kind
		"ball":
			out["layer"] = 0
	if t in StageEdit.TRIGGERS or t in ["gate", "lift"] or (t == "magnet" and str(e.get("channel", "")) != ""):
		var ch := str(e.get("channel", "a")).substr(0, 8)
		out["channel"] = ch if ch != "" else "a"
	return out

static func _int(v, def: int) -> int:
	return int(v) if typeof(v) in [TYPE_INT, TYPE_FLOAT] else def

static func _dir(e: Dictionary) -> String:
	var v := str(e.get("dir", "S"))
	return v if v in StageEdit.DIR_NAMES else "S"

## [[x, y], ...] が全部地図の中なら整数にして返す。1つでもおかしければ []。
static func _clean_cells(v, n: int) -> Array:
	var out: Array = []
	if not (v is Array) or (v as Array).size() > n * n * 4:
		return out
	for c in v:
		if not (c is Array) or (c as Array).size() < 2 or not typeof(c[0]) in [TYPE_INT, TYPE_FLOAT] or not typeof(c[1]) in [TYPE_INT, TYPE_FLOAT]:
			return []
		var x := int(c[0])
		var y := int(c[1])
		if x < 0 or y < 0 or x >= n or y >= n:
			return []
		out.append([x, y])
	return out
