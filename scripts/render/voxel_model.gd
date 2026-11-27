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

## 置いてあるボクセル（位置 → 色）。読むだけに使う。
func voxels() -> Dictionary:
	return _voxels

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
	if not _images.is_empty():
		if p.x < 0 or p.y < 0 or p.z < 0 or p.x >= size.x or p.y >= size.y or p.z >= size.z:
			return Color(0, 0, 0, 0)
		return _images[p.z].get_pixel(p.x, p.y)
	return _voxels.get(p, Color(0, 0, 0, 0))

## 輪切りの画像をテクスチャにしたもの。同じモデルを使うスプライト同士で共有する（作り直しは形が変わったときだけ）。
func textures() -> Array[ImageTexture]:
	if _textures.is_empty():
		for img in slices():
			_textures.append(ImageTexture.create_from_image(img))
	return _textures

## 輪切りを下から順に縦に並べた1枚のテクスチャ（間に1pxのすき間。i 枚目は y = i × (size.y + 1)）。
## 1枚にまとめると、StackSprite が輪切りを描くときにまとめて送れて、描く回数（ドローコール）がとても減る。2026-11-27 パズルで足した
func atlas() -> ImageTexture:
	if _atlas == null:
		var sl := slices()
		var img := Image.create(maxi(1, size.x), maxi(1, size.z * (size.y + 1)), false, Image.FORMAT_RGBA8)
		img.fill(Color(0, 0, 0, 0))
		for z in sl.size():
			img.blit_rect(sl[z], Rect2i(0, 0, size.x, size.y), Vector2i(0, z * (size.y + 1)))
		_atlas = ImageTexture.create_from_image(img)
	return _atlas

func slices() -> Array[Image]:
	if not _images.is_empty():
		return _images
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
