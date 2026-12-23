class_name VoxelModel
extends RefCounted
## ボクセルの形。slices() で下から順の輪切り画像を作る。

var size: Vector3i:
	set(v):
		size = v
		_voxels.clear()
		_textures = []
		_atlas = null
var _voxels: Dictionary = {}  # Vector3i -> Color
var _textures: Array[ImageTexture] = []
## 輪切りを縦に並べた1枚のテクスチャ（atlas）。2026-11-27 パズルで足した
var _atlas: ImageTexture
## 輪切りの画像から直接作ったとき（地形の柱など。ボクセルを1つずつ置くより何倍も速い）の画像
var _images: Array[Image] = []
## VoxelGrid で作った模型の、輪切りを縦に並べた1枚の絵のデータ（RGBA8、間に1pxのすき間）と、色のある輪切りの番号
var _sheet := PackedByteArray()
var _filled := PackedInt32Array()
## atlas の中の、輪切りごとの場所と、輪切りの左上からのずれ（_sheet の模型だけ。空なら atlas は同じ大きさの輪切りが縦に並ぶ）
var _rects: Array[Rect2] = []
var _offs: Array[Vector2] = []
var _body_size := Vector2.ZERO

## 輪切りを縦に1枚に並べたデータから作る（VoxelGrid）。used は輪切りごとの、空でなければ1。
## テクスチャは描くときに初めて作る（2026-12-24 アクションゲームから。新しい模型はすべてこれ）。
static func from_sheet(s: Vector3i, data: PackedByteArray, used: PackedByteArray) -> VoxelModel:
	var m := VoxelModel.new()
	m.size = s
	m._sheet = data
	for z in s.z:
		if used[z] != 0:
			m._filled.append(z)
	return m

## 下から順の輪切りの画像から作る（大きさは画像の大きさと枚数）。
static func from_images(images: Array[Image]) -> VoxelModel:
	var m := VoxelModel.new()
	m.size = Vector3i(images[0].get_width(), images[0].get_height(), images.size())
	m._images = images
	return m

func set_voxel(p: Vector3i, c: Color) -> void:
	if p.x >= 0 and p.y >= 0 and p.z >= 0 and p.x < size.x and p.y < size.y and p.z < size.z:
		_voxels[p] = c
		_textures = []  # 使い回している側の配列は空にしない（新しい配列にする）
		_atlas = null

## そのボクセルを消す。
func remove_voxel(p: Vector3i) -> void:
	if _voxels.erase(p):
		_textures = []
		_atlas = null

## 置いてあるボクセル（位置 → 色）。読むだけに使う（VoxelGrid で作った模型では空。count と get_voxel を使う）。
func voxels() -> Dictionary:
	return _voxels

## 置いてあるボクセルの数。
func count() -> int:
	if _sheet.is_empty():
		return _voxels.size()
	var n := 0
	for i in range(3, _sheet.size(), 4):
		if _sheet[i] != 0:
			n += 1
	return n

## 同じ形の写し（輪切りの画像は作り直す）。
func copy() -> VoxelModel:
	var m := VoxelModel.new()
	m.size = size
	m._voxels = _voxels.duplicate()
	return m

## 箱 from〜to（両端を含む）の中のボクセルを、offset だけずらす（ずらした先にあったものは上書き）。
func move_box(from: Vector3i, to: Vector3i, offset: Vector3i) -> void:
	var moved := {}
	for z in range(from.z, to.z + 1):
		for y in range(from.y, to.y + 1):
			for x in range(from.x, to.x + 1):
				var p := Vector3i(x, y, z)
				if _voxels.has(p):
					moved[p + offset] = _voxels[p]
					_voxels.erase(p)
	for q: Vector3i in moved:
		set_voxel(q, moved[q])
	_textures = []
	_atlas = null

## そのボクセルの色。何もなければ透明。
func get_voxel(p: Vector3i) -> Color:
	if not _sheet.is_empty():
		if p.x < 0 or p.y < 0 or p.z < 0 or p.x >= size.x or p.y >= size.y or p.z >= size.z:
			return Color(0, 0, 0, 0)
		var i := ((p.z * (size.y + 1) + p.y) * size.x + p.x) * 4
		return Color8(_sheet[i], _sheet[i + 1], _sheet[i + 2], _sheet[i + 3])
	if not _images.is_empty():
		if p.x < 0 or p.y < 0 or p.z < 0 or p.x >= size.x or p.y >= size.y or p.z >= size.z:
			return Color(0, 0, 0, 0)
		return _images[p.z].get_pixel(p.x, p.y)
	return _voxels.get(p, Color(0, 0, 0, 0))

## 色のある輪切りの番号（下から）。
func non_empty() -> PackedInt32Array:
	if not _sheet.is_empty():
		return _filled
	var out := PackedInt32Array()
	var imgs := slices()
	for z in imgs.size():
		if not imgs[z].is_invisible():
			out.append(z)
	return out

## 体の高さ（輪切りの枚数）と横の広さ（ボクセル）。クリックする所を決めるのに使う。
## VoxelGrid の模型は、動きのためにまわりを広く空けてあるので、色のある所だけで測る。
func body() -> Vector2:
	if _sheet.is_empty():
		return Vector2(size.z, size.x)
	if _body_size != Vector2.ZERO:
		return _body_size
	atlas()
	var x0 := float(size.x)
	var x1 := 0.0
	for z in _filled:
		x0 = minf(x0, _offs[z].x)
		x1 = maxf(x1, _offs[z].x + _rects[z].size.x)
	_body_size = Vector2(_filled[-1] + 1 if not _filled.is_empty() else 0, maxf(0.0, x1 - x0))
	return _body_size

## 輪切りの画像をテクスチャにしたもの。同じモデルを使うスプライト同士で共有する（作り直しは形が変わったときだけ）。
func textures() -> Array[ImageTexture]:
	if _textures.is_empty():
		for img in slices():
			_textures.append(ImageTexture.create_from_image(img))
	return _textures

## 輪切りを下から順に縦に並べた1枚のテクスチャ（間に1pxのすき間。i 枚目は y = i × (size.y + 1)）。
## 1枚にまとめると、StackSprite が輪切りを描くときにまとめて送れて、描く回数（ドローコール）がとても減る。2026-11-27 パズルで足した
## VoxelGrid で作った模型は、色のある所だけを切り取って詰める（rects・offs が場所。大きい模型で何もない所まで描かないように）。
func atlas() -> ImageTexture:
	if _atlas == null and not _sheet.is_empty():
		_pack()
	elif _atlas == null:
		var sl := slices()
		var img := Image.create(maxi(1, size.x), maxi(1, size.z * (size.y + 1)), false, Image.FORMAT_RGBA8)
		img.fill(Color(0, 0, 0, 0))
		for z in sl.size():
			img.blit_rect(sl[z], Rect2i(0, 0, size.x, size.y), Vector2i(0, z * (size.y + 1)))
		_atlas = ImageTexture.create_from_image(img)
	return _atlas

func rects() -> Array[Rect2]:
	return _rects

func offs() -> Array[Vector2]:
	return _offs

func _pack() -> void:
	var whole := Image.create_from_data(size.x, size.z * (size.y + 1), false, Image.FORMAT_RGBA8, _sheet)
	var cuts: Array[Rect2i] = []
	var spots: Array[Vector2i] = []
	var area := 0
	var widest := 1
	_rects = []
	_offs = []
	for z in size.z:
		var from := Rect2i(0, z * (size.y + 1), size.x, size.y)
		var used := whole.get_region(from).get_used_rect() if _filled.has(z) else Rect2i()
		_offs.append(Vector2(used.position))
		cuts.append(Rect2i(from.position + used.position, used.size))
		area += (used.size.x + 1) * (used.size.y + 1)
		widest = maxi(widest, used.size.x)
	var width := clampi(ceili(sqrt(area * 1.15)), widest, 2048)
	var at := Vector2i.ZERO
	var row := 0
	for c in cuts:
		if at.x + c.size.x > width:
			at = Vector2i(0, at.y + row + 1)
			row = 0
		spots.append(at)
		_rects.append(Rect2(at, c.size))
		row = maxi(row, c.size.y)
		at.x += c.size.x + 1
	var out := Image.create(width, maxi(1, at.y + row), false, Image.FORMAT_RGBA8)
	for z in size.z:
		if cuts[z].size.x > 0:
			out.blit_rect(whole, cuts[z], spots[z])
	_atlas = ImageTexture.create_from_image(out)

func slices() -> Array[Image]:
	if not _images.is_empty():
		return _images
	if not _sheet.is_empty():
		var step := size.x * (size.y + 1) * 4
		var parts: Array[Image] = []
		for z in size.z:
			parts.append(Image.create_from_data(size.x, size.y, false, Image.FORMAT_RGBA8, _sheet.slice(z * step, z * step + size.x * size.y * 4)))
		return parts
	var out: Array[Image] = []
	for z in size.z:
		var img := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
		img.fill(Color(0, 0, 0, 0))
		out.append(img)
	for p: Vector3i in _voxels:
		out[p.z].set_pixel(p.x, p.y, _voxels[p])
	return out

static func box(box_size: Vector3i, c: Color) -> VoxelModel:
	var m := VoxelModel.new()
	m.size = box_size
	for z in box_size.z:
		for y in box_size.y:
			for x in box_size.x:
				m.set_voxel(Vector3i(x, y, z), c)
	return m

static func sphere(radius: int, c: Color) -> VoxelModel:
	var m := VoxelModel.new()
	var d := radius * 2
	m.size = Vector3i(d, d, d)
	var center := Vector3(radius, radius, radius) - Vector3(0.5, 0.5, 0.5)
	for z in d:
		for y in d:
			for x in d:
				if Vector3(x, y, z).distance_to(center) <= radius - 0.25:
					# 上の段ほど少し明るくして立体感を出す
					m.set_voxel(Vector3i(x, y, z), c.lightened(0.04 * z))
	return m
