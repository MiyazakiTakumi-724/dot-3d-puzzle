class_name Achievements
extends RefCounted
## 実績（2026-12-24、Steam に出す準備）。取れたかどうかは記録（Progress）だけから決めるので、前からの記録でもさかのぼって取れる。
## id は Steamworks の「API 名」と同じにする（docs/steam-release.md に登録する一覧がある。変えたらそちらも直す）。

## id・name（名前）・text（条件）・kind と n（条件の種類と数。_met を見る）
const LIST := [
	{"id": "FIRST_CLEAR", "name": "はじめの一歩", "text": "ステージを1つクリアする", "kind": "clear", "n": 1},
	{"id": "BOSS_1", "name": "草原のぬし", "text": "大イノシシを倒す", "kind": "boss", "n": 0},
	{"id": "BOSS_2", "name": "丘のぬし", "text": "塔の射手長を倒す", "kind": "boss", "n": 1},
	{"id": "BOSS_3", "name": "森のぬし", "text": "霧の大狼を倒す", "kind": "boss", "n": 2},
	{"id": "BOSS_4", "name": "谷のぬし", "text": "溶岩の大ガメを倒す", "kind": "boss", "n": 3},
	{"id": "BOSS_5", "name": "灯りを継ぐ者", "text": "闇の王の影を倒す", "kind": "boss", "n": 4},
	{"id": "BEST_1", "name": "むだのない道", "text": "本編のステージを最短の手数でクリアする", "kind": "best", "n": 1},
	{"id": "BEST_10", "name": "読みの達人", "text": "本編の10ステージを最短の手数でクリア", "kind": "best", "n": 10},
	{"id": "BEST_25", "name": "箱庭の軍師", "text": "本編の25ステージを最短の手数でクリア", "kind": "best", "n": 25},
	{"id": "BEST_50", "name": "すべてを見通す目", "text": "本編の全ステージを最短の手数でクリア", "kind": "best", "n": 50},
	{"id": "SHARD_10", "name": "よみがえる記憶", "text": "記憶のかけらを10個持ち帰る", "kind": "shard", "n": 10},
	{"id": "SHARD_25", "name": "寄り道の名人", "text": "記憶のかけらを25個持ち帰る", "kind": "shard", "n": 25},
	{"id": "SHARD_50", "name": "瞳の記憶", "text": "記憶のかけらをすべて持ち帰る", "kind": "shard", "n": 50},
	{"id": "HIDDEN_1", "name": "裏の箱庭", "text": "裏ステージを1つクリアする", "kind": "hidden", "n": 1},
	{"id": "HIDDEN_10", "name": "裏の裏まで", "text": "裏ステージをすべてクリアする", "kind": "hidden", "n": 10},
	{"id": "BORROWED", "name": "敵の力を借りて", "text": "射手の弾で、ほかの敵を倒す", "kind": "flag", "flag": "borrowed"},
	{"id": "CHALLENGE_1", "name": "もう一つの条件", "text": "挑戦を1つ達成する", "kind": "challenge", "n": 1},
	{"id": "CHALLENGE_30", "name": "条件つきの名手", "text": "挑戦を30個達成する", "kind": "challenge", "n": 30},
	{"id": "CHALLENGE_60", "name": "挑む者", "text": "挑戦をすべて達成する", "kind": "challenge", "n": 60},
	{"id": "TRIAL_1", "name": "試練のはじまり", "text": "試練の箱庭を1面クリアする", "kind": "trial", "n": 1},
	{"id": "TRIAL_ALL", "name": "試練を越えて", "text": "試練の箱庭をすべてクリアする", "kind": "trial", "n": 0},
	{"id": "RUN_1", "name": "一気に駆ける", "text": "勝ち抜きを1コース終える", "kind": "run", "n": 1},
	{"id": "RUN_BOSS", "name": "ぬしたちの宴", "text": "ぬし5連戦を勝ち抜く", "kind": "run_id", "run": "boss"},
	{"id": "RUN_NO_MISS", "name": "無傷の旅", "text": "失敗なしで勝ち抜きを終える", "kind": "no_miss"},
	{"id": "CODEX", "name": "箱庭博士", "text": "図鑑をすべてうめる", "kind": "codex"},
	{"id": "COMPLETE", "name": "灯りの瞳を継ぐ者", "text": "達成率を100％にする", "kind": "complete"},
	{"id": "MAKER", "name": "箱庭の作り手", "text": "自分で作った面をためしてクリアする", "kind": "flag", "flag": "made"},
]

static func find(id: String) -> Dictionary:
	for a in LIST:
		if a["id"] == id:
			return a
	return {}

## 今の記録で取れている実績の id（一覧の順）。
static func earned(p: Progress) -> Array:
	var count := _counts(p)
	return LIST.filter(func(a): return _met(p, a, count)).map(func(a): return a["id"])

## 新しく取れたものを記録に入れて、その id を返す（保存は呼ぶ側で）。
static func update(p: Progress) -> Array:
	var fresh := earned(p).filter(func(id): return not p.achieved.has(id))
	for id in fresh:
		p.achieved[id] = true
	return fresh

static func _counts(p: Progress) -> Dictionary:
	var c := {"clear": 0, "best": 0, "hidden": 0, "shard": Regions.total_shards(p),
		"challenge": Challenges.count(p), "trial": Extras.trials_cleared(p), "run": Extras.runs_done(p)}
	for id in Regions.all_ids():
		if not p.cleared(id):
			continue
		c["clear"] += 1
		if Regions.is_hidden(id):
			c["hidden"] += 1
		elif p.best[id] <= Regions.best_turns(id):
			c["best"] += 1
	return c

static func _met(p: Progress, a: Dictionary, count: Dictionary) -> bool:
	match a["kind"]:
		"boss":
			return p.cleared(Regions.LIST[a["n"]]["stages"][9])
		"flag":
			return p.flags.has(a["flag"])
		"codex":
			return Codex.ENTRIES.keys().all(func(id): return p.has_seen(id))
		"trial":
			return count["trial"] >= (a["n"] if a["n"] > 0 else Regions.TRIALS.size())
		"run_id":
			return p.runs.has(a["run"])
		"no_miss":
			return p.runs.values().any(func(r): return r["miss"] == 0)
		"complete":
			return Extras.percent(p) >= 100
	return count[a["kind"]] >= a["n"]
