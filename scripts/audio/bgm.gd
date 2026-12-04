class_name Bgm
extends Node
## BGM を鳴らす（2026-11-27）。曲は BgmSynth が作り、tools/bgm_render.gd で前もって audio/bgm/*.ogg にしてある（4回目の直し：
## 遊んでいる間に作ると、遅い PC では重かった）。ogg がない曲だけ、別のスレッドで作って user://bgm/ に取っておく。
## play(名前) で曲を替える（前の曲は FADE 秒で小さくなり、次の曲が大きくなる）。level は設定の大きさ（0 なし〜3 大）。

const FADE := 0.8
const LEVEL_DB := [-80.0, -18.0, -11.0, -5.0]
const DIR := "user://bgm"

static var level := 2

var want := ""
var _players: Array = []
## 鳴らしている曲の名前（_players と同じ順）と、いまの大きさ（0〜1）
var _names := ["", ""]
var _amp := [0.0, 0.0]
var _streams := {}
var _task := -1
var _task_name := ""
var _task_bytes := PackedByteArray()
## 手があいたときに先に作っておく曲（まだ取っていないものだけ）
var _warm: Array = []

func _ready() -> void:
	BgmSynth._make_noise()
	for i in 2:
		var p := AudioStreamPlayer.new()
		p.bus = "Master"
		p.volume_db = -80.0
		add_child(p)
		_players.append(p)

## 曲を替える（"" で止める）。同じ曲なら何もしない。
func play(track: String) -> void:
	if track == want:
		return
	want = track
	if track != "" and not _streams.has(track):
		_load(track)

## 手があいたときに作っておく（次に鳴らすときに待たない）。
func warm(names: Array) -> void:
	_warm = names.duplicate()

## ステージで鳴らす曲：ぬしの面は boss、ほかは地方の曲（カスタムは stage.theme の曲）。
## 最後のぬし（闇の王の影）は last。
static func track_for(id: String, stage: StageData) -> String:
	for e in stage.entities:
		if e.get("boss", false):
			return "last" if e.get("type", "") == "shadow" else "boss"
	var r := Regions.region_of(id)
	if r < 0 and stage.theme != "":
		const THEME_TRACKS := {"grass": "grass", "hill": "hill", "mist": "mist", "lava": "lava", "tower": "tower"}
		if THEME_TRACKS.has(stage.theme):
			return THEME_TRACKS[stage.theme]
	return region_track(r)

## 地方の曲（地方がなければ草原）。
static func region_track(r: int) -> String:
	const NAMES := ["grass", "hill", "mist", "lava", "tower"]
	return NAMES[r] if r >= 0 and r < NAMES.size() else "grass"

func _path(track: String) -> String:
	return "%s/%s_v%d.pcm" % [DIR, track, BgmSynth.VERSION]

## 前もって作ってある曲。
static func baked_path(track: String) -> String:
	return "res://audio/bgm/%s.ogg" % track

func _load(track: String) -> void:
	if ResourceLoader.exists(baked_path(track)):
		_streams[track] = load(baked_path(track))
		return
	if FileAccess.file_exists(_path(track)):
		var bytes := FileAccess.get_file_as_bytes(_path(track))
		if bytes.size() > 0:
			_streams[track] = BgmSynth.to_stream(bytes)
			return
	_start_render()

func _start_render() -> void:
	if _task >= 0:
		return
	var track := want
	if track == "" or _streams.has(track):
		track = ""
		while not _warm.is_empty() and track == "":
			var n: String = _warm.pop_front()
			if not _streams.has(n) and not FileAccess.file_exists(_path(n)) and not ResourceLoader.exists(baked_path(n)):
				track = n
	if track == "":
		return
	_task_name = track
	_task = WorkerThreadPool.add_task(func(): _task_bytes = BgmSynth.to_bytes(BgmSynth.render(_task_name)))

func _process(delta: float) -> void:
	if _task >= 0 and WorkerThreadPool.is_task_completed(_task):
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		_streams[_task_name] = BgmSynth.to_stream(_task_bytes)
		DirAccess.make_dir_recursive_absolute(DIR)
		var f := FileAccess.open(_path(_task_name), FileAccess.WRITE)
		if f:
			f.store_buffer(_task_bytes)
		_task_bytes = PackedByteArray()
		_start_render()
	elif _task < 0 and not _warm.is_empty():
		_start_render()
	# 鳴らす曲を、どちらかの鳴らす所に入れる
	if want != "" and _streams.has(want) and not _names.has(want):
		var k := 0 if _amp[0] <= _amp[1] else 1
		var p: AudioStreamPlayer = _players[k]
		p.stream = _streams[want]
		p.play()
		_names[k] = want
		_amp[k] = 0.0
	for k in 2:
		var target := 1.0 if _names[k] == want and want != "" else 0.0
		_amp[k] = move_toward(_amp[k], target, delta / FADE)
		var p: AudioStreamPlayer = _players[k]
		if _amp[k] <= 0.0 and _names[k] != want:
			if p.playing:
				p.stop()
			_names[k] = ""
		p.volume_db = LEVEL_DB[clampi(level, 0, LEVEL_DB.size() - 1)] + linear_to_db(maxf(0.0001, _amp[k]))

func _exit_tree() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
