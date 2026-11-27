class_name StageEdit
extends RefCounted
## カスタムのステージを作る（2026-11-27）：ステージの JSON の形（StageData.to_dict と同じ）を、道具でマスごとに書きかえる。
## 描くのは scripts/play/editor.gd。ここは描画に依存しないので単体テストできる。

const MIN_SIZE := 5
const MAX_SIZE := 12
const MAX_H := 6
const DIR_NAMES := ["N", "E", "S", "W"]

## 道具：id -> [名前, 図鑑の id（見たことがあれば使える。"" はいつでも）]
const TOOLS := {
	"up": ["高く", ""], "down": ["低く", ""], "void": ["穴", ""],
	"tree": ["木", ""], "rock": ["岩", ""], "water": ["水", "water"],
	"hero": ["主人公", ""], "flag": ["旗", ""],
	"slime": ["スライム", "slime"], "archer": ["射手", "archer"], "boar": ["イノシシ", "boar"],
	"plate": ["押し板", "plate"], "gate": ["門", "gate"], "crystal": ["水晶", "crystal"], "lift": ["動く床", "lift"],
	"magnet": ["磁石", "magnet"], "teleport": ["ワープ床", "teleport"], "spring": ["ジャンプ台", "spring"],
	"crumble": ["崩れる床", "crumble"], "platform": ["浮き足場", "platform"], "ice": ["氷", "ice"],
	"mirror": ["鏡", "mirror"], "crate": ["木の箱", "crate"], "slope": ["坂", "slope"],
	"ladder": ["はしご", "ladder"], "rope": ["縄", "rope"], "spare": ["予備の鉄球", "spare"],
	"erase": ["消す", ""],
}
## 1マスに1つの物（cell を持つ）
const SINGLE := ["archer", "boar", "plate", "gate", "crystal", "magnet", "spring", "mirror"]
## いくつものマスをまとめて持つ物（cells）
const MULTI := ["crumble", "ice", "crate"]
const ITEMS := ["ladder", "rope", "spare"]

var d := {}

static func blank(n := 7) -> StageEdit:
	var e := StageEdit.new()
	var heights: Array = []
	var objects: Array = []
	for y in n:
		heights.append("0".repeat(n))
		objects.append(".".repeat(n))
	e.d = {"name": "わたしのステージ", "points": "", "hint": "", "objectives": ["goal"], "par": 20, "best": 0,
		"start_dir": "S", "theme": "grass", "heights": heights, "objects": objects, "entities": []}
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
		_set_obj(Vector2i(0, 0), "@")

## 道具を c に使う。dir は向き（0〜3）、ch は色（"a"・"b"・"c"）。何か変わったら true。
func apply(tool: String, c: Vector2i, dir := 2, ch := "a") -> bool:
	if not in_bounds(c):
		return false
	var h := height(c)
	match tool:
		"up":
			if h >= MAX_H:
				return false
			_set_height(c, maxi(0, h + 1))
			return true
		"down":
			if h <= 0:
				return false
			_set_height(c, h - 1)
			return true
		"void":
			if obj(c) == "@" or h < 0:
				return false
			erase(c)
			_set_height(c, -1)
			return true
		"tree", "rock", "water":
			if h < 0 or obj(c) == "@":
				return false
			_clear_cell_entities(c)
			_set_obj(c, {"tree": "T", "rock": "R", "water": "~"}[tool])
			return true
		"hero":
			if h < 0:
				return false
			var old := hero_cell()
			if old.x >= 0:
				_set_obj(old, ".")
			_clear_cell_entities(c)
			_set_obj(c, "@")
			return true
		"flag":
			if h < 0 or obj(c) == "@":
				return false
			_set_obj(c, "G")
			if not d["objectives"].has("goal"):
				d["objectives"].append("goal")
			return true
		"erase":
			return erase(c)
	if h < 0 or obj(c) in ["T", "R", "~"]:
		return false
	var ents: Array = d["entities"]
	if tool == "slime":
		for e in ents:
			if e["type"] != "slime":
				continue
			var path: Array = e["path"]
			var last := Vector2i(path[-1][0], path[-1][1])
			if absi(last.x - c.x) + absi(last.y - c.y) == 1 and not _has_cell(path, c):
				path.append([c.x, c.y])
				return true
		_clear_cell_entities(c)
		d["entities"].append({"type": "slime", "path": [[c.x, c.y]], "mode": "pingpong", "start": 0})
		return true
	if tool in ITEMS:
		_clear_cell_entities(c)
		d["entities"].append({"type": "item", "cell": [c.x, c.y], "kind": tool})
		return true
	if tool in SINGLE:
		for e in ents:
			if e["type"] == tool and e.has("cell") and Vector2i(e["cell"][0], e["cell"][1]) == c:
				# もう一度押すと向きや間を変える
				if tool == "archer":
					e["period"] = 2 + (int(e.get("period", 2)) - 1) % 3
					e["dir"] = DIR_NAMES[dir]
				elif tool == "boar":
					e["dir"] = DIR_NAMES[dir]
				elif tool == "mirror":
					e["kind"] = "\\" if e.get("kind", "/") == "/" else "/"
				elif e.has("channel"):
					e["channel"] = ch
				return true
		_clear_cell_entities(c)
		var ne := {"type": tool, "cell": [c.x, c.y]}
		match tool:
			"archer":
				ne["dir"] = DIR_NAMES[dir]
				ne["period"] = 2
				ne["phase"] = 0
			"boar":
				ne["dir"] = DIR_NAMES[dir]
			"mirror":
				ne["kind"] = "/"
			"plate", "gate", "crystal", "magnet":
				ne["channel"] = ch
		d["entities"].append(ne)
		return true
	# まとめて持つ物
	_clear_cell_entities(c)
	ents = d["entities"]
	var target = null
	for e in ents:
		if e["type"] != tool:
			continue
		match tool:
			"lift":
				if e.get("channel", "a") == ch:
					target = e
			"platform":
				if int(e.get("h", 0)) == h + 2:
					target = e
			"slope":
				if e.get("dir", "S") == DIR_NAMES[dir]:
					target = e
			"teleport":
				if e["cells"].size() < 2:
					target = e
			_:
				target = e
	if target == null:
		target = {"type": tool, "cells": []}
		match tool:
			"lift":
				target["channel"] = ch
				target["low"] = h
				target["high"] = mini(MAX_H, h + 2)
			"platform":
				target["h"] = h + 2
			"slope":
				target["dir"] = DIR_NAMES[dir]
		ents.append(target)
	target["cells"].append([c.x, c.y])
	return true

## c にある物を消す（主人公は残す。地形の木・岩・水・旗も消す）。
func erase(c: Vector2i) -> bool:
	var changed := _clear_cell_entities(c)
	if obj(c) in ["T", "R", "~", "G", "F"]:
		_set_obj(c, ".")
		changed = true
	return changed

func _clear_cell_entities(c: Vector2i) -> bool:
	var changed := false
	var keep: Array = []
	for e in d["entities"]:
		if e.has("cell") and Vector2i(e["cell"][0], e["cell"][1]) == c:
			changed = true
			continue
		if e["type"] == "slime" and _has_cell(e["path"], c):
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

static func _has_cell(list: Array, c: Vector2i) -> bool:
	for v in list:
		if v[0] == c.x and v[1] == c.y:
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
	if objs.has("defeat") and not d["entities"].any(func(e): return e["type"] in ["slime", "archer", "boar"]):
		return "敵を置こう（目標が「敵を全員倒す」）"
	for e in d["entities"]:
		if e["type"] == "teleport" and e["cells"].size() != 2:
			return "ワープ床は2つで1組"
	return ""

## 作った人がクリアしたターン数を最短にする。目標ターン数は作った人が決める（最短より少なくはできない）。
func set_result(best_turns: int) -> void:
	d["best"] = best_turns
	d["par"] = maxi(int(d["par"]), best_turns)
