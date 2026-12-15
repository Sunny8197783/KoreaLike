extends Node
## 화면 라우터: 타이틀 → (신당) → 런 → 정산 → 타이틀. 소유: core(리드).
## --autotest 면 타이틀을 건너뛰고 바로 런(--char=). 런 씬은 매번 새로 만든다(상태 누수 방지).
## 재설계 M5 N: 실전을 한 번도 안 한 프로필의 첫 실전 앞에 콜드 오픈 8초(run/prologue_director.gd 규칙,
## ui/intro/cold_open.gd). 런 시계 전 — 콜드 오픈이 끝나면 런을 만들고 먹색에서 밝힌다.
## --cold-open-test(+ --autotest): 콜드 오픈을 실시간으로 튼 뒤 런(로그 [cold_open] …). --no-cold-open: 끔.

const TITLE_SCENE: PackedScene = preload("res://ui/title.tscn")
const RUN_SCENE: PackedScene = preload("res://run/run.tscn")
const RESULT_SCENE: PackedScene = preload("res://ui/result.tscn")
const LOBBY_SCENE: PackedScene = preload("res://meta/sindang_lobby.tscn")
const PROLOGUE := preload("res://run/prologue_director.gd")

var _current: Node = null
var _last_char: StringName = &"char_mansin"
var _warm: Node = null              # 콜드 오픈 동안 런 그림을 데우는 노드(prologue_director.Warm)


func _ready() -> void:
	if DebugTools.args.has("pilot") or DebugTools.args.has("pilot-legacy"):
		# 파일럿 렌더 장면(tests/pilot_scene): --pilot [--pilot-legacy]
		_swap((load("res://tests/pilot_scene.tscn") as PackedScene).instantiate())
		return
	Events.tutorial_exit_requested.connect(_on_tutorial_exit)
	# 연습 굿판(design/17 §7.6): --tutorial-autotest(+ --autotest) / --tutorial-step=<id> 는 타이틀 없이 연습 굿판.
	# 단, --intro-test 가 같이 오면 타이틀을 거치는 흐름 검사: 이야기 다시 보기 → 권유 창(--intro-choice) → 연습/실전.
	var via_title: bool = DebugTools.args.has("intro-test")
	if not via_title and (DebugTools.args.has("tutorial-autotest") or DebugTools.arg("tutorial-step") != ""):
		start_tutorial(StringName(DebugTools.arg("tutorial-step")))
		return
	if Game.autotest and not via_title:
		var c: String = DebugTools.arg("char", "char_mansin")
		_go_run(StringName(c))
	else:
		_go_title()


func _swap(n: Node) -> void:
	if _current != null:
		_current.queue_free()
	_current = n
	add_child(n)


func _go_title() -> void:
	Game.state = Game.State.TITLE
	var t: Node = TITLE_SCENE.instantiate()
	t.connect("start_requested", _go_run)
	t.connect("lobby_requested", _go_lobby)
	if t.has_signal(&"tutorial_requested"):
		t.connect("tutorial_requested", start_tutorial)
	_swap(t)


func _go_lobby() -> void:
	Game.state = Game.State.LOBBY
	var l: Node = LOBBY_SCENE.instantiate()
	l.connect("back_requested", _go_title)
	l.connect("start_requested", _go_run)
	_swap(l)


func _go_run(char_id: StringName) -> void:
	Game.tutorial_mode = false
	_last_char = char_id
	var play: bool = PROLOGUE.should_play()
	if _log_flow():
		print("[cold_open] decide play=%s runs_done=%d autotest=%s" % [str(play), Save.runs_done(), str(Game.autotest)])
	if play:
		_play_cold_open(char_id)
		return
	_start_run(char_id, false)


## 첫 실행 흐름 로그([cold_open] decide·run_start·control_ms)를 찍는가
func _log_flow() -> bool:
	var a: Dictionary = DebugTools.args
	return Game.autotest or a.has("cold-open-test") or a.has("cold-open-log")


func _start_run(char_id: StringName, after_prologue: bool) -> void:
	# 자동 시험 전용: --ui-guide=0 이면 이 판을 '길잡이 끔'으로(저장하지 않음) — 첫 판 수업·길잡이가 없는 길을 시험한다
	if Game.autotest and DebugTools.arg("ui-guide") != "":
		Save.set_value("settings.ui.guide", int(DebugTools.arg("ui-guide")))
	var r: Run = RUN_SCENE.instantiate() as Run
	r.setup(char_id)
	# 콜드 오픈 바로 뒤 판 표시(연출 전용, 저장 안 함) — wave_presenter 가 00:01 이야기 카드를 건너뛴다(M5 통합 R-N6)
	r.set_meta(&"after_prologue", after_prologue)
	r.finished.connect(_on_run_finished)
	_swap(r)
	var pm: Node = r.get_node("OverlayLayer/PauseMenu")
	pm.connect("quit_to_title", _after_result)   # 거두기 뒤에도 신당 개방이면 신당으로
	if after_prologue:
		PROLOGUE.fade_in(self, Data.num("waves_stage1", "intro.run_fade_in_sec", 0.35))


## 첫 실전 앞 콜드 오픈(런 시계 전). 음악: MusicDirector.cutscene — 진양조를 깔고 결과 굿거리 예약을 지운다
## (재설계 M5 통합 R-N2: 예전에는 Game.state 를 TITLE 로 바꿔 같은 효과를 냈다). 판이 서면 저절로 꺼진다.
func _play_cold_open(char_id: StringName) -> void:
	if Audio.music != null and Audio.music.has_method(&"cutscene"):
		Audio.music.cutscene(true)
	var co: Control = PROLOGUE.make_cold_open()
	co.name = "ColdOpen"
	_swap(co)
	co.connect("finished", func(_skipped: bool) -> void: _on_cold_open_done.call_deferred(co, char_id), CONNECT_ONE_SHOT)
	co.call(&"open", &"run", false)
	# 런이 쓸 그림을 콜드 오픈 동안 데운다(끝난 뒤 먹색 화면 줄이기, 재설계 M5 반복 2 S). --no-cold-warm: 비교용으로 끔
	if not DebugTools.args.has("no-cold-warm"):
		_warm = PROLOGUE.make_warm()
		add_child(_warm)
		_warm.call(&"start", char_id)


## 콜드 오픈 노드를 먼저 동기적으로 떼어 낸 뒤 런을 만든다(연출 시계를 런이 처음부터 다시 채운다).
func _on_cold_open_done(co: Control, char_id: StringName) -> void:
	if _current != co:
		return                                     # 그사이 다른 화면으로 바뀜(안전망)
	remove_child(co)
	co.queue_free()
	_current = null
	if _warm != null:
		_warm.call(&"stop")
		_warm.queue_free()
		_warm = null
	var t0: int = Time.get_ticks_usec()
	_start_run(char_id, true)
	if _log_flow():
		print("[cold_open] run_start char=%s build_ms=%.1f" % [String(char_id), float(Time.get_ticks_usec() - t0) * 0.001])
		# 첫 두 장까지(셰이더 첫 컴파일·첫 업로드 포함) — 조작이 실제로 돌아오는 때
		await get_tree().process_frame
		await get_tree().process_frame
		print("[cold_open] control_ms=%.1f (끝 → 런 두 번째 장)" % (float(Time.get_ticks_usec() - t0) * 0.001))


## 런 결과(Game.end_run → Events.run_ended 와 같은 사전: victory·time_sec·toechi·haewon·ending·boss_form …) → 정산 화면.
## 정산(메타 화폐)은 Save 가 run_ended 구독 시점에 이미 끝냈다. 정산 화면을 닫으면 신당 개방 뒤엔 신당으로, 아니면 타이틀로.
func _on_run_finished(r: Dictionary) -> void:
	var res: Dictionary = r.duplicate()
	if res.is_empty():
		var total: int = Game.kills_toechi + Game.kills_haewon
		res = {"victory": false, "time_sec": Game.stage_sec(), "toechi": Game.kills_toechi,
			"haewon": Game.kills_haewon, "haewon_ratio": float(Game.kills_haewon) / maxi(total, 1),
			"neok": Game.cur_neok, "salgi": Game.salgi, "level": Game.level}
	var s: Node = RESULT_SCENE.instantiate()
	s.call("setup", res)
	s.connect("retry_requested", func() -> void: _go_run(_last_char))
	s.connect("title_requested", _after_result)
	_swap.call_deferred(s)
	if Game.autotest:
		# 봇: 정산 화면을 잠깐 띄운 뒤(무비 캡처용) 종료. --autotest-lobby 면 신당 로비도 거쳐 본다.
		await get_tree().create_timer(float(DebugTools.arg("result-hold", "3.0"))).timeout
		if DebugTools.args.has("autotest-lobby"):
			_go_lobby()
			await get_tree().create_timer(3.0).timeout
		Game.quit_game(0)


func _after_result() -> void:
	if Save.lobby_route():
		_go_lobby()
	else:
		_go_title()


# ─── 연습 굿판(design/17 §3·§7.3). 소유: tutorial_run ─────────────────────

## 연습 굿판 시작: 만신 고정, 런 씬 + TutorialDirector(마지막 자식). 쉼 메뉴 quit_to_title 은 연결하지 않는다
## (연습 중 '연습 그만두기'는 Events.tutorial_exit_requested(&"title")).
func start_tutorial(from_step: StringName = &"") -> void:
	Game.tutorial_mode = true
	_last_char = &"char_mansin"
	var r: Run = RUN_SCENE.instantiate() as Run
	r.setup(&"char_mansin")
	var d: TutorialDirector = TutorialDirector.new()
	d.from_step = from_step
	r.add_child(d)
	# 안전망(30:00 hard_cap 등)으로 런이 끝나면 정산 화면 없이 타이틀로
	r.finished.connect(func(_res: Dictionary) -> void: _on_tutorial_exit(&"title"))
	_swap(r)


## 끝 화면·쉼 메뉴 → &"real" 실전 / &"again" 다시 연습 / &"title" 타이틀.
## Save 는 연습 런을 추적하지 않았다(_run_live=false) → end_run 은 음악·연출 정리만 한다.
func _on_tutorial_exit(next: StringName) -> void:
	if not Game.tutorial_mode:
		return
	Game.end_run(false, {"ending": &"tutorial"})
	Game.tutorial_mode = false
	for reason: StringName in [&"menu", &"levelup", &"bingui_jeomji", &"tutorial_card", &"tutorial_end", &"lesson"]:
		Game.pop_pause(reason)
	Game.stage_hold_end(&"lesson")
	_tutorial_route.call_deferred(next)


## 연습 런 씬을 먼저 동기적으로 떼어 낸다: queue_free 만 하면 옛 런의 _exit_tree(Game.clear_services)가
## 새 런의 _ready 뒤에 돌아 새 런의 서비스 참조를 지운다(다시 연습·실전 직행).
func _tutorial_route(next: StringName) -> void:
	if _current != null and _current is Run:
		remove_child(_current)
		_current.queue_free()
		_current = null
	var pending: bool = Save.first_run_pending()
	print("[tutorial] route=%s first_run_pending=%s runs_done=%d" % [next, str(pending), Save.runs_done()])
	match next:
		&"real":
			if pending:
				_go_run(&"char_mansin")
			else:
				_go_lobby()
		&"again":
			start_tutorial(&"")
		_:
			_go_title()
	# 자동 테스트(--tutorial-exit=title): 타이틀이 섰는지 찍고 끝낸다
	if next == &"title" and DebugTools.args.has("tutorial-autotest"):
		await get_tree().process_frame
		print("[tutorial] title_back state=%d" % Game.state)
		await get_tree().create_timer(1.0).timeout
		Game.quit_game(0)
		return
	# 자동 테스트(--tutorial-exit=real): 첫 실전이 만신 직행 + 첫 굿판 완화로 섰는지 찍고 끝낸다(design/17 §9-3)
	if next == &"real" and DebugTools.args.has("tutorial-autotest"):
		await get_tree().process_frame
		# 콜드 오픈이 끼면(--cold-open-rule/--cold-open-test) 런이 설 때까지 기다린다(최대 15초)
		var waited: int = 0
		while not (_current is Run) and waited < 900:
			await get_tree().process_frame
			waited += 1
		var r: Run = _current as Run
		print("[tutorial] real_run char=%s assist=%s" % [
			String(Game.char_id), str(r != null and r.spawn != null and r.spawn.assist)])
		await get_tree().create_timer(1.0).timeout
		Game.quit_game(0)
