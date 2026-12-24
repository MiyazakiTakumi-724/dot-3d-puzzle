class_name Regions
extends RefCounted
## 地方（2026-11-27）：10面ずつ。10面目はぬし（ボス）。地方ごとに裏ステージが2つあり、記憶のかけらを集めると開く。
## 全部で5つの地方・50面（docs/design.md 2章）。

## 地方：name・stages（本編の id、順番）・hidden（裏ステージの id）・need（裏ステージが開くかけらの数）
const LIST := [
	{"name": "はじまりの草原", "stages": ["01", "02", "03", "04", "05", "06", "07", "08", "09", "10"],
		"hidden": ["hidden/1a", "hidden/1b"], "need": [5, 10]},
	{"name": "見張りの丘", "stages": ["11", "12", "13", "14", "15", "16", "17", "18", "19", "20"],
		"hidden": ["hidden/2a", "hidden/2b"], "need": [5, 10]},
	{"name": "霧の森", "stages": ["21", "22", "23", "24", "25", "26", "27", "28", "29", "30"],
		"hidden": ["hidden/3a", "hidden/3b"], "need": [5, 10]},
	{"name": "溶岩の谷", "stages": ["31", "32", "33", "34", "35", "36", "37", "38", "39", "40"],
		"hidden": ["hidden/4a", "hidden/4b"], "need": [5, 10]},
	{"name": "闇の塔", "stages": ["41", "42", "43", "44", "45", "46", "47", "48", "49", "50"],
		"hidden": ["hidden/5a", "hidden/5b"], "need": [5, 10]},
]
## 試練の箱庭（2026-12-24、やりこみ）：挑戦を達成すると順に開く、本編とは別の面。星やかけらの合計には入れない
const TRIALS := ["trial/01", "trial/02", "trial/03", "trial/04", "trial/05", "trial/06", "trial/07", "trial/08", "trial/09", "trial/10",
	"trial/11", "trial/12", "trial/13", "trial/14", "trial/15", "trial/16", "trial/17", "trial/18", "trial/19", "trial/20"]
## まだ作っていない地方の名前（ステージを選ぶ画面に「？」で出す）。2026-11-27 に5地方そろった
const LATER := []

## 本編のステージの id（順番）。
static func main_ids() -> Array:
	var out: Array = []
	for r in LIST:
		out.append_array(r["stages"])
	return out

## すべてのステージの id（本編のあとに裏ステージ）。
static func all_ids() -> Array:
	var out := main_ids()
	for r in LIST:
		out.append_array(r["hidden"])
	return out

## 最後の面（地方5のぬし）。クリアすると終わりの言葉が出る。
static func last_id() -> String:
	return LIST[-1]["stages"][-1]

static func is_hidden(id: String) -> bool:
	return id.begins_with("hidden/")

static func is_trial(id: String) -> bool:
	return id.begins_with("trial/")

## id のステージがある地方の番号（なければ -1）。
static func region_of(id: String) -> int:
	for i in LIST.size():
		if LIST[i]["stages"].has(id) or LIST[i]["hidden"].has(id):
			return i
	return -1

## 地方で集めた記憶のかけらの数（裏ステージのぶんは数えない）。
static func shard_count(progress: Progress, region: int) -> int:
	var n := 0
	for id in LIST[region]["stages"]:
		if progress.shards.has(id):
			n += 1
	return n

## 地方でクリアした本編ステージの数。
static func region_cleared_count(progress: Progress, region: int) -> int:
	var n := 0
	for id in LIST[region]["stages"]:
		if progress.cleared(id):
			n += 1
	return n

## 遊べるか。1〜6面は1つずつ、以降は前の地方のぬしを倒していれば、同じ地方で2つ先まで並べて挑める。
## ぬし（10面目）は1つ前をクリアするか、同じ地方で7面以上クリアして2つ前を終えると開く。
## 裏ステージは、その地方のかけらが need 個あれば開く。
static func unlocked(progress: Progress, id: String) -> bool:
	if is_trial(id):
		return Extras.trial_open(progress, id)
	var r := region_of(id)
	if r < 0:
		return false
	if is_hidden(id):
		var k: int = LIST[r]["hidden"].find(id)
		return shard_count(progress, r) >= LIST[r]["need"][k]
	var ids := main_ids()
	var i := ids.find(id)
	if i == 0:
		return true
	if i <= 5:
		return progress.cleared(ids[i - 1])
	if not region_open(progress, r):
		return false
	var pos: int = LIST[r]["stages"].find(id)
	if pos == 0 or (pos == 1 and r > 0):
		return true
	if pos == 9:
		return progress.cleared(ids[i - 1]) or (region_cleared_count(progress, r) >= 7 and progress.cleared(ids[i - 2]))
	return progress.cleared(ids[i - 1]) or ((r > 0 or i >= 7) and pos >= 2 and progress.cleared(ids[i - 2]))

## 地方が開いているか（はじめの地方、または前の地方のぬしをクリアしていれば開く）。
static func region_open(progress: Progress, region: int) -> bool:
	if region < 0 or region >= LIST.size():
		return false
	return region == 0 or progress.cleared(LIST[region - 1]["stages"][9])

## クリアのあとの「次のステージ」（本編の次。地方の最後や裏ステージのあとは ""）。
static func next_id(id: String) -> String:
	if is_hidden(id):
		return ""
	if is_trial(id):
		var t := TRIALS.find(id)
		return TRIALS[t + 1] if t + 1 < TRIALS.size() else ""
	var ids := main_ids()
	var i := ids.find(id)
	return ids[i + 1] if i >= 0 and i + 1 < ids.size() else ""

## はじめの画面の「つづき」で入る面：まだクリアしていない一番先の本編の面。全部クリアしていれば最後の面（2026-11-29）。
static func continue_id(progress: Progress) -> String:
	for id in main_ids():
		if not progress.cleared(id):
			return id
	return last_id()

## 画面に出すステージの番号（"3"・"裏1-2" など）。
static func label(id: String) -> String:
	if is_hidden(id):
		var r := region_of(id)
		return "裏%d-%d" % [r + 1, LIST[r]["hidden"].find(id) + 1]
	if is_trial(id):
		return "試練%d" % (TRIALS.find(id) + 1)
	return str(main_ids().find(id) + 1)

static var _stage_par_cache := {}

static func _par_info(id: String) -> Array:
	if not _stage_par_cache.has(id):
		var s := StageData.load_file("res://stages/%s.json" % id)
		_stage_par_cache[id] = [s.best, s.par] if s != null else [0, 0]
	return _stage_par_cache[id]

## その面の最短の手数。
static func best_turns(id: String) -> int:
	return _par_info(id)[0]

static func total_stars(progress: Progress) -> int:
	var n := 0
	for id in main_ids():
		if progress.cleared(id):
			var info := _par_info(id)
			n += Progress.stars(progress.best[id], info[0], info[1])
	return n

static func total_shards(progress: Progress) -> int:
	var n := 0
	for id in main_ids():
		if progress.shards.has(id):
			n += 1
	return n

static func all_cleared(progress: Progress) -> bool:
	for id in all_ids():
		if not progress.cleared(id):
			return false
	return true

static func all_stars(progress: Progress) -> bool:
	return total_stars(progress) >= main_ids().size() * 3
