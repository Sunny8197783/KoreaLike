extends Node
## WebPacks — 웹 빌드의 소리 묶음(index.audio.pck)을 다른 autoload 보다 먼저 붙인다. 소유: core(리드).
## GitHub Pages 는 파일 하나에 100MB 까지만 받는다. 그래서 웹 빌드는 소리(assets/music·assets/sfx)를 본 묶음에서 빼고
## 따로 묶는다(tools/build_web.sh). index.html 이 게임 시작 전에 두 묶음을 함께 받아 두므로, 여기서는 붙이기만 한다.
## 웹이 아니거나 소리 묶음이 없으면(데스크톱·편집기·헤드리스) 아무것도 하지 않는다.
## 맨 첫 autoload 여야 한다 — 다음 autoload(Audio 등)가 _init/_ready 에서 소리를 읽기 전에 붙어야 하기 때문.

const AUDIO_PACK := "index.audio.pck"

var audio_pack_loaded: bool = false


func _init() -> void:
	if not OS.has_feature("web"):
		return
	if not FileAccess.file_exists(AUDIO_PACK):
		push_warning("[WebPacks] 소리 묶음이 없다: " + AUDIO_PACK)
		return
	audio_pack_loaded = ProjectSettings.load_resource_pack(AUDIO_PACK, false)
	if not audio_pack_loaded:
		push_warning("[WebPacks] 소리 묶음을 붙이지 못했다: " + AUDIO_PACK)
