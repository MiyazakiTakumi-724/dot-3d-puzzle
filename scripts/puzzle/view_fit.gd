class_name ViewFit
extends RefCounted
## 広い面を、陸（島の外でないマス）にちょうど収まる大きさで見せる（2026-11-29、桜井さんの原則 #145 大事なものをより大きく）。
## 前は 8×8 より広いと正方形全体を半分の大きさで見ていたので、島の外が多い面では陸と敵がとても小さかった。

## 1倍で収まる陸の辺のマスの数（7×7 までは1倍。前の「近く」と同じ）
const FIT_CELLS := 7.0
## これより小さくはしない（15×15 まで全体が収まる倍率）
const MIN_ZOOM := 0.42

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

## 高さの差1段で、辺が何マスぶん長く見えるか（高い所は画面の上へ伸びる）
const HEIGHT_CELLS := 0.25

## その大きさの陸がちょうど収まる倍率（長い方の辺と、高さの差で決める）。
static func zoom_for(cells: Vector2i, levels := 0) -> float:
	return clampf(FIT_CELLS / (float(maxi(cells.x, cells.y)) + HEIGHT_CELLS * levels), MIN_ZOOM, 1.0)

## 「全体」で見るときの倍率。
static func far_zoom(s: StageData) -> float:
	return zoom_for(land_rect(s).size, height_range(s))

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
