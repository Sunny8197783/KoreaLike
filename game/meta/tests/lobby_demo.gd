extends Node
## 신당 로비 데모·캡처(사람이 보는 확인용). 소유: meta.
## $GODOT --path game res://meta/tests/lobby_demo.tscn --fixed-fps 60 -- --profile=lobbydemo [--fresh | --poor | --uiroe | --today=<신령>] [--shots=<절대 폴더>]
## 기본: 몇 판 치른 신당(단장 일부·무당 인연·의뢰·용왕 시험 열림). --fresh: 첫 굿 직후(지갑 적음, 단장 0).
## --poor: 시험 문 값이 모자란 지갑. --uiroe: 특별 의뢰가 이번 판 신령(산신)을 정한 상태.
## --shots: 장면마다 <폴더>/<이름>.png 저장(헤드리스에서는 그림이 없어 건너뛴다). 화면을 띄울 때는 사람 화면에 안 보이는 바탕화면에서만.
## --unlock=<신령>: 시연 프로필로 덮지 않고 지금 --profile 그대로 신당에 들어가, 키만으로 '신령의 시험'을 열어 그 신령의 시험 문을
##   연다(길게 누름). 끝나면 [lobby-demo] unlock OK/FAIL 한 줄(tools/check_shrine.sh 가 두 판 사이에 쓴다). 헤드리스에서 돈다.
## --result=win|timeout|down|none: 신당 대신 정산 화면을 그 시험 결과로 띄운다(가장 꽉 찬 장부가 단추를 덮지 않는지, 시험 한 줄이 맞는지).
## 눌러 보는 장면은 실제 입력 이벤트(InputEventAction·마우스)로 넣는다 — 키보드·패드·마우스가 같은 길로 간다.

var lobby: Control
var _f: int = 0
var _shots: String = ""
var _steps: Array[Array] = []          # [프레임, Callable]
var _fresh: bool = false
var _poor: bool = false
var _unlock: String = ""
var _ok_panel: bool = false


func _ready() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	_fresh = args.has("--fresh")
	_poor = args.has("--poor")
	for a: String in args:
		if a.begins_with("--shots="):
			_shots = a.substr(8)
		if a.begins_with("--unlock="):
			_unlock = a.substr(9)
		if a.begins_with("--result="):
			_result_demo(a.substr(9), args)
			return
	if _unlock == "":
		_seed_profile(args)
	lobby = (load("res://meta/sindang_lobby.tscn") as PackedScene).instantiate() as Control
	lobby.start_requested.connect(func(c: StringName) -> void: print("[lobby-demo] start_requested ", c))
	add_child(lobby)
	if _unlock != "":
		_plan_unlock()
	else:
		_plan()


func _seed_profile(args: PackedStringArray) -> void:
	var p: Dictionary = Save.default_profile()
	p["counters"]["cnt_runs"] = 1 if _fresh else 4
	p["counters"]["cnt_haewon_total"] = 380 if _fresh else 820
	p["flags"]["tutorial_done"] = true
	p["wallet"]["cur_gongdeok"] = 3880 if _fresh else (3100 if _poor else 26400)
	p["wallet"]["cur_bokjeon"] = 640 if _fresh else 9100
	if not _fresh:
		p["danjang"] = {"dj_chotbul": 2, "dj_yeondeung": 1, "dj_neokjeon": 1, "dj_obanggi": 1, "dj_sinjangdae": 1,
			"dj_geumjul": 1, "dj_jangdok": 1, "dj_jeonghwasu": 1, "dj_gilbe": 1, "dj_puri": 1, "dj_jipsin": 1}
		p["unlocks"]["chars"].append("char_baksu")
		p["unlocks"]["char_ready"].append("char_dangol")
		p["uiroe"]["offered"] = ["uiroe_honrye", "uiroe_horangi", "uiroe_jangsa"]
		p["uiroe"]["offered_age_runs"] = [0, 1, 0]
		if args.has("--uiroe"):
			p["uiroe"]["accepted"] = "uiroe_horangi"
	for a: String in args:
		if a.begins_with("--today="):             # 그 신령의 문을 열고 골라 둔 상태(이름·무대 글이 칸에 드는지)
			p["shrines"] = {a.substr(8): {"level": 1}}
			p["cheongbae_mark"] = a.substr(8)
			_poor = true
	if not _fresh and not _poor:
		p["shrines"] = {"deity_sansin": {"bingui": 3, "faces": ["face_wieom", "face_gaho"]}, "deity_yongwang": {"level": 1, "bingui": 1, "faces": ["face_gaho"]}}
		p["cheongbae_mark"] = "deity_yongwang"
	p["singirok"]["haewonrok"] = {"enm_dalgyal_gwisin": {"haewon": 312, "pieces": [1, 2]}, "enm_agwi": {"haewon": 44, "pieces": [1]}, "enm_gaekgwi": {"haewon": 20, "pieces": [1]}}
	p["singirok"]["byeoksarok"] = {"enm_dalgyal_gwisin": {"toechi": 140, "tier": 1}, "enm_agwi": {"toechi": 61, "tier": 0}, "enm_sangmun": {"toechi": 12, "tier": 0}}
	Save.reset_profile(p)
	Save.last_settlement = {"first_run": _fresh, "result": "DEATH", "N": 0.62, "saved": true, "G": 482, "B": 404, "piece_G": 800 if _fresh else 0,
		"tier_B": 0, "neok_w": 420, "yeop_w": 350, "lines": ["어울림 ×1.15"], "notices": [], "trial": {"deity": "deity_sansin", "face": "", "why": "timeout"}}
	Save.pending_notices.clear()
	if _fresh:
		Save.pending_notices.append("신당 강화가 열렸습니다 — 공덕과 엽전으로 다음 판을 더 강하게")


## 정산 화면 시연: 실제 정산 길(Save 런 추적 신호 → settle_run → settlement_view)로 만든 값을 그대로 띄운다.
func _result_demo(how: String, args: PackedStringArray) -> void:
	_seed_profile(args)
	if how != "win":
		Save.profile["shrines"] = {}
		Save.profile["cheongbae_mark"] = null
	Save.profile["ui"] = {"runs": 2}
	Game.stats.clear()
	Save._on_run_started(&"char_mansin")
	for i in 900:
		Events.enemy_killed.emit(i, &"enm_dalgyal_gwisin" if i % 3 > 0 else &"enm_gaekgwi", Vector2.ZERO, K.KIND_HAEWON, &"ring", K.TIER_COMMON)
	for i in 700:
		Events.enemy_killed.emit(i, &"enm_sangmun" if i % 2 > 0 else &"enm_agwi", Vector2.ZERO, K.KIND_TOECHI, &"han_pa", K.TIER_COMMON)
	Events.enemy_killed.emit(0, &"elite_bulgasari", Vector2.ZERO, K.KIND_TOECHI, &"han_pa", K.TIER_ELITE)
	var d: StringName = Save.trial_deity()
	if how == "win":
		Events.trial_end.emit(1, d, &"gaho")
		Events.trial_resolved.emit(1, d, &"gaho", true)
	elif how != "none":
		Events.trial_end.emit(1, d, &"none")
		((Save._run["trial_log"] as Array)[0] as Dictionary)["why"] = how      # 시험 감독이 없는 시연이라 진 까닭을 직접 적는다
	var res: Dictionary = {"victory": false, "ending": "death", "time_sec": 118.0 if how == "none" else 262.0, "haewon": 900, "toechi": 701,
		"neok": 300, "haewon_ratio": 0.56, "level": 12}
	Events.run_ended.emit(res)
	var lr: Dictionary = res.duplicate()
	lr["weapons"] = ["wpn_sinkal:8", "wpn_bangul:5", "wpn_jakdu:3"]
	lr["rings"] = 3
	Save.set_value("ui.last_run", lr)
	var rs: Control = (load("res://ui/result.tscn") as PackedScene).instantiate() as Control
	rs.call("setup", res)
	add_child(rs)
	_at(330, _shot_plain.bind("result_" + how))
	_at(340, func() -> void:
		print("[lobby-demo] result %s panel_h=%.0f max=%.0f" % [how, float(rs.get("_panel_h")), float(rs.get("PANEL_H_MAX"))])
		Game.quit_game(0))


## 키 순서: Esc(열린 패널 닫기) → 아래로 '신령의 시험'까지(메뉴는 끝에서 돈다) → Enter → 화살표로 그 신령 칸 → Enter 길게.
func _plan_unlock() -> void:
	var f: int = 60
	_at(f, _tap.bind(&"ui_cancel"))
	f += 20
	_at(f, func() -> void:
		var menu: Array = lobby.get("_menu")
		for i in menu.size():
			if String((menu[int(lobby.get("_menu_i"))] as Dictionary)["id"]) == "trials":
				break
			_tap(&"ui_down"))
	f += 4
	_at(f, _tap.bind(&"ui_accept"))
	f += 20
	_at(f, func() -> void:
		_ok_panel = String(lobby.get("_panel")) == "trials"
		var want: int = _index(_unlock)
		for k in 6:                          # 첫 초점이 어디든 화살표로 그 칸까지
			var cur: int = int(lobby.get("_item_i"))
			if cur == want:
				break
			if cur / 3 != want / 3:
				_tap(&"ui_down" if want > cur else &"ui_up")
			else:
				_tap(&"ui_right" if want > cur else &"ui_left"))
	f += 10
	_at(f, _press.bind(&"ui_accept", true))
	f += 60
	_at(f, _press.bind(&"ui_accept", false))
	f += 10
	_at(f, func() -> void:
		var id: StringName = StringName(_unlock)
		var ok: bool = _ok_panel and Save.trial_unlocked(id) and MetaRules.trial_chosen(Save.profile) == _unlock and Save.trial_deity() == id
		print("[lobby-demo] unlock %s deity=%s today=%s opened=%d gongdeok=%d" % ["OK" if ok else "FAIL", _unlock, Save.trial_deity(),
			MetaRules.trials_opened_n(Save.profile), Save.wallet(MetaRules.CUR_G)])
		Game.quit_game(0 if ok else 1))


func _at(f: int, fn: Callable) -> void:
	_steps.append([f, fn])


func _plan() -> void:
	if _fresh:
		# 첫 방문: '신령의 시험' 첫 안내(명부 서기 한 줄 + 메뉴 금 모서리)가 나올 때까지 대사를 넘긴다
		_at(60, _skip_barks_to.bind("시험하러"))
		_at(100, _shot.bind("00_trial_hint"))
		_at(112, _shot.bind("00_trial_hint_b"))      # 메뉴 금 모서리는 0.6초마다 깜박인다 — 0.2초 뒤 한 장 더
	_at(140, _shot.bind("01_menu"))
	_at(150, _open.bind("depart"))
	_at(185, _shot.bind("02_depart"))
	_at(190, _tap.bind(&"ui_up"))          # 굿판 열기 → 이번 판 신령 칸
	_at(200, _shot.bind("03_depart_trial_focus"))
	_at(205, _tap.bind(&"ui_accept"))      # → 신령의 시험
	_at(240, _shot.bind("04_trials"))
	if _poor or _fresh:
		_at(245, _focus.bind("deity_yongwang"))
		_at(250, _tap.bind(&"ui_accept"))
		_at(285, _shot.bind("05_not_enough"))
		_at(300, _finish)
		return
	_at(245, _focus.bind("deity_chilseong"))
	_at(250, _press.bind(&"ui_accept", true))
	_at(274, _shot.bind("05_hold"))
	_at(292, _shot.bind("06_unlock_a"))
	_at(302, _shot.bind("06_unlock_b"))
	_at(316, _shot.bind("06_unlock_c"))
	_at(340, _press.bind(&"ui_accept", false))
	_at(400, _shot.bind("07_after_unlock"))
	_at(405, _click.bind("deity_sansin"))  # 마우스로 열린 칸 고르기
	_at(440, _shot.bind("08_choose_sansin"))
	_at(445, _tap.bind(&"ui_cancel"))
	_at(475, _open.bind("depart"))
	_at(510, _shot.bind("09_depart_again"))
	_at(515, _focus.bind("goto_goals"))
	_at(520, _tap.bind(&"ui_accept"))
	_at(550, _shot.bind("10_goals"))
	_at(555, _tap.bind(&"ui_cancel"))
	_at(580, _shot.bind("11_back_to_depart"))
	_at(590, _open.bind("danjang"))
	_at(600, _focus.bind("dj_musindo"))
	_at(605, _press.bind(&"ui_accept", true))
	_at(650, _press.bind(&"ui_accept", false))
	_at(655, _shot.bind("12_danjang"))
	_at(660, _open.bind("char"))
	_at(665, _focus.bind("char_dangol"))
	_at(670, _press.bind(&"ui_accept", true))
	_at(715, _press.bind(&"ui_accept", false))
	_at(760, _shot.bind("13_char"))
	_at(765, _open.bind("uiroe"))
	_at(800, _shot.bind("14_uiroe"))
	_at(805, _open.bind("singirok"))
	_at(840, _shot.bind("15_singirok"))
	_at(845, _open.bind("weapons"))
	_at(880, _shot.bind("16_weapons"))
	_at(890, _finish)


func _process(_d: float) -> void:
	_f += 1
	for s: Array in _steps:
		if int(s[0]) == _f:
			(s[1] as Callable).call()


func _finish() -> void:
	print("[lobby-demo] done gongdeok=%d bokjeon=%d musindo=%d dangol=%s trials=%d chosen=%s today=%s" % [Save.wallet(MetaRules.CUR_G), Save.wallet(MetaRules.CUR_B),
		Save.danjang_rank("dj_musindo"), str(Save.char_unlocked(&"char_dangol")), MetaRules.trials_opened_n(Save.profile),
		MetaRules.trial_chosen(Save.profile), Save.trial_deity()])
	Game.quit_game(0)


## 대사에 s 가 든 쪽이 나올 때까지 넘긴다(끝까지 없으면 그대로). 찾으면 다 보이게 펼친다.
func _skip_barks_to(s: String) -> void:
	for k in 24:
		var full: String = String(lobby.get("_bark_full"))
		if full.contains(s):
			lobby.set("_bark_n", float(full.length()))
			lobby.set("_bark_shown", full)
			print("[lobby-demo] bark found: ", String(lobby.get("_bark_full")).replace("\n", " "))
			return
		lobby.call("_advance_bark")
		lobby.call("_advance_bark")
	print("[lobby-demo] bark not found: ", s)


func _open(id: String) -> void:
	lobby.call("open_panel", id)


func _focus(id: String) -> void:
	var i: int = _index(id)
	if i >= 0:
		lobby.set("_item_i", i)
		lobby.set("_zone", 1)
		lobby.call("_ensure_visible")


func _index(id: String) -> int:
	var items: Array = lobby.get("_items")
	for i in items.size():
		if String((items[i] as Dictionary).get("id", "")) == id:
			return i
	return -1


func _press(act: StringName, down: bool) -> void:
	var e: InputEventAction = InputEventAction.new()
	e.action = act
	e.pressed = down
	lobby.call("_unhandled_input", _as_key(e))


## 로비는 키·패드 이벤트만 보므로 그 동작에 묶인 첫 키로 바꿔 넣는다.
func _as_key(a: InputEventAction) -> InputEvent:
	for ev: InputEvent in InputMap.action_get_events(a.action):
		if ev is InputEventKey:
			var k: InputEventKey = ev.duplicate() as InputEventKey
			k.pressed = a.pressed
			return k
	return a


func _tap(act: StringName) -> void:
	_press(act, true)
	_press(act, false)


func _click(id: String) -> void:
	var i: int = _index(id)
	if i < 0:
		return
	var r: Rect2 = ((lobby.get("_items") as Array)[i] as Dictionary)["rect"]
	var pc: Control = lobby.get("_pc")
	for down: bool in [true, false]:
		var m: InputEventMouseButton = InputEventMouseButton.new()
		m.button_index = MOUSE_BUTTON_LEFT
		m.pressed = down
		m.position = pc.position + r.get_center() - Vector2(0.0, float(lobby.get("_scroll")))
		lobby.call("_gui_input", m)


func _shot(shot_name: String) -> void:
	print("[lobby-demo] %s panel=%s item=%d menu=%d today=%s g=%d" % [shot_name, lobby.get("_panel"), int(lobby.get("_item_i")), int(lobby.get("_menu_i")),
		Save.trial_deity(), Save.wallet(MetaRules.CUR_G)])
	_shot_plain(shot_name)


func _shot_plain(shot_name: String) -> void:
	if _shots == "" or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	img.resize(img.get_width() * 2, img.get_height() * 2, Image.INTERPOLATE_NEAREST)
	DirAccess.make_dir_recursive_absolute(_shots)
	img.save_png(_shots.path_join(shot_name + ".png"))
