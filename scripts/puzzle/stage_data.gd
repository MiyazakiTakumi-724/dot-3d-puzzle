class_name StageData
extends RefCounted
## 1つのステージのデータ（stages/*.json）。描画に依存しない。後でステージを作るモードがそのまま読み書きできる形にしておく。
##
## heights：数字＝高さ（0〜9）、. ＝島の外。objects：. なし、T 木、R 岩、~ 水、F 花、G 旗、@ 主人公の初めの場所。
## entities：敵とギミックの一覧（docs/design.md 6章）。マスは [x, y]。

const DIR_NAMES := ["N", "E", "S", "W"]

var id := ""
var name := ""
var points := ""  # ポイント：そのステージで覚えること（Z でいつでも出す。新しいギミックが出たときは初めに出す）
var hint := ""  # ヒント：解くのに大事なこと（同じステージで2回続けて失敗したときだけ出せる。やさしいステージは空）
var size := Vector2i(6, 6)
var heights: Array = []  # [y][x] の int。島の外は -1
var objects := {}  # Vector2i -> 記号（"T" "R" "~" "F" "G"）
var start := Vector2i.ZERO
var start_dir := 2  # 初めの向き（0 北 1 東 2 南 3 西）
var start_layer := 0  # 初めの床（0 地面、1 浮き足場）
var hero_ball := true  # 初めから鉄球を持っているか
var start_ladders := 0
var start_ropes := 0
var objectives: Array = ["goal"]  # "goal" 旗まで / "defeat" 敵を全員倒す
var par := 0  # 目標ターン数
var best := 0  # 最短の手数（tools/solve.gd が書く。目安）
var theme := "grass"
var entities: Array = []  # Dictionary の配列（マスは Vector2i に直してある）
var solution: Array = []  # 最短の手順（"N"・"drop:E"・"drop:down"・"ladder:S"・"descend"。tools/solve.gd が書く。テストがなぞる）
var shard_solution: Array = []  # 記憶のかけらを拾ってクリアする最短の手順（tools/solve.gd が書く）

static func load_file(path: String) -> StageData:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_error("ステージが読めない：%s" % path)
		return null
	var d = JSON.parse_string(f.get_as_text())
	if typeof(d) != TYPE_DICTIONARY:
		push_error("ステージの JSON がこわれている：%s" % path)
		return null
	var s := from_dict(d)
	s.id = path.get_file().get_basename()
	return s

static func from_dict(d: Dictionary) -> StageData:
	var s := StageData.new()
	s.name = d.get("name", "")
	s.points = d.get("points", "")
	s.hint = d.get("hint", "")
	s.start_layer = int(d.get("start_layer", 0))
	s.solution = d.get("solution", [])
	s.shard_solution = d.get("shard_solution", [])
	s.objectives = d.get("objectives", ["goal"])
	s.par = int(d.get("par", 0))
	s.best = int(d.get("best", 0))
	s.theme = d.get("theme", "grass")
	s.hero_ball = d.get("hero_ball", true)
	s.start_ladders = clampi(int(d.get("start_ladders", 0)), 0, 3)
	s.start_ropes = clampi(int(d.get("start_ropes", 0)), 0, 3)
	s.start_dir = DIR_NAMES.find(d.get("start_dir", "S"))
	var rows: Array = d.get("heights", [])
	var objs: Array = d.get("objects", [])
	s.size = Vector2i(rows[0].length() if rows.size() > 0 else 0, rows.size())
	for y in rows.size():
		var row: Array = []
		for x in s.size.x:
			var ch: String = rows[y][x] if x < rows[y].length() else "."
			row.append(int(ch) if ch.is_valid_int() else -1)
			var oc: String = objs[y][x] if y < objs.size() and x < objs[y].length() else "."
			if oc == "@":
				s.start = Vector2i(x, y)
			elif oc != ".":
				s.objects[Vector2i(x, y)] = oc
		s.heights.append(row)
	for e in d.get("entities", []):
		s.entities.append(_read_entity(e))
	return s

## JSON の形に戻す（ステージを作るモード用。from_dict と往復できる）。
func to_dict() -> Dictionary:
	var rows: Array = []
	var objs: Array = []
	for y in size.y:
		var r := ""
		var o := ""
		for x in size.x:
			var h: int = heights[y][x]
			r += "." if h < 0 else str(h)
			var c := Vector2i(x, y)
			o += "@" if c == start else objects.get(c, ".")
		rows.append(r)
		objs.append(o)
	var ents: Array = []
	for e in entities:
		ents.append(_write_entity(e))
	var d := {"name": name, "points": points, "hint": hint, "objectives": objectives, "par": par, "best": best, "theme": theme,
		"hero_ball": hero_ball, "start_dir": DIR_NAMES[start_dir], "heights": rows, "objects": objs, "entities": ents}
	if start_layer != 0:
		d["start_layer"] = start_layer
	if start_ladders > 0:
		d["start_ladders"] = start_ladders
	if start_ropes > 0:
		d["start_ropes"] = start_ropes
	if not solution.is_empty():
		d["solution"] = solution
	if not shard_solution.is_empty():
		d["shard_solution"] = shard_solution
	return d

static func _cell(v) -> Vector2i:
	return Vector2i(int(v[0]), int(v[1]))

static func _read_entity(e: Dictionary) -> Dictionary:
	var out := e.duplicate(true)
	for key in out:
		if typeof(out[key]) == TYPE_FLOAT:
			out[key] = int(out[key])  # JSON の数は小数で読まれる
	for key in ["cell"]:
		if out.has(key):
			out[key] = _cell(out[key])
	for key in ["cells", "path", "towers", "dens"]:
		if out.has(key):
			var list: Array = []
			for v in out[key]:
				list.append(_cell(v))
			out[key] = list
	if out.has("paths"):  # 溶岩の大ガメの道（道のならび）
		var paths: Array = []
		for pth in out["paths"]:
			var list: Array = []
			for v in pth:
				list.append(_cell(v))
			paths.append(list)
		out["paths"] = paths
	for key in ["dir", "view"]:
		if out.has(key) and typeof(out[key]) == TYPE_STRING:
			out[key] = DIR_NAMES.find(out[key])
	return out

static func _write_entity(e: Dictionary) -> Dictionary:
	var out := e.duplicate(true)
	if out.has("cell"):
		out["cell"] = [out["cell"].x, out["cell"].y]
	for key in ["cells", "path", "towers", "dens"]:
		if out.has(key):
			var list: Array = []
			for v: Vector2i in out[key]:
				list.append([v.x, v.y])
			out[key] = list
	if out.has("paths"):
		var paths: Array = []
		for pth in out["paths"]:
			var list: Array = []
			for v: Vector2i in pth:
				list.append([v.x, v.y])
			paths.append(list)
		out["paths"] = paths
	for key in ["dir", "view"]:
		if out.has(key) and typeof(out[key]) == TYPE_INT:
			out[key] = DIR_NAMES[out[key]]
	return out

func in_bounds(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < size.x and c.y < size.y

## 地図の高さ（島の外は -1）。動く床は PuzzleState が変える。
func base_height(c: Vector2i) -> int:
	return heights[c.y][c.x] if in_bounds(c) else -1

## このステージに出てくるもの（図鑑の id。ギミック・敵・道具・地形）。初めて出たものはポイントを出す。
func kinds() -> Array:
	var out: Array = []
	if objectives.has("goal"):
		out.append("flag")
	if start_ladders > 0 and not out.has("ladder"):
		out.append("ladder")
	if start_ropes > 0 and not out.has("rope"):
		out.append("rope")
	for c in objects:
		if objects[c] == "~" and not out.has("water"):
			out.append("water")
	for e in entities:
		var k: String = e["type"]
		if k == "item":
			k = e.get("kind", "ladder")
		if k == "ball":
			continue
		if e.get("boss", false):
			k = "boss_" + k
		if not out.has(k):
			out.append(k)
	return out

func has_platforms() -> bool:
	for e in entities:
		if e["type"] == "platform":
			return true
	return false

func goal_cells() -> Array:
	var out: Array = []
	for c in objects:
		if objects[c] == "G":
			out.append(c)
	return out
