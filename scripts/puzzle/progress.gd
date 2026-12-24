class_name Progress
extends RefCounted
## クリアの記録（ステージの id → 一番少ないターン数）。user://progress.json に保存する。
## 設定（音・全画面・キーなど、その PC だけのもの）は settings.json に分ける。クラウドセーブで運ぶのは progress.json と custom/ だけ（2026-12-24）。
## 目標ターン数以内にクリアすると次のステージが開く（docs/design.md 1章）。

const PATH := "user://progress.json"

var best := {}  # id -> int
## 図鑑：遊んだステージに出てきたもの（Codex の id -> true）
var seen := {}
## 設定：効果音の大きさ（0 なし〜3 大、Sfx.level）・全画面
var sfx := 2
## BGM の大きさ（0 なし〜3 大、Bgm.level。2026-11-27）
var bgm := 2
var fullscreen := true
## 動きの速さ（0 ふつう / 1 はやい）
var anim_speed := 0
## グラフィック演出（0 ふつう / 1 リッチ）
var gfx_quality := 1
## カメラ回転感度（0: 0.5倍 / 1: 1倍 / 2: 1.5倍 / 3: 2倍）
const CAM_SENS_SCALES := [0.5, 1.0, 1.5, 2.0]
var cam_sens := 1

static func camera_sensitivity_scale(level: int) -> float:
	return CAM_SENS_SCALES[clampi(level, 0, CAM_SENS_SCALES.size() - 1)]
## 見たもの・したこと（"rules"：基本ルールの説明を見た、"scene_N"：話の場面を見た など）
var flags := {}
## 記憶のかけらを取ったステージ（id -> true）
var shards := {}
## 達成した挑戦（id -> true。Challenges）・勝ち抜きの記録（コース -> {turns, miss}。Marathon）・使う鉄球の見た目（Extras.BALLS）
var challenges := {}
var runs := {}
var ball := "ball_1"
## 遊んだ記録：ターン・鉄球を落とした数・倒した敵・クリア・失敗・時間（秒）
const STAT_KEYS := ["turns", "drops", "kills", "clears", "fails", "secs"]
var stats := {}
## キーの割り当て（2026-11-29、#195）
var keys := KeyBinds.new()

## 取れた実績（Achievements の id -> true）。知らせを1回だけにするため
var achieved := {}

## 設定のファイル（progress.json なら同じ所の settings.json）。
static func settings_path(path := PATH) -> String:
	if path == PATH:
		return "user://settings.json"
	return path.get_basename() + "_settings.json"

## JSON のファイルを読む。ないか、壊れていれば {}。
static func _read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or not (json.data is Dictionary):
		return {}
	return json.data

## 書いている途中で止まっても記録が消えないように、別のファイルに書いてから入れかえる。1つ前は .bak に残す。
static func write_json(path: String, d: Dictionary, keep_bak := true) -> void:
	var f := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(d, "  "))
	var ok := f.get_error() == OK
	f.close()
	if not ok:
		return
	if keep_bak and not _read(path).is_empty():
		DirAccess.rename_absolute(path, path + ".bak")
	DirAccess.rename_absolute(path + ".tmp", path)

func load_file(path := PATH) -> void:
	best = {}
	seen = {}
	flags = {}
	shards = {}
	achieved = {}
	challenges = {}
	runs = {}
	stats = {}
	ball = "ball_1"
	var d := _read(path)
	if d.is_empty():
		d = _read(path + ".bak")
	for k in d.get("best", {}):
		best[k] = int(d["best"][k])
	for k in d.get("seen", []):
		seen[k] = true
	for k in d.get("flags", []):
		flags[k] = true
	for k in d.get("shards", []):
		shards[k] = true
	for k in d.get("achieved", []):
		achieved[k] = true
	for k in d.get("challenges", []):
		challenges[k] = true
	for k in d.get("runs", {}):
		var r = d["runs"][k]
		if r is Dictionary:
			runs[k] = {"turns": int(r.get("turns", 0)), "miss": int(r.get("miss", 0))}
	for k in STAT_KEYS:
		if d.get("stats", {}).has(k):
			stats[k] = float(d["stats"][k])
	ball = str(d.get("ball", "ball_1"))
	# 2026-12-24 より前の記録は、設定も同じファイルに入っている
	var c := _read(settings_path(path))
	if c.is_empty():
		c = d
	sfx = clampi(int(c.get("sfx", 2)), 0, 3)
	bgm = clampi(int(c.get("bgm", 2)), 0, 3)
	fullscreen = bool(c.get("fullscreen", true))
	anim_speed = clampi(int(c.get("anim_speed", 0)), 0, 1)
	gfx_quality = clampi(int(c.get("gfx_quality", 1)), 0, 1)
	cam_sens = clampi(int(c.get("cam_sens", 1)), 0, 3)
	var kd = c.get("keys", {})
	if kd is Dictionary:
		keys.load_dict(kd)

func save_file(path := PATH) -> void:
	write_json(path, {"best": best, "seen": seen.keys(), "flags": flags.keys(), "shards": shards.keys(), "achieved": achieved.keys(),
		"challenges": challenges.keys(), "runs": runs, "stats": stats, "ball": ball})
	write_json(settings_path(path), {"sfx": sfx, "bgm": bgm, "fullscreen": fullscreen, "anim_speed": anim_speed,
		"gfx_quality": gfx_quality, "cam_sens": cam_sens, "keys": keys.to_dict()})

## ステージに出てくるもののうち、まだ図鑑にないもの。
func new_kinds(kinds: Array) -> Array:
	return kinds.filter(func(k): return not seen.has(k))

func add_stat(key: String, n := 1.0) -> void:
	stats[key] = float(stats.get(key, 0.0)) + n

## 図鑑に入れる。新しく入ったものがあれば true。
func mark_seen(kinds: Array) -> bool:
	var fresh := false
	for k in kinds:
		if not seen.has(k):
			seen[k] = true
			fresh = true
	return fresh

func has_seen(id: String) -> bool:
	return seen.has(id) or Codex.ALWAYS.has(id)

## クリアした。前より少なければ記録を書き換えて true。
func record(id: String, turns: int) -> bool:
	if best.has(id) and best[id] <= turns:
		return false
	best[id] = turns
	return true

func cleared(id: String) -> bool:
	return best.has(id)

## ids（ステージの順）の i 番が遊べるか。はじめのステージと、前をクリアしたステージ。
func unlocked(ids: Array, i: int) -> bool:
	return i == 0 or cleared(ids[i - 1])

## 星の数（3：最短の手数、2：最短と目標の真ん中まで、1：目標ターン数以内）。
static func stars(turns: int, best_turns: int, par: int) -> int:
	if turns <= best_turns:
		return 3
	if turns <= _mid(best_turns, par):
		return 2
	return 1

static func _mid(best_turns: int, par: int) -> int:
	return best_turns + (par - best_turns) / 2

## 今 turn ターン使っていて、まだ取れる一番多い星と、そのためのターン数（Vector2i(星, ターン)）。
## クリアには少なくともあと1手いるので、turn がその線と同じならもう取れない。何も取れなければ (0, 0)（2026-11-29、#023）。
static func star_goal(turn: int, best_turns: int, par: int) -> Vector2i:
	if turn < best_turns:
		return Vector2i(3, best_turns)
	if turn < _mid(best_turns, par):
		return Vector2i(2, _mid(best_turns, par))
	if turn < par:
		return Vector2i(1, par)
	return Vector2i.ZERO
