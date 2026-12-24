class_name Marathon
extends RefCounted
## 勝ち抜き（2026-12-24、やりこみ。design.md 15章【提案】）：いくつかの面を続けて遊ぶ。1手戻す・やり直すは使えず、
## 失敗（やられる・ターン切れ・あきらめる）は合わせて3回でおわり。クリアしたターン数の合計を記録する。

const LIVES := 3
## コース：id・名前・面・開く条件の面（クリアしていれば開く）
static func courses() -> Array:
	var out: Array = []
	for r in Regions.LIST.size():
		out.append({"id": "r%d" % r, "name": Regions.LIST[r]["name"], "stages": Regions.LIST[r]["stages"], "need": Regions.LIST[r]["stages"][9]})
	out.append({"id": "boss", "name": "ぬし5連戦", "stages": Regions.LIST.map(func(r): return r["stages"][9]), "need": Regions.last_id()})
	return out

static func course(course_id: String) -> Dictionary:
	for c in courses():
		if c["id"] == course_id:
			return c
	return {}

static func open(p: Progress, c: Dictionary) -> bool:
	return p.cleared(c["need"])

var id := ""
var stages: Array = []
var at := 0
var turns := 0
var misses := 0

static func begin(course_id: String) -> Marathon:
	var m := Marathon.new()
	m.id = course_id
	m.stages = course(course_id)["stages"]
	return m

func stage_id() -> String:
	return stages[at]

func lives() -> int:
	return LIVES - misses

func over() -> bool:
	return misses >= LIVES

func done() -> bool:
	return at >= stages.size()

func clear(used: int) -> void:
	turns += used
	at += 1

func miss() -> void:
	misses += 1

## 最後まで勝ち抜いた記録を入れる。失敗が少ない方、同じならターン数が少ない方がよい。新しい記録なら true。
func record(p: Progress) -> bool:
	if not done():
		return false
	var old: Dictionary = p.runs.get(id, {})
	if not old.is_empty() and [int(old["miss"]), int(old["turns"])] <= [misses, turns]:
		return false
	p.runs[id] = {"turns": turns, "miss": misses}
	return true

## コースの最短の合計（記録の横に出す目安）。
static func best_total(c: Dictionary) -> int:
	var n := 0
	for sid in c["stages"]:
		n += Regions.best_turns(sid)
	return n
