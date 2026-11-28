class_name WindowFit
extends RefCounted
## ウィンドウで遊ぶときの大きさ。ゲームの絵（640×360）の整数倍のうち、タイトルバーとふちを入れても
## 画面（タスクバーを除いた所）に収まる一番大きいもの。全画面をやめたとき、画面からはみ出さないように。

const BASE := Vector2i(640, 360)
## タイトルバーとふちの分（Windows の 150% 表示でも収まるくらい）
const MARGIN := Vector2i(16, 64)

static func size_for(usable: Vector2i) -> Vector2i:
	var k := mini((usable.x - MARGIN.x) / BASE.x, (usable.y - MARGIN.y) / BASE.y)
	return BASE * maxi(1, k)

## 使える所の真ん中に置くときの左上。
static func centered(usable: Rect2i, size: Vector2i) -> Vector2i:
	return usable.position + (usable.size - size) / 2
