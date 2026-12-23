class_name ViewFit
extends RefCounted
## 広い面を、陸（島の外でないマス）にちょうど収まる大きさで見せる（2026-11-29、桜井さんの原則 #145 大事なものをより大きく）。
## 前は 8×8 より広いと正方形全体を半分の大きさで見ていたので、島の外が多い面では陸と敵がとても小さかった。

## 陸を収める所の大きさ（320×180 の画面で、上の文字と下のボタンを除いた所）
const AREA := Vector2(300, 134)
const MIN_ZOOM := 0.42
## 小さい面は1倍より大きく見せる（2026-12-24）。大きすぎるとドットが粗く見えるので、ここまで
const MAX_ZOOM := 1.35
## 一番上のマスに立つ物（主人公・木）の頭のぶん
const HEAD := 14.0
## はじめのカメラの向き。左右のボタンで90°ずつ回しても収まるようにする
const START_ANGLE := -PI / 8

## 陸のマスを囲む四角（マスの座標）。陸がなければ正方形全体。
static func land_rect(s: StageData) -> Rect2i:
	var lo := Vector2i(999, 999)
	var hi := Vector2i(-1, -1)
	for y in s.size.y:
		for x in s.size.x:
			if s.base_height(Vector2i(x, y)) >= 0:
				lo = Vector2i(mini(lo.x, x), mini(lo.y, y))
				hi = Vector2i(maxi(hi.x, x), maxi(hi.y, y))
	if hi.x < 0:
		return Rect2i(Vector2i.ZERO, s.size)
	return Rect2i(lo, hi - lo + Vector2i.ONE)

## カメラが angle のとき、陸が画面で占める四角（1倍のときの px。陸の真ん中の高さ0の点が原点、上がマイナス）。
static func screen_rect(s: StageData, angle: float) -> Rect2:
	var land := land_rect(s)
	var mid := Vector2(land.position) + Vector2(land.size) * 0.5
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for y in range(land.position.y, land.end.y):
		for x in range(land.position.x, land.end.x):
			var h := s.base_height(Vector2i(x, y))
			if h < 0:
				continue
			for c in [Vector2(x, y), Vector2(x + 1, y), Vector2(x, y + 1), Vector2(x + 1, y + 1)]:
				var p: Vector2 = ((c - mid) * 16.0).rotated(-angle) - Vector2(0, h * 8.0)
				lo = lo.min(p)
				hi = hi.max(p)
	if lo.x == INF:
		return Rect2(-8, -8, 16, 16)
	lo.y -= HEAD
	return Rect2(lo, hi - lo)

## 「全体」で見るときの倍率：はじめの向きと、そこから90°ずつ回した向きの、どれでも収まる大きさ。
static func far_zoom(s: StageData) -> float:
	var z := MAX_ZOOM
	for k in 4:
		var r := screen_rect(s, START_ANGLE + k * PI / 2.0)
		z = minf(z, minf(AREA.x / r.size.x, AREA.y / r.size.y))
	return clampf(z, MIN_ZOOM, MAX_ZOOM)

static func _heights(s: StageData) -> Vector2i:
	var lo := 999
	var hi := -1
	for y in s.size.y:
		for x in s.size.x:
			var h := s.base_height(Vector2i(x, y))
			if h >= 0:
				lo = mini(lo, h)
				hi = maxi(hi, h)
	return Vector2i(lo, hi) if hi >= 0 else Vector2i.ZERO

## 陸の一番高い所と低い所の差（段）。
static func height_range(s: StageData) -> int:
	var h := _heights(s)
	return h.y - h.x

## 陸の高さの真ん中（段）。全体を見るときは、この高さを画面の真ん中にする。
static func mid_height(s: StageData) -> float:
	var h := _heights(s)
	return (h.x + h.y) * 0.5
