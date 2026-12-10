extends Node
## BgWindow — 자동 시험(창 실행)이 사람의 화면을 덮거나 포커스를 뺏지 않게 한다. 소유: core(리드).
##   · 자동 실행(명령행 `--` 뒤 사용자 인자가 있거나, Claude Code 가 띄운 프로세스 = 환경 변수 CLAUDECODE)
##     → 창을 모든 화면 밖으로 보내고 주 버스 무음. 그리기는 계속된다(최소화가 아니므로 캡처·프레임 측정 그대로).
##     시작 창의 포커스 금지·테두리 없음은 **그대로 둔다** — 끄면 엔진이 창 모양을 다시 적용하면서 창을 활성화해
##     사람이 쓰던 창의 키보드 포커스를 뺏는다(M3 통합 실측: 끄는 순간 화면 밖 창이 전경 창이 됨).
##     화면 밖 + 포커스 금지 + 테두리 없음 = 화면에도, 작업 표시줄·Alt+Tab 에도 안 나온다. 끝나면 스스로 닫힌다.
##   · 사람이 직접 실행 → 개발용 game/override.cfg(로컬 전용, 커밋 안 함)가 준 1×1·테두리 없음·포커스 금지 시작 창을
##     1280×720 보통 창으로 키워 화면 가운데에 띄운다(그 뒤 Game._init_display 가 저장된 창/전체 화면 선호 적용).
##     override.cfg 가 없으면 아무것도 안 한다.
##   · headless 실행 → 아무것도 안 한다.
##   --bg-window=0 을 주면 자동 실행이어도 화면 가운데 보통 창으로 둔다(눈으로 볼 때).
## 시작 창이 1×1·테두리 없음인 이유: 테두리 있는 창은 Windows 최소 크기(약 132×61)로 커지고, 엔진은 시작 위치를
## 창의 1/3 이 보이게 붙잡는다 → 이 스크립트가 옮기기 전까지 화면 오른쪽 아래에 검은 작은 창이 보였다(부하가 크면 수 초).
## 1×1 테두리 없는 창은 붙잡혀도 화면 가장자리 바깥 한 점이다. 항상 위는 절대 안 켠다.
## 첫 autoload 로 두어 다른 autoload 의 로딩 시간 동안 창이 보이는 시간을 줄인다.

const AUTO_SIZE := Vector2i(1280, 720)   # 자동 실행 창 = 프로젝트 기본 창(640×360 정수 ×2)

var _auto: bool = false


func _init() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var user_args: PackedStringArray = OS.get_cmdline_user_args()
	if user_args.has("--bg-window=0"):
		_restore_for_human()
		return
	_auto = not user_args.is_empty() or OS.has_environment("CLAUDECODE")
	if not _auto:
		_restore_for_human()
		return
	# 위치 → 크기 순서(크기를 먼저 키우면 화면 안 구석에서 한 프레임 커질 수 있다). 둘 다 MoveWindow 라 활성화 없음.
	DisplayServer.window_set_position(_offscreen_pos())
	_ensure_size()
	DisplayServer.window_set_position(_offscreen_pos())


func _ready() -> void:
	if _auto:
		AudioServer.set_bus_mute(0, true)


## 자동 실행(창을 화면 밖에 둠) — Game._display_locked 가 저장된 전체 화면·창 맞춤을 건너뛰는 데 쓴다.
func is_auto() -> bool:
	return _auto


## 모든 화면을 감싼 사각형의 오른쪽 아래 바깥(창 크기만큼 더 띄움).
func _offscreen_pos() -> Vector2i:
	var far: Vector2i = Vector2i.ZERO
	for i in DisplayServer.get_screen_count():
		var end: Vector2i = DisplayServer.screen_get_position(i) + DisplayServer.screen_get_size(i)
		far = Vector2i(maxi(far.x, end.x), maxi(far.y, end.y))
	return far + Vector2i(200, 200)


## override.cfg 의 시작 창(내부 해상도보다 작음)인가.
func _is_start_window() -> bool:
	var cur: Vector2i = DisplayServer.window_get_size()
	return cur.x < 640 or cur.y < 360


## override.cfg 의 1×1 시작 창을 프로젝트 기본 창 1280×720(= 640×360 정수 ×2)으로.
## 명령행 --resolution 으로 크기를 준 실행은 건드리지 않는다. 키웠으면 true.
func _ensure_size() -> bool:
	if _is_start_window():
		DisplayServer.window_set_size(AUTO_SIZE)
		return true
	return false


## override.cfg 가 있을 때만(시작 창이 1×1·테두리 없음·포커스 금지) 보통 창·보통 크기·화면 가운데로 되돌린다.
## 사람이 띄운 창이라 여기서는 포커스를 가져와도 된다.
func _restore_for_human() -> void:
	if not _is_start_window():
		return
	if DisplayServer.window_get_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS):
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, false)
	if DisplayServer.window_get_flag(DisplayServer.WINDOW_FLAG_BORDERLESS):
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
	_ensure_size()
	var scr: int = DisplayServer.get_primary_screen()
	var rect: Rect2i = DisplayServer.screen_get_usable_rect(scr)
	var size: Vector2i = DisplayServer.window_get_size()
	DisplayServer.window_set_position(rect.position + (rect.size - size) / 2)
	DisplayServer.window_move_to_foreground()
