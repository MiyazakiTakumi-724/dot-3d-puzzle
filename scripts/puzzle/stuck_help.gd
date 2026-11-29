class_name StuckHelp
extends RefCounted
## 詰まったときの助け（2026-11-29、桜井さんの原則 #211 クリアできないよりマシ・#254）。
## 同じ面で「2回続けてやられる／ターン切れ」「自分から RESTARTS 回やり直す」「SECONDS 秒考える」のどれかで、
## ヒントとお手本のボタンを出す。クリアするか、ほかの面へ行くと数え直す（reset）。

const FAILS := 2
const RESTARTS := 4
const SECONDS := 180.0

var fails := 0
var restarts := 0
var seconds := 0.0

func reset() -> void:
	fails = 0
	restarts = 0
	seconds = 0.0

func fail() -> void:
	fails += 1

func restart() -> void:
	restarts += 1

func tick(delta: float) -> void:
	seconds += delta

func ready() -> bool:
	return fails >= FAILS or restarts >= RESTARTS or seconds >= SECONDS
