extends RefCounted
## 프롤로그(콜드 오픈) 재생 규칙 + 런 화면 먹색 밝아짐. 소유: N(재설계 M5). 연출 전용 — 시뮬·저장 구조와 무관.
## 쓰는 곳: scenes/main.gd(첫 실전 앞), ui/title.gd(길잡이 › 이야기 다시 보기).
## 규칙(docs/redesign/03 §2 0:00–0:08, M5 N):
##   --no-cold-open 이면 안 함 · --cold-open-test 면 늘 함(자동 테스트여도) ·
##   자동 테스트(--autotest)·연습 굿판이면 안 함 · 그 밖에는 실전을 한 번도 안 한 프로필(Save.runs_done()==0)일 때만.
##   --cold-open-rule: 자동 테스트여도 위 규칙(runs_done==0)을 그대로 쓴다(첫 실전/다음 실전 검사용).
##   첫 실행은 연습 굿판이 먼저라(D10) 콜드 오픈은 연습 뒤 첫 실전 바로 앞에 붙는다. 새 저장 키 없음(D11).
## class_name 을 쓰지 않는다(헤드리스 첫 실행에서 전역 이름이 아직 색인되지 않음) — preload 로 부른다.

const COLD_OPEN := preload("res://ui/intro/cold_open.gd")


## 이번 실전 앞에 콜드 오픈을 틀까.
static func should_play() -> bool:
	var a: Dictionary = DebugTools.args
	if a.has("no-cold-open"):
		return false
	if a.has("cold-open-test"):
		return true
	if Game.tutorial_mode:
		return false
	if Game.autotest and not a.has("cold-open-rule"):
		return false
	return Save.runs_done() == 0


## 콜드 오픈 노드(Control, 화면 가득). finished(skipped) 신호. 부르는 쪽이 트리에 넣고 open() 한다.
static func make_cold_open() -> Control:
	return COLD_OPEN.new() as Control


## 런 화면을 먹색에서 밝힌다(콜드 오픈 바로 뒤 — 런 생성 끊김을 가린다). 입력은 막지 않는다.
static func fade_in(host: Node, sec: float) -> void:
	if host == null or sec <= 0.0:
		return
	var cl: CanvasLayer = CanvasLayer.new()
	cl.name = "PrologueFade"
	cl.layer = 120
	cl.process_mode = Node.PROCESS_MODE_ALWAYS
	var r: ColorRect = ColorRect.new()
	r.color = UiKit.MEOK
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cl.add_child(r)
	host.add_child(cl)
	var tw: Tween = cl.create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_interval(0.05)
	tw.tween_property(r, "color:a", 0.0, sec)
	tw.tween_callback(cl.queue_free)
