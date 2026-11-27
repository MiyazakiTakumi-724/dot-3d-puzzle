class_name Regions
extends RefCounted
## 地方（2026-11-27）：10面ずつ。10面目はぬし（ボス）。地方ごとに裏ステージが2つあり、記憶のかけらを集めると開く。
## 全部で5つの地方・50面の予定（docs/design.md 9章）。今は地方1・2だけ。

## 地方：name・stages（本編の id、順番）・hidden（裏ステージの id）・need（裏ステージが開くかけらの数）
const LIST := [
	{"name": "はじまりの草原", "stages": ["01", "02", "03", "04", "05", "06", "07", "08", "09", "10"],
		"hidden": ["hidden/1a", "hidden/1b"], "need": [5, 10]},
	{"name": "見張りの丘", "stages": ["11", "12", "13", "14", "15", "16", "17", "18", "19", "20"],
		"hidden": ["hidden/2a", "hidden/2b"], "need": [5, 10]},
]
## まだ作っていない地方の名前（ステージを選ぶ画面に「？」で出す）
const LATER := ["霧の森", "溶岩の谷", "闇の塔"]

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

static func is_hidden(id: String) -> bool:
	return id.begins_with("hidden/")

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

## 遊べるか。本編は前のステージをクリアしていれば。裏ステージは、その地方のかけらが need 個あれば。
static func unlocked(progress: Progress, id: String) -> bool:
	var r := region_of(id)
	if r < 0:
		return false
	if is_hidden(id):
		var k: int = LIST[r]["hidden"].find(id)
		return shard_count(progress, r) >= LIST[r]["need"][k]
	var ids := main_ids()
	var i := ids.find(id)
	return i == 0 or progress.cleared(ids[i - 1])

## 地方が開いているか（はじめのステージが遊べるか）。
static func region_open(progress: Progress, region: int) -> bool:
	return region < LIST.size() and unlocked(progress, LIST[region]["stages"][0])

## クリアのあとの「次のステージ」（本編の次。地方の最後や裏ステージのあとは ""）。
static func next_id(id: String) -> String:
	if is_hidden(id):
		return ""
	var ids := main_ids()
	var i := ids.find(id)
	return ids[i + 1] if i >= 0 and i + 1 < ids.size() else ""

## 画面に出すステージの番号（"3"・"裏1-2" など）。
static func label(id: String) -> String:
	if is_hidden(id):
		var r := region_of(id)
		return "裏%d-%d" % [r + 1, LIST[r]["hidden"].find(id) + 1]
	return str(main_ids().find(id) + 1)
