class_name Guidebook
extends Control
## 굿 안내서(도움말 8쪽, design/17 §6). 소유: ui(intro_ui).
## 열기: 타이틀 '길잡이 → 굿 안내서', 쉼 메뉴 '굿 안내서'(쉼 메뉴의 자식, 닫으면 쉼 메뉴로).
## 조작: ← → · A D · D-패드 좌우 · 마우스(◀ ▶) = 쪽 넘김 / 1~8 = 바로 그 쪽 / Esc · Backspace · B = 닫기.
## 수치·이름은 Data 에서 읽는다(보스 시각·이름·강제 사자 시각·중간보스 시각·이름·진행 바 표지·막 배너·길베 초·영가 수명·풀릴 기색 문턱).
## 재설계 M5 O: 스테이지 1(10분 + 흑룡) 판으로 고쳐 씀 — 옛 20분 판의 시련·합일·작두·뒷전·역려·원한 쪽을 빼고
##   5쪽 = 검은 용 흑룡(싸우는 법·처치·시간 초과), 6쪽 = 상자·부적·큰 처치(떼·포위). 쪽 수 8·쪽 순서(1·2·3·4·7·8)는 그대로.
## 공개: open(page), close(), signal closed. --guidebook-test=<1..8|all> 은 title 이 연다.

signal closed

const HudTL := preload("res://ui/hud_timeline.gd")   # 진행 바 표지(사건 그림·이름) — HUD·결과 화면과 같은 그림

## design/19 §2: 화면 말은 쉬운 말. 무속 이름은 8쪽 '낱말 풀이'에 작은 보조로만 둔다(쪽 수 8 유지 — 성장·신당을 한 쪽으로 합침).
const PAGE_IDS: Array[String] = ["gb_controls", "gb_flow", "gb_weapons", "gb_haewon", "gb_dragon", "gb_sweep", "gb_growth", "gb_words"]
const TITLES: Array[String] = ["조작", "목표와 한 판 흐름", "붉은 무기 · 흰 무기", "풀어 주기 · 넋 동무 · 흰 길",
	"검은 용 흑룡", "상자 · 부적 · 큰 처치", "성장과 신당", "낱말 풀이"]
## 낱말 풀이: [쉬운 말, 무속 이름(보조, 없으면 빈칸), 뜻 한 줄]. 스테이지 1 화면에 나오는 말만(재설계 M5 O).
const WORDS: Array = [
	["처치", "퇴치", "붉은 무기로 베어 없앰"],
	["풀어 줌", "해원", "흰 무기로 한을 풀어 보냄"],
	["흰 테두리", "풀릴 기색", "이제 풀어 줄 수 있는 귀신"],
	["넋 동무", "영가", "풀린 넋. 뒤따르며 지켜 줌"],
	["넋 동무가 떠남", "천도", "때가 되면 저승길로 감"],
	["흰 길", "길베", "걸은 자리에 잠시 남는 길"],
	["한꺼번에 풀림", "길닦음", "흰 길로 한 바퀴 감쌈"],
	["새 힘 고르기", "점지", "구슬이 차면 카드 한 장"],
	["상자", "길흉 상자", "열면 무기가 강해지거나 진화"],
	["귀신 쫓는 부적", "벽사 부적", "주우면 화면 귀신이 한꺼번에 쓰러짐"],
	["진화", "", "Lv8 무기 + 짝 아이템, 상자를 열 때"],
	["강철이", "", "흑룡이 보낸 전령. 잡으면 진화 상자"],
	["흑룡", "", "어머니의 넋을 삼킨 검은 용"],
	["흰 줄", "금줄", "흑룡과 맞서는 자리"],
	["자홍빛", "", "곧 올 공격. 그 밖으로 비켜선다"],
	["공덕 · 엽전", "복전", "신당에서 쓰는 것"],
]
const TEXT_W: float = 330.0
const TEST_STEP: float = 1.2

var page: int = 0
var _t: float = 0.0
var _slide: float = 0.0            # 1 → 0 (쪽 넘김 0.2초)
var _slide_dir: float = 1.0
var _test_all: bool = false
var _test_t: float = 0.0
var _f_body: Font
var _f_bold: Font
var _f_small: Font
var _f_tiny: Font
var _f_brush: Font
var _paper: Texture2D
var _bodies: Array = []            # 쪽마다 [ [줄 사전...] (글머리 하나) , ... ]
var _cap: PackedStringArray = PackedStringArray()   # 쪽마다 그림 아래 한 줄
var _timeline: Array[Dictionary] = []                # 2쪽 줄: {t, label, kind(HudTL.K_* · -1 = 시작), n(같은 사건 횟수)}
var _tl: HudTL = null              # 진행 바 표지(2쪽 띠 눈금·줄 그림, 5·6쪽 그림)
var _boss_t: float = 600.0         # 보스 시각(waves_stage1.boss_time_sec)
var _img: Dictionary = {}          # 그림 캐시(열 때 한 번)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	UiKit.setup_fonts()
	_f_body = UiKit.body()
	_f_bold = UiKit.bold()
	_f_small = UiKit.small()
	_f_tiny = UiKit.tiny()
	_f_brush = UiKit.brush()
	_paper = UiKit.skin("tile_hanji_paper.png")
	_build_text()


static func _mmss(sec: float) -> String:
	return K.fmt_time(sec)


## 받침에 맞는 조사만(을/를 · 이/가) — 굵은 이름 뒤에 조사를 따로 붙일 때(**흑룡**이).
static func _josa(word: String, kind: String) -> String:
	var full: String = UiCopy.eul(word) if kind == "eul" else UiCopy.iga(word)
	return full.substr(word.length())


func _build_text() -> void:
	var gilbe: float = Data.num("combat_core", "gilbe.duration_base", 4.0)
	var sumyeong: float = Data.num("characters", "stat_base.stat_neok_sumyeong", 30.0)
	var giseak: float = Data.num("combat_core", "han.giseak_threshold", 0.35)
	# 스테이지 1 판(재설계 M3·M4): 10:00 흑룡, 5:00 강철이, 13:30 강제 사자. 이름·시각은 판 데이터가 정본.
	var boss: float = Data.num("waves_stage1", "boss_time_sec", 600.0)
	_boss_t = boss
	var forced: float = Data.num("waves_stage1", "forced_saja_sec", boss + 210.0)
	var mboss: float = Data.num("waves_stage1", "midboss.time_sec", 300.0)
	var bn: String = String(Data.get_value("waves_stage1", "boss.name_ko", UiCopy.BOSS_NAME))
	var mb_pool: Variant = Data.get_value("waves_stage1", "midboss.pool", [])
	var mbn: String = UiKit.enemy_name(String((mb_pool as Array)[0])) if mb_pool is Array and not (mb_pool as Array).is_empty() else "강철이"
	var minutes: int = int(roundf(boss / 60.0))
	var src: Array = [
		# 1 조작
		["걷기: **화면을 누른 채 끌기**(폰) · **WASD · 방향키** · 패드 **왼쪽 스틱**" if TouchUi.touch_mode else "걷기: **WASD · 방향키** / 패드 **왼쪽 스틱 · D-패드**",
			"공격은 모두 저절로. 하는 일은 **어디로 걷느냐** 하나",
			"쉼: 오른쪽 위 **‖** 탭 · **Esc · P** / 패드 **Start**" if TouchUi.touch_mode else "쉼: **Esc · P** / 패드 **Start**",
			"새 힘 고르기: 카드를 **탭**" if TouchUi.touch_mode else "새 힘 고르기: **1 · 2 · 3** 또는 **← →** + **Enter** / 패드 **D-패드 + A**",
			"전체 화면: **Alt+Enter · F11**"],
		# 2 흐름(10분 판 + 흑룡)
		["목표: **%d분 버티고, 내려오는 %s 풀어 보낸다**" % [minutes, UiCopy.eul(bn)],
			"위 **시계와 바**가 %s 내려오기까지 남은 때를 보여 준다. 바 위 그림 = 다가오는 일" % UiCopy.iga(bn),
			"%s **%s** — %s 보낸 전령. 잡으면 **진화 상자**" % [_mmss(mboss), mbn, UiCopy.iga(bn)],
			"용이 가까워지면 그림자·불씨가 온다. **자홍빛**은 곧 올 공격 — 비켜선다",
			"%s **%s**%s 풀어 보내면 어머니의 넋이 돌아오고 굿이 끝난다. 얻은 것으로 **신당**을 키운다" % [_mmss(boss), bn, _josa(bn, "eul")]],
		# 3 무기
		["◆ **붉은 무기**는 귀신을 베어 **처치**한다. 구슬이 많이 나온다",
			"약해진 귀신(남은 힘 %d%% 아래)에는 **흰 테두리**가 생긴다" % int(roundf(giseak * 100.0)),
			"흰 테두리 귀신은 붉은 칼로 **못 없앤다** — 칼날이 튕긴다",
			"○ **흰 무기**를 가까이 대면 흰 테두리 귀신이 **풀린다**",
			"드물게 치명타는 흰 테두리도 단칼에 끊는다"],
		# 4 풀어 주기·넋 동무·흰 길
		["풀린 넋은 **넋 동무**가 되어 뒤를 따른다(%d초, 곁의 귀신을 막음)" % int(sumyeong),
			"때가 되면 저승길로 **떠난다**. 넋 동무가 많으면 대신 맞아 주기도 한다",
			"걸은 자리에 **흰 길**이 %d초 남는다" % int(gilbe),
			"흰 길로 한 바퀴 감싸면 **한꺼번에 풀림**: 안쪽 흰 테두리 귀신과 반쯤 약해진 귀신이 함께 풀린다",
			"감쌀 수 있으면 점선과 매듭 표시가 뜬다"],
		# 5 검은 용 흑룡(docs/redesign/05): 등장 · 흰 줄 · 자홍 예고 · 세 단계 · 처치 / 시간 초과
		["%s 시계가 다 차면 **%s**%s 내려온다 — 어머니의 넋을 삼킨 검은 용" % [_mmss(boss), bn, _josa(bn, "iga")],
			"내려오면 **흰 줄** 안에서 맞선다. 줄 밖에서는 느려지고 안으로 끌려온다",
			"**자홍빛** 원·선·부채꼴은 곧 올 공격. 그 밖으로 비켜서면 맞지 않는다",
			"머리든 몸 마디든 **어디를 때려도** 체력이 깎인다. 땅 → 하늘 → 불, 세 단계로 바뀐다",
			"쓰러뜨리면 **흰 용**이 되어 하늘로 오르고 **어머니의 넋**이 돌아온다. %s까지 못 풀면 %s 물러간다" % [_mmss(forced), bn + ("은" if _josa(bn, "iga") == "이" else "는")]],
		# 6 상자 · 부적 · 큰 처치(03 §3 대량 처치 박자)
		["**빛나는 귀신**이나 **강한 귀신**을 잡으면 **상자**가 나온다. 열면 무기가 강해지거나 진화한다",
			"**귀신 쫓는 부적**(벽사 부적)을 주우면 화면의 귀신이 한꺼번에 쓰러진다",
			"**귀신 떼**는 한쪽에서 줄지어 온다. 길에서 비켜서서 옆에서 쓸어 낸다",
			"**포위**: 귀신이 둘레를 조여 온다. **금빛 틈**으로 빠져나간다",
			"%s 내려오기 직전, 남은 귀신은 구슬로 흩어져 모두 무당에게 모인다" % UiCopy.iga(bn)],
		# 7 성장과 신당
		["구슬이 차면 **새 힘 고르기**: 카드 하나(◆ 붉은 띠 / ○ 흰 띠 / 아이템)",
			"무기 6칸, 아이템 6칸",
			"**진화**: 무기 Lv8 + 진화 짝 아이템 → 강한 귀신이 남긴 상자를 열 때",
			"판이 끝나면(쓰러져도) 풀어 준 넋은 **공덕**, 모은 엽전은 **엽전**으로 남는다",
			"**신당**에서 힘을 키우고 새 무기·새 무당을 열어 다음 굿을 연다"],
		# 8 낱말 풀이(표로 그린다 — 글머리 없음)
		[],
	]
	_bodies.clear()
	for pg: Variant in src:
		var bl: Array = []
		for s: Variant in (pg as Array):
			bl.append(TutDraw.rich_wrap(_f_body, UiKit.SZ_BODY, String(s), TEXT_W - 14.0, 4))
		_bodies.append(bl)
	_cap = PackedStringArray(["걷기만으로 싸운다", "%d분 굿 한 판" % minutes, "베고(◆) 풀어 준다(○)",
		"넋 동무 · 한 바퀴 감싸기", "땅 → 하늘 → 불, 세 단계", "한꺼번에 쓸어 내기",
		"신칼 → 신장칼(진화)", ""])
	# 2쪽 줄(시각 순): 진행 바 표지(hud_marks)를 종류마다 첫 시각 한 줄로(되풀이는 ×n) + 3막 배너 + 끝 흑룡
	_tl = HudTL.new()
	_tl.load_marks(boss, true)
	_timeline = [{"t": 0.0, "label": "시작", "kind": -1, "n": 1}]
	var row_of: Dictionary = {}
	for i in _tl.size():
		var kd: int = _tl.kind_at(i)
		var tt: float = _tl.time_at(i)
		if kd == HudTL.K_DRAGON or tt >= boss:
			continue
		if row_of.has(kd):
			var e: Dictionary = _timeline[int(row_of[kd])]
			e["n"] = int(e["n"]) + 1
			continue
		row_of[kd] = _timeline.size()
		_timeline.append({"t": tt, "label": _tl.label_of(i), "kind": kd, "n": 1})
	var bns: Variant = Data.get_value("waves_stage1", "banners", [])
	if bns is Array:
		for b: Variant in bns:
			if b is Dictionary and String((b as Dictionary).get("style", "")) == "act":
				var lb: String = String((b as Dictionary).get("title_ko", ""))
				var dot: int = lb.find(" · ")
				_timeline.append({"t": float((b as Dictionary).get("time_sec", 0.0)), "label": lb.substr(dot + 3) if dot >= 0 else lb,
					"kind": HudTL.K_OMEN, "n": 1})
	_timeline.append({"t": boss, "label": bn, "kind": HudTL.K_DRAGON, "n": 1})
	_timeline.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["t"]) < float(b["t"]))


func _load_images() -> void:
	if not _img.is_empty():
		return
	_img["mansin_walk"] = TutDraw.entity_frames("char_mansin", "walk")
	_img["wpn_sinkal"] = UiKit.weapon_icon("wpn_sinkal")
	_img["wpn_bangul"] = UiKit.weapon_icon("wpn_bangul")
	_img["evo"] = UiKit.weapon_icon("evo_sinjangkal")
	var dal: Array[Texture2D] = TutDraw.entity_frames("enm_dalgyal_gwisin")
	_img["dalgyal"] = dal[0] if not dal.is_empty() else null
	_img["dalgyal_pullil"] = TutDraw.outlined(dal[0], UiKit.BAEK) if not dal.is_empty() else null
	_img["knot"] = TutDraw.sheet_frame("res://assets/vfx/vfx_maetim_knot.png", 0)
	_img["yg_f"] = TutDraw.entity_frames("yeongga_body_f", "walk")
	_img["yg_m"] = TutDraw.entity_frames("yeongga_body_m", "walk")
	_img["gil_knot"] = TutDraw.sheet_frame("res://assets/vfx/vfx_gildakkeum_knot.png", 0)
	_img["box"] = TutDraw.sheet_frame("res://assets/vfx/vfx_box_gilhyung_open.png", 0)


func open(p: int = 0) -> void:
	_load_images()
	visible = true
	page = clampi(p, 0, PAGE_IDS.size() - 1)
	_t = 0.0
	_slide = 0.0
	_log_page()
	UiSettings.ui_sfx(&"sfx_ui_nav")
	queue_redraw()


## --guidebook-test=all: 1.2초마다 넘겨 8쪽 뒤 닫는다
func open_test_all() -> void:
	_test_all = true
	_test_t = 0.0
	open(0)


func close() -> void:
	if not visible:
		return
	visible = false
	_test_all = false
	UiSettings.ui_sfx(&"sfx_ui_back")
	closed.emit()


func _log_page() -> void:
	if Game.autotest or DebugTools.args.has("guidebook-test"):
		print("[guidebook] page=%d/%d id=%s" % [page + 1, PAGE_IDS.size(), PAGE_IDS[page]])


func goto_page(p: int) -> void:
	var np: int = clampi(p, 0, PAGE_IDS.size() - 1)
	if np == page:
		return
	_slide_dir = 1.0 if np > page else -1.0
	_slide = 1.0
	page = np
	_t = 0.0
	_log_page()
	UiSettings.ui_sfx(&"sfx_ui_nav")
	queue_redraw()


func _process(delta: float) -> void:
	if not visible:
		return
	_t += delta
	_slide = maxf(0.0, _slide - delta / 0.2)
	if _test_all:
		_test_t += delta
		if _test_t >= TEST_STEP:
			_test_t = 0.0
			if page >= PAGE_IDS.size() - 1:
				close()
				return
			goto_page(page + 1)
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventJoypadMotion:
		return
	var handled: bool = true
	if event.is_action_pressed(&"move_left") or event.is_action_pressed(&"ui_left"):
		goto_page(page - 1)
	elif event.is_action_pressed(&"move_right") or event.is_action_pressed(&"ui_right"):
		goto_page(page + 1)
	elif event.is_action_pressed(&"pause") or event.is_action_pressed(&"cancel") or event.is_action_pressed(&"ui_cancel"):
		close()
	elif event.is_action_pressed(&"confirm") or event.is_action_pressed(&"ui_accept"):
		if page >= PAGE_IDS.size() - 1:
			close()
		else:
			goto_page(page + 1)
	elif event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo \
			and (event as InputEventKey).physical_keycode >= KEY_1 and (event as InputEventKey).physical_keycode <= KEY_8:
		goto_page(int((event as InputEventKey).physical_keycode - KEY_1))
	else:
		handled = false
	if handled:
		get_viewport().set_input_as_handled()


func _gui_input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if _arrow_rect(-1).has_point(mb.position):
				goto_page(page - 1)
			elif _arrow_rect(1).has_point(mb.position):
				goto_page(page + 1)
			elif _close_rect().has_point(mb.position) or not _panel().has_point(mb.position):
				close()
			else:
				for i in PAGE_IDS.size():
					if _tab_rect(i).grow(2.0).has_point(mb.position):
						goto_page(i)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			goto_page(page + 1)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			goto_page(page - 1)
		accept_event()


# ─── 배치 ───────────────────────────────────────────────────────────────

func _panel() -> Rect2:
	return Rect2(roundf(size.x * 0.5 - 300.0), roundf(size.y * 0.5 - 162.0), 600, 324)


func _img_rect() -> Rect2:
	var p: Rect2 = _panel()
	return Rect2(p.position.x + 14, p.position.y + 50, 220, 200)


func _arrow_rect(dir: int) -> Rect2:
	var p: Rect2 = _panel()
	if dir < 0:
		return Rect2(p.position.x + 12, p.end.y - 40, 60, 16)
	return Rect2(p.end.x - 72, p.end.y - 40, 60, 16)


func _tab_rect(i: int) -> Rect2:
	var p: Rect2 = _panel()
	var x0: float = roundf(p.get_center().x - float(PAGE_IDS.size()) * 7.0)
	return Rect2(x0 + float(i) * 14.0, p.end.y - 37, 10, 10)


func _close_rect() -> Rect2:
	var p: Rect2 = _panel()
	return Rect2(p.end.x - 22, p.position.y + 6, 16, 16)


# ─── 그리기 ─────────────────────────────────────────────────────────────

func _draw() -> void:
	var w: float = size.x
	var h: float = size.y
	draw_rect(Rect2(0, 0, w, h), Color(UiKit.MEOK, 0.82))
	var p: Rect2 = _panel()
	UiKit.draw_hanji_panel(self, p, _paper)
	var ink: Color = UiKit.INK
	# 쪽 넘김 슬라이드(내용만)
	var off: float = roundf(_slide * 18.0 * _slide_dir)
	var ca: float = 1.0 - _slide * 0.8
	# 위: 붓 제목 + 쪽 번호
	TutDraw.brush_text(self, _f_brush, 28, Vector2(p.position.x + 18 + off, p.position.y + 32), TITLES[page], Color(ink, ca), 0, 0)
	UiKit.text(self, _f_bold, UiKit.SZ_BODY, Vector2(p.end.x - 30, p.position.y + 20), "%d / %d" % [page + 1, PAGE_IDS.size()], UiKit.HANJI_5, 2, false)
	# 닫기 ×
	var cr: Rect2 = _close_rect()
	draw_rect(cr, UiKit.MEOK_2)
	draw_rect(cr, UiKit.HANJI_4, false, 1.0)
	UiKit.text(self, _f_small, UiKit.SZ_SMALL, Vector2(cr.get_center().x, cr.position.y + 12), "×", UiKit.HANJI, 1, false)
	UiKit.draw_dancheong(self, Rect2(p.position.x + 14, p.position.y + 40, p.size.x - 28, 3))
	if PAGE_IDS[page] == "gb_words":
		_draw_words(p, off, ca)
	else:
		_draw_page_body(p, off, ca)
	_draw_footer(p)


## 낱말 풀이(8쪽): 쉬운 말(굵게) · 무속 이름(작은 보조) · 뜻 — 두 단
func _draw_words(p: Rect2, off: float, ca: float) -> void:
	var ink: Color = UiKit.INK
	var x0: float = p.position.x + 22.0 + off
	var y0: float = p.position.y + 62.0
	var colw: float = (p.size.x - 44.0) * 0.5
	var rows: int = int(ceilf(float(WORDS.size()) * 0.5))
	for i in WORDS.size():
		var w: Array = WORDS[i]
		var cx0: float = x0 + (colw if i >= rows else 0.0)
		var y: float = y0 + float(i % rows) * 26.0
		UiKit.draw_diamond(self, Vector2(cx0 + 3, y - 4), 2.0, Color(UiKit.JEOK_DK, ca))
		UiKit.text(self, _f_bold, UiKit.SZ_BODY, Vector2(cx0 + 10, y), String(w[0]), Color(ink, ca), 0, false)
		var bw: float = _f_bold.get_string_size(String(w[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.SZ_BODY).x
		UiKit.text(self, _f_small, UiKit.SZ_SMALL, Vector2(cx0 + 16 + bw, y), String(w[1]), Color(UiKit.HANJI_5, ca), 0, false)
		UiKit.text(self, _f_small, UiKit.SZ_SMALL, Vector2(cx0 + 10, y + 12), String(w[2]), Color(UiKit.HANJI_5, ca), 0, false)
	UiKit.text(self, _f_small, UiKit.SZ_SMALL, Vector2(p.get_center().x, p.end.y - 48), "굵은 글씨 = 게임 화면의 말 · 옅은 글씨 = 무속에서 부르는 이름", Color(UiKit.HANJI_5, ca), 1, false)


func _draw_page_body(p: Rect2, off: float, ca: float) -> void:
	var ink: Color = UiKit.INK
	# 그림 칸
	var ir: Rect2 = _img_rect()
	ir.position.x += off
	draw_rect(ir.grow(1.0), Color(UiKit.HANJI_4, ca))
	# 그림 칸 바탕: 먹(6쪽 진행 바 표지 그림은 먹 외곽이라 흙빛으로 밝혀 보이게 — HUD·결과 막대와 같은 바탕 밝기)
	draw_rect(ir, Color(UiKit.HANJI_4 if PAGE_IDS[page] == "gb_sweep" else UiKit.MEOK_1, ca))
	_draw_image(PAGE_IDS[page], ir, ca)
	if page < _cap.size():
		UiKit.text(self, _f_small, UiKit.SZ_SMALL, Vector2(ir.get_center().x, ir.end.y + 14), _cap[page], Color(UiKit.HANJI_5, ca), 1, false)
	# 글 칸
	var x0: float = p.position.x + 250.0 + off
	var y: float = p.position.y + 64.0
	var bl: Array = _bodies[page]
	for bullet: Variant in bl:
		var first: bool = true
		for ln: Variant in (bullet as Array):
			if first:
				UiKit.draw_diamond(self, Vector2(x0 + 3, y - 4), 2.0, Color(UiKit.JEOK_DK, ca))
				first = false
			TutDraw.rich_line(self, _f_body, _f_bold, UiKit.SZ_BODY, Vector2(x0 + 10, y), ln, Color(ink, ca), Color(UiKit.JEOK_DK, ca))
			y += 15.0
		y += 6.0


func _draw_footer(p: Rect2) -> void:
	# 아래: ◀ 쪽 점 ▶ + 조작 안내(키보드 · 패드)
	var lc: Color = UiKit.INK if page > 0 else UiKit.HANJI_3
	var rc: Color = UiKit.INK if page < PAGE_IDS.size() - 1 else UiKit.HANJI_3
	var ar: Rect2 = _arrow_rect(-1)
	UiKit.text(self, _f_body, UiKit.SZ_BODY, ar.position + Vector2(0, 12), "◀ 이전", lc, 0, false)
	var br: Rect2 = _arrow_rect(1)
	UiKit.text(self, _f_body, UiKit.SZ_BODY, Vector2(br.end.x, br.position.y + 12), "다음 ▶", rc, 2, false)
	for i in PAGE_IDS.size():
		var tr: Rect2 = _tab_rect(i)
		if i == page:
			UiKit.draw_diamond(self, tr.get_center(), 4.0, UiKit.JEOK)
		else:
			UiKit.draw_diamond(self, tr.get_center(), 3.0, UiKit.HANJI_4, false)
	draw_rect(Rect2(p.position.x + 14, p.end.y - 22, p.size.x - 28, 1), UiKit.HANJI_3)
	UiKit.text(self, _f_small, UiKit.SZ_SMALL, Vector2(p.get_center().x, p.end.y - 9),
		TouchUi.pick("← → 쪽 넘기기 · 1~8 바로 가기 · Esc 닫기     패드: D-패드 쪽 넘기기 · B 닫기", "◀ ▶ 탭 쪽 넘기기 · 위 칸 탭 바로 가기 · 바깥 탭 닫기"), UiKit.HANJI_5, 1, false)


func _anim(key: String, fps: float = 6.0) -> Texture2D:
	var fr: Variant = _img.get(key, [])
	if fr is Array and not (fr as Array).is_empty():
		var arr: Array = fr
		return arr[int(_t * fps) % arr.size()]
	return null


func _blit(tex: Texture2D, c: Vector2, sc: int, a: float, flip: bool = false) -> Rect2:
	if tex == null:
		return Rect2(c, Vector2.ZERO)
	var s: Vector2 = tex.get_size() * float(sc)
	var r: Rect2 = Rect2((c - s * 0.5).round(), s)
	if flip:
		draw_texture_rect(tex, Rect2(r.position + Vector2(r.size.x, 0), Vector2(-r.size.x, r.size.y)), false, Color(1, 1, 1, a))
	else:
		draw_texture_rect(tex, r, false, Color(1, 1, 1, a))
	return r


## 쪽 그림(기존 스프라이트·이펙트 첫 칸·코드 드로잉)
func _draw_image(id: String, r: Rect2, a: float) -> void:
	var c: Vector2 = r.get_center()
	var lab: Color = Color(UiKit.HANJI_2, a)
	match id:
		"gb_controls":
			_blit(_anim("mansin_walk", 8.0), c + Vector2(0, -38), 2, a)
			# 키 모양(코드): W A S D + 방향키
			var k0: Vector2 = Vector2(r.position.x + 30, r.end.y - 70)
			_key(k0 + Vector2(18, 0), "W", a)
			_key(k0 + Vector2(0, 18), "A", a)
			_key(k0 + Vector2(18, 18), "S", a)
			_key(k0 + Vector2(36, 18), "D", a)
			var k1: Vector2 = Vector2(r.position.x + 128, r.end.y - 70)
			_key(k1 + Vector2(18, 0), "↑", a)
			_key(k1 + Vector2(0, 18), "←", a)
			_key(k1 + Vector2(18, 18), "↓", a)
			_key(k1 + Vector2(36, 18), "→", a)
			UiKit.text(self, _f_small, UiKit.SZ_SMALL, Vector2(c.x, r.end.y - 12), "걷기 = 모든 조작", lab, 1)
		"gb_flow":
			_draw_timeline(r, a)
		"gb_weapons":
			var y0: float = r.position.y + 34.0
			var tl: Texture2D = _img.get("wpn_sinkal")
			var tr: Texture2D = _img.get("wpn_bangul")
			_icon_box(Vector2(r.position.x + 56, y0), tl, false, "베기", a)
			_icon_box(Vector2(r.end.x - 56, y0), tr, true, "풀기", a)
			# 달걀귀신(맺힘) → 흰 테두리(풀릴 기색) + 매듭
			var yy: float = r.position.y + 128.0
			_blit(_img.get("dalgyal"), Vector2(r.position.x + 56, yy), 2, a)
			UiKit.text(self, _f_body, UiKit.SZ_BODY, Vector2(c.x, yy + 4), "→", lab, 1)
			_blit(_img.get("dalgyal_pullil"), Vector2(r.end.x - 60, yy), 2, a)
			var kr: Rect2 = _blit(_img.get("knot"), Vector2(r.end.x - 24, yy - 30), 2, a)
			if kr.size.x > 0.0:
				# 이름 없는 회색 X 는 '닫기·오류'로 읽혔다(리뷰 11-25) — 매듭이라고 단다
				UiKit.text(self, _f_small, UiKit.SZ_SMALL, Vector2(kr.get_center().x, kr.end.y + 9.0), "매듭", lab, 1)
			UiKit.text(self, _f_small, UiKit.SZ_SMALL, Vector2(r.position.x + 56, r.end.y - 14), "귀신", lab, 1)
			UiKit.text(self, _f_small, UiKit.SZ_SMALL, Vector2(r.end.x - 60, r.end.y - 14), "흰 테두리", Color(UiKit.BAEK, a), 1)
		"gb_haewon":
			# 영가 행렬 3명(걷기) + 길닦음 매듭
			var yb: float = r.position.y + 70.0
			var fr: Array[Texture2D] = [_anim("yg_f", 6.0), _anim("yg_m", 6.0), _anim("yg_f", 5.0)]
			for i in 3:
				_blit(fr[i], Vector2(r.position.x + 52 + i * 58, yb + float(i % 2) * 4.0), 2, a * (1.0 - float(i) * 0.18))
			UiKit.text(self, _f_small, UiKit.SZ_SMALL, Vector2(c.x, yb + 46), "넋 동무", Color(UiKit.BAEK, a), 1)
			# 흰 고리(코드) + 매듭
			var rc: Vector2 = Vector2(c.x, r.end.y - 52)
			for i in 28:
				var ang: float = TAU * float(i) / 28.0 + _t * 0.6
				var pt: Vector2 = rc + Vector2(cos(ang) * 46.0, sin(ang) * 22.0)
				draw_rect(Rect2(pt.round(), Vector2(2, 2)), Color(UiKit.BAEK, a * (0.4 + 0.6 * float(i % 2))))
			_blit(_img.get("gil_knot"), rc + Vector2(46, 0), 2, a)
			UiKit.text(self, _f_small, UiKit.SZ_SMALL, Vector2(rc.x, rc.y + 4), "한꺼번에", Color(UiKit.HWANG_HI, a), 1)
		"gb_dragon":
			_draw_dragon_page(r, a)
		"gb_sweep":
			_draw_sweep_page(r, a)
		"gb_growth":
			var yi: float = r.position.y + 54.0
			_icon_box(Vector2(r.position.x + 48, yi), _img.get("wpn_sinkal"), false, "Lv8", a)
			UiKit.text(self, _f_body, UiKit.SZ_BODY, Vector2(c.x, yi + 4), "→", lab, 1)
			_icon_box(Vector2(r.end.x - 48, yi), _img.get("evo"), false, "신장칼", a)
			# 진화 아이콘이 따로 없으면 원무구(신칼)와 같아 보인다 → 황 테 두 겹 + '진화' 글자
			var er: Rect2 = Rect2(Vector2(r.end.x - 48, yi) - Vector2(22, 22), Vector2(44, 44))
			draw_rect(er.grow(2.0), Color(UiKit.HWANG, a), false, 1.0)
			draw_rect(er.grow(4.0), Color(UiKit.HWANG_DK, a * 0.8), false, 1.0)
			UiKit.text(self, _f_small, UiKit.SZ_SMALL, Vector2(r.end.x - 48, yi - 30), "진화", Color(UiKit.HWANG, a), 1)
			_blit(_img.get("box"), Vector2(c.x, r.end.y - 78), 2, a)
			UiKit.text(self, _f_small, UiKit.SZ_SMALL, Vector2(c.x, r.end.y - 10), "강한 귀신 상자를 열면 진화", lab, 1)


## 진행 바 표지 그림(HudTL 코드 픽셀)을 sc 배로 — 픽셀 사각형이라 배율을 올려도 또렷하다.
func _icon_x(kd: int, c: Vector2, sc: float, hot: bool = false) -> void:
	if _tl == null:
		return
	draw_set_transform(c.round(), 0.0, Vector2(sc, sc))
	_tl.draw_icon(self, kd, Vector2.ZERO, 0.0, hot)   # 표지 색은 불투명 — 쪽 넘김 0.2초 페이드(a)는 받지 않는다
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## 5쪽 그림: 검은 용(머리 ×4 + 먹 몸 마디 + 자홍 갈기) · 자홍 예고 원 · 풀려 오르는 흰 용 머리.
func _draw_dragon_page(r: Rect2, a: float) -> void:
	var lab: Color = Color(UiKit.HANJI_2, a)
	var head: Vector2 = Vector2(r.position.x + 150.0, r.position.y + 58.0)
	# 몸 마디(머리 뒤 왼쪽 아래로 S자, 머리 쪽이 굵다) — 먹 외곽 · 먹 몸 · 자홍 갈기 점
	var n: int = 15
	for i in range(n - 1, -1, -1):
		var s: float = float(i) / float(n - 1)          # 0 = 목, 1 = 꼬리
		var p: Vector2 = head + Vector2(-26.0 - 104.0 * s, 18.0 + 34.0 * s + sin(s * TAU * 1.2 + _t * 1.6) * 9.0)
		var rad: float = 10.0 - 7.0 * s
		draw_circle(p.round(), rad + 1.0, Color(UiKit.MEOK, a))
		draw_circle(p.round(), rad, Color(UiKit.MEOK_3, a))
		draw_rect(Rect2((p + Vector2(-1.0, -rad)).round(), Vector2(2, 2)), Color(K.THREAT_MID, a))
	_icon_x(HudTL.K_DRAGON, head, 4.0, int(_t * 2.0) % 2 == 0)
	UiKit.text(self, _f_small, UiKit.SZ_SMALL, Vector2(head.x + 6.0, head.y + 40.0), "흑룡", Color(K.THREAT_HI, a), 1)
	# 자홍 예고 원(맥박) + 이름표
	var tc: Vector2 = Vector2(r.position.x + 52.0, r.end.y - 44.0)
	var pulse: float = 0.5 + 0.5 * sin(_t * 5.0)
	draw_circle(tc, 20.0, Color(K.THREAT, (0.18 + 0.12 * pulse) * a))
	draw_arc(tc, 20.0, 0.0, TAU, 32, Color(K.THREAT_HI, a), 1.0)
	UiKit.text(self, _f_small, UiKit.SZ_SMALL, Vector2(tc.x, tc.y + 34.0), "곧 올 공격", lab, 1)
	# 풀려 오른 흰 용 머리(×3) + 이름표
	var wc: Vector2 = Vector2(r.end.x - 48.0, r.end.y - 48.0 - roundf(sin(_t * 1.2) * 2.0))
	if _tl != null:
		draw_set_transform(wc.round(), 0.0, Vector2(3.0, 3.0))
		_tl.draw_dragon_white(self, Vector2.ZERO)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	UiKit.text(self, _f_small, UiKit.SZ_SMALL, Vector2(wc.x, r.end.y - 14.0), "풀면 흰 용", Color(UiKit.HWANG_HI, a), 1)


## 6쪽 그림: 큰 처치 네 가지(진행 바와 같은 표지 ×3) — 상자 · 벽사 부적 · 귀신 떼(수비) · 포위.
func _draw_sweep_page(r: Rect2, a: float) -> void:
	var ink: Color = Color(UiKit.MEOK, a)
	var cells: Array = [[HudTL.K_CHEST, "상자"], [HudTL.K_TALISMAN, "귀신 쫓는 부적"], [HudTL.K_SWARM, "귀신 떼"], [HudTL.K_RING, "포위"]]
	for i in cells.size():
		var col: int = i % 2
		var row: int = i / 2
		var c: Vector2 = Vector2(r.position.x + 56.0 + float(col) * 108.0, r.position.y + 46.0 + float(row) * 92.0)
		_icon_x(int(cells[i][0]), c, 3.0)
		UiKit.text(self, _f_small, UiKit.SZ_SMALL, Vector2(c.x, c.y + 36.0), String(cells[i][1]), ink, 1)


func _key(p: Vector2, s: String, a: float) -> void:
	var r: Rect2 = Rect2(p, Vector2(16, 16))
	draw_rect(r.grow(1.0), Color(UiKit.MEOK, a))
	draw_rect(r, Color(UiKit.HANJI_2, a))
	draw_rect(Rect2(r.position.x, r.end.y - 3, r.size.x, 3), Color(UiKit.HANJI_4, a))
	UiKit.text(self, _f_small, UiKit.SZ_SMALL, Vector2(r.get_center().x, r.position.y + 11), s, Color(UiKit.INK, a), 1, false)


func _icon_box(c: Vector2, tex: Texture2D, white: bool, label: String, a: float) -> void:
	var r: Rect2 = Rect2(c - Vector2(22, 22), Vector2(44, 44))
	draw_rect(r.grow(1.0), Color(UiKit.HANJI_3 if white else UiKit.JEOK, a))
	draw_rect(r, Color(UiKit.MEOK_2, a))
	if tex != null:
		var reg: Rect2 = UiKit.icon_region(tex)
		draw_texture_rect_region(tex, Rect2((c - reg.size * 0.5).round(), reg.size), reg, Color(1, 1, 1, a))
	UiKit.draw_kind_mark(self, r.position + Vector2(-2, -2), 3.0, white)
	UiKit.text(self, _f_small, UiKit.SZ_SMALL, Vector2(c.x, r.end.y + 13), label, Color(UiKit.HANJI_UI if white else UiKit.JEOK_HI, a), 1)


## 2쪽: 판 길이 띠(막 색) + 띠 눈금(진행 바 표지 모든 시각) + 시각 목록(시각 · 표지 그림 · 이름 ×횟수)
func _draw_timeline(r: Rect2, a: float) -> void:
	var boss: float = maxf(_boss_t, 1.0)
	var band: Rect2 = Rect2(r.position.x + 14, r.position.y + 12, 6, r.size.y - 24)
	var arr: Variant = Data.get_value("waves_stage1", "geori", [])
	var cols: Array[Color] = [UiKit.HANJI_3, UiKit.CHEONGNOK_DK, UiKit.NOK_DC, UiKit.DANJU, UiKit.JEOK_DK, UiKit.HWANG_DK]
	if arr is Array:
		var gi: int = 0
		for g: Variant in arr:
			if not (g is Dictionary):
				continue
			var s0: float = float((g as Dictionary).get("start_sec", 0.0))
			var e: Variant = (g as Dictionary).get("end_sec", null)
			if e == null or s0 >= boss:
				continue
			var e0: float = minf(float(e), boss)
			var y0: float = band.position.y + roundf(band.size.y * s0 / boss)
			var y1: float = band.position.y + roundf(band.size.y * e0 / boss)
			draw_rect(Rect2(band.position.x, y0, band.size.x, maxf(1.0, y1 - y0)), Color(cols[gi % cols.size()], a))
			gi += 1
	draw_rect(band.grow(1.0), Color(UiKit.HANJI_4, a), false, 1.0)
	# 띠 눈금: 같은 사건이 되풀이되는 시각까지 모두(줄은 종류마다 하나)
	if _tl != null:
		for i in _tl.size():
			if _tl.time_at(i) < boss:
				var ty0: float = band.position.y + roundf(band.size.y * _tl.time_at(i) / boss)
				draw_rect(Rect2(band.end.x + 1, ty0, 2, 1), Color(UiKit.HANJI_3, a))
	var n: int = _timeline.size()
	var row: float = floorf((r.size.y - 20.0) / float(maxi(n + 1, 1)))
	for i in n:
		var e2: Dictionary = _timeline[i]
		var ty: float = band.position.y + roundf(band.size.y * float(e2["t"]) / boss)
		var ly: float = r.position.y + 16.0 + float(i) * row
		var kind: int = int(e2["kind"])
		# 색: 흑룡 = 위협 자홍(04 §2) · 상자·부적 = 금 · 떼·강한 귀신·포위·강철이 = 붉은 · 3막 배너 = 한지 밝게
		var col: Color = UiKit.HANJI_2
		if kind == HudTL.K_DRAGON:
			col = K.THREAT_HI
		elif kind == HudTL.K_CHEST or kind == HudTL.K_TALISMAN:
			col = UiKit.HWANG_HI
		elif kind >= 0 and kind < HudTL.THREAT_KIND.size() and HudTL.THREAT_KIND[kind] == 1:
			col = UiKit.JEOK_HI
		elif kind == HudTL.K_OMEN:
			col = UiKit.HANJI_UI
		# 띠 위 눈금 → 줄 연결
		draw_rect(Rect2(band.end.x + 1, ty, 4, 1), Color(col, a))
		draw_line(Vector2(band.end.x + 5, ty), Vector2(band.end.x + 14, ly - 3), Color(col, 0.5 * a), 1.0)
		UiKit.text(self, _f_small, UiKit.SZ_SMALL, Vector2(band.end.x + 16, ly), _mmss(float(e2["t"])), Color(col, a))
		if kind >= 0 and kind != HudTL.K_OMEN and _tl != null:
			_tl.draw_icon(self, kind, Vector2(band.end.x + 58, ly - 4), 0.0, false)
		var lbl: String = String(e2["label"]) + (" ×%d" % int(e2["n"]) if int(e2.get("n", 1)) > 1 else "")
		UiKit.text(self, _f_small, UiKit.SZ_SMALL, Vector2(band.end.x + 70, ly), lbl, Color(col, a))
	var ly2: float = r.position.y + 16.0 + float(n) * row
	UiKit.text(self, _f_small, UiKit.SZ_SMALL, Vector2(band.end.x + 16, minf(ly2, r.end.y - 4)), "→ 풀어 보내면 굿 끝", Color(UiKit.HANJI_3, a))
