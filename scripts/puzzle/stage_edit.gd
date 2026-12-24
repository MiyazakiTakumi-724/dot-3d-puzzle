class_name StageEdit
extends RefCounted
## カスタムのステージを作る（2026-11-27）：ステージの JSON の形（StageData.to_dict と同じ）を、道具でマスごとに書きかえる。
## 描くのは scripts/play/editor.gd。ここは描画に依存しないので単体テストできる。
## 2026-11-27 夜の直し（ユーザーの指示）：「高く」を「地面」に、「低く」はなくし、消すで何もなければ1段低く。
## 敵の動き（スライムの道・向き・撃つ間）と、押し板・水晶のつなぎ先は、置いた物をダブルクリックして選んでから決める。

const MIN_SIZE := 5
const MAX_SIZE := 15
const MAX_H := 6
const DIR_NAMES := ["N", "E", "S", "W"]
const DIR_LABEL := {"N": "北", "E": "東", "S": "南", "W": "西"}
const THEMES := [["grass", "草原"], ["hill", "丘"], ["mist", "霧の森"], ["lava", "溶岩の谷"], ["tower", "闇の塔"]]

## 道具：id -> [名前, 図鑑の id（見たことがあれば使える。"" はいつでも）]
const TOOLS := {
	"ground": ["地面", ""], "void": ["穴", ""],
	"tree": ["木", ""], "rock": ["岩", ""], "water": ["水", "water"],
	"hero": ["主人公", ""], "flag": ["旗", ""],
	"slime": ["スライム", "slime"], "archer": ["射手", "archer"], "boar": ["イノシシ", "boar"],
	"wolf": ["狼", "wolf"], "turtle": ["溶岩ガメ", "turtle"], "shadow": ["影", "shadow"],
	"plate": ["押し板", "plate"], "crystal": ["水晶", "crystal"], "gate": ["門", "gate"], "lift": ["動く床", "lift"],
	"magnet": ["磁石", "magnet"], "teleport": ["ワープ床", "teleport"], "spring": ["ジャンプ台", "spring"],
	"crumble": ["崩れる床", "crumble"], "platform": ["浮き足場", "platform"], "ice": ["氷", "ice"],
	"mirror": ["鏡", "mirror"], "crate": ["木の箱", "crate"], "slope": ["坂", "slope"],
	"ladder": ["はしご", "ladder"], "rope": ["縄", "rope"], "spare": ["予備の鉄球", "spare"], "ball": ["地面の鉄球", ""],
	"erase": ["消す", ""],
}
## 作る画面の左のタブ（2026-11-27 の4回目の直し。ユーザーの指示）：[名前, タブのアイコンにする道具, 道具]。
## 消す はタブに入れず、いつも下に出す。
const GROUPS := [
	["地面", "ground", ["ground", "void", "water", "ice", "slope", "crumble", "tree", "rock"]],
	["ギミック", "plate", ["plate", "crystal", "gate", "lift", "magnet", "teleport", "spring", "platform", "mirror", "crate"]],
	["敵", "slime", ["slime", "archer", "boar", "wolf", "turtle", "shadow"]],
	["道具", "rope", ["ladder", "rope", "spare", "ball"]],
	["主人公と旗", "hero", ["hero", "flag"]],
]

## 道具が入っているタブの番号（消す・ないものは -1）。
static func group_of(tool_id: String) -> int:
	for i in GROUPS.size():
		if GROUPS[i][2].has(tool_id):
			return i
	return -1

## 名前（選んだ物の窓に出す）
const NAMES := {"slime": "スライム", "archer": "射手", "boar": "イノシシ", "wolf": "狼", "turtle": "溶岩ガメ", "shadow": "影",
	"plate": "押し板", "crystal": "水晶",
	"gate": "門", "lift": "動く床", "magnet": "磁石", "mirror": "鏡", "slope": "坂", "teleport": "ワープ床",
	"spring": "ジャンプ台", "crumble": "崩れる床", "platform": "浮き足場", "ice": "氷", "crate": "木の箱", "item": "道具", "ball": "鉄球"}
## 1マスに1つの物（cell を持つ）
const SINGLE := ["archer", "boar", "wolf", "shadow", "plate", "gate", "crystal", "magnet", "spring", "mirror", "ball"]
## 敵（倒す目標に要る）と、道を歩く敵
const ENEMIES := ["slime", "archer", "boar", "wolf", "turtle", "shadow"]
const WALKERS := ["slime", "turtle"]
## いくつものマスをまとめて持つ物（cells）
const MULTI := ["crumble", "ice", "crate"]
const ITEMS := ["ladder", "rope", "spare"]
## つなぐ元（押すと動かす物）とつなぎ先
const TRIGGERS := ["plate", "crystal"]
const TARGETS := ["gate", "lift", "magnet"]

## 書いていないときの値（CustomStages.same_play が比べるのに使う）
const PLAY_DEFAULTS := {"entities": [], "objectives": ["goal"], "start_ladders": 0, "start_ropes": 0, "start_dir": "S", "hero_ball": true}

var d := {}

static func blank(n := 7) -> StageEdit:
	var e := StageEdit.new()
	var heights: Array = []
	var objects: Array = []
	for y in n:
		heights.append("0".repeat(n))
		objects.append(".".repeat(n))
	e.d = {"name": "わたしのステージ", "points": "", "hint": "", "objectives": ["goal"], "par": 20, "best": 0,
		"start_dir": "S", "theme": "grass", "start_ladders": 0, "start_ropes": 0,
		"heights": heights, "objects": objects, "entities": []}
	e._set_obj(Vector2i(0, 0), "@")
	e._set_obj(Vector2i(n - 1, n - 1), "G")
	return e

static func from(data: Dictionary) -> StageEdit:
	var e := StageEdit.new()
	e.d = data.duplicate(true)
	return e

## 見たことのある物だけの道具（ボスはない）。
static func tools_for(seen: Callable) -> Array:
	var out: Array = []
	for id in TOOLS:
		var need: String = TOOLS[id][1]
		if need == "" or seen.call(need):
			out.append(id)
	return out

func size() -> int:
	return d["heights"].size()

func stage() -> StageData:
	return StageData.from_dict(d)

func in_bounds(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < size() and c.y < size()

func height(c: Vector2i) -> int:
	var ch: String = d["heights"][c.y][c.x]
	return -1 if ch == "." else int(ch)

func obj(c: Vector2i) -> String:
	return d["objects"][c.y][c.x]

func _set_height(c: Vector2i, h: int) -> void:
	var row: String = d["heights"][c.y]
	d["heights"][c.y] = row.substr(0, c.x) + ("." if h < 0 else str(h)) + row.substr(c.x + 1)

func _set_obj(c: Vector2i, o: String) -> void:
	var row: String = d["objects"][c.y]
	d["objects"][c.y] = row.substr(0, c.x) + o + row.substr(c.x + 1)

func hero_cell() -> Vector2i:
	for y in size():
		var x: int = d["objects"][y].find("@")
		if x >= 0:
			return Vector2i(x, y)
	return Vector2i(-1, -1)

## 広さを変える（左上はそのまま。はみ出した物は消える）。
func resize(n: int) -> void:
	n = clampi(n, MIN_SIZE, MAX_SIZE)
	var old := size()
	var heights: Array = []
	var objects: Array = []
	for y in n:
		var hr := ""
		var orow := ""
		for x in n:
			if x < old and y < old:
				hr += d["heights"][y][x]
				orow += d["objects"][y][x]
			else:
				hr += "0"
				orow += "."
		heights.append(hr)
		objects.append(orow)
	d["heights"] = heights
	d["objects"] = objects
	var keep: Array = []
	for e in d["entities"]:
		var ok := true
		for c in _cells_of(e):
			if c.x >= n or c.y >= n:
				ok = false
		if ok:
			keep.append(e)
	d["entities"] = keep
	if hero_cell().x < 0:
		var placed := false
		for y in n:
			for x in n:
				var c := Vector2i(x, y)
				if height(c) >= 0 and not obj(c) in ["T", "R", "~", "G"] and entity_at(c) < 0:
					_set_obj(c, "@")
					placed = true
					break
			if placed:
				break
		if not placed:
			var c0 := Vector2i(0, 0)
			_clear_cell_entities(c0, true)
			_set_height(c0, maxi(0, height(c0)))
			_set_obj(c0, "@")

## 道具を c に使う。何か変わったら true。同じ物がもうあれば何もしない（ダブルクリックの1回目のため）。
func apply(tool: String, c: Vector2i) -> bool:
	if not in_bounds(c):
		return false
	var h := height(c)
	match tool:
		"ground":
			if h >= MAX_H:
				return false
			_set_height(c, maxi(0, h + 1))
			return true
		"void":
			if obj(c) == "@" or h < 0:
				return false
			_clear_cell_entities(c)
			if obj(c) != ".":
				_set_obj(c, ".")
			_set_height(c, -1)
			return true
		"tree", "rock", "water":
			var o: String = {"tree": "T", "rock": "R", "water": "~"}[tool]
			if h < 0 or obj(c) == "@" or obj(c) == o:
				return false
			_clear_cell_entities(c)
			_set_obj(c, o)
			return true
		"hero":
			if h < 0 or obj(c) == "@":
				return false
			var old := hero_cell()
			if old.x >= 0:
				_set_obj(old, ".")
			_clear_cell_entities(c)
			_set_obj(c, "@")
			return true
		"flag":
			if h < 0 or obj(c) == "@" or obj(c) == "G":
				return false
			_set_obj(c, "G")
			if not d["objectives"].has("goal"):
				d["objectives"].append("goal")
			return true
		"erase":
			return erase(c)
	if tool != "platform" and (h < 0 or obj(c) in ["T", "R", "~"]):
		return false
	var at := _ground_entity_at(c) if tool != "platform" else _platform_at(c)
	if at >= 0 and _same_tool(d["entities"][at], tool):
		if tool == "crate" and _cell_count(d["entities"][at]["cells"], c) < 2:
			d["entities"][at]["cells"].append([c.x, c.y])
			return true
		return false
	if tool == "slope" and h == 0:
		_set_height(c, 1)
		h = 1
	if tool in ITEMS:
		_clear_cell_entities(c, false)
		d["entities"].append({"type": "item", "cell": [c.x, c.y], "kind": tool})
		return true
	if tool in WALKERS:
		_clear_cell_entities(c, false)
		d["entities"].append({"type": tool, "path": [[c.x, c.y]], "mode": "pingpong", "start": 0})
		return true
	if tool in SINGLE:
		_clear_cell_entities(c, false)
		var ne := {"type": tool, "cell": [c.x, c.y]}
		match tool:
			"archer":
				ne["dir"] = "S"
				ne["period"] = 2
				ne["phase"] = 0
				ne["rotate"] = 0
			"boar":
				ne["dir"] = "S"
			"shadow":
				ne["mirror"] = false
			"mirror":
				ne["kind"] = "/"
			"gate":
				ne["channel"] = _free_channel()
				ne["invert"] = false
			"plate", "crystal":
				ne["channel"] = _free_channel()
			"ball":
				ne["layer"] = 0
		d["entities"].append(ne)
		return true
	# まとめて持つ物
	if tool == "platform":
		_clear_platform_at(c)
	else:
		_clear_cell_entities(c, false)
	var ents: Array = d["entities"]
	var target = null
	var plat_h := maxi(0, h) + 2
	for e in ents:
		if e["type"] != tool:
			continue
		match tool:
			"lift":
				# となりの、同じ低さの動く床につなげる
				if int(e.get("low", 0)) == h and _touches(e["cells"], c):
					target = e
			"platform":
				if int(e.get("h", 0)) == plat_h:
					target = e
			"teleport":
				if e["cells"].size() < 2:
					target = e
			"slope":
				pass  # 坂は1マスずつ（向きをマスごとに決める）
			_:
				target = e
		if target != null:
			break
	if target == null:
		target = {"type": tool, "cells": []}
		match tool:
			"lift":
				target["channel"] = _free_channel()
				target["low"] = h
				target["high"] = mini(MAX_H, h + 2)
			"platform":
				target["h"] = plat_h
			"slope":
				target["dir"] = "S"
		ents.append(target)
	target["cells"].append([c.x, c.y])
	return true

func _same_tool(e: Dictionary, tool: String) -> bool:
	if e["type"] == "item":
		return e.get("kind", "") == tool
	return e["type"] == tool

## c にある物を消す（主人公は残す）。浮き足場と地面の物が重なっていれば浮き足場を先に消す。消す物がなければ、地面を1段低くする。
func erase(c: Vector2i) -> bool:
	if not in_bounds(c):
		return false
	var changed := false
	if _platform_at(c) >= 0:
		changed = _clear_platform_at(c)
	else:
		changed = _clear_cell_entities(c, false)
	if not changed and obj(c) in ["T", "R", "~", "G", "F"]:
		_set_obj(c, ".")
		changed = true
	if not changed and height(c) > 0:
		_set_height(c, height(c) - 1)
		changed = true
	return changed

func _clear_platform_at(c: Vector2i) -> bool:
	var changed := false
	var keep: Array = []
	for e in d["entities"]:
		if e["type"] == "platform" and _has_cell(e["cells"], c):
			e["cells"] = e["cells"].filter(func(v): return not (v[0] == c.x and v[1] == c.y))
			changed = true
			if e["cells"].is_empty():
				continue
		keep.append(e)
	d["entities"] = keep
	return changed

func _clear_cell_entities(c: Vector2i, include_platform := true) -> bool:
	var changed := false
	var keep: Array = []
	for e in d["entities"]:
		if not include_platform and e["type"] == "platform":
			keep.append(e)
			continue
		if e.has("cell") and Vector2i(e["cell"][0], e["cell"][1]) == c:
			changed = true
			continue
		if e["type"] in WALKERS and _has_cell(e["path"], c):
			changed = true
			continue
		if e.has("cells") and _has_cell(e["cells"], c):
			e["cells"] = e["cells"].filter(func(v): return not (v[0] == c.x and v[1] == c.y))
			changed = true
			if e["cells"].is_empty():
				continue
		keep.append(e)
	d["entities"] = keep
	return changed

func _ground_entity_at(c: Vector2i) -> int:
	var ents: Array = d["entities"]
	for i in ents.size():
		if ents[i]["type"] != "platform" and _cells_of(ents[i]).has(c):
			return i
	return -1

func _platform_at(c: Vector2i) -> int:
	var ents: Array = d["entities"]
	for i in ents.size():
		if ents[i]["type"] == "platform" and _cells_of(ents[i]).has(c):
			return i
	return -1

## c にある物の番号（d["entities"] の何番目か）。地面の物を優先し、なければ浮き足場。なければ -1。
func entity_at(c: Vector2i) -> int:
	var g := _ground_entity_at(c)
	return g if g >= 0 else _platform_at(c)

## 選んだ物で決められること："route"（スライムの道）・"link"（つなぎ先）・"archer"（向きと撃つ間）・
## "dir"（向き：イノシシ・坂）・"mirror"（向き）・"lift"（上がる高さ）・""（決めることはない）。
func select_kind(i: int) -> String:
	if i < 0 or i >= d["entities"].size():
		return ""
	var t: String = d["entities"][i]["type"]
	match t:
		"slime", "turtle":
			return "route"
		"shadow":
			return "shadow"
		"plate", "crystal":
			return "link"
		"archer":
			return "archer"
		"boar", "slope":
			return "dir"
		"mirror":
			return "mirror"
		"lift":
			return "lift"
		"gate":
			return "gate"
		"platform":
			return "platform"
		"teleport":
			return "teleport"
	return ""

# ---- スライムの道 ----

## 道の最後のとなりのマスなら、道をのばす。
func route_click(i: int, c: Vector2i) -> bool:
	var e: Dictionary = d["entities"][i]
	var path: Array = e["path"]
	var last := Vector2i(path[-1][0], path[-1][1])
	if not in_bounds(c) or absi(last.x - c.x) + absi(last.y - c.y) != 1 or _has_cell(path, c):
		return false
	if height(c) < 0 or obj(c) in ["T", "R", "~"]:
		return false
	var other := _ground_entity_at(c)
	if other >= 0 and other != i:
		var ot: String = d["entities"][other]["type"]
		if ot in ENEMIES or ot in ["crystal", "mirror", "magnet", "slope", "crate"]:
			return false
	path.append([c.x, c.y])
	return true

## 道の最後を1つ戻す（はじめのマスは残す）。
func route_back(i: int) -> bool:
	var path: Array = d["entities"][i]["path"]
	if path.size() <= 1:
		return false
	path.pop_back()
	return true

func route_clear(i: int) -> bool:
	var path: Array = d["entities"][i]["path"]
	if path.size() <= 1:
		return false
	d["entities"][i]["path"] = [path[0]]
	return true

## 往復（pingpong）と一周（loop）を切りかえる。
func toggle_mode(i: int) -> void:
	var e: Dictionary = d["entities"][i]
	e["mode"] = "loop" if e.get("mode", "pingpong") == "pingpong" else "pingpong"

static func loop_closed(path: Array) -> bool:
	if path.size() < 4:
		return false
	return absi(path[0][0] - path[-1][0]) + absi(path[0][1] - path[-1][1]) == 1

# ---- 向き・撃つ間・高さ ----

## 向きを右回りに変える（射手・イノシシ・坂）。鏡は / と \ を入れかえる。
func turn(i: int) -> void:
	var e: Dictionary = d["entities"][i]
	if e["type"] == "mirror":
		e["kind"] = "\\" if e.get("kind", "/") == "/" else "/"
		return
	if e["type"] == "shadow":
		e["mirror"] = not e.get("mirror", false)
		return
	var k := DIR_NAMES.find(e.get("dir", "S"))
	e["dir"] = DIR_NAMES[(k + 1) % 4]

func set_period(i: int, add: int) -> void:
	var e: Dictionary = d["entities"][i]
	e["period"] = clampi(int(e.get("period", 2)) + add, 2, 4)
	e["phase"] = mini(int(e.get("phase", 0)), int(e["period"]) - 1)

func set_phase(i: int, add: int) -> void:
	var e: Dictionary = d["entities"][i]
	var per := maxi(2, int(e.get("period", 2)))
	e["phase"] = posmod(int(e.get("phase", 0)) + add, per)

func toggle_archer_rotate(i: int) -> void:
	var e: Dictionary = d["entities"][i]
	var cur := int(e.get("rotate", 0))
	e["rotate"] = 1 if cur == 0 else (-1 if cur == 1 else 0)

func toggle_gate_invert(i: int) -> void:
	var e: Dictionary = d["entities"][i]
	e["invert"] = not e.get("invert", false)

func platform_height(i: int, add: int) -> void:
	var e: Dictionary = d["entities"][i]
	var min_h := 1
	for v in e.get("cells", []):
		min_h = maxi(min_h, height(Vector2i(v[0], v[1])) + 1)
	e["h"] = clampi(int(e.get("h", 2)) + add, min_h, MAX_H + 2)

## 動く床の下がった高さを変える（0 以上、上がった高さより1段以上下）。
func lift_low(i: int, add: int) -> void:
	var e: Dictionary = d["entities"][i]
	e["low"] = clampi(int(e.get("low", 0)) + add, 0, int(e.get("high", 1)) - 1)

## 動く床の上がった高さを変える（下がった高さより1段以上上、MAX_H まで）。
func lift_high(i: int, add: int) -> void:
	var e: Dictionary = d["entities"][i]
	e["high"] = clampi(int(e.get("high", 1)) + add, int(e.get("low", 0)) + 1, MAX_H)

# ---- つなぐ（押し板・水晶 → 門・動く床・磁石） ----

## 選んだ押し板・水晶（i）から、c にある門・動く床・磁石へつなぐ。もうつながっていれば外す。何か変わったら true。
func link_click(i: int, c: Vector2i) -> bool:
	var src: Dictionary = d["entities"][i]
	var j := entity_at(c)
	if j < 0 or j == i or not d["entities"][j]["type"] in TARGETS:
		return false
	var dst: Dictionary = d["entities"][j]
	var ch: String = src.get("channel", "")
	var dch: String = dst.get("channel", "")
	if ch != "" and dch == ch:
		# 外す：門・動く床は自分だけの色に、磁石はいつも引くに戻す
		if dst["type"] == "magnet":
			dst.erase("channel")
		else:
			dst["channel"] = _free_channel()
		return true
	if ch == "" or not _has_targets(ch, i):
		# つなぎ先のない押し板は、門の側の色に入る（2つの押し板で同じ門を開けられる）
		if dch != "" and _has_triggers(dch):
			src["channel"] = dch
			return true
		if ch == "":
			ch = _free_channel()
			src["channel"] = ch
	dst["channel"] = ch
	return true

## i の押し板・水晶がつながっている物の番号。
func links_of(i: int) -> Array:
	var ch: String = d["entities"][i].get("channel", "")
	var out: Array = []
	if ch == "":
		return out
	var ents: Array = d["entities"]
	for j in ents.size():
		if j != i and ents[j]["type"] in TARGETS and ents[j].get("channel", "") == ch:
			out.append(j)
	return out

func _has_targets(ch: String, except := -1) -> bool:
	var ents: Array = d["entities"]
	for j in ents.size():
		if j != except and ents[j]["type"] in TARGETS and ents[j].get("channel", "") == ch:
			return true
	return false

func _has_triggers(ch: String) -> bool:
	for e in d["entities"]:
		if e["type"] in TRIGGERS and e.get("channel", "") == ch:
			return true
	return false

## まだだれも使っていない色（チャンネル）の名前。
func _free_channel() -> String:
	var used := {}
	for e in d["entities"]:
		if e.has("channel"):
			used[e["channel"]] = true
	for k in 26:
		var name := char(97 + k)
		if not used.has(name):
			return name
	var n := 27
	while used.has("c%d" % n):
		n += 1
	return "c%d" % n

static func _cell_count(list: Array, c: Vector2i) -> int:
	var n := 0
	for v in list:
		if v[0] == c.x and v[1] == c.y:
			n += 1
	return n

static func _has_cell(list: Array, c: Vector2i) -> bool:
	for v in list:
		if v[0] == c.x and v[1] == c.y:
			return true
	return false

static func _touches(list: Array, c: Vector2i) -> bool:
	for v in list:
		if absi(v[0] - c.x) + absi(v[1] - c.y) == 1:
			return true
	return false

static func _cells_of(e: Dictionary) -> Array:
	var out: Array = []
	if e.has("cell"):
		out.append(Vector2i(e["cell"][0], e["cell"][1]))
	for k in ["cells", "path"]:
		if e.has(k):
			for v in e[k]:
				out.append(Vector2i(v[0], v[1]))
	return out

## 遊べる形か（主人公がいる・目標がある・旗が目標なら旗がある・敵を倒すなら敵がいる・ワープは2つずつ）。だめなら理由。
## これがあるうちは、ためせない。
func problem() -> String:
	if hero_cell().x < 0:
		return "主人公を置こう"
	var objs: Array = d["objectives"]
	if objs.is_empty():
		return "目標を選ぼう"
	var flag := false
	for row in d["objects"]:
		if row.contains("G"):
			flag = true
	if objs.has("goal") and not flag:
		return "旗を置こう（目標が「旗まで」）"
	if objs.has("defeat") and not d["entities"].any(func(e): return e["type"] in ENEMIES):
		return "敵を置こう（目標が「敵をすべて倒す」）"
	for e in d["entities"]:
		if e["type"] == "teleport" and e["cells"].size() != 2:
			return "ワープ床は2つで1組"
	return ""

## まだ決めていないかもしれない所（ためす前に注意する。そのままでもためせる）。
func warnings() -> Array:
	var out: Array = []
	var ents: Array = d["entities"]
	for i in ents.size():
		var e: Dictionary = ents[i]
		var t: String = e["type"]
		var msg := ""
		if t in TRIGGERS and not _has_targets(e.get("channel", ""), i):
			msg = "%sが何ともつながっていない" % NAMES[t]
		elif t in ["gate", "lift"] and not _has_triggers(e.get("channel", "")):
			msg = "%sが押し板や水晶とつながっていない" % NAMES[t]
		elif t == "magnet" and e.get("channel", "") != "" and not _has_triggers(e["channel"]):
			msg = "磁石が押し板や水晶とつながっていない"
		elif t in WALKERS and e.get("mode", "pingpong") == "loop" and not loop_closed(e["path"]):
			msg = "%sの一周の道が閉じていない" % NAMES[t]
		if msg != "" and not out.has(msg):
			out.append(msg)
	return out

## 作った人がクリアしたターン数を最短にする。目標ターン数は作った人が決める（最短より少なくはできない）。
func set_result(best_turns: int, sol := []) -> void:
	var prev := int(d.get("best", 0))
	d["best"] = best_turns if prev <= 0 else mini(prev, best_turns)
	d["par"] = maxi(int(d["par"]), int(d["best"]))
	if not sol.is_empty() and (best_turns <= int(d["best"]) or not d.has("solution")):
		d["solution"] = sol.duplicate()
