extends SceneTree
## 웹 빌드용 소리 묶음 만들기(tools/build_web.sh 가 부른다). autoload/web_packs.gd 가 게임 시작 때 이 묶음을 붙인다.
## assets/music·assets/sfx 아래 소리마다 .import(remap) 와 .godot/imported 결과물을 그대로 담는다.
## tests/ 는 내보내기에서 빠지므로(export_presets exclude_filter) 게임 묶음에는 들어가지 않는다.
## 사용: godot --headless --path game --script res://tests/web_audio_pack.gd -- --out=<절대경로>/index.audio.pck

const DIRS: PackedStringArray = ["res://assets/music", "res://assets/sfx"]


func _initialize() -> void:
	var out: String = ""
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
	if out == "":
		printerr("web_audio_pack: --out=<경로> 가 필요하다")
		quit(1)
		return
	var pk := PCKPacker.new()
	if pk.pck_start(out) != OK:
		printerr("web_audio_pack: 열 수 없다 " + out)
		quit(1)
		return
	var n: int = 0
	var bytes: int = 0
	var bad: int = 0
	for d: String in DIRS:
		for f: String in _imports(d):
			var cf := ConfigFile.new()
			if cf.load(f) != OK:
				bad += 1
				continue
			var dest: String = String(cf.get_value("remap", "path", ""))
			if dest == "" or not FileAccess.file_exists(dest):
				printerr("web_audio_pack: 가져온 파일이 없다 " + f)
				bad += 1
				continue
			pk.add_file(f, f)
			pk.add_file(dest, dest)
			bytes += FileAccess.get_file_as_bytes(dest).size()
			n += 1
	pk.flush()
	print("web_audio_pack: %d 소리, %.1f MB → %s" % [n, float(bytes) / 1048576.0, out])
	quit(1 if bad > 0 else 0)


func _imports(dir: String) -> PackedStringArray:
	var out: PackedStringArray = []
	var da := DirAccess.open(dir)
	if da == null:
		return out
	for f: String in da.get_files():
		if f.ends_with(".import"):
			out.append(dir.path_join(f))
	for sub: String in da.get_directories():
		out.append_array(_imports(dir.path_join(sub)))
	return out
