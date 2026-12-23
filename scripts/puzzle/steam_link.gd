class_name SteamLink
extends RefCounted
## Steam へ実績を送る（2026-12-24）。GodotSteam（GDExtension）が入っていて、アプリの番号が決まっていて、
## Steam が動いているときだけ働く。どれかが欠けていれば何もしないので、今のままでもゲームは動く。
## 入れ方は docs/steam-release.md。

## アプリの番号を書く所（project.godot）。Steamworks で番号をもらうまでは 0
const APP_ID_SETTING := "steam/initialization/app_id"

var _steam: Object = null
var _sent := {}

## GodotSteam の本体（入っていなければ null）。
static func singleton() -> Object:
	return Engine.get_singleton("Steam") if Engine.has_singleton("Steam") else null

static func app_id() -> int:
	return int(ProjectSettings.get_setting(APP_ID_SETTING, 0))

## つなぐ。つながったら true。
func start(steam: Object, id: int) -> bool:
	_steam = null
	if steam == null or id <= 0:
		return false
	# 2つ目は、Steam からの知らせを GodotSteam に自動で受け取らせる印
	var r = steam.call("steamInitEx", id, true)
	if not (r is Dictionary) or int(r.get("status", 1)) != 0:
		return false
	_steam = steam
	return true

func active() -> bool:
	return _steam != null

## 取れている実績を送る。もう送ったものは送らない。
func send(ids: Array) -> void:
	if _steam == null:
		return
	var fresh := ids.filter(func(id): return not _sent.has(id))
	if fresh.is_empty():
		return
	for id in fresh:
		if _steam.call("setAchievement", id):
			_sent[id] = true
	_steam.call("storeStats")
