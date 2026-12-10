extends Control
## 런 HUD(640×360 기준, 앵커는 크기 따라감). 소유: ui.
## 레이아웃: data/ui_hud_layout.json · design/11 §5 (v0.10 '상단 띠 + 발밑' 2 시선 지점).
##  상단: 원혼 구슬 바(+Lv) / 좌: 신통 인장·무구 6칸·정기 바 / 가운데: 시계 'mm:ss / 20:00'·진행 줄·목표 줄(UiCopy.GOAL)·의례 슬롯(기운 ↔ 시험 게이지 ↔ 보스 한)
##        / 우: 강신 4칸 / 공수 레인(y64) / 아래: 연속 굿 칩·추임새 슬램.
##  발밑 호(신명·영가)·정기 바·풀릴 기색 화살표·고리 예상선·힌트 줄은 자식 Guide(ui/guide.gd)가 그린다.
## 갱신: 신호로 상태 갱신, 그리기만 매 프레임(문자열은 값이 바뀔 때만 만든다 — 매 프레임 할당 없음).
## 블록(Block)마다 modulate 로 근접 투명화(5.5: 플레이어가 32 lpx 안이면 35%).

const GUIDE_SCRIPT: Script = preload("res://ui/guide.gd")
const LEDGER_SCRIPT: Script = preload("res://ui/run_ledger.gd")

const B_XP: int = 0
const B_TL: int = 1
const B_TC: int = 2
const B_TR: int = 3
const B_MISC: int = 4
const B_GIUN: int = 5

## 그리기 블록: 부모 HUD 의 _draw_block 으로 위임(블록별 투명도)
class Block extends Control:
	var draw_cb: Callable
	var which: int = 0

	func _draw() -> void:
		draw_cb.call(self, which)


var _blocks: Array[Control] = []
var _alpha: PackedFloat32Array = PackedFloat32Array([1, 1, 1, 1, 1])
var guide: Control = null
var ledger: Node = null

# 폰트
var _f_body: Font
var _f_bold: Font
var _f_small: Font
var _f_tiny: Font
var _f_brush: Font
var _paper: Texture2D
var _seal_glyph: String = ""

# 원혼 바·레벨
var _xp_show: float = 0.0
var _lv_s: String = "Lv 1"
var _lv_pop: float = 0.0
# 시계
var _clock_s: String = "00:00"
var _clock_last: int = -1
var _boss_time: float = 1200.0
var _end_s: String = " / 20:00"     # 시계 뒤 끝 시각(design/19 §1.3)
# 목표 줄(design/19 §1.3 — 시계 아래 상시 한 줄, 가운데 슬롯 아님: top:goal)
var _goal_s: String = ""
var _goal_icon: int = 0             # 0 없음 1 사자 2 ! 3 신령 점 4 ◆ 5 ○
var _goal_id: String = ""
var _danger_t0: float = -1.0         # '위험' 목표 줄이 켜진 시각(이어지면 danger_long)
var _goal_flash: float = 0.0
var _goal_poll: float = 0.0
var _has_white: bool = false
var _white_name: String = "흰 무기"
var _first_ring: bool = false
var _settle: bool = false            # 저승사자 정산(읍·살 거둠) 중
var _boss_form: StringName = &""
var _box_goal_until: float = -1.0    # 첫 강한 귀신 상자(게임 시각까지 목표 줄)
var _box_goal_said: bool = false
var _first_run: bool = false         # Save.runs_done() == 0(첫 판: 5:00 전 공수 인용 끔)
var _bonus_s: String = ""            # Save.run_start_bonus_lines()(분할 E) — 있을 때만
var _next_goal_s: String = ""        # Save.next_goal_line()(분할 E) — 있을 때만
var _sal_checked: bool = false
var _sal_on: bool = true             # 원한 줄: 원귀가 켜진 판에서만(처음 두 판 보조 중엔 살기 20↑부터)
# 박
var _beat_k: float = 0.0
var _beat_down: bool = false
# 거리
var _geori_name: String = ""
var _geori_t: float = 99.0          # 전환 뒤 실시간 경과
var _geori_first: bool = true
# 시련
var _trial_times: PackedFloat32Array = PackedFloat32Array()
var _trial_dur: float = 30.0
var _trial_active: bool = false
var _trial_slot: int = 0
var _trial_name: String = ""
var _trial_head: String = ""
var _trial_t0: float = 0.0
var _wieom: float = 0.0
var _gaho: float = 0.0
var _trial_msg: String = ""
var _trial_msg_t: float = 0.0
var _chip_s: String = ""
var _chip_sec: int = -1
# 강신 4칸
var _gs_glyph: PackedStringArray = PackedStringArray(["", "", "", ""])
var _gs_face: PackedInt32Array = PackedInt32Array([0, 0, 0, 0])   # 0 빈칸 1 위엄 2 가호
var _gs_half: PackedByteArray = PackedByteArray([0, 0, 0, 0])
var _gs_pop: PackedFloat32Array = PackedFloat32Array([0, 0, 0, 0])
# 굿판의 기운(넋 비율 N, 살기 트랙)
var _n_show: float = 0.5
var _h_s: String = "0"
var _t_s: String = "0"
var _h_last: int = -1
var _t_last: int = -1
const HUD_CHIP_OL: Array[Vector2] = [Vector2(-1, 0), Vector2(2, 0), Vector2(0, -1), Vector2(1, -1), Vector2(0, 1), Vector2(1, 1)]   # 굵은 칩 글(x, x+1) 둘레 1px
var _h_short: String = "0"          # _short_num(_h_last) — 값이 바뀔 때만 만든다
var _t_short: String = "0"
var _h_short_w: float = -1.0        # 위 문자열 폭(-1 = 다시 잼)
var _t_short_w: float = -1.0
var _lbl_w: PackedFloat32Array = PackedFloat32Array([-1, -1])   # '풀어 줌'·'처치' 폭
# 시계 글 폭 캐시(_clock_s·_end_s 가 바뀔 때만 다시 잰다)
var _tc_cs: String = ""
var _tc_es: String = ""
var _tc_w1: float = 0.0
var _tc_w2: float = 0.0
var _knot_crossed: PackedByteArray = PackedByteArray([0, 0, 0])
var _knot_flash: PackedFloat32Array = PackedFloat32Array([0, 0, 0])
var _giun_flash: float = 0.0
var _giun_vis: float = 1.0           # 첫 판은 길잡이가 설명할 때(2분·살기 20) 드러낸다(unlock_table run1 hud_hidden)
var _giun_on: bool = true
var _sal_big: float = 0.0            # 살 안내 중 살기 트랙 4px
# 보스
var _boss_handle: int = -1
var _boss_name: String = ""
# 중간보스(wave_event midboss: handle·limit_sec) — 의례 슬롯에 이름·한 바·남은 시간
var _mb_handle: int = -1
var _mb_name: String = ""
var _mb_t0: float = 0.0
var _mb_limit: float = 90.0
# 무구 칸: 진화 준비(Lv8 + 짝) 맥박 · 진화/결합 표식
var _slot_evo: PackedByteArray = PackedByteArray([0, 0, 0, 0, 0, 0])
var _evo_poll: float = 0.0
# 무구 칸
var _icons: Dictionary = {}          # weapon_id -> Texture2D(16)
var _slot_flash: PackedFloat32Array = PackedFloat32Array([0, 0, 0, 0, 0, 0])
var _slot_new: PackedFloat32Array = PackedFloat32Array([0, 0, 0, 0, 0, 0])
# 정기
var _hp_show: float = 1.0
var _hp_trail: float = 1.0
var _hp_hit: float = 0.0
var _hp_s: String = ""
var _hp_last: int = -1
# 공수·물결 예고 레인
var _lane_text: String = ""
var _lane_t: float = 0.0
var _lane_gold: bool = true
var _lane_queue: PackedStringArray = PackedStringArray()
var _lane_qgold: PackedByteArray = PackedByteArray()
var _lane_qdur: PackedFloat32Array = PackedFloat32Array()
# 가장자리 레인(왼쪽 위, 무구 칸 아래): 맛보기 공수(prio<2)·길흉 상자 결과(design/18 §2.1). 화면 가운데를 비운다.
var _edge_text: PackedStringArray = PackedStringArray()   # 줄(최대 2)
var _edge_t: float = 0.0
var _edge_gold: bool = false
var _edge_next: String = ""
var _edge_next_gold: bool = false
## 가시성 측정(tests/vis_probe.gd): 이번 프레임에 그린 화면 글 사각형. 키 → [Rect2(640×360 기준), 그린 프레임].
var vis_rects: Dictionary = {}
const LANE_SEC: float = 2.0       # 위 레인 수명 2.5→2.0(design/18 §2.3)
const LANE_QUEUE: int = 1         # 대기열 2→1
const EDGE_SEC: float = 2.0
const EDGE_W: float = 176.0       # 기운 바 왼쪽 라벨('풀어 줌 ○ N', x≈190~) 앞에서 멈춘다(design/19 §4.4)
# 연속 굿
var _streak: PackedInt32Array = PackedInt32Array([0, 0])          # 0 해원 1 퇴치
var _streak_last: PackedFloat32Array = PackedFloat32Array([-10, -10])
var _streak_s: PackedStringArray = PackedStringArray(["", ""])
var _streak_vis: PackedFloat32Array = PackedFloat32Array([0, 0])
var _streak_stage: PackedInt32Array = PackedInt32Array([0, 0])
var _streak_pop: PackedFloat32Array = PackedFloat32Array([-10, -10])   # 처치마다 1f +2px 팝(실시간)
var _streak_hot: PackedFloat32Array = PackedFloat32Array([0, 0])       # 10·25·50·100 테 주색 0.15초
var _slam_text: String = ""
var _slam_t: float = 0.0
var _slam_col: Color = UiKit.HANJI
var _slam_last: float = -100.0
# 신명 오름
var _oreum: bool = false
var _oreum_t: float = 0.0
# 스테이지 1 정리(재설계 M1 — waves_stage1.trials_enabled / possession_enabled / wongwi_return_enabled). 게이트·숨김만, HUD 재작성은 M3.
#   _lean(시련 꺼진 실전): 강신 4칸·진행 줄 시련 눈금·시련 목표 줄·시련 막대·굿판의 기운 줄(넋 비율·라벨·원한 줄)을 그리지 않는다
#   → 상단 글은 시계·목표 줄 2줄. 연속 처치 칩은 오른쪽 아래 작은 칩 하나.
var _lean: bool = false
var _hapil_on: bool = true           # 합일(18:00)이 있는 판인가(시련·빙의 모두 켜짐)
var _hapil_t: float = -1.0           # 진행 줄 합일 눈금(waves_stage1.trials[type=hapil].time_sec) — 예전엔 _trial_times 에 안 들어가 죽은 코드였다
var _wongwi_on: bool = true          # 원귀 회귀가 켜진 판(원한 줄·원한 목표 줄)
var _lane_vis: bool = false          # 이번 프레임 공수 레인을 그리는가(가운데 슬롯 prio 1 을 쥔다)
# 디버그 줄(F10)
var _debug_on: bool = false
var _debug_s: String = ""
var _debug_tick: int = 0

const COMBO_THR: Array[int] = [20, 40, 80, 150]
const BOX_GRADE: Array[String] = ["소길", "중길", "대길"]
const OBANG: Array[Color] = [Color("2a5caa"), Color("c8322d"), Color("e8b931"), Color("e9dcc0"), Color("1a1a1a")]


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiKit.setup_fonts()
	UiSettings.apply()
	_f_body = UiKit.body()
	_f_bold = UiKit.bold()
	_f_small = UiKit.small()
	_f_tiny = UiKit.tiny()
	_f_brush = UiKit.brush()
	_paper = UiKit.skin("tile_hanji_paper.png")
	# 신통 인장: 한글 첫 글자(판 안 HUD 에 한자 없음, design/19 §4.4)
	_seal_glyph = UiKit.char_name(String(Game.char_id)).left(1)
	_first_run = Save.runs_done() == 0
	_read_meta_lines()
	for i in 6:
		var b: Block = Block.new()
		b.draw_cb = _draw_block
		b.which = i
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(b)
		_blocks.append(b)
	guide = GUIDE_SCRIPT.new() as Control
	guide.name = "Guide"
	add_child(guide)
	move_child(guide, 0)          # 월드 오버레이는 HUD 블록 아래
	ledger = LEDGER_SCRIPT.new() as Node
	ledger.name = "RunLedger"
	add_child(ledger)
	_boss_time = Data.num("waves_stage1", "boss_time_sec", 1200.0)
	_end_s = " / " + K.fmt_time(_boss_time)
	Events.ring_closed.connect(func(_a: int, h: int, _c: Vector2) -> void: _first_ring = _first_ring or h > 0)
	_trial_dur = Data.num("deities", "constants.trial_duration_s", 30.0)
	var trials_on: bool = Game.tutorial_mode or TrialDirector.stage_flag("trials_enabled", true)
	_hapil_on = trials_on and (Game.tutorial_mode or TrialDirector.stage_flag("possession_enabled", true))
	_wongwi_on = Game.tutorial_mode or TrialDirector.stage_flag("wongwi_return_enabled", true)
	_lean = not trials_on
	var tr: Variant = Data.get_value("waves_stage1", "trials", [])
	if tr is Array and trials_on:
		for e: Variant in tr:
			if not (e is Dictionary):
				continue
			var ty: String = String((e as Dictionary).get("type", "trial"))
			if ty == "trial":
				_trial_times.append(float((e as Dictionary).get("time_sec", 0)))
			elif ty == "hapil" and _hapil_on:
				_hapil_t = float((e as Dictionary).get("time_sec", 1080))
	Events.level_up.connect(_on_level_up)
	Events.geori_changed.connect(_on_geori)
	Events.beat.connect(_on_beat)
	Events.trial_warn.connect(_on_trial_warn)
	Events.trial_start.connect(_on_trial_start)
	Events.trial_gauge_changed.connect(_on_trial_gauge)
	Events.trial_end.connect(_on_trial_end)
	Events.trial_resolved.connect(_on_trial_resolved)
	Events.wongwi_return.connect(_on_wongwi)
	Events.sinmyeong_oreum.connect(_on_oreum)
	Events.enemy_killed.connect(_on_killed)
	Events.weapon_added.connect(_on_weapon_added)
	Events.weapon_leveled.connect(_on_weapon_leveled)
	Events.weapon_evolved.connect(_on_weapon_evolved)
	Events.player_damaged.connect(_on_player_damaged)
	Events.gongsu_spoken.connect(_on_gongsu)
	Events.box_opened.connect(_on_box_opened)
	Events.boss_spawned.connect(_on_boss_spawned)
	Events.boss_resolved.connect(func(_h: int, _k: StringName, _n: float) -> void: _boss_handle = -1)
	Events.wave_event.connect(_on_wave_event)
	Events.settlement_started.connect(func(_r: StringName, _p: Dictionary) -> void: _settle = true)
	_on_geori(Beat.geori_id, Beat.bpm, Beat.jangdan)
	_lv_s = "Lv %d" % maxi(1, Game.level)
	# 실전: 기운 바(넋 ↔ 살)는 첫 판에도 처음부터 보인다(2026-11-26 사용자 피드백 — 첫 판 2분 숨김이 '빠진 UI'로 보였다).
	#   길잡이는 2분(또는 살기 20)에 그대로 깜빡이며 한 줄 설명한다(guide.gd).
	# 연습 굿판: 기운 바는 '살' 단계에서 디렉터가 reveal_giun() 으로 연다(design/17 §5.1)
	if Game.tutorial_mode:
		_giun_on = false
		_giun_vis = 0.0


# ─── 이벤트 ─────────────────────────────────────────────────────────────

func _on_level_up(l: int) -> void:
	_lv_s = "Lv %d" % l
	_lv_pop = 0.4
	# 레벨업 고르기 창이 가운데를 쓴다 — 가운데 슬롯 prio 3(거리 카드·붓은 비킨다)
	if Juice.has_method(&"claim_center"):
		Juice.call(&"claim_center", &"level_up", 3, 0.6)


func _on_geori(id: StringName, _bpm: float, _jangdan: StringName) -> void:
	var g: Dictionary = UiKit.geori_def(id)
	_geori_name = String(g.get("name_ko", String(id).trim_prefix("geori_")))
	_geori_t = 0.0
	# 거리(막) 카드는 waves(wave_presenter)가 그린다 — HUD 는 거리 줄·장단을 그리지 않는다(design/19 §4.4)
	_geori_first = false


## '신당의 힘'(Save.run_start_bonus_lines)·'이번 판 목표'(Save.next_goal_line) 한 줄. 없으면 빈 문자열.
func _read_meta_lines() -> void:
	_bonus_s = ""
	_next_goal_s = ""
	if Game.tutorial_mode:
		return
	# 신당의 힘: 앞 2개만(목표 줄 한 줄에 맞게), 나머지는 '외 N'
	var bl: PackedStringArray = Save.run_start_bonus_lines()
	if not bl.is_empty():
		var shown: PackedStringArray = bl.slice(0, 2)
		_bonus_s = " · ".join(shown) + ((" 외 %d" % (bl.size() - shown.size())) if bl.size() > shown.size() else "")
	# 기록이 없는 첫 판은 건너뛴다 — 첫 13초에 목표가 세 번 바뀌어 보였다(2:40 '곧 신령의 시험' 줄이 같은 말을 한다)
	if Save.runs_done() > 0:
		_next_goal_s = Save.next_goal_line()


func _on_beat(_idx: int, down: bool) -> void:
	_beat_k = 1.0
	_beat_down = down


func _on_trial_warn(_slot: int, _d: StringName, _in_sec: float) -> void:
	_giun_flash = 0.6


func _on_trial_start(slot: int, deity: StringName) -> void:
	_trial_active = true
	_trial_slot = slot
	_trial_name = UiKit.deity_name(String(deity))
	_trial_head = "%s의 시험" % _trial_name
	_trial_t0 = Game.time_sec()
	_wieom = 0.0
	_gaho = 0.0
	_giun_flash = 0.8


func _on_trial_gauge(_slot: int, w: float, g: float) -> void:
	_wieom = w
	_gaho = g


func _on_trial_end(slot: int, deity: StringName, winner: StringName) -> void:
	_trial_active = false
	if winner == &"wieom":
		_trial_msg = "%s · 싸워 이겼다" % UiKit.deity_name(String(deity))
		_set_gangsin(slot, deity, 1, true)
	elif winner == &"gaho":
		_trial_msg = "%s · 모셔 드렸다" % UiKit.deity_name(String(deity))
		_set_gangsin(slot, deity, 2, true)
	else:
		_trial_msg = "시험이 지나갔다"
	_trial_msg_t = 2.5


func _on_trial_resolved(slot: int, deity: StringName, face: StringName, complete: bool) -> void:
	_set_gangsin(slot, deity, 1 if face == &"wieom" else 2, complete)


func _set_gangsin(slot: int, deity: StringName, face: int, complete: bool) -> void:
	var k: int = clampi(slot - 1, 0, 3)
	# 신령 인장: 한글 첫 글자(장·제·산·용). 한자는 쉼 메뉴·도감에만(design/19 §4.4)
	_gs_glyph[k] = UiKit.deity_name(String(deity)).left(1)
	_gs_face[k] = face
	_gs_half[k] = 0 if complete else 1
	_gs_pop[k] = 0.6


func _on_wongwi(threshold: int) -> void:
	var k: int = clampi(threshold / 25 - 1, 0, 2)
	_knot_crossed[k] = 1
	_knot_flash[k] = 1.2
	_giun_flash = 1.0


func _on_oreum(on: bool) -> void:
	_oreum = on
	_oreum_t = 0.0


func _on_killed(_h: int, _sp: StringName, _pos: Vector2, kind: StringName, _cause: StringName, tier: StringName) -> void:
	var k: int = 0 if kind == K.KIND_HAEWON else 1
	var now: float = Game.time_sec()
	if not _box_goal_said and _first_run and String(tier) == "elite" and not Game.tutorial_mode:
		_box_goal_said = true
		_box_goal_until = now + 5.0
	if now - _streak_last[k] <= 2.0:
		_streak[k] += 1
	else:
		_streak[k] = 1
		_streak_stage[k] = 0
	_streak_last[k] = now
	var n: int = _streak[k]
	_streak_pop[k] = Time.get_ticks_msec() / 1000.0
	if n == 10 or n == 25 or n == 50 or n == 100:
		_streak_hot[k] = 0.15
	if n >= 5:
		_streak_s[k] = ("풀어 줌 ×%d" if k == 0 else "처치 ×%d") % n
	# 추임새 슬램(붓 큰 글자)은 haewon(haewon_system.slam, combat_core.chuimsae)이 그린다 — HUD 는 연속 칩만(중복 금지)


func _on_weapon_added(id: StringName, slot: int) -> void:
	if slot >= 0 and slot < 6:
		_slot_new[slot] = 1.0
	_icon_of(id)
	if not _has_white and String(Data.weapon(String(id)).get("color", "")) == "white":
		_has_white = true
		_white_name = "방울" if String(id).begins_with("wpn_bangul") else "흰 무기"


func _on_weapon_leveled(id: StringName, _lv: int) -> void:
	var wm: WeaponManager = Game.weapons as WeaponManager
	if wm == null:
		return
	for i in wm.slot_count():
		var w: WeaponBase = wm.weapon_at(i)
		if w != null and w.id == id:
			_slot_flash[i] = 0.6


func _on_weapon_evolved(_from: StringName, to_id: StringName) -> void:
	_icon_of(to_id)


func _on_player_damaged(_amount: float, _src: StringName, _hp: float, _hp_max: float) -> void:
	_hp_hit = 0.35


func _on_gongsu(deity: StringName, trigger: StringName, s: String) -> void:
	# 합일 호명 말은 trial_hud 큰 글자가 이미 말한다 — 위 레인에 되풀이하지 않는다(design/18 §2.3)
	if trigger == &"gs_hapil_word":
		return
	# 첫 판 5:00 전에는 공수 인용을 띄우지 않는다(새 이름을 줄인다, design/19 §3·§4.7-8)
	if _first_run and Game.time_sec() < 300.0:
		return
	# 신령 공수는 trial_director 의 prio 를 읽는다. 신령 없는 공수(손님 행차·씨름 등 '할 일')는 위 레인.
	var prio: int = 2
	if deity != &"":
		var rr: Node = Game.run_root
		var td: TrialDirector = (rr.get("trials") as TrialDirector) if rr != null else null
		if td != null:
			prio = td.gongsu_prio
	if prio < 2:
		_push_edge("「%s」" % s, false)
		return
	# 위 띠(예고 띠)·시련 안내판이 떠 있으면 버린다 — 위 구역은 한 번에 1개(design/18 §2.1)
	if _trial_panel_on() or _banner_on() or _card_on():
		return
	_push_lane("「%s」" % s, true, LANE_SEC)


## 예고 띠(waves 의 위 띠)가 떠 있는가.
func _banner_on() -> bool:
	var rr: Node = Game.run_root
	var sd: Node = rr.get("spawn") as Node if rr != null else null
	var pr: Node = sd.get("presenter") as Node if sd != null else null
	return pr != null and pr.has_method(&"banner_on") and bool(pr.call(&"banner_on"))


## 거리 카드가 지금 그려지는가(waves).
func _card_on() -> bool:
	var rr: Node = Game.run_root
	var sd: Node = rr.get("spawn") as Node if rr != null else null
	var pr: Node = sd.get("presenter") as Node if sd != null else null
	return pr != null and pr.has_method(&"card_on") and bool(pr.call(&"card_on"))


## 가장자리 레인 공개 입구(패시브 발동 알림 등 다른 모듈용).
func push_edge(s: String, gold: bool = false) -> void:
	if Game.tutorial_mode:
		return
	_push_edge(s, gold)


## 가장자리 레인에 한 줄(최대 2줄로 접음). 떠 있으면 다음 1개만 기다린다.
func _push_edge(s: String, gold: bool) -> void:
	if _edge_t > 0.0:
		_edge_next = s
		_edge_next_gold = gold
		return
	var es: int = UiKit.sz(&"body")
	_edge_text = UiKit.wrap(UiKit.font_sz(es), es, s, _edge_w() - 8.0, 2)
	_edge_gold = gold
	_edge_t = EDGE_SEC


## 가장자리 레인 폭: 글자 크게면 넓힌다.
func _edge_w() -> float:
	return EDGE_W if not UiKit.text_large else 220.0


## 길흉 상자 결과 이름: 패시브는 name_ko(원시 ID 'psv_…' 를 찍지 않는다), 무구는 무구 이름.
func _box_item_name(id: String) -> String:
	var pd: Dictionary = Data.passive(id)
	if not pd.is_empty():
		return String(pd.get("name_ko", id))
	var wn: String = UiKit.weapon_name(id)
	if wn != id:
		return wn
	return id.trim_prefix("psv_").trim_prefix("wpn_")


## 길흉 상자·넋함: 내용은 이미 적용됨 — 공수 레인에 한 줄 알림(예고 띠는 waves 가 그리므로 wave_warn 은 받지 않는다)
func _on_box_opened(_box: StringName, grade: int, results: Array, _bonus: float, _pos: Vector2) -> void:
	var gname: String = BOX_GRADE[clampi(grade, 0, 2)]
	# 같은 이름은 '초혼 적삼 ×3' 으로 합친다(나온 순서 유지, 최대 3가지)
	var names: PackedStringArray = PackedStringArray()
	var counts: PackedInt32Array = PackedInt32Array()
	for r: Variant in results:
		if r is Dictionary:
			var id: String = String((r as Dictionary).get("id", ""))
			if id == "":
				continue
			var nm: String = _box_item_name(id)
			var k: int = names.find(nm)
			if k >= 0:
				counts[k] += 1
			elif names.size() < 3:
				names.append(nm)
				counts.append(1)
	var parts: PackedStringArray = PackedStringArray()
	for i in names.size():
		parts.append(names[i] if counts[i] <= 1 else "%s ×%d" % [names[i], counts[i]])
	var s: String = "상자 · %s" % gname
	if not parts.is_empty():
		s += " — " + " · ".join(parts)
	# 맛보기 글 → 왼쪽 위 가장자리 레인(design/18 §2.1)
	_push_edge(s, grade >= 2)


func _push_lane(s: String, gold: bool, dur: float = LANE_SEC) -> void:
	if _lane_t > 0.0:
		if _lane_queue.size() < LANE_QUEUE:
			_lane_queue.append(s)
			_lane_qgold.append(1 if gold else 0)
			_lane_qdur.append(dur)
		return
	_lane_text = s
	_lane_gold = gold
	_lane_t = dur


# ─── 길잡이(guide)가 부르는 공개 함수 ───────────────────────────────────

## 공수 레인(y64) 한 줄. gold = 금 테·황 글자
func push_lane(s: String, gold: bool = true, dur: float = LANE_SEC) -> void:
	_push_lane(s, gold, dur)


func flash_giun(sec: float) -> void:
	_giun_flash = maxf(_giun_flash, sec)


## 살 안내: 매듭 셋을 번쩍이고 살기 트랙을 잠시 4px 로
func flash_knots(sec: float) -> void:
	for i in 3:
		_knot_flash[i] = maxf(_knot_flash[i], sec)
	_sal_big = sec
	_giun_flash = maxf(_giun_flash, 0.6)
	reveal_giun()


func reveal_giun() -> void:
	_giun_on = true


## 중간보스: 이름·한 바·남은 시간(의례 슬롯). 보스 > 중간보스 > 시련 > 기운
func _on_wave_event(id: StringName, p: Dictionary) -> void:
	if id != &"midboss":
		return
	_mb_handle = int(p.get("handle", -1))
	_mb_limit = maxf(1.0, float(p.get("limit_sec", 90.0)))
	_mb_t0 = Game.time_sec()
	_mb_name = UiKit.enemy_name(String(p.get("species", "")))


func _on_boss_spawned(handle: int, species: StringName, form: StringName) -> void:
	_boss_handle = handle
	_boss_form = form
	_boss_name = UiKit.enemy_name(String(species))
	_on_boss_bar_shown()


func _on_boss_bar_shown() -> void:
	_giun_flash = 0.8


func _icon_of(id: StringName) -> Texture2D:
	if _icons.has(id):
		return _icons[id]
	var t: Texture2D = UiKit.weapon_icon(String(id), true)
	_icons[id] = t
	return t


# ─── 프레임 ─────────────────────────────────────────────────────────────

func _process(delta: float) -> void:
	# 시계(1Hz 문자열)
	var ts: int = int(Game.time_sec())
	if ts != _clock_last:
		_clock_last = ts
		_clock_s = "연습" if Game.tutorial_mode else K.fmt_time(float(ts))
	# 수치 따라가기(실시간)
	var xk: float = Game.xp / maxf(Game.xp_next, 1.0)
	_xp_show = xk if xk < _xp_show else lerpf(_xp_show, xk, minf(1.0, delta * 12.0))
	var hk: float = Game.hp / maxf(Game.hp_max, 1.0)
	_hp_show = hk
	_hp_trail = hk if hk > _hp_trail else move_toward(_hp_trail, hk, delta * 0.6)
	var hpi: int = int(ceilf(Game.hp))
	if hpi != _hp_last:
		_hp_last = hpi
		_hp_s = "%d" % hpi
	var tot: int = Game.kills_toechi + Game.kills_haewon
	var n_target: float = 0.5 if tot == 0 else float(Game.kills_haewon) / float(tot)
	var emn: EnemyManager = Game.enemies as EnemyManager
	if emn != null and tot > 0:
		n_target = emn.n_ratio()      # 보스 형태(한형 ≥0.55 / 살형 ≤0.45)를 정하는 바로 그 값
	_n_show = lerpf(_n_show, n_target, minf(1.0, delta * 3.0))
	if Game.kills_haewon != _h_last:
		_h_last = Game.kills_haewon
		_h_s = "%d" % _h_last
		var hs: String = _short_num(_h_last)
		if hs != _h_short:
			_h_short = hs
			_h_short_w = -1.0
	if Game.kills_toechi != _t_last:
		_t_last = Game.kills_toechi
		_t_s = "%d" % _t_last
		var tss: String = _short_num(_t_last)
		if tss != _t_short:
			_t_short = tss
			_t_short_w = -1.0
	# 타이머들
	_beat_k = maxf(0.0, _beat_k - delta * 6.0)
	_lv_pop = maxf(0.0, _lv_pop - delta)
	_geori_t += delta
	_giun_flash = maxf(0.0, _giun_flash - delta)
	_hp_hit = maxf(0.0, _hp_hit - delta)
	_trial_msg_t = maxf(0.0, _trial_msg_t - delta)
	_slam_t = maxf(0.0, _slam_t - delta)
	_goal_flash = maxf(0.0, _goal_flash - delta)
	for k0 in 2:
		_streak_hot[k0] = maxf(0.0, _streak_hot[k0] - delta)
	_goal_poll -= delta
	if _goal_poll <= 0.0:
		_goal_poll = 0.25
		_update_goal()
	if _oreum:
		_oreum_t += delta
	for i in 6:
		_slot_flash[i] = maxf(0.0, _slot_flash[i] - delta)
		_slot_new[i] = maxf(0.0, _slot_new[i] - delta * 0.5)
	for i in 4:
		_gs_pop[i] = maxf(0.0, _gs_pop[i] - delta)
	for i in 3:
		_knot_flash[i] = maxf(0.0, _knot_flash[i] - delta)
	if _edge_t > 0.0:
		_edge_t -= delta
		if _edge_t <= 0.0 and _edge_next != "":
			var en: String = _edge_next
			_edge_next = ""
			_push_edge(en, _edge_next_gold)
	if _lane_t > 0.0:
		_lane_t -= delta
		if _lane_t <= 0.0 and not _lane_queue.is_empty():
			_lane_text = _lane_queue[0]
			_lane_gold = _lane_qgold[0] != 0
			_lane_t = _lane_qdur[0]
			_lane_queue.remove_at(0)
			_lane_qgold.remove_at(0)
			_lane_qdur.remove_at(0)
	# 중간보스 끝(퇴치·해원·시간 초과로 사라짐)
	if _mb_handle >= 0:
		var em2: EnemyManager = Game.enemies as EnemyManager
		if em2 == null or not em2.is_alive(em2.slot_of(_mb_handle)):
			_mb_handle = -1
	# 굿판의 기운 드러내기(연습 굿판은 디렉터가 연다)
	_giun_vis = move_toward(_giun_vis, 1.0 if _giun_on else 0.0, delta / 0.6)
	# 원한 줄: 원귀가 켜진 판(보조 아님)이거나, 살기가 20 을 넘었거나, 이미 성난 귀신이 왔으면
	if not _sal_checked:
		var rr0: Node = Game.run_root
		var sd0: Node = rr0.get("spawn") as Node if rr0 != null else null
		if sd0 != null:
			_sal_checked = true
			_sal_on = _wongwi_on and not bool(sd0.get("assist_no_wongwi"))
	if not _sal_on and _wongwi_on:   # 원귀 회귀가 꺼진 판(스테이지 게이트)은 원한 줄을 끝까지 숨긴다(살기 수치는 내부에만)
		_sal_on = Game.salgi >= 20.0 or _knot_crossed[0] != 0 or _sal_big > 0.0
	_sal_big = maxf(0.0, _sal_big - delta)
	# 진화 준비 칸(1초마다): Lv8 + 짝 패시브 = 정예 상자에서 열린다
	_evo_poll -= delta
	if _evo_poll <= 0.0:
		_evo_poll = 1.0
		var wm: WeaponManager = Game.weapons as WeaponManager
		for i in 6:
			var w: WeaponBase = wm.weapon_at(i) if wm != null and i < wm.slot_count() else null
			_slot_evo[i] = 1 if (w != null and wm.can_evolve(w.id)) else 0
	var now: float = Game.time_sec()
	# 연속 수는 Juice 가 정본(0 = 풀어 줌 haewon_streak, 1 = 처치 kill_streak) — 2초 무처치·무당 피격에 끊긴다
	var jst: PackedInt32Array = PackedInt32Array([Juice.haewon_streak, Juice.kill_streak])
	for k1 in 2:
		var jn: int = jst[k1]
		if jn == _streak[k1]:
			continue
		if jn <= 0:
			_streak[k1] = 0
			_streak_stage[k1] = 0
			_streak_last[k1] = -10.0
		else:
			_streak[k1] = jn
			if jn >= 5:
				_streak_s[k1] = ("풀어 줌 ×%d" if k1 == 0 else "처치 ×%d") % jn
	for k in 2:
		var live: bool = _streak[k] >= 5 and now - _streak_last[k] <= 2.0
		_streak_vis[k] = 1.0 if live else maxf(0.0, _streak_vis[k] - delta * 2.0)
	# 공수 레인(y64, 가운데 구역): 예고 띠·막 카드·가운데 슬롯 prio 2 이상(띠·카드·레벨업·보스)이 떠 있으면 그리지 않는다.
	# 그릴 때는 가운데 슬롯 prio 1 을 쥔다 — 붓 추임새·고리 글(prio 0)이 같은 때 겹치지 않게(가운데 글 1개, 재설계 M1).
	_lane_vis = _lane_t > 0.0 and _lane_text != "" and not _card_on() and not _banner_on() and not Juice.center_busy(2)
	if _lane_vis and Juice.has_method(&"claim_center"):
		_lane_vis = bool(Juice.call(&"claim_center", &"hud_lane", 1, _lane_t))
	elif not _lane_vis and Juice.has_method(&"release_center"):
		Juice.call(&"release_center", &"hud_lane")
	_update_proximity(delta)
	if _debug_on:
		_debug_tick += 1
		if _debug_tick % 15 == 0:
			var em: EnemyManager = Game.enemies as EnemyManager
			var run: Node = Game.run_root
			_debug_s = "fps %d  n %d  tick %.2fms  x%d%s" % [Engine.get_frames_per_second(), em.active_count if em != null else 0,
				float(run.get("tick_ms_avg")) if run != null else 0.0, Game.sim_speed, "  inv" if Game.debug_invuln else ""]
	for b: Control in _blocks:
		b.queue_redraw()


## 목표 줄(design/19 §1.3 — UiCopy.GOAL, 위에서부터 먼저 맞는 것 하나). 0.25초마다, 바뀔 때만 문자열을 만든다.
## 시련·보스·중간보스·정산 중에도 이 자리에 그 한 줄을 쓴다(목표 공백 0). 연습 굿판은 그리지 않는다.
func _update_goal() -> void:
	if Game.tutorial_mode:
		_goal_s = ""
		return
	var t: float = Game.time_sec()
	var pick: Array = _pick_goal(t)
	var id: String = String(pick[0])
	var txt: String = String(pick[1])
	var icon: int = int(pick[2])
	if txt == _goal_s:
		_goal_id = id
		return
	var first: bool = _goal_s == ""
	# 시험 안 문장끼리(싸움 ↔ 모심)·같은 id 의 숫자 변화는 깜박·소리 없이 바꾼다
	var quiet: bool = id == _goal_id or (id.begins_with("trial_") and _goal_id.begins_with("trial_") and id != "trial_soon" and _goal_id != "trial_soon")
	_goal_id = id
	_goal_s = txt
	_goal_icon = icon
	if not first and not quiet:
		_goal_flash = 0.3
		Audio.play_sfx(&"sfx_ui_card_hover", &"UI", -8.0)
	if Game.autotest:
		print("[ui] goal t=%.1f id=%s" % [t, id])


## 우선순위 표(design/19 §1.3) → [id, 문장, 아이콘(0 없음 1 사자 2 ! 3 신령 점 4 ◆ 5 ○)].
func _pick_goal(t: float) -> Array:
	var G: Dictionary = UiCopy.GOAL
	var bt: String = K.fmt_time(_boss_time)
	var hp_k: float = Game.hp / maxf(Game.hp_max, 1.0)
	# 1) 판 목표(00:00~00:04)
	if t < 4.0:
		return ["goal", String(G["goal"]) % bt, 1]
	# 2) 위험(이력: 30% 아래 켜짐 · 40% 위 꺼짐 — 언저리에서 깜박·틱을 되풀이하지 않게)
	var low: bool = Game.hp_max > 0.0 and hp_k < (0.4 if (_goal_id == "danger" or _goal_id == "danger_long" or _goal_id == "trial_low") else 0.3)
	if low and not _trial_active:
		if _danger_t0 < 0.0:
			_danger_t0 = t
		# 20초 넘게 이어지면 같은 말 대신 버티는 수단을 알린다(검토 11-26: 첫 판 4~5분대에 '빠져나가세요'만 1분 넘게 보였다)
		if t - _danger_t0 > 20.0:
			return ["danger_long", String(G["danger_long"]), 2]
		return ["danger", String(G["danger"]), 2]
	_danger_t0 = -1.0
	# 정산(읍·살 거둠)
	if _settle:
		return ["settle", String(G["settle"]), 1]
	# 보스(역려): 한형 = 흰 매듭(남은 구간), 살형 = 베기
	if _boss_handle >= 0:
		var em: EnemyManager = Game.enemies as EnemyManager
		var gp: Vector3 = em.boss_gopuri() if em != null and em.has_method(&"boss_gopuri") else Vector3(-1.0, 0.0, 0.0)
		if gp.x >= 0.0:
			var left: int = int(gp.z)
			if left > 0 and left <= 7:
				return ["boss_han", String(G["boss_han_n"]) % [7 - left, 7], 5]
			return ["boss_han", String(G["boss_han"]), 5]
		if _boss_form == &"han":
			return ["boss_han", String(G["boss_han"]), 5]
		return ["boss_sal", String(G["boss_sal"]), 4]
	# 3·4) 시험 중
	if _trial_active:
		if low:
			return ["trial_low", String(G["trial_low"]), 2]
		if _wieom > _gaho + 0.05:
			return ["trial_fight", String(G["trial_fight"]), 4]
		if _gaho > _wieom + 0.05:
			return ["trial_serve", String(G["trial_serve"]), 5]
		if _goal_id == "trial_fight" or _goal_id == "trial_serve":
			return [_goal_id, String(G[_goal_id]), 4 if _goal_id == "trial_fight" else 5]
		return ["trial_any", String(G["trial_any"]), 3]
	# 7) 큰 귀신
	if _mb_handle >= 0:
		return ["midboss", String(G["midboss"]) % ("큰 귀신 " + _mb_name), 2]
	# 1b) 판 목표 둘째 줄(역려 풀이) · 신당의 힘 · 이번 판 목표(분할 E 가 줄을 주면)
	if t < 7.0:
		return ["goal2", String(G["goal2"]), 1]
	if t < 10.0 and _bonus_s != "":
		return ["bonus", String(G["bonus"]) % _bonus_s, 3]
	if t < 13.0 and _next_goal_s != "":
		return ["next_goal", String(G["next_goal"]) % _next_goal_s, 3]
	# 5) 시험 임박(20초 안)
	var next_tr: float = -1.0
	for tt: float in _trial_times:
		if tt > t:
			next_tr = tt
			break
	if (next_tr > 0.0 and next_tr - t <= 20.0) or _trial_pre_on():
		return ["trial_soon", String(G["trial_soon"]), 3]
	# 6) 원한이 다음 문턱 90% 이상(원한 줄이 보이는 판)
	if _sal_on:
		for i in 3:
			var thr: float = 25.0 * float(i + 1)
			if _knot_crossed[i] == 0 and Game.salgi >= thr * 0.9 and Game.salgi < thr:
				return ["sal_near", String(G["sal_near"]), 4]
	# 첫 강한 귀신 상자(첫 판, 5초)
	if t < _box_goal_until:
		return ["box_first", String(G["box_first"]), 4]
	# 9) 시간대 기본
	if t >= 1180.0:
		return ["boss_soon", String(G["boss_soon"]) % bt, 1]
	if t >= 1155.0:
		return ["gongmul", String(G["gongmul"]), 5]
	# 합일 줄은 합일이 있는 판에서만(스테이지 게이트로 꺼지면 아래 '버티세요 · 끝 시각' 으로)
	if t >= 1080.0 and _hapil_on:
		return ["hapil", String(G["hapil"]), 3] if _possessed_n() > 0 else ["hapil_solo", String(G["hapil_solo"]), 0]
	if t >= 720.0 and _hapil_on:
		return ["to_hapil", String(G["to_hapil"]), 3] if _possessed_n() > 0 else ["to_hapil_solo", String(G["to_hapil_solo"]), 0]
	if t >= 360.0 and t < 600.0:
		return ["elite", String(G["elite"]), 4]
	if t < 180.0:
		if not _has_white:
			return ["walk", String(G["walk"]), 0]
		if Game.kills_haewon <= 0:
			return ["white", String(G["white"]), 5]
		if t < 90.0:
			return ["yeongga", String(G["yeongga"]), 5]
		if not _first_ring:
			return ["ring", String(G["ring"]), 5]
		return ["grow", String(G["grow"]), 0]
	if next_tr > 0.0:
		return ["next_trial", String(G["next_trial"]) % K.fmt_time(next_tr), 0]
	return ["last_stand", String(G["last_stand"]) % bt, 0]


## 시험 예고~강림~고르기(시험 시작 전) 단계인가 — 예정 시각이 지나도 시작 전이면 '곧 신령의 시험'(다음 시험 시각으로 넘어가지 않게)
func _trial_pre_on() -> bool:
	var rr: Node = Game.run_root
	var td: TrialDirector = (rr.get("trials") as TrialDirector) if rr != null else null
	return td != null and td.ph >= TrialDirector.Ph.OMEN and td.ph < TrialDirector.Ph.TRIAL


## 지금까지 모신(빙의한) 신령 수 — 합일 목표 줄 분기용(0.25초마다 한 번)
func _possessed_n() -> int:
	var rr: Node = Game.run_root
	var td: TrialDirector = (rr.get("trials") as TrialDirector) if rr != null else null
	return td.possessed.size() if td != null else 1


## 근접 투명화: 플레이어 화면 위치가 블록 사각형 32 lpx 안이면 35%(0.15초)
func _update_proximity(delta: float) -> void:
	var p: Player = Game.player as Player
	if p == null:
		return
	var sp: Vector2 = get_viewport().get_canvas_transform() * Vector2(p.render_pos) - Vector2(0, float(p.cam_lift))
	var w: float = size.x
	var cx: float = roundf(w * 0.5)
	for i in 4:
		var rr: Rect2 = Rect2(0, 0, w, 12)
		if i == 1:
			rr = Rect2(0, 10, 150, 36)
		elif i == 2:
			rr = Rect2(cx - 80, 10, 160, 56)
		elif i == 3:
			rr = Rect2(w - 90, 10, 90, 24)
		var inside: bool = rr.grow(32.0).has_point(sp)
		var target: float = 0.35 if inside else 1.0
		_alpha[i] = move_toward(_alpha[i], target, delta / 0.15 * 0.65)
		_blocks[i].modulate.a = _alpha[i]
	_blocks[B_GIUN].modulate.a = _alpha[B_TC] * _giun_vis


func _unhandled_input(event: InputEvent) -> void:
	if OS.is_debug_build() and event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo \
			and (event as InputEventKey).physical_keycode == KEY_F10:
		_debug_on = not _debug_on
		_debug_s = ""


# ─── 그리기 ─────────────────────────────────────────────────────────────

func _draw_block(ci: Control, which: int) -> void:
	match which:
		B_XP:
			_draw_xp(ci)
		B_TL:
			_draw_tl(ci)
		B_TC:
			_draw_tc(ci)
		B_TR:
			_draw_tr(ci)
		B_MISC:
			_draw_misc(ci)
		B_GIUN:
			_draw_giun(ci, roundf(size.x * 0.5))


func _draw_xp(ci: Control) -> void:
	var w: float = size.x
	var r: Rect2 = Rect2(8, 4, w - 16 - 34, 5)
	var full: bool = _xp_show >= 0.9
	var fill: Color = UiKit.HWANG                        # 경험치 = 황(체력·기운 바 한지와 갈림, design/19 §4.4)
	if full and fposmod(Time.get_ticks_msec() / 1000.0, 1.0) < 0.5:
		fill = UiKit.HWANG_HI
	UiKit.draw_bar(ci, r, _xp_show, fill, UiKit.MEOK_1, UiKit.HANJI_5)
	var xw: float = roundf(r.size.x * clampf(_xp_show, 0.0, 1.0))
	if xw > 0.0:
		ci.draw_rect(Rect2(r.position.x, r.end.y - 1.0, xw, 1.0), UiKit.HWANG_DK)
	# 4분할 눈금
	for i in range(1, 4):
		var x: float = roundf(r.position.x + r.size.x * float(i) / 4.0)
		ci.draw_rect(Rect2(x, r.position.y + 1.0, 1.0, r.size.y - 1.0), Color(UiKit.MEOK, 0.5))
	var lv_col: Color = UiKit.HWANG_HI if _lv_pop > 0.0 else UiKit.HANJI
	var ly: float = 11.0 - (2.0 if _lv_pop > 0.25 else 0.0)
	UiKit.text(ci, _f_small, UiKit.SZ_SMALL, Vector2(w - 8, ly), _lv_s, lv_col, 2)


func _draw_tl(ci: Control) -> void:
	# 신통 인장(무당 표지): 붉은 인장 + 무당 한자 첫 글자
	var seal: Rect2 = Rect2(8, 14, 14, 14)
	ci.draw_rect(seal.grow(1.0), UiKit.MEOK)
	ci.draw_rect(seal, UiKit.JEOK)
	ci.draw_rect(seal.grow(-1.0), UiKit.HANJI_UI, false, 1.0)
	UiKit.text(ci, _f_small, UiKit.SZ_SMALL, Vector2(15, 25), _seal_glyph, UiKit.HANJI_UI, 1, false)
	# 무구 6칸
	var wm: WeaponManager = Game.weapons as WeaponManager
	for i in 6:
		var r: Rect2 = Rect2(26 + i * 20, 13, 18, 18)
		var w: WeaponBase = wm.weapon_at(i) if wm != null and i < wm.slot_count() else null
		_draw_weapon_slot(ci, r, w, i)
	# 정기 바(좌상단 코너): 한지 채움, 피격 시 적 밝음, 30% 이하 맥박
	var hr: Rect2 = Rect2(26, 37, 116, 4)
	var low: bool = _hp_show <= 0.3
	var pulse: bool = low and fposmod(Time.get_ticks_msec() / 1000.0, 0.8) < 0.4
	ci.draw_rect(hr.grow(1.0), UiKit.MEOK)
	ci.draw_rect(hr, UiKit.MEOK_2)
	var tw: float = roundf(hr.size.x * clampf(_hp_trail, 0.0, 1.0))
	if tw > 0.0:
		ci.draw_rect(Rect2(hr.position, Vector2(tw, hr.size.y)), UiKit.JEOK_DK)
	var fw: float = roundf(hr.size.x * clampf(_hp_show, 0.0, 1.0))
	var hcol: Color = UiKit.JEOK_HI if (_hp_hit > 0.0 or pulse) else (UiKit.JEOK if low else UiKit.HANJI)
	if fw > 0.0:
		ci.draw_rect(Rect2(hr.position, Vector2(fw, hr.size.y)), hcol)
		ci.draw_rect(Rect2(hr.position, Vector2(fw, 1.0)), hcol.lightened(0.3))
	ci.draw_rect(hr.grow(1.0), UiKit.HANJI_5, false, 1.0)
	# 체력 표지: 촛불(8×7 코드 그림 — ◆ 처치 표지와 겹치지 않게, design/19 §4.4). 30% 아래 깜박
	_draw_candle(ci, Vector2(12, 34), pulse)
	UiKit.text(ci, _f_tiny, UiKit.SZ_TINY, Vector2(hr.end.x + 4.0, 42), _hp_s, UiKit.HANJI if not low else UiKit.JEOK_HI)


## 촛불: 먹 테 + 한지 초 3×4 + 심지 + 불꽃(jk-hi·황). lo = 깜박(불꽃 주색).
func _draw_candle(ci: Control, o: Vector2, lo: bool) -> void:
	ci.draw_rect(Rect2(o + Vector2(1, 3), Vector2(5, 6)), UiKit.MEOK)
	ci.draw_rect(Rect2(o + Vector2(2, 4), Vector2(3, 4)), UiKit.HANJI)
	ci.draw_rect(Rect2(o + Vector2(0, 8), Vector2(7, 1)), UiKit.HANJI_3)
	ci.draw_rect(Rect2(o + Vector2(3, 3), Vector2(1, 1)), UiKit.MEOK_4)
	ci.draw_rect(Rect2(o + Vector2(3, 0), Vector2(1, 3)), UiKit.JEOK_HI if lo else UiKit.HWANG)
	ci.draw_rect(Rect2(o + Vector2(3, 1), Vector2(1, 1)), UiKit.HWANG_HI if not lo else UiKit.JEOK)


func _draw_weapon_slot(ci: Control, r: Rect2, w: WeaponBase, i: int) -> void:
	if w == null:
		# 빈칸: 점선 테
		ci.draw_rect(r, Color(UiKit.MEOK_1, 0.55))
		for k in range(0, int(r.size.x), 3):
			ci.draw_rect(Rect2(r.position.x + k, r.position.y, 1, 1), UiKit.MEOK_5)
			ci.draw_rect(Rect2(r.position.x + k, r.end.y - 1.0, 1, 1), UiKit.MEOK_5)
			ci.draw_rect(Rect2(r.position.x, r.position.y + k, 1, 1), UiKit.MEOK_5)
			ci.draw_rect(Rect2(r.end.x - 1.0, r.position.y + k, 1, 1), UiKit.MEOK_5)
		return
	var white: bool = w.is_white()
	var flash: float = _slot_flash[i]
	var border: Color = UiKit.HANJI_3 if white else UiKit.JEOK
	if flash > 0.0 and fposmod(flash, 0.2) > 0.1:
		border = UiKit.HWANG_HI
	ci.draw_rect(r.grow(1.0), UiKit.MEOK)
	ci.draw_rect(r, Color(UiKit.MEOK_2, 0.92))
	if white:
		# 둥근 테: 모서리 1px 깎기
		ci.draw_rect(Rect2(r.position.x + 1, r.position.y, r.size.x - 2, 1), border)
		ci.draw_rect(Rect2(r.position.x + 1, r.end.y - 1, r.size.x - 2, 1), border)
		ci.draw_rect(Rect2(r.position.x, r.position.y + 1, 1, r.size.y - 2), border)
		ci.draw_rect(Rect2(r.end.x - 1, r.position.y + 1, 1, r.size.y - 2), border)
	else:
		ci.draw_rect(r, border, false, 1.0)
		UiKit.draw_diamond(ci, r.position + Vector2(0.5, 0.5), 2.0, border)
	var t: Texture2D = _icons.get(w.id, null)
	if t == null:
		t = _icon_of(w.id)
	if t != null:
		ci.draw_texture(t, r.position + Vector2(1, 1))
	else:
		UiKit.draw_glyph_medallion(ci, r.grow(-1.0), String(w.id), white, _f_small)
	# 진화·결합 무구: 오른쪽 위 2px 금 모서리
	var sid: String = String(w.id)
	if sid.begins_with("evo_") or sid.begins_with("union_"):
		ci.draw_rect(Rect2(r.end.x - 3.0, r.position.y, 3, 1), UiKit.HWANG_HI)
		ci.draw_rect(Rect2(r.end.x - 1.0, r.position.y, 1, 3), UiKit.HWANG_HI)
		ci.draw_rect(Rect2(r.end.x - 2.0, r.position.y + 1.0, 1, 1), UiKit.HWANG)
	# 진화 준비(Lv8 + 짝): 황 테 맥박 — 정예 상자를 열면 진화
	if _slot_evo[i] != 0 and _beat_k > 0.3:
		ci.draw_rect(r.grow(1.0), Color(UiKit.HWANG_HI, _beat_k), false, 1.0)
	# 레벨 핍 8(2×1)
	for k in w.max_level:
		var px: float = r.position.x + 1.0 + float(k) * 2.0
		ci.draw_rect(Rect2(px, r.end.y + 2.0, 1, 1), UiKit.HWANG if k < w.level else UiKit.MEOK_4)
	if _slot_new[i] > 0.0:
		var a: float = _slot_new[i]
		ci.draw_rect(r.grow(2.0), Color(UiKit.HWANG, a), false, 1.0)


func _draw_tc(ci: Control) -> void:
	var cx: float = roundf(size.x * 0.5)
	# 시계: 보스 시각 이후 먹 반전, 시련 10초 전 황
	var t: float = Game.time_sec()
	var col: Color = UiKit.HANJI
	var near_trial: bool = false
	for tt: float in _trial_times:
		if tt - t > 0.0 and tt - t <= 10.0:
			near_trial = true
	if Game.tutorial_mode:
		near_trial = false
	if near_trial:
		col = UiKit.HWANG_HI
	# 중간보스 마지막 15초: 시계 황(깜빡)
	if _mb_handle >= 0 and _boss_handle < 0:
		var mleft: float = _mb_limit - (t - _mb_t0)
		if mleft <= 15.0:
			col = UiKit.HWANG_HI if fposmod(t, 0.5) < 0.3 else UiKit.HWANG
	# 시계 'mm:ss / 20:00'(design/19 §1.3): 지금 시각 Bold 12 + 끝 시각 Galmuri9 10 HANJI_3 — 언제 끝나는지 늘 보인다
	var half_l: float = 26.0
	var half_r: float = 25.0
	if t >= _boss_time:
		var bw: float = 40.0
		ci.draw_rect(Rect2(cx - bw * 0.5, 13, bw, 13), UiKit.HANJI)
		UiKit.text(ci, _f_bold, UiKit.SZ_BODY, Vector2(cx, 24), _clock_s, UiKit.MEOK, 1, false)
	elif Game.tutorial_mode:
		UiKit.text(ci, _f_bold, UiKit.SZ_BODY, Vector2(cx, 24), _clock_s, col, 1)
	else:
		if _clock_s != _tc_cs or _end_s != _tc_es:
			_tc_cs = _clock_s
			_tc_es = _end_s
			_tc_w1 = _f_bold.get_string_size(_clock_s, HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.SZ_BODY).x
			_tc_w2 = _f_small.get_string_size(_end_s, HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.SZ_SMALL).x
		var w1: float = _tc_w1
		var w2: float = _tc_w2
		var x0: float = roundf(cx - (w1 + w2) * 0.5)
		UiKit.text(ci, _f_bold, UiKit.SZ_BODY, Vector2(x0, 24), _clock_s, col, 0)
		UiKit.text(ci, _f_small, UiKit.SZ_SMALL, Vector2(x0 + w1, 24), _end_s, UiKit.HANJI_3, 0)
		half_l = roundf(cx - x0 + 5.0)
		half_r = roundf(x0 + w1 + w2 - cx + 5.0)
		_draw_progress(ci, cx, t)
	# 박 징 표지(시계 양옆 작은 마름모, 박마다 밝아짐 · 박 머리 황)
	var bc: Color = UiKit.HWANG_HI if _beat_down else UiKit.HANJI
	var ba: float = 0.25 + 0.75 * _beat_k
	UiKit.px_diamond(ci, Vector2(cx - half_l, 19), 2.0, Color(bc, ba))
	UiKit.px_diamond(ci, Vector2(cx + half_r, 19), 2.0, Color(bc, ba))
	# 거리 줄(장단·BPM)과 다음 시련 칩은 없앤다(design/19 §4.4) — 그 자리(y31~44)는 '지금 할 일' 목표 줄이 늘 쓴다.
	# 시련·보스·중간보스 중에는 목표 줄이 그 한 줄(할 일)이 된다 — 이름표를 따로 그리지 않는다.
	if _goal_s != "":
		_draw_goal(ci, cx)
	# 의례 슬롯(y=46): 보스 > 시련 > 굿판의 기운
	if _boss_handle >= 0:
		_draw_boss(ci, cx)
	elif _mb_handle >= 0:
		_draw_midboss(ci, cx)
	elif _trial_active and not _lean:
		_draw_trial(ci, cx)
	# 굿판의 기운은 B_GIUN 블록이 그린다
	# 시련 결과 큰 글자(면 이름·빙의)는 deities(trial_hud)가 그린다 — HUD 는 강신 칸 팝만(겹침 금지)


## 진행 줄(y28, 폭 160, 2px): 지난 부분 한지 · 남은 부분 먹. 눈금 = 시련(황) · 10:00 큰 귀신(주) · 18:00 신령 모두 내림(한지)
## · 20:00 역려(주 마름모). 금 #f5d66b 는 무당 전용이라 쓰지 않는다.
func _draw_progress(ci: Control, cx: float, t: float) -> void:
	var x0: float = cx - 80.0
	var w: float = 160.0
	var y: float = 28.0
	var k: float = clampf(t / maxf(_boss_time, 1.0), 0.0, 1.0)
	ci.draw_rect(Rect2(x0 - 1.0, y - 1.0, w + 2.0, 4.0), Color(UiKit.MEOK, 0.8))
	ci.draw_rect(Rect2(x0, y, w, 2.0), UiKit.MEOK_4)
	var fw: float = roundf(w * k)
	if fw > 0.0:
		ci.draw_rect(Rect2(x0, y, fw, 2.0), UiKit.HANJI_2)
	# 시련 눈금(황) — 시련이 꺼진 판은 _trial_times 가 비어 그리지 않는다
	for tt: float in _trial_times:
		if tt >= _boss_time:
			continue
		var tx: float = roundf(x0 + w * tt / _boss_time)
		ci.draw_rect(Rect2(tx - 1.0, y - 1.0, 3.0, 4.0), UiKit.MEOK)
		ci.draw_rect(Rect2(tx, y - 1.0, 1.0, 4.0), UiKit.HWANG if tt > t else UiKit.HANJI_4)
	# 합일 눈금(한지): 따로 읽은 시각(예전 분기는 _trial_times 에 합일이 없어 죽어 있었다)
	if _hapil_t > 0.0 and _hapil_t < _boss_time:
		var hx: float = roundf(x0 + w * _hapil_t / _boss_time)
		ci.draw_rect(Rect2(hx - 1.0, y - 1.0, 3.0, 4.0), UiKit.MEOK)
		ci.draw_rect(Rect2(hx, y - 1.0, 1.0, 4.0), UiKit.HANJI_UI if _hapil_t > t else UiKit.HANJI_4)
	var mx: float = roundf(x0 + w * 600.0 / _boss_time)
	ci.draw_rect(Rect2(mx - 1.0, y - 1.0, 3.0, 4.0), UiKit.MEOK)
	ci.draw_rect(Rect2(mx, y - 1.0, 1.0, 4.0), UiKit.JEOK_HI if t < 600.0 else UiKit.HANJI_4)
	UiKit.px_diamond(ci, Vector2(x0 + w + 1.0, y + 1.0), 3.0, UiKit.MEOK)
	UiKit.px_diamond(ci, Vector2(x0 + w + 1.0, y + 1.0), 2.0, UiKit.JEOK_HI)


## 목표 줄: 먹 띠 α0.55(글 폭 + 12, 높이 14, y31~45) + 아이콘 8px + Bold 12 한지. 바뀐 순간 0.3초 황 테 깜박.
func _draw_goal(ci: Control, cx: float) -> void:
	var gs: int = UiKit.sz(&"bold")
	var gf: Font = UiKit.font_sz(gs, true)
	var tw: float = gf.get_string_size(_goal_s, HORIZONTAL_ALIGNMENT_LEFT, -1, gs).x
	var iw: float = 11.0 if _goal_icon != 0 else 0.0
	var bw: float = tw + iw + 12.0
	var gy: float = 31.0 if gs <= UiKit.SZ_BODY else 30.0
	var r: Rect2 = Rect2(roundf(cx - bw * 0.5), gy, roundf(bw), float(gs) + 2.0)
	vis_rects["top:goal"] = [r, Engine.get_process_frames()]
	ci.draw_rect(r, Color(UiKit.MEOK, 0.55))
	if _goal_flash > 0.0 and fposmod(_goal_flash, 0.1) > 0.05:
		ci.draw_rect(r, UiKit.HWANG_HI, false, 1.0)
	var ix: float = r.position.x + 6.0
	if _goal_icon != 0:
		_draw_goal_icon(ci, Vector2(ix + 4.0, roundf(r.get_center().y)), _goal_icon)
	var tc: Color = UiKit.WARN_ON_DARK if _goal_icon == 2 else UiKit.TXT_ON_DARK
	UiKit.text_outline(ci, gf, gs, Vector2(ix + iw, r.position.y + float(gs) - 1.0), _goal_s, tc, 0, 1)


func _draw_goal_icon(ci: Control, c: Vector2, icon: int) -> void:
	match icon:
		1:  # 사자(흑립): 갓 테 + 먹 갓
			ci.draw_rect(Rect2(c + Vector2(-4, 1), Vector2(9, 2)), UiKit.HANJI_3)
			ci.draw_rect(Rect2(c + Vector2(-2, -3), Vector2(5, 4)), UiKit.HANJI_3)
			ci.draw_rect(Rect2(c + Vector2(-1, -2), Vector2(3, 3)), UiKit.MEOK)
		2:  # !
			ci.draw_rect(Rect2(c + Vector2(-1, -4), Vector2(3, 9)), UiKit.MEOK)
			ci.draw_rect(Rect2(c + Vector2(0, -3), Vector2(1, 5)), UiKit.JEOK_HI)
			ci.draw_rect(Rect2(c + Vector2(0, 3), Vector2(1, 1)), UiKit.JEOK_HI)
		3:  # 신령 점
			ci.draw_circle(c, 3.0, UiKit.MEOK)
			ci.draw_circle(c, 2.0, UiKit.HWANG)
		4:
			UiKit.draw_kind_mark(ci, c, 2.0, false)
		5:
			UiKit.draw_kind_mark(ci, c, 2.0, true)


## deities 시련 안내판이 화면 위쪽을 쓰는 단계(예고·강림·확인·정리·시련·해결·여운)
func _trial_panel_on() -> bool:
	var rr: Node = Game.run_root
	var td: TrialDirector = (rr.get("trials") as TrialDirector) if rr != null else null
	if td == null:
		return false
	return (td.ph >= TrialDirector.Ph.OMEN and td.ph <= TrialDirector.Ph.RESOLVE) or td.ph == TrialDirector.Ph.AFTERGLOW


func _draw_giun(ci: Control, cx: float) -> void:
	# 별도 블록(B_GIUN): 근접 투명도 × 첫 판 페이드인(_giun_vis)은 modulate 로
	# 정리 모드(스테이지 1, 재설계 M1): 기운 줄(넋 비율 바·'풀어 줌 N'·'처치 N'·원한 줄) 전체를 숨긴다 — 상단 글 3번째 줄 제거
	if _lean or _giun_vis <= 0.0 or _boss_handle >= 0 or _mb_handle >= 0 or _trial_active:
		return
	var r: Rect2 = Rect2(cx - 60, 48, 120, 6)
	# 위: 넋 비율 N (한지 = 왼쪽부터, 나머지 먹)
	ci.draw_rect(r.grow(1.0), UiKit.MEOK)
	ci.draw_rect(r, UiKit.MEOK_3)
	var fw: float = roundf(r.size.x * clampf(_n_show, 0.0, 1.0))
	if fw > 0.0:
		ci.draw_rect(Rect2(r.position, Vector2(fw, r.size.y)), UiKit.HANJI)
		ci.draw_rect(Rect2(r.position, Vector2(fw, 1)), UiKit.HANJI_UI)
	# 45%·55% 눈금 + 가운데 빗금
	var x45: float = roundf(r.position.x + r.size.x * 0.45)
	var x55: float = roundf(r.position.x + r.size.x * 0.55)
	for x in range(int(x45), int(x55) + 1, 2):
		ci.draw_rect(Rect2(x, r.end.y - 2.0, 1, 1), Color(UiKit.MEOK_5, 0.8))
	ci.draw_rect(Rect2(x45, r.position.y - 2.0, 1, r.size.y + 2.0), UiKit.HWANG_DK)
	ci.draw_rect(Rect2(x55, r.position.y - 2.0, 1, r.size.y + 2.0), UiKit.HWANG_DK)
	var fc: Color = UiKit.HWANG_HI if _giun_flash > 0.0 and fposmod(_giun_flash, 0.2) > 0.1 else UiKit.HANJI_5
	ci.draw_rect(r.grow(1.0), fc, false, 1.0)
	# 아래: 원한(살기) 트랙(3px) — 살기/100, 매듭 25/50/75. 원귀가 켜진 판에서만(design/19 §3)
	if _sal_on:
		_draw_sal_track(ci, cx)
	_draw_giun_labels(ci, cx)


func _draw_sal_track(ci: Control, cx: float) -> void:
	var sr: Rect2 = Rect2(cx - 60, 56, 120, 4 if _sal_big > 0.0 else 3)
	ci.draw_rect(sr.grow(1.0), UiKit.MEOK)
	ci.draw_rect(sr, UiKit.MEOK_2)
	var sk: float = clampf(Game.salgi / 100.0, 0.0, 1.0)
	var sw: float = roundf(sr.size.x * sk)
	if sw > 0.0:
		ci.draw_rect(Rect2(sr.position, Vector2(sw, sr.size.y)), UiKit.JEOK_DK)
	for i in 3:
		var thr: float = 25.0 * float(i + 1)
		var kx: float = roundf(sr.position.x + sr.size.x * thr / 100.0)
		var c: Vector2 = Vector2(kx, sr.position.y + 1.0)
		var near: bool = _knot_crossed[i] == 0 and Game.salgi >= thr * 0.9
		if near and _beat_k > 0.5:
			c.x += 1.0
		var crossed: bool = _knot_crossed[i] != 0 or Game.salgi >= thr
		ci.draw_rect(Rect2(c - Vector2(2, 2), Vector2(5, 5)), UiKit.MEOK)
		ci.draw_rect(Rect2(c - Vector2(1, 1), Vector2(3, 3)), UiKit.JEOK_DK if crossed else UiKit.HANJI_4)
		if near or _knot_flash[i] > 0.0:
			ci.draw_rect(Rect2(c, Vector2.ONE), UiKit.JEOK_HI)


func _draw_giun_labels(ci: Control, cx: float) -> void:
	# 양 끝 라벨(Galmuri9 10 — 한글 8px 금지, design/19 §4.4): 왼쪽 '풀어 줌 ○ N', 오른쪽 '◆ 처치 N'. 숫자는 2:00 전엔 숨긴다.
	# 라벨은 바 바깥 전장 위에 놓이므로 그림자 대신 먹 외곽선 1(바쁜 바닥·붉은 바닥 위 주색 '처치' 대비, 검토 11-26)
	# 그리기 순서: 도형 → 외곽선 글 4 → 채움 글 4(같은 종류끼리 이어 그려 묶음이 끊기지 않게). 폭은 글이 바뀔 때만 잰다.
	var show_n: bool = Game.time_sec() >= 120.0
	var f: Font = _f_small
	var fs: int = UiKit.SZ_SMALL
	if _h_short_w < 0.0:
		_h_short_w = f.get_string_size(_h_short, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	if _t_short_w < 0.0:
		_t_short_w = f.get_string_size(_t_short, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	if _lbl_w[0] < 0.0:
		_lbl_w[0] = f.get_string_size("풀어 줌", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		_lbl_w[1] = f.get_string_size("처치", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var lx: float = cx - 66.0
	var x_h: float = 0.0
	if show_n:
		x_h = lx - _h_short_w
		lx -= _h_short_w + 3.0
	var x_pj: float = lx - 7.0 - _lbl_w[0]
	var x_cc: float = cx + 72.0
	var x_t: float = cx + 75.0 + _lbl_w[1]
	UiKit.draw_kind_mark(ci, Vector2(lx - 2.0, 52), 2.0, true)
	UiKit.draw_kind_mark(ci, Vector2(cx + 67, 52), 2.0, false)
	var ol: Color = UiKit.MEOK
	if show_n:
		ci.draw_string_outline(f, Vector2(x_h, 57), _h_short, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 2, ol)
	ci.draw_string_outline(f, Vector2(x_pj, 57), "풀어 줌", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 2, ol)
	ci.draw_string_outline(f, Vector2(x_cc, 57), "처치", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 2, ol)
	if show_n:
		ci.draw_string_outline(f, Vector2(x_t, 57), _t_short, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 2, ol)
		ci.draw_string(f, Vector2(x_h, 57), _h_short, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UiKit.HANJI)
	ci.draw_string(f, Vector2(x_pj, 57), "풀어 줌", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UiKit.HANJI_2)
	ci.draw_string(f, Vector2(x_cc, 57), "처치", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UiKit.JEOK_HI)
	if show_n:
		ci.draw_string(f, Vector2(x_t, 57), _t_short, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UiKit.HANJI)
	# 신명 오름: 오방색 1px 순환 테
	if _oreum:
		var oc: Color = OBANG[int(_oreum_t * 8.0) % 5]
		ci.draw_rect(Rect2(cx - 62, 46, 124, 15), oc, false, 1.0)


## 정리 모드 연속 칩(재설계 M1): 화면 오른쪽 아래 가장자리에 작은 칩 하나(먹 받침 + 작은 글). 둘 다 이어지면 주색 테(10·25·50·100)인 쪽,
## 아니면 수가 큰 쪽. 무당·화면 가운데를 비우고 크기 팝·큰 칩은 쓰지 않는다.
func _draw_streak_edge(ci: Control, w: float, h: float) -> void:
	var k: int = 0 if _streak_vis[0] > 0.0 else 1
	if _streak_vis[0] > 0.0 and _streak_vis[1] > 0.0:
		var hot0: bool = _streak_hot[0] > 0.0
		var hot1: bool = _streak_hot[1] > 0.0
		if hot0 != hot1:
			k = 0 if hot0 else 1
		else:
			k = 0 if _streak[0] >= _streak[1] else 1
	var a: float = _streak_vis[k]
	var fs: int = UiKit.sz(&"small")
	var f: Font = UiKit.font_sz(fs, true)
	var tw: float = roundf(f.get_string_size(_streak_s[k], HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x)
	var r: Rect2 = Rect2(w - 10.0 - tw - 10.0, h - 10.0 - float(fs) - 4.0, tw + 10.0, float(fs) + 4.0)
	vis_rects["edge:streak"] = [r, Engine.get_process_frames()]
	var bc: Color = UiKit.JEOK_HI if _streak_hot[k] > 0.0 else (UiKit.HANJI_4 if k == 0 else UiKit.JEOK_DK)
	ci.draw_rect(r, Color(UiKit.MEOK_1, 0.78 * a))
	ci.draw_rect(Rect2(r.position.x, r.position.y, 1.0, r.size.y), Color(bc, a))
	UiKit.text(ci, f, fs, Vector2(r.position.x + 5.0, r.end.y - 3.0), _streak_s[k], Color(UiKit.HANJI if k == 0 else UiKit.JEOK_HI, a), 0)


## 큰 수 줄임(1,234 → 1.2천, 12,345 → 1.2만).
static func _short_num(n: int) -> String:
	if n < 1000:
		return str(maxi(n, 0))
	if n < 10000:
		return "%.1f천" % (float(n) / 1000.0)
	return "%.1f만" % (float(n) / 10000.0)


func _draw_trial(ci: Control, cx: float) -> void:
	# 위엄(적 ◇) | 가호(한지 ○) 각 56×4
	var wr: Rect2 = Rect2(cx - 60, 46, 56, 5)
	var gr: Rect2 = Rect2(cx + 4, 46, 56, 5)
	UiKit.draw_bar(ci, wr, _wieom, UiKit.JEOK, UiKit.MEOK_1, UiKit.JEOK_DK)
	UiKit.draw_bar(ci, gr, _gaho, UiKit.HANJI, UiKit.MEOK_1, UiKit.HANJI_4)
	UiKit.draw_diamond(ci, Vector2(cx - 66, 48), 3.0, UiKit.JEOK_HI, false)
	ci.draw_arc(Vector2(cx + 66, 48), 3.0, 0.0, TAU, 10, UiKit.HANJI, 1.0)
	# 남은 시간(1px 줄, 30초)
	var left: float = clampf(1.0 - (Game.time_sec() - _trial_t0) / maxf(_trial_dur, 1.0), 0.0, 1.0)
	var lw: float = roundf(120.0 * left)
	ci.draw_rect(Rect2(cx - 60, 54, 120, 1), UiKit.MEOK_3)
	ci.draw_rect(Rect2(cx - 60, 54, lw, 1), UiKit.HWANG)
	# 라벨은 막대 양 끝 바깥(y=64 공수 레인과 겹치지 않게)
	UiKit.text(ci, _f_small, UiKit.SZ_SMALL, Vector2(cx - 72, 53), "싸움", UiKit.JEOK_HI, 2)
	UiKit.text(ci, _f_small, UiKit.SZ_SMALL, Vector2(cx + 72, 53), "모심", UiKit.HANJI, 0)


func _draw_boss(ci: Control, cx: float) -> void:
	var em: EnemyManager = Game.enemies as EnemyManager
	if em == null or not em.is_alive(em.slot_of(_boss_handle)):
		_boss_handle = -1
		return
	var s: int = em.slot_of(_boss_handle)
	var k: float = em.han[s] / maxf(em.han_max[s], 1.0)
	UiKit.draw_bar(ci, Rect2(cx - 100, 46, 200, 6), k, UiKit.JEOK, UiKit.MEOK_1, UiKit.JEOK_DK)


## 보스·중간보스 이름: 먹 받침(0.8) + 먹 외곽 — 흰 보스 스프라이트 위에서도 읽히게
func _draw_name_plate(ci: Control, cx: float, nm: String, col: Color) -> void:
	var w: float = _f_small.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.SZ_SMALL).x
	var pr: Rect2 = Rect2(roundf(cx - w * 0.5) - 6.0, 27, w + 12.0, 13)
	ci.draw_rect(pr, Color(UiKit.MEOK, 0.8))
	ci.draw_rect(Rect2(pr.position.x, pr.end.y - 1.0, pr.size.x, 1), Color(UiKit.JEOK_DK, 0.9))
	UiKit.text_outline(ci, _f_small, UiKit.SZ_SMALL, Vector2(cx, 37), nm, col, 1, 1)


func _draw_midboss(ci: Control, cx: float) -> void:
	var em: EnemyManager = Game.enemies as EnemyManager
	if em == null:
		return
	var s: int = em.slot_of(_mb_handle)
	if s < 0 or not em.is_alive(s):
		return
	var k: float = em.han[s] / maxf(em.han_max[s], 1.0)
	var br: Rect2 = Rect2(cx - 100, 46, 200, 6)
	UiKit.draw_bar(ci, br, k, UiKit.JEOK, UiKit.MEOK_1, UiKit.JEOK_DK)
	# 풀릴 기색 문턱 아래: 바 끝에 백 테 + ○ — '이제 흰 무구로 풀 수 있다'
	if (em.flags[s] & EnemyManager.F_PULLIL) != 0:
		var pulse: float = 0.6 + 0.4 * _beat_k
		ci.draw_rect(br.grow(2.0), Color(UiKit.BAEK, pulse), false, 1.0)
		UiKit.draw_kind_mark(ci, Vector2(br.end.x + 8.0, br.get_center().y), 3.0, true)
	# 남은 시간(1px 줄): 마지막 15초 황 깜빡
	var t: float = Game.time_sec()
	var left: float = clampf(1.0 - (t - _mb_t0) / _mb_limit, 0.0, 1.0)
	var late: bool = (_mb_limit - (t - _mb_t0)) <= 15.0
	var lc: Color = (UiKit.HWANG_HI if fposmod(t, 0.5) < 0.3 else UiKit.HWANG) if late else UiKit.HANJI_3
	ci.draw_rect(Rect2(cx - 100, 55, 200, 1), UiKit.MEOK_3)
	ci.draw_rect(Rect2(cx - 100, 55, roundf(200.0 * left), 1), lc)


func _draw_tr(ci: Control) -> void:
	if _lean:
		return   # 시련이 꺼진 판(스테이지 게이트): 강신(신령 인장) 4칸을 그리지 않는다
	var w: float = size.x
	# 강신 4칸(우상단): 빈칸 점선 원, 위엄 = 마름모, 가호 = 원. 미완은 테 절반
	for i in 4:
		var c: Vector2 = Vector2(w - 8 - 70 + 8 + i * 18, 22)
		var face: int = _gs_face[i]
		var pop: float = 1.0 + (0.3 if _gs_pop[i] > 0.3 else 0.0)
		if face == 0:
			for k in 8:
				var a: float = TAU * float(k) / 8.0
				ci.draw_rect(Rect2((c + Vector2(cos(a), sin(a)) * 6.0).floor(), Vector2.ONE), UiKit.MEOK_5)
			continue
		var col: Color = UiKit.JEOK_HI if face == 1 else UiKit.HANJI
		if face == 1:
			UiKit.draw_diamond(ci, c, 8.0 * pop, UiKit.MEOK)
			UiKit.draw_diamond(ci, c, 7.0 * pop, UiKit.JEOK_DDK)
			UiKit.draw_diamond(ci, c, 7.0 * pop, col, false)
		else:
			ci.draw_circle(c, 7.0 * pop, UiKit.MEOK)
			ci.draw_circle(c, 6.0 * pop, UiKit.MEOK_3)
			ci.draw_arc(c, 6.0 * pop, 0.0, TAU if _gs_half[i] == 0 else PI, 16, col, 1.0)
		UiKit.text(ci, _f_small, UiKit.SZ_SMALL, c + Vector2(0, 4), _gs_glyph[i], UiKit.HANJI_UI, 1)


func _draw_misc(ci: Control) -> void:
	var w: float = size.x
	var h: float = size.y
	var cx: float = roundf(w * 0.5)
	# 공수·예고 레인(y=64). 거리 카드(위 구역)가 떠 있으면 그리지 않는다 — 위 구역은 한 번에 1개(design/18 §2.1)
	if _lane_vis and _lane_t > 0.0 and _lane_text != "":
		var a2: float = clampf(_lane_t / 0.3, 0.0, 1.0)
		var tw: float = _f_body.get_string_size(_lane_text, HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.SZ_BODY).x
		var lr: Rect2 = Rect2(cx - tw * 0.5 - 6.0, 64, tw + 12.0, 15)
		vis_rects["top:lane"] = [lr, Engine.get_process_frames()]
		ci.draw_rect(lr, Color(UiKit.MEOK, 0.6 * a2))
		if _lane_gold:
			ci.draw_rect(lr, Color(UiKit.HWANG_DK, a2), false, 1.0)
		UiKit.text(ci, _f_body, UiKit.SZ_BODY, Vector2(cx, 76), _lane_text, Color(UiKit.HWANG_HI if _lane_gold else UiKit.HANJI, a2), 1)
	# 가장자리 레인(왼쪽 위, 무구 칸·정기 바 아래): 작은 글씨, 왼쪽 정렬, 먹 0.5 받침
	if _edge_t > 0.0 and not _edge_text.is_empty():
		var a5: float = clampf(_edge_t / 0.3, 0.0, 1.0) * clampf((EDGE_SEC - _edge_t) / 0.12, 0.0, 1.0)
		var es: int = UiKit.sz(&"body")
		var ef: Font = UiKit.font_sz(es)
		var elh: float = float(es) + 1.0
		var ew: float = 0.0
		for ln: String in _edge_text:
			ew = maxf(ew, ef.get_string_size(ln, HORIZONTAL_ALIGNMENT_LEFT, -1, es).x)
		var er: Rect2 = Rect2(6, 48, minf(_edge_w(), ew + 8.0), 4.0 + elh * float(_edge_text.size()))
		vis_rects["edge:lane"] = [er, Engine.get_process_frames()]
		ci.draw_rect(er, Color(UiKit.MEOK, 0.5 * a5))
		ci.draw_rect(Rect2(er.position, Vector2(1, er.size.y)), Color(UiKit.HWANG_DK if _edge_gold else UiKit.HANJI_4, a5))
		for li in _edge_text.size():
			UiKit.text(ci, ef, es, Vector2(10, 48.0 + float(es) + elh * float(li)), _edge_text[li],
				Color(UiKit.HWANG_HI if _edge_gold else UiKit.TXT_ON_DARK_2, a5), 0)
	# 연속 굿 칩(하단 가운데): ○ 해원 | ◆ 퇴치 — 같은 글자 크기·굵기
	var any: bool = _streak_vis[0] > 0.0 or _streak_vis[1] > 0.0
	if any and _lean:
		_draw_streak_edge(ci, w, h)   # 정리 모드: 오른쪽 아래 작은 칩 하나만
	elif any:
		var nowr: float = Time.get_ticks_msec() / 1000.0
		# 군중(design/19 §5.1)이면 칩 하나만 가운데에: 0.15초 주색 테(_streak_hot)인 칩 우선, 아니면 수가 큰 칩
		# 크게(Juice.fx_big)면 군중이어도 두 칩 다(블라인드 19:30 — '처치 ×N' 이 몰아 잡는 느낌을 가장 잘 전했다. 하단이라 무당을 가리지 않는다)
		var only: int = -1
		var fxb_chip: bool = WeaponBase.fx_big()
		if WeaponBase.fx_crowd() and not fxb_chip:
			if _streak_vis[0] <= 0.0 or _streak_vis[1] <= 0.0:
				only = 0 if _streak_vis[0] > 0.0 else 1
			else:
				var hot0: bool = _streak_hot[0] > 0.0
				var hot1: bool = _streak_hot[1] > 0.0
				if hot0 != hot1:
					only = 0 if hot0 else 1
				else:
					only = 0 if _streak[0] >= _streak[1] else 1
		for k in 2:
			if _streak_vis[k] <= 0.0 or (only >= 0 and k != only):
				continue
			var a3: float = _streak_vis[k]
			# '처치 ×N' / '풀어 줌 ×N'(design/19 §4.4): 처치마다 1f +2px 팝, 10·25·50·100 에 테 주색 0.15초
			var r: Rect2 = Rect2(cx - 84 + k * 88, h - 34, 80, 14)
			# 크게: 연속 10 이상이면 칩을 키운다(96×18 · 글 15) — 몰아 잡는 수가 전체 화면에서 읽히게(블라인드 19:30 '처치 ×22')
			var bigc: bool = fxb_chip and _streak[k] >= 10
			if bigc:
				r = Rect2(cx - 100 + k * 104, h - 38, 96, 18)
			if only >= 0:
				r.position.x = cx - roundf(r.size.x * 0.5)
			if nowr - _streak_pop[k] < (0.05 if bigc else 0.034):
				r = r.grow(3.0 if bigc else 2.0)
			# 처치 반응 층(3회차) 켬 + 큰 칩: 바탕을 더 짙게·테 2px·글을 굵게(1px 겹쳐 찍기 + 먹 외곽선) — 15px 글이 가늘어 번져 보였다(r3 블라인드 미술 high)
			var crisp: bool = bigc and Juice.kill_react
			var bc2: Color = UiKit.JEOK_HI if _streak_hot[k] > 0.0 else (UiKit.HANJI_4 if k == 0 else UiKit.JEOK_DK)
			if crisp:
				# 바탕 + 테 2px 를 모두 채운 사각으로(테 선 그리기가 묶음을 끊어 dc +1/칩이었다)
				var bcc: Color = Color(bc2, a3)
				ci.draw_rect(r.grow(-2.0), Color(UiKit.MEOK_1, 0.92 * a3))
				ci.draw_rect(Rect2(r.position, Vector2(r.size.x, 2.0)), bcc)
				ci.draw_rect(Rect2(r.position.x, r.end.y - 2.0, r.size.x, 2.0), bcc)
				ci.draw_rect(Rect2(r.position.x, r.position.y + 2.0, 2.0, r.size.y - 4.0), bcc)
				ci.draw_rect(Rect2(r.end.x - 2.0, r.position.y + 2.0, 2.0, r.size.y - 4.0), bcc)
			else:
				ci.draw_rect(r, Color(UiKit.MEOK_1, 0.8 * a3))
				ci.draw_rect(r, Color(bc2, a3), false, 1.0)
			var cs: int = UiKit.SZ_BIG if bigc else UiKit.sz(&"bold")
			if cs > UiKit.SZ_BODY:
				r = r.grow_individual(8.0, 3.0, 8.0, 0.0)
			if crisp:
				var fc: Font = UiKit.font_sz(cs, true)
				var tw: float = fc.get_string_size(_streak_s[k], HORIZONTAL_ALIGNMENT_LEFT, -1, cs).x
				var tp: Vector2 = Vector2(roundf(r.get_center().x - (tw + 1.0) * 0.5), r.end.y - 4.0)
				var tc: Color = Color(UiKit.HANJI if k == 0 else UiKit.JEOK_HI, a3)
				# 먹 외곽선 = 같은 글꼴 텍스처로 4방 1px 찍기(draw_string_outline 은 외곽선 글리프 텍스처라 묶음이 끊겨 dc +1/칩이었다)
				var oc: Color = Color(UiKit.MEOK, a3)
				for o: Vector2 in HUD_CHIP_OL:
					ci.draw_string(fc, tp + o, _streak_s[k], HORIZONTAL_ALIGNMENT_LEFT, -1, cs, oc)
				for ox2: float in [0.0, 1.0]:
					ci.draw_string(fc, tp + Vector2(ox2, 0.0), _streak_s[k], HORIZONTAL_ALIGNMENT_LEFT, -1, cs, tc)
			else:
				UiKit.text(ci, UiKit.font_sz(cs, true), cs, Vector2(r.get_center().x, r.end.y - 3.0), _streak_s[k],
					Color(UiKit.HANJI if k == 0 else UiKit.JEOK_HI, a3), 1)
	# 추임새 슬램(붓, 0.9초): 크기 단계 팝(정수 크기만)
	if _slam_t > 0.0:
		var el: float = 1.0 - _slam_t
		var fs: int = 36 if el < 0.06 else (46 if el < 0.14 else 40)
		var a4: float = clampf(_slam_t / 0.3, 0.0, 1.0)
		UiKit.text_outline(ci, _f_brush, fs, Vector2(cx, h - 44.0 - el * 10.0), _slam_text, Color(_slam_col, a4), 1, 2)
	if _debug_on and _debug_s != "":
		UiKit.text(ci, _f_small, UiKit.SZ_SMALL, Vector2(4, h - 4), _debug_s, Color(UiKit.HANJI_2, 0.7))
