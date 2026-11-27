extends SceneTree
## BGM を前もって作る（2026-11-27 の4回目の直し）。BgmSynth の曲を WAV にして書き出す。
## 遊んでいる間に作ると重いので、出来上がった音（audio/bgm/*.ogg）をゲームに入れる。曲を変えたらこれで作り直す：
##   godot --headless -s tools/bgm_render.gd -- <WAV を書く所>
##   for f in <WAV を書く所>/*.wav; do ffmpeg -y -i "$f" -c:a libvorbis -q:a 5 audio/bgm/$(basename "$f" .wav).ogg; done
##   godot --headless --path . --import   # .import を作る（loop=true にして、もう一度）
func _init() -> void:
	var dir: String = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(dir)
	for name in BgmSynth.TRACKS:
		var t0 := Time.get_ticks_msec()
		var st := BgmSynth.to_stream(BgmSynth.to_bytes(BgmSynth.render(name)))
		st.loop_mode = AudioStreamWAV.LOOP_DISABLED
		st.save_to_wav(dir.path_join(name + ".wav"))
		print("%s  %.1f秒  %dms" % [name, st.get_length(), Time.get_ticks_msec() - t0])
	quit()
