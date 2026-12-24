class_name Extras
extends RefCounted
## やりこみのまとめ（2026-12-24、design.md 15章【提案】）：試練の箱庭が開く条件・鉄球の見た目・達成率と称号・遊んだ記録。

## 試練の箱庭は、挑戦を TRIAL_STEP 個達成するごとに1面開く
const TRIAL_STEP := 2

static func trial_need(id: String) -> int:
	return (Regions.TRIALS.find(id) + 1) * TRIAL_STEP

static func trial_open(p: Progress, id: String) -> bool:
	return Regions.is_trial(id) and Challenges.count(p) >= trial_need(id)

## 開いている試練と鉄球の見た目の名前（クリアの前と後で比べて、新しく開いたものを知らせる）。
static func opened(p: Progress) -> Array:
	return Regions.TRIALS.filter(func(id): return trial_open(p, id)).map(func(id): return "やりこみの" + Regions.label(id)) \
		+ BALLS.filter(func(b): return ball_open(p, b)).map(func(b): return "鉄球「%s」" % b["name"])

static func trials_cleared(p: Progress) -> int:
	return Regions.TRIALS.filter(func(id): return p.cleared(id)).size()

static func runs_done(p: Progress) -> int:
	return Marathon.courses().filter(func(c): return p.runs.has(c["id"])).size()

static func hidden_cleared(p: Progress) -> int:
	return Regions.all_ids().filter(func(id): return Regions.is_hidden(id) and p.cleared(id)).size()

## 鉄球の見た目：id（HeroModel.BALL_COLORS）・名前・開く条件（kind と n）
const BALLS := [
	{"id": "ball_1", "name": "鉄球", "kind": "", "n": 0},
	{"id": "ball_rock", "name": "岩の玉", "kind": "challenge", "n": 5},
	{"id": "ball_heavy", "name": "黒鉄の玉", "kind": "challenge", "n": 15},
	{"id": "ball_wide", "name": "青銅の玉", "kind": "challenge", "n": 30},
	{"id": "ball_spike", "name": "苔の玉", "kind": "challenge", "n": 45},
	{"id": "ball_star", "name": "月の玉", "kind": "challenge", "n": 60},
	{"id": "ball_ember", "name": "あかがねの玉", "kind": "trial", "n": 5},
	{"id": "ball_lava", "name": "溶岩の玉", "kind": "trial", "n": 10},
	{"id": "ball_meteor", "name": "夜の玉", "kind": "trial", "n": 0},
	{"id": "ball_chain", "name": "銀の玉", "kind": "run", "n": 1},
	{"id": "ball_quake", "name": "金の玉", "kind": "run", "n": 6},
]

static func ball(id: String) -> Dictionary:
	for b in BALLS:
		if b["id"] == id:
			return b
	return BALLS[0]

## 条件の数（n が 0 の試練は「すべて」）。
static func ball_need(b: Dictionary) -> int:
	return Regions.TRIALS.size() if b["kind"] == "trial" and b["n"] == 0 else int(b["n"])

static func ball_open(p: Progress, b: Dictionary) -> bool:
	match b["kind"]:
		"challenge":
			return Challenges.count(p) >= ball_need(b)
		"trial":
			return trials_cleared(p) >= ball_need(b)
		"run":
			return runs_done(p) >= ball_need(b)
	return true

static func ball_text(b: Dictionary) -> String:
	match b["kind"]:
		"challenge":
			return "挑戦を%d個達成する" % ball_need(b)
		"trial":
			return "試練の箱庭を%d面クリアする" % ball_need(b)
		"run":
			return "勝ち抜きを%dコース終える" % ball_need(b)
	return "はじめから持っている"

## ボタンに出す短い条件。
static func ball_short(b: Dictionary) -> String:
	return {"challenge": "挑戦 %d個", "trial": "試練 %d面", "run": "勝ち抜き %d"}.get(b["kind"], "%d") % ball_need(b)

## 使っている鉄球の見た目（まだ開いていないものなら、ふつうの鉄球）。
static func ball_in_use(p: Progress) -> String:
	var b := ball(p.ball)
	return b["id"] if ball_open(p, b) else BALLS[0]["id"]

## 達成率のもと：[名前, 今, 全部]
static func parts(p: Progress) -> Array:
	return [
		["星", Regions.total_stars(p), Regions.main_ids().size() * 3],
		["記憶のかけら", Regions.total_shards(p), Regions.main_ids().size()],
		["裏ステージ", hidden_cleared(p), Regions.LIST.size() * 2],
		["挑戦", Challenges.count(p), Challenges.total()],
		["試練の箱庭", trials_cleared(p), Regions.TRIALS.size()],
		["勝ち抜き", runs_done(p), Marathon.courses().size()],
	]

## 達成率（％）。1つでも残っていれば 100 にはならない。
static func percent(p: Progress) -> int:
	var sum := 0.0
	var full := true
	var list := parts(p)
	for v in list:
		sum += float(v[1]) / float(v[2])
		full = full and v[1] >= v[2]
	return 100 if full else mini(99, floori(sum / list.size() * 100.0))

## 称号：[達成率, 名前]
const TITLES := [[0, "かけ出しの灯り手"], [15, "箱庭の旅人"], [30, "灯り手"], [50, "箱庭の読み手"], [75, "箱庭の達人"], [100, "灯りの瞳を継ぐ者"]]

static func title(p: Progress) -> String:
	var pc := percent(p)
	var out: String = TITLES[0][1]
	for t in TITLES:
		if pc >= t[0]:
			out = t[1]
	return out

## 遊んだ時間（"3時間12分"）。
static func time_text(sec: float) -> String:
	var m := int(sec / 60.0)
	return "%d時間%d分" % [m / 60, m % 60] if m >= 60 else "%d分" % m
