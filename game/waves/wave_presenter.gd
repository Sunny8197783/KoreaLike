extends Node
## WavePresenter — 굿판 타임라인 연출(L3). 소유: waves. SpawnDirector 의 자식으로 _ready 에서 만들어진다.
## 구독만 한다: Events.wave_warn / wave_event / geori_changed / settlement_started. 디렉터 상태는 읽기만 한다.
##  · 예고 띠(낙관 인장 + 제목 + 처음 하는 사람용 한 줄 힌트 + 남은 시간 막대)         — UI 층(CanvasLayer 11)
##  · 00:01 이야기 카드 + 거리(막) 카드(붓 막 이름 + 할 일 + 작은 무속 이름, 장단·BPM 없음 — design/19 §4.5) — UI 층
##  · 화면 가장자리 위협 표지(떼·창귀 진입 방향, 정예·중간보스·살 덩어리 방향)         — UI 층
##  · 월드 예고: 떼 진로 띠·갈매기 표, 에워싸기 원과 금빛 틈, 고리 가이드 점선 원,
##    작두 충격파 범위, 뒷전 공물상·효과 반경·묶음 안내선, 금줄 굿청, 살 덩어리, 저승사자 — 월드 층(지면 z-2 / 위 z6)
## 규칙: 좌표는 정수 픽셀(K.rndv), 회전·비정수 배율 없음, 색은 art_palette 마스터 램프만(백은 해원·길베 안내에만).
## 연출 시각은 Game.time_sec()(시뮬 시계: 일시정지·히트스톱에서 멈춤). _draw 안에서 할당하지 않는다.
## 가운데 글 중재(재설계 M1, 04-art-direction §7 '화면 중앙 글 2개 이상 동시' 금지): 예고 띠·막(거리) 카드·이야기 카드를 한 줄(_cq)로 세워
##   한 번에 하나만 그린다. 우선순위 보스 경고(5) > 위험 예고(4: 떼몰이·에워싸기) > 막 카드(3) > 일반 예고(2) > 길잡이 힌트·공수 레인·붓(0~1, 다른 모듈).
##   떠 있는 동안 Juice 가운데 슬롯(owner wave_center)을 그 순위로 쥐어 낮은 글(길잡이 힌트·레인·붓·고리 글)이 비키게 한다.
## 재설계 M3 J: 막 배너·전조 자막(CQ_ACT) — 데이터 waves_stage1.banners[] {t, title, sub, style: act|danger|omen, sec?}.
##   위쪽 1/3 의 깨끗한 먹 띠 + 붓 제목(NanumBrush) + 작은 부제 한 줄, 기본 2.4초. 막 = 금 테, 위험 = 자홍 테, 전조 = 테 없이 느린 페이드.
##   waves 가 신호로 보내면(Events.stage_banner/banner/act_banner, wave_event 'banner'·'omen' 등 — 이름·인자 수가 달라도 받는다) 그것을,
##   아니면 시각이 되면 데이터에서 스스로 띄운다(같은 제목은 한 번만). banners 가 있으면 거리(막) 카드는 띄우지 않는다(막 배너가 대신).
##   예고 띠 강조색: 위험(떼몰이·포위·불씨·강한 귀신·강철이·보스) = 자홍 K.THREAT, 좋은 것 = 금, 안내 = 한지(04 §2).
##   띠·배너·카드는 HUD 상단 묶음(시계·진행 바·한 줄) 아래에 앉는다(hud.top_bottom()).
## 재설계 M5 반복 2 H — 글 칸 하나: 스테이지 1 의 판 중 글(막·정예·포위·전환 띠, HUD 할 일, 길잡이 힌트)은 모두 '다음' 칸 바로 아래의
##   한 칸(y 60~88, 폭 ≤ 260, 한 번에 하나, ≤ 2.6초)에만 뜬다. 칸은 위협 층(7) 아래 SLOT_LAYER(6)에 있어 자홍 예고가 늘 글 위에 보이고,
##   위협(예고·적 탄·용 머리)이 칸 밑에 오면 먹판이 45% 아래로 옅어진다. 막 제목은 밑이 비었을 때만 0.8초 붓 글로 번쩍하고 칸으로 내려온다.
##   한 번에 한 목소리(통합): 아래 이야기 줄(ui/story_lane)이 말하는 동안 힌트·알림·막 글은 기다리고, 전환·위험 글만 끼어든다(줄이 비켜 준다).
##   막 글은 떠 있는 힌트·알림을 바꾼다(6:00 에 '진화 준비'가 막 글을 밀던 것). 같은 떼몰이가 이어지면 두 번째부터 오는 쪽을 말한다.
##   흑룡 글 셋(dragon_*)만 예외(M5 반복 2 리뷰 수정): 위협 위(CanvasLayer 10)의 불투명 판에, 용 머리·몸이 덜 걸리는 쪽(위 칸 / 이야기 줄 바로 위 y 284)에 앉는다.
##   다른 모듈은 push_msg() 로 넣는다. 연습 굿판·시험이 켜진 판은 옛 배치(_draw_banner·_draw_card·_draw_act) 그대로.

const DRAGON_SHADOW := preload("res://vfx/dragon_shadow.gd")   # 용 그림자 전조(M3 통합)
const DRAGON_CINE := preload("res://vfx/dragon_cinematics.gd")  # 흑룡 등장·전환·처치 연출·소리(재설계 M4 N)
const F_BODY: String = "res://assets/fonts/galmuri/Galmuri11.ttf"
const F_BOLD: String = "res://assets/fonts/galmuri/Galmuri11-Bold.ttf"
const F_SMALL: String = "res://assets/fonts/galmuri/Galmuri9.ttf"
const F_BIG: String = "res://assets/fonts/galmuri/Galmuri14.ttf"
const F_BRUSH: String = "res://assets/fonts/nanum_brush/NanumBrushScript-Regular.ttf"

# 마스터 팔레트(art_palette.json)
const MK: Color = Color("0e0b16")
const MK1: Color = Color("17131f")
const MK2: Color = Color("221c2e")
const MK3: Color = Color("2f2840")
const MK4: Color = Color("3f3654")
const HK: Color = Color("1a1a1a")
const HJ: Color = Color("e9dcc0")
const HJ_UI: Color = Color("f6eedc")
const HJ2: Color = Color("d2c19c")
const HJ3: Color = Color("b29d76")
const HJ4: Color = Color("857154")
const HJ5: Color = Color("5a4a37")
const BK: Color = Color("f2ece0")            # 예약: 해원·길베 안내 전용
const JK0: Color = Color("561318")
const JK1: Color = Color("8c1f22")
const JK: Color = Color("c8322d")
const JK_HI: Color = Color("e4604f")
const HW0: Color = Color("6a4a12")
const HW1: Color = Color("a97c1b")
const HW: Color = Color("e8b931")
const HW_HI: Color = Color("f5d66b")
const ET1: Color = Color("2c221a")
const ET2: Color = Color("433426")
const ET3: Color = Color("5e4b36")
const ET4: Color = Color("7c674b")
const GH5: Color = Color("aab1b5")
const DC_GUN: Color = Color("3b4f6e")

const SAJA: String = "chaser_jeoseung_saja"

var director: Node = null                 # SpawnDirector(읽기 전용)

var _ground: Node2D
var _over: Node2D
var _layer: CanvasLayer
var _ui: Control
var _f_body: Font
var _f_bold: Font
var _f_small: Font
var _f_big: Font
var _f_brush: Font

var _tele: Dictionary = {}
var _pres: Dictionary = {}
var _glyphs: Dictionary = {}
var _dr_phase_pending: int = 0        # 흑룡 전환 띠(2 하늘 · 3 불)를 다음 프레임에 올린다(재설계 M4 반복 2 심사 9)
var _dr_fight_pending: bool = false   # 흑룡 등장 4단계 '금줄 안에서 맞서세요' 띠를 다음 프레임에 올린다

# ── 가운데 글 줄(예고 띠 + 막 카드 + 이야기 카드). [0] 이 t0 ≥ 0 이면 지금 떠 있는 글, 나머지는 우선순위 순 대기.
#    띠 {kind 0, prio, title, hint, glyph, accent, t0, dur, fire_at, w, q} · 카드 {kind 1, prio, title, sub, line, t0, dur, min_t, q}
const CQ_BANNER: int = 0
const CQ_CARD: int = 1
const CQ_ACT: int = 2          # 막 배너·전조 자막(재설계 M3 J)
const ST_ACT: int = 0
const ST_DANGER: int = 1
const ST_OMEN: int = 2
const ST_DREAD: int = 3        # 다가옴(9:30 등): 자홍 줄 + 느린 페이드
const PRIO_EVENT: int = 2      # 일반 예고(정예·창귀·풀릴 기색 시범·흰 길 안내·상차림·작두 …)
const PRIO_ACT: int = 3        # 막(거리) 카드·00:01 이야기 카드
const PRIO_DANGER: int = 4     # 위험 예고(떼몰이·에워싸기) — 떠 있는 낮은 글을 바로 바꾼다
const PRIO_BOSS: int = 5       # 보스·큰 귀신·보스 전 정리·결말 — 떠 있는 낮은 글을 바로 바꾼다
const CQ_MAX: int = 5
const CENTER_OWNER: StringName = &"wave_center"
var _cq: Array[Dictionary] = []
var story_lane: Control = null            # 아래 이야기 줄(ui/story_lane 이 setup 에서 제 자신을 넣는다) — 번갈아 말한다
const LANE_WAIT: Array[float] = [99.0, 99.0, 99.0, 99.0, 1.5, 1.2]   # 순위별: 이야기 줄이 이만큼(초) 이하로 남았으면 끝까지 기다린다
const MARCH_AGAIN_SEC: float = 20.0
var _march_t: float = -100.0              # 지난 떼몰이 예고 시각(이어지면 오는 쪽을 말한다)
var _march_from: String = ""
var _msg_shut: bool = false               # 흑룡 처치 뒤: 새 글을 받지 않는다
var _cq_hidden: bool = false              # 이번 프레임: 더 높은 가운데 주인(레벨업·시련 큰 글)이 있어 그리지 않음
var _story_done: bool = false             # 00:01 이야기 카드를 띄웠나(실전만)
# 스테이지 게이트(waves_stage1.trials_enabled / possession_enabled, 재설계 M1): 꺼진 판에서는 막 카드 둘째 줄이
# 오지 않을 시련·합일을 약속하지 않게 바꾼다(데이터 문구 정리는 M3). "@subtitle" = 그 막의 subtitle_ko 를 쓴다.
const TODO_NO_TRIALS: Dictionary = {"geori_gamang_sansin": "@subtitle"}
const TODO_NO_HAPIL: Dictionary = {"geori_jakdu": "마지막 공세 — 끝까지 버티세요"}
var _trials_off: bool = false
var _hapil_off: bool = false
# ── 막 배너·전조 자막(재설계 M3 J)
const BN_SELF_DELAY: float = 0.3          # 데이터 배너를 스스로 띄우기 전 기다림(그 사이 waves 신호가 오면 그것을 쓴다)
var _bn: Array[Dictionary] = []           # {t, title, sub, style, sec, done}
var _bn_i: int = 0
var _bn_seen: Dictionary = {}             # 제목 → 띄운 시뮬 시각(같은 제목은 8초 안에 다시 띄우지 않는다)
var _log_q: PackedStringArray = PackedStringArray()   # 검사 로그 줄(autotest) — _process 에서 한 번에
var _boss_name_s1: String = ""            # waves_stage1.boss.name_ko(있으면 보스 예고 띠 제목으로)
var _bn_self: bool = true                 # Events.stage_banner 가 없을 때만 데이터 배너를 스스로 띄운다
var _omen_sig: bool = false               # Events.omen 이 있으면 wave_event 'omen' 은 무시(같은 사건이 두 길로 온다)
# ── 월드 예고/표지
var _warns: Array[Dictionary] = []        # {id, kind, t0, fire_at, geo, ang}
var _paths: Array[Dictionary] = []        # 발동 후 떼 진로 {origin, geo, t0, dur}
var _rings: Array[Dictionary] = []        # 발동 후 에워싸기 {center, geo, t0, dur}
var _guide: Dictionary = {}               # 고리 가이드 {t0, dur, handle}
var _flashes: Array[Dictionary] = []      # 대해원 등 원형 섬광 {c, r, t0, dur, col}
var _silence: Dictionary = {}
# ── 에워싸기 틈 문·화살(재설계 M3 반복 2, 패키지 O): 후처리(5) 위·위협 예고(7) 아래 follow_viewport 층(GATE_LAYER)에 그린다
#    → 몹·내 공격 위로 보이고, 밤 색보정·용 그림자에 묻히지 않으며, 자홍 예고·적 탄(7·9)은 그 위에 남는다.
const GATE_LAYER: int = 6
var _gate: Node2D
var _gate_drew: bool = false
var _vac: Dictionary = {}                 # 9:45 화면 정리 흡수 연출 {t0, vd}
var _saja_frames: Dictionary = {}         # anim -> Array[Texture2D]
var _saja_pivot: Dictionary = {}         # anim -> Vector2
var _qbuf: PackedInt32Array = PackedInt32Array()
# ── 글 칸(재설계 M5 반복 2 H). 자리는 고정 — 줄이 늘고 줄어도 글이 위아래로 튀지 않는다.
const CQ_HINT: int = 3         # push_msg 로 들어온 할 일·길잡이 한 줄
const PRIO_HINT: int = 1
const SLOT_LAYER: int = 6      # 후처리(5) 위, 위협 예고(7)·무당 덧그림(8)·적 탄(9) 아래
const SLOT_Y: int = 60
const SLOT_H2: int = 28        # 두 줄(제목 + 할 일) — 아래 끝 y 88
const SLOT_H1: int = 17        # 한 줄
const SLOT_MAX_W: int = 260
const SLOT_SEC: float = 2.6
const SLOT_BOTTOM: float = float(SLOT_Y + SLOT_H2)
const SLOT_A: float = 0.86          # 먹판 불투명도
const SLOT_A_THREAT: float = 0.38   # 위협이 밑에 있을 때(규칙 ≤ 0.45)
const SLOT_POLL: int = 4            # 밑을 다시 보는 간격(프레임)
# 흑룡 글(dragon_fight·p2·p3, M5 반복 2 리뷰 수정): 2.6초 안에 읽어야 하는 조작법인데 자홍 몸·예고(층 7)가 위로 지나가 못 읽었다 →
# 이 셋만 위협 층 위(10)의 불투명 판에 적고, 용 머리·몸이 덜 걸리는 쪽(위 칸 또는 이야기 줄 바로 위)에 앉는다. 떠 있는 동안 한 번만 옮긴다.
const SLOT_LAYER_BOSS: int = 10
const SLOT_Y_LOW: int = 284         # 아래 자리(아래 끝 312 — 이야기 줄 320 위)
const SLOT_A_BOSS: float = 0.94
const LANE_TOP: float = 316.0       # 아래 이야기 줄(y 320~340) 위 끝 − 4: 화면 가장자리 표지는 이 위에 앉는다
const ACT_FLASH_SEC: float = 0.8    # 막 붓 글 최대 시간
const ACT_FLASH_MOBS: int = 3       # 붓 글 밑에 있어도 되는 몹 수
const ACT_FLASH_Y: float = 118.0    # 붓 글 기준선
const FL_OFF: int = 0               # 칸에 그린다
const FL_ASK: int = 1               # 붓 글 자리 밑을 묻는 중(아직 안 그린다)
const FL_ON: int = 2                # 붓 글을 번쩍이는 중
const OL4: Array[Vector2] = [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1)]
## 글 칸에 글이 실제로 떠오른 순간(id) — 길잡이(ui/guide.gd)가 '본 것' 을 이때 저장한다. 줄에서 밀려 버려진 글은 안 본 것이다.
signal msg_started(id: String)
var _slot_on: bool = false
var _slot: Control = null
var _slot_cl: CanvasLayer = null
var _slot_low: bool = false               # 흑룡 글이 아래 자리에 있다
var _slot_moved: bool = false             # 이 글은 이미 한 번 옮겼다
var _slot_drew: bool = false
var _slot_a: float = SLOT_A
var _slot_hit: bool = false
var _slot_cyc: int = 0
var _slot_ask_fr: int = 0
var _dragon: DragonBoss = null            # 흑룡(머리·몸이 칸 밑에 오는지 읽기만)
var _slot_stat: PackedInt32Array = PackedInt32Array([0, 0, 0, 0, 0])   # 검사 집계: 띄운 글 · 그린 프레임 · 위협 겹친 프레임 · 붓 글 · 잘린 글


func _ready() -> void:
	_qbuf.resize(256)
	_tele = Data.get_value("waves_stage1", "telegraph", {})
	_pres = _tele.get("presenter", {})
	_glyphs = _tele.get("glyph_ko", {})
	if not Game.tutorial_mode:
		_trials_off = not TrialDirector.stage_flag("trials_enabled", true)
		_hapil_off = _trials_off or not TrialDirector.stage_flag("possession_enabled", true)
	_f_body = _font(F_BODY)
	_f_bold = _font(F_BOLD)
	_f_small = _font(F_SMALL)
	_f_big = _font(F_BIG)
	_f_brush = _font(F_BRUSH)
	_ground = Node2D.new()
	_ground.name = "WaveGround"
	_ground.z_index = -2
	add_child(_ground)
	_ground.draw.connect(_draw_ground)
	# 용 그림자 전조(Events.omen shadow_pass → 후처리 층 실루엣, M3 반복 2 패키지 O). I 의 시뮬 흩어짐에 그림을 붙인다.
	if not Game.tutorial_mode:
		var shadow: Node = DRAGON_SHADOW.new() as Node
		shadow.name = "DragonShadow"
		add_child(shadow)
		# 흑룡 연출(M4 N): 등장 3초·금줄·전환 하늘·처치 6초·보스 바. 용이 없는 판(--boss-id=boss_yeokryeo 등)에서는 신호가 없어 쉰다.
		var cine: Node = DRAGON_CINE.new() as Node
		cine.name = "DragonCinematics"
		add_child(cine)
		if Events.has_signal(&"dragon_entrance"):
			Events.dragon_entrance.connect(_on_dragon_entrance)
		if Events.has_signal(&"dragon_phase_changed"):
			Events.dragon_phase_changed.connect(_on_dragon_phase)
		_dr_prewarm_text()
	_over = Node2D.new()
	_over.name = "WaveOver"
	_over.z_index = 6
	add_child(_over)
	_over.draw.connect(_draw_over)
	_gate = ThreatLayer.make_layer(self, GATE_LAYER, "RingGates", false)
	_gate.draw.connect(_draw_gates)
	_slot_on = not Game.tutorial_mode and _trials_off
	if _slot_on:
		var sl: CanvasLayer = CanvasLayer.new()
		sl.name = "MsgSlot"
		sl.layer = SLOT_LAYER
		_slot_cl = sl
		add_child(sl)
		_slot = Control.new()
		_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_slot.set_anchors_preset(Control.PRESET_FULL_RECT)
		sl.add_child(_slot)
		_slot.draw.connect(_draw_slot)
	_layer = CanvasLayer.new()
	_layer.layer = 11
	add_child(_layer)
	_ui = Control.new()
	_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	_layer.add_child(_ui)
	_ui.draw.connect(_draw_ui)
	for a: String in ["appear", "bow_eup", "lead_procession", "float"]:
		var fr: Array[Texture2D] = SpriteLib.anim_frames(SAJA, a, "south")
		_saja_frames[a] = fr
		_saja_pivot[a] = _foot_pivot(fr)
	# 새 규격 저승사자(G3)는 float 만 있다 — 없는 동작은 float 로 대체(core 통합)
	for a2: String in ["appear", "bow_eup", "lead_procession"]:
		if (_saja_frames[a2] as Array).is_empty():
			_saja_frames[a2] = _saja_frames["float"]
			_saja_pivot[a2] = _saja_pivot["float"]
	Events.wave_warn.connect(_on_warn)
	Events.wave_event.connect(_on_event)
	Events.geori_changed.connect(_on_geori)
	Events.settlement_started.connect(_on_settlement)
	_boss_name_s1 = String(Data.get_value("waves_stage1", "boss.name_ko", ""))
	# 스테이지 1(시험 없는 판)은 보스 이름이 늘 흑룡(M4 전 자리 보스 역려의 문구도 흑룡으로 읽힌다)
	if _boss_name_s1 == "" and not bool(Data.get_value("waves_stage1", "trials_enabled", true)):
		_boss_name_s1 = String(Data.get_value("waves_stage1", "hud.boss_name_ko", UiCopy.BOSS_NAME))
	if not Game.tutorial_mode:
		_load_banners()
		_connect_banner_signals()


# ─── 막 배너·전조 자막(재설계 M3 J) ─────────────────────────────────────

## waves_stage1.banners[] 읽기(시각순). 키 이름이 조금 달라도 받는다: t|time_sec · title|title_ko|text · sub|sub_ko|subtitle_ko · style|kind|type.
func _load_banners() -> void:
	_bn.clear()
	_bn_i = 0
	var raw: Variant = Data.get_value("waves_stage1", "banners", [])
	if not (raw is Array):
		return
	for e: Variant in raw:
		if not (e is Dictionary):
			continue
		var d: Dictionary = _bn_norm(e)
		if String(d["title"]) == "" or float(d["t"]) < 0.0:
			continue
		var k: int = _bn.size()
		while k > 0 and float(_bn[k - 1]["t"]) > float(d["t"]):
			k -= 1
		_bn.insert(k, d)
	if Game.autotest and not _bn.is_empty():
		print("[ui] banners n=%d first=%s@%d" % [_bn.size(), String(_bn[0]["title"]), int(_bn[0]["t"])])


## 배너 사전 정규화 → {t, title, sub, style(ST_*), sec, done}
func _bn_norm(e: Dictionary) -> Dictionary:
	var t: float = -1.0
	for k: String in ["t", "time_sec", "time", "at"]:
		if e.has(k) and (e[k] is float or e[k] is int):
			t = float(e[k])
			break
	var title: String = ""
	for k: String in ["title", "title_ko", "text", "text_ko", "caption", "caption_ko"]:
		if e.has(k) and String(e[k]) != "":
			title = String(e[k])
			break
	var sub: String = ""
	for k: String in ["sub", "sub_ko", "subtitle", "subtitle_ko", "hint_ko", "line_ko"]:
		if e.has(k) and String(e[k]) != "":
			sub = String(e[k])
			break
	var st: String = ""
	for k: String in ["style", "kind", "type", "tone"]:
		if e.has(k) and String(e[k]) != "":
			st = String(e[k])
			break
	var sec: float = -1.0
	for k: String in ["sec", "dur", "duration_sec", "hold_sec"]:
		if e.has(k) and (e[k] is float or e[k] is int):
			sec = float(e[k])
			break
	return {"t": t, "title": title, "sub": sub, "style": _bn_style(st), "sec": sec, "done": false}


static func _bn_style(s: String) -> int:
	var k: String = s.to_lower()
	if k.contains("dread") or k.contains("approach"):
		return ST_DREAD
	if k.contains("danger") or k.contains("warn") or k.contains("threat"):
		return ST_DANGER
	if k.contains("omen") or k.contains("caption") or k.contains("whisper") or k.contains("story"):
		return ST_OMEN
	return ST_ACT


## waves 가 보내는 배너·전조 신호(있으면). 인자 수를 읽어 맞는 받이로 잇는다.
func _connect_banner_signals() -> void:
	_bn_self = not Events.has_signal(&"stage_banner")
	_omen_sig = Events.has_signal(&"omen")
	for sn: StringName in [&"stage_banner", &"banner", &"act_banner", &"omen_banner", &"banner_requested"]:
		if not Events.has_signal(sn):
			continue
		var n: int = _sig_argc(Events, sn)
		match n:
			1:
				Events.connect(sn, _on_bn_sig1)
			2:
				Events.connect(sn, _on_bn_sig2)
			3:
				Events.connect(sn, _on_bn_sig3)
			4:
				Events.connect(sn, _on_bn_sig4)
	# 전조 신호(Events.omen(kind, params) 등): params 에 자막(caption_ko·title_ko)이 실려 오면 전조 자막으로
	for sn2: StringName in [&"omen", &"dragon_omen", &"stage_omen"]:
		if Events.has_signal(sn2) and _sig_argc(Events, sn2) == 2:
			Events.connect(sn2, _on_omen_sig)


static func _sig_argc(obj: Object, sig: StringName) -> int:
	for s: Dictionary in obj.get_signal_list():
		if StringName(s.get("name", "")) == sig:
			return (s.get("args", []) as Array).size()
	return -1


func _on_bn_sig1(a: Variant) -> void:
	_on_bn_parts([a])


func _on_bn_sig2(a: Variant, b: Variant) -> void:
	_on_bn_parts([a, b])


func _on_bn_sig3(a: Variant, b: Variant, c: Variant) -> void:
	_on_bn_parts([a, b, c])


func _on_bn_sig4(a: Variant, b: Variant, c: Variant, d: Variant) -> void:
	_on_bn_parts([a, b, c, d])


## 신호 인자 → 배너: 사전은 그대로 합치고, 글은 순서대로 제목·부제·모양, 숫자는 버린다.
func _on_bn_parts(args: Array) -> void:
	var d: Dictionary = {}
	var strs: PackedStringArray = PackedStringArray()
	for a: Variant in args:
		if a is Dictionary:
			d.merge(a as Dictionary, true)
		elif a is String or a is StringName:
			strs.append(String(a))
		elif (a is float or a is int) and not d.has("sec"):
			d["sec"] = float(a)
	var keys: Array[String] = ["title", "sub", "style"]
	# 사전에 제목이 이미 있으면 글 하나는 모양(style)으로 본다(예: (StringName &"act", {title_ko …}))
	var has_title: bool = d.has("title") or d.has("title_ko") or d.has("text") or d.has("caption_ko")
	if has_title and strs.size() == 1:
		d["style"] = strs[0]
	else:
		for i in mini(strs.size(), 3):
			if not d.has(keys[i]):
				d[keys[i]] = strs[i]
	_on_banner_dict(d)


func _on_omen_sig(kind: Variant, params: Variant) -> void:
	if not (params is Dictionary):
		return
	var p: Dictionary = params
	if p.has("caption_ko") or p.has("title_ko") or p.has("title") or p.has("caption"):
		var d: Dictionary = p.duplicate()
		if not d.has("style"):
			d["style"] = "omen"
		_on_banner_dict(d)
	elif Game.autotest:
		_log_q.append("[ui] omen %s (no caption)" % String(kind))


## 신호로 온 배너 하나: 같은 데이터 항목(제목 같거나 시각 ±1.5초)을 '띄움'으로 표시하고 띄운다.
func _on_banner_dict(e: Dictionary) -> void:
	var d: Dictionary = _bn_norm(e)
	if String(d["title"]) == "":
		return
	var t: float = _now()
	for it: Dictionary in _bn:
		if bool(it["done"]):
			continue
		if String(it["title"]) == String(d["title"]) or absf(float(it["t"]) - t) <= 1.5:
			it["done"] = true
			if String(d["sub"]) == "":
				d["sub"] = it["sub"]
			if float(d["sec"]) <= 0.0:
				d["sec"] = it["sec"]
			break
	_push_act(String(d["title"]), String(d["sub"]), int(d["style"]), float(d["sec"]))


## 시각이 된 데이터 배너를 스스로 띄운다(BN_SELF_DELAY 뒤 — 그 사이 신호가 왔으면 건너뜀).
func _bn_step(t: float) -> void:
	if not _bn_self:
		return
	while _bn_i < _bn.size() and t >= float(_bn[_bn_i]["t"]) + BN_SELF_DELAY:
		var it: Dictionary = _bn[_bn_i]
		_bn_i += 1
		if bool(it["done"]):
			continue
		it["done"] = true
		# 너무 늦게 지난 것(이어하기·빨리 감기로 5초 넘게 지남)은 버린다
		if t - float(it["t"]) > 5.0:
			continue
		_push_act(String(it["title"]), String(it["sub"]), int(it["style"]), float(it["sec"]))


## 막 배너·전조 자막을 가운데 글 줄에 넣는다. 위험 = PRIO_DANGER(떠 있는 낮은 글을 바꾼다), 막·전조 = PRIO_ACT.
func _push_act(title: String, sub: String, style: int, sec: float) -> void:
	var t: float = _now()
	if _bn_seen.has(title) and t - float(_bn_seen[title]) < 8.0:
		return
	_bn_seen[title] = t
	if _slot_on:
		# 자막(caption)·다가옴(dread)은 화면 아래 이야기 줄(ui/story_lane)이 말한다 — 위쪽에는 띄우지 않는다. 신호(음악 긴장)는 그대로 간다.
		if style != ST_OMEN and style != ST_DREAD:
			_cq_push({"kind": CQ_ACT, "prio": PRIO_ACT, "id": "act", "title": title, "hint": sub, "style": style, "glyph": "막",
				"accent": K.THREAT if style == ST_DANGER else HW, "t0": -1.0, "dur": SLOT_SEC, "fl": FL_ASK if style == ST_ACT else FL_OFF, "w": -1})
		if Game.autotest:
			_log_q.append("[ui] banner t=%.1f style=%d '%s'" % [t, style, title])
		return
	var dur: float = sec
	if dur <= 0.0:
		dur = _pf("omen_banner_sec", 3.4) if (style == ST_OMEN or style == ST_DREAD) else _pf("act_banner_sec", 2.4)
	var prio: int = PRIO_DANGER if (style == ST_DANGER or style == ST_DREAD) else PRIO_ACT
	_cq_push({"kind": CQ_ACT, "prio": prio, "title": title, "sub": sub, "style": style, "t0": -1.0, "dur": dur})
	if Game.autotest:
		_log_q.append("[ui] banner t=%.1f style=%d '%s'" % [t, style, title])


## 스테이지 1: 자리 보스 이름 '역려'가 든 예고 글을 흑룡으로(받침에 맞게 조사도). 연습 굿판·이름 없음이면 그대로.
func _s1_name(s: String) -> String:
	if _boss_name_s1 == "" or Game.tutorial_mode or not s.contains("역려"):
		return s
	var n: String = _boss_name_s1
	var bat: bool = UiCopy.eul(n).ends_with("을")      # 받침 있음
	s = s.replace("역병 귀신 역려", n)
	s = s.replace("역려가", UiCopy.iga(n)).replace("역려를", UiCopy.eul(n))
	s = s.replace("역려는", n + ("은" if bat else "는")).replace("역려와", n + ("과" if bat else "와"))
	s = s.replace("역려로", n + ("으로" if bat else "로"))
	return s.replace("역려", n)


## 이번 판 보스가 흑룡인가(M4). species 를 주면 그것으로, 아니면 디렉터의 boss_species·용 노드로.
func _is_dragon(species: Variant = null) -> bool:
	if Game.tutorial_mode:
		return false
	var sp: String = String(species) if species != null and String(species) != "" else ""
	if sp == "" and director != null:
		sp = String(director.get("boss_species"))
	if sp.contains("heukryong"):
		return true
	var em: Node = Game.enemies
	return em != null and em.get_node_or_null(^"Bigs/Dragon") != null


## 흑룡 문구(boss_heukryong.json, 없으면 기본값).
func _dr_copy(path: String, def: String) -> String:
	var v: Variant = Data.get_value("boss_heukryong", path, def)
	return String(v) if v is String and String(v) != "" else def


## 흑룡 판 띠 글자를 판 시작에 한 번 재 둔다(M4 반복 2 D): 글꼴은 처음 재는 (글, 크기)마다 글자 모양 짓기·글리프 굽기를 한다 —
## 등장 4단계 처리기(시뮬 틱 안)의 _push_banner 에서 0.47ms 가 났다. 같은 (글꼴, 글, 크기)를 미리 재면 그리기·재기가 캐시를 쓴다.
func _dr_prewarm_text() -> void:
	if not String(Data.get_value("waves_stage1", "boss.id", "")).contains("heukryong"):
		return
	if _f_big != null:
		_f_big.get_string_size(_dr_copy("cine.fight_title_ko", "금줄 안에서 맞서세요"), HORIZONTAL_ALIGNMENT_LEFT, -1, 15)
		if _boss_name_s1 != "":
			_f_big.get_string_size(_boss_name_s1, HORIZONTAL_ALIGNMENT_LEFT, -1, 15)
	if _f_body != null:
		_f_body.get_string_size(_dr_copy("cine.fight_hint_ko", "자홍빛이 번지면 비켜서세요"), HORIZONTAL_ALIGNMENT_LEFT, -1, 12)
		_f_body.get_string_size(_dr_copy("cine.warn_hint_ko", "용이 내려와요"), HORIZONTAL_ALIGNMENT_LEFT, -1, 12)
		_f_body.get_string_size(_dr_copy("cine.p2_hint_ko", "땅의 그림자를 피하세요"), HORIZONTAL_ALIGNMENT_LEFT, -1, 12)
		_f_body.get_string_size(_dr_copy("cine.p3_hint_ko", "조이면 금빛 틈으로 가세요"), HORIZONTAL_ALIGNMENT_LEFT, -1, 12)
	if _f_big != null:
		_f_big.get_string_size(_dr_copy("cine.p2_title_ko", "흑룡이 하늘로 올랐다"), HORIZONTAL_ALIGNMENT_LEFT, -1, 15)
		_f_big.get_string_size(_dr_copy("cine.p3_title_ko", "흑룡이 불타오른다"), HORIZONTAL_ALIGNMENT_LEFT, -1, 15)
	if _f_bold != null:
		_f_bold.get_string_size(String(_glyphs.get("dragon", "룡")), HORIZONTAL_ALIGNMENT_LEFT, -1, 12)
	if _f_brush != null:
		for b: Variant in Data.get_value("waves_stage1", "banners", []):
			if b is Dictionary and String((b as Dictionary).get("style", "")) == "act":
				_f_brush.get_string_size(String((b as Dictionary).get("title_ko", "")), HORIZONTAL_ALIGNMENT_LEFT, -1, 32)


## 흑룡 등장 4단계(싸움 시작): 이름 글이 걷힌 뒤 한 번 — 어디서 싸우고 무엇을 피하는지(보스 띠 자리, 옛 '살이 낀 흑룡' 띠 대신).
func _on_dragon_entrance(stage: int, _p: Dictionary) -> void:
	if stage == 4:
		_dr_fight_pending = true   # 띠 짓기(글 재기·무기 조회)는 다음 _process 에서 — 시뮬 틱 안 처리기에서 0.2~0.47ms 였다(M4 반복 2 D)


## 흑룡 전환(페이즈 2·3 시작, 시뮬 틱 안 신호): 짧은 띠 한 줄 — 무엇이 바뀌었고 무엇을 보는지(재설계 M4 반복 2 심사 9:
## P1 과 P2 가 같은 몸이라 전환이 비늘 구슬 말고는 화면에 안 남았다). 띠 짓기는 다음 _process 에서(처리기 시간).
func _on_dragon_phase(ph: int, _r: float) -> void:
	if ph == 2 or ph == 3:
		_dr_phase_pending = ph
	elif ph == 9 and _slot_on:
		# 처치: 남은 글을 모두 거두고 판이 끝날 때까지 새 글도 받지 않는다 — 흰 용이 오르는 자리(화면 위)에 안내가 겹치지 않게
		_msg_shut = true
		_dr_phase_pending = 0
		_dr_fight_pending = false
		_cq.clear()
		_center_release()


func _push_dragon_phase(ph: int) -> void:
	_dr_phase_pending = 0
	if ph == 2:
		_push_banner("dragon_p2", _dr_copy("cine.p2_title_ko", "흑룡이 하늘로 올랐다"), _dr_copy("cine.p2_hint_ko", "땅의 그림자를 피하세요"), 2.6, -1.0, true)
	elif ph == 3:
		_push_banner("dragon_p3", _dr_copy("cine.p3_title_ko", "흑룡이 불타오른다"), _dr_copy("cine.p3_hint_ko", "조이면 금빛 틈으로 가세요"), 2.6, -1.0, true)


func _push_dragon_fight() -> void:
	_dr_fight_pending = false
	_push_banner("dragon_fight", _dr_copy("cine.fight_title_ko", "금줄 안에서 맞서세요"), _dr_copy("cine.fight_hint_ko", "자홍빛이 번지면 비켜서세요"),
		3.2, -1.0, true)


## HUD 상단 묶음 아래 끝(없으면 60).
func _hud_bottom() -> float:
	var rr: Node = Game.run_root
	var hud: Object = rr.get("hud") if rr != null else null
	if hud != null and hud.has_method(&"top_bottom"):
		return float(hud.call(&"top_bottom"))
	return 60.0


func _font(p: String) -> Font:
	var f: FontFile = load(p) as FontFile
	if f != null and f.antialiasing != TextServer.FONT_ANTIALIASING_NONE:
		f.antialiasing = TextServer.FONT_ANTIALIASING_NONE
	return f


func _foot_pivot(fr: Array[Texture2D]) -> Vector2:
	if fr.is_empty():
		return Vector2(32, 58)
	var im: Image = fr[0].get_image()
	if im == null:
		return Vector2(fr[0].get_width() / 2, fr[0].get_height() - 6)
	var r: Rect2i = im.get_used_rect()
	return Vector2(im.get_width() / 2, r.end.y - 1)


func _pf(key: String, d: float) -> float:
	return float(_pres.get(key, d))


func _now() -> float:
	return Game.time_sec()


func _player_px() -> Vector2:
	var p: Player = Game.player as Player
	if p == null:
		return Vector2.ZERO
	return p.render_pos


# ─── 신호 → 상태 ───────────────────────────────────────────────────────

## 예고 띠 강조색(재설계 M3 J · 04 §2 'HUD 자홍은 보스·위험 경고에만'): 위험 = 자홍, 좋은 것 = 금, 안내 = 한지, 그 밖 = 주.
func _accent(id: String) -> Color:
	match id:
		"evt_sangcharim", "hapil", "sm_jakdu_last_procession", "daehaewon", "saja_bow", "boss_resolved_haewon":
			return HW
		"evt_pullil_demo", "ring_guide", "boss_form_han", "pre_clear":
			return HJ
		"evt_ttemolli", "evt_ewossagi", "evt_changgwi_haengnyeol", "elite", "midboss", "boss", "boss_form_sal", "sal_lump", "dragon_fight", \
				"dragon_p2", "dragon_p3":
			return K.THREAT
	if _is_danger_id(id):
		return K.THREAT
	if id.contains("talisman") or id.contains("chest") or id.contains("vacuum") or id.contains("box"):
		return HW
	return JK


## 위험 예고 id(떼·포위·행진·불씨 — 새 이벤트 이름도 받는다)
static func _is_danger_id(id: String) -> bool:
	return id.contains("ttemolli") or id.contains("ewossagi") or id.contains("march") or id.contains("swarm") \
		or id.contains("fire") or id.contains("encircle")


## 예고 띠를 가운데 글 줄에 넣는다. 순위는 id 로 정한다(_prio_of) — 예전 front 인자(앞에 끼우기)는 순위가 대신한다.
func _push_banner(id: String, title: String, hint: String, dur: float, fire_at: float = -1.0, _front: bool = false) -> void:
	if title == "":
		return
	title = _s1_name(title)
	hint = _s1_name(hint)
	if _slot_on:
		_slot_banner(id, title, hint, dur, fire_at)
		return
	# 흰 무기가 없는 판엔 '흰 무기 곁으로'가 맞지 않는다 — 고르면 풀 수 있다고 알린다(telegraph.events[id].hint_nowhite_ko)
	var nw: String = String(((_tele.get("events", {}) as Dictionary).get(id, {}) as Dictionary).get("hint_nowhite_ko", ""))
	if nw != "" and not _owns_white():
		hint = nw
	var tw: float = _f_big.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x if _f_big != null else 120.0
	var hw: float = _f_body.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x if _f_body != null and hint != "" else 0.0
	var w: float = clampf(maxf(tw + 28.0, hw) + 40.0, 160.0, _pf("banner_max_w", 560.0))
	var gl: String = String(_glyphs.get(id, ""))
	if (id == "boss" or id == "dragon_fight" or id == "dragon_p2" or id == "dragon_p3") and _is_dragon():
		gl = String(_glyphs.get("dragon", "룡"))   # 흑룡 판: 자리 보스(역려)의 '역' 대신
	var b: Dictionary = {"kind": CQ_BANNER, "prio": _prio_of(id), "id": id, "title": title, "hint": hint, "glyph": gl,
		"accent": _accent(id), "t0": -1.0, "dur": dur, "fire_at": fire_at, "w": int(w)}
	_cq_push(b)


## 예고·전환 띠를 글 칸으로. 글은 UiCopy.SLOT 의 짧은 말이 먼저(없으면 데이터 문구). 글 재기는 뜰 때 _process 에서(시뮬 틱 안 처리기 시간).
func _slot_banner(id: String, title: String, hint: String, dur: float, fire_at: float) -> void:
	var sh: Array = UiCopy.SLOT.get(id, [])
	if sh.size() >= 2:
		title = String(sh[0]) if String(sh[0]) != "" else title
		hint = String(sh[1])
	if id == "midboss":
		# 이 상자가 정말 진화를 주는지 상자와 같은 규칙으로 보고 말한다(hud.box_evolves)
		hint = UiCopy.MB_WIN_EVO if _hud_says(&"box_evolves", 2) else UiCopy.MB_WIN_BOX
	elif id == "elite":
		if _hud_says(&"box_evolves", 0):
			hint = UiCopy.ELITE_EVO
	elif id == "evt_ttemolli" and _march_from != "":
		hint = _march_from
	elif id == "midboss_exit":
		hint = UiCopy.MB_LEFT_BOX if _hud_says(&"midboss_left_box", -1) else ""
	var gl: String = String(_glyphs.get("dragon", "룡")) if (id == "boss" or id.begins_with("dragon_")) and _is_dragon() else String(_glyphs.get(id, ""))
	_cq_push({"kind": CQ_BANNER, "prio": _slot_prio(id), "id": id, "title": title, "hint": hint, "glyph": gl, "accent": _accent(id), "t0": -1.0,
		"dur": minf(dur, SLOT_SEC), "fire_at": fire_at, "fl": FL_OFF, "w": -1})


## 글 칸에 한 줄 넣기(HUD 할 일·길잡이 힌트가 부른다). level: 1 힌트 · 2 알림 · 3 막 · 4 전환 · 5 지금 피할 것. 같은 id 는 하나만 줄을 선다.
## 글 칸이 없는 판(연습 굿판)이면 false — 부른 쪽이 옛 자리에 그린다.
func push_msg(id: String, title: String, hint: String = "", level: int = PRIO_HINT, glyph: String = "", sec: float = SLOT_SEC) -> bool:
	if not _slot_on or title == "":
		return _slot_on
	_cq_push({"kind": CQ_HINT, "prio": clampi(level, PRIO_HINT, PRIO_BOSS), "id": id, "title": title, "hint": hint, "glyph": glyph,
		"accent": K.THREAT if level >= PRIO_BOSS else (HW if level >= PRIO_EVENT else HJ2), "t0": -1.0, "dur": minf(sec, SLOT_SEC), "fl": FL_OFF, "w": -1})
	return true


## 이미 지난 일이 된 글을 거둔다(떠 있으면 0.2초에 사라지고, 기다리는 중이면 뺀다).
func drop_msg(id: String) -> void:
	for i in range(_cq.size() - 1, -1, -1):
		if String(_cq[i].get("id", "")) != id:
			continue
		var t0: float = float(_cq[i]["t0"])
		if t0 < 0.0:
			_cq.remove_at(i)
		else:
			_cq[i]["dur"] = minf(float(_cq[i]["dur"]), Game.time_sec() - t0 + 0.2)


## 신령의 시험(스테이지 1, 재설계 M6)이 시작된다: 떠 있거나 기다리는 글을 모두 비운다 — 예고는 하나만("산신이 내려온다", deities/trial_hud).
func clear_for_trial() -> void:
	if not _slot_on or _cq.is_empty():
		return
	if Game.autotest:
		for it: Dictionary in _cq:
			_log_q.append("[ui] slot_clear id=%s why=trial" % String(it.get("id", "")))
	_cq.clear()
	_center_release()


## 시험 동안 글 칸은 시험 글(st_*)만 받는다: 귀신 떼 이야기(위험·상자·진화·힌트)는 지금 화면에 없는 일이다.
func _trial_holds(id: String) -> bool:
	var rr: Node = Game.run_root
	var td: TrialDirector = (rr.get("trials") as TrialDirector) if rr != null else null
	return td != null and td.st_live and not id.begins_with("st_")


func _hud_says(fn: StringName, arg: int) -> bool:
	var rr: Node = Game.run_root
	var hud: Object = rr.get("hud") if rr != null else null
	if hud == null or not hud.has_method(fn):
		return false
	return bool(hud.call(fn, arg)) if arg >= 0 else bool(hud.call(fn))


## 글 칸의 순위: 지금 피할 것(5: 떼·포위) > 전환(4: 강철이·흑룡·정리) > 막(3) > 알림(2: 정예·상자 귀신) > 힌트(1).
func _slot_prio(id: String) -> int:
	var p: int = _prio_of(id)
	if p == PRIO_DANGER:
		return PRIO_BOSS
	return PRIO_DANGER if p == PRIO_BOSS else p


## 가운데 글 순위(id → PRIO_*).
func _prio_of(id: String) -> int:
	match id:
		"boss", "midboss", "boss_form_han", "boss_form_sal", "pre_clear", "boss_resolved_haewon", "boss_resolved_toechi", \
				"saja_bow", "sal_geodum", "timeout", "sal_lump", "dragon_fight", "dragon_p2", "dragon_p3":
			return PRIO_BOSS
		"evt_ttemolli", "evt_ewossagi":
			return PRIO_DANGER
	if _is_danger_id(id):
		return PRIO_DANGER
	return PRIO_EVENT


## 줄 세우기: 떠 있는 글([0], t0 ≥ 0) 뒤에서 순위가 높은 것부터(같은 순위는 들어온 순). 넘치면 맨 뒤(가장 낮은 것)를 버린다.
func _cq_push(item: Dictionary) -> void:
	if _msg_shut:
		return
	if _slot_on and _trial_holds(String(item.get("id", ""))):
		if Game.autotest:
			_log_q.append("[ui] slot_hold id=%s why=trial" % String(item.get("id", "")))
		return
	item["q"] = _now()
	item["t0"] = -1.0
	if _slot_on:
		# 같은 일을 말하는 글은 하나만: 떠 있으면 그대로 두고, 기다리는 중이면 새 글로 바꾼다
		for i in range(_cq.size() - 1, -1, -1):
			if String(_cq[i].get("id", "")) != String(item.get("id", "")):
				continue
			if float(_cq[i]["t0"]) >= 0.0 and String(_cq[i]["title"]) == String(item["title"]) and String(_cq[i].get("hint", "")) == String(item.get("hint", "")):
				return
			if float(_cq[i]["t0"]) < 0.0:
				_cq.remove_at(i)
	var start: int = 1 if (not _cq.is_empty() and float(_cq[0]["t0"]) >= 0.0) else 0
	var k: int = _cq.size()
	while k > start and int(_cq[k - 1]["prio"]) < int(item["prio"]):
		k -= 1
	_cq.insert(k, item)
	while _cq.size() > CQ_MAX:
		_cq.pop_back()


## 가운데 슬롯을 순위 prio 로 쥔다. 다른 주인이 같거나 높은 순위로 쥐고 있으면 false(그동안 그리지 않는다).
func _center_take(prio: int, sec: float) -> bool:
	if not Juice.has_method(&"claim_center"):
		return true
	var cur: StringName = StringName(Juice.call(&"center_current")) if Juice.has_method(&"center_current") else &""
	if _slot_on and cur != &"" and cur != CENTER_OWNER and int(Juice.get(&"center_prio")) < PRIO_ACT:
		return true      # 글 칸은 제자리가 따로 있다 — 붓 추임새·고리 글(0~1)과 다투지 않는다. 레벨업·용 이름 글(3~)에는 비킨다
	if cur != &"" and cur != CENTER_OWNER and int(Juice.get(&"center_prio")) >= prio:
		return false
	return bool(Juice.call(&"claim_center", CENTER_OWNER, prio, sec))


func _center_release() -> void:
	if Juice.has_method(&"release_center"):
		Juice.call(&"release_center", CENTER_OWNER)


## 막 카드를 띄우면 안 되는 때(시련 예고~해결·합일 — 시련 안내판과 겹침 방지, 리드 11-24). 시련이 꺼진 판은 늘 false.
func _trial_blocks_card() -> bool:
	var rr: Node = Game.run_root
	var td: TrialDirector = (rr.get("trials") as TrialDirector) if rr != null else null
	return td != null and ((td.ph >= TrialDirector.Ph.OMEN and td.ph <= TrialDirector.Ph.RESOLVE) or td.ph >= TrialDirector.Ph.HAPIL_OMEN)


## 매 프레임 가운데 글 줄: 만료 → 묵은 것 버림 → 높은 순위 끼어들기 → 다음 글 시작 → 슬롯 유지.
func _cq_step(t: float) -> void:
	# 1) 떠 있는 글 만료
	if not _cq.is_empty() and float(_cq[0]["t0"]) >= 0.0 and t - float(_cq[0]["t0"]) > float(_cq[0]["dur"]):
		_cq.pop_front()
		_center_release()
	# 2) 기다리던 글 중 묵은 것: 발동 1초 뒤까지 못 뜬 예고 · card_wait_max_sec 넘게 기다린 카드 · 시련 중 카드
	var wait_max: float = _pf("card_wait_max_sec", 6.0)
	for k in range(_cq.size() - 1, -1, -1):
		var it: Dictionary = _cq[k]
		if float(it["t0"]) >= 0.0:
			continue
		if int(it["kind"]) == CQ_BANNER or int(it["kind"]) == CQ_HINT:
			var fa: float = float(it.get("fire_at", -1.0))
			if (fa > 0.0 and t > fa + 1.0) or (fa <= 0.0 and t - float(it["q"]) > wait_max + 2.0):
				_cq.remove_at(k)
		elif t - float(it["q"]) > wait_max or _trial_blocks_card():
			_cq.remove_at(k)
	# 3) 끼어들기: 위험·보스(PRIO_DANGER 이상)가 떠 있는 낮은 글을 바로 바꾼다. 밀린 띠는 남은 시간으로 다시 줄을 선다(1초 미만·카드는 버림).
	var cut_in: int = PRIO_ACT if _slot_on else PRIO_DANGER      # 글 칸 판: 막 글도 힌트·알림을 바꾼다
	if _cq.size() >= 2 and float(_cq[0]["t0"]) >= 0.0 and int(_cq[1]["prio"]) >= cut_in and int(_cq[1]["prio"]) > int(_cq[0]["prio"]) \
			and not _lane_holds(int(_cq[1]["prio"])):
		var cur: Dictionary = _cq.pop_front()
		var left: float = float(cur["dur"]) - (t - float(cur["t0"]))
		_center_release()
		if (int(cur["kind"]) == CQ_BANNER or _slot_on) and left > 1.0:
			cur["dur"] = left
			if _slot_on:
				cur["fl"] = FL_OFF      # 밀린 막 글은 붓 글 없이 칸에서 잇는다
			_cq_push(cur)
	# 4) 다음 글 시작(카드는 min_t 이후). 예고 띠가 기다린 만큼 유지 시간을 줄인다(발동 시각에 맞춰 닫히게, 최소 1.6초).
	if not _cq.is_empty() and float(_cq[0]["t0"]) < 0.0:
		var nx: Dictionary = _cq[0]
		var can_start: bool = true
		if int(nx["kind"]) == CQ_CARD:
			can_start = t >= float(nx.get("min_t", Data.num("waves_stage1", "runtime.geori_card_min_time_sec", 3.0)))
		if _slot_on and Juice.center_busy(PRIO_ACT) and Juice.center_current() != CENTER_OWNER:
			can_start = false       # 레벨업·용 이름 글이 걷힌 뒤에 시작한다(보이지 않는 동안 시간이 흐르지 않게)
		if _slot_on and can_start and _lane_holds(int(nx["prio"])):
			can_start = false       # 아래 이야기 줄이 말하는 중 — 한 번에 한 목소리
		if can_start and _center_take(int(nx["prio"]), float(nx["dur"])):
			nx["t0"] = t
			var waited: float = t - float(nx["q"])
			if int(nx["kind"]) == CQ_BANNER and float(nx.get("fire_at", -1.0)) > 0.0 and waited > 0.05:
				nx["dur"] = maxf(1.6, float(nx["dur"]) - waited)
			if _slot_on:
				_slot_begin(nx, t)
	# 5) 떠 있는 동안 슬롯 유지(더 높은 주인이 있으면 숨김 — 시간은 흐른다)
	_cq_hidden = false
	if not _cq.is_empty() and float(_cq[0]["t0"]) >= 0.0:
		var rem: float = float(_cq[0]["dur"]) - (t - float(_cq[0]["t0"]))
		_cq_hidden = not _center_take(int(_cq[0]["prio"]), maxf(0.05, rem))


## 지금 떠 있는(그려지는) 가운데 글의 종류. 없거나 숨김이면 -1.
func _cq_showing() -> int:
	if _cq.is_empty() or _cq_hidden or float(_cq[0]["t0"]) < 0.0:
		return -1
	return int(_cq[0]["kind"])


func _on_warn(id: StringName, in_sec: float, p: Dictionary) -> void:
	var t: float = _now()
	var sid: String = String(id)
	var title: String = String(p.get("title_ko", ""))
	var nm_ko: String = String(p.get("name_ko", ""))
	if (sid == "elite" or sid == "midboss") and nm_ko != "" and not title.contains(nm_ko):
		title = "%s · %s" % [title, nm_ko]
	# 스테이지 1 보스 예고: 데이터 보스 이름(흑룡)이 있으면 그것(자리 보스의 '역병 귀신 역려' 문구 대신)
	if sid == "boss" and _boss_name_s1 != "" and not Game.tutorial_mode:
		title = _boss_name_s1
	var big: bool = sid == "midboss" or sid == "boss"
	var hint: String = String(p.get("hint_ko", ""))
	var dur: float = maxf(in_sec + 1.2, _pf("banner_hold_sec", 3.2))
	if sid == "boss" and _is_dragon():
		# 흑룡(M4): 정적 전에 짧게 — 등장(그림자·이름) 3초와 겹치지 않게 일찍 걷는다. 금줄은 금빛이라 '흰 줄' 대신 용 문구.
		hint = _dr_copy("cine.warn_hint_ko", "용이 내려와요")
		dur = in_sec + 0.8
	if _slot_on and sid == "evt_ttemolli":
		# 떼가 이어질 때(7:00 세 번) 같은 말 대신 이번에 오는 쪽을 말한다
		_march_from = _came_from(p.get("dirs", null)) if t - _march_t < MARCH_AGAIN_SEC else ""
		_march_t = t
	_push_banner(sid, title, hint, dur, t + in_sec, big)
	_warns.append({"id": id, "kind": p.get("kind", &"point"), "t0": t, "fire_at": t + in_sec, "geo": p,
		"ang": float(p.get("ang", 0.0))})


## 떼가 오는 쪽(첫 묶음의 진행 방향 반대)의 말. 모르면 "".
static func _came_from(dirs: Variant) -> String:
	if not (dirs is PackedVector2Array) or (dirs as PackedVector2Array).is_empty():
		return ""
	var f: Vector2 = -(dirs as PackedVector2Array)[0]
	if absf(f.x) >= absf(f.y):
		return UiCopy.MARCH_FROM[0] if f.x < 0.0 else UiCopy.MARCH_FROM[1]
	return UiCopy.MARCH_FROM[2] if f.y < 0.0 else UiCopy.MARCH_FROM[3]


func _on_event(id: StringName, p: Dictionary) -> void:
	var t: float = _now()
	var sid: String = String(id)
	# 발동 → 해당 예고 제거
	for k in range(_warns.size() - 1, -1, -1):
		if _warns[k]["id"] == id:
			_warns.remove_at(k)
	match sid:
		"evt_ttemolli", "evt_changgwi_haengnyeol":
			_paths.append({"origin": p.get("origin", Vector2.ZERO), "geo": p, "t0": t, "dur": _pf("after_fire_path_sec", 4.0)})
		"evt_ewossagi":
			var R: float = float(p.get("radius_px", 288.0))
			var v: float = maxf(1.0, float(p.get("shrink_px", 25.6)))
			_rings.append({"center": p.get("origin", Vector2.ZERO), "geo": p, "t0": t,
				"dur": (R - float(p.get("stop_px", 96.0))) / v + 0.5})
		"evt_pullil_demo":
			if t < 45.0:
				_push_banner(sid, String(p.get("title_ko", "")), String(p.get("hint_ko", "")), 3.6)
		"evt_sangcharim":
			_push_banner(sid, String(p.get("title_ko", "")), String(p.get("hint_ko", "")), 5.0, -1.0, true)
		"ring_guide_dotted_circle":
			var tx: Dictionary = (_tele.get("scripted", {}) as Dictionary).get("ring_guide", {})
			_push_banner("ring_guide", String(tx.get("title_ko", "")), String(tx.get("hint_ko", "")), 5.0)
			_guide = {"t0": t, "dur": _pf("ring_guide_sec", 8.0), "r": float(p.get("radius", _pf("ring_guide_radius_u", 3.0))) * K.UNIT_PX}
		"hapil":
			pass  # 합일 호명·형태 큰 글씨는 deities(trial_hud)가 그린다 — 예고 띠를 겹쳐 올리지 않는다
		"sm_jakdu_last_procession", "jakdu_ganglim", "pre_clear":
			# pre_clear 처럼 디렉터가 문구를 싣지 않는 발동은 telegraph.scripted[id] 로 채운다
			var txs: Dictionary = (_tele.get("scripted", {}) as Dictionary).get(sid, {})
			_push_banner(sid, String(p.get("title_ko", txs.get("title_ko", ""))), String(p.get("hint_ko", txs.get("hint_ko", ""))),
				3.6, -1.0, true)
			if sid == "pre_clear":
				_vac = {"t0": t, "vd": maxf(0.0, Data.num("waves_stage1", "boss.pre_clear_rule.vacuum_delay_sec", 0.8))}
			if sid == "jakdu_ganglim":
				_play_vfx(&"vfx_jakdu_blades", _sim_player(), 1)   # M7 날 시트 1배(배율 금지)
		"jakdu_pulse":
			var jvp: VfxPlayer = Game.vfx as VfxPlayer
			if jvp != null:
				jvp.play(&"vfx_jakdu_shockwave", p.get("pos", _sim_player()), 0.0, 1.0, {"value": float(p.get("radius_px", 4.5 * K.UNIT_PX))})   # M7 사다리 1배: 그림 끝 = 판정 반경
			if int(p.get("index", 0)) == 1:
				Juice.feedback(2, p.get("pos", Vector2.ZERO), 0.5)
		"daehaewon":
			var sc: Dictionary = (_tele.get("scripted", {}) as Dictionary).get("dwitjeon_bind", {})
			var bound: int = int(p.get("bound", 3))
			var title: String = String(sc.get("title_ko", "대해원"))
			if bound >= 7:
				title += " — 얼씨구!"
			_push_banner("daehaewon", title, String(sc.get("hint_ko", "")).replace("{n}", str(bound)), 2.6, -1.0, true)
			_flashes.append({"c": p.get("centroid", Vector2.ZERO), "r": float(p.get("radius_px", 120.0)), "t0": t,
				"dur": _pf("daehaewon_ring_sec", 0.6), "col": BK})
			Juice.flash(BK, 0.30, 0.10)
			Juice.feedback(3, p.get("centroid", Vector2.ZERO), 0.6)
		"boss_silence":
			_silence = {"t0": t, "dur": float(p.get("sec", 2.0)) + 0.4}
		"boss_resolved":
			if _is_dragon():
				return  # 흑룡: 처치 연출(DragonCinematics)이 "굿이 끝났다"를 띄운다
			var key: String = "boss_resolved_haewon" if p.get("kind", &"") == K.KIND_HAEWON else "boss_resolved_toechi"
			var tx2: Dictionary = (_tele.get("scripted", {}) as Dictionary).get(key, {})
			_push_banner(key, String(tx2.get("title_ko", "")), String(tx2.get("hint_ko", "")), 3.0, -1.0, true)
		"boss":
			if _is_dragon(p.get("species", &"")):
				return  # 흑룡: 등장 이름 글(DragonCinematics) 뒤 싸움 시작 띠는 _on_dragon_entrance(4)가 띄운다
			# 기운의 결과: 굿판의 기운(넋 비율·살기)이 이 손님의 얼굴을 정했다 — 선택이 보스를 바꾼다는 것을 보스 등장 때 말한다
			var fk: String = "boss_form_%s" % String(p.get("form", &"han"))
			var txf: Dictionary = (_tele.get("scripted", {}) as Dictionary).get(fk, {})
			_push_banner(fk, String(txf.get("title_ko", "")), String(txf.get("hint_ko", "")), 4.6, -1.0, true)
		"midboss_exit", "sal_lump":
			var tx3: Dictionary = (_tele.get("scripted", {}) as Dictionary).get(sid, {})
			_push_banner(sid, String(tx3.get("title_ko", "")), String(tx3.get("hint_ko", "")), 3.2, -1.0, sid == "sal_lump")
		"banner", "act_banner", "stage_banner", "omen_caption", "caption":
			# 재설계 M3 J: waves 가 wave_event 로 보내는 막 배너·전조 자막
			var bd: Dictionary = p.duplicate()
			if sid == "omen_caption" or sid == "caption":
				if not bd.has("style"):
					bd["style"] = "omen"
			_on_banner_dict(bd)
		"omen":
			if not _omen_sig and p.has("caption_ko") or p.has("title_ko") or p.has("title"):
				var od: Dictionary = p.duplicate()
				if not od.has("style"):
					od["style"] = "omen"
				_on_banner_dict(od)
		"elite":
			pass


func _on_settlement(r: StringName, p: Dictionary) -> void:
	# enemies(bigs) 저승사자가 낸 신호에는 문구가 없다 → telegraph.scripted[route] 로 채운다
	var tx: Dictionary = (_tele.get("scripted", {}) as Dictionary).get(String(r), {})
	var title: String = String(p.get("title_ko", tx.get("title_ko", "")))
	var hint: String = String(p.get("hint_ko", tx.get("hint_ko", "")))
	_push_banner(String(r), title, hint, 4.0, -1.0, true)


func _on_geori(geori_id: StringName, _bpm: float, _j: StringName) -> void:
	# 시련 안내판(강림·고르기·시련 중)이 화면 위쪽을 쓰는 동안·합일(HAPIL_OMEN 이후)에는 큰 거리 카드를 띄우지 않는다(겹침 방지, core 통합).
	# 거리 이름은 음악 전환으로 전달된다. 시련이 꺼진 판(스테이지 게이트)은 해당 없음.
	if _trial_blocks_card():
		return
	# 재설계 M3 J: 데이터 막 배너(banners)가 있으면 막 이름은 그것이 알린다 — 음악 전환마다 카드를 띄우지 않는다
	if not _bn.is_empty():
		return
	var gl: Variant = Data.get_value("waves_stage1", "geori", [])
	if not (gl is Array):
		return
	for gi in (gl as Array).size():
		var g: Variant = (gl as Array)[gi]
		if g is Dictionary and String(g.get("id", "")) == String(geori_id):
			var gd: Dictionary = g
			if gi == 0:
				return          # 00:00 거리는 00:01 이야기 카드가 대신한다(design/19 §3)
			if Save.runs_done() < 2 and gi > 2:
				return          # 처음 두 판은 1·2번째 전환(03:00·06:00)만 — 새 이름을 줄인다
			var title: String = String(gd.get("title_easy_ko", gd.get("name_ko", "")))
			var todo: String = String(gd.get("todo_ko", gd.get("subtitle_ko", "")))
			var gid: String = String(geori_id)
			var alt: String = ""
			if _trials_off and TODO_NO_TRIALS.has(gid):
				alt = String(TODO_NO_TRIALS[gid])
			elif _hapil_off and TODO_NO_HAPIL.has(gid):
				alt = String(TODO_NO_HAPIL[gid])
			if alt == "@subtitle":
				todo = String(gd.get("subtitle_ko", ""))
			elif alt != "":
				todo = alt
			var small: String = String(gd.get("name_ko", ""))
			if small == title:
				small = ""
			_cq_push({"kind": CQ_CARD, "prio": PRIO_ACT, "title": title, "sub": todo, "line": small, "t0": -1.0, "dur": _pf("card_sec", 3.2)})
			return


func _sim_player() -> Vector2:
	return Game.player.global_position if Game.player != null else Vector2.ZERO


func _play_vfx(id: StringName, pos: Vector2, scl: int) -> void:
	var vp: VfxPlayer = Game.vfx as VfxPlayer
	if vp != null:
		vp.play(id, pos, 0.0, float(scl))


# ─── 매 프레임 ─────────────────────────────────────────────────────────

func _process(_delta: float) -> void:
	if _dr_fight_pending:
		_push_dragon_fight()
	if _dr_phase_pending != 0:
		_push_dragon_phase(_dr_phase_pending)
	if not _log_q.is_empty():
		# 검사 로그는 신호 처리(시뮬 틱 안) 밖에서 — 콘솔 쓰기·flush(디버그 빌드는 줄마다)가 전조 처리기 시간에 들었다(M4 반복 2 D)
		print("\n".join(_log_q))
		_log_q.clear()
	if director == null or Game.player == null:
		return
	var t: float = _now()
	if not _story_done and t >= 1.0:
		_story_done = true
		# 데이터 배너가 6초 전에 있으면(콜드 오픈 자막 등) 이야기 카드는 그것에 맡긴다
		var early: bool = not _bn.is_empty() and float(_bn[0]["t"]) < 6.0
		# 콜드 오픈 바로 뒤 판이면 이야기는 콜드 오픈 자막이, 할 일은 HUD 목표 줄("10:00까지 버티세요")이 이미 말한다 —
		# 같은 말 두 줄이 위쪽에 함께 뜨지 않게 카드를 건너뛴다(M5 통합 R-N6, m5i1 0:01 캡처)
		if Game.run_root != null and bool(Game.run_root.get_meta(&"after_prologue", false)):
			early = true
		if not Game.tutorial_mode and t < 6.0 and not early and not _slot_on:   # 글 칸 판은 HUD 첫 할 일("10:00까지 버티세요")이 같은 말을 한다
			_cq_push(_story_card())
	_bn_step(t)
	# 가운데 글 줄(예고 띠·막 카드·이야기 카드·막 배너 — 한 번에 하나)
	_cq_step(t)
	for k in range(_warns.size() - 1, -1, -1):
		if t > float(_warns[k]["fire_at"]) + 1.0:
			_warns.remove_at(k)
	for k in range(_paths.size() - 1, -1, -1):
		if t - float(_paths[k]["t0"]) > float(_paths[k]["dur"]):
			_paths.remove_at(k)
	for k in range(_rings.size() - 1, -1, -1):
		if t - float(_rings[k]["t0"]) > float(_rings[k]["dur"]):
			_rings.remove_at(k)
	for k in range(_flashes.size() - 1, -1, -1):
		if t - float(_flashes[k]["t0"]) > float(_flashes[k]["dur"]):
			_flashes.remove_at(k)
	if not _guide.is_empty() and t - float(_guide["t0"]) > float(_guide["dur"]):
		_guide = {}
	if not _silence.is_empty() and t - float(_silence["t0"]) > float(_silence["dur"]):
		_silence = {}
	if not _vac.is_empty() and t - float(_vac["t0"]) > float(_vac["vd"]) + _pf("vac_trail_sec", 2.6):
		_vac = {}
	_coil = _coil_now()
	var gate_on: bool = not _rings.is_empty() or not _vac.is_empty() or _ring_warn_on() or _coil.z > 0.0
	if gate_on or _gate_drew:
		_gate.queue_redraw()
	_gate_drew = gate_on
	_ground.queue_redraw()
	_over.queue_redraw()
	_ui.queue_redraw()
	if _slot_on:
		_slot_step(t)


## 가시성 측정(tests/vis_probe.gd): 이번 프레임에 그린 화면 글 사각형. 키 → [Rect2(640×360 기준), 그린 프레임].
var vis_rects: Dictionary = {}


## 00:01 이야기 카드(design/19 §1.1·§3): '어머니를 보내는 굿' + 할 일 + 의뢰 한 줄(분할 E Save.current_request_line, 있으면).
func _story_card() -> Dictionary:
	# 둘째 줄은 할 일(버티기). 의뢰 한 줄은 제목과 같은 뜻일 때가 많아 셋째 줄(작게)로 둔다.
	var rq: String = ""
	if Save.has_method(&"current_request_line"):
		rq = String(Save.call(&"current_request_line"))
	return {"kind": CQ_CARD, "prio": PRIO_ACT, "title": UiCopy.STORY_TITLE, "sub": UiCopy.STORY_LINE, "line": rq, "t0": -1.0, "dur": 2.4, "min_t": 1.0}


func _owns_white() -> bool:
	var wm: WeaponManager = Game.weapons as WeaponManager
	if wm == null:
		return false
	for i in wm.slot_count():
		var w: WeaponBase = wm.weapon_at(i)
		if w != null and w.is_white():
			return true
	return false


## 거리(막)·이야기 카드·막 배너가 지금 그려지는가(HUD 공수 레인이 같은 위 구역에 겹쳐 그리지 않게).
func card_on() -> bool:
	if _slot_on:
		return false             # 글 칸은 HUD 줄과 자리를 다투지 않는다
	var k: int = _cq_showing()
	return k == CQ_CARD or k == CQ_ACT


## 위 띠(예고 띠)가 지금 떠 있는가 — HUD 공수 레인이 겹쳐 올리지 않게(읽기 전용).
func banner_on() -> bool:
	return not _slot_on and _cq_showing() == CQ_BANNER


## 글 칸을 쓰는 판인가(HUD·길잡이가 할 일·힌트를 push_msg 로 보낸다).
func slot_on() -> bool:
	return _slot_on


## 무당이 아직 조여드는 포위 안에 있는가(HUD 가 '금빛 틈으로' 를 되풀이할지).
func ring_inside() -> bool:
	var t: float = _now()
	for r: Dictionary in _rings:
		if _sim_player().distance_to(r["center"] as Vector2) < _ring_rad(r, t):
			return true
	return false


## 지금 글 칸에 글이 떠 있는가(붓 글 포함).
func slot_busy() -> bool:
	return _slot_on and _cq_showing() >= 0


## 글이 위 칸(y 60~88)에 있는가 — 흑룡 글이 아래 자리로 갔으면 false(카메라 싸움 틀이 머리를 더 내리지 않게, hud.msg_bottom).
func slot_on_top() -> bool:
	return slot_busy() and not _slot_low


## 글 칸에 떠 있는 글의 순위(1~5, 없으면 0) — 아래 이야기 줄이 기다릴지·비킬지 묻는다.
func slot_level() -> int:
	return int(_cq[0]["prio"]) if slot_busy() else 0


## 이야기 줄이 말하는 중이라 이 순위의 글이 기다려야 하는가.
func _lane_holds(prio: int) -> bool:
	if story_lane == null or not is_instance_valid(story_lane):
		return false
	var left: float = float(story_lane.call(&"speaking_left"))
	return left > 0.0 and left <= LANE_WAIT[clampi(prio, 0, LANE_WAIT.size() - 1)]


# ─── 글 칸(재설계 M5 반복 2 H) ─────────────────────────────────────────

## 글이 뜨는 순간 한 번: 글 폭을 재고 넘치면 자른다(뜨는 동안 다시 재지 않는다).
func _slot_begin(it: Dictionary, t: float) -> void:
	_slot_cyc = 0
	_slot_hit = false
	_slot_a = SLOT_A
	var room: float = float(SLOT_MAX_W) - 31.0
	var cut: bool = false
	var one: bool = String(it["hint"]) == ""
	for k: String in ["title", "hint"]:
		var src: String = it[k]
		var f: Font = _f_bold if k == "title" else _f_body
		if src == "" or f == null:
			continue
		if f.get_string_size(src, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x > room:
			cut = true
			var n: int = src.length()
			while n > 1 and f.get_string_size(src.left(n) + "…", HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x > room:
				n -= 1
			it[k] = src.left(n).strip_edges() + "…"
	var tw: float = _f_bold.get_string_size(String(it["title"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x if _f_bold != null else 100.0
	var hw: float = 0.0 if (one or _f_body == null) else _f_body.get_string_size(String(it["hint"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
	it["w"] = int(ceilf(maxf(tw, hw))) + (31 if not one else 25)
	it["bw"] = int(_f_brush.get_string_size(String(it["title"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 32).x) if (int(it["fl"]) != FL_OFF and _f_brush != null) else 0
	it["fl_t0"] = -1.0
	msg_started.emit(String(it["id"]))
	# 흑룡 글: 불투명 판을 위협 위에 — 처음 자리는 용이 덜 걸리는 쪽(같으면 위)
	var boss: bool = String(it["id"]).begins_with("dragon_")
	it["boss"] = boss
	_slot_low = false
	_slot_moved = false
	_slot_cl.layer = SLOT_LAYER_BOSS if boss else SLOT_LAYER
	if boss:
		_slot_a = SLOT_A_BOSS
		_slot_low = _boss_slot_better(it, true)
	_slot_stat[0] += 1
	if cut:
		_slot_stat[4] += 1
	if Game.autotest:
		var r: Rect2 = _slot_rect(it, 640.0)
		_log_q.append("[ui] slot t=%.1f id=%s prio=%d rect=%d,%d,%d,%d sec=%.1f '%s' / '%s'%s" % [t, String(it["id"]), int(it["prio"]), int(r.position.x),
			int(r.position.y), int(r.size.x), int(r.size.y), float(it["dur"]), String(it["title"]), String(it["hint"]), " CUT" if cut else ""])


## 글 칸 사각형(화면 px).
func _slot_rect(it: Dictionary, vw: float) -> Rect2:
	var w: float = float(int(it["w"]))
	var y: float = float(SLOT_Y_LOW if _slot_low else SLOT_Y)
	return Rect2(roundf(vw * 0.5 - w * 0.5), y, w, float(SLOT_H1 if String(it["hint"]) == "" else SLOT_H2))


## 흑룡 글 자리 고르기: 다른 자리가 지금 자리보다 나은가(용 머리 = 4점, 마디 = 1점, 판 둘레 12px 안). first = 처음 정할 때(조금만 나아도).
func _boss_slot_better(it: Dictionary, first: bool) -> bool:
	var vw: float = _slot.get_viewport_rect().size.x
	var here: int = _dragon_load(_slot_rect(it, vw))
	if here == 0:
		return false
	_slot_low = not _slot_low
	var there: int = _dragon_load(_slot_rect(it, vw))
	_slot_low = not _slot_low
	return there < here if first else (here >= 4 and there + 2 < here)


func _dragon_load(sr: Rect2) -> int:
	if _dragon == null or not is_instance_valid(_dragon):
		_dragon = DragonBoss.active()
	if _dragon == null:
		return 0
	var inv: Transform2D = _slot.get_viewport().get_canvas_transform().affine_inverse()
	var a: Vector2 = inv * sr.position
	var wr: Rect2 = Rect2(a, inv * sr.end - a)
	var n: int = 4 if wr.grow(44.0).has_point(_dragon.head_pos()) else 0
	var g: Rect2 = wr.grow(12.0)
	for p: Vector2 in _dragon.seg_pos():
		if g.has_point(p):
			n += 1
	return n


## 막 붓 글이 덮는 사각형(글자 잉크 기준: 기준선 위 22 · 아래 11).
func _flash_rect(it: Dictionary, vw: float) -> Rect2:
	var w: float = float(int(it["bw"])) + 6.0
	return Rect2(roundf(vw * 0.5 - w * 0.5), ACT_FLASH_Y - 23.0, w, 35.0)


## 매 프레임(글이 떠 있을 때만): 칸 밑의 위협을 몇 프레임마다 묻고, 먹판을 그에 맞춰 옅게/짙게 · 막 붓 글을 켜고 끈다.
func _slot_step(t: float) -> void:
	if _cq_showing() < 0:
		if _slot_drew:
			_slot_drew = false
			_slot.queue_redraw()
		return
	var it: Dictionary = _cq[0]
	var fl: int = int(it["fl"])
	var vw: float = _slot.get_viewport_rect().size.x
	if bool(it.get("boss", false)):
		# 흑룡 글: 옅어지지 않는다. 머리가 판 밑으로 들면 한 번만 반대쪽으로 옮긴다(읽을 시간이 0.9초 넘게 남았을 때)
		_slot_cyc = (_slot_cyc + 1) % SLOT_POLL
		if _slot_cyc == 0 and not _slot_moved and float(it["dur"]) - (t - float(it["t0"])) > 0.9 and _boss_slot_better(it, false):
			_slot_moved = true
			_slot_low = not _slot_low
			if Game.autotest:
				_log_q.append("[ui] slot_move t=%.1f id=%s y=%d" % [t, String(it["id"]), int(_slot_rect(it, vw).position.y)])
		_slot_a = SLOT_A_BOSS
		if Game.autotest:
			_slot_stat[1] += 1
		_slot_drew = true
		_slot.queue_redraw()
		return
	var r: Rect2 = _flash_rect(it, vw) if fl != FL_OFF else _slot_rect(it, vw)
	var answered: bool = _slot_probe(r, fl != FL_OFF)
	if fl == FL_ASK and answered:
		if _slot_hit:
			it["fl"] = FL_OFF
		else:
			it["fl"] = FL_ON
			it["fl_t0"] = t
			_slot_stat[3] += 1
		if Game.autotest:
			_log_q.append("[ui] act flash=%s t=%.1f" % ["yes" if int(it["fl"]) == FL_ON else "no", t])
		_slot_cyc = 0
		_slot_hit = false
	elif fl == FL_ON and (t - float(it["fl_t0"]) >= ACT_FLASH_SEC or (answered and _slot_hit)):
		it["fl"] = FL_OFF
		_slot_cyc = 0
		_slot_hit = false
	var want: float = SLOT_A_THREAT if (_slot_hit and int(it["fl"]) == FL_OFF) else SLOT_A
	_slot_a = move_toward(_slot_a, want, 0.12 if want < _slot_a else 0.04)
	if Game.autotest:
		_slot_stat[1] += 1
		if _slot_hit:
			_slot_stat[2] += 1
	_slot_drew = true
	_slot.queue_redraw()


## 화면 사각형 r 밑에 위협이 있는지 본다(SLOT_POLL 프레임마다). 자홍 예고는 위협 층이 다음 그리기에서 재 준다(ThreatLayer.watch) —
## 답이 나온 프레임에 true. mobs = 몹 수(ACT_FLASH_MOBS 넘으면 위협으로 친다)까지.
func _slot_probe(r: Rect2, mobs: bool) -> bool:
	_slot_cyc += 1
	var inv: Transform2D = _slot.get_viewport().get_canvas_transform().affine_inverse()
	var a: Vector2 = inv * r.position
	var wr: Rect2 = Rect2(a, inv * r.end - a)
	if _slot_cyc == 1:
		ThreatLayer.watch = wr
		ThreatLayer.watch_hit = false
		ThreatLayer.watch_on = true
		return false
	if _slot_cyc < 3 and ThreatLayer.watch_on:
		return false                            # 위협 층이 아직 그리지 않았다(예고가 없으면 아예 그리지 않는다 → 다음 프레임에 '없음'으로 본다)
	if _slot_cyc > 3:
		if _slot_cyc >= SLOT_POLL + 2:
			_slot_cyc = 0
		return false
	_slot_cyc = 3
	var hit: bool = ThreatLayer.watch_hit
	ThreatLayer.watch_on = false
	if not hit:
		hit = _shots_under(wr) or _dragon_under(wr) or (mobs and _mobs_under(wr) > ACT_FLASH_MOBS)
	_slot_hit = hit
	return true


func _shots_under(wr: Rect2) -> bool:
	var pool: ProjectilePool = Game.projectiles as ProjectilePool
	if pool == null or pool.alive_count - pool.player_alive <= 0:
		return false
	var g: Rect2 = wr.grow(6.0)
	for p: Vector2 in pool._es_pos:            # 지난 그리기에서 화면에 있던 적 탄 자리(읽기 전용)
		if g.has_point(p):
			return true
	return false


func _dragon_under(wr: Rect2) -> bool:
	if _dragon == null or not is_instance_valid(_dragon):
		_dragon = DragonBoss.active()
	if _dragon == null:
		return false
	if wr.grow(26.0).has_point(_dragon.head_pos()):
		return true
	var g: Rect2 = wr.grow(10.0)
	for p: Vector2 in _dragon.seg_pos():
		if g.has_point(p):
			return true
	return false


func _mobs_under(wr: Rect2) -> int:
	var em: EnemyManager = Game.enemies as EnemyManager
	if em == null:
		return 0
	var n: int = 0
	var g: Rect2 = wr.grow_individual(8.0, 0.0, 8.0, 24.0)      # 몹 발 자리 → 몸이 글에 걸리는 폭(몸 높이 ~24)
	for k in em.active_count:
		var i: int = em.active[k]
		if g.has_point(Vector2(em.px[i], em.py[i])):
			n += 1
			if n > ACT_FLASH_MOBS:
				return n
	return n


## 먹 외곽 1px 글(먹판이 옅어져도 읽히게).
func _slot_text(f: Font, pos: Vector2, s: String, col: Color) -> void:
	var oc: Color = Color(MK, col.a)
	for o: Vector2 in OL4:
		_slot.draw_string(f, pos + o, s, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, oc)
	_slot.draw_string(f, pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, col)


## 글 칸 그리기: 먹판 + 왼쪽 인장(무슨 일인지 색·글자) + 제목(굵게) + 할 일 한 줄. 막이 시작될 때는 먼저 붓 글 0.8초(먹판 없이).
func _draw_slot() -> void:
	if _cq_showing() < 0 or _f_bold == null or _f_body == null:
		return
	var it: Dictionary = _cq[0]
	var fl: int = int(it["fl"])
	if fl == FL_ASK or int(it["w"]) <= 0:
		return
	var t: float = _now()
	var e: float = t - float(it["t0"])
	var vw: float = _slot.get_viewport_rect().size.x
	if fl == FL_ON:
		var fe: float = t - float(it["fl_t0"])
		var fa: float = clampf(minf(fe / 0.10, (ACT_FLASH_SEC - fe) / 0.18), 0.0, 1.0)
		var bx: float = roundf(vw * 0.5 - float(int(it["bw"])) * 0.5)
		var ink: Color = Color(MK, fa)
		for o: Vector2 in [Vector2(-2, 0), Vector2(2, 0), Vector2(0, -2), Vector2(0, 2)]:
			_brush_on(_slot, Vector2(bx, ACT_FLASH_Y) + o, String(it["title"]), ink)
		_brush_on(_slot, Vector2(bx, ACT_FLASH_Y), String(it["title"]), Color(HJ_UI, fa))
		vis_rects["center:wave_act"] = [_flash_rect(it, vw), Engine.get_process_frames()]
		return
	var a: float = clampf(minf(e / 0.08, (float(it["dur"]) - e) / 0.18), 0.0, 1.0)
	if int(it["kind"]) == CQ_ACT and float(it["fl_t0"]) >= 0.0:
		a = minf(a, clampf((e - (float(it["fl_t0"]) - float(it["t0"])) - 0.05) / 0.12, 0.0, 1.0))
	if a <= 0.0:
		return
	var r: Rect2 = _slot_rect(it, vw)
	var one: bool = String(it["hint"]) == ""
	var acc: Color = Color(it["accent"] as Color, a)
	var pl: Rect2 = r
	if bool(it.get("boss", false)):
		pl = r.grow_individual(0.0, 2.0, 0.0, 1.0)   # 위 줄이 제목 글 꼭대기에 닿지 않게 판만 넓힌다
	_slot.draw_rect(pl, Color(MK, _slot_a * a))
	if pl != r:
		_slot.draw_rect(Rect2(pl.position, Vector2(pl.size.x, 1.0)), acc)
		_slot.draw_rect(Rect2(pl.position.x, pl.end.y - 1.0, pl.size.x, 1.0), acc)
	_slot.draw_rect(Rect2(pl.position, Vector2(2.0, pl.size.y)), acc)
	vis_rects["top:wave_slot"] = [r, Engine.get_process_frames()]
	var x: float = r.position.x + 7.0
	var gl: String = it["glyph"]
	if one or gl == "":
		UiKit.draw_diamond(_slot, Vector2(x + 4.0, roundf(r.get_center().y)), 3.0, acc)
		x += 13.0 if one else 18.0
	else:
		var sr: Rect2 = Rect2(x - 1.0, r.position.y + 7.0, 14.0, 14.0)
		_slot.draw_rect(sr, acc)
		_slot.draw_string(_f_bold, sr.position + Vector2(1.0, 12.0), gl, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(HJ_UI if (it["accent"] as Color).v < 0.7 else MK, a))
		x += 18.0
	_slot_text(_f_bold, Vector2(x, r.position.y + 12.0), String(it["title"]), Color(HJ_UI, a))
	if not one:
		_slot_text(_f_body, Vector2(x, r.position.y + 25.0), String(it["hint"]), Color(HW_HI if int(it["prio"]) >= PRIO_DANGER else HJ, a))


func _exit_tree() -> void:
	if Game.autotest and _slot_on:
		print("[ui] slot_stats msgs=%d frames=%d threat_frames=%d flashes=%d cut=%d max_bottom=%d" % [_slot_stat[0], _slot_stat[1], _slot_stat[2], _slot_stat[3],
			_slot_stat[4], int(SLOT_BOTTOM)])


# ─── 그리기 도우미(정수 픽셀) ──────────────────────────────────────────

func _px(p: Vector2) -> Vector2:
	return K.rndv(p)


func _dot(ci: CanvasItem, p: Vector2, col: Color, s: int = 1) -> void:
	ci.draw_rect(Rect2(K.rndv(p), Vector2(s, s)), col)


func _seg(ci: CanvasItem, a: Vector2, b: Vector2, col: Color, w: float = 1.0) -> void:
	var off: Vector2 = Vector2(0.5, 0.5) if w <= 1.0 else Vector2.ZERO
	ci.draw_line(K.rndv(a) + off, K.rndv(b) + off, col, w, false)


## 점선 원: 대시 dash_px, 간격 gap_px, 위상 phase_px(회전 애니), 굵기 w. 화면 밖 대시는 건너뛴다.
func _dashed_circle(ci: CanvasItem, c: Vector2, r: float, col: Color, dash_px: float, gap_px: float, phase_px: float, w: int,
		view: Rect2) -> void:
	if r < 2.0:
		return
	var circ: float = TAU * r
	var step: float = dash_px + gap_px
	var n: int = mini(int(circ / step), 720)
	if n <= 0:
		return
	var da: float = TAU / float(n)
	var dl: float = da * dash_px / step
	var a0: float = phase_px / r
	for k in n:
		var a: float = a0 + da * float(k)
		var p0: Vector2 = c + Vector2(cos(a), sin(a)) * r
		if not view.has_point(p0):
			continue
		var p1: Vector2 = c + Vector2(cos(a + dl), sin(a + dl)) * r
		if w <= 1:
			_seg(ci, p0, p1, col, 1.0)
		else:
			_dot(ci, p0, col, w)
			_dot(ci, p1, col, w)


func _arc_thick(ci: CanvasItem, c: Vector2, r: float, a0: float, a1: float, col: Color, w: int) -> void:
	var n: int = maxi(2, int(absf(a1 - a0) * r / 2.0))
	for k in n + 1:
		var a: float = lerpf(a0, a1, float(k) / float(n))
		_dot(ci, c + Vector2(cos(a), sin(a)) * r - Vector2(w * 0.5, w * 0.5), col, w)


## 갈매기(>) 표: 진행 방향 d, 크기 s.
func _chevron(ci: CanvasItem, p: Vector2, d: Vector2, s: float, col: Color) -> void:
	var n: Vector2 = Vector2(-d.y, d.x)
	var tip: Vector2 = p + d * s * 0.5
	_seg(ci, tip, p - d * s * 0.5 + n * s * 0.6, col, 1.0)
	_seg(ci, tip, p - d * s * 0.5 - n * s * 0.6, col, 1.0)
	_seg(ci, tip - d, p - d * s * 0.5 - d + n * s * 0.6, col, 1.0)
	_seg(ci, tip - d, p - d * s * 0.5 - d - n * s * 0.6, col, 1.0)


func _view_rect() -> Rect2:
	var inv: Transform2D = _ground.get_viewport().get_canvas_transform().affine_inverse()
	var sz: Vector2 = _ground.get_viewport_rect().size
	var a: Vector2 = inv * Vector2.ZERO
	var b: Vector2 = inv * sz
	return Rect2(a, b - a).grow(24.0)


func _beat_pulse() -> float:
	return 1.0 - Beat.beat_phase()


# ─── 지면 층(z -2): 원·띠·공물상·금줄·덩어리 ──────────────────────────

func _draw_ground() -> void:
	if director == null:
		return
	var t: float = _now()
	var view: Rect2 = _view_rect()
	var pr: Vector2 = _player_px()
	var bp: float = _beat_pulse()
	# 예고: 떼 진로 / 에워싸기 원
	for w: Dictionary in _warns:
		var kind: StringName = w["kind"]
		var g: Dictionary = w["geo"]
		var left: float = float(w["fire_at"]) - t
		var urgency: float = clampf(1.0 - left / 3.5, 0.0, 1.0)
		if kind == &"band" or kind == &"column":
			_draw_band(pr, g, t - float(w["t0"]), 0.35 + 0.45 * urgency, view)
		elif kind == &"ring":
			_draw_ring_warn(pr, float(g.get("radius_px", 288.0)), g, 0.4 + 0.5 * urgency, t, view)
	for p: Dictionary in _paths:
		var e: float = t - float(p["t0"])
		_draw_band(K.rndv(p["origin"]), p["geo"], e + 3.0, 0.5 * (1.0 - e / float(p["dur"])), view)
	for r: Dictionary in _rings:
		var g2: Dictionary = r["geo"]
		var e2: float = t - float(r["t0"])
		var rad: float = maxf(float(g2.get("stop_px", 96.0)), float(g2.get("radius_px", 288.0)) - float(g2.get("shrink_px", 25.6)) * e2)
		_draw_ring_warn(K.rndv(r["center"]), rad, g2, 0.9 * (1.0 - e2 / float(r["dur"])), t, view)
	# 작두 강림 범위
	if bool(director.get("jakdu_active")):
		var jr: float = Data.num("waves_stage1", "jakdu_ganglim.radius_u", 4.5) * K.UNIT_PX
		var jc: Color = JK1
		jc.a = 0.55 + 0.45 * bp
		_dashed_circle(_ground, pr, jr, jc, 6.0, 4.0, -t * 24.0, 1, view)
	# 고리 가이드(0:46) — 백 점선: 길베 예상선
	if not _guide.is_empty():
		_draw_ring_guide(t, view)
	# 뒷전 공물상
	if bool(director.get("dw_active")):
		_draw_dwitjeon(t, pr, view, bp)
	# 금줄 굿청
	var ph: int = int(director.get("phase"))
	if (ph == 2 or ph == 3) and not _is_dragon():
		_draw_geumjul(K.rndv(director.get("arena_center")), float(director.get("arena_r")), view, t)   # 흑룡은 DragonCinematics 의 금줄
	# 살 덩어리
	if ph == 5 and director.get("route") == &"sal_geodum":
		_draw_lumps(t, bp)
	# 섬광 원(대해원)
	for f: Dictionary in _flashes:
		var k: float = (t - float(f["t0"])) / float(f["dur"])
		var col: Color = f["col"]
		col.a = 1.0 - k
		_dashed_circle(_ground, K.rndv(f["c"]), float(f["r"]) * (0.6 + 0.6 * k), col, 3.0, 2.0, 0.0, 2, view)


func _draw_band(pr: Vector2, g: Dictionary, age: float, alpha: float, view: Rect2) -> void:
	var dirs: PackedVector2Array = g.get("dirs", PackedVector2Array())
	var starts: PackedVector2Array = g.get("starts", PackedVector2Array())
	var widths: PackedFloat32Array = g.get("widths", PackedFloat32Array())
	var speeds: PackedFloat32Array = g.get("speeds", PackedFloat32Array())
	var cross: float = float(g.get("cross_px", 1152.0))
	var gap: float = _pf("band_chevron_gap_px", 40.0)
	for i in dirs.size():
		var d: Vector2 = dirs[i]
		var n: Vector2 = Vector2(-d.y, d.x)
		var s0: Vector2 = pr + starts[i]
		var hw: float = (widths[i] if i < widths.size() else 128.0) * 0.5
		var spd: float = speeds[i] if i < speeds.size() else 70.0
		var edge: Color = JK1
		edge.a = alpha
		# 가장자리 점선 2줄
		var steps: int = int(cross / 10.0)
		for k in steps:
			if k % 2 == 1:
				continue
			var a: Vector2 = s0 + d * (float(k) * 10.0)
			if not view.has_point(a):
				continue
			_seg(_ground, a + n * hw, a + d * 6.0 + n * hw, edge)
			_seg(_ground, a - n * hw, a + d * 6.0 - n * hw, edge)
		# 흐르는 갈매기 표(떼의 진행 속도로 흐른다)
		var chev: Color = JK
		chev.a = alpha
		var off: float = fposmod(age * spd, gap)
		var cnt: int = int(cross / gap)
		for k in cnt:
			var c: Vector2 = s0 + d * (off + float(k) * gap)
			if view.has_point(c):
				_chevron(_ground, c, d, 8.0, chev)


func _draw_ring_warn(c: Vector2, rad: float, g: Dictionary, alpha: float, t: float, view: Rect2) -> void:
	var col: Color = JK1
	col.a = alpha
	# 원은 바닥(z −2)에 붉은 점선만 — 틈의 금빛 문·화살은 문 층(GATE_LAYER, _draw_gates)이 몹 위에 그린다(M3 반복 2)
	_dashed_circle(_ground, c, rad, col, 5.0, 5.0, t * 8.0, 1, view)


func _draw_ring_guide(t: float, view: Rect2) -> void:
	var em: EnemyManager = Game.enemies as EnemyManager
	var c: Vector2 = _sim_player()
	if em != null:
		var best: int = -1
		var bd: float = 1e18
		var n: int = em.query_circle(c, 8.0 * K.UNIT_PX, _qbuf, 256)
		for k in n:
			var s: int = _qbuf[k]
			if em.is_alive(s) and (em.flags[s] & EnemyManager.F_PULLIL) != 0:
				var d: float = em.pos_of(s).distance_squared_to(c)
				if d < bd:
					bd = d
					best = s
		if best >= 0:
			c = em.pos_of(best)
	var e: float = t - float(_guide["t0"])
	var col: Color = BK
	col.a = clampf(minf(e * 3.0, (float(_guide["dur"]) - e) * 2.0), 0.0, 1.0) * (0.6 + 0.4 * _beat_pulse())
	_dashed_circle(_ground, K.rndv(c), float(_guide["r"]), col, 4.0, 4.0, e * 30.0, 2, view)


## 뒷전 소반: 다리·상판(흙 램프) + 떡·과일·잔·촛불. 남은 음복 횟수 = 위쪽 황 점.
func _draw_soban(p: Vector2, serv: int, t: float, idx: int) -> void:
	var o: Vector2 = K.rndv(p)
	var ci: CanvasItem = _ground
	var dim: bool = serv <= 0
	ci.draw_rect(Rect2(o + Vector2(-11, 1), Vector2(22, 3)), HK)                 # 그림자 겸 외곽
	ci.draw_rect(Rect2(o + Vector2(-9, -2), Vector2(2, 5)), ET1)                 # 다리
	ci.draw_rect(Rect2(o + Vector2(7, -2), Vector2(2, 5)), ET1)
	ci.draw_rect(Rect2(o + Vector2(-11, -5), Vector2(22, 4)), HK)
	ci.draw_rect(Rect2(o + Vector2(-10, -4), Vector2(20, 2)), ET3)               # 상판
	ci.draw_rect(Rect2(o + Vector2(-10, -4), Vector2(20, 1)), ET4)
	if dim:
		return
	ci.draw_rect(Rect2(o + Vector2(-8, -8), Vector2(6, 4)), HJ2)                 # 떡
	ci.draw_rect(Rect2(o + Vector2(-8, -8), Vector2(6, 1)), HJ)
	ci.draw_rect(Rect2(o + Vector2(-1, -7), Vector2(3, 3)), JK)                  # 과일
	ci.draw_rect(Rect2(o + Vector2(0, -7), Vector2(1, 1)), JK_HI)
	ci.draw_rect(Rect2(o + Vector2(3, -7), Vector2(3, 3)), GH5)                  # 잔
	ci.draw_rect(Rect2(o + Vector2(7, -9), Vector2(1, 5)), HJ)                   # 초
	var fl: int = 1 if fposmod(t * 8.0 + float(idx) * 0.37, 1.0) < 0.5 else 0
	ci.draw_rect(Rect2(o + Vector2(7, -11 - fl), Vector2(1, 2)), HW)             # 불꽃(박 없이 깜박)
	for k in serv:
		ci.draw_rect(Rect2(o + Vector2(-3 + k * 4, -14), Vector2(2, 2)), HW_HI)  # 음복 남은 횟수


func _draw_dwitjeon(t: float, pr: Vector2, view: Rect2, bp: float) -> void:
	var pos: PackedVector2Array = director.get("dw_pos")
	var serv: PackedInt32Array = director.get("dw_serv")
	var r: float = float(director.get("dw_radius"))
	var rc: Color = HW1
	rc.a = 0.45 + 0.35 * bp
	for i in pos.size():
		if serv[i] > 0:
			_dashed_circle(_ground, K.rndv(pos[i]), r, rc, 3.0, 5.0, t * 6.0, 1, view)
	for i in pos.size():
		_draw_soban(pos[i], serv[i], t, i)
	# 묶음 안내(처음 guide_sec 동안): 플레이어에 가장 가까운 공물상 셋을 감싸는 백 점선(길베 예상선)
	var age: float = t - float(director.get("dw_t0"))
	if age < Data.num("waves_stage1", "runtime.dwitjeon.guide_sec", 12.0) and int(director.get("dw_count")) == 0:
		var a: int = -1
		var b: int = -1
		var c: int = -1
		var da: float = 1e18
		var db: float = 1e18
		var dc: float = 1e18
		for i in pos.size():
			if serv[i] <= 0:
				continue
			var d: float = pos[i].distance_squared_to(pr)
			if d < da:
				c = b
				dc = db
				b = a
				db = da
				a = i
				da = d
			elif d < db:
				c = b
				dc = db
				b = i
				db = d
			elif d < dc:
				c = i
				dc = d
		if c >= 0:
			var cen: Vector2 = (pos[a] + pos[b] + pos[c]) / 3.0
			var rad: float = maxf(cen.distance_to(pos[a]), maxf(cen.distance_to(pos[b]), cen.distance_to(pos[c]))) + 0.9 * K.UNIT_PX
			var gc: Color = BK
			gc.a = 0.5 + 0.5 * bp
			_dashed_circle(_ground, K.rndv(cen), rad, gc, 4.0, 4.0, age * 30.0, 2, view)


## 금줄 굿청: 꼰 새끼줄(한지 4·5 램프 교대) + 한지 술(4px) + 고추(적)·숯(먹) — 화면 안 구간만.
func _draw_geumjul(c: Vector2, r: float, view: Rect2, t: float) -> void:
	var n: int = int(TAU * r / 4.0)
	for k in n:
		var a: float = TAU * float(k) / float(n)
		var p: Vector2 = c + Vector2(cos(a), sin(a)) * r
		if not view.has_point(p):
			continue
		_dot(_ground, p, HJ4 if k % 2 == 0 else HJ5, 2)
		if k % 10 == 0:
			_ground.draw_rect(Rect2(K.rndv(p) + Vector2(0, 2), Vector2(2, 4 + (k / 10) % 2)), HJ)    # 한지 술
		elif k % 10 == 5:
			if (k / 10) % 2 == 0:
				_ground.draw_rect(Rect2(K.rndv(p) + Vector2(0, 2), Vector2(2, 3)), JK)                # 고추
			else:
				_ground.draw_rect(Rect2(K.rndv(p) + Vector2(0, 2), Vector2(2, 2)), MK3)               # 숯


func _draw_lumps(t: float, bp: float) -> void:
	var lumps: PackedVector2Array = director.get("lumps")
	var done: int = int(director.get("lumps_done"))
	var idx: int = int(director.get("lump_idx"))
	var per: float = Data.num("combat_core", "run_end.E3_sal_geodum.collect_sec_per_lump", 30.0)
	for k in lumps.size():
		if k < done:
			continue
		var o: Vector2 = K.rndv(lumps[k])
		var s: int = 7 + (1 if bp > 0.6 else 0)
		_ground.draw_rect(Rect2(o - Vector2(s + 1, s / 2 + 1), Vector2(2 * s + 2, s + 2)), HK)
		_ground.draw_rect(Rect2(o - Vector2(s, s / 2), Vector2(2 * s, s)), MK2)
		_ground.draw_rect(Rect2(o - Vector2(s - 3, s / 2 - 2), Vector2(2 * s - 6, s - 4)), JK0)
		_ground.draw_rect(Rect2(o - Vector2(2, 1), Vector2(2, 1)), JK)                           # 붉은 눈 한 점
		if k == idx:
			var prog: float = clampf(float(director.get("lump_t")) / per, 0.0, 1.0)
			_arc_thick(_ground, o, 20.0, -PI * 0.5, -PI * 0.5 + TAU * prog, HW, 2)


# ─── 위 층(z 6): 저승사자 ─────────────────────────────────────────────

func _draw_over() -> void:
	if director == null or int(director.get("phase")) != 5:
		return
	var sh: int = int(director.get("saja_h"))
	var em: EnemyManager = Game.enemies as EnemyManager
	if sh >= 0 and em != null and em.slot_of(sh) >= 0:
		return  # enemies 가 저승사자 개체를 그린다
	var r: StringName = director.get("route")
	var st: float = float(director.get("settle_t"))
	var pr: Vector2 = _player_px()
	var anim: String = "float"
	var fps: float = 10.0
	var at: float = st
	var pos: Vector2 = pr + Vector2(0, -64)
	if r == &"saja_bow" or r == &"timeout":
		if st < 0.8:
			anim = "appear"
		elif st < 2.5 or r == &"timeout":
			anim = "float"
			at = st - 0.8
		else:
			anim = "bow_eup"
			at = st - 2.5
	elif r == &"sal_geodum":
		var lumps: PackedVector2Array = director.get("lumps")
		var idx: int = int(director.get("lump_idx"))
		if idx < lumps.size():
			pos = K.rndv(lumps[idx]) + Vector2(0, -22)
			anim = "lead_procession"
		else:
			anim = "bow_eup"
	var fr: Array = _saja_frames.get(anim, [])
	if fr.is_empty():
		return
	var loop: bool = anim == "float" or anim == "lead_procession"
	var fi: int = int(at * fps)
	fi = fi % fr.size() if loop else mini(fi, fr.size() - 1)
	var tex: Texture2D = fr[fi]
	var pv: Vector2 = _saja_pivot.get(anim, Vector2(32, 58))
	_over.draw_texture(tex, K.rndv(pos - pv))


# ─── UI 층(CanvasLayer 11): 예고 띠·거리 카드·가장자리 표지 ────────────

func _draw_ui() -> void:
	if director == null:
		return
	var t: float = _now()
	var vs: Vector2 = _ui.get_viewport_rect().size
	if not _silence.is_empty():
		var e: float = t - float(_silence["t0"])
		var d: float = float(_silence["dur"])
		# 정적의 채도 빼기·비네트는 후처리(screen_fx, HUD 는 그대로)가 맡는다 — 여기 화면 전체 먹 덮개는 기본 끔(HUD 시계가 흐려지던 것)
		var a: float = clampf(minf(e / 0.3, (d - e) / 0.4), 0.0, 1.0) * _pf("silence_ui_dim_alpha", 0.0)
		var mc: Color = MK
		mc.a = a
		_ui.draw_rect(Rect2(Vector2.ZERO, vs), mc)
	_draw_edges(t, vs)
	_draw_coil_tag(vs)
	if _slot_on:
		return        # 글은 SLOT_LAYER 의 글 칸(_draw_slot)이 그린다
	# 가운데 글은 줄의 맨 앞 하나만(띠 또는 카드)
	var sk: int = _cq_showing()
	if sk == CQ_CARD:
		_draw_card(_cq[0], t, vs)
	elif sk == CQ_BANNER:
		_draw_banner(_cq[0], t, vs)
	elif sk == CQ_ACT:
		_draw_act(_cq[0], t, vs)


func _draw_banner(b: Dictionary, t: float, vs: Vector2) -> void:
	var e: float = t - float(b["t0"])
	var dur: float = float(b["dur"])
	var op: float = _pf("banner_open_sec", 0.12)
	var cl: float = _pf("banner_close_sec", 0.25)
	var k_open: float = clampf(e / op, 0.0, 1.0)
	k_open = 1.0 - (1.0 - k_open) * (1.0 - k_open)
	var alpha: float = clampf((dur - e) / cl, 0.0, 1.0)
	var w: int = int(float(b["w"]) * k_open)
	if w < 8:
		return
	var h: int = int(_pf("banner_h", 34.0))
	# HUD 상단 묶음(시계·진행 바·한 줄·강철이 바) 아래에 앉는다(재설계 M3 J)
	var y: int = maxi(int(_pf("banner_y", 84.0)), int(_hud_bottom()) + 6)
	var x: int = int(vs.x * 0.5) - w / 2
	var bg: Color = MK
	bg.a = 0.84 * alpha
	var rule: Color = HJ4
	rule.a = alpha
	var acc: Color = b["accent"]
	acc.a = alpha
	_ui.draw_rect(Rect2(x, y, w, h), bg)
	vis_rects["top:wave_band"] = [Rect2(x, y, w, h), Engine.get_process_frames()]
	_ui.draw_rect(Rect2(x, y, w, 1), rule)
	_ui.draw_rect(Rect2(x, y + h - 1, w, 1), rule)
	_ui.draw_rect(Rect2(x + 2, y + 2, w - 4, 1), Color(acc.r, acc.g, acc.b, 0.45 * alpha))
	# 양 끝 매듭(먹 띠를 묶는 실)
	_ui.draw_rect(Rect2(x - 2, y + h / 2 - 2, 2, 4), acc)
	_ui.draw_rect(Rect2(x + w, y + h / 2 - 2, 2, 4), acc)
	# 글은 띠가 거의 열렸을 때부터 함께 번진다(M4 반복 2 심사 6: 다 열려야 글을 그리던 것이 10:06 에 빈 띠로 찍혔다 —
	# 띠 시계는 시뮬 초라 포효 흔들림·느림 중엔 빈 띠가 더 오래 남는다). 자리는 다 열린 띠 기준(글이 미끄러지지 않게).
	var ta: float = smoothstep(0.45, 1.0, k_open)
	if ta <= 0.0:
		return
	alpha *= ta
	acc.a = alpha
	x = int(vs.x * 0.5) - int(b["w"]) / 2
	w = int(b["w"])
	# 낙관 인장
	var sx: int = x + 8
	var sy: int = y + 8
	_ui.draw_rect(Rect2(sx - 1, sy - 1, 18, 18), Color(HK.r, HK.g, HK.b, alpha))
	_ui.draw_rect(Rect2(sx, sy, 16, 16), acc)
	var gl: String = b["glyph"]
	if gl != "" and _f_bold != null:
		var gc: Color = HJ_UI if acc.v < 0.7 else MK
		gc.a = alpha
		_ui.draw_string(_f_bold, Vector2(sx + 2, sy + 13), gl, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, gc)
	# 제목 + 힌트
	var tx: int = sx + 24
	var title_col: Color = HJ_UI
	title_col.a = alpha
	var sh: Color = MK
	sh.a = alpha
	if _f_big != null:
		_ui.draw_string(_f_big, Vector2(tx + 1, y + 17), b["title"], HORIZONTAL_ALIGNMENT_LEFT, -1, 15, sh)
		_ui.draw_string(_f_big, Vector2(tx, y + 16), b["title"], HORIZONTAL_ALIGNMENT_LEFT, -1, 15, title_col)
	var hint: String = b["hint"]
	if hint != "" and _f_body != null:
		var hc: Color = HJ2
		hc.a = alpha
		_ui.draw_string(_f_body, Vector2(tx, y + 30), hint, HORIZONTAL_ALIGNMENT_LEFT, w - (tx - x) - 6, 12, hc)
	# 남은 시간 막대(예고일 때): 띠 아래 2px, 발동 순간 0
	var fa: float = float(b["fire_at"])
	if fa > 0.0:
		var left: float = fa - t
		if left > 0.0:
			var tot: float = maxf(0.1, fa - float(b["t0"]))
			var bw: int = int(float(w - 4) * clampf(left / tot, 0.0, 1.0))
			_ui.draw_rect(Rect2(x + 2, y + h + 1, bw, 2), acc)


func _draw_card(card: Dictionary, t: float, vs: Vector2) -> void:
	var e: float = t - float(card["t0"])
	var d: float = float(card["dur"])
	var a: float = clampf(minf(e / 0.4, (d - e) / 0.5), 0.0, 1.0)
	if a <= 0.0 or _f_brush == null:
		return
	# 제목 기준선 y. 먹 띠는 y−34 ~ y+30 → 띠 아래 끝 y122(card_y 92, ≤ y122), 무당 머리 위를 덮지 않는다(design/18 §2.3).
	var y: int = maxi(int(_pf("card_y", 92.0)), int(_hud_bottom()) + 40)
	var cx: int = int(vs.x * 0.5)
	var title: String = card["title"]
	var tw: int = int(_f_brush.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 32).x)
	var sub: String = card["sub"]
	var line: String = card["line"]
	var sw: int = int(_f_bold.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x) if _f_bold != null else 0
	var lw: int = int(_f_small.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x) if (line != "" and _f_small != null) else 0
	# 먹 띠(α0.55) + 위아래 단청 1px(적·청·황 6px 마디)
	var bw: int = maxi(maxi(tw, sw + 52), lw) + 40
	var bx: int = cx - bw / 2
	var by0: int = y - 34
	var by1: int = y + 30
	_ui.draw_rect(Rect2(bx, by0, bw, by1 - by0), Color(MK.r, MK.g, MK.b, 0.55 * a))
	vis_rects["center:wave_card"] = [Rect2(bx, by0, bw, by1 - by0), Engine.get_process_frames()]
	var dc: Array[Color] = [JK, DC_GUN, HW, DC_GUN]
	var xx: int = bx
	var di: int = 0
	while xx < bx + bw:
		var sw6: int = mini(6, bx + bw - xx)
		var c6: Color = dc[di % 4]
		c6.a = 0.85 * a
		_ui.draw_rect(Rect2(xx, by0, sw6, 1), c6)
		_ui.draw_rect(Rect2(xx, by1 - 1, sw6, 1), c6)
		xx += 6
		di += 1
	var sh: Color = MK
	sh.a = a
	var col: Color = HJ
	col.a = a
	# 붓 제목은 기준선 아래로 약 8px 내려온다(받침·삐침) — 기준선을 10px 올리고 장단 줄을 2px 내려 둘 사이를 8px 띄운다
	# (톤 리뷰 11-25: '진양조 · 45' 가 붓 제목 아래 끝에 겹쳐 찍혔다, tutorial/final2/practice/01_move_z_name)
	_brush_str(Vector2(cx - tw / 2 + 2, y - 8), title, sh)
	_brush_str(Vector2(cx - tw / 2, y - 10), title, col)
	if _f_bold != null and sub != "":
		var rc: Color = JK
		rc.a = a
		_ui.draw_rect(Rect2(cx - sw / 2 - 26, y + 12, 18, 1), rc)
		_ui.draw_rect(Rect2(cx + sw / 2 + 8, y + 12, 18, 1), rc)
		var sc: Color = HJ_UI
		sc.a = a
		_ui.draw_string(_f_bold, Vector2(cx - sw / 2 + 1, y + 17), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, sh)
		_ui.draw_string(_f_bold, Vector2(cx - sw / 2, y + 16), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, sc)
	if lw > 0:
		var lc: Color = HJ3
		lc.a = a
		_ui.draw_string(_f_small, Vector2(cx - lw / 2, y + 27), line, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, lc)


## 막 배너·전조 자막(재설계 M3 J): 위쪽 1/3 의 깨끗한 먹 띠(양 끝 24px 은 옅어짐) + 붓 제목 32 + 작은 부제 12 한 줄.
##  막(ST_ACT) = 금 1px 줄 + 끝 마름모 · 위험(ST_DANGER) = 자홍 줄(04 §2) · 전조 자막(ST_OMEN, 'caption') = 줄 없이 옅은 띠,
##  느린 페이드(0.8/1.2초), 살짝 떠오름 · 다가옴(ST_DREAD, 'dread') = 자홍 줄 + 느린 페이드.
##  HUD 상단 묶음 아래에 앉는다(hud.top_bottom + 8). 할당 없음.
func _draw_act(it: Dictionary, t: float, vs: Vector2) -> void:
	var e: float = t - float(it["t0"])
	var d: float = float(it["dur"])
	var st: int = int(it["style"])
	var slow: bool = st == ST_OMEN or st == ST_DREAD
	var fin: float = _pf("omen_fade_in_sec", 0.8) if slow else 0.2
	var fout: float = _pf("omen_fade_out_sec", 1.2) if slow else 0.4
	var a: float = clampf(minf(e / fin, (d - e) / fout), 0.0, 1.0)
	if slow:
		a = a * a * (3.0 - 2.0 * a)
	if a <= 0.0 or _f_brush == null or _f_body == null:
		return
	var title: String = it["title"]
	var sub: String = it["sub"]
	var tw: int = int(_f_brush.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 32).x)
	var sw: int = int(_f_body.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x) if sub != "" else 0
	var cx: int = int(vs.x * 0.5)
	var top: int = maxi(int(_pf("act_y", 68.0)), int(_hud_bottom()) + 8)
	var bh: int = 56 if sub != "" else 42
	var bw: int = clampi(maxi(tw, sw) + 120, 260, int(vs.x) - 40)
	var bx: int = cx - bw / 2
	var core: float = (0.5 if st == ST_OMEN else 0.74) * a
	var fade: int = 24
	_ui.draw_rect(Rect2(bx + fade, top, bw - fade * 2, bh), Color(MK.r, MK.g, MK.b, core))
	for i in 6:
		var aa: float = core * float(i + 1) / 7.0
		_ui.draw_rect(Rect2(bx + i * 4, top, 4, bh), Color(MK.r, MK.g, MK.b, aa))
		_ui.draw_rect(Rect2(bx + bw - (i + 1) * 4, top, 4, bh), Color(MK.r, MK.g, MK.b, aa))
	vis_rects["center:wave_act"] = [Rect2(bx, top, bw, bh), Engine.get_process_frames()]
	if st != ST_OMEN:
		var acc: Color = K.THREAT if (st == ST_DANGER or st == ST_DREAD) else HW
		acc.a = a
		var lx0: int = bx + fade + 10
		var lx1: int = bx + bw - fade - 10
		for ly: int in [top + 3, top + bh - 4]:
			_ui.draw_rect(Rect2(lx0, ly, lx1 - lx0, 1), acc)
			for lx: int in [lx0 - 4, lx1 + 3]:
				_ui.draw_rect(Rect2(lx - 1, ly, 3, 1), acc)
				_ui.draw_rect(Rect2(lx, ly - 1, 1, 3), acc)
	var drift: float = -3.0 * clampf(e / maxf(d, 0.1), 0.0, 1.0) if slow else 0.0
	var ty: float = roundf(float(top) + 29.0 + drift)
	var sh: Color = MK
	sh.a = a
	var tc: Color = HJ2 if st == ST_OMEN else HJ_UI
	tc.a = a
	_brush_str(Vector2(cx - tw / 2 + 2, ty + 2.0), title, sh)
	_brush_str(Vector2(cx - tw / 2, ty), title, tc)
	if sub != "":
		var scol: Color = HJ3 if st == ST_OMEN else HJ2
		scol.a = a
		var sy: float = float(top + bh - 8)
		_ui.draw_string(_f_body, Vector2(cx - sw / 2 + 1, sy + 1.0), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, sh)
		_ui.draw_string(_f_body, Vector2(cx - sw / 2, sy), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, scol)


## 붓 글꼴의 가운뎃점(·)은 따옴표처럼 위로 뜬다 → 글자 높이 가운데에 먹/한지 점을 직접 찍는다(TutDraw.brush_text 와 같은 방식).
func _brush_str(pos: Vector2, s: String, col: Color) -> void:
	_brush_on(_ui, pos, s, col)


func _brush_on(ci: CanvasItem, pos: Vector2, s: String, col: Color) -> void:
	if not s.contains("·") and not s.contains("…"):
		ci.draw_string(_f_brush, pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1, 32, col)
		return
	var x: float = pos.x
	var dw: float = _f_brush.get_string_size("·", HORIZONTAL_ALIGNMENT_LEFT, -1, 32).x
	var seg: String = ""
	for i in s.length() + 1:
		var c: String = s[i] if i < s.length() else ""
		if c != "·" and c != "…" and c != "":
			seg += c
			continue
		if seg != "":
			ci.draw_string(_f_brush, Vector2(x, pos.y), seg, HORIZONTAL_ALIGNMENT_LEFT, -1, 32, col)
			x += _f_brush.get_string_size(seg, HORIZONTAL_ALIGNMENT_LEFT, -1, 32).x
			seg = ""
		if c == "·":
			ci.draw_rect(Rect2(roundf(x + dw * 0.5 - 1.5), roundf(pos.y - 12.0), 3, 3), col)
			x += dw
		elif c == "…":
			# 말줄임: 붓 글꼴의 …은 위로 뜬다 → 바닥선에 점 셋
			for k in 3:
				ci.draw_rect(Rect2(roundf(x + 3.0 + float(k) * 6.0), roundf(pos.y - 3.0), 3, 3), col)
			x += 22.0


## 화면 가장자리 표지: 월드 점이 화면 밖이면 가장자리에 붉은 마름모 + 안쪽 화살. 박에 맞춰 1px 맥동.
func _draw_edges(t: float, vs: Vector2) -> void:
	var xf: Transform2D = _ui.get_viewport().get_canvas_transform()
	var pw: Vector2 = _sim_player()
	var bp: float = _beat_pulse()
	for w: Dictionary in _warns:
		var kind: StringName = w["kind"]
		var g: Dictionary = w["geo"]
		var id: StringName = w["id"]
		var urgent: bool = float(w["fire_at"]) - t < 1.2
		if kind == &"band" or kind == &"column":
			var starts: PackedVector2Array = g.get("starts", PackedVector2Array())
			for s: Vector2 in starts:
				_edge_marker(xf * (pw + s), vs, JK, bp, urgent, false)
		elif kind == &"ring":
			_gap_edges(xf, pw, float(g.get("radius_px", 288.0)), g, vs, bp, t)
		elif id == &"elite" or id == &"midboss":  # 보스는 금줄 굿청(플레이어 중심)에 들어서므로 방향 표지 없음
			var dist: float = 13.0 * K.UNIT_PX
			_edge_marker(xf * (pw + Vector2.from_angle(float(w["ang"])) * dist), vs, HW if id != &"elite" else JK, bp, urgent, id != &"elite")
	for r: Dictionary in _rings:
		var g2: Dictionary = r["geo"]
		_gap_edges(xf, K.rndv(r["center"]), _ring_rad(r, t), g2, vs, bp, t)
	if int(director.get("phase")) == 5 and director.get("route") == &"sal_geodum":
		var lumps: PackedVector2Array = director.get("lumps")
		var idx: int = int(director.get("lump_idx"))
		if idx < lumps.size():
			_edge_marker(xf * lumps[idx], vs, HW, bp, false, true)


func _edge_marker(sp: Vector2, vs: Vector2, col: Color, bp: float, urgent: bool, big: bool) -> void:
	var inset: float = _pf("edge_inset_px", 14.0)
	var inner: Rect2 = Rect2(Vector2(inset, inset), vs - Vector2(inset, inset) * 2.0)
	if inner.has_point(sp):
		return
	var c: Vector2 = vs * 0.5
	var d: Vector2 = sp - c
	if d.length_squared() < 1.0:
		return
	var sx: float = (inner.size.x * 0.5) / maxf(0.001, absf(d.x))
	var sy: float = (inner.size.y * 0.5) / maxf(0.001, absf(d.y))
	var p: Vector2 = K.rndv(c + d * minf(sx, sy))
	var u: Vector2 = d.normalized()
	var r: int = (6 if big else 4) + (1 if bp > 0.7 else 0) + (1 if urgent else 0)
	# 위 가운데 HUD 묶음(시계·진행 바·한 줄, 가로 ±160px) 안이면 그 아래로 내린다 — 표지가 시계 숫자를 가리지 않게
	var hb: float = maxf(_hud_bottom(), SLOT_BOTTOM if _slot_on else 0.0) + 4.0 + float(r + 1)
	if p.y < hb and absf(p.x - c.x) < 160.0 + float(r + 1):
		p.y = roundf(hb)
	elif _slot_on and p.y > LANE_TOP - float(r + 1) and absf(p.x - c.x) < 200.0:
		p.y = LANE_TOP - float(r + 1)          # 아래 이야기 줄의 글을 덮지 않게
	# 마름모(외곽 흑 + 색)
	for yy in range(-r - 1, r + 2):
		var span: int = r + 1 - absi(yy)
		_ui.draw_rect(Rect2(p.x - span, p.y + yy, span * 2 + 1, 1), HK)
	for yy in range(-r, r + 1):
		var span2: int = r - absi(yy)
		_ui.draw_rect(Rect2(p.x - span2, p.y + yy, span2 * 2 + 1, 1), col)
	_ui.draw_rect(Rect2(p.x - 1, p.y - 1, 2, 2), MK)
	# 안쪽(위협이 오는 쪽의 반대 = 화면 중심 쪽)으로 갈매기
	var tip: Vector2 = p - u * float(r + 4)
	_chevron(_ui, tip, -u, 6.0, col)


# ─── 에워싸기 틈 문·화살 · 화면 정리 흡수 (재설계 M3 반복 2, 패키지 O) ────────────────────
## GATE_LAYER(6, follow_viewport, 월드 좌표): 후처리 위라 밤·용 그림자에 묻히지 않고, 몹·내 공격 위에 보인다. 자홍 예고·적 탄(7·9)은 그 위.
## 틈마다 양쪽 가장자리에 금빛 문기둥 + 청사초롱(박에 1px 맥동) + 기둥 사이 금 점선 문턱 + 틈 밖으로 흐르는 갈매기 셋.
## 무당이 원 안에 있으면 무당 둘레에 가장 가까운 틈을 가리키는 금 화살 + 그 틈까지 흐르는 금 점선(원이 다 조여들 때까지 내내).
## 틈이 화면 밖이면 UI 층 가장자리에 금 문 표지(_gap_edges, 가까운 틈이 더 크게). 원 반지름 = 시뮬과 같은 수축(R − v·t, stop 에서 멈춤).
## 9:45 화면 정리(pre_clear): 흡수 지연(vacuum_delay_sec) 뒤 vac_trail_sec 동안 화면 안 넋 구슬마다 무당 쪽으로 청록 꼬리 + 무당으로 조여드는 고리.
const GATE_POST_H: float = 20.0           # 문기둥 높이(px) — 데이터 telegraph.presenter.gate_post_h_px
const GATE_MIN_HALF_PX: float = 10.0      # 원이 조여 틈이 좁아져도 기둥 사이 최소 반폭(px)
const C_ORB: Color = Color("4fe3c1")      # 넋 구슬 소(04 §2)


func _ring_rad(r: Dictionary, t: float) -> float:
	var g: Dictionary = r["geo"]
	var e: float = t - float(r["t0"])
	return maxf(float(g.get("stop_px", 96.0)), float(g.get("radius_px", 288.0)) - float(g.get("shrink_px", 25.6)) * e)


func _ring_warn_on() -> bool:
	for w: Dictionary in _warns:
		if w["kind"] == &"ring":
			return true
	return false


func _draw_gates() -> void:
	if director == null:
		return
	var t: float = _now()
	var pr: Vector2 = _player_px()
	var bp: float = _beat_pulse()
	for w: Dictionary in _warns:
		if w["kind"] != &"ring":
			continue
		var g: Dictionary = w["geo"]
		var a_in: float = clampf((t - float(w["t0"])) / 0.4, 0.0, 1.0)
		_gate_ring(pr, float(g.get("radius_px", 288.0)), g, a_in, t, bp, pr)
	for r: Dictionary in _rings:
		var e2: float = t - float(r["t0"])
		var a_out: float = clampf((float(r["dur"]) - e2) / 0.6, 0.0, 1.0)
		_gate_ring(K.rndv(r["center"]), _ring_rad(r, t), r["geo"], a_out, t, bp, pr)
	if not _vac.is_empty():
		_draw_vacuum(t, pr)
	# 흑룡 똬리: 무당이 고리 안이면 무당 곁에 틈을 가리키는 금 화살(포위와 같은 말 — '금빛 틈으로')
	if _coil.z > 0.0 and pr.distance_to(Vector2(_coil.x, _coil.y)) < _coil.z - 6.0:
		_gap_arrow(pr, Vector2(_coil.x, _coil.y) + Vector2.from_angle(_coil.w) * _coil.z, 1.0, bp, t)


## 흑룡 똬리 (가운데 x·y, 지금 반지름, 틈 각) — 없으면 반지름 0.
var _coil: Vector4 = Vector4.ZERO
const COIL_TAG: String = "금빛 틈"


func _coil_now() -> Vector4:
	if _dragon == null or not is_instance_valid(_dragon):
		_dragon = DragonBoss.active() if not Game.tutorial_mode and Game.stage_sec() >= 600.0 else null
	if _dragon == null:
		return Vector4.ZERO
	var c: Vector4 = _dragon.coil_state()
	return c if c.x < INF else Vector4.ZERO


## 똬리 틈 이름표(UI 층): P3 글이 말하는 '금빛 틈' 이 어디인지 — 틈 바깥쪽 24px 에 금 글 한 조각. 화면 밖이면 가장자리 안으로 당긴다.
func _draw_coil_tag(vs: Vector2) -> void:
	if _coil.z <= 0.0 or _f_bold == null:
		return
	var xf: Transform2D = _ui.get_viewport().get_canvas_transform()
	var g: Vector2 = xf * (Vector2(_coil.x, _coil.y) + Vector2.from_angle(_coil.w) * (_coil.z + 24.0))
	var pl: Node2D = Game.player as Node2D
	if pl != null and (xf * pl.global_position).distance_squared_to(g) < 48.0 * 48.0:
		return   # 무당이 틈에 닿았다 — 이름표가 무당을 덮지 않게
	var w: float = _f_bold.get_string_size(COIL_TAG, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 10.0
	var x: float = roundf(clampf(g.x - w * 0.5, 6.0, vs.x - w - 6.0))
	var y: float = roundf(clampf(g.y - 8.0, SLOT_BOTTOM + 4.0, LANE_TOP - 18.0))
	_ui.draw_rect(Rect2(x, y, w, 17.0), Color(MK, 0.9))
	_ui.draw_rect(Rect2(x, y, w, 1.0), HW)
	_ui.draw_rect(Rect2(x, y + 16.0, w, 1.0), HW)
	_ui.draw_string(_f_bold, Vector2(x + 5.0, y + 12.0), COIL_TAG, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, HW_HI)


## 원 하나의 틈 문들 + (무당이 안에 있으면) 가장 가까운 틈 화살.
func _gate_ring(c: Vector2, rad: float, g: Dictionary, alpha: float, t: float, bp: float, pr: Vector2) -> void:
	var gaps: PackedFloat32Array = g.get("gaps", PackedFloat32Array())
	if gaps.is_empty() or alpha <= 0.0 or rad < 8.0:
		return
	var gh: float = maxf(float(g.get("gap_half", 0.14)), _pf("gate_min_half_px", GATE_MIN_HALF_PX) / rad)
	var view: Rect2 = _view_rect().grow(32.0)
	var best: float = 0.0
	var bd: float = INF
	for a: float in gaps:
		var u: Vector2 = Vector2(cos(a), sin(a))
		var mid: Vector2 = c + u * rad
		var d: float = mid.distance_squared_to(pr)
		if d < bd:
			bd = d
			best = a
		if not view.has_point(mid):
			continue
		var p0: Vector2 = K.rndv(c + Vector2(cos(a - gh), sin(a - gh)) * rad)
		var p1: Vector2 = K.rndv(c + Vector2(cos(a + gh), sin(a + gh)) * rad)
		# 문턱: 두 기둥 사이 금 점선(흐름) — 여기로 나간다
		var th: Color = HW
		th.a = alpha * (0.55 + 0.25 * bp)
		var across: Vector2 = p1 - p0
		var al: float = across.length()
		if al > 4.0:
			var ua: Vector2 = across / al
			var k: float = fposmod(t * 10.0, 6.0)
			while k < al - 1.0:
				_seg(_gate, p0 + ua * k, p0 + ua * minf(k + 3.0, al), th)
				k += 6.0
		# 틈 밖으로 흐르는 갈매기 셋(안 → 밖)
		var ch: Color = HW_HI
		for m in 3:
			var ph: float = fposmod(t * 1.6 + float(m) / 3.0, 1.0)
			var cc: Color = ch
			cc.a = alpha * clampf(minf(ph / 0.2, (1.0 - ph) / 0.3), 0.0, 1.0)
			_chevron(_gate, K.rndv(c + u * (rad - 22.0 + 44.0 * ph)), u, 9.0, cc)
		_gate_post(p0, alpha, bp, t, a)
		_gate_post(p1, alpha, bp, t, a + 1.7)
	if pr.distance_to(c) < rad - 6.0:
		_gap_arrow(pr, c + Vector2(cos(best), sin(best)) * rad, alpha, bp, t)


## 금빛 문기둥 + 위에 청사초롱(먹 외곽 1px, 박에 맞춰 초롱 1px 더 밝게). p = 기둥 발(월드, 정수).
func _gate_post(p: Vector2, alpha: float, bp: float, t: float, seed_: float) -> void:
	var h: float = _pf("gate_post_h_px", GATE_POST_H)
	var mk: Color = MK
	mk.a = alpha
	var gd: Color = HW
	gd.a = alpha
	var gl: Color = HW_HI
	gl.a = alpha
	var g0: Color = HW1
	g0.a = alpha
	var x: float = p.x
	var y: float = p.y
	# 받침 + 기둥(먹 테 · 금 · 왼쪽 밝은 줄)
	_gate.draw_rect(Rect2(x - 3.0, y - 2.0, 7.0, 3.0), mk)
	_gate.draw_rect(Rect2(x - 2.0, y - 1.0, 5.0, 1.0), g0)
	_gate.draw_rect(Rect2(x - 2.0, y - h, 5.0, h - 1.0), mk)
	_gate.draw_rect(Rect2(x - 1.0, y - h + 1.0, 3.0, h - 2.0), gd)
	_gate.draw_rect(Rect2(x - 1.0, y - h + 1.0, 1.0, h - 2.0), gl)
	# 갓(지붕 가로대)
	_gate.draw_rect(Rect2(x - 5.0, y - h - 2.0, 11.0, 3.0), mk)
	_gate.draw_rect(Rect2(x - 4.0, y - h - 1.0, 9.0, 1.0), gd)
	# 초롱(갓 아래에 매달림): 먹 테 7×9, 금 몸, 한지 불빛 심(박 머리·느린 깜빡임에 밝아짐)
	var lx: float = x + 3.0
	var ly: float = y - h + 2.0
	_gate.draw_rect(Rect2(lx, ly, 1.0, 2.0), mk)
	var glow: bool = bp > 0.6 or int(t * 3.0 + seed_) % 5 == 0
	var halo: Color = HW
	halo.a = alpha * (0.30 if glow else 0.18)
	_gate.draw_rect(Rect2(lx - 3.0, ly + 3.0, 9.0, 7.0), halo)
	_gate.draw_rect(Rect2(lx - 2.0, ly + 2.0, 7.0, 9.0), mk)
	_gate.draw_rect(Rect2(lx - 1.0, ly + 3.0, 5.0, 7.0), gl if glow else gd)
	var core: Color = HJ_UI
	core.a = alpha
	_gate.draw_rect(Rect2(lx, ly + 5.0, 3.0, 3.0), core)
	_gate.draw_rect(Rect2(lx - 1.0, ly + 3.0, 5.0, 1.0), Color(JK, alpha))     # 초롱 윗단(붉은 비단 띠)
	_gate.draw_rect(Rect2(lx - 1.0, ly + 9.0, 5.0, 1.0), Color(JK, alpha))


## 무당 둘레 금 화살(가장 가까운 틈 쪽, 몸 가운데에서 30px) + 화살 끝에서 틈까지 흐르는 금 점선.
func _gap_arrow(pr: Vector2, gp: Vector2, alpha: float, bp: float, t: float) -> void:
	var o: Vector2 = pr + Vector2(0.0, -14.0)
	var seg: Vector2 = gp - o
	var ln: float = seg.length()
	if ln < 40.0:
		return
	var u: Vector2 = seg / ln
	var n: Vector2 = Vector2(-u.y, u.x)
	var s: float = 1.0 + (0.12 if bp > 0.6 else 0.0)
	var base: Vector2 = o + u * 26.0
	var tip: Vector2 = o + u * (26.0 + 15.0 * s)
	var tri: PackedVector2Array = PackedVector2Array([K.rndv(tip), K.rndv(base + n * 8.0 * s), K.rndv(base + u * 4.0), K.rndv(base - n * 8.0 * s)])
	var mk: Color = MK
	mk.a = alpha
	var out: PackedVector2Array = PackedVector2Array([K.rndv(tip + u * 1.5), K.rndv(base + n * 9.5 * s - u), K.rndv(base + u * 3.0), K.rndv(base - n * 9.5 * s - u)])
	_gate.draw_colored_polygon(out, mk)
	var gd: Color = HW
	gd.a = alpha
	_gate.draw_colored_polygon(tri, gd)
	var hi: Color = HJ_UI
	hi.a = alpha
	_seg(_gate, base + u * 6.0, tip - u * 2.0, hi)
	# 화살 끝 → 틈: 흐르는 금 점선
	var gold: Color = HW
	gold.a = alpha * (0.55 + 0.35 * bp)
	var step: float = 12.0
	var k: float = 44.0 + fposmod(t * 40.0, step)
	while k < ln - 8.0:
		var p: Vector2 = o + u * k
		_seg(_gate, p, p + u * 5.0, gold)
		k += step


## 틈이 화면 밖일 때 UI 층 가장자리 금 문 표지(무당에게 가장 가까운 틈은 크게). 안쪽 화살 대신 '그쪽으로 나가라' 바깥 갈매기.
func _gap_edges(xf: Transform2D, c: Vector2, rad: float, g: Dictionary, vs: Vector2, bp: float, t: float) -> void:
	var gaps: PackedFloat32Array = g.get("gaps", PackedFloat32Array())
	var pw: Vector2 = _sim_player()
	if pw.distance_to(c) > rad + 8.0:
		return                                   # 이미 원 밖으로 빠져나왔다
	var best: int = -1
	var bd: float = INF
	for i in gaps.size():
		var d: float = (c + Vector2(cos(gaps[i]), sin(gaps[i])) * rad).distance_squared_to(pw)
		if d < bd:
			bd = d
			best = i
	var inset: float = _pf("edge_inset_px", 14.0) + 4.0
	# 위쪽 HUD 묶음(시계·흐름 막대·다음 줄·할 일 줄) 아래 끝 + 문 그림 높이(문 12 + 테 2 + 갈매기 ~12)보다 아래로 — 글을 덮지 않게
	# (C 요청 R-1, M4 반복 2: 9:03 '금빛 틈으로 나가세요' 할 일 줄 위에 겹쳤다). 데이터 값(72)은 하한.
	var top: float = maxf(_pf("gate_edge_top_px", 72.0), maxf(_hud_bottom(), SLOT_BOTTOM if _slot_on else 0.0) + 26.0)
	var bot: float = LANE_TOP - 8.0 if _slot_on else vs.y - inset      # 아래 이야기 줄 위(심사 9: 금 문 표지가 '남았다' 글자를 덮었다)
	var inner: Rect2 = Rect2(inset, top, vs.x - inset * 2.0, bot - top)
	for i2 in gaps.size():
		var sp: Vector2 = xf * (c + Vector2(cos(gaps[i2]), sin(gaps[i2])) * rad)
		if inner.has_point(sp):
			continue
		var cc: Vector2 = inner.get_center()
		var d2: Vector2 = sp - cc
		if d2.length_squared() < 1.0:
			continue
		var sx: float = (inner.size.x * 0.5) / maxf(0.001, absf(d2.x))
		var sy: float = (inner.size.y * 0.5) / maxf(0.001, absf(d2.y))
		var p: Vector2 = K.rndv(cc + d2 * minf(sx, sy))
		var u: Vector2 = d2.normalized()
		var big: bool = i2 == best
		var w: float = 9.0 if big else 6.0
		var h: float = 12.0 if big else 8.0
		if bp > 0.7:
			h += 1.0
		# 문(먹 외곽 · 금 두 기둥 + 갓)
		_ui.draw_rect(Rect2(p.x - w - 2.0, p.y - h - 2.0, w * 2.0 + 5.0, h + 4.0), HK)
		_ui.draw_rect(Rect2(p.x - w - 1.0, p.y - h - 1.0, w * 2.0 + 3.0, 2.0), HW)
		_ui.draw_rect(Rect2(p.x - w, p.y - h + 1.0, 2.0, h), HW)
		_ui.draw_rect(Rect2(p.x + w - 1.0, p.y - h + 1.0, 2.0, h), HW)
		_ui.draw_rect(Rect2(p.x - w + 2.0, p.y - h + 3.0, w * 2.0 - 3.0, 1.0), HW1)
		# 바깥쪽(틈 쪽)으로 흐르는 갈매기
		var ph: float = fposmod(t * 2.0, 1.0) * 4.0
		_chevron(_ui, K.rndv(p + u * (h * 0.5 + 6.0 + ph) - Vector2(0.0, h * 0.5)), u, 7.0 if big else 5.0, HW_HI)


## 9:45 화면 정리 흡수: 흡수 시작(t0 + vd)부터 화면 안 넋 구슬마다 무당 반대쪽으로 청록 꼬리(거리에 비례, 2단) + 첫 0.7초 조여드는 고리.
func _draw_vacuum(t: float, pr: Vector2) -> void:
	var e: float = t - float(_vac["t0"]) - float(_vac["vd"])
	if e < -0.1:
		return
	var o: Vector2 = pr + Vector2(0.0, -14.0)
	var view: Rect2 = _view_rect()
	var dur: float = _pf("vac_trail_sec", 2.6)
	var fade: float = clampf((dur - e) / 0.5, 0.0, 1.0)
	# 조여드는 고리(화면 가장자리 → 무당), 0.7초
	if e >= 0.0 and e < 0.7:
		var k: float = e / 0.7
		var rr: float = lerpf(340.0, 22.0, k * k)
		var rc: Color = HJ_UI
		rc.a = 0.75 * (1.0 - k * 0.5)
		_dashed_circle(_gate, o, rr, rc, 6.0, 4.0, -t * 60.0, 1, view)
		var rc2: Color = C_ORB
		rc2.a = 0.55 * (1.0 - k * 0.5)
		_dashed_circle(_gate, o, rr + 3.0, rc2, 3.0, 7.0, t * 40.0, 1, view)
	var pk: PickupManager = Game.pickups as PickupManager
	if pk == null or fade <= 0.0:
		return
	var tail_a: Color = C_ORB
	tail_a.a = 0.95 * fade
	var tail_b: Color = Color("2f8c86")
	tail_b.a = 0.8 * fade
	var drawn: int = 0
	var n: int = mini(pk.alive.size(), pk.px.size())
	for i in n:
		if pk.alive[i] == 0:
			continue
		var p: Vector2 = Vector2(pk.px[i], pk.py[i])
		if not view.has_point(p):
			continue
		var dv: Vector2 = p - o
		var dl: float = dv.length()
		if dl < 14.0:
			continue
		var u: Vector2 = dv / dl
		var tl: float = clampf(dl * 0.12, 6.0, 30.0)
		_seg(_gate, p + u * 2.0, p + u * (tl * 0.5), tail_a)
		_seg(_gate, p + u * (tl * 0.5), p + u * tl, tail_b)
		drawn += 1
		if drawn >= 160:
			break
