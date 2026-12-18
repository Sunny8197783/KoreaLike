extends Control
## 런 HUD(640×360 기준, 앵커는 크기 따라감). 소유: ui.
## 레이아웃: data/ui_hud_layout.json · design/11 §5 (v0.10 '상단 띠 + 발밑' 2 시선 지점).
## 재설계 M3 J(docs/redesign/03 §2 · 04 §2 · 기둥 4 '시간이 느껴지고 예고된다') — 스테이지 1(정리 모드 _lean) 글 위계:
##  맨 위: 경험치 바(화면 폭 가득, 3px) / 왼쪽 위: 무구 6칸·아이템 칸(작게) / 오른쪽 위: Lv · 처치 수(작게)
##  가운데 위: 큰 시계 mm:ss(24px, 먹 외곽) → 진행 바 '용이 내려오기까지'(HudTL: 사건 아이콘·다음 표지 맥박·끝 용 머리)
##        → 한 줄: '지금 할 일'(쓸모 있을 때만: 처음 몇 초·위험·포위·강철이·보스) 아니면 '다음 · 강한 귀신 0:24'
##        보스 중에는 진행 바 자리가 보스 체력 바(자홍 테·페이즈 눈금, set_boss_bar 훅). 위 글은 시계 + 한 줄, 2줄을 넘지 않는다.
##  체력 바는 무당 발밑(Guide)만. 시련이 켜진 판(연습 굿판 등)은 예전 배치(신통 인장·정기 바·강신 칸·의례 슬롯)를 그대로 쓴다.
##  예전: 상단: 원혼 구슬 바(+Lv) / 좌: 신통 인장·무구 6칸·정기 바 / 가운데: 시계·진행 줄·목표 줄(UiCopy.GOAL)·의례 슬롯(기운 ↔ 시험 게이지 ↔ 보스 한)
##        / 우: 강신 4칸 / 공수 레인(y64) / 아래: 연속 굿 칩·추임새 슬램.
##  발밑 호(신명·영가)·정기 바·풀릴 기색 화살표·고리 예상선·힌트 줄은 자식 Guide(ui/guide.gd)가 그린다.
## 갱신: 신호로 상태 갱신(문자열은 값이 바뀔 때만 만든다 — 매 프레임 할당 없음).
##  스테이지 1(재설계 M3 H): 블록마다 '보이는 값' 서명(정수)을 매 프레임 만들고 바뀐 블록만 다시 그린다. 움직이는 조각
##  (박 마름모·다음 표지 맥박·용 머리·지금 자리·무구 칸 깜박·연속 칩)은 작은 블록으로 떼어 내 큰 블록(시계·바·무구 칸)은 초에 한두 번만.
##  맥박은 단계로 끊어(용 머리 10단·표지 6단·박 8단) 애니메이션 틱에만 다시 그린다. 그 밖의 판(시련·연습)은 예전처럼 매 프레임.
## 위 글(재설계 M3 H · 04 §7 '화면 가운데·위 글 2개 이상 동시 금지'): 시계·진행 바·한 줄(할 일/다음) 말고 위쪽 1/3 의 글은 한 번에 하나.
##  순위: waves 가운데 글(막·예고·카드) > 레벨업 > 공수 레인 > 가장자리 알림(조용한 한 줄, 위 글이 떠 있으면 기다렸다가 늦으면 버림).
##  waves 글이 떠 있는 동안 같은 사건을 말하는 할 일 줄(포위·강철이·보스·정산)은 비킨다. 모든 글 줄은 먹 받침 + 먹 외곽 1px.
## 블록(Block)마다 modulate 로 근접 투명화(5.5: 플레이어가 32 lpx 안이면 35%).

const GUIDE_SCRIPT: Script = preload("res://ui/guide.gd")
const LEDGER_SCRIPT: Script = preload("res://ui/run_ledger.gd")
const HudTL := preload("res://ui/hud_timeline.gd")   # 진행 바 표지(재설계 M3 J) — class_name 캐시 없이도 읽히게 preload

const B_XP: int = 0
const XP_H: float = 8.0          # 경험치 바 두께(예전 3)
const XP_SHIFT: float = 5.0      # 두꺼워진 만큼 나머지 HUD 블록을 아래로
const B_TL: int = 1
const B_TC: int = 2
const B_TR: int = 3
const B_MISC: int = 4
const B_GIUN: int = 5
const B_ANIM: int = 6     # 스테이지 1: 위 가운데 움직이는 조각(박 마름모·다음 표지 맥박·용 머리·지금 자리·강철이 풀릴 기색 테)
const B_TLFX: int = 7     # 스테이지 1: 무구 칸 위 깜박임(레벨업 깜박·새 무구 테·진화 준비 맥박)
const B_CHIP: int = 8     # 스테이지 1: 오른쪽 아래 연속 칩
const B_BAR: int = 9      # 스테이지 1: 진행 바(표지·이름표) 또는 보스 체력 바 — 시계·한 줄(초마다)과 따로 다시 그린다
const B_BEAT: int = 10    # 스테이지 1: 시계 양옆 박 징 마름모(박마다)
const N_BLOCKS: int = 11
const SIG_M: int = 0xFFFFFFFFFFFF   # 서명 섞기 마스크(48비트 — 곱해도 넘치지 않게)

## 그리기 블록: 부모 HUD 의 _draw_block 으로 위임(블록별 투명도). perf = 그리기 시간 재기(--hud-perf).
class Block extends Control:
	var draw_cb: Callable
	var which: int = 0
	var perf: Callable

	func _draw() -> void:
		if perf.is_valid():
			var t0: int = Time.get_ticks_usec()
			draw_cb.call(self, which)
			perf.call(which, Time.get_ticks_usec() - t0)
		else:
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
var _boss_time: float = 600.0
var _end_s: String = " / 10:00"     # 시계 뒤 끝 시각(design/19 §1.3, 스테이지 1 = 10:00 흑룡. _ready 에서 데이터로 덮음)
# 목표 줄(design/19 §1.3 — 시계 아래 상시 한 줄, 가운데 슬롯 아님: top:goal)
var _goal_s: String = ""
var _goal_icon: int = 0             # 0 없음 1 사자 2 ! 3 신령 점 4 ◆ 5 ○
var _goal_id: String = ""
var _danger_t0: float = -1.0         # '위험' 목표 줄이 켜진 시각(이어지면 danger_long)
var _goal_flash: float = 0.0
var _goal_poll: float = 0.0
var _goal_any: bool = false          # 목표 줄을 한 번이라도 띄웠나(첫 줄은 깜박·소리 없이)
var _has_white: bool = false
var _white_name: String = "흰 무기"
var _settle: bool = false            # 저승사자 정산(읍·살 거둠) 중
var _boss_form: StringName = &""
var _box_goal_until: float = -1.0    # 첫 강한 귀신 상자(게임 시각까지 목표 줄)
var _box_goal_said: bool = false
# ── 글 칸으로 보내는 할 일(재설계 M5 반복 2 H, 스테이지 1). 할 일 줄·공수 레인은 그리지 않고 waves 의 글 칸(presenter.push_msg)으로 보낸다.
const GS_DANGER_AGAIN: float = 9.0    # 위험이 이어지면 다시 말하는 간격(초) — 사이사이 칸을 비워 예고가 보이게
const GS_DANGER_QUIET: float = 7.0    # 위험이 꺼졌다 켜져도 이 안에는 다시 말하지 않는다
const GS_DANGER_FORGET: float = 45.0   # 이만큼 위험 글이 없었으면 세던 것을 잊는다(M5 반복 2 통합: 이어질수록 간격 ×2·×4 — 싸움 내내 같은 말 8번이던 것)
const GS_RING_AGAIN: float = 4.5      # 포위 안에 아직 있으면 다시 말하는 간격
var _gs_id: String = ""
var _gs_t: float = -100.0
var _gs_danger_t: float = -100.0
var _gs_danger_n: int = 0
# ── 진화 약속(재설계 M5 반복 2 H): 상자와 같은 규칙(box_rules · growth_guard)으로만 말한다
var _ev_min_sub: int = 0
var _ev_any_t: float = 0.0
var _ev_until: int = 0
var _ev_steps: PackedInt32Array = PackedInt32Array()
var _ev_mb_t: float = 300.0
var _ev_elites: PackedFloat32Array = PackedFloat32Array()   # 상자가 나오는 정예·상자 귀신 시각
var _ev_elite_h: PackedInt32Array = PackedInt32Array([-1, -1, -1, -1])
var _ev_elite_k: int = 0
var _ev_mb_seen: bool = false
var _ev_said: Dictionary = {}         # 진화 준비를 말한 무구 id
var _ev_tag: String = ""              # 무구 칸 오른쪽 표 둘째 줄("" = 표 없음)
var _ev_tag_w: float = 0.0
var _ev_ver: int = 0
var _ev_mb_go: bool = false           # 강철이 상자가 진화를 준다고 말할 차례(처치 다음 프레임)
var _mb_left_s: String = ""           # 강철이 남은 시간 글(초마다)
var _mb_left_sec: int = -1
var _hud_a: float = 1.0               # 흰 용이 오르는 동안 HUD 전체를 걷는다(머리를 시계·무구 칸이 가리지 않게)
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
var _t_s: String = "0"
var _t_last: int = -1
const HUD_CHIP_OL: Array[Vector2] = [Vector2(-1, 0), Vector2(2, 0), Vector2(0, -1), Vector2(1, -1), Vector2(0, 1), Vector2(1, 1)]   # 굵은 칩 글(x, x+1) 둘레 1px
var _t_short: String = "0"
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
var _mb_name_w: float = -1.0          # 이름표 글 폭(스테이지 1 중간보스 바 왼쪽, 재설계 M4 반복 2 C)
var _mb_t0: float = 0.0
var _mb_limit: float = 90.0
var _mb_nobar: bool = false           # !귀신: 체력바·남은 시간 줄을 그리지 않는다(wave_event midboss no_bar)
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
# 가장자리 알림(왼쪽 위, 무구·아이템 칸 아래): 넋 동무 떠남·아이템 발동·상자 결과·맛보기 공수(design/18 §2.1).
# 재설계 M3 H: 조용한 한 줄(작은 글, 한 줄에 안 들어가면 '…'). 위쪽에 다른 글(waves 가운데 글·레벨업·공수 레인)이 떠 있으면
# 보이지 않고 기다린다 — 기다림이 EDGE_WAIT 를 넘으면 버린다. 보이던 중 다른 글이 뜨면 0.8초 넘게 보였으면 버리고, 아니면 멈췄다 잇는다.
# 대기는 1개(새 글이 순위가 같거나 높으면 바꾼다). prio 0 = 조용(넋 동무 떠남·맛보기 공수), 1 = 보통(아이템 발동·상자).
var _edge_s: String = ""                 # 지금 줄(한 줄로 맞춘 글, 빈 문자열 = 없음)
var _edge_gold: bool = false
var _edge_prio: int = 0
var _edge_t: float = 0.0                 # 남은 보일 시간(보일 때만 줄어든다)
var _edge_shown: float = 0.0             # 보인 시간
var _edge_born: float = 0.0              # 들어온 실시간
var _edge_q_s: String = ""               # 대기 1개
var _edge_q_gold: bool = false
var _edge_q_prio: int = 0
var _edge_q_born: float = 0.0
var _edge_vis: bool = false              # 이번 프레임 보이는가
var _edge_ver: int = 0
var _edge_tw: float = 0.0                # 지금 줄 폭
var _edge_text: PackedStringArray = PackedStringArray()   # tests/vis_probe 가 읽는 이름(지금 줄 1개)
var stat_edge_shown: int = 0             # 자동 시험 집계: 보인 알림 · 버린 알림(기다리다 늦음/끊김)
var stat_edge_dropped: int = 0
var stat_overlap_frames: int = 0         # 위쪽 1/3 에 글(할 일/다음 줄 말고) 2개 이상이 그려진 프레임 수(0 이어야 한다)
## 가시성 측정(tests/vis_probe.gd): 이번 프레임에 그린 화면 글 사각형. 키 → [Rect2(640×360 기준), 그린 프레임].
var vis_rects: Dictionary = {}
const LANE_SEC: float = 2.0       # 위 레인 수명 2.5→2.0(design/18 §2.3)
const LANE_QUEUE: int = 1         # 대기열 2→1
# 가장자리 알림 시간(대체값 — 정본은 waves_stage1.hud.edge_sec · edge_wait_quiet_sec · edge_wait_sec · edge_cut_shown_sec)
const EDGE_SEC: float = 2.2
const EDGE_WAIT_QUIET: float = 2.5   # 최대 기다림(실시간 초, prio 0) — 넘으면 버린다
const EDGE_WAIT_NORMAL: float = 5.0  # 〃 prio 1
const EDGE_CUT_SHOWN: float = 0.8                  # 보이던 중 끊기면: 이만큼 보였으면 버린다
var _edge_sec: float = EDGE_SEC
var _edge_wait_q: float = EDGE_WAIT_QUIET
var _edge_wait_n: float = EDGE_WAIT_NORMAL
var _edge_cut: float = EDGE_CUT_SHOWN
const EDGE_W: float = 176.0       # 기운 바 왼쪽 라벨('풀어 줌 ○ N', x≈190~) 앞에서 멈춘다(design/19 §4.4)
const EDGE_Y: float = 49.0        # 아이템 칸(y31~44 + 레벨 점 y46) 아래
## waves 가운데 글이 떠 있으면 비키는 할 일 줄(같은 사건을 두 번 말하지 않게)
const GOAL_YIELD: Array[String] = ["ring_out", "midboss", "boss_han", "boss_sal", "settle", "box_first"]
const INK_A: float = 0.88         # 글 받침 먹 α(재설계 M3 H: 밝은 금·붉은·흰 효과 위에서도 읽히게)
const OL4: Array[Vector2] = [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1)]   # 먹 외곽 1px(같은 글꼴 텍스처 — 묶음이 안 끊긴다)
# 연속 굿
var _streak: PackedInt32Array = PackedInt32Array([0, 0])          # 0 해원 1 퇴치
var _streak_last: PackedFloat32Array = PackedFloat32Array([-10, -10])
var _streak_s: PackedStringArray = PackedStringArray(["", ""])
var _streak_n: PackedInt32Array = PackedInt32Array([0, 0])   # 칩에 보이는 수(끊긴 뒤 흐려지는 동안에도 마지막 수)
const CHIP_PRE: Array[String] = ["풀어 줌 ×", "처치 ×"]
var _chip_pre_w: PackedFloat32Array = PackedFloat32Array([-1.0, -1.0])
var _chip_fs: int = -1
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
# ── 재설계 M3 J: 상단 시간 묶음 · 다음 사건 · 보스 바 · 처치 수 · 아이템 칸(값은 waves_stage1.hud.*, 없으면 아래 기본값)
const CLOCK_SZ: int = 24              # 큰 시계(Galmuri11 Bold ×2 — 픽셀 그대로 두 배)
const CLOCK_Y: float = 26.0           # 시계 기준선
const BAR_W: float = 260.0            # 진행 바 폭(hud.bar_w)
const BAR_H: float = 6.0              # 진행 바 높이(hud.bar_h)
const BAR_Y: float = 31.0             # 진행 바 위 끝
const ROW_Y: float = 42.0             # 한 줄(목표·다음) 위 끝
const EVO_TAG_X: float = 129.0        # 진화 준비 표(무구 6칸 오른쪽)
const SLOT_GAP: float = 4.0           # 위 가운데 칸 사이('다음' 줄 · 중간보스 바 · 할 일 줄, 재설계 M4 반복 2 C)
## 급한 할 일(위험·포위·중간보스): 이 줄이 걸린 동안 '다음' 줄은 그 사건이 임박(_pulse_sec 안)할 때만 — 위 글은 하나(9:02 캡처:
## '다음 · 흑룡 0:59' 가 '금빛 틈으로 나가세요' 바로 위에 붙어 두 줄이 다퉜다). 진행 바 표지는 그대로라 '다음'은 바에서 읽힌다.
const URGENT_GOALS: Array[String] = ["danger", "danger_long", "ring_out", "midboss"]
const BOSS_BAR_W: float = 300.0       # 보스 체력 바 폭(진행 바가 이 폭으로 늘어난다)
const BOSS_BAR_H: float = 8.0
var _tl: HudTL = null           # 진행 바 표지(실전만)
var _bar_w: float = BAR_W
var _bar_h: float = BAR_H
var _bar_label: String = ""           # '용이 내려오기까지'
var _pulse_sec: float = 5.0           # 다음 표지 맥박(사건 몇 초 전부터)
var _goal_intro_sec: float = 20.0     # 첫 '지금 할 일' 줄을 보여 줄 시간(그 뒤로는 쓸모 있을 때만)
var _dragon_from: float = -1.0        # 이 시각부터 끝 용 머리가 늘 맥박(그림자 #2 · 9:00)
var _dragon_hot_until: float = -1.0   # 전조 신호(Events omen) 뒤 잠깐 맥박(실시간)
var _next_i: int = -1                 # 다음 표지 번호(0.25초마다)
var _next_sec: int = -1
var _next_s: String = ""              # '다음 · 강한 귀신 0:24'
var _next_threat: bool = false        # 다음 표지가 위협이고 임박(맥박 중) → 이름 자홍
var _next_w: float = 0.0
var _ring_until: float = -1.0         # 포위(에워싸기) 진행 중(게임 시각) — '포위를 뚫으세요'
var _ring_goal_sec: float = 16.0
var _kills_last: int = -1
var _kills_s: String = "0"
var _kills_w: float = 0.0
var _lv_w: float = 0.0
var _clock_cs: String = ""            # 큰 시계 폭 캐시
var _clock_w: float = 0.0
# 보스 체력 바(진행 바 자리). M4 가 set_boss_bar 로 값을 주면 그것을, 아니면 boss_spawned 의 핸들 체력(han)을 쓴다.
var _bb_ext: bool = false
var _bb_name: String = ""
var _bb_ratio: float = 1.0
var _bb_trail: float = 1.0
var _bb_ticks: PackedFloat32Array = PackedFloat32Array([0.65, 0.30])
var _bb_t0: float = -1.0              # 보스 바가 나타난 실시간(진행 바 → 보스 바 0.6초 변신)
var _boss_name_s1: String = ""        # 스테이지 1 보스 이름(데이터 boss.name_ko → hud.boss_name_ko → UiCopy.BOSS_NAME)
# 재설계 M4(통합, m4_requests_N.txt 6번): 흑룡 판 — 등장(dragon_entrance 1~3) 동안 보스 바·할 일 줄을 미루고(위쪽 3분의 1은 이름 글 하나),
# 용이 한 번 내려온 뒤에는 '용이 내려오기까지' 진행 바를 다시 그리지 않는다(처치 연출 중 clear_boss_bar 뒤 포함).
var _dr_down: bool = false            # boss_spawned(흑룡) 받음
var _dr_wait: bool = false            # 흑룡 등장 중(싸움 시작 dragon_entrance(4) 전)
var _dr_s3: float = -1.0              # 등장 3단계(이름) 게임 시각
var _dr_open_at: float = -1.0         # 보스 바를 열 게임 시각(이름 글이 끝날 때 — 위쪽에 글 하나만)
var _dr_dead: bool = false            # 흑룡 처치 — 처치 연출~결과 화면 동안 목표 줄 비움(위쪽은 연출 글 하나)
# 흑룡이 위협일 때 체력 위험 줄(재설계 M4 반복 2 C — '무리에서 빠져나가세요'는 잡귀 무리 말이다). 데이터 hud.danger_dragon_ko·danger_long_dragon_ko.
var _dr_danger: String = "위험! 자홍빛 밖으로 비켜서세요"
var _dr_danger_long: String = "용 몸에서 떨어져 자홍빛을 피하세요"
# 신령의 시험(스테이지 1, 재설계 M6): 시험 동안 귀신 떼 이야기(다음 줄·위험·연속 칩·알림)를 걷고 멈춘 시계를 흐리게, 이긴 뒤 '산신과 함께' 표
var _st_live: bool = false            # 예고 ~ 무대가 걷힐 때까지
var _st_hold: bool = false            # 그중 굿판 시계가 멈춘 동안(무대) — 진행 바 자리는 시험 안내판(deities/trial_panel.gd)이 쓴다
var _td: TrialDirector = null
var _with_s: String = ""              # 이번 판 끝까지 돕는 신령 표("" = 없음)
var _with_col: Color = UiKit.HWANG_HI
var _with_gaho: bool = false
var _with_w: float = 0.0
var _with_fs: int = 0
var _with_pop: float = 0.0
var _with_ver: int = 0
var _with_wait: bool = false          # 시험이 끝나 무대가 걷힌 뒤에 띄운다(안내판 '시험 통과'·카드 화면과 겹치지 않게)
var _tl_trial: int = -1               # 진행 바의 시험 표지 번호
const CLOCK_HOLD_S: String = "멈춤"
const WITH_POP: float = 1.6
# 아이템(패시브) 칸: 이름 첫 글자 + 레벨 점(1초마다 다시 읽음)
var _psv_glyph: PackedStringArray = PackedStringArray()
var _psv_lv: PackedInt32Array = PackedInt32Array()
var _psv_max: int = 5
# ── 재설계 M3 H: 바뀐 블록만 다시 그리기 · 위 글 하나
var _s1: bool = false                 # 스테이지 1 배치(정리 모드 실전)
var _sig: PackedInt64Array = PackedInt64Array()        # 블록별 마지막 서명(-1 = 아직 안 그림)
var _vr_keys: Array[PackedStringArray] = []            # 블록별 지난 그리기에서 쓴 vis_rects 키(안 다시 그린 프레임에 프레임 번호만 새로)
var _drawing: int = -1                # 지금 그리는 블록
var _dirty_all: bool = true
var _last_large: bool = false
var _bar_label_w: float = 0.0
var _pres: Node = null                # waves presenter(한 번 찾아 둔다)
var _pres_up: bool = false            # 이번 프레임 waves 가운데 글(막·예고·카드)이 떠 있는가
# ── 재설계 M4 P1: '다음 · …' 줄은 진행 바 묶음의 일부(위 글 하나 규칙의 '글'이 아니다) — 보스 바가 없으면 늘 보인다.
#   숨는 때는 지금 떠 있는 예고 띠가 같은 사건(다음 표지 시각 ±NEXT_DUP_SEC 에 터지는 wave_warn)을 알릴 때와
#   급한 할 일 줄(URGENT_GOALS, 재설계 M4 반복 2 C)이 걸렸는데 다음 사건이 아직 임박하지 않을 때.
#   고정 칸 순서(M4 반복 2 C): 시계 → 진행 바 · 다음 → 강철이 바(이름표) → 할 일 줄 하나. 띠·배너는 top_bottom() 아래에 앉는다.
const NEXT_DUP_SEC: float = 1.5
const WARN_RING: int = 8
var _pres_band: bool = false          # 이번 프레임 waves 예고 띠(CQ_BANNER)가 떠 있는가
var _warn_fire: PackedFloat32Array = PackedFloat32Array()   # 최근 wave_warn 이 터질 게임 시각(고리 WARN_RING)
var _warn_k: int = 0
var _nv: bool = false                 # 이번 프레임 '다음' 줄을 그리는가(_s1_prep)
var _gv: bool = false                 # 이번 프레임 할 일 줄을 그리는가
var _tb_last: float = 56.0            # top_bottom 마지막 값(띠가 떠 있는 동안은 줄지 않는다 — 띠가 위로 튀지 않게)
var _next_rect: Rect2 = Rect2()       # 마지막으로 그린 '다음' 줄 사각형(자동 시험 겹침 집계)
var stat_next_want: int = 0           # 자동 시험: 보스 바가 없고 다음 표지가 있는 프레임
var stat_next_shown: int = 0          #   그중 '다음' 줄을 그린 프레임
var stat_next_dup: int = 0            #   같은 사건 예고 띠 때문에 숨긴 프레임
var stat_next_quiet: int = 0          #   급한 할 일 줄(URGENT_GOALS) 때문에 숨긴 프레임(재설계 M4 반복 2 C)
var stat_next_overlap: int = 0        #   '다음' 줄이 waves 띠·배너·카드나 시계와 겹친 프레임(0 이어야 한다)
var _tl_nx: int = -1                  # 진행 바 다음 표지 번호
var _tl_hot: bool = false             # 다음 표지가 맥박 중(pulse_sec 안)
var _dragon_hot: bool = false         # 끝 용 머리 맥박
var _goal_yield: bool = false         # 지금 할 일 줄이 waves 글에 비키는 종류인가
var _goal_ver: int = 0
var _next_ver: int = 0
var _lv_ver: int = 0
var _kills_ver: int = 0
var _lane_ver: int = 0
var _psv_ver: int = 0
var _bb_ver: int = 0
var _streak_ver: PackedInt32Array = PackedInt32Array([0, 0])
var _debug_ver: int = 0
var _slot_has: PackedByteArray = PackedByteArray([0, 0, 0, 0, 0, 0])   # 무구 칸에 무구가 있는가(B_TL 서명이 채운다)
var _goal_w: float = -1.0             # 할 일 줄 글 폭(글이 바뀔 때만 잰다)

# 그리기 비용 측정(--hud-perf: 5초 창마다 [hud] perf 줄). 블록 _draw 시간 합(µs)·다시 그린 블록 수.
var _pf_on: bool = false
var _pf_us: int = 0                   # 창 안 합
var _pf_cur: int = 0                  # 이번 프레임 합
var _pf_max: int = 0
var _pf_frames: int = 0
var _pf_redraws: int = 0
var _pf_win: int = -1
var _pf_by: PackedInt32Array = PackedInt32Array([0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0])

const COMBO_THR: Array[int] = [20, 40, 80, 150]
const BOX_GRADE: Array[String] = ["작은 복", "좋은 복", "큰 복"]   # 소길·중길·대길을 쉬운 말로(처음 하는 사람이 읽고 바로 안다)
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
	_pf_on = OS.get_cmdline_user_args().has("--hud-perf")
	for i in N_BLOCKS:
		var b: Block = Block.new()
		b.draw_cb = _draw_block
		b.which = i
		if _pf_on:
			b.perf = _perf_add
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		if i in [B_TL, B_TC, B_TR, B_ANIM, B_TLFX, B_BAR, B_BEAT, B_GIUN]:
			b.offset_top = XP_SHIFT          # 두꺼운 경험치 바 아래로(위쪽 블록만)
			b.offset_bottom = XP_SHIFT
		add_child(b)
		_blocks.append(b)
	guide = GUIDE_SCRIPT.new() as Control
	guide.name = "Guide"
	add_child(guide)
	move_child(guide, 0)          # 월드 오버레이는 HUD 블록 아래
	ledger = LEDGER_SCRIPT.new() as Node
	ledger.name = "RunLedger"
	add_child(ledger)
	_boss_time = Data.num("waves_stage1", "boss_time_sec", 600.0)
	_end_s = " / " + K.fmt_time(_boss_time)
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
	# M7 고른 순간: 아이템을 고르면 1초 폴링을 기다리지 않고 칸을 바로 만든다(날아온 아이콘이 빈자리에 꽂히지 않게)
	Events.levelup_chosen.connect(func(_c: Dictionary) -> void: _poll_passives.call_deferred(Game.weapons as WeaponManager))
	Events.weapon_leveled.connect(_on_weapon_leveled)
	Events.weapon_evolved.connect(_on_weapon_evolved)
	Events.player_damaged.connect(_on_player_damaged)
	Events.gongsu_spoken.connect(_on_gongsu)
	Events.box_opened.connect(_on_box_opened)
	Events.elite_spawned.connect(func(h: int, _sp: StringName) -> void:
		_ev_elite_h[_ev_elite_k] = h
		_ev_elite_k = (_ev_elite_k + 1) % _ev_elite_h.size())
	Events.boss_spawned.connect(_on_boss_spawned)
	Events.boss_resolved.connect(func(_h: int, _k: StringName, _n: float) -> void: _boss_handle = -1)
	Events.dragon_entrance.connect(_on_dragon_entrance)
	Events.dragon_died.connect(func(_p: Vector2) -> void:
		_dr_dead = true
		_fight_mark(true))
	HudTL.fight = {}          # 이번 판 흑룡 싸움 요약(결과 화면, 메모리만) — 지난 판 값을 비운다(재설계 M4 반복 2 C)
	Events.wave_event.connect(_on_wave_event)
	_warn_fire.resize(WARN_RING)
	_warn_fire.fill(-100.0)
	Events.wave_warn.connect(func(_id: StringName, in_sec: float, _p: Dictionary) -> void:
		_warn_fire[_warn_k] = Game.stage_sec() + in_sec
		_warn_k = (_warn_k + 1) % WARN_RING)
	Events.settlement_started.connect(func(_r: StringName, _p: Dictionary) -> void: _settle = true)
	Events.boss_resolved.connect(func(_h: int, _k: StringName, _n: float) -> void: clear_boss_bar())
	_setup_time_hud()
	_on_geori(Beat.geori_id, Beat.bpm, Beat.jangdan)
	_lv_s = "Lv %d" % maxi(1, Game.level)
	# 실전: 기운 바(넋 ↔ 살)는 첫 판에도 처음부터 보인다(2026-11-26 사용자 피드백 — 첫 판 2분 숨김이 '빠진 UI'로 보였다).
	#   길잡이는 2분(또는 살기 20)에 그대로 깜빡이며 한 줄 설명한다(guide.gd).
	# 연습 굿판: 기운 바는 '살' 단계에서 디렉터가 reveal_giun() 으로 연다(design/17 §5.1)
	if Game.tutorial_mode:
		_giun_on = false
		_giun_vis = 0.0
	_s1 = _lean and not Game.tutorial_mode
	_sig.resize(N_BLOCKS)
	_sig.fill(-1)
	_vr_keys.resize(N_BLOCKS)
	for i in N_BLOCKS:
		_vr_keys[i] = PackedStringArray()
	_bar_label_w = _f_small.get_string_size(_bar_label, HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.SZ_SMALL).x if _bar_label != "" else 0.0
	_lv_w = -1.0
	_kills_w = -1.0
	_next_w = -1.0


## 블록 하나의 _draw 시간(µs) — Block._draw 가 부른다.
func _perf_add(which: int, us: int) -> void:
	_pf_cur += us
	_pf_redraws += 1
	if which >= 0 and which < _pf_by.size():
		_pf_by[which] += us


## 프레임 끝 정산(_process 맨 앞): 지난 프레임 그리기 합을 창에 더하고, 5초(게임 시각) 창마다 한 줄.
func _perf_tick() -> void:
	_pf_us += _pf_cur
	_pf_max = maxi(_pf_max, _pf_cur)
	_pf_cur = 0
	_pf_frames += 1
	var w: int = int(Game.time_sec() / 5.0)
	if w == _pf_win:
		return
	if _pf_win >= 0 and _pf_frames > 0:
		var by: PackedStringArray = PackedStringArray()
		for i in _pf_by.size():
			if _pf_by[i] > 0:
				by.append("%d:%.0f" % [i, float(_pf_by[i]) / float(_pf_frames)])
		print("[hud] perf t=%s frames=%d draw_us=%.1f max_us=%d redraws=%.2f by=[%s]" % [K.fmt_time(float(_pf_win * 5)), _pf_frames,
			float(_pf_us) / float(_pf_frames), _pf_max, float(_pf_redraws) / float(_pf_frames), " ".join(by)])
	_pf_win = w
	_pf_us = 0
	_pf_max = 0
	_pf_frames = 0
	_pf_redraws = 0
	_pf_by.fill(0)


# ─── 이벤트 ─────────────────────────────────────────────────────────────

func _on_level_up(l: int) -> void:
	_lv_s = "Lv %d" % l
	_lv_w = -1.0
	_lv_ver += 1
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


## 재설계 M3 J: 상단 시간 묶음 준비. 값은 waves_stage1.hud.*(없으면 기본값), 진행 바 표지는 HudTL(hud_marks 또는 대체).
func _setup_time_hud() -> void:
	_boss_name_s1 = String(Data.get_value("waves_stage1", "boss.name_ko", ""))
	if _boss_name_s1 == "":
		_boss_name_s1 = String(Data.get_value("waves_stage1", "hud.boss_name_ko", UiCopy.BOSS_NAME))
	var tk: Variant = Data.get_value("waves_stage1", "hud.boss_phase_ticks", Data.get_value("waves_stage1", "boss.phase_ticks", null))
	if tk is Array and not (tk as Array).is_empty():
		_bb_ticks = PackedFloat32Array()
		for v: Variant in tk:
			if v is float or v is int:
				_bb_ticks.append(float(v))
	if Game.tutorial_mode:
		return
	_bar_w = Data.num("waves_stage1", "hud.bar_w", BAR_W)
	_bar_h = Data.num("waves_stage1", "hud.bar_h", BAR_H)
	_bar_label = String(Data.get_value("waves_stage1", "hud.bar_label_ko", UiCopy.BAR_LABEL))
	_pulse_sec = Data.num("waves_stage1", "hud.next_pulse_sec", 5.0)
	_goal_intro_sec = Data.num("waves_stage1", "hud.goal_intro_sec", 20.0)
	_ring_goal_sec = Data.num("waves_stage1", "hud.ring_goal_sec", 16.0)
	_dr_danger = String(Data.get_value("waves_stage1", "hud.danger_dragon_ko", _dr_danger))
	_dr_danger_long = String(Data.get_value("waves_stage1", "hud.danger_long_dragon_ko", _dr_danger_long))
	_edge_sec = Data.num("waves_stage1", "hud.edge_sec", EDGE_SEC)
	_edge_wait_q = Data.num("waves_stage1", "hud.edge_wait_quiet_sec", EDGE_WAIT_QUIET)
	_edge_wait_n = Data.num("waves_stage1", "hud.edge_wait_sec", EDGE_WAIT_NORMAL)
	_edge_cut = Data.num("waves_stage1", "hud.edge_cut_shown_sec", EDGE_CUT_SHOWN)
	_tl = HudTL.new()
	_tl.load_marks(_boss_time)
	_tl_trial = _tl.first_of(HudTL.K_TRIAL)
	_setup_evo_rule()
	# 끝 용 머리가 늘 맥박치는 시각: hud.dragon_pulse_from_sec → omens 의 마지막 그림자(shadow_pass, 03 §5 9:00) → 보스 60초 전
	_dragon_from = Data.num("waves_stage1", "hud.dragon_pulse_from_sec", -1.0)
	if _dragon_from < 0.0:
		var om: Variant = Data.get_value("waves_stage1", "omens", [])
		if om is Array:
			for e: Variant in om:
				if e is Dictionary and String((e as Dictionary).get("kind", "")).contains("shadow"):
					_dragon_from = maxf(_dragon_from, HudTL._num(e, ["t", "time_sec"], -1.0))
	if _dragon_from < 0.0:
		_dragon_from = _boss_time - 60.0
	# 전조 신호(waves 가 더하는 Events 신호 — 이름·인자 수가 달라도 받는다): 용 머리 잠깐 맥박. wave_event 'omen' 도 받는다(_on_wave_event).
	for sn: StringName in [&"omen", &"dragon_omen", &"stage_omen"]:
		if Events.has_signal(sn):
			var n: int = _sig_argc(Events, sn)
			if n > 0:
				Events.connect(sn, _on_omen_pulse.unbind(n))
			else:
				Events.connect(sn, _on_omen_pulse)


# ─── 진화 약속(재설계 M5 반복 2 H) ─────────────────────────────────────
## 3:19 정예 상자에서 "주우면 무기가 진화해요"라 하고 강화만 줬다 → 말하기 전에 상자가 쓰는 규칙(pickup_manager._open_box)을 그대로 본다.

func _setup_evo_rule() -> void:
	_ev_min_sub = int(Data.num("waves_stage1", "box_rules.evolve_min_sub", 0.0))
	_ev_any_t = Data.num("waves_stage1", "box_rules.evolve_any_after_sec", 0.0)
	_ev_until = int(Data.num("waves_stage1", "growth_guard.until_evos", 0.0))
	var fs: Variant = Data.get_value("waves_stage1", "growth_guard.finish_steps_by_sub", [])
	if fs is Array:
		for v: Variant in fs:
			_ev_steps.append(int(v))
	_ev_mb_t = Data.num("waves_stage1", "midboss.time_sec", _boss_time * 0.5)
	var el: Variant = Data.get_value("waves_stage1", "elites", [])
	if el is Array:
		for e: Variant in el:
			if e is Dictionary:
				_ev_elites.append(float((e as Dictionary).get("time_sec", -1.0)))


## 상자 등급 번호 sub(0 정예 · 1 원귀 · 2 중간보스 · 3 보스)가 지금 열리면 진화를 주는가.
func box_evolves(sub: int) -> bool:
	if sub < _ev_min_sub and Game.stage_sec() < _ev_any_t:
		return false
	var wm: WeaponManager = Game.weapons as WeaponManager
	if wm == null:
		return false
	if not wm.evolvable_ids().is_empty():
		return true
	if _ev_steps.is_empty() or wm.evolution_count() >= _ev_until:
		return false
	var need: int = wm.evo_steps(wm.evo_target())
	return need > 0 and need <= _ev_steps[clampi(sub, 0, _ev_steps.size() - 1)]


## 강철이가 물러가며 상자를 두고 갔는가(진화가 하나도 없을 때만 — spawn_director._midboss_exit_box 와 같은 규칙).
func midboss_left_box() -> bool:
	var wm: WeaponManager = Game.weapons as WeaponManager
	return wm != null and wm.evolution_count() == 0 and bool(Data.get_value("waves_stage1", "growth_guard.midboss_exit_box", false))


## 진화 준비 표 둘째 줄(1초마다): 어느 상자에서 열리는지 — 강철이 예정 시각 · 강철이 잡기 · 상자 줍기 · 다음 강한 귀신. 줄 상자가 없으면 "".
func _evo_where(t: float) -> String:
	if _dr_down or _settle:
		return ""                                     # 흑룡이 내려온 뒤에는 열 상자가 없다
	if _mb_handle >= 0:
		return UiCopy.EVO_TAG_FIGHT
	var pk: PickupManager = Game.pickups as PickupManager
	var boxes: int = (pk._kind_n[PickupManager.Pk.BOX_GIL] + pk._kind_n[PickupManager.Pk.BOX_NEOK]) if pk != null else 0
	if boxes > 0 and (t >= _ev_any_t or _ev_mb_seen):
		return UiCopy.EVO_TAG_PICK
	if t < _ev_mb_t:
		var l: int = int(ceilf(_ev_mb_t - t))
		return UiCopy.EVO_TAG_MB % [l / 60, l % 60]
	if not _ev_mb_seen and t < _ev_mb_t + 5.0:
		return UiCopy.EVO_TAG_FIGHT
	var em: EnemyManager = Game.enemies as EnemyManager
	if em != null:
		for h: int in _ev_elite_h:
			if h >= 0 and em.is_alive(em.slot_of(h)):
				return UiCopy.EVO_TAG_ELITE_FIGHT
	for et: float in _ev_elites:
		if et > t and et >= _ev_any_t:
			var l2: int = int(ceilf(et - t))
			return UiCopy.EVO_TAG_ELITE % [l2 / 60, l2 % 60]
	return ""


## 진화를 열 상자가 앞으로 있거나 지금 있나 — 점지 카드가 진화를 약속해도 되는지 묻는다(ui/levelup.gd). 스테이지 1 밖에서는 늘 그렇다.
func evo_box_ahead() -> bool:
	return not _s1 or _evo_where(Game.time_sec()) != ""


## 1초마다: 무구 칸의 진화 준비 표시 + 준비된 순간 글 칸에 한 번.
func _evo_step(wm: WeaponManager) -> void:
	var any: bool = false
	var t: float = Game.stage_sec()
	var where: String = ""
	for i in 6:
		if _slot_evo[i] != 0:
			any = true
	if any:
		where = _evo_where(t)
	if where == "" and any:
		_slot_evo.fill(0)            # 더 열 상자가 없다 — 지키지 못할 약속(금 맥박)도 끈다
	if where != _ev_tag:
		_ev_tag = where
		_ev_tag_w = maxf(_f_small.get_string_size(where, HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.SZ_SMALL).x,
			_f_small.get_string_size(UiCopy.EVO_TAG, HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.SZ_SMALL).x) if where != "" else 0.0
		_ev_ver += 1
	if where == "" or wm == null or _st_live:
		return                               # 시험 중에는 말하지 않는다(글 칸이 받지 않는다 — 끝난 뒤에 말한다)
	for i in 6:
		if _slot_evo[i] == 0:
			continue
		var w: WeaponBase = wm.weapon_at(i)
		if w == null or _ev_said.has(w.id):
			continue
		_ev_said[w.id] = true
		if Game.autotest:
			print("[ui] evo_ready t=%.1f wpn=%s where=%s" % [t, w.id, where])
		var c: Array[String] = UiCopy.EVO_READY_SLOT if (t < _ev_any_t and (not _ev_mb_seen or _mb_handle >= 0)) else UiCopy.EVO_READY_SLOT_BOX
		_msg("evo_ready", c[0] % UiKit.weapon_name(String(w.id)), c[1], 2, "진")
		break


## waves 의 글 칸에 한 줄(없으면 false).
func _msg(id: String, title: String, hint: String, level: int, glyph: String = "") -> bool:
	var pr: Node = _presenter()
	return pr != null and pr.has_method(&"push_msg") and bool(pr.call(&"push_msg", id, title, hint, level, glyph))


## 할 일(_pick_goal_s1 이 고른 것)을 글 칸으로: 바뀔 때 한 번, 위험·포위는 이어지는 동안 사이를 두고 되풀이.
func _goal_to_slot(id: String, txt: String, t: float) -> void:
	var fresh: bool = id != _gs_id
	_gs_id = id
	if id == "":
		return
	var danger: bool = id == "danger" or id == "danger_long"
	if danger and t - _gs_danger_t > GS_DANGER_FORGET:
		_gs_danger_n = 0                     # 한참 괜찮았다 — 다시 처음부터
	var wait_k: float = float(1 << clampi(_gs_danger_n - 1, 0, 2))
	if fresh:
		if id == "ring_out":
			_gs_t = t - 2.0                # 예고 띠가 방금 같은 말을 했다 — 2.5초 뒤에도 안에 있으면 다시
			return
		if danger and t - _gs_danger_t < GS_DANGER_QUIET * wait_k:
			return
	elif not (danger and t - _gs_t >= GS_DANGER_AGAIN * wait_k) and not (id == "ring_out" and t - _gs_t >= GS_RING_AGAIN):
		return
	var key: String = id + "_dragon" if (danger and _dr_down and not _settle) else id
	if not UiCopy.GOAL_SLOT.has(key):
		return
	if id == "goal" and _lane_says("promise"):
		return                               # 0:12 어머니가 같은 말을 한다("용은 10분 뒤 다시 내려온다" · "그때까지 버텨 다오") — 한 번만
	if id == "ring_out":
		var pr: Node = _presenter()
		if pr == null or not pr.has_method(&"ring_inside") or not bool(pr.call(&"ring_inside")):
			return                           # 이미 빠져나왔다
	var c: Array = UiCopy.GOAL_SLOT[key]
	_gs_t = t
	if danger:
		_gs_danger_t = t
		_gs_danger_n += 1
	var lv: int = 5 if (danger or id == "ring_out") else (4 if id == "settle" else (3 if id == "goal" else (2 if id.begins_with("box_") or id.begins_with("boss") else 1)))
	var title: String = String(c[0])
	_msg(id, title % txt if title.contains("%s") else title, String(c[1]), lv, "!" if danger else ("포" if id == "ring_out" else ""))


## 아래 이야기 줄(ui/story_lane)이 이번 판에 그 줄을 말하는가.
func _lane_says(line_id: String) -> bool:
	var pr: Node = _presenter()
	var lane: Control = pr.get("story_lane") as Control if pr != null else null
	return lane != null and lane.has_method(&"has_line") and bool(lane.call(&"has_line", line_id))


## 신호 인자 수(없으면 -1).
static func _sig_argc(obj: Object, sig: StringName) -> int:
	for s: Dictionary in obj.get_signal_list():
		if StringName(s.get("name", "")) == sig:
			return (s.get("args", []) as Array).size()
	return -1


func _on_omen_pulse() -> void:
	_dragon_hot_until = Time.get_ticks_msec() / 1000.0 + 3.0


## M4 훅: 진행 바 자리를 보스 체력 바로 쓴다(진행 바 → 보스 바 0.6초 변신). 매 프레임 불러도 된다(값만 바꾼다).
##  boss_name: 바 왼쪽 붓 이름("" 이면 그대로) · ratio: 남은 체력 0..1 · phase_ticks: 페이즈 경계 체력 비율(예: [0.65, 0.30], Array/PackedFloat32Array, null 이면 그대로).
## 부르지 않으면 boss_spawned 의 핸들 체력(han)과 데이터 눈금(hud.boss_phase_ticks → boss.phase_ticks → 0.65·0.30)을 쓴다.
func set_boss_bar(boss_name: String, ratio: float, phase_ticks: Variant = null) -> void:
	if _bb_t0 < 0.0:
		_bb_t0 = Time.get_ticks_msec() / 1000.0
		_bb_trail = clampf(ratio, 0.0, 1.0)
	_bb_ext = true
	if boss_name != "" and boss_name != _bb_name:
		_bb_name = boss_name
		_bb_ver += 1
	_bb_ratio = clampf(ratio, 0.0, 1.0)
	if phase_ticks is Array or phase_ticks is PackedFloat32Array:
		var same: bool = (phase_ticks as Variant).size() == _bb_ticks.size()
		if same:
			for i in _bb_ticks.size():
				if not is_equal_approx(float((phase_ticks as Variant)[i]), _bb_ticks[i]):
					same = false
					break
		if not same:
			_bb_ticks = PackedFloat32Array()
			for v: Variant in (phase_ticks as Variant):
				_bb_ticks.append(float(v))
			_bb_ver += 1


## 보스 바를 거둔다(처치·결말). 진행 바는 다시 나오지 않는다(시각이 보스 시각을 지났다).
func clear_boss_bar() -> void:
	_bb_ext = false
	_bb_t0 = -1.0
	_boss_handle = -1


func _boss_bar_on() -> bool:
	return (_bb_ext or _boss_handle >= 0) and not _dr_wait


## 진행 바 '용이 내려오기까지'(표지·다음 줄)를 그리는가: 보스 바가 없고, 흑룡이 아직 내려오지 않았다.
func _tl_on() -> bool:
	return _tl != null and not _dr_down and not _boss_bar_on() and not _st_hold


## 흑룡 등장 단계(M4): 4 = 싸움 시작 — 미뤄 둔 보스 바를 그때 변신(0.6초)으로 연다.
## 4단계가 이름 글(cine.name_sec, 3단계부터)보다 먼저 오면 이름이 끝날 때까지 더 미룬다(m4_it1 캡처: 이름 띠·바·할 일 줄이 겹쳤다).
func _on_dragon_entrance(stage: int, _p: Dictionary) -> void:
	_dr_down = true
	if stage == 3:
		_dr_s3 = Game.time_sec()   # 이름 글(dragon_cinematics._name_t0)과 같은 싸움 시계 — 시험으로 굿판 시계가 멈췄던 판에서도 어긋나지 않게
	if stage >= 4 and HudTL.fight.is_empty():
		var t0: float = Game.stage_sec()
		HudTL.fight = {"start": t0, "end": t0, "killed": false, "hp": 1.0}
	if stage >= 4 and _dr_wait and _dr_open_at < 0.0:
		var name_end: float = (_dr_s3 + Data.num("boss_heukryong", "cine.name_sec", 1.7)) if _dr_s3 >= 0.0 else -1.0
		if Game.time_sec() < name_end:
			_dr_open_at = name_end
		else:
			_dr_open_bar()


## 흑룡 싸움 요약(HudTL.fight, 결과 화면 진행 막대·요약 줄): 싸움 중에는 끝 시각·남은 체력을 따라가고, 처치(killed)·정산이면 멈춘다.
## 렌더·UI 전용 — 시뮬은 이 값을 읽지 않는다. 새 키를 만들지 않고 값만 바꾼다(프레임마다 할당 없음).
func _fight_mark(killed: bool) -> void:
	var fd: Dictionary = HudTL.fight
	if fd.is_empty() or bool(fd["killed"]):
		return
	fd["end"] = Game.stage_sec()
	if killed:
		fd["killed"] = true
		fd["hp"] = 0.0
	elif _boss_bar_on():
		fd["hp"] = _bb_ratio


func _dr_open_bar() -> void:
	_dr_open_at = -1.0
	if not _dr_wait:
		return
	_dr_wait = false
	_bb_t0 = Time.get_ticks_msec() / 1000.0
	_bb_ver += 1
	_on_boss_bar_shown()


## 읽기 전용 화면 칸(640×360 내부 px, 재설계 M5 통합 R-Q1) — 흑룡 등장 포효 틀(dragon_cinematics)이 머리를 비켜 둘 자리.
## 왼쪽 위 무구 6칸(6 + i×20, 7, 18×18) + 아이템 줄(y 31~47).
func top_left_rect() -> Rect2:
	if _ev_tag != "" and not _st_hold:
		return Rect2(5.0, 6.0, EVO_TAG_X + _ev_tag_w + 8.0 - 5.0, 42.0)
	return Rect2(5.0, 6.0, 121.0, 42.0)


## 시험 안내판이 덮으면 안 되는 위 칸들(실제로 그린 자리, 640×360 내부 px) — trial_hud 검사용. 받은 배열을 비우고 채운다(할당 없음).
## 무구 6칸(y 7~25) · 아이템 줄(있을 때, y 30~47) · 큰 시계 글자(아래 끝 y 28) · 오른쪽 위 Lv 판.
func keep_out(out: Array[Rect2], names: PackedStringArray) -> void:
	out.clear()
	names.clear()
	if not _s1:
		return
	out.append(Rect2(5.0, 6.0, 121.0, 20.0))
	names.append("hud:weapons")
	if _psv_glyph.size() > 0:
		out.append(Rect2(5.0, 30.0, float(_psv_glyph.size()) * 15.0, 18.0))
		names.append("hud:items")
	out.append(Rect2(roundf(size.x * 0.5) - 45.0, 2.0, 90.0, 26.0))
	names.append("hud:clock")
	var bw: float = roundf(maxf(_lv_w, _kills_w + 8.0) + 9.0)
	out.append(Rect2(size.x - 3.0 - bw, 4.0, bw, 30.0))
	names.append("hud:lv")


## 위 가운데 큰 시계(기준선 CLOCK_Y, 글 24px + 양옆 마름모 — 화면 가운데 ±45).
func clock_rect() -> Rect2:
	return Rect2(roundf(size.x * 0.5) - 45.0, CLOCK_Y - 24.0, 90.0, 28.0)


## 글 칸 판인가(스테이지 1: 위 가운데 글은 waves 의 글 칸 하나로 — 재설계 M5 반복 2 H).
func slot_mode() -> bool:
	return _s1


## 글 칸에 글이 떠 있으면 그 아래 끝, 아니면 top_bottom(). 싸움 카메라가 용 머리를 글 밑에 두지 않게(dragon_cinematics).
func msg_bottom() -> float:
	var pr: Node = _presenter()
	return 88.0 if (_s1 and pr != null and pr.has_method(&"slot_on_top") and bool(pr.call(&"slot_on_top"))) else top_bottom()


## 상단 가운데 묶음(시계·진행 바·한 줄·중간보스 바)의 아래 끝 y(640×360 기준). waves 의 예고 띠·막 배너가 이 아래에 앉는다.
func top_bottom() -> float:
	if not _lean or Game.tutorial_mode:
		return 60.0
	if _s1:
		return ROW_Y + 14.0      # 글 칸 판(M5 반복 2 H): 시계 · 진행 바 · 한 줄('다음' 또는 강철이 바) — 고정. 그 아래 y 60~88 이 글 칸
	var b: float = maxf(ROW_Y + 14.0, _rows_bottom())     # 중간보스 바 칸은 _rows_bottom 에 들어 있다(재설계 M4 반복 2 C)
	# 띠·배너가 떠 있는 동안은 줄이지 않는다(할 일 줄이 사라져도 띠가 위로 튀지 않게). 늘 때는 바로.
	if b < _tb_last and _pres_up:
		return _tb_last
	_tb_last = b
	return b


## 스테이지 1 위 가운데 고정 칸 순서(재설계 M4 반복 2 C): 시계 → 진행 바·'다음' 줄(ROW_Y) → 중간보스 바(이름표) → 글 하나(할 일 줄).
## 없는 칸은 건너뛰고 다음 칸이 올라온다. 칸 사이 SLOT_GAP(6:01·9:02 캡처: 줄·바가 붙어 한 덩어리로 쌓여 보였다). 그린 칸의 아래 끝 y.
func _rows_bottom() -> float:
	var y: float = _slot_goal_y()
	if _gv:
		y += float(UiKit.sz(&"bold")) + 2.0
	elif _mb_bar_vis():
		y -= SLOT_GAP
	elif _nv:
		y -= SLOT_GAP
	return y


## '다음' 줄 다음 칸의 위 끝 y.
func _slot_after_next() -> float:
	return (ROW_Y + float(UiKit.sz(&"body")) + 2.0 + SLOT_GAP) if _nv else ROW_Y


## 중간보스 바를 그리는가(보스 바가 없고 강철이가 살아 있다).
func _mb_bar_vis() -> bool:
	return _mb_handle >= 0 and not _mb_nobar and not _boss_bar_on()


## 중간보스 바 사각형(160×4, 가운데) — 칸 위 끝 + 2(자홍 테 2px). 칸 높이 = 테 2 + 바 4 + 남은 시간 줄 4.
func _mb_bar_rect() -> Rect2:
	if _s1:
		return Rect2(roundf(size.x * 0.5) - 80.0, ROW_Y + 4.0, 160.0, 5.0)     # '다음' 줄 자리를 대신 쓴다(이름 · 체력 · 남은 시간)
	return Rect2(roundf(size.x * 0.5) - 80.0, _slot_after_next() + 2.0, 160.0, 4.0)


## 할 일 줄 위 끝 y('다음' 줄 · 중간보스 바가 있으면 그 아래).
func _goal_row_y() -> float:
	return _slot_goal_y()


func _slot_goal_y() -> float:
	var y: float = _slot_after_next()
	if _mb_bar_vis():
		y += 10.0 + SLOT_GAP
	return y


func _on_beat(_idx: int, down: bool) -> void:
	_beat_k = 1.0
	_beat_down = down


## 신령의 시험(스테이지 1) 상태를 프레임마다 한 번 읽는다. 바뀐 프레임에만 전부 다시 그린다.
func _st_poll(delta: float) -> void:
	if _td == null or not is_instance_valid(_td):
		_td = (Game.run_root.get("trials") as TrialDirector) if Game.run_root != null else null
		if _td == null:
			return
	var live: bool = _td.st_live
	var hold: bool = live and _td.ph >= TrialDirector.Ph.CLEAR
	if live != _st_live or hold != _st_hold:
		_st_live = live
		_st_hold = hold
		_dirty_all = true
		if live:
			_lane_queue.clear()
			_lane_qgold.clear()
			_lane_qdur.clear()
			_lane_t = 0.0
	# 시각이 됐는데 강한 귀신을 기다리는 동안(wait_max_sec): '다음' 줄이 시험을 붙들고 있는다("신령의 시험 곧").
	# 이미 치른 시험(디버그 --trial-at 로 앞당긴 판 포함)은 '다음'에 다시 나오지 않는다.
	if _tl != null and _tl_trial >= 0:
		_tl.hold_i = _tl_trial if (_td.st_enabled and not _td.st_done and Game.stage_sec() >= _td.st_at) else -1
		_tl.skip_i = _tl_trial if _td.st_done else -1
	if _with_wait and not live:
		_with_wait = false
		_with_pop = WITH_POP
		_with_ver += 1
	if _with_pop > 0.0:
		_with_pop = maxf(0.0, _with_pop - delta)


## 이긴 신령은 판 끝까지 돕는다 — 오른쪽 위 Lv 판 아래 작은 표 '산신과 함께'(◆ 싸움 · ○ 모심으로 얻은 힘).
func _set_with(deity: StringName, face: StringName) -> void:
	var nm: String = TrialDirector.Defs.short_name(deity)
	_with_s = String(UiCopy.GOAL["st_with"]) % TrialHud.with_word(nm)
	_with_col = TrialDirector.Defs.color(deity).lightened(0.35)
	_with_gaho = face == &"gaho"
	_with_fs = 0
	_with_wait = true
	_with_ver += 1
	if Game.autotest:
		print("[trialhud] with '%s' face=%s" % [_with_s, face])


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
	if _s1:
		_set_with(deity, face)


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
	if _s1 and tier == K.TIER_MBOSS and not Game.tutorial_mode:
		_ev_mb_go = true                 # 강철이 상자: 정말 진화를 주는지는 다음 _process 에서 본다(시뮬 틱 안 처리기 시간)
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
		_streak_s[k] = CHIP_PRE[k] + str(n)
		_streak_n[k] = n
		_streak_ver[k] += 1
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
	# 상자를 이미 주웠다 — '주우면 진화해요'가 남아 있으면 거둔다
	var pr: Node = _presenter()
	if pr != null and pr.has_method(&"drop_msg"):
		pr.call(&"drop_msg", "box_mb")
		pr.call(&"drop_msg", "evo_ready")


func _on_player_damaged(_amount: float, _src: StringName, _hp: float, _hp_max: float) -> void:
	_hp_hit = 0.35


func _on_gongsu(deity: StringName, trigger: StringName, s: String) -> void:
	# 합일 호명 말은 trial_hud 큰 글자가 이미 말한다 — 위 레인에 되풀이하지 않는다(design/18 §2.3)
	if trigger == &"gs_hapil_word":
		return
	# 스테이지 1 시험 중: 시험 글(예고·할 일·결과) 하나만 — 신령의 말은 소리와 연출이 맡는다(재설계 M6)
	if _td != null and _td.st_live:
		return
	# 첫 판 5:00 전에는 공수 인용을 띄우지 않는다(새 이름을 줄인다, design/19 §3·§4.7-8)
	if _first_run and Game.stage_sec() < 300.0:
		return
	# 신령 공수는 trial_director 의 prio 를 읽는다. 신령 없는 공수(손님 행차·씨름 등 '할 일')는 위 레인.
	var prio: int = 2
	if deity != &"":
		var rr: Node = Game.run_root
		var td: TrialDirector = (rr.get("trials") as TrialDirector) if rr != null else null
		if td != null:
			prio = td.gongsu_prio
	# 스테이지 1: 따옴표(「」) 없이 쉬운 글 그대로
	var q: String = s if _s1 else "「%s」" % s
	if prio < 2:
		_push_edge(q, false, 0)
		return
	# 위 띠(예고 띠)·시련 안내판이 떠 있으면 버린다 — 위 구역은 한 번에 1개(design/18 §2.1)
	if _trial_panel_on() or _banner_on() or _card_on():
		return
	_push_lane(q, true, LANE_SEC)


## waves presenter(SpawnDirector.presenter) — 한 번 찾아 둔다.
func _presenter() -> Node:
	if _pres != null and is_instance_valid(_pres):
		return _pres
	_pres = null
	var rr: Node = Game.run_root
	var sd: Node = rr.get("spawn") as Node if rr != null else null
	var pr: Node = sd.get("presenter") as Node if sd != null else null
	if pr != null and pr.has_method(&"banner_on") and pr.has_method(&"card_on"):
		_pres = pr
	return _pres


## 예고 띠(waves 의 위 띠)가 떠 있는가.
func _banner_on() -> bool:
	var pr: Node = _presenter()
	return pr != null and bool(pr.call(&"banner_on"))


## 거리 카드·막 배너가 지금 그려지는가(waves).
func _card_on() -> bool:
	var pr: Node = _presenter()
	return pr != null and bool(pr.call(&"card_on"))


## 가장자리 알림 공개 입구(넋 동무 떠남·아이템 발동 등 다른 모듈용). prio 0 = 조용(늦으면 먼저 버림), 1 = 보통.
func push_edge(s: String, gold: bool = false, prio: int = 1) -> void:
	if Game.tutorial_mode:
		return
	_push_edge(s, gold, prio)


## 가장자리 알림 한 줄. 지금 줄이 있으면 대기 1개(순위가 같거나 높은 새 글이 바꾼다). 보일지는 _edge_step 이 정한다.
func _push_edge(s: String, gold: bool, prio: int = 1) -> void:
	var line: String = _edge_fit(s)
	if line == "":
		return
	var now: float = Time.get_ticks_msec() / 1000.0
	if _edge_s == "":
		_edge_set(line, gold, prio, now)
		return
	if _edge_q_s == "" or prio >= _edge_q_prio or now - _edge_q_born > _edge_wait(_edge_q_prio):
		if _edge_q_s != "":
			stat_edge_dropped += 1
		_edge_q_s = line
		_edge_q_gold = gold
		_edge_q_prio = prio
		_edge_q_born = now
	else:
		stat_edge_dropped += 1


func _edge_set(line: String, gold: bool, prio: int, born: float) -> void:
	_edge_s = line
	_edge_gold = gold
	_edge_prio = prio
	_edge_born = born
	_edge_t = _edge_sec
	_edge_shown = 0.0
	_edge_tw = _f_small.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.sz(&"small")).x if _f_small != null else 0.0
	_edge_text = PackedStringArray([line])
	_edge_ver += 1


func _edge_clear(dropped: bool) -> void:
	if dropped:
		stat_edge_dropped += 1
	_edge_s = ""
	_edge_t = 0.0
	_edge_text = PackedStringArray()
	_edge_ver += 1


func _edge_wait(prio: int) -> float:
	return _edge_wait_q if prio <= 0 else _edge_wait_n


## 한 줄에 맞추기(작은 글, 폭 _edge_w − 10). 넘치면 글자 단위로 자르고 '…'. 줄바꿈 없음. 넣을 때 한 번만.
func _edge_fit(s: String) -> String:
	var one: String = s.replace("\n", " ").strip_edges()
	if one == "" or _f_small == null:
		return one
	var fs: int = UiKit.sz(&"small")
	var mw: float = _edge_w() - 10.0
	if _f_small.get_string_size(one, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x <= mw:
		return one
	var n: int = one.length()
	while n > 1 and _f_small.get_string_size(one.left(n) + "…", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > mw:
		n -= 1
	return one.left(n).strip_edges() + "…"


## 매 프레임: 위쪽에 다른 글(공수 레인·waves 가운데 글·레벨업 등 가운데 슬롯 prio ≥ 1)이 있으면 숨기고 기다린다.
func _edge_step(delta: float) -> void:
	var now: float = Time.get_ticks_msec() / 1000.0
	var blocked: bool = _lane_vis or _pres_up or _st_live or Juice.center_busy(1)
	var was: bool = _edge_vis
	_edge_vis = false
	if _edge_s != "":
		if blocked:
			# 보이던 중 끊김: 충분히 보였으면 버리고, 아니면 멈췄다가 잇는다(기다림 한도 안에서)
			if (was and _edge_shown >= _edge_cut) or now - _edge_born - _edge_shown > _edge_wait(_edge_prio):
				_edge_clear(true)
		else:
			if _edge_shown <= 0.0:
				stat_edge_shown += 1
			_edge_vis = true
			_edge_shown += delta
			_edge_t -= delta
			if _edge_t <= 0.0:
				_edge_vis = false
				_edge_clear(false)
	if _edge_s == "" and _edge_q_s != "":
		var qs: String = _edge_q_s
		_edge_q_s = ""
		if now - _edge_q_born > _edge_wait(_edge_q_prio):
			stat_edge_dropped += 1
		else:
			_edge_set(qs, _edge_q_gold, _edge_q_prio, _edge_q_born)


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
	var s: String = ""
	if _s1:
		# 스테이지 1(재설계 M3 H): 짧은 한 줄 — 첫 이름 + '외 N'(등급 이름 소길·대길은 안 쓴다, 대길은 금 글로)
		s = "상자"
		if not names.is_empty():
			var more: int = -counts[0]
			for c: int in counts:
				more += c
			s = "상자 · %s" % names[0]
			if more > 0:
				s += " 외 %d" % more
			elif counts[0] > 1:
				s += " ×%d" % counts[0]
	else:
		var parts: PackedStringArray = PackedStringArray()
		for i in names.size():
			parts.append(names[i] if counts[i] <= 1 else "%s ×%d" % [names[i], counts[i]])
		s = "상자 · %s" % gname
		if not parts.is_empty():
			s += " — " + " · ".join(parts)
	# 맛보기 글 → 왼쪽 위 가장자리 알림(design/18 §2.1)
	_push_edge(s, grade >= 2, 1)


func _push_lane(s: String, gold: bool, dur: float = LANE_SEC) -> void:
	if _s1 and _msg("lane", s, "", 2 if gold else 1):
		return                           # 글 칸 판: 공수 레인 자리(위 가운데)는 글 칸 하나로 합쳤다
	if _lane_t > 0.0:
		if _lane_queue.size() < LANE_QUEUE:
			_lane_queue.append(s)
			_lane_qgold.append(1 if gold else 0)
			_lane_qdur.append(dur)
		return
	_lane_text = s
	_lane_gold = gold
	_lane_t = dur
	_lane_ver += 1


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
	var sid: String = String(id)
	# 포위(에워싸기) 시작: 원이 다 조일 때까지 '포위를 뚫으세요'(params 에 duration_sec 이 있으면 그것)
	if sid.contains("ewossagi") or sid.contains("encircle") or sid == "evt_ring":
		var dur: float = _ring_goal_sec
		if p.has("radius_px"):
			var rr: float = float(p.get("radius_px", 288.0))
			var v: float = maxf(1.0, float(p.get("shrink_px", 25.6)))
			dur = clampf((rr - float(p.get("stop_px", 96.0))) / v + 0.5, 4.0, 40.0)
		dur = float(p.get("duration_sec", dur))
		_ring_until = maxf(_ring_until, Game.stage_sec() + dur)
		return
	if sid == "omen" or sid.begins_with("omen_"):
		if not Events.has_signal(&"omen"):
			_on_omen_pulse()
		return
	if id != &"midboss":
		return
	_mb_handle = int(p.get("handle", -1))
	_mb_limit = maxf(1.0, float(p.get("limit_sec", 90.0)))
	_mb_nobar = bool(p.get("no_bar", false))
	_mb_t0 = Game.stage_sec()
	_mb_name = UiKit.enemy_name(String(p.get("species", "")))
	_mb_name_w = -1.0
	_ev_mb_seen = true


func _on_boss_spawned(handle: int, species: StringName, form: StringName) -> void:
	_boss_handle = handle
	_boss_form = form
	if String(species).begins_with("boss_heukryong"):
		# 흑룡: 바·할 일 줄은 싸움 시작(dragon_entrance 4)까지 미룬다. 진행 바는 다시 나오지 않는다.
		_dr_down = true
		_dr_wait = true
	# 스테이지 1: 보스 이름은 데이터(흑룡) — 자리 보스(M4 전 역려)의 '역려 (疫癘)' 같은 내부 이름을 쓰지 않는다
	_boss_name = _boss_name_s1 if (_lean and not Game.tutorial_mode and _boss_name_s1 != "") else UiKit.enemy_name(String(species))
	if _bb_t0 < 0.0:
		_bb_t0 = Time.get_ticks_msec() / 1000.0
		_bb_trail = 1.0
	if _bb_name == "":
		_bb_name = _boss_name
	_bb_ver += 1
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
	if _pf_on:
		_perf_tick()
	if _dr_open_at >= 0.0 and Game.time_sec() >= _dr_open_at:
		_dr_open_bar()
	if _s1:
		_st_poll(delta)
	# 시계(1Hz 문자열)
	var ts: int = int(Game.stage_sec())
	if ts != _clock_last:
		_clock_last = ts
		_clock_s = "연습" if Game.tutorial_mode else K.fmt_time(float(ts))
		if _s1 and _mb_handle >= 0:
			var ml: int = maxi(0, int(ceilf(_mb_limit - (Game.stage_sec() - _mb_t0))))
			if ml != _mb_left_sec:
				_mb_left_sec = ml
				_mb_left_s = "%d:%02d" % [ml / 60, ml % 60]
	if _ev_mb_go:
		_ev_mb_go = false
		var bk0: String = "box_evo" if box_evolves(2) else "box_first"
		_msg("box_mb", String(UiCopy.GOAL_SLOT[bk0][0]), String(UiCopy.GOAL_SLOT[bk0][1]), 4, "상")
	if _s1:
		# 흰 용이 오르는 동안(처치 → 결과) HUD 를 걷는다: 머리가 시계·무구 칸 밑으로 지나간다
		var ha: float = 0.0 if _dr_dead else 1.0
		if _hud_a != ha:
			_hud_a = move_toward(_hud_a, ha, delta / 0.5)
			modulate.a = _hud_a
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
	_n_show = lerpf(_n_show, 0.5, minf(1.0, delta * 3.0))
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
	if _lane_t > 0.0:
		_lane_t -= delta
		if _lane_t <= 0.0 and not _lane_queue.is_empty():
			_lane_text = _lane_queue[0]
			_lane_gold = _lane_qgold[0] != 0
			_lane_t = _lane_qdur[0]
			_lane_queue.remove_at(0)
			_lane_qgold.remove_at(0)
			_lane_qdur.remove_at(0)
			_lane_ver += 1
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
		if _s1:
			_evo_step(wm)
		if _lean:
			_poll_passives(wm)
	# 처치 수(바뀔 때만 문자열) · 보스 바 자취
	var kn: int = Game.kills_toechi
	if kn != _kills_last:
		_kills_last = kn
		var ks: String = _short_num(kn)
		if ks != _kills_s:
			_kills_s = ks
			_kills_w = -1.0
			_kills_ver += 1
	if _boss_bar_on():
		var bk: float = _boss_ratio()
		if bk >= 0.0:
			_bb_ratio = bk
			_bb_trail = bk if bk > _bb_trail else move_toward(_bb_trail, bk, delta * 0.35)
	if _dr_down and not _dr_dead and not _settle:
		_fight_mark(false)
	var now: float = Game.time_sec()
	# 연속 수는 Juice 가 정본(0 = 풀어 줌 haewon_streak, 1 = 처치 kill_streak) — 2초 무처치·무당 피격에 끊긴다
	for k1 in 2:
		var jn: int = Juice.haewon_streak if k1 == 0 else Juice.kill_streak
		if jn == _streak[k1]:
			continue
		if jn <= 0:
			_streak[k1] = 0
			_streak_stage[k1] = 0
			_streak_last[k1] = -10.0
		else:
			_streak[k1] = jn
			if jn >= 5:
				_streak_s[k1] = CHIP_PRE[k1] + str(jn)
				_streak_n[k1] = jn
				_streak_ver[k1] += 1
	for k in 2:
		var live: bool = _streak[k] >= 5 and now - _streak_last[k] <= 2.0
		_streak_vis[k] = 1.0 if live else maxf(0.0, _streak_vis[k] - delta * 2.0)
	# 공수 레인(y64, 가운데 구역): 예고 띠·막 카드·가운데 슬롯 prio 2 이상(띠·카드·레벨업·보스)이 떠 있으면 그리지 않는다.
	# 그릴 때는 가운데 슬롯 prio 1 을 쥔다 — 붓 추임새·고리 글(prio 0)이 같은 때 겹치지 않게(가운데 글 1개, 재설계 M1).
	var pr: Node = _presenter()
	_pres_band = pr != null and bool(pr.call(&"banner_on"))
	_pres_up = pr != null and (_pres_band or bool(pr.call(&"card_on")))
	_lane_vis = _lane_t > 0.0 and _lane_text != "" and not _pres_up and not Juice.center_busy(2)
	if _lane_vis and Juice.has_method(&"claim_center"):
		_lane_vis = bool(Juice.call(&"claim_center", &"hud_lane", 1, _lane_t))
	elif not _lane_vis and Juice.has_method(&"release_center"):
		Juice.call(&"release_center", &"hud_lane")
	# 가장자리 알림(위 글이 있으면 기다림) — 레인 판정 뒤
	_edge_step(delta)
	_update_proximity(delta)
	if _debug_on:
		_debug_tick += 1
		if _debug_tick % 15 == 0:
			var em: EnemyManager = Game.enemies as EnemyManager
			var run: Node = Game.run_root
			_debug_s = "fps %d  n %d  tick %.2fms  x%d%s" % [Engine.get_frames_per_second(), em.active_count if em != null else 0,
				float(run.get("tick_ms_avg")) if run != null else 0.0, Game.sim_speed, "  inv" if Game.debug_invuln else ""]
			_debug_ver += 1
	if _s1:
		_s1_prep()
		_redraw_s1()
	else:
		for b: Control in _blocks:
			b.queue_redraw()
	if Game.autotest:
		_overlap_check()


## 목표 줄(design/19 §1.3 — UiCopy.GOAL, 위에서부터 먼저 맞는 것 하나). 0.25초마다, 바뀔 때만 문자열을 만든다.
## 시련·보스·중간보스·정산 중에도 이 자리에 그 한 줄을 쓴다(목표 공백 0). 연습 굿판은 그리지 않는다.
func _update_goal() -> void:
	if Game.tutorial_mode:
		_goal_s = ""
		return
	var t: float = Game.stage_sec()
	_update_next(t)
	var pick: Array = _pick_goal_s1(t) if _lean else _pick_goal(t)
	var id: String = String(pick[0])
	var txt: String = String(pick[1])
	var icon: int = int(pick[2])
	if _s1:
		_goal_to_slot(id, txt, t)
	if txt == _goal_s:
		_goal_id = id
		_goal_yield = GOAL_YIELD.has(id)
		return
	var first: bool = not _goal_any
	_goal_any = true
	_goal_ver += 1
	_goal_w = -1.0
	_goal_yield = GOAL_YIELD.has(id)
	if txt == "":
		# 스테이지 1: 할 일이 없으면 목표 줄을 비우고 그 자리에 '다음 · …' 줄(깜박·소리 없음)
		_goal_id = ""
		_goal_s = ""
		_goal_icon = 0
		if Game.autotest:
			print("[ui] goal t=%.1f id=-" % t)
		return
	# 시험 안 문장끼리(싸움 ↔ 모심)·같은 id 의 숫자 변화는 깜박·소리 없이 바꾼다
	var quiet: bool = id == _goal_id or (id.begins_with("trial_") and _goal_id.begins_with("trial_") and id != "trial_soon" and _goal_id != "trial_soon")
	_goal_id = id
	_goal_s = txt
	_goal_icon = icon
	if not first and not quiet and not _s1:
		_goal_flash = 0.3
		Audio.play_sfx(&"sfx_ui_card_hover", &"UI", -8.0)
	if Game.autotest:
		print("[ui] goal t=%.1f id=%s txt=%s" % [t, id, txt])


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
	# 옛 보스(역려, --boss-id 시험 판만): 한형 = 흰 매듭(남은 구간), 살형 = 베기. 스테이지 1 흑룡은 dragon 줄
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
		return ["boss_sal", String(G["boss_sal"]) % UiCopy.eul(_boss_name), 4]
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
	# 1b) 판 목표 둘째 줄(흑룡 풀이) · 신당의 힘 · 이번 판 목표(분할 E 가 줄을 주면)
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
	# 9) 시간대 기본 — 시각은 데이터 기준(스테이지 1 = 10:00 흑룡: 보스 −20초·−45초 · 5:00 강철이)
	if t >= _boss_time - 20.0:
		return ["boss_soon", String(G["boss_soon"]) % UiCopy.iga(_boss_name_s1), 1]
	if t >= _boss_time - 45.0:
		return ["gongmul", String(G["gongmul"]), 5]
	# 합일 줄은 합일이 있는 판에서만(스테이지 게이트로 꺼지면 아래 '버티세요 · 끝 시각' 으로)
	var hap_t: float = _hapil_t if _hapil_t > 0.0 else _boss_time * 0.9
	if t >= hap_t and _hapil_on:
		return ["hapil", String(G["hapil"]), 3] if _possessed_n() > 0 else ["hapil_solo", String(G["hapil_solo"]), 0]
	if t >= hap_t - 360.0 and _hapil_on:
		return ["to_hapil", String(G["to_hapil"]), 3] if _possessed_n() > 0 else ["to_hapil_solo", String(G["to_hapil_solo"]), 0]
	var mb_t: float = Data.num("waves_stage1", "midboss.time_sec", _boss_time * 0.5)
	if t >= mb_t * 0.6 and t < mb_t:
		return ["elite", String(G["elite"]), 4]
	if t < 180.0:
		if not _has_white:
			# 첫 판 수업 '걷기'가 같은 말(무기는 저절로 싸워요)을 이미 했으면 목표 줄은 비운다
			return ["", "", 0] if _lesson_covers(&"move") else ["walk", String(G["walk"]), 0]
		return ["grow", String(G["grow"]), 0]
	if next_tr > 0.0:
		return ["next_trial", String(G["next_trial"]) % K.fmt_time(next_tr), 0]
	return ["last_stand", String(G["last_stand"]) % bt, 0]


## 스테이지 1(정리 모드, 재설계 M3 J) 목표 줄: '지금 할 일'은 쓸모 있을 때만 — 처음 몇 초·위험·정산·보스·강철이·포위·첫 상자.
## 빈 문장이면 그 자리에 '다음 · 사건 0:24' 줄이 나온다(위 글은 시계 + 한 줄).
## 이번 판 첫 판 수업이 이 일을 말하는가(guide._lesson_covers 와 같은 물음).
func _lesson_covers(id: StringName) -> bool:
	var rr: Node = Game.run_root
	var ls: Object = rr.get(&"lessons") as Object if rr != null else null
	return ls != null and bool(ls.call(&"covers", id))


func _pick_goal_s1(t: float) -> Array:
	var G: Dictionary = UiCopy.GOAL
	var hp_k: float = Game.hp / maxf(Game.hp_max, 1.0)
	if t < 4.0:
		return ["goal", String(G["goal"]) % K.fmt_time(_boss_time), 1]
	if _st_live:
		_danger_t0 = -1.0
		return ["", "", 0]     # 신령의 시험(재설계 M6): 무리·상자 이야기를 멈춘다 — 할 일·체력 경고는 시험 글(deities/trial_hud.gd)이 말한다
	if _dr_dead:
		return ["", "", 0]     # m4_it1: 처치 연출 중 "위험! 무리에서 빠져나가세요"(체력 30% 아래)가 위쪽에 떴다 — 이제 위협이 없다
	var low: bool = Game.hp_max > 0.0 and hp_k < (0.4 if (_goal_id == "danger" or _goal_id == "danger_long") else 0.3)
	if low:
		if _danger_t0 < 0.0:
			_danger_t0 = t
		# 흑룡이 내려온 뒤(재설계 M4 반복 2 C): 위협은 잡귀 무리가 아니라 자홍 예고·용 몸 — 무리 말 대신 용 말(id 는 그대로 = 이력·급한 줄)
		var dr: bool = _dr_down and not _settle
		if t - _danger_t0 > 20.0:
			return ["danger_long", _dr_danger_long if dr else String(G["danger_long"]), 2]
		return ["danger", _dr_danger if dr else String(G["danger"]), 2]
	_danger_t0 = -1.0
	if _settle:
		return ["settle", String(G["settle"]), 1]
	var bn: String = _bb_name if _bb_name != "" else _boss_name_s1
	if _boss_bar_on():
		var em: EnemyManager = Game.enemies as EnemyManager
		var gp: Vector3 = em.boss_gopuri() if (not _bb_ext and em != null and em.has_method(&"boss_gopuri")) else Vector3(-1.0, 0.0, 0.0)
		if gp.x >= 0.0:
			var left: int = int(gp.z)
			if left > 0 and left <= 7:
				return ["boss_han", String(G["boss_han_n"]) % [7 - left, 7], 5]
			return ["boss_han", String(G["boss_han"]), 5]
		return ["boss_sal", String(G["boss_sal"]) % UiCopy.eul(bn), 4]
	if _mb_handle >= 0:
		return ["midboss", String(G["midboss_s1"]) % UiCopy.eul(_mb_name), 2]
	if t < _ring_until:
		return ["ring_out", String(G["ring_out"]), 2]
	if t < 7.0:
		return ["goal2", String(G["goal2"]), 1]
	if t < 10.0 and _bonus_s != "":
		return ["bonus", String(G["bonus"]) % _bonus_s, 3]
	if t < 13.0 and _next_goal_s != "":
		return ["next_goal", String(G["next_goal"]) % _next_goal_s, 3]
	if t < _box_goal_until:
		# 정예 상자(sub 0)가 지금 진화를 주는지 상자 규칙으로 보고 말한다(3:19 '진화해요' 거짓 약속)
		return ["box_evo", String(G["box_evo"]), 4] if (_goal_id == "box_evo" or (_goal_id != "box_first" and box_evolves(0))) else ["box_first", String(G["box_first"]), 4]
	if t < _goal_intro_sec and not _lesson_covers(&"move"):
		return ["walk", String(G["walk"]), 0]
	return ["", "", 0]


## '다음 · 강한 귀신 0:24'(0.25초마다). 문자열은 표지·남은 초·임박이 바뀔 때만 만든다.
func _update_next(t: float) -> void:
	if _tl == null:
		_next_s = ""
		return
	var i: int = _tl.next_index(t)
	if i < 0 or not _tl_on():
		if _next_s != "":
			_next_ver += 1
		_next_i = -1
		_next_s = ""
		return
	var left: float = _tl.time_at(i) - t
	var ls: int = maxi(0, int(ceilf(left)))
	var dragon: bool = _tl.kind_at(i) == HudTL.K_DRAGON
	var thr: bool = (_tl.is_threat(i) and left <= _pulse_sec) or (dragon and t >= _dragon_from)
	if i == _next_i and ls == _next_sec and thr == _next_threat and _next_s != "":
		return
	_next_i = i
	_next_sec = ls
	_next_threat = thr
	_next_s = UiCopy.NEXT_FMT % [_tl.label_of(i), "%d:%02d" % [ls / 60, ls % 60] if left > 0.0 else String(UiCopy.GOAL["next_soon"])]
	_next_w = -1.0
	_next_ver += 1
	if Game.autotest and _tl.kind_at(i) == HudTL.K_TRIAL and (ls % 10 == 0 or left <= 0.0):
		print("[trialhud] next t=%.1f stage=%.1f '%s'" % [Game.time_sec(), t, _next_s])


## 아이템(패시브) 칸: 이름 첫 글자 + 레벨(1초마다, 바뀔 때만 다시 만든다).
func _poll_passives(wm: WeaponManager) -> void:
	if wm == null:
		return
	var n: int = mini(wm.passive_order.size(), 6)
	var changed: bool = n != _psv_glyph.size()
	if not changed:
		for i in n:
			if wm.passive_level(wm.passive_order[i]) != _psv_lv[i]:
				changed = true
				break
	if not changed:
		return
	_psv_ver += 1
	_psv_glyph.resize(n)
	_psv_lv.resize(n)
	_psv_max = int(Data.get_value("passives", "_meta.rules.max_level", 5))
	for i in n:
		var pid: StringName = wm.passive_order[i]
		var nm: String = String(Data.passive(String(pid)).get("name_ko", String(pid).trim_prefix("psv_")))
		_psv_glyph[i] = nm.left(1)
		_psv_lv[i] = wm.passive_level(pid)


## 보스 남은 체력 비율(set_boss_bar 값 → boss_spawned 핸들의 han). 없으면 -1.
func _boss_ratio() -> float:
	if _bb_ext:
		return _bb_ratio
	var em: EnemyManager = Game.enemies as EnemyManager
	if em == null or _boss_handle < 0:
		return -1.0
	var s: int = em.slot_of(_boss_handle)
	if s < 0 or not em.is_alive(s):
		_boss_handle = -1
		return -1.0
	return clampf(em.han[s] / maxf(em.han_max[s], 1.0), 0.0, 1.0)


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
		if _lean:
			# 스테이지 1 배치(재설계 M3 J): 경험치 3px · 왼쪽 무구·아이템 · 가운데 시계~한 줄 · 오른쪽 Lv·처치
			if i == 0:
				rr = Rect2(0, 0, w, 4)
			elif i == 1:
				rr = Rect2(0, 5, 125, 42)
			elif i == 2:
				rr = Rect2(cx - 160, 4, 320, top_bottom() - 4.0)
			elif i == 3:
				rr = Rect2(w - 70, 5, 70, 28)
		elif i == 1:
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
	_blocks[B_ANIM].modulate.a = _alpha[B_TC]
	_blocks[B_BAR].modulate.a = _alpha[B_TC]
	_blocks[B_BEAT].modulate.a = _alpha[B_TC]
	_blocks[B_TLFX].modulate.a = _alpha[B_TL]


func _unhandled_input(event: InputEvent) -> void:
	if OS.is_debug_build() and event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo \
			and (event as InputEventKey).physical_keycode == KEY_F10:
		_debug_on = not _debug_on
		_debug_s = ""


# ─── 그리기 ─────────────────────────────────────────────────────────────

func _draw_block(ci: Control, which: int) -> void:
	_drawing = which
	# 이 블록이 지난번에 남긴 측정 사각형은 지운다(이번 그림에 없으면 남지 않게)
	for key: String in _vr_keys[which]:
		vis_rects.erase(key)
	_vr_keys[which].clear()
	if not _s1:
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
		_drawing = -1
		return
	match which:
		B_XP:
			_draw_xp_s1(ci)
		B_TL:
			_draw_tl_s1(ci)
		B_TC:
			_draw_tc_s1(ci)
		B_TR:
			_draw_tr_s1(ci)
		B_MISC:
			_draw_misc_s1(ci)
		B_ANIM:
			_draw_anim_s1(ci)
		B_TLFX:
			_draw_tlfx_s1(ci)
		B_CHIP:
			if _streak_vis[0] > 0.0 or _streak_vis[1] > 0.0:
				_draw_streak_edge(ci, size.x, size.y)
		B_BAR:
			_draw_bar_s1(ci)
		B_BEAT:
			_draw_beat_s1(ci)
	_drawing = -1


## 가시성 측정 사각형 기록(블록별 키 목록 — 다시 안 그린 프레임엔 _redraw_s1 이 프레임 번호만 새로 한다).
func _vr(key: String, r: Rect2) -> void:
	vis_rects[key] = [r, Engine.get_process_frames()]
	if _drawing >= 0:
		_vr_keys[_drawing].append(key)


## 먹 외곽 1px 글(같은 글꼴로 네 방향 + 오른쪽 아래 그림자 → 채움). 받침 없는 바닥에서도 밝은 효과 위에서 읽힌다.
## align 0 왼쪽 · 1 가운데 · 2 오른쪽(pos.x 기준). 폭을 돌려준다.
func _ink_text(ci: CanvasItem, f: Font, fs: int, pos: Vector2, s: String, col: Color, align: int = 0, w: float = -1.0) -> float:
	if w < 0.0:
		w = f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var x: float = pos.x
	if align == 1:
		x = roundf(pos.x - w * 0.5)
	elif align == 2:
		x = pos.x - w
	var p: Vector2 = Vector2(x, pos.y)
	var oc: Color = Color(UiKit.MEOK, col.a)
	for o: Vector2 in OL4:
		ci.draw_string(f, p + o, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, oc)
	ci.draw_string(f, p + Vector2(1, 1), s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, oc)
	ci.draw_string(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
	return w


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_dirty_all = true


# ─── 스테이지 1: 바뀐 블록만 다시 그리기(재설계 M3 H) ─────────────────────

## 이번 프레임 공용 값(서명과 그리기가 같이 쓴다): 다음 표지·맥박·용 머리·글 폭.
func _s1_prep() -> void:
	var t: float = Game.stage_sec()
	var now: float = Time.get_ticks_msec() / 1000.0
	if UiKit.text_large != _last_large:
		_last_large = UiKit.text_large
		_dirty_all = true
		_goal_w = -1.0
		_next_w = -1.0
	if _clock_s != _clock_cs:
		_clock_cs = _clock_s
		_clock_w = _f_bold.get_string_size(_clock_s, HORIZONTAL_ALIGNMENT_LEFT, -1, CLOCK_SZ).x
	if _lv_w < 0.0:
		_lv_w = _f_bold.get_string_size(_lv_s, HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.SZ_BODY).x
	if _kills_w < 0.0:
		_kills_w = _f_small.get_string_size(_kills_s, HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.SZ_SMALL).x
	_tl_nx = -1
	_tl_hot = false
	_dragon_hot = false
	if _tl_on():
		_tl_nx = _tl.next_index(t)
		# 표지 시각이 지나면 0.25초 갱신을 기다리지 않고 바로 다음 표지로(재설계 M4 P1 — '… 0:00' 이 같은 사건 띠에 가려 비던 프레임)
		if _tl_nx != _next_i and _next_i >= 0:
			_update_next(t)
		_tl_hot = _tl_nx >= 0 and _tl.time_at(_tl_nx) - t <= _pulse_sec
		_dragon_hot = t >= _dragon_from or now < _dragon_hot_until or _director_phase() >= 1
	# 위 가운데 줄(재설계 M4 P1): '다음' 줄은 보스 바가 없으면 늘(같은 사건 예고 띠가 떠 있을 때만 비킨다), 할 일 줄은 그 아래
	var want: bool = _tl_on() and _next_i >= 0 and _next_s != ""
	var dup: bool = want and _next_dup()
	var quiet: bool = want and URGENT_GOALS.has(_goal_id) and _tl.time_at(_next_i) - t > _pulse_sec
	_nv = want and not dup and not quiet
	_gv = _goal_s != "" and not (_pres_up and _goal_yield)
	if _s1:
		# 글 칸 판: '다음' 줄은 늘 보인다(강철이가 있는 동안만 그 자리에 강철이 바). 할 일 줄은 없다 — 글 칸이 말한다.
		dup = false
		quiet = false
		_nv = want and not _mb_bar_vis() and not _st_live
		_gv = false
	if Game.autotest and want:
		stat_next_want += 1
		if _nv:
			stat_next_shown += 1
		if dup:
			stat_next_dup += 1
		if quiet:
			stat_next_quiet += 1


## 지금 떠 있는 waves 예고 띠가 '다음' 줄과 같은 사건을 알리는가(그 사건 시각 ±NEXT_DUP_SEC 에 터지는 wave_warn).
func _next_dup() -> bool:
	if not _pres_band:
		return false
	var nt: float = _tl.time_at(_next_i)
	for f: float in _warn_fire:
		if absf(f - nt) <= NEXT_DUP_SEC:
			return true
	return false


## 블록마다 서명을 만들어 바뀐 블록만 queue_redraw. 안 바뀐 블록은 지난 그림을 그대로 쓴다(엔진이 명령 목록을 들고 있다).
func _redraw_s1() -> void:
	if _hud_a <= 0.0:
		return
	var t: float = Game.stage_sec()
	var now: float = Time.get_ticks_msec() / 1000.0
	var fr: int = Engine.get_process_frames()
	for i in N_BLOCKS:
		var sg: int = _sig_block(i, t, now)
		if _dirty_all or sg != _sig[i]:
			_sig[i] = sg
			_blocks[i].queue_redraw()
		elif Game.autotest:
			for key: String in _vr_keys[i]:
				var e: Variant = vis_rects.get(key)
				if e is Array:
					(e as Array)[1] = fr
	_dirty_all = false


## 블록 서명(보이는 값만, 정수 섞기). 맥박·깜박임은 단계로 끊어 애니메이션 틱에만 바뀐다.
func _sig_block(i: int, t: float, now: float) -> int:
	var h: int = i + 1
	match i:
		B_XP:
			h = h * 1024 + int(roundf(size.x * clampf(_xp_show, 0.0, 1.0)))
			h = h * 2 + (1 if (_xp_show >= 0.9 and fposmod(now, 1.0) < 0.5) else 0)
			h = h * 64 + (int((_lv_pop - 0.2) * 40.0) + 1 if _lv_pop > 0.2 else 0)
		B_TL:
			h = h * 31 + _psv_ver
			h = (h * 31 + PlayerHit.hearts() * 64 + PlayerHit.hearts_max() * 4 + (2 if _hp_hit > 0.0 else 0)
				+ (1 if (PlayerHit.hearts() <= 1 and fposmod(now, 0.8) < 0.4) else 0)) & SIG_M
			var wm: WeaponManager = Game.weapons as WeaponManager
			var n: int = wm.slot_count() if wm != null else 0
			for k in 6:
				var w: WeaponBase = wm.weapon_at(k) if k < n else null
				_slot_has[k] = 0 if w == null else 1
				if w != null:
					h = (h * 31 + (w.get_instance_id() & 0xFFFFFF) * 16 + w.level) & SIG_M
					h = (h * 31 + (hash(w.id) & 0xFFFFFF)) & SIG_M
				else:
					h = (h * 31) & SIG_M
		B_TLFX:
			for k in 6:
				if _slot_has[k] == 0:
					h = (h * 7) & SIG_M
					continue
				var fl: int = 1 if (_slot_flash[k] > 0.0 and fposmod(_slot_flash[k], 0.2) > 0.1) else 0
				var nw: int = int(ceilf(_slot_new[k] * 8.0))
				var ev: int = int(_beat_k * 6.0) + 1 if (_slot_evo[k] != 0 and _beat_k > 0.3) else 0
				h = (h * 1031 + fl + nw * 2 + ev * 32 + (512 if _slot_evo[k] != 0 else 0)) & SIG_M
			h = (h * 4096 + _ev_ver) & SIG_M
			h = h * 2 + (1 if _st_hold else 0)
		B_TR:
			h = h * 4096 + _lv_ver
			h = (h * 4096 + _kills_ver) & SIG_M
			h = h * 4 + (1 if _lv_pop > 0.0 else 0) + (2 if _lv_pop > 0.25 else 0)
			if _with_s != "" and not _with_wait:
				h = (h * 64 + _with_ver) & SIG_M
				h = h * 16 + int(ceilf(_with_pop * 8.0))
		B_BAR:
			if _boss_bar_on():
				var e: float = clampf((now - _bb_t0) / 0.6, 0.0, 1.0) if _bb_t0 >= 0.0 else 1.0
				h = (h * 32 + int(e * 30.0)) & SIG_M
				h = (h * 1024 + int(roundf(BOSS_BAR_W * clampf(_bb_ratio, 0.0, 1.0)))) & SIG_M
				h = (h * 1024 + int(roundf(BOSS_BAR_W * clampf(_bb_trail, 0.0, 1.0)))) & SIG_M
				h = (h * 31 + _bb_ver) & SIG_M
			elif _tl_on():
				h = (h * 1024 + int(roundf(_bar_w * clampf(t / maxf(_boss_time, 1.0), 0.0, 1.0)))) & SIG_M
				h = (h * 64 + _tl_nx + 1) & SIG_M
				h = h * 2 + (1 if _tl_hot else 0)
		B_BEAT:
			if _st_hold:
				return h
			h = h * 16 + int((0.25 + 0.75 * _beat_k) * 8.0)
			h = h * 2 + (1 if _beat_down else 0)
			h = (h * 512 + int(_clock_w)) & SIG_M
		B_TC:
			h = h * 8192 + _clock_last * 2 + (1 if _st_hold else 0)
			var boss: bool = _boss_bar_on()
			var cs: int = 0
			if _mb_handle >= 0 and not boss and _mb_limit - (t - _mb_t0) <= 15.0:
				cs = 1 if fposmod(t, 0.5) < 0.3 else 2
			h = h * 4 + cs
			h = (h * 4 + (1 if _nv else 0) + (2 if _gv else 0)) & SIG_M
			if _gv:
				h = (h * 4096 + _goal_ver) & SIG_M
				h = h * 2 + (1 if (_goal_flash > 0.0 and fposmod(_goal_flash, 0.1) > 0.05) else 0)
			if _nv:
				h = (h * 4096 + _next_ver) & SIG_M
			if _mb_handle >= 0 and not boss:
				var em: EnemyManager = Game.enemies as EnemyManager
				var s: int = em.slot_of(_mb_handle) if em != null else -1
				if s >= 0 and em.is_alive(s):
					h = (h * 256 + int(160.0 * clampf(em.han[s] / maxf(em.han_max[s], 1.0), 0.0, 1.0))) & SIG_M
					h = (h * 256 + int(roundf(160.0 * clampf(1.0 - (t - _mb_t0) / _mb_limit, 0.0, 1.0)))) & SIG_M
		B_ANIM:
			if _tl_on():
				h = (h * 64 + _tl_nx + 1) & SIG_M
				if _tl_hot:
					h = (h * 8 + int(fposmod(now * 2.5, 1.0) * 6.0) + 1) & SIG_M
				h = (h * 1024 + int(roundf(_bar_w * clampf(t / maxf(_boss_time, 1.0), 0.0, 1.0)))) & SIG_M
				if _dragon_hot:
					h = (h * 16 + int(fposmod(now * 1.6, 1.0) * 10.0) + 1) & SIG_M
			if _mb_pullil():
				h = (h * 8 + int(_beat_k * 4.0) + 1) & SIG_M
				h = (h * 128 + int(_rows_bottom())) & SIG_M
		B_MISC:
			if _lane_vis:
				h = (h * 4096 + _lane_ver) & SIG_M
				h = h * 16 + int(clampf(_lane_t / 0.3, 0.0, 1.0) * 8.0)
				h = (h * 256 + int(_lane_y())) & SIG_M
			if _edge_vis:
				h = (h * 4096 + _edge_ver) & SIG_M
				h = (h * 16 + int(_edge_alpha() * 8.0) + 1) & SIG_M
			if _slam_t > 0.0:
				h = (h * 64 + int(_slam_t * 30.0)) & SIG_M
			if _debug_on:
				h = (h * 4096 + _debug_ver + 1) & SIG_M
		B_CHIP:
			for k in 2:
				if _streak_vis[k] > 0.0 and not _st_live:
					h = (h * 4 + k + 1) & SIG_M
					h = (h * 65536 + _streak_ver[k]) & SIG_M
					h = (h * 16 + int(_streak_vis[k] * 10.0)) & SIG_M
					h = (h * 2 + (1 if _streak_hot[k] > 0.0 else 0)) & SIG_M
	return h & SIG_M


## 위 가운데 줄(재설계 M4 P1 — M3 H 의 '한 줄 자리'를 둘로): '다음 · …' 줄(_nv)은 진행 바 묶음의 일부라 위 글 하나 규칙과 따로
## 늘 보이고, 할 일 줄(_gv)은 그 아래. waves 글이 떠 있으면 같은 사건을 말하는 할 일 줄(GOAL_YIELD)은 비킨다(M3 H 그대로).
## 공수 레인은 줄들 아래(레인과 waves 글은 같이 뜨지 않는다 — _lane_vis 가 _pres_up 이면 꺼짐).
func _lane_y() -> float:
	if not _nv and not _gv:
		return ROW_Y
	return _rows_bottom() + 2.0


## 강철이가 풀릴 기색(흰 테 맥박을 ANIM 블록이 그린다).
func _mb_pullil() -> bool:
	if _mb_handle < 0 or _mb_nobar or _boss_bar_on():
		return false
	var em: EnemyManager = Game.enemies as EnemyManager
	if em == null:
		return false
	var s: int = em.slot_of(_mb_handle)
	return s >= 0 and em.is_alive(s) and (em.flags[s] & EnemyManager.F_PULLIL) != 0


## 연속 칩: 둘 다 이어지면 주색 테(10·25·50·100)인 쪽, 아니면 수가 큰 쪽.
func _chip_k() -> int:
	var k: int = 0 if _streak_vis[0] > 0.0 else 1
	if _streak_vis[0] > 0.0 and _streak_vis[1] > 0.0:
		var hot0: bool = _streak_hot[0] > 0.0
		var hot1: bool = _streak_hot[1] > 0.0
		if hot0 != hot1:
			k = 0 if hot0 else 1
		else:
			k = 0 if _streak[0] >= _streak[1] else 1
	return k


## 가장자리 알림 투명도(나타남 0.12초 · 사라짐 0.3초).
func _edge_alpha() -> float:
	return clampf(_edge_t / 0.3, 0.0, 1.0) * clampf(_edge_shown / 0.12, 0.0, 1.0)


## 자동 시험 집계: 위쪽 1/3 에 할 일/다음 줄 말고 글이 둘 이상인 프레임(공수 레인 · 가장자리 알림 · waves 가운데 글).
func _overlap_check() -> void:
	var n: int = (1 if _lane_vis else 0) + (1 if _edge_vis else 0) + (1 if _pres_up else 0)
	if n >= 2:
		stat_overlap_frames += 1
	# 재설계 M4 P1: '다음' 줄이 waves 띠·배너·카드·시계와 겹치는 프레임(0 이어야 한다)
	if _s1 and _nv and _next_rect.size.x > 0.0:
		var hit: bool = Rect2(roundf(size.x * 0.5 - _clock_w * 0.5), CLOCK_Y - 20.0, _clock_w, 24.0).intersects(_next_rect)
		var pr: Node = _presenter()
		var vr: Variant = pr.get("vis_rects") if pr != null else null
		if not hit and _pres_up and vr is Dictionary:
			var fr: int = Engine.get_process_frames()
			for key: String in ["top:wave_band", "center:wave_card", "center:wave_act", "top:wave_slot"]:
				var e: Variant = (vr as Dictionary).get(key)
				if e is Array and fr - int((e as Array)[1]) <= 1 and ((e as Array)[0] as Rect2).intersects(_next_rect):
					hit = true
					break
		if hit:
			stat_next_overlap += 1


func _exit_tree() -> void:
	if Game.autotest:
		print("[hud] msgs edge_shown=%d edge_dropped=%d overlap_frames=%d" % [stat_edge_shown, stat_edge_dropped, stat_overlap_frames])
		print("[hud] next_row want=%d shown=%d dup_hidden=%d quiet_hidden=%d overlap=%d" % [stat_next_want, stat_next_shown, stat_next_dup, stat_next_quiet, stat_next_overlap])


# ─── 스테이지 1 배치(재설계 M3 J · M3 H) ──────────────────────────────

## 경험치 바: 화면 폭 가득 XP_H px(맨 위, 기획 2026-12: 잘 보이게 두껍게) + 먹 1px 아랫선. 다른 블록은 XP_SHIFT 만큼 아래로 민다. 거의 찼으면 금 밝음 깜박, 레벨업 순간 전체 번쩍.
func _draw_xp_s1(ci: Control) -> void:
	var w: float = size.x
	var xh: float = XP_H
	ci.draw_rect(Rect2(0, 0, w, xh + 1.0), UiKit.MEOK)
	ci.draw_rect(Rect2(0, 0, w, xh), UiKit.MEOK_2)
	var fill: Color = UiKit.HWANG
	if _xp_show >= 0.9 and fposmod(Time.get_ticks_msec() / 1000.0, 1.0) < 0.5:
		fill = UiKit.HWANG_HI
	var xw: float = roundf(w * clampf(_xp_show, 0.0, 1.0))
	if xw > 0.0:
		ci.draw_rect(Rect2(0, 0, xw, xh), fill)
		ci.draw_rect(Rect2(0, 0, xw, 1), UiKit.HWANG_HI)
		ci.draw_rect(Rect2(0, xh - 2.0, xw, 2), UiKit.HWANG_DK)
	if _lv_pop > 0.2:
		ci.draw_rect(Rect2(0, 0, w, xh), Color(UiKit.HWANG_HI, (_lv_pop - 0.2) * 4.0))


## 왼쪽 위: 무구 6칸(18px, 아이콘 16) + 아이템 칸(13px, 이름 첫 글자 + 레벨 점). 신통 인장·정기 바는 없다(체력은 발밑).
## 깜박임(레벨업·새 무구·진화 준비)은 B_TLFX 가 위에 덧그린다 — 이 블록은 무구·레벨이 바뀔 때만 다시 그린다.
func _draw_tl_s1(ci: Control) -> void:
	var wm: WeaponManager = Game.weapons as WeaponManager
	for i in 6:
		var r: Rect2 = Rect2(6 + i * 20, 7, 18, 18)
		var w: WeaponBase = wm.weapon_at(i) if wm != null and i < wm.slot_count() else null
		_draw_weapon_slot(ci, r, w, i, false)
	for j in _psv_glyph.size():
		var pr: Rect2 = Rect2(6 + j * 15, 31, 13, 13)
		ci.draw_rect(pr.grow(1.0), UiKit.MEOK)
		ci.draw_rect(pr, Color(UiKit.MEOK_2, 0.92))
		ci.draw_rect(pr, UiKit.HANJI_4, false, 1.0)
		var lv: int = _psv_lv[j]
		for k in _psv_max:
			ci.draw_rect(Rect2(pr.position.x + 2.0 + float(k) * 2.0, pr.end.y + 2.0, 1, 1), UiKit.HWANG if k < lv else UiKit.MEOK_4)
	for j in _psv_glyph.size():
		UiKit.text(ci, _f_small, UiKit.SZ_SMALL, Vector2(6 + j * 15 + 7.0, 41.0), _psv_glyph[j], UiKit.HANJI_2, 1, false)
	# 하트(기획 2026-12): 5칸, 맞으면 1칸. 마지막 한 칸은 깜박인다.
	var hn: int = PlayerHit.hearts()
	var hm: int = PlayerHit.hearts_max()
	var hlow: bool = hn <= 1 and fposmod(Time.get_ticks_msec() / 1000.0, 0.8) < 0.4
	for k in hm:
		_draw_heart(ci, Vector2(6.0 + float(k) * 21.0, 50.0), 2.0,
			(UiKit.JEOK_HI if (hlow or _hp_hit > 0.0) else UiKit.JEOK) if k < hn else UiKit.MEOK_3)


## 픽셀 하트(9×8 × s). 먹 테 + 채움 + 윗빛 한 점.
func _draw_heart(ci: Control, o: Vector2, s: float, col: Color) -> void:
	const ROWS: Array = [[1, 0, 2], [6, 0, 2], [0, 1, 4], [5, 1, 4], [0, 2, 9], [0, 3, 9], [1, 4, 7], [2, 5, 5], [3, 6, 3], [4, 7, 1]]
	for d: Vector2 in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1)]:
		for r: Array in ROWS:
			ci.draw_rect(Rect2(o + d + Vector2(float(r[0]), float(r[1])) * s, Vector2(float(r[2]) * s, s)), UiKit.MEOK)
	for r: Array in ROWS:
		ci.draw_rect(Rect2(o + Vector2(float(r[0]), float(r[1])) * s, Vector2(float(r[2]) * s, s)), col)
	ci.draw_rect(Rect2(o + Vector2(1, 1) * s, Vector2(s, s)), col.lightened(0.45))


## 무구 칸 깜박임(레벨업 금 테 깜박 · 새 무구 금 테 · 진화 준비 박 맥박).
func _draw_tlfx_s1(ci: Control) -> void:
	var wm: WeaponManager = Game.weapons as WeaponManager
	if wm == null:
		return
	for i in 6:
		var w: WeaponBase = wm.weapon_at(i) if i < wm.slot_count() else null
		if w == null:
			continue
		var r: Rect2 = Rect2(6 + i * 20, 7, 18, 18)
		var flash: float = _slot_flash[i]
		if flash > 0.0 and fposmod(flash, 0.2) > 0.1:
			_slot_border(ci, r, w.is_white(), UiKit.HWANG_HI)
		if _slot_evo[i] != 0:
			# 진화 준비: 늘 금 테(1px) + 박마다 한 겹 더
			ci.draw_rect(r.grow(1.0), UiKit.HWANG, false, 1.0)
			if _beat_k > 0.3:
				ci.draw_rect(r.grow(2.0), Color(UiKit.HWANG_HI, _beat_k), false, 1.0)
		if _slot_new[i] > 0.0:
			ci.draw_rect(r.grow(2.0), Color(UiKit.HWANG, _slot_new[i]), false, 1.0)
	if _ev_tag != "" and not _st_hold:
		# 무구 줄 오른쪽 작은 표: "진화 준비" / 어느 상자에서 열리는지(남은 시간). 시험 동안은 걷는다 — 그 자리 바로 아래가 시험 안내판(y 28~)이고 지금은 상자 일이 아니다.
		var er: Rect2 = Rect2(EVO_TAG_X, 5.0, _ev_tag_w + 8.0, 23.0)
		ci.draw_rect(er, Color(UiKit.MEOK, INK_A))
		ci.draw_rect(Rect2(er.position, Vector2(1.0, er.size.y)), UiKit.HWANG)
		_ink_text(ci, _f_small, UiKit.SZ_SMALL, Vector2(er.position.x + 5.0, 15.0), UiCopy.EVO_TAG, UiKit.HWANG_HI)
		_ink_text(ci, _f_small, UiKit.SZ_SMALL, Vector2(er.position.x + 5.0, 26.0), _ev_tag, UiKit.HANJI)


## 오른쪽 위: 먹 받침 + Lv(굵게 12) · 처치 수(작게 10, ◆) — 둘 다 먹 외곽 1px.
func _draw_tr_s1(ci: Control) -> void:
	var w: float = size.x
	var lv_col: Color = UiKit.HWANG_HI if _lv_pop > 0.0 else UiKit.HANJI_UI
	var ly: float = 17.0 - (2.0 if _lv_pop > 0.25 else 0.0)
	var bw: float = roundf(maxf(_lv_w, _kills_w + 8.0) + 9.0)
	var plate: Rect2 = Rect2(w - 3.0 - bw, 4, bw, 30)
	ci.draw_rect(plate, Color(UiKit.MEOK, INK_A))
	UiKit.draw_kind_mark(ci, Vector2(roundf(w - 6.0 - _kills_w - 6.0), 26.0), 2.0, false)
	_ink_text(ci, _f_bold, UiKit.SZ_BODY, Vector2(w - 6.0, ly), _lv_s, lv_col, 2, _lv_w)
	_ink_text(ci, _f_small, UiKit.SZ_SMALL, Vector2(w - 6.0, 30.0), _kills_s, UiKit.HANJI, 2, _kills_w)
	if _with_s != "" and not _with_wait:
		_draw_with(ci, w)


## '산신과 함께': Lv 판 바로 아래. 얻은 직후 금 테가 몇 번 깜박인다.
func _draw_with(ci: Control, w: float) -> void:
	var fs: int = UiKit.sz(&"small")
	var f: Font = UiKit.font_sz(fs)
	if fs != _with_fs:
		_with_fs = fs
		_with_w = f.get_string_size(_with_s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var bw: float = roundf(_with_w + 20.0)
	var r: Rect2 = Rect2(w - 3.0 - bw, 37.0, bw, float(fs) + 4.0)
	ci.draw_rect(r, Color(UiKit.MEOK, INK_A))
	ci.draw_rect(Rect2(r.end.x - 1.0, r.position.y, 1.0, r.size.y), _with_col)
	if _with_pop > 0.0 and fposmod(_with_pop, 0.4) > 0.16:
		ci.draw_rect(r.grow(1.0), UiKit.HWANG_HI, false, 1.0)
	UiKit.draw_kind_mark(ci, Vector2(r.position.x + 7.0, roundf(r.get_center().y)), 2.5, _with_gaho)
	_ink_text(ci, f, fs, Vector2(r.position.x + 14.0, r.end.y - 3.0), _with_s, _with_col, 0, _with_w)


## 가운데 위(초마다 바뀌는 부분): 큰 시계 → '다음 · …' 줄 → 할 일 줄 → (강철이 중) 작은 체력 바. 진행 바·보스 바는 B_BAR.
## 그리기 순서: 도형 전부 → 글 전부(같은 종류끼리 이어 그려 묶음이 덜 끊기게).
func _draw_tc_s1(ci: Control) -> void:
	var cx: float = roundf(size.x * 0.5)
	var t: float = Game.stage_sec()
	var boss: bool = _boss_bar_on()
	var gy: float = _goal_row_y()
	# ── 도형(고정 칸 순서 — 시계 → 진행 바 · '다음' 줄 → 강철이 바(이름표) → 할 일 줄 하나, 재설계 M4 반복 2 C)
	if _nv:
		_draw_next(ci, cx, 0)
	if _gv:
		_draw_goal(ci, cx, gy, 0)
	if _mb_handle >= 0 and not boss:
		_draw_midboss_s1(ci, cx)
	# ── 글
	var col: Color = UiKit.HANJI_UI
	if _mb_handle >= 0 and not boss:
		if _mb_limit - (t - _mb_t0) <= 15.0:
			col = UiKit.HWANG_HI if fposmod(t, 0.5) < 0.3 else UiKit.HWANG
	var x0: float = roundf(cx - _clock_w * 0.5)
	if _st_hold:
		# 시험 동안 굿판 시계는 선다: 흐린 숫자 + '멈춤'(고장이 아니라 쉬는 것으로 읽히게)
		col = UiKit.HANJI_4
		var hs: int = UiKit.sz(&"small")
		_ink_text(ci, UiKit.font_sz(hs), hs, Vector2(x0 + _clock_w + 6.0, CLOCK_Y - 2.0), CLOCK_HOLD_S, UiKit.HANJI_3)
	ci.draw_string_outline(_f_bold, Vector2(x0, CLOCK_Y), _clock_s, HORIZONTAL_ALIGNMENT_LEFT, -1, CLOCK_SZ, 4, UiKit.MEOK)
	ci.draw_string(_f_bold, Vector2(x0, CLOCK_Y), _clock_s, HORIZONTAL_ALIGNMENT_LEFT, -1, CLOCK_SZ, col)
	if _nv:
		_draw_next(ci, cx, 1)
	if _mb_handle >= 0 and not boss:
		_draw_midboss_label(ci)
	if _gv:
		_draw_goal(ci, cx, gy, 1)


## 진행 바(이름표 먹 받침 + 표지, 맥박 중인 표지·지금 자리·용 머리는 B_ANIM) 또는 보스 체력 바(도형 → 붓 이름).
func _draw_bar_s1(ci: Control) -> void:
	var cx: float = roundf(size.x * 0.5)
	if _boss_bar_on():
		var now: float = Time.get_ticks_msec() / 1000.0
		_draw_boss_bar(ci, cx, now, false)
		_draw_boss_bar(ci, cx, now, true)
		return
	if not _tl_on():
		return
	var r: Rect2 = Rect2(roundf(cx - _bar_w * 0.5), BAR_Y, _bar_w, _bar_h)
	var lab_x: float = r.position.x - 6.0
	var lr: Rect2 = Rect2(lab_x - _bar_label_w - 4.0, BAR_Y - 2.0, _bar_label_w + 7.0, 12.0)
	if _bar_label != "":
		# 진행 바 이름표 먹 받침(밝은 금·붉은 효과 위에서도 읽히게)
		ci.draw_rect(lr, Color(UiKit.MEOK, INK_A))
	_tl.draw_static(ci, r, Game.stage_sec(), _tl_nx, _tl_hot)
	if _bar_label != "":
		# (진행 바의 일부 — vis_rects 글 수에는 넣지 않는다: 반복 1 과 같은 잣대)
		_ink_text(ci, _f_small, UiKit.SZ_SMALL, Vector2(lab_x, r.end.y + 2.0), _bar_label, UiKit.HANJI_2, 2, _bar_label_w)


## 박 징 표지(시계 양옆 마름모, 박마다 밝아짐 · 박 머리 금).
func _draw_beat_s1(ci: Control) -> void:
	if _st_hold:
		return
	var x0: float = roundf(roundf(size.x * 0.5) - _clock_w * 0.5)
	var bc: Color = UiKit.HWANG_HI if _beat_down else UiKit.HANJI
	var ba: float = 0.25 + 0.75 * _beat_k
	UiKit.px_diamond(ci, Vector2(x0 - 8.0, CLOCK_Y - 8.0), 2.0, Color(bc, ba))
	UiKit.px_diamond(ci, Vector2(x0 + _clock_w + 7.0, CLOCK_Y - 8.0), 2.0, Color(bc, ba))


## 위 가운데 움직이는 조각: 다음 표지 맥박 · 지금 자리 · 끝 용 머리 · 강철이 풀릴 기색 흰 테.
func _draw_anim_s1(ci: Control) -> void:
	var cx: float = roundf(size.x * 0.5)
	var t: float = Game.stage_sec()
	var now: float = Time.get_ticks_msec() / 1000.0
	if _tl_on():
		var r: Rect2 = Rect2(roundf(cx - _bar_w * 0.5), BAR_Y, _bar_w, _bar_h)
		_tl.draw_anim(ci, r, t, now, _pulse_sec, _dragon_hot, _tl_nx, _tl_hot)
	if _mb_pullil():
		var br: Rect2 = _mb_bar_rect()
		ci.draw_rect(br.grow(3.0), Color(UiKit.BAEK, 0.6 + 0.4 * _beat_k), false, 1.0)
		UiKit.draw_kind_mark(ci, Vector2(br.end.x + 9.0, br.get_center().y), 3.0, true)


## SpawnDirector 단계(0 RUN · 1 PRE_CLEAR · 2 SILENCE · 3 BOSS …). 없으면 0.
func _director_phase() -> int:
	var rr: Node = Game.run_root
	var sd: Node = rr.get("spawn") as Node if rr != null else null
	return int(sd.get("phase")) if sd != null else 0


## '다음 · 강한 귀신 0:24': 먹 받침 + 표지 그림 + 이름(임박한 위협은 자홍 밝음, 좋은 것은 금) 시간. phase 0 = 도형, 1 = 글.
func _draw_next(ci: Control, cx: float, phase: int) -> void:
	if _tl == null or _next_i < 0:
		return
	var fs: int = UiKit.sz(&"body")
	var f: Font = UiKit.font_sz(fs)
	if _next_w < 0.0:
		_next_w = f.get_string_size(_next_s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var kd: int = _tl.kind_at(_next_i)
	var dragon: bool = kd == HudTL.K_DRAGON
	var iw: float = 19.0 if dragon else 14.0
	var bw: float = roundf(_next_w + iw + 12.0)
	var r: Rect2 = Rect2(roundf(cx - bw * 0.5), ROW_Y, bw, float(fs) + 2.0)
	if phase == 0:
		_next_rect = r
		_vr("top:next", r)
		ci.draw_rect(r, Color(UiKit.MEOK, INK_A))
		var ic: Vector2 = Vector2(r.position.x + (12.0 if dragon else 10.0), roundf(r.get_center().y) + (2.0 if dragon else 0.0))
		_tl.draw_icon(ci, kd, ic, 0.0, _next_threat)
		return
	var tc: Color = UiKit.TXT_ON_DARK
	if _next_threat:
		tc = K.THREAT_HI
	elif not _tl.is_threat(_next_i):
		tc = UiKit.HWANG_HI
	_ink_text(ci, f, fs, Vector2(r.position.x + 6.0 + iw, r.position.y + float(fs) - 1.0), _next_s, tc, 0, _next_w)


## 보스 체력 바(진행 바 자리, 0.6초에 걸쳐 진행 바 → 넓은 보스 바로): 자홍 테(보스 = 위협) · 자홍 채움 · 한지 피해 자취 · 페이즈 눈금 · 왼쪽 붓 이름.
## text = false 면 도형만, true 면 이름만.
func _draw_boss_bar(ci: Control, cx: float, now: float, text: bool) -> void:
	var k: float = _bb_ratio
	if not _bb_ext and _boss_handle < 0:
		return
	var e: float = clampf((now - _bb_t0) / 0.6, 0.0, 1.0) if _bb_t0 >= 0.0 else 1.0
	var ee: float = UiKit.ease_out_cubic(e)
	var w: float = roundf(lerpf(_bar_w, BOSS_BAR_W, ee))
	var h: float = roundf(lerpf(_bar_h, BOSS_BAR_H, ee))
	var r: Rect2 = Rect2(roundf(cx - w * 0.5), BAR_Y - roundf((h - _bar_h) * 0.5), w, h)
	if text:
		var nm: String = _bb_name if _bb_name != "" else _boss_name_s1
		if ee > 0.3 and nm != "":
			UiKit.text_outline(ci, _f_brush, 24, Vector2(r.position.x - 8.0, roundf(r.get_center().y) + 8.0), nm,
				Color(UiKit.HANJI_UI, ee), 2, 2)
		return
	ci.draw_rect(r.grow(2.0), Color(K.THREAT_DARK, 0.4 + 0.6 * ee))
	ci.draw_rect(r.grow(1.0), UiKit.HANJI_3.lerp(K.THREAT, ee))
	ci.draw_rect(r, UiKit.MEOK_1)
	var tw: float = roundf(w * clampf(_bb_trail, 0.0, 1.0))
	if tw > 0.0:
		ci.draw_rect(Rect2(r.position, Vector2(tw, h)), UiKit.HANJI_3)
	var fw: float = roundf(w * clampf(k, 0.0, 1.0))
	if fw > 0.0:
		ci.draw_rect(Rect2(r.position, Vector2(fw, h)), K.THREAT_MID)
		ci.draw_rect(Rect2(r.position, Vector2(fw, 1.0)), K.THREAT)
	for tk: float in _bb_ticks:
		if tk <= 0.0 or tk >= 1.0:
			continue
		var tx: float = roundf(r.position.x + w * tk)
		ci.draw_rect(Rect2(tx - 1.0, r.position.y - 2.0, 3.0, h + 4.0), UiKit.MEOK)
		ci.draw_rect(Rect2(tx, r.position.y - 2.0, 1.0, h + 4.0), UiKit.HANJI_4 if k <= tk else UiKit.HANJI_UI)


## 강철이(중간보스) 작은 체력 바(한 줄 아래, 160×4, 자홍 테) + 남은 시간 1px(마지막 15초 금 깜박). 풀릴 기색 흰 테는 B_ANIM.
func _draw_midboss_s1(ci: Control, cx: float) -> void:
	var em: EnemyManager = Game.enemies as EnemyManager
	if em == null or _mb_nobar:
		return
	var s: int = em.slot_of(_mb_handle)
	if s < 0 or not em.is_alive(s):
		return
	var k: float = em.han[s] / maxf(em.han_max[s], 1.0)
	var br: Rect2 = _mb_bar_rect()
	# 이름표 먹 받침(왼쪽, 진행 바 이름표와 같은 꼴 — 할 일 줄이 waves 글에 비켜도 이 자홍 바가 누구인지 읽히게). 글은 _draw_midboss_label.
	if _mb_name != "":
		ci.draw_rect(_mb_label_rect(br), Color(UiKit.MEOK, INK_A))
	if _s1:
		ci.draw_rect(Rect2(br.end.x + 4.0, br.position.y - 3.0, 28.0, 11.0), Color(UiKit.MEOK, INK_A))
	ci.draw_rect(br.grow(2.0), K.THREAT_DARK)
	ci.draw_rect(br.grow(1.0), K.THREAT)
	ci.draw_rect(br, UiKit.MEOK_1)
	var fw: float = roundf(br.size.x * clampf(k, 0.0, 1.0))
	if fw > 0.0:
		ci.draw_rect(Rect2(br.position, Vector2(fw, br.size.y)), K.THREAT_MID)
		ci.draw_rect(Rect2(br.position, Vector2(fw, 1.0)), K.THREAT_HI)
	var t: float = Game.stage_sec()
	var left: float = clampf(1.0 - (t - _mb_t0) / _mb_limit, 0.0, 1.0)
	var late: bool = (_mb_limit - (t - _mb_t0)) <= 15.0
	var lc: Color = (UiKit.HWANG_HI if fposmod(t, 0.5) < 0.3 else UiKit.HWANG) if late else UiKit.HANJI_3
	ci.draw_rect(Rect2(br.position.x, br.end.y + 3.0, br.size.x, 1), UiKit.MEOK_3)
	ci.draw_rect(Rect2(br.position.x, br.end.y + 3.0, roundf(br.size.x * left), 1), lc)


## 중간보스 이름표 받침 사각형(바 왼쪽, 바 칸 높이 안 — 위아래 칸에 넘치지 않는다).
func _mb_label_rect(br: Rect2) -> Rect2:
	if _mb_name_w < 0.0:
		_mb_name_w = _f_small.get_string_size(_mb_name, HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.SZ_SMALL).x
	return Rect2(br.position.x - 10.0 - _mb_name_w, br.position.y - 3.0, _mb_name_w + 7.0, 11.0)


## 중간보스 이름표 글(글 단계 — 도형을 다 그린 뒤).
func _draw_midboss_label(ci: Control) -> void:
	if _mb_name == "" or not _mb_bar_vis():
		return
	var br: Rect2 = _mb_bar_rect()
	var lr: Rect2 = _mb_label_rect(br)
	_ink_text(ci, _f_small, UiKit.SZ_SMALL, Vector2(lr.end.x - 3.0, lr.end.y - 2.0), _mb_name, UiKit.HANJI_2, 2, _mb_name_w)
	if _s1 and _mb_left_s != "":
		_ink_text(ci, _f_small, UiKit.SZ_SMALL, Vector2(br.end.x + 8.0, lr.end.y - 2.0), _mb_left_s, UiKit.HWANG_HI if _mb_left_sec <= 15 else UiKit.HANJI_UI)


## 스테이지 1 잡글 블록: 공수 레인(한 줄 자리 또는 그 아래) · 가장자리 알림(왼쪽 위 한 줄) · 추임새 슬램 · 디버그 줄.
## 연속 칩은 B_CHIP. 도형 먼저, 글 나중.
func _draw_misc_s1(ci: Control) -> void:
	var w: float = size.x
	var h: float = size.y
	var cx: float = roundf(w * 0.5)
	var lane: bool = _lane_vis and _lane_t > 0.0 and _lane_text != ""
	var a2: float = clampf(_lane_t / 0.3, 0.0, 1.0)
	var lw: float = 0.0
	var ly: float = _lane_y()
	if lane:
		lw = _f_body.get_string_size(_lane_text, HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.SZ_BODY).x
		var lr: Rect2 = Rect2(roundf(cx - lw * 0.5) - 6.0, ly, lw + 12.0, 15)
		_vr("top:lane", lr)
		ci.draw_rect(lr, Color(UiKit.MEOK, INK_A * a2))
		if _lane_gold:
			ci.draw_rect(lr, Color(UiKit.HWANG_DK, a2), false, 1.0)
	var edge: bool = _edge_vis and _edge_s != ""
	var a5: float = _edge_alpha()
	var fs: int = UiKit.sz(&"small")
	var er: Rect2 = Rect2(6, EDGE_Y, minf(_edge_w(), _edge_tw + 9.0), float(fs) + 4.0)
	if edge:
		_vr("edge:lane", er)
		ci.draw_rect(er, Color(UiKit.MEOK, INK_A * a5))
		ci.draw_rect(Rect2(er.position, Vector2(1, er.size.y)), Color(UiKit.HWANG_DK if _edge_gold else UiKit.HANJI_4, a5))
	if lane:
		_ink_text(ci, _f_body, UiKit.SZ_BODY, Vector2(cx, ly + 12.0), _lane_text,
			Color(UiKit.HWANG_HI if _lane_gold else UiKit.HANJI, a2), 1, lw)
	if edge:
		_ink_text(ci, _f_small, fs, Vector2(er.position.x + 5.0, er.end.y - 3.0), _edge_s,
			Color(UiKit.HWANG_HI if _edge_gold else UiKit.TXT_ON_DARK_2, a5), 0, _edge_tw)
	if _slam_t > 0.0:
		var el: float = 1.0 - _slam_t
		var sfs: int = 36 if el < 0.06 else (46 if el < 0.14 else 40)
		var a4: float = clampf(_slam_t / 0.3, 0.0, 1.0)
		UiKit.text_outline(ci, _f_brush, sfs, Vector2(cx, h - 44.0 - el * 10.0), _slam_text, Color(_slam_col, a4), 1, 2)
	if _debug_on and _debug_s != "":
		UiKit.text(ci, _f_small, UiKit.SZ_SMALL, Vector2(4, h - 4), _debug_s, Color(UiKit.HANJI_2, 0.7))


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


## 무구 칸 테(흰 무구 = 둥근 테, 붉은 무구 = 네모 테 + 왼쪽 위 마름모).
func _slot_border(ci: CanvasItem, r: Rect2, white: bool, border: Color) -> void:
	if white:
		# 둥근 테: 모서리 1px 깎기
		ci.draw_rect(Rect2(r.position.x + 1, r.position.y, r.size.x - 2, 1), border)
		ci.draw_rect(Rect2(r.position.x + 1, r.end.y - 1, r.size.x - 2, 1), border)
		ci.draw_rect(Rect2(r.position.x, r.position.y + 1, 1, r.size.y - 2), border)
		ci.draw_rect(Rect2(r.end.x - 1, r.position.y + 1, 1, r.size.y - 2), border)
	else:
		ci.draw_rect(r, border, false, 1.0)
		UiKit.draw_diamond(ci, r.position + Vector2(0.5, 0.5), 2.0, border)


## fx = 깜박임(레벨업·진화 준비·새 무구)까지 여기서 그린다(예전 배치). 스테이지 1 은 false — B_TLFX 가 덧그린다.
func _draw_weapon_slot(ci: Control, r: Rect2, w: WeaponBase, i: int, fx: bool = true) -> void:
	if w == null:
		# 빈칸: 점선 테
		ci.draw_rect(r, Color(UiKit.MEOK_1, 0.75))
		for k in range(0, int(r.size.x), 3):
			ci.draw_rect(Rect2(r.position.x + k, r.position.y, 1, 1), UiKit.MEOK_5)
			ci.draw_rect(Rect2(r.position.x + k, r.end.y - 1.0, 1, 1), UiKit.MEOK_5)
			ci.draw_rect(Rect2(r.position.x, r.position.y + k, 1, 1), UiKit.MEOK_5)
			ci.draw_rect(Rect2(r.end.x - 1.0, r.position.y + k, 1, 1), UiKit.MEOK_5)
		return
	var white: bool = w.is_white()
	var flash: float = _slot_flash[i]
	var border: Color = UiKit.HANJI_3 if white else UiKit.JEOK
	if fx and flash > 0.0 and fposmod(flash, 0.2) > 0.1:
		border = UiKit.HWANG_HI
	ci.draw_rect(r.grow(1.0), UiKit.MEOK)
	ci.draw_rect(r, Color(UiKit.MEOK_2, 0.92))
	_slot_border(ci, r, white, border)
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
	if fx and _slot_evo[i] != 0 and _beat_k > 0.3:
		ci.draw_rect(r.grow(1.0), Color(UiKit.HWANG_HI, _beat_k), false, 1.0)
	# 레벨 핍 8(2×1)
	for k in w.max_level:
		var px: float = r.position.x + 1.0 + float(k) * 2.0
		ci.draw_rect(Rect2(px, r.end.y + 2.0, 1, 1), UiKit.HWANG if k < w.level else UiKit.MEOK_4)
	if fx and _slot_new[i] > 0.0:
		var a: float = _slot_new[i]
		ci.draw_rect(r.grow(2.0), Color(UiKit.HWANG, a), false, 1.0)


func _draw_tc(ci: Control) -> void:
	var cx: float = roundf(size.x * 0.5)
	# 시계: 보스 시각 이후 먹 반전, 시련 10초 전 황
	var t: float = Game.stage_sec()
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
	# 시계 'mm:ss / 10:00'(design/19 §1.3, 끝 시각 = 데이터 boss_time_sec): 지금 시각 Bold 12 + 끝 시각 Galmuri9 10 HANJI_3 — 언제 끝나는지 늘 보인다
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
## · 끝 = 보스(스테이지 1 = 10:00 흑룡, 주 마름모). 금 #f5d66b 는 무당 전용이라 쓰지 않는다.
## (스테이지 1 의 진행 바는 HudTimeline 이 그린다 — 이 줄은 옛 판·시험 판 경로)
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
	var mbt: float = Data.num("waves_stage1", "midboss.time_sec", 600.0)   # 예전 600 고정 → 데이터
	var mx: float = roundf(x0 + w * mbt / _boss_time)
	ci.draw_rect(Rect2(mx - 1.0, y - 1.0, 3.0, 4.0), UiKit.MEOK)
	ci.draw_rect(Rect2(mx, y - 1.0, 1.0, 4.0), UiKit.JEOK_HI if t < mbt else UiKit.HANJI_4)
	UiKit.px_diamond(ci, Vector2(x0 + w + 1.0, y + 1.0), 3.0, UiKit.MEOK)
	UiKit.px_diamond(ci, Vector2(x0 + w + 1.0, y + 1.0), 2.0, UiKit.JEOK_HI)


## 목표 줄: 먹 띠(INK_A, 글 폭 + 12, 높이 14) + 아이콘 8px + Bold 12 한지(먹 외곽 1px). 바뀐 순간 0.3초 황 테 깜박.
## phase 0 = 도형만 · 1 = 글만 · 2 = 둘 다(예전 배치).
func _draw_goal(ci: Control, cx: float, gy0: float = -1.0, phase: int = 2) -> void:
	var gs: int = UiKit.sz(&"bold")
	var gf: Font = UiKit.font_sz(gs, true)
	if _goal_w < 0.0:
		_goal_w = gf.get_string_size(_goal_s, HORIZONTAL_ALIGNMENT_LEFT, -1, gs).x
	var tw: float = _goal_w
	var iw: float = 11.0 if _goal_icon != 0 else 0.0
	var bw: float = tw + iw + 12.0
	var gy: float = (31.0 if gs <= UiKit.SZ_BODY else 30.0) if gy0 < 0.0 else gy0
	var r: Rect2 = Rect2(roundf(cx - bw * 0.5), gy, roundf(bw), float(gs) + 2.0)
	var ix: float = r.position.x + 6.0
	if phase != 1:
		_vr("top:goal", r)
		ci.draw_rect(r, Color(UiKit.MEOK, INK_A))
		if _goal_flash > 0.0 and fposmod(_goal_flash, 0.1) > 0.05:
			ci.draw_rect(r, UiKit.HWANG_HI, false, 1.0)
		if _goal_icon != 0:
			_draw_goal_icon(ci, Vector2(ix + 4.0, roundf(r.get_center().y)), _goal_icon)
	if phase != 0:
		var tc: Color = UiKit.WARN_ON_DARK if _goal_icon == 2 else UiKit.TXT_ON_DARK
		_ink_text(ci, gf, gs, Vector2(ix + iw, r.position.y + float(gs) - 1.0), _goal_s, tc, 0, tw)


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
	# 오른쪽 끝 라벨(Galmuri9 10 — 한글 8px 금지, design/19 §4.4): '◆ 처치 N'. 숫자는 2:00 전엔 숨긴다(해원 제거로 왼쪽 '풀어 줌' 라벨은 없앴다).
	# 라벨은 바 바깥 전장 위에 놓이므로 그림자 대신 먹 외곽선 1(바쁜 바닥·붉은 바닥 위 주색 '처치' 대비, 검토 11-26)
	# 그리기 순서: 도형 → 외곽선 글 4 → 채움 글 4(같은 종류끼리 이어 그려 묶음이 끊기지 않게). 폭은 글이 바뀔 때만 잰다.
	var show_n: bool = Game.stage_sec() >= 120.0
	var f: Font = _f_small
	var fs: int = UiKit.SZ_SMALL
	if _t_short_w < 0.0:
		_t_short_w = f.get_string_size(_t_short, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	if _lbl_w[0] < 0.0:
		_lbl_w[0] = f.get_string_size("풀어 줌", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		_lbl_w[1] = f.get_string_size("처치", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var x_cc: float = cx + 72.0
	var x_t: float = cx + 75.0 + _lbl_w[1]
	UiKit.draw_kind_mark(ci, Vector2(cx + 67, 52), 2.0, false)
	var ol: Color = UiKit.MEOK
	ci.draw_string_outline(f, Vector2(x_cc, 57), "처치", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 2, ol)
	if show_n:
		ci.draw_string_outline(f, Vector2(x_t, 57), _t_short, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 2, ol)
	ci.draw_string(f, Vector2(x_cc, 57), "처치", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UiKit.JEOK_HI)
	if show_n:
		ci.draw_string(f, Vector2(x_t, 57), _t_short, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UiKit.HANJI)
	# 신명 오름: 오방색 1px 순환 테
	if _oreum:
		var oc: Color = OBANG[int(_oreum_t * 8.0) % 5]
		ci.draw_rect(Rect2(cx - 62, 46, 124, 15), oc, false, 1.0)


## 정리 모드 연속 칩(재설계 M1): 화면 오른쪽 아래 가장자리에 작은 칩 하나(먹 받침 + 작은 글). 둘 다 이어지면 주색 테(10·25·50·100)인 쪽,
## 아니면 수가 큰 쪽. 무당·화면 가운데를 비우고 크기 팝·큰 칩은 쓰지 않는다.
## 정리 모드 연속 칩(오른쪽 아래): 종류마다 제 자리 — '처치 ×N'(붉음) 맨 아래, '풀어 줌 ×N'(한지) 그 위 한 줄.
## 재설계 M4 반복 2 심사 12: 한 칸에서 붉은 '처치'와 흰 '풀어 줌'이 번갈아 바뀌어 처음 하는 사람이 헷갈렸다.
func _draw_streak_edge(ci: Control, w: float, h: float) -> void:
	if _st_live:
		return                # 시험 중: 떼를 잡는 자리가 아니다
	for kk in 2:
		var k: int = 1 - kk
		if _streak_vis[k] > 0.0:
			_draw_streak_chip(ci, w, h, k)


func _draw_streak_chip(ci: Control, w: float, h: float, k: int) -> void:
	var a: float = _streak_vis[k]
	var fs: int = UiKit.sz(&"small")
	var f: Font = UiKit.font_sz(fs, true)
	# 수가 바뀔 때마다 새 문자열을 조판하지 않게: 앞말('처치 ×')은 폭을 한 번 재 두고, 숫자는 글자씩 찍는다(재설계 M3 H)
	if fs != _chip_fs:
		_chip_fs = fs
		_chip_pre_w.fill(-1.0)
	if _chip_pre_w[k] < 0.0:
		_chip_pre_w[k] = f.get_string_size(CHIP_PRE[k], HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var digits: String = str(_streak_n[k])
	var dw: float = 0.0
	for i in digits.length():
		dw += f.get_char_size(digits.unicode_at(i), fs).x
	var tw: float = roundf(_chip_pre_w[k] + dw)
	var r: Rect2 = Rect2(w - 10.0 - tw - 10.0, h - 10.0 - float(fs) - 4.0, tw + 10.0, float(fs) + 4.0)
	if k == 0:
		r.position.y -= float(fs) + 7.0
	_vr("edge:streak", r)
	var bc: Color = UiKit.JEOK_HI if _streak_hot[k] > 0.0 else (UiKit.HANJI_4 if k == 0 else UiKit.JEOK_DK)
	ci.draw_rect(r, Color(UiKit.MEOK_1, 0.78 * a))
	ci.draw_rect(Rect2(r.position.x, r.position.y, 1.0, r.size.y), Color(bc, a))
	var col: Color = Color(UiKit.HANJI if k == 0 else UiKit.JEOK_HI, a)
	var sh: Color = Color(UiKit.MEOK, a)
	var p: Vector2 = Vector2(r.position.x + 5.0, r.end.y - 3.0)
	ci.draw_string(f, p + Vector2(1, 1), CHIP_PRE[k], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, sh)
	ci.draw_string(f, p, CHIP_PRE[k], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
	var x: float = p.x + _chip_pre_w[k]
	for i in digits.length():
		var ch: String = digits[i]
		ci.draw_char(f, Vector2(x + 1.0, p.y + 1.0), ch, fs, sh)
		ci.draw_char(f, Vector2(x, p.y), ch, fs, col)
		x += f.get_char_size(digits.unicode_at(i), fs).x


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
	if em == null or _mb_nobar:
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
	var t: float = Game.stage_sec()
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
		# 스테이지 1: 할 일 줄이 비었으면 그 자리(한 줄)에, 아니면 위 묶음 바로 아래 — 위 글이 2줄을 넘지 않게(재설계 M3 J)
		var ly: float = 64.0
		if _lean:
			ly = ROW_Y if _goal_s == "" else top_bottom() + 4.0
		var lr: Rect2 = Rect2(cx - tw * 0.5 - 6.0, ly, tw + 12.0, 15)
		_vr("top:lane", lr)
		ci.draw_rect(lr, Color(UiKit.MEOK, 0.6 * a2))
		if _lane_gold:
			ci.draw_rect(lr, Color(UiKit.HWANG_DK, a2), false, 1.0)
		UiKit.text(ci, _f_body, UiKit.SZ_BODY, Vector2(cx, ly + 12.0), _lane_text, Color(UiKit.HWANG_HI if _lane_gold else UiKit.HANJI, a2), 1)
	# 가장자리 알림(왼쪽 위, 무구 칸·정기 바 아래): 작은 글 한 줄, 왼쪽 정렬, 먹 받침(위 글이 있으면 _edge_step 이 숨긴다)
	if _edge_vis and _edge_s != "":
		var a5: float = _edge_alpha()
		var efs: int = UiKit.sz(&"small")
		var er: Rect2 = Rect2(6, 48, minf(_edge_w(), _edge_tw + 9.0), float(efs) + 4.0)
		_vr("edge:lane", er)
		ci.draw_rect(er, Color(UiKit.MEOK, INK_A * a5))
		ci.draw_rect(Rect2(er.position, Vector2(1, er.size.y)), Color(UiKit.HWANG_DK if _edge_gold else UiKit.HANJI_4, a5))
		_ink_text(ci, _f_small, efs, Vector2(er.position.x + 5.0, er.end.y - 3.0), _edge_s,
			Color(UiKit.HWANG_HI if _edge_gold else UiKit.TXT_ON_DARK_2, a5), 0, _edge_tw)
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
