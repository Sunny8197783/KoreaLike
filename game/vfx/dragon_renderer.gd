extends Node2D
## ═══ 흑룡 렌더러 (재설계 M4 — docs/redesign/05 §1·§5·§7, 04 팔레트·층) ═══
## 렌더 전용. 시뮬(enemies/dragon_boss.gd, 묶음 L)을 노드 경로 Game.enemies → "Bigs/Dragon" 으로 찾아 .call() 로 읽기만 한다.
##   DragonBoss 타입 이름을 쓰지 않는다(05 §7.4 — L 파일이 없어도 파싱된다). 시뮬 Rng 를 쓰지 않는다:
##   장식(불씨·재·팡 불티)만 자체 RandomNumberGenerator. 그리는 위치 = prev.lerp(cur, Game.render_alpha). 시뮬이 읽는 값을 쓰지 않는다.
## 설치: run/run.gd 가 World 의 마지막 자식으로 1개. 그룹 &"dragon_renderer"(N 은 get_first_node_in_group + .call(), 타입 이름 안 씀).
##
## 모양(반복 2 — "톱날·지네"가 아니라 "한국 용"으로 읽히게. 코드 도형, 외부 그림 없음):
##   머리 = 3/4 옆모습, 가는 쪽을 본다. 왼쪽으로 가면 위아래를 뒤집어 늘 뿔이 위(뒤집기는 약 0.3초 동안 이어서 — 한 프레임 튐 없음).
##     크기 = data body.head_px[0](96) 기준 코끝~뒤통수 약 125px(반복 1 머리의 약 1.3배). 긴 주둥이 + 코 혹 + 콧구멍, 늘 조금 벌린 입
##     (윗턱·아랫턱·이 · 송곳니 · 혀, 숨결·포효에 크게), 짙은 눈두덩 밑 자홍 눈 + 흰 눈빛, 사슴뿔 2(가까운 뿔 밝은 뼈색, 먼 뿔 어둡게,
##     가지 4), 긴 수염 2(2px, 위·아래로 흐르며 흔들림), 턱 밑 수염 다발, 볼·뒷머리 먹 갈기.
##   몸 = 거의 검은 먹 관(단계마다 피부 SK_INK/SK_SKY/SK_FIRE) + 찬 테 + 기와 비늘 무늬 + 밝은 배 띠 + 등 먹 불꽃(두 마디에 하나 이하) + 목 갈기(먹, 안쪽 자홍 빛, 마디 0~3)
##     + 다리 4(마디 4·12: 배 쪽 다리는 몸 앞, 등 쪽 다리는 몸 뒤, 발톱 4, 헤엄치듯 젓기, 팔꿈치 먹 불꽃) + 먹 불꽃 꼬리 지느러미.
##   자홍(04 위협 색)은 눈 · 목 갈기 안쪽 빛 · 몸 외곽 1px 테(닿으면 아프다 — 싸움 중에만) · P2 여의주 · P3 균열 ·
##     숨결 예고 동안 입 안 빛 뿐(반복 1 은 등 갈기 자홍 가시가 화면에서 가장 큰 자홍 덩어리였다).
## 층(05 §7.7):
##   이 노드(몸·머리·뿔·수염·다리·지느러미) 월드 z BODY_Z 6(z_as_relative 끔) — 잡귀(0..3)·내 공격(4..5) 위, 무당 테(7)·피해 숫자(20) 아래,
##     무당 몸 구멍(dragon_hole)으로 무당은 늘 보인다(M4 반복 2 심사 5: 반복 2 까지는 z 2 라 내 화살·베기·불꽃이 머리·눈을 덮었다).
##     순서: 먼 다리 → 꼬리 지느러미 → 몸통 → 비늘 → 먼 뿔 → [등 불꽃 · 목 갈기 · 가까운 다리 · 먼 수염 · 입 안] → 아랫턱 → 윗턱 →
##     머리뼈 → 가까운 뿔 → 가까운 수염 → 불씨.
##   자식 "DragonShadow" 바닥 그림자 z −1(땅: 몸 바로 아래 / 하늘: 위로 뜬 몸과 떨어진 그림자 = 판정 자리).
##   자홍 부분 = CanvasLayer 7 "DragonThreat"(ThreatLayer.make_layer, 무당 몸 구멍 — shaders/dragon_hole.gdshader: 캐시 메시 변환까지
##     따라감) → 내 무기 VFX(월드 z ≤ 6)가 덮지 못하고 시간대 어둠도
##     받지 않는다. 머리 그림이 덮는 반지름 안(HEAD_COVER)에는 몸 테·균열을 그리지 않는다(머리 위로 자홍이 비치지 않게).
##   처치 팡(마디 터짐·머리 폭발의 흰·금 원 + 고리 + 불티) = CanvasLayer 6 "DragonPop"(follow_viewport, 후처리 층 5 위) → 시간대 색보정에
##     어두워지지 않는다(반복 1 은 월드 층이라 옅은 원으로 보였다). 위협 층 7 아래.
##   화면 밖 머리 표지 = CanvasLayer 6 "DragonSignal"(화면 좌표) — 자홍 화살표 + 작은 옆모습 머리.
##   흰 용 승천(처치 연출) = CanvasLayer 6 "DragonWhite"(follow_viewport, 후처리 층 5 위 → 새벽 색보정에 분홍·회색으로 물들지 않음,
##     무당 몸 구멍 → 무당이 늘 위). 같은 실루엣(옆모습 머리·사슴뿔·수염·갈기·다리 4)을 흰·금 피부로(자홍 없음), 빛기둥 안에서
##     S 자(±WHITE_SWAY)로 오르며 고개를 위·화면 가운데 쪽으로 기울인다(위로만 보면 옆모습이 안 읽혔다).
## 페이즈 모습: 0 등장(1단계 = 바닥 그림자만 커짐 → 2 내려옴 → 3 포효: 머리를 무당 쪽으로 돌리고 입을 크게, 갈기 부풂) · 1 땅 ·
##   2 하늘(is_sky 동안 SKY_BASE, 급강하 예고는 head_height 만큼 더 — 위로 그리고 크게, 그림자는 판정 자리에 남음) ·
##   3 불(자홍 균열 맥동 + 주황 불씨) · 전환(흰 테가 머리→꼬리로 흐르고 갈기 부풂, 3 으로 갈 때 균열이 머리부터 퍼짐) · 9 처치 · 10 사라짐.
## 몸짓: 숨결 예고·포효 = mouth_open() 만큼 턱이 벌어짐(숨결 예고면 입 안 자홍 빛) · 돌진 예고 = 머리가 뒤로 움찔 + 떨림 ·
##   꼬리 내려찍기 예고 = 지느러미 부풂 + 흰 테 · 똬리 = 갈기 부풂 · 맞음 = 그 부위만 4틱(2틱 흰 + 2틱 밝은 테) — flash_ticks.
## 처치(05 §5, §7.6 M 칸 — 시각은 death_t() 박 시계 초):
##   0초 균열 최대 + 갈기 부풂 · 비늘이 타서 벗겨짐(burn 0→1) · 마디가 터지면(seg_popped) 그 마디부터 꼬리까지 안 그림 + 흰·금 팡(층 6)
##   · 머리 폭발 직전 0.15초 흰 반짝 → &"head" 단계에서 머리 감춤 + 큰 팡 · death.ascend_at 부터 흰 용 승천(빛기둥 안에서 위로).
##
## ── N(vfx/dragon_cinematics.gd) · D 가 부르는 훅 ── 렌더 전용(시뮬 무관). 부르지 않으면 death_t() 로 자동 진행한다.
##   cine_take(on) · cine_burn(amount) · cine_pop(index, pos) · cine_white(t, origin) · cine_flare(sec) · cine_clear()
##   white_origin() -> Vector2   흰 용 출발 자리(월드 px, 승천 시작 프레임에 화면 안으로 끼워 고정). 승천 전이면 "지금 시작하면 쓸 자리",
##                               용이 없으면 Vector2.INF. 빛기둥을 이 x 에 두면 흰 용이 기둥 안에서 오른다(좌우 흔들림 ±WHITE_SWAY).
##   white_head_pos() -> Vector2 흰 용 머리 월드 px(없으면 Vector2.INF).
##   head_screen_pos() -> Vector2 검은 용 머리 화면 px(없으면 Vector2.INF).
## 받는 신호(Events): dragon_died · dragon_death_step · dragon_left · dragon_phase_changed · dragon_entrance.
## 성능(05 §7.8 ≤ 0.6ms/프레임): 머리·턱·뿔·지느러미 = 피부마다 한 번 만든 ArrayMesh + draw_mesh(매 프레임 올리지 않음).
##   몸통 = 고정 인덱스 삼각형 배열 1번, 다리·불꽃·수염 = 미리 잡은 TriBuf 3개, 자홍 = TriBuf 1개, 팡 = TriBuf 1개, 비늘 = multiline 1번.
##   프레임마다 새 Array·Dictionary 없음(Packed 배열을 미리 잡고 덮어씀, 안 쓴 인덱스는 퇴화 삼각형).
## 로그(--autotest): [dragon] perf render=<평균ms>/<최대ms> (2분마다 + 용이 사라질 때 + 판이 끝날 때) — _process 계산 + _draw 합.

const GROUP: StringName = &"dragon_renderer"
const HOLE_SHADER: String = "res://shaders/dragon_hole.gdshader"
const SEG_N: int = 18
const NC_MAX: int = SEG_N + 2                    # 목 + 마디 18 + 꼬리 끝
const NS_MAX: int = (NC_MAX - 1) * 2 + 1         # 4점 세분(제어점 사이 가운데 1점) = 39
const TUBE_V: int = 10                           # 표본마다 몸통 꼭짓점(외곽 2 · 테 2 · 띠 3개 × 2)
const SKY_LIFT_PX: float = 30.0                  # head_height 1 일 때 위로 그리는 px(판정 자리는 그림자)
const SKY_BASE: float = 0.45                     # 하늘 판(P2) 기본 높이(0..1) — 그림만 뜬다, 판정은 그림자 자리
const SKY_SCALE: float = 0.18                    # head_height 1 일 때 크기 +18%
const NECK_BACK: float = 6.0
const RECOIL_PX: float = 8.0
const BREATHE: float = 0.03
const HEAD_REF: float = 96.0                     # data body.head_px[0] 기준(이 값이면 머리 배율 1)
const HINGE: Vector2 = Vector2(-6.0, 6.0)        # 턱 경첩(머리 로컬)
const JAW_REST: float = 0.10                     # 다문 때도 조금 벌림(이빨이 보이게, rad)
const JAW_OPEN: float = 0.52                     # mouth_open 1 일 때 더 벌림
const SNOUT_SHARE: float = 0.28                  # 벌림 가운데 윗턱 몫(나머지는 아랫턱)
const FLIP_RATE: float = 3.4                     # 머리 뒤집기 속도(1/초, −1 → +1 = 약 0.6초 · 가운데 0.3초)
const FLIP_DEAD: float = 0.22                    # 가는 쪽 x 가 ±이만큼 넘을 때만 뒤집기(세로로 갈 때 떨림 막음)
const FLIP_MIN_FY: float = 0.42                  # 뒤집는 중 머리 세로 배율 하한(이 아래는 건너뜀 — 옆으로 선 한 줄 머리 없음)
const BODY_Z: int = 6                            # 검은 용 몸·머리 월드 z(M4 반복 2 심사 5): 내 무구 VFX(z 4~5) 위 · 무당 테(z 7)·피해 숫자(z 20) 아래.
                                                 # 무당 몸은 dragon_hole 구멍으로 늘 보인다(위계 무당 > 위협 > 내 VFX).
const FACE_RATE: float = 3.0                     # 포효 때 무당 쪽으로 고개 돌리기 속도
const LEG_SEG: PackedInt32Array = [4, 12]        # 앞·뒷다리 마디
const MANE_S0: int = 3                           # 목 갈기 표본 3..9(마디 0~3)
const MANE_S1: int = 9
const RIM_S0: int = 7                            # 몸 자홍 테는 표본 7(마디 2~3)부터 — 목은 갈기 빛이 대신하고, 볼 먹 갈기 위로 테가 지나지 않게
const TUFT_SEG: PackedInt32Array = [6, 8, 10, 14, 16]   # 등 먹 불꽃(두 마디에 하나 이하, 뒷다리 마디 12 는 비움)
const HEAD_COVER: float = 46.0                   # 머리 그림이 덮는 반지름(px, 배율 1) — 몸 자홍 테·균열은 이 안에서 안 그림
const MK_TOP: float = 78.0                       # 화면 밖 표지: 위쪽 안쪽 여백(HUD 보스 막대·목표 글 아래)
const WHITE_MX: float = 170.0                    # 흰 용·빛기둥 가로 화면 여백(px) — dragon_cinematics.PILLAR_MX 와 같게
const WHITE_SWAY: float = 18.0                   # 흰 용 몸 S 자 흔들림(px) — 빛기둥(바깥 띠 56px) 안
const WHITE_TILT: float = 0.85                   # 흰 용 머리를 위·옆으로 기울임(가로 성분) — 위로만 보면 옆모습이 안 읽혔다
const FAR: Vector2 = Vector2(-1.0e6, -1.0e6)     # 쓰지 않는 선분 자리(화면 밖)
const H: Vector2 = Vector2(0.5, 0.5)
const POP_N: int = 24
const POP_DUR: float = 0.55
const EMB_N: int = 64
const LA_N: int = 360
const SH_V: int = NS_MAX * 2 + 16
const SH_I: int = (NS_MAX - 1) * 6 + 14 * 3
const RIM_N: int = 2 * NS_MAX
const WH_NA: int = 13                            # 가까운 수염 표본 19 = 굵은 앞 13 + 가는 끝 7(겹침 1)
const WH_FA: int = 11                            # 먼 수염 표본 16 = 앞 11 + 끝 6
const LEG_UP_LEN: float = 16.0                   # 위팔 길이(다리 배율 1)
const LEG_LO_LEN: float = 13.0                   # 아래팔 길이
# 캐시 메시 목록 번호(_ml)
const ML_TUFT: int = 0
const ML_LEG_UP: int = 1
const ML_LEG_LO: int = 2
const ML_LEG_UP_F: int = 3
const ML_LEG_LO_F: int = 4
const ML_GLOW: int = 5
const ML_CRACK_A: int = 6
const ML_CRACK_B: int = 7
const ML_LOCK: int = 8                           # 목 갈기 물결 다발(반복 2-②)
const ML_EMBER_A: int = 9                        # 균열 밑 불빛(몸 층, 주황 — P3, M5 반복 2 V)
const ML_EMBER_B: int = 10

enum { P_OUT, P_RIM, P_SHADE, P_BASE, P_BELLY, P_LINE, P_LINE_DK, P_HI, P_BONE, P_BONE_HI, P_TOOTH, P_CLAW, P_WHISK, P_SOCKET,
	P_MOUTH, P_TONGUE, P_FAR, P_FAR_BONE, P_TUFT_O, P_TUFT_F, P_N }
enum { SK_INK, SK_FLASH, SK_FLASH2, SK_BURN1, SK_BURN2, SK_WHITE, SK_SKY, SK_FIRE, SK_N }

## 피부(팔레트) — 순서 = P_* .
## M5 반복 2 V: 이름은 '흑룡'인데 몸이 먹보라 회색으로 보였다 → 몸을 거의 검게(#0e0c15) 내리고 찬 테(#7d94bd)로 윤곽을 세운다.
##   세 단계가 한눈에 다르게: 먹(SK_INK, P1) = 검은 몸 + 찬 테 · 하늘(SK_SKY, P2) = 밝은 달빛 테 + 푸른 배 ·
##   불(SK_FIRE, P3) = 숯 몸 + 불빛 테·배·비늘 + 자홍 균열. 콜드 오픈은 SK_INK 만 제 밤 팔레트로 바꿔 쓴다.
const SKIN_HEX: Array = [
	["030206", "7d94bd", "08070d", "0e0c15", "1f2032", "323752", "07060b", "a3b9de", "8da0c4", "dfe6f5", "f2ece0", "c9cfe0", "b0bbd6", "030205",
		"240818", "5c1832", "0b0a11", "3d4864", "647aa6", "0b0a12"],
	["120e18", "ffffff", "ffffff", "ffffff", "ffffff", "ffffff", "e8e4f0", "ffffff", "ffffff", "ffffff", "ffffff", "ffffff", "ffffff", "e8e4f0",
		"e8e4f0", "ffffff", "ffffff", "ffffff", "ffffff", "ffffff"],
	["07060b", "ffffff", "1f1c2e", "2e2a42", "565274", "8a98ba", "15121e", "ffffff", "c7cfe6", "ffffff", "ffffff", "ffffff", "ffffff", "07050b",
		"3a1028", "7a2848", "1f1c2e", "8a98ba", "ffffff", "1f1c2e"],
	["0b070b", "c2562a", "140e12", "231a1e", "3a2626", "ff8a3a", "3a1a14", "ffb070", "3c2c2a", "c2562a", "f2ece0", "c2562a", "c2562a", "0b070b",
		"1a0806", "3a1a14", "140e12", "2a1e1c", "c2562a", "140e12"],
	["3a2418", "ffd9a0", "6a4e44", "a08a7c", "d8c8b4", "fff2d8", "ff8a3a", "fffaf0", "ffb070", "fff2d8", "fffaf0", "ffd9a0", "ffd9a0", "3a2418",
		"6a4e44", "a08a7c", "6a4e44", "c89a70", "ffd9a0", "6a4e44"],
	["8c7f66", "fffaf0", "d8cfbe", "f2ece0", "fffaf0", "c8b994", "d8cfbe", "ffffff", "ffe9a8", "fffaf0", "ffffff", "ffe9a8", "ffe9a8", "b8a272",
		"c8b994", "e8d0a0", "d8cfbe", "e0c47a", "c8a24a", "ffe9a8"],
	["05060c", "cfe2fa", "0b0d17", "131724", "2c3b58", "4a6288", "0a0c14", "eef6ff", "bcd0ec", "f4f9ff", "f2ece0", "dbe6f6", "d3e2f6", "030205",
		"240818", "5c1832", "0f1320", "5d7398", "a6c2e6", "0f1320"],
	["040202", "cc6230", "090405", "0f0808", "42170b", "8a3616", "0a0405", "ffb070", "a8806a", "ffd9a0", "f2ece0", "e0b48c", "d99a6c", "040202",
		"3a1008", "c2562a", "120a0a", "5a382c", "cc6230", "120909"],
]
const C_EMBER: Color = Color(1.0, 138.0 / 255.0, 58.0 / 255.0)      # #ff8a3a 장식 불(자홍 아님, 04 §2)
const C_EMBER_HI: Color = Color(1.0, 207.0 / 255.0, 122.0 / 255.0)
const C_ASH: Color = Color(27.0 / 255.0, 24.0 / 255.0, 38.0 / 255.0)
const C_POP: Color = Color(1.0, 250.0 / 255.0, 240.0 / 255.0)        # #fffaf0
const C_GOLD: Color = Color(1.0, 233.0 / 255.0, 168.0 / 255.0)       # #ffe9a8 흰 용 갈기
const C_GOLD_DK: Color = Color(200.0 / 255.0, 162.0 / 255.0, 74.0 / 255.0)
const C_GOLD_EYE: Color = Color(232.0 / 255.0, 185.0 / 255.0, 49.0 / 255.0)   # #e8b931 흰 용 눈
const C_SHADOW: Color = Color(0.02, 0.01, 0.045, 1.0)
const C_FIRE_GLOW: Color = Color(0.86, 0.34, 0.14, 1.0)              # P3 바닥 불빛(주황 숯불, 자홍 아님)


# ─── 캐시 메시 ───────────────────────────────────────────────────────────
## 로컬 점 · 삼각 인덱스 · 점마다 팔레트 번호 → 피부별 색 배열(시작할 때 한 번). 선도 같이(선분마다 팔레트 번호).
class Mesh2 extends RefCounted:
	var pts: PackedVector2Array = PackedVector2Array()
	var idx: PackedInt32Array = PackedInt32Array()
	var pal: PackedInt32Array = PackedInt32Array()
	var lpts: PackedVector2Array = PackedVector2Array()
	var lpal: PackedInt32Array = PackedInt32Array()
	var meshes: Array[ArrayMesh] = []           # 피부마다 한 번 만든 메시(삼각형 면 + 1px 선 면) — 매 프레임 올리지 않는다
	var rids: Array[RID] = []

	func add_poly(poly: PackedVector2Array, p: int) -> void:
		if poly.size() < 3:
			return
		var tri: PackedInt32Array = Geometry2D.triangulate_polygon(poly)
		if tri.is_empty():
			push_warning("dragon_renderer: triangulate failed (%d pts)" % poly.size())
			return
		var base: int = pts.size()
		pts.append_array(poly)
		for j in poly.size():
			pal.append(p)
		for j in tri.size():
			idx.append(base + tri[j])

	## 외곽(+1px) → 테(원래) → 채움(−1px).
	func add_layered(poly: PackedVector2Array, p_out: int, p_rim: int, p_fill: int) -> void:
		add_offset(poly, 1.0, p_out)
		add_poly(poly, p_rim)
		add_offset(poly, -1.0, p_fill)

	func add_offset(poly: PackedVector2Array, delta: float, p: int) -> void:
		var res: Array[PackedVector2Array] = Geometry2D.offset_polygon(poly, delta, Geometry2D.JOIN_MITER)
		for q: PackedVector2Array in res:
			add_poly(q, p)

	## 굵은 꺾은선(뿔·수염 다발) — 반폭 hw, 둥근 끝.
	func add_stroke(line: PackedVector2Array, hw: float, p: int) -> void:
		var res: Array[PackedVector2Array] = Geometry2D.offset_polyline(line, hw, Geometry2D.JOIN_ROUND, Geometry2D.END_ROUND)
		for q: PackedVector2Array in res:
			add_poly(q, p)

	func add_line(a: Vector2, b: Vector2, p: int) -> void:
		lpts.append(a)
		lpts.append(b)
		lpal.append(p)

	func add_polyline(line: PackedVector2Array, p: int) -> void:
		for j in line.size() - 1:
			add_line(line[j], line[j + 1], p)

	## 기준 크기로 만든 모양을 단위 모양으로(그릴 때 변환이 크기를 준다 — 외곽 1px 은 기준 크기에서 맞춘다).
	func scale_all(s: Vector2) -> void:
		for j in pts.size():
			pts[j] = pts[j] * s
		for j in lpts.size():
			lpts[j] = lpts[j] * s

	func bake(skins: Array[PackedColorArray]) -> void:
		meshes.clear()
		rids.clear()
		for s: PackedColorArray in skins:
			var am: ArrayMesh = ArrayMesh.new()
			if not idx.is_empty():
				var c: PackedColorArray = PackedColorArray()
				c.resize(pts.size())
				for j in pts.size():
					c[j] = s[pal[j]]
				var arr: Array = []
				arr.resize(Mesh.ARRAY_MAX)
				arr[Mesh.ARRAY_VERTEX] = pts
				arr[Mesh.ARRAY_COLOR] = c
				arr[Mesh.ARRAY_INDEX] = idx
				am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
			if not lpts.is_empty():
				var lv: PackedColorArray = PackedColorArray()
				lv.resize(lpts.size())
				for j in lpal.size():
					lv[2 * j] = s[lpal[j]]
					lv[2 * j + 1] = s[lpal[j]]
				var arr2: Array = []
				arr2.resize(Mesh.ARRAY_MAX)
				arr2[Mesh.ARRAY_VERTEX] = lpts
				arr2[Mesh.ARRAY_COLOR] = lv
				am.add_surface_from_arrays(Mesh.PRIMITIVE_LINES, arr2)
			meshes.append(am)
			rids.append(am.get_rid())


# ─── 삼각형 버퍼(미리 잡은 Packed 배열을 매 프레임 덮어씀) ──────────────────
class TriBuf extends RefCounted:
	var v: PackedVector2Array = PackedVector2Array()
	var c: PackedColorArray = PackedColorArray()
	var i: PackedInt32Array = PackedInt32Array()
	var nv: int = 0
	var ni: int = 0
	var hi: int = 0
	var cap_v: int = 0
	var cap_i: int = 0

	func _init(n_v: int, n_i: int) -> void:
		cap_v = n_v
		cap_i = n_i
		v.resize(n_v)
		v.fill(Vector2.ZERO)
		c.resize(n_v)
		c.fill(Color.WHITE)
		i.resize(n_i)
		i.fill(0)

	func begin() -> void:
		nv = 0
		ni = 0

	## 안 쓴 꼬리: 인덱스 0(퇴화 삼각형). 지난 프레임까지 쓴 곳만 지운다.
	func finish() -> void:
		for k in range(ni, hi):
			i[k] = 0
		hi = ni

	func draw(ci: RID) -> bool:
		if ni <= 0:
			return false
		RenderingServer.canvas_item_add_triangle_array(ci, i, v, c)
		return true

	func quad(a: Vector2, b: Vector2, cc: Vector2, d: Vector2, col: Color) -> void:
		if nv + 4 > cap_v or ni + 6 > cap_i:
			return
		var k: int = nv
		v[k] = a
		v[k + 1] = b
		v[k + 2] = cc
		v[k + 3] = d
		c[k] = col
		c[k + 1] = col
		c[k + 2] = col
		c[k + 3] = col
		var m: int = ni
		i[m] = k
		i[m + 1] = k + 1
		i[m + 2] = k + 2
		i[m + 3] = k
		i[m + 4] = k + 2
		i[m + 5] = k + 3
		nv += 4
		ni += 6

	func tri(a: Vector2, b: Vector2, cc: Vector2, col: Color) -> void:
		if nv + 3 > cap_v or ni + 3 > cap_i:
			return
		var k: int = nv
		v[k] = a
		v[k + 1] = b
		v[k + 2] = cc
		c[k] = col
		c[k + 1] = col
		c[k + 2] = col
		i[ni] = k
		i[ni + 1] = k + 1
		i[ni + 2] = k + 2
		nv += 3
		ni += 3

	## a → b 굵기 wa → wb 사다리꼴(양 끝 반 px 늘림).
	func limb(a: Vector2, b: Vector2, wa: float, wb: float, col: Color) -> void:
		var dv: Vector2 = b - a
		var l: float = dv.length()
		if l < 0.01:
			return
		var n: Vector2 = Vector2(-dv.y, dv.x) / l
		var ext: Vector2 = dv / l * 0.5
		quad(a - ext + n * wa, b + ext + n * wb, b + ext - n * wb, a - ext - n * wa, col)

	## 단위 모양 src(로컬 x·y) → o + ax·x + ay·y, 삼각 인덱스 tri.
	func put(src: PackedVector2Array, tri_i: PackedInt32Array, o: Vector2, ax: Vector2, ay: Vector2, col: Color) -> void:
		var n: int = src.size()
		var nt: int = tri_i.size()
		if nv + n > cap_v or ni + nt > cap_i:
			return
		var base: int = nv
		for j in n:
			var p: Vector2 = src[j]
			v[base + j] = o + ax * p.x + ay * p.y
			c[base + j] = col
		for j in nt:
			i[ni + j] = base + tri_i[j]
		nv += n
		ni += nt

	## 불꽃 한 올: 외곽(+1px) → 채움. 밑동 가운데 base, 방향 dirv(단위), 길이 ln, 밑동 너비 wd.
	func tuft(uf: PackedVector2Array, uft: PackedInt32Array, base: Vector2, dirv: Vector2, ln: float, wd: float, c_out: Color, c_fill: Color) -> void:
		if ln < 2.0:
			return
		var nx: Vector2 = Vector2(-dirv.y, dirv.x)
		put(uf, uft, base - dirv, dirv * (ln + 2.0), nx * (wd + 2.0), c_out)
		put(uf, uft, base, dirv * ln, nx * wd, c_fill)

	## 원(단위원 uc 16각 + 닫힘).
	func disc(uc: PackedVector2Array, cen: Vector2, r: float, col: Color) -> void:
		if r < 0.5 or nv + 17 > cap_v or ni + 48 > cap_i:
			return
		var k: int = nv
		v[k] = cen
		c[k] = col
		for j in 16:
			v[k + 1 + j] = cen + uc[j] * r
			c[k + 1 + j] = col
		for j in 16:
			i[ni + 3 * j] = k
			i[ni + 3 * j + 1] = k + 1 + j
			i[ni + 3 * j + 2] = k + 1 + (j + 1) % 16
		nv += 17
		ni += 48

	func ring(uc: PackedVector2Array, cen: Vector2, r0: float, r1: float, col: Color) -> void:
		if r1 - r0 < 0.3:
			return
		for j in 16:
			var u0: Vector2 = uc[j]
			var u1: Vector2 = uc[j + 1]
			quad(cen + u0 * r0, cen + u0 * r1, cen + u1 * r1, cen + u1 * r0, col)


# ─── 메시 목록(이번 프레임에 그릴 캐시 메시 + 변환 — 미리 잡은 Packed 배열에 덮어씀) ───
class MeshList extends RefCounted:
	var m: PackedInt32Array = PackedInt32Array()
	var s: PackedInt32Array = PackedInt32Array()
	var ax: PackedVector2Array = PackedVector2Array()
	var ay: PackedVector2Array = PackedVector2Array()
	var o: PackedVector2Array = PackedVector2Array()
	var n: int = 0
	var cap: int = 0

	func _init(c: int) -> void:
		cap = c
		m.resize(c)
		s.resize(c)
		ax.resize(c)
		ay.resize(c)
		o.resize(c)

	func begin() -> void:
		n = 0

	func add(mi: int, sk: int, x: Vector2, y: Vector2, org: Vector2) -> void:
		if n >= cap:
			return
		m[n] = mi
		s[n] = sk
		ax[n] = x
		ay[n] = y
		o[n] = org
		n += 1

	func draw(ci: RID, lib: Array[Mesh2]) -> int:
		for k in n:
			RenderingServer.canvas_item_add_mesh(ci, lib[m[k]].rids[s[k]], Transform2D(ax[k], ay[k], o[k]))
		return n


var _skins: Array[PackedColorArray] = []
var _pal: PackedColorArray = PackedColorArray()         # 이번 프레임 몸 팔레트(피부 하나를 가리킴 — 읽기만)
var _pal_fl: PackedColorArray = PackedColorArray()      # 반짝임 피부(흰)
var _pal_fl2: PackedColorArray = PackedColorArray()     # 반짝임 뒤 2틱(밝은 테)

var _m_cran: Mesh2 = null       # 머리뼈 + 눈두덩 + 눈구멍 + 볼·뒷머리 먹 갈기
var _m_snout: Mesh2 = null      # 윗턱(주둥이·코 혹·콧구멍) + 윗니
var _m_jaw: Mesh2 = null        # 아랫턱 + 혀 + 아랫니 + 턱 밑 수염
var _m_ant: Mesh2 = null        # 가까운 사슴뿔
var _m_ant_far: Mesh2 = null    # 먼 사슴뿔(어둡게)
var _m_fin: Mesh2 = null        # 꼬리 지느러미

# 단위 모양(로컬)
var _u_flame: PackedVector2Array = PackedVector2Array()      # [0] = 밑동 가운데, 1.. = 둘레
var _u_flame_tri: PackedInt32Array = PackedInt32Array()
var _u_flame_hi: PackedVector2Array = PackedVector2Array()
var _u_circle: PackedVector2Array = PackedVector2Array()     # 16각 + 닫힘
var _u_c13: PackedVector2Array = PackedVector2Array()        # 13각(머리 그림자 부채)
var _no_flash: PackedInt32Array = PackedInt32Array()          # 흰 용(반짝임 없음)
var _eye: PackedVector2Array = PackedVector2Array()
var _eye_o: PackedVector2Array = PackedVector2Array()
var _eye_tri: PackedInt32Array = PackedInt32Array()
var _wh_near: PackedVector2Array = PackedVector2Array()      # 수염 조종점(머리 로컬) — [0] 뿌리(윗턱 로컬)
var _wh_far: PackedVector2Array = PackedVector2Array()
var _wk: PackedVector2Array = PackedVector2Array()           # 수염 표본(월드, 매 프레임)
var _crack_a: PackedVector2Array = PackedVector2Array()       # 균열 한 줄(꺾인 금 3조각 × 번짐·심 사각 = 24점)
var _crack_b: PackedVector2Array = PackedVector2Array()
var _arrow_tmp: PackedVector2Array = PackedVector2Array()
const _TRI3: PackedInt32Array = [0, 1, 2]

# ─── 노드 ────────────────────────────────────────────────────────────────
var _shadow: Node2D = null
var _threat: Node2D = null
var _popn: Node2D = null
var _bhole: ThreatLayer = null  # 몸 층(BODY_Z) 무당 구멍 구동(M4 반복 2)
var _wln: Node2D = null         # 흰 용 층(6) — 후처리(5) 위라 시간대·새벽 색보정에 어두워지거나 물들지 않는다(반복 2)
var _sig: Node2D = null
var _hole: ThreatLayer = null
var _whole: ThreatLayer = null  # 흰 용 층의 무당 구멍(무당이 흰 용 위 — 04 §1 위계)

# ─── 버퍼 ────────────────────────────────────────────────────────────────
var _gf: TriBuf = null          # 입 안(몸 앞, 머리 뒤)
var _gt: TriBuf = null          # 흰 용 눈(머리 위)
var _xb: TriBuf = null          # 위협 층(자홍): 눈 · 입 안 빛 · 여의주
var _ml: Array[Mesh2] = []      # 캐시 메시(ML_*)
var _mb: MeshList = null        # 몸 뒤: 먼 다리
var _mf: MeshList = null        # 몸 앞·머리 뒤: 등 불꽃 · 목 갈기 · 가까운 다리
var _mx: MeshList = null        # 위협 층: 균열 · 목 갈기 빛
var _rmv: PackedVector2Array = PackedVector2Array()   # 몸 자홍 테(1px 선분)
var _rmc: PackedColorArray = PackedColorArray()
var _rmn: int = 0
var _rmn_hi: int = 0
var _whn_a: PackedVector2Array = PackedVector2Array()  # 가까운 수염(굵은 앞 · 가는 끝)
var _whn_b: PackedVector2Array = PackedVector2Array()
var _whf_a: PackedVector2Array = PackedVector2Array()  # 먼 수염
var _whf_b: PackedVector2Array = PackedVector2Array()
var _whn_c: Color = Color.WHITE
var _whf_c: Color = Color.WHITE
var _wh_on: bool = false
var _pb: TriBuf = null          # 팡 층(6): 흰·금 원 · 고리 · 불티

# ─── 표본(이번 프레임) ────────────────────────────────────────────────────
var _cp: PackedVector2Array = PackedVector2Array()     # 제어점
var _cw: PackedFloat32Array = PackedFloat32Array()
var _cfl: PackedByteArray = PackedByteArray()          # 제어점 반짝임(0 없음 · 1 흰 · 2 밝은 테)
var _q: PackedVector2Array = PackedVector2Array()      # 표본 위치(그림, 하늘이면 올림)
var _qt: PackedVector2Array = PackedVector2Array()     # 접선(머리 쪽)
var _qn: PackedVector2Array = PackedVector2Array()     # 법선
var _qw: PackedFloat32Array = PackedFloat32Array()
var _qfl: PackedByteArray = PackedByteArray()
var _ns: int = 0
var _nc: int = 0
var _i_vis0: int = 0                                   # 머리 그림 밖 첫 표본
var _sp: PackedVector2Array = PackedVector2Array()     # 마디 그림 위치(보간 + 올림)
var _sr: PackedFloat32Array = PackedFloat32Array()

# 몸통(고정 위상)
var _uv: PackedVector2Array = PackedVector2Array()
var _uc: PackedColorArray = PackedColorArray()
var _ui: PackedInt32Array = PackedInt32Array()
var _tube_on: bool = false
# 비늘 선
var _av: PackedVector2Array = PackedVector2Array()
var _ac: PackedColorArray = PackedColorArray()
var _anl: int = 0
var _anl_hi: int = 0
# 불씨·재(고정 자리)
var _ev: PackedVector2Array = PackedVector2Array()
var _ec: PackedColorArray = PackedColorArray()
var _ei: PackedInt32Array = PackedInt32Array()
var _emb_on: PackedByteArray = PackedByteArray()
var _emb_any: bool = false
# 그림자
var _sv: PackedVector2Array = PackedVector2Array()
var _sc: PackedColorArray = PackedColorArray()
var _si: PackedInt32Array = PackedInt32Array()
var _sh_on: bool = false
# 불빛 띠(P3, 그림자 노드에 그림자보다 먼저)
var _gv: PackedVector2Array = PackedVector2Array()
var _gc: PackedColorArray = PackedColorArray()
var _gi: PackedInt32Array = PackedInt32Array()
var _gl_on: bool = false

# 머리·지느러미 변환(그리기 명령)
var _xf_head: Transform2D = Transform2D.IDENTITY
var _xf_up: Transform2D = Transform2D.IDENTITY
var _xf_lo: Transform2D = Transform2D.IDENTITY
var _xf_fin: Transform2D = Transform2D.IDENTITY
var _head_vis: bool = false
var _fin_vis: bool = false
var _head_skin: int = SK_INK
var _body_skin: int = SK_INK
var _white_mode: bool = false

# ─── 읽은 상태 ───────────────────────────────────────────────────────────
var _t: float = 0.0
var _t_last: float = 0.0
var _fdt: float = 0.0
var _ph: int = 10
var _est: int = 4
var _et: float = 1.0
var _hdir_last: Vector2 = Vector2.RIGHT
var _dd: Vector2 = Vector2.RIGHT              # 머리 그리는 방향(포효 때 무당 쪽으로 돈다)
var _flip_s: float = 1.0                     # 머리 뒤집기 −1..1(이어서 움직임)
var _flip_to: float = 1.0
var _fy: float = 1.0                         # 머리 세로 배율(= sin(_flip_s·π/2))
var _face_w: float = 0.0
var _hd_pos: Vector2 = Vector2.ZERO          # 검은 용 머리 그림 위치(월드)
var _hs: float = 1.0                         # 이번 프레임 머리 배율
var _has_black: bool = false
var _recoil: float = 0.0
var _fin_flare: float = 0.0
var _mouth: float = 0.0
var _breath_tell: bool = false
var _flare: float = 0.0
var _flare_until: float = -1.0
var _head_gone: bool = false
var _dead: bool = false
var _burn: float = 0.0
var _crack_spread: float = 0.0
var _sky_k: float = 0.0
var _head_k: float = 1.0                     # 머리 크기 배율 = data body.head_px[0] / HEAD_REF
var _rim_on: bool = false
var _leg_side: PackedFloat32Array = PackedFloat32Array([1.0, 1.0])   # 다리 쌍마다 배(앞) 쪽 법선 부호(세로 몸에서 떨림 막음)
var _rim_skip_si: PackedInt32Array = PackedInt32Array([-9, -9])
var _rim_skip_sg: PackedFloat32Array = PackedFloat32Array([0.0, 0.0])
var _cine: bool = false
var _white_t: float = -1.0
var _white_o: Vector2 = Vector2.INF
var _white_head: Vector2 = Vector2.INF
var _white_side: float = 0.0                 # 흰 용이 고개를 돌리는 쪽(+1 오른쪽 · −1 왼쪽, 승천마다 한 번 정함 — 화면 가운데 쪽)
var _death_t: float = -1.0
var _death_pos: Vector2 = Vector2.INF
var _seen_dragon: bool = false
var _settle: bool = false

# 처치 연출 수치(data/boss_heukryong.json death.*)
var _d_head_burst: float = 1.85
var _d_ascend_at: float = 2.65
var _d_ascend_sec: float = 2.0

# 화면 밖 표지
var _mk_on: bool = false
var _mk_pos: Vector2 = Vector2.ZERO
var _mk_dir: Vector2 = Vector2.RIGHT
var _icon_tex: Array[ImageTexture] = []

# 흰 팡·불씨(렌더 전용 풀)
var _pop_p: PackedVector2Array = PackedVector2Array()
var _pop_r: PackedFloat32Array = PackedFloat32Array()
var _pop_t: PackedFloat32Array = PackedFloat32Array()
var _pop_any: bool = false
var _emb_p: PackedVector2Array = PackedVector2Array()
var _emb_v: PackedVector2Array = PackedVector2Array()
var _emb_l: PackedFloat32Array = PackedFloat32Array()       # 남은 수명(초), ≤ 0 = 빈칸
var _emb_k: PackedByteArray = PackedByteArray()             # 0 불씨 · 1 재 조각
var _emb_acc: float = 0.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

# 계측
var _pf_us: int = 0
var _pf_sum: float = 0.0
var _pf_max: float = 0.0
var _pf_n: int = 0
var _pf_next: float = -1.0
var _drew_last: bool = false
var stat_last_ms: float = 0.0
var stat_draw_cmds: int = 0


func _init() -> void:
	z_index = BODY_Z
	z_as_relative = false
	name = "DragonRenderer"
	_rng.seed = 0x6b7279
	for row: Array in SKIN_HEX:
		var pc: PackedColorArray = PackedColorArray()
		for hx: String in row:
			pc.append(Color(hx))
		_skins.append(pc)
	_pal = _skins[SK_INK]
	_pal_fl = _skins[SK_FLASH]
	_pal_fl2 = _skins[SK_FLASH2]
	_alloc()
	_build_shapes()


func _ready() -> void:
	add_to_group(GROUP)
	_shadow = Node2D.new()
	_shadow.name = "DragonShadow"
	_shadow.z_index = -1
	_shadow.z_as_relative = false
	add_child(_shadow)
	_shadow.draw.connect(_draw_shadow)
	_threat = ThreatLayer.make_layer(self, K.THREAT_LAYER, "DragonThreat", true)
	_threat.draw.connect(_draw_threat)
	_popn = ThreatLayer.make_layer(self, 6, "DragonPop", false)
	_popn.draw.connect(_draw_pop)
	_wln = ThreatLayer.make_layer(self, 6, "DragonWhite", true)
	_wln.draw.connect(_draw_white_layer)
	# 무당 구멍 셰이더를 메시 변환까지 따르는 것으로(갈기 빛·균열·흰 용은 캐시 메시 + 변환 — threat_hole 은 VERTEX 만 써서 비껴 갔다)
	var hs: Shader = load(HOLE_SHADER) as Shader
	for hn: Node2D in [_threat, _wln]:
		var hm: ShaderMaterial = hn.material as ShaderMaterial
		if hm != null and hs != null:
			hm.shader = hs
	_hole = ThreatLayer.new()
	_whole = ThreatLayer.new()
	# 몸 층(BODY_Z)도 무당 몸 구멍(같은 셰이더) — 내 VFX 위로 올렸으니 무당이 용 몸 밑에 묻히지 않게(M4 반복 2 심사 5)
	_bhole = ThreatLayer.new()
	if hs != null:
		var bm: ShaderMaterial = ShaderMaterial.new()
		bm.shader = hs
		material = bm
	var cl: CanvasLayer = CanvasLayer.new()
	cl.name = "DragonSignalLayer"
	cl.layer = 6
	add_child(cl)
	_sig = Node2D.new()
	_sig.name = "DragonSignal"
	cl.add_child(_sig)
	_sig.draw.connect(_draw_sig)
	_make_icon()
	_d_head_burst = Data.num("boss_heukryong", "death.head_burst", 1.85)
	var hpx: Variant = Data.get_value("boss_heukryong", "body.head_px", null)
	if hpx is Array and (hpx as Array).size() >= 1:
		_head_k = clampf(float((hpx as Array)[0]) / HEAD_REF, 0.8, 1.4)
	_d_ascend_at = Data.num("boss_heukryong", "death.ascend_at", 2.65)
	_d_ascend_sec = maxf(0.2, Data.num("boss_heukryong", "death.ascend_sec", 2.0))
	if Events.has_signal(&"dragon_died"):
		Events.dragon_died.connect(_on_died)
	if Events.has_signal(&"dragon_death_step"):
		Events.dragon_death_step.connect(_on_death_step)
	if Events.has_signal(&"dragon_left"):
		Events.dragon_left.connect(_on_left)
	if Events.has_signal(&"dragon_phase_changed"):
		Events.dragon_phase_changed.connect(_on_phase)
	if Events.has_signal(&"dragon_entrance"):
		Events.dragon_entrance.connect(_on_entrance)


func _alloc() -> void:
	_cp.resize(NC_MAX)
	_cw.resize(NC_MAX)
	_cfl.resize(NC_MAX)
	_q.resize(NS_MAX)
	_qt.resize(NS_MAX)
	_qn.resize(NS_MAX)
	_qw.resize(NS_MAX)
	_qfl.resize(NS_MAX)
	_sp.resize(SEG_N)
	_sr.resize(SEG_N)
	_uv.resize(NS_MAX * TUBE_V)
	_uc.resize(NS_MAX * TUBE_V)
	# 몸통 인덱스: 띠마다(외곽 → 테 → 등 띠 → 가운데 → 배 띠) 표본 순서 — 외곽이 모든 채움 아래
	_ui.resize((NS_MAX - 1) * 5 * 6)
	var c: int = 0
	for s in 5:
		for i in NS_MAX - 1:
			var a: int = i * TUBE_V + 2 * s
			var b: int = a + 1
			var d: int = a + TUBE_V
			var e: int = b + TUBE_V
			_ui[c] = a
			_ui[c + 1] = b
			_ui[c + 2] = e
			_ui[c + 3] = a
			_ui[c + 4] = e
			_ui[c + 5] = d
			c += 6
	_gf = TriBuf.new(12, 12)
	_gt = TriBuf.new(12, 12)
	_xb = TriBuf.new(240, 420)
	_pb = TriBuf.new(3600, 6000)
	_mb = MeshList.new(8)
	_mf = MeshList.new(44)
	_mx = MeshList.new(32)
	_rmv.resize(RIM_N * 2)
	_rmv.fill(FAR)
	_rmc.resize(RIM_N)
	_rmc.fill(K.THREAT_MID)
	_whn_a.resize(WH_NA)
	_whn_b.resize(19 - WH_NA + 1)
	_whf_a.resize(WH_FA)
	_whf_b.resize(16 - WH_FA + 1)
	_av.resize(LA_N * 2)
	_ac.resize(LA_N)
	_av.fill(FAR)
	_wk.resize(24)
	_sv.resize(SH_V)
	_sc.resize(SH_V)
	_si.resize(SH_I)
	c = 0
	for i in NS_MAX - 1:
		var a2: int = i * 2
		_si[c] = a2
		_si[c + 1] = a2 + 1
		_si[c + 2] = a2 + 3
		_si[c + 3] = a2
		_si[c + 4] = a2 + 3
		_si[c + 5] = a2 + 2
		c += 6
	var hc: int = NS_MAX * 2            # 머리 그림자 부채(가운데 1 + 둘레 13)
	for k in 13:
		_si[c] = hc
		_si[c + 1] = hc + 1 + k
		_si[c + 2] = hc + 1 + ((k + 1) % 13)
		c += 3
	while c < SH_I:
		_si[c] = 0
		c += 1
	_gv.resize(NS_MAX * 3)
	_gc.resize(NS_MAX * 3)
	_gi.resize((NS_MAX - 1) * 12)
	c = 0
	for i in NS_MAX - 1:
		for s in 2:
			var g0: int = i * 3 + s
			_gi[c] = g0
			_gi[c + 1] = g0 + 1
			_gi[c + 2] = g0 + 4
			_gi[c + 3] = g0
			_gi[c + 4] = g0 + 4
			_gi[c + 5] = g0 + 3
			c += 6
	_pop_p.resize(POP_N)
	_pop_r.resize(POP_N)
	_pop_t.resize(POP_N)
	_pop_t.fill(-100.0)
	_emb_p.resize(EMB_N)
	_emb_v.resize(EMB_N)
	_emb_l.resize(EMB_N)
	_emb_l.fill(0.0)
	_emb_k.resize(EMB_N)
	_emb_on.resize(EMB_N)
	_emb_on.fill(0)
	_ev.resize(EMB_N * 8)
	_ev.fill(FAR)
	_ec.resize(EMB_N * 8)
	_ec.fill(C_EMBER)
	_ei.resize(EMB_N * 12)
	for k in EMB_N * 2:
		_ei[k * 6] = k * 4
		_ei[k * 6 + 1] = k * 4 + 1
		_ei[k * 6 + 2] = k * 4 + 2
		_ei[k * 6 + 3] = k * 4
		_ei[k * 6 + 4] = k * 4 + 2
		_ei[k * 6 + 5] = k * 4 + 3
	_arrow_tmp.resize(3)


static func _pv(arr: Array) -> PackedVector2Array:
	var out: PackedVector2Array = PackedVector2Array()
	for k in range(0, arr.size(), 2):
		out.append(Vector2(float(arr[k]), float(arr[k + 1])))
	return out


static func _shift(p: PackedVector2Array, d: Vector2) -> PackedVector2Array:
	var out: PackedVector2Array = PackedVector2Array()
	for v: Vector2 in p:
		out.append(v + d)
	return out


## 꺾인 금(점 4) → 사각 6(번짐 3 → 심 3) 꼭짓점 24.
static func _crack_quads(pts: PackedVector2Array) -> PackedVector2Array:
	var out: PackedVector2Array = PackedVector2Array()
	for hw: float in [2.0, 0.5]:
		for j in 3:
			var a: Vector2 = pts[j]
			var b: Vector2 = pts[j + 1]
			var dv: Vector2 = (b - a).normalized()
			var n: Vector2 = Vector2(-dv.y, dv.x) * hw
			var e: Vector2 = dv * (hw * 0.6)
			out.append(a - e + n)
			out.append(b + e + n)
			out.append(b + e - n)
			out.append(a - e - n)
	return out


## 불꽃 한 올 다각형(메시용): 밑동 가운데 base, 각도 deg(로컬 +x 기준, y 아래), 길이 ln, 밑동 너비 wd.
func _flame_poly(base: Vector2, deg: float, ln: float, wd: float) -> PackedVector2Array:
	var dv: Vector2 = Vector2.from_angle(deg_to_rad(deg))
	var nx: Vector2 = Vector2(-dv.y, dv.x)
	var out: PackedVector2Array = PackedVector2Array()
	for p: Vector2 in _u_flame:
		out.append(base + dv * (p.x * ln) + nx * (p.y * wd))
	return out


## 갈기·수염 다발 한 올(물결치며 끝으로 가늘어지는 띠, 메시용): 밑동 가운데 base, 각도 deg, 길이 ln, 밑동 너비 wd,
## 물결 wv(밑동 너비 배수, 부호 = 굽는 쪽). 점 = 왼쪽 7 → 끝 → 오른쪽 7.
static func _lock_poly(base: Vector2, deg: float, ln: float, wd: float, wv: float) -> PackedVector2Array:
	var dv: Vector2 = Vector2.from_angle(deg_to_rad(deg))
	var nx: Vector2 = Vector2(-dv.y, dv.x)
	var amp: float = wv * maxf(wd, 8.0)
	var out: PackedVector2Array = PackedVector2Array()
	out.resize(15)
	for j in 7:
		var t: float = float(j) / 7.0
		var c: Vector2 = base + dv * (ln * t) + nx * (amp * sin(t * PI * 1.3))
		var hw: float = wd * 0.5 * pow(1.0 - t, 0.85)
		out[j] = c + nx * hw
		out[14 - j] = c - nx * hw
	out[7] = base + dv * ln + nx * (amp * sin(PI * 1.3))
	return out


## 모양 정의(머리 로컬 px: x = 앞(코), y = 아래(턱 쪽) — 오른쪽을 보는 옆모습. 머리 판정 중심 = 원점. 배율 1 = head_px 96).
func _build_shapes() -> void:
	# 불꽃 혀 한 올(밑동 가운데 원점, 길이 1, 밑동 너비 1) — 끝이 한쪽으로 휘어 말린다(가시가 아니라 붓 불꽃)
	_u_flame = _pv([0, 0, 0, -0.5, 0.3, -0.44, 0.56, -0.26, 0.8, -0.06, 1.0, 0.2, 0.76, 0.12, 0.54, 0.14, 0.3, 0.32, 0.05, 0.5])
	_u_flame_tri = PackedInt32Array([0, 1, 2, 0, 2, 3, 0, 3, 4, 0, 4, 5, 0, 5, 6, 0, 6, 7, 0, 7, 8, 0, 8, 9])
	_u_flame_hi = _pv([0.08, -0.2, 0.72, 0.0, 0.08, 0.14])
	_u_circle.resize(17)
	for k in 17:
		var a: float = TAU * float(k % 16) / 16.0
		_u_circle[k] = Vector2(cos(a), sin(a))
	_u_c13.resize(13)
	for k in 13:
		var a2: float = TAU * float(k) / 13.0
		_u_c13[k] = Vector2(cos(a2), sin(a2))
	# 눈(자홍 홍채 — 위협 층): 아몬드꼴, 밝은 불꽃 눈썹 바로 밑
	_eye = _pv([-2, -22, 3, -26, 11, -26.5, 18, -21.5, 12, -17.5, 3, -18])
	_eye_o = _pv([-4, -22, 2, -28, 12, -28.5, 20.5, -21.5, 12, -16, 2, -16.5])
	_eye_tri = Geometry2D.triangulate_polygon(_eye)
	# 수염 조종점: 가까운 수염 = 코 밑에서 앞·아래로 나와 턱 밑을 지나 뒤로 흐름, 먼 수염 = 코 위에서 앞·위로 나와 이마 위로 흐름
	_wh_near = _pv([74, -6, 87, 4, 81, 22, 57, 34, 25, 40, -8, 46, -40, 56])
	_wh_far = _pv([72, -24, 85, -33, 80, -47, 60, -53, 38, -55, 20, -63])
	# 균열 한 줄(마디 반지름 28px 기준, x = 꼬리 쪽, y = 화면 아래 쪽): 꺾인 금 3 조각 — 번짐 4px · 심 1px
	_crack_a = _crack_quads(_pv([-5, -21, 2, -9, -3, 3, 5, 16]))
	_crack_b = _crack_quads(_pv([2, -17, -4, -5, 3, 6, -3, 20]))

	# ── 머리뼈 + 뒷머리 갈기 다발 + 볼 판(밝게) + 눈구멍 + 불꽃 눈썹(밝게, 눈 위로 튀어나옴) ──
	# 반복 2-②: 둥근 머리뼈(투구)와 사방으로 뻗은 가시 갈기가 "알·톱날"로 읽혔다 → 머리뼈를 낮추고, 갈기는 뒤로 흐르는
	#   물결 다발 5 올(올마다 밝은 테 → 머리카락), 눈썹은 밝은 뼈 능선으로 눈 위에 얹는다(얼굴 구조가 명암으로 읽히게).
	_m_cran = Mesh2.new()
	var locks: Array = [[-18, -20, -158, 42, 15, 0.35], [-24, -8, 178, 50, 17, -0.3], [-22, 4, 164, 47, 16, 0.3],
		[-16, 11, 148, 37, 14, -0.3], [-6, 15, 130, 25, 10, 0.3]]
	for f: Array in locks:
		_m_cran.add_offset(_lock_poly(Vector2(float(f[0]), float(f[1])), float(f[2]), float(f[3]), float(f[4]), float(f[5])), 1.0, P_OUT)
	for f: Array in locks:
		var lp2: PackedVector2Array = _lock_poly(Vector2(float(f[0]), float(f[1])), float(f[2]), float(f[3]), float(f[4]), float(f[5]))
		_m_cran.add_poly(lp2, P_RIM)
		_m_cran.add_offset(lp2, -1.0, P_SHADE)
		_m_cran.add_polyline(PackedVector2Array([(lp2[1] + lp2[13]) * 0.5, (lp2[3] + lp2[11]) * 0.5, (lp2[5] + lp2[9]) * 0.5]), P_LINE)
	# 머리뼈 뒤쪽은 갈기 다발 밑동이 덮는다(뒤통수 둥근 테가 보이지 않게 — 갈기가 얼굴을 감싼다)
	var cran: PackedVector2Array = _pv([-26, 8, -30, -3, -28, -14, -21, -22, -10, -28, 0, -30, 11, -29, 18, -25, 21, -18, 19, -10, 13, -3,
		5, 3, -6, 9, -17, 12])
	_m_cran.add_layered(cran, P_OUT, P_RIM, P_BASE)
	_m_cran.add_poly(_pv([-28, -14, -21, -22, -10, -27, 0, -29, -6, -25, -16, -20, -25, -10]), P_SHADE)               # 정수리 그늘
	_m_cran.add_poly(_pv([-20, -4, -10, -12, 2, -13, 14, -9, 9, -1, -3, 5, -12, 9, -20, 7]), P_BELLY)                 # 볼 판(밝게)
	_m_cran.add_polyline(_pv([-18, 6, -8, 1, 2, -4, 11, -6]), P_LINE)                                                   # 볼 능선
	_m_cran.add_poly(_pv([-5, -22, 1, -29, 12, -29.5, 21.5, -21.5, 12, -15, 1, -15.5]), P_SOCKET)                      # 눈구멍
	# 불꽃 눈썹: 눈 바로 위 밝은 뼈 능선이 뒤·위로 휘어 불꽃 끝으로(한국 용 얼굴의 큰 특징)
	var brow: PackedVector2Array = _pv([23, -22, 20, -28, 12, -31.5, 1, -33, -10, -36, -20, -40, -30, -43, -23, -36, -13, -31, -3, -29,
		6, -28, 14, -27, 19, -23])
	_m_cran.add_layered(brow, P_OUT, P_RIM, P_BELLY)
	_m_cran.add_polyline(_pv([21, -27, 12, -30.5, 1, -32, -10, -35, -20, -39, -28, -42]), P_HI)
	_m_cran.bake(_skins)

	# ── 윗턱(주둥이) — 경첩 HINGE 둘레로 조금 든다. 들린 코(밝은 코 판 + 큰 콧구멍) · 밝은 입술 띠 · 윗니 · 송곳니 2 ──
	_m_snout = Mesh2.new()
	var snout: PackedVector2Array = _pv([6, -27, 20, -26, 34, -24, 48, -23, 57, -25, 64, -30, 71, -32.5, 77, -30, 80.5, -23, 80, -14,
		76, -7, 69, -1, 58, 3, 44, 4, 28, 4, 12, 4, 2, 2, 0, -10, 2, -22])
	_m_snout.add_layered(snout, P_OUT, P_RIM, P_BASE)
	_m_snout.add_poly(_pv([10, -25, 30, -23, 48, -21.5, 56, -23, 48, -19, 30, -19.5, 12, -21]), P_SHADE)               # 콧등 그늘
	_m_snout.add_poly(_pv([8, -3, 26, -5, 46, -5, 62, -4, 74, -7, 70, 0, 60, 3, 46, 3, 26, 3, 9, 3]), P_BELLY)          # 입술 띠(밝게)
	_m_snout.add_poly(_pv([60, -27, 67, -31, 75, -29.5, 79, -23, 76, -17, 68, -17.5, 61, -21]), P_BELLY)               # 코 판(밝게)
	_m_snout.add_poly(_pv([67, -25, 72, -26.5, 75.5, -23, 73, -19.5, 68, -20.5]), P_SOCKET)                            # 콧구멍
	_m_snout.add_polyline(_pv([65, -29, 72, -30.5, 77, -27]), P_HI)                                                     # 코 빛
	_m_snout.add_polyline(_pv([14, -25, 34, -23, 50, -22]), P_RIM)                                                      # 콧등 빛
	for x: float in [22.0, 30.0, 38.0, 46.0]:
		_m_snout.add_poly(_pv([x - 1.8, 4, x + 1.8, 4, x, 8.5]), P_TOOTH)
	_m_snout.add_poly(_pv([56, 4, 61, 4, 58.5, 13.5]), P_TOOTH)                                                         # 송곳니
	_m_snout.add_poly(_pv([66, 1.5, 70.5, 0, 68.5, 8]), P_TOOTH)                                                        # 앞 송곳니
	_m_snout.bake(_skins)

	# ── 아랫턱(밝게) + 혀 + 아랫니 + 턱 밑 수염 다발(물결치며 아래·뒤로) ──
	_m_jaw = Mesh2.new()
	var beard: Array = [[54, 17, 100, 22, 9, 0.3], [42, 20, 112, 31, 12, -0.35], [29, 21, 124, 28, 11, 0.3], [16, 20, 137, 20, 9, -0.3]]
	for f: Array in beard:
		_m_jaw.add_offset(_lock_poly(Vector2(float(f[0]), float(f[1])), float(f[2]), float(f[3]), float(f[4]), float(f[5])), 1.0, P_OUT)
	for f: Array in beard:
		var bp: PackedVector2Array = _lock_poly(Vector2(float(f[0]), float(f[1])), float(f[2]), float(f[3]), float(f[4]), float(f[5]))
		_m_jaw.add_poly(bp, P_RIM)
		_m_jaw.add_offset(bp, -1.0, P_SHADE)
	var jaw: PackedVector2Array = _pv([-10, 10, 2, 8, 16, 8, 30, 8, 44, 8, 55, 7, 65, 5, 67, 10, 62, 16, 51, 20, 36, 22, 20, 22, 6, 21, -4, 18])
	_m_jaw.add_poly(_pv([6, 8, 20, 5.5, 34, 5, 46, 6, 56, 8]), P_TONGUE)
	_m_jaw.add_layered(jaw, P_OUT, P_RIM, P_BELLY)
	_m_jaw.add_poly(_pv([0, 16, 18, 19, 36, 19, 52, 16, 60, 14, 51, 19.5, 36, 21.5, 20, 21.5, 6, 20.5]), P_BASE)      # 턱 밑 그늘
	_m_jaw.add_polyline(_pv([10, 12, 30, 13, 52, 11]), P_LINE)
	for x2: float in [28.0, 36.0, 44.0]:
		_m_jaw.add_poly(_pv([x2 - 1.6, 8, x2 + 1.6, 8, x2, 4.0]), P_TOOTH)
	_m_jaw.add_poly(_pv([52, 8, 57, 8, 54.5, 0]), P_TOOTH)
	_m_jaw.bake(_skins)

	# ── 사슴뿔(줄기 + 가지 4) — 정수리 뒤에서 뒤·위로. 가까운 뿔 밝은 뼈색, 먼 뿔은 (+8, −4) 옮겨 어둡게 ──
	var beam: PackedVector2Array = _pv([-12, -30, -20, -42, -30, -53, -43, -61, -56, -65, -68, -64])
	var tines: Array[PackedVector2Array] = [_pv([-20, -42, -13, -54, -6, -60]), _pv([-31, -54, -29, -67, -23, -75]),
		_pv([-44, -61, -46, -74, -41, -82]), _pv([-57, -65, -64, -74])]
	_m_ant = Mesh2.new()
	_m_ant_far = Mesh2.new()
	for pass_i in 2:
		var m: Mesh2 = _m_ant if pass_i == 0 else _m_ant_far
		var off: Vector2 = Vector2.ZERO if pass_i == 0 else Vector2(8.0, -4.0)
		var fill: int = P_BONE if pass_i == 0 else P_FAR_BONE
		var bm: PackedVector2Array = _shift(beam, off)
		m.add_stroke(bm, 3.4, P_OUT)
		for tn: PackedVector2Array in tines:
			m.add_stroke(_shift(tn, off), 2.6, P_OUT)
		m.add_stroke(bm, 2.4, fill)
		for tn2: PackedVector2Array in tines:
			m.add_stroke(_shift(tn2, off), 1.6, fill)
		if pass_i == 0:
			m.add_polyline(_pv([-14, -32, -22, -44, -32, -55, -44, -63, -56, -67]), P_BONE_HI)
			for tn3: PackedVector2Array in tines:
				m.add_line(tn3[tn3.size() - 2] + Vector2(-0.5, 0.0), tn3[tn3.size() - 1], P_BONE_HI)
		m.bake(_skins)

	# ── 꼬리 지느러미(로컬 x = 꼬리 끝에서 뒤쪽): 먹 불꽃 다섯 갈래 ──
	_m_fin = Mesh2.new()
	var lobes: Array = [[0, -3, -54, 22, 13], [2, -1, -16, 34, 16], [2, 2, 22, 28, 14], [0, 3, 58, 18, 11]]
	for f: Array in lobes:
		_m_fin.add_offset(_flame_poly(Vector2(float(f[0]), float(f[1])), float(f[2]), float(f[3]), float(f[4])), 1.0, P_OUT)
	for f: Array in lobes:
		var lp: PackedVector2Array = _flame_poly(Vector2(float(f[0]), float(f[1])), float(f[2]), float(f[3]), float(f[4]))
		_m_fin.add_poly(lp, P_RIM)
		_m_fin.add_offset(lp, -1.0, P_SHADE)
	_m_fin.add_line(Vector2(3, -1), Vector2(28, -8), P_LINE)
	_m_fin.add_line(Vector2(3, 1), Vector2(22, 9), P_LINE)
	_m_fin.add_line(Vector2(2, -3), Vector2(12, -15), P_LINE)
	_m_fin.bake(_skins)
	_build_ml()


## 캐시 메시 목록(_ml, ML_*): 프레임마다 변환만 바꿔 그리는 작은 모양들(등 불꽃 · 다리 · 갈기 빛 · 균열).
## 피부 = 몸 피부 6(SK_*) — 단, 갈기 빛·균열은 위협 피부 2(0 보통 · 1 뜨거움, TP_* 번호).
func _build_ml() -> void:
	_ml.clear()
	_ml.resize(11)
	var ts: Array[PackedColorArray] = [
		PackedColorArray([K.THREAT_DARK, K.THREAT_DARK, K.THREAT, K.THREAT_HI, K.THREAT_MID]),
		PackedColorArray([K.THREAT_DARK, K.THREAT_MID, K.THREAT, K.THREAT_CORE, K.THREAT]),
	]
	# 불꽃 한 올(등 불꽃·목 갈기): 기준 20×10px 에서 외곽 1px → 단위(x = 길이, y = 밑동 너비)
	var tf: Mesh2 = Mesh2.new()
	var fp: PackedVector2Array = _flame_poly(Vector2.ZERO, 0.0, 20.0, 10.0)
	tf.add_offset(fp, 1.0, P_TUFT_O)
	tf.add_poly(fp, P_TUFT_F)
	tf.add_polyline(PackedVector2Array([fp[0].lerp(fp[5], 0.2), fp[0].lerp(fp[5], 0.7)]), P_LINE)
	tf.scale_all(Vector2(1.0 / 20.0, 1.0 / 10.0))
	tf.bake(_skins)
	_ml[ML_TUFT] = tf
	# 다리(배율 1, 로컬 x = 뼈 바깥 방향, y = 꼬리 쪽): 가까운 다리(밝은 테) · 먼 다리(어둡게)
	for far_i in 2:
		var far: bool = far_i == 1
		var p_rim: int = P_LINE if far else P_TUFT_O
		var p_fill: int = P_FAR if far else P_BASE
		var p_claw: int = P_FAR_BONE if far else P_CLAW
		# 위팔 + 팔꿈치 먹 불꽃(꼬리 쪽으로 날림)
		var up: Mesh2 = Mesh2.new()
		var ef: PackedVector2Array = _flame_poly(Vector2(LEG_UP_LEN - 3.0, 2.5), 58.0, 15.0, 9.0)
		up.add_offset(ef, 1.0, P_OUT)
		up.add_poly(ef, p_rim)
		up.add_offset(ef, -1.0, P_SHADE)
		var arm: PackedVector2Array = _pv([-5, -4.5, -2, -7, 4, -7.6, 10, -6.2, LEG_UP_LEN + 1.0, -4.0, LEG_UP_LEN + 1.0, 4.0, 10, 6.2,
			4, 7.6, -2, 7, -5, 4.5])
		up.add_layered(arm, P_OUT, p_rim, p_fill)
		if not far:
			up.add_poly(_pv([-1, -5.2, 6, -5.6, LEG_UP_LEN - 1.0, -2.8, 8, -2.2, 0, -2.6]), P_BELLY)    # 앞쪽 밝은 근육
		up.add_polyline(_pv([3, 2.5, 9, 3.5, 13, 2.5]), P_LINE)
		up.bake(_skins)
		_ml[ML_LEG_UP_F if far else ML_LEG_UP] = up
		# 아래팔 + 손바닥 + 발톱 4(갈고리, 밝은 뼈색 — 다리 끝이 읽히게)
		var lo: Mesh2 = Mesh2.new()
		var fore: PackedVector2Array = _pv([-2, -4.4, LEG_LO_LEN, -3.4, LEG_LO_LEN + 3.0, -3.6, LEG_LO_LEN + 4.0, 0.0, LEG_LO_LEN + 3.0, 3.6,
			LEG_LO_LEN, 3.6, -2, 4.4])
		var claws: Array[PackedVector2Array] = []
		for c in 4:
			var th: float = (float(c) - 1.5) * 0.52
			var dc: Vector2 = Vector2.from_angle(th)
			var pc: Vector2 = Vector2(-dc.y, dc.x)
			var b0: Vector2 = Vector2(LEG_LO_LEN + 2.5, 0.0) + dc * 1.5
			var tip: Vector2 = b0 + dc * 8.5 + pc * 2.6
			var mid: Vector2 = b0 + dc * 5.0 + pc * 0.6
			claws.append(PackedVector2Array([b0 + pc * 2.2, mid + pc * 1.4, tip, mid - pc * 0.9, b0 - pc * 2.2]))
		for cl: PackedVector2Array in claws:
			lo.add_offset(cl, 1.0, P_OUT)
		lo.add_layered(fore, P_OUT, p_rim, p_fill)
		if not far:
			lo.add_poly(_pv([0, -3.0, LEG_LO_LEN, -2.4, LEG_LO_LEN + 1.5, -1.2, 0, -1.0]), P_BELLY)
		for cl2: PackedVector2Array in claws:
			lo.add_poly(cl2, p_claw)
		lo.bake(_skins)
		_ml[ML_LEG_LO_F if far else ML_LEG_LO] = lo
	# 목 갈기 다발(물결, 기준 30×10px 에서 외곽 1px · 밝은 테 1px → 단위)
	var lk: Mesh2 = Mesh2.new()
	var lkp: PackedVector2Array = _lock_poly(Vector2.ZERO, 0.0, 30.0, 10.0, 0.25)
	lk.add_offset(lkp, 1.0, P_OUT)
	lk.add_poly(lkp, P_TUFT_O)
	lk.add_offset(lkp, -1.0, P_TUFT_F)
	lk.add_polyline(PackedVector2Array([(lkp[1] + lkp[13]) * 0.5, (lkp[3] + lkp[11]) * 0.5, (lkp[5] + lkp[9]) * 0.5]), P_LINE)
	lk.scale_all(Vector2(1.0 / 30.0, 1.0 / 10.0))
	lk.bake(_skins)
	_ml[ML_LOCK] = lk
	# 목 갈기 안쪽 자홍 빛(위협 층): 다발 가운데 가는 결 2 겹(바깥 THREAT_MID · 안 THREAT/HI) — 덩어리가 아니라 결
	var gl: Mesh2 = Mesh2.new()
	var glp: PackedVector2Array = _lock_poly(Vector2.ZERO, 0.0, 30.0, 10.0, 0.25)
	gl.add_poly(glp, 1)
	gl.add_poly(_lock_poly(Vector2(2.0, 0.0), 0.0, 22.0, 5.0, 0.5), 4)
	gl.scale_all(Vector2(1.0 / 30.0, 1.0 / 10.0))
	gl.bake(ts)
	_ml[ML_GLOW] = gl
	# 균열 2 모양(번짐 THREAT 2px · 심 HI/CORE 1px)
	for ci in 2:
		var cm: Mesh2 = Mesh2.new()
		var src: PackedVector2Array = _crack_a if ci == 0 else _crack_b
		for qd in 6:
			var b: int = qd * 4
			cm.add_poly(PackedVector2Array([src[b], src[b + 1], src[b + 2], src[b + 3]]), 2 if qd < 3 else 3)
		cm.bake(ts)
		_ml[ML_CRACK_A if ci == 0 else ML_CRACK_B] = cm
		# 균열 밑 불빛: 같은 금을 넓게(폭 11px · 5px) 주황 숯불로 — 몸 층이라 자홍 금 아래로 비친다
		var em: Mesh2 = Mesh2.new()
		var line: PackedVector2Array = _pv([-5, -21, 2, -9, -3, 3, 5, 16]) if ci == 0 else _pv([2, -17, -4, -5, 3, 6, -3, 20])
		em.add_stroke(line, 5.5, P_LINE)
		em.add_stroke(line, 3.0, P_RIM)
		em.bake(_skins)
		_ml[ML_EMBER_A if ci == 0 else ML_EMBER_B] = em


# ─── 찾기 ───────────────────────────────────────────────────────────────

func _dragon() -> Node:
	var em: Node = Game.enemies
	if em == null or not is_instance_valid(em):
		return null
	return em.get_node_or_null(^"Bigs/Dragon")


func _player_pos() -> Vector2:
	var p: Node2D = Game.player
	if p == null or not is_instance_valid(p):
		return Vector2.INF
	var rp: Variant = p.get(&"render_pos")
	return rp if rp is Vector2 else p.global_position


# ─── 프레임 ─────────────────────────────────────────────────────────────

func _process(_delta: float) -> void:
	var t0: int = Time.get_ticks_usec()
	_t = Game.anim_time()
	_fdt = clampf(_t - _t_last, 0.0, 0.1)
	_t_last = _t
	_begin()
	var drew: bool = false
	var d: Node = _dragon()
	_has_black = false
	if d != null:
		_seen_dragon = true
		drew = _build_black(d)
	elif _seen_dragon:
		_seen_dragon = false
		if not _cine:
			_white_t = -1.0
		_head_gone = false
		_dead = false
		_burn = 0.0
		_log_perf(true)
	if _white_t >= 0.0 and _white_o.x < INF and not _has_black:
		_build_white()
		drew = true
	else:
		_white_head = Vector2.INF
	if _step_fx():
		drew = true
	_end()
	z_index = 3 if (_white_t >= 0.0 and not _has_black) else BODY_Z   # 흰 용 차례의 불씨·재(흰 용 몸은 층 6 노드가 그린다)
	if drew or _drew_last:
		queue_redraw()
		_shadow.queue_redraw()
		_threat.queue_redraw()
		_popn.queue_redraw()
		_wln.queue_redraw()
		_sig.queue_redraw()
	_drew_last = drew
	if _has_black and _hole != null:
		_hole.sync_hole(_threat)
	if (drew or _has_black) and _bhole != null:
		_bhole.sync_hole(self)
	if _white_head.x < INF and _whole != null:
		_whole.sync_hole(_wln)
	var us: int = Time.get_ticks_usec() - t0 + _pf_us
	_pf_us = 0
	if drew:
		var ms: float = float(us) * 0.001
		stat_last_ms = ms
		_pf_sum += ms
		_pf_max = maxf(_pf_max, ms)
		_pf_n += 1
		if _pf_next < 0.0:
			_pf_next = Game.time_sec() + 120.0
		elif Game.time_sec() >= _pf_next:
			_log_perf(false)
			_pf_next = Game.time_sec() + 120.0


func _log_perf(final: bool) -> void:
	if _pf_n <= 0:
		return
	if Game.autotest:
		print("[dragon] perf render=%.3f/%.3f%s" % [_pf_sum / float(_pf_n), _pf_max, " (end)" if final else ""])
	if final:
		_pf_sum = 0.0
		_pf_max = 0.0
		_pf_n = 0
		_pf_next = -1.0


func _exit_tree() -> void:
	_log_perf(true)                                    # 판이 끝나 나갈 때(용이 아직 남아 있어도) 마지막 한 줄


## 계측 값(미리보기·통합 검사용): (평균 ms, 최대 ms, 프레임 수).
func perf_stats() -> Vector3:
	return Vector3(_pf_sum / float(maxi(1, _pf_n)), _pf_max, float(_pf_n))


## 읽기 전용(재설계 M5 통합 R-Q2): 등장 포효 틀(dragon_cinematics._roar_head_box)이 머리 그림 상자를 잰다.
## head_xform = 이번 프레임 머리 그림 변환(뒤집기·배율·하늘 띄움 포함, 아직 안 그렸으면 IDENTITY),
## head_scale = 이번 프레임 머리 배율(하늘 높이 포함), head_k = 데이터 머리 크기 배율(body.head_px[0] / HEAD_REF).
func head_xform() -> Transform2D:
	return _xf_head


func head_scale() -> float:
	return _hs


func head_k() -> float:
	return _head_k


func perf_reset() -> void:
	_pf_sum = 0.0
	_pf_max = 0.0
	_pf_n = 0


func _begin() -> void:
	_mb.begin()
	_mf.begin()
	_mx.begin()
	_rmn = 0
	_wh_on = false
	_gf.begin()
	_gt.begin()
	_xb.begin()
	_pb.begin()
	_anl = 0
	_tube_on = false
	_sh_on = false
	_gl_on = false
	_head_vis = false
	_fin_vis = false
	_mk_on = false
	_white_mode = false
	_rim_skip_si[0] = -9
	_rim_skip_si[1] = -9


func _end() -> void:
	for k in range(_rmn, _rmn_hi):
		_rmv[2 * k] = FAR
		_rmv[2 * k + 1] = FAR
	_rmn_hi = _rmn
	_gf.finish()
	_gt.finish()
	_xb.finish()
	_pb.finish()
	for k in range(_anl, _anl_hi):
		_av[2 * k] = FAR
		_av[2 * k + 1] = FAR
	_anl_hi = _anl


func _skin_for(fl: int) -> int:
	if fl == 1:
		return SK_FLASH
	if fl == 2:
		return SK_FLASH2
	return _body_skin


func _pal_for(fl: int) -> PackedColorArray:
	if fl == 0:
		return _pal
	return _pal_fl if fl == 1 else _pal_fl2


## 맞음 반짝임 단계: 0 없음 · 1 흰(0~1틱) · 2 밝은 테(2~3틱).
static func _flash_lv(gt: int, f: int) -> int:
	var age: int = gt - f
	if age < 0 or age >= 4:
		return 0
	return 1 if age < 2 else 2


# ─── 검은 용 ────────────────────────────────────────────────────────────

## 단계 피부(M5 반복 2 V): 전환 중간(흰 테가 흐르는 가운데)에 바뀐다.
func _fight_skin(in_tr: bool, tr_t: float, tr_to: int) -> int:
	var p: int = _ph
	if in_tr:
		p = tr_to if tr_t >= 0.5 else tr_to - 1
	return SK_SKY if p == 2 else (SK_FIRE if p == 3 else SK_INK)


func _build_black(d: Node) -> bool:
	_ph = int(d.call(&"phase"))
	if _ph >= 10:
		return false
	var a: float = Game.render_alpha
	var hp: Vector2 = (d.call(&"head_prev") as Vector2).lerp(d.call(&"head_pos") as Vector2, a)
	var hdir: Vector2 = d.call(&"head_dir") as Vector2
	if hdir.length_squared() < 0.0001:
		hdir = _hdir_last
	hdir = hdir.normalized()
	_hdir_last = hdir
	var hh: float = clampf(float(d.call(&"head_height")), 0.0, 1.0)
	# 하늘(P2 · 등장 하강): is_sky 동안은 바닥 높이 SKY_BASE 를 깔고(부드럽게) 그 위로 띄운다
	var sky_on: bool = bool(d.call(&"is_sky")) and _ph <= 3
	_sky_k = move_toward(_sky_k, 1.0 if sky_on else 0.0, 1.0 if _settle else _fdt * 2.5)
	hh = maxf(hh, SKY_BASE * _sky_k)
	var spc: PackedVector2Array = d.call(&"seg_pos") as PackedVector2Array
	var spp: PackedVector2Array = d.call(&"seg_prev") as PackedVector2Array
	var srd: PackedFloat32Array = d.call(&"seg_radius") as PackedFloat32Array
	var ft: PackedInt32Array = d.call(&"flash_ticks") as PackedInt32Array
	var pop: PackedByteArray = d.call(&"seg_popped") as PackedByteArray
	_est = 4
	_et = 1.0
	if _ph == 0:
		_est = int(d.call(&"entrance_stage"))
		_et = float(d.call(&"entrance_t"))
	var in_tr: bool = bool(d.call(&"in_transition"))
	var tr_t: float = float(d.call(&"transition_t")) if in_tr else 0.0
	var tr_to: int = int(d.call(&"transition_to")) if in_tr else 0
	var burning: bool = bool(d.call(&"is_burning"))
	var cracked: bool = bool(d.call(&"is_cracked"))
	_mouth = clampf(float(d.call(&"mouth_open")), 0.0, 1.0)
	var yq: Vector2 = d.call(&"yeouiju_pos") as Vector2
	var ych: float = float(d.call(&"yeouiju_charge"))
	_death_t = float(d.call(&"death_t"))
	if _ph == 9:
		_dead = true
		var dp: Vector2 = d.call(&"death_pos") as Vector2
		if dp.x < INF:
			_death_pos = dp
	# 예고 몸짓
	var charge_tell: bool = false
	var tail_tell: bool = false
	var coil: bool = false
	_breath_tell = false
	for slot in 2:
		var pid: StringName = d.call(&"pattern", slot) as StringName
		if pid == &"":
			continue
		var tl: float = float(d.call(&"pattern_tele_left", slot))
		if tl > 0.02 and (pid == &"dr_charge" or pid == &"dr_charge_breath"):
			charge_tell = true
		elif tl > 0.02 and pid == &"dr_tail_slam":
			tail_tell = true
		elif pid == &"dr_coil":
			coil = true
		if pid == &"dr_breath" or pid == &"dr_charge_breath":
			_breath_tell = true
	var kr: float = minf(1.0, _fdt * 14.0)
	_recoil += ((1.0 if charge_tell else 0.0) - _recoil) * kr
	_fin_flare += ((1.0 if tail_tell else 0.0) - _fin_flare) * kr
	# 부풂(갈기·흰 테)
	var fl: float = 0.0
	if _ph == 0 and _est == 3:
		fl = maxf(0.6, sin(clampf(_et, 0.0, 1.0) * PI))
	if in_tr:
		fl = maxf(fl, sin(clampf(tr_t, 0.0, 1.0) * PI))
	if coil:
		fl = maxf(fl, 0.45)
	if _t < _flare_until:
		fl = maxf(fl, clampf((_flare_until - _t) * 4.0, 0.0, 1.0))
	if _ph == 9 and _death_t >= 0.0 and _death_t < 0.6:
		fl = maxf(fl, 1.0 - _death_t / 0.6)
	_flare = fl
	# 균열 퍼짐(전환 2 → 머리부터 꼬리로)
	if cracked:
		_crack_spread = clampf(tr_t * 1.25, 0.0, 1.0) if (in_tr and tr_to == 3) else 1.0
	else:
		_crack_spread = 0.0
	# 처치: 타서 벗겨짐 + 흰 용(자동)
	if _ph == 9:
		if not _cine:
			_burn = clampf(_death_t / maxf(0.1, _d_head_burst), 0.0, 1.0)
			if _death_t >= _d_head_burst:
				_head_gone = true
			if _death_t >= _d_ascend_at and _death_pos.x < INF:
				if _white_t < 0.0 and _white_o.x == INF:
					_white_o = _white_origin(_death_pos)
				_white_t = (_death_t - _d_ascend_at) / _d_ascend_sec
		_body_skin = SK_FIRE if _burn < 0.33 else (SK_BURN1 if _burn < 0.66 else SK_BURN2)
	else:
		_body_skin = _fight_skin(in_tr, tr_t, tr_to)
		_burn = 0.0
		_head_gone = false
	_pal = _skins[_body_skin]
	# 몸 자홍 테: 싸우는 동안만(등장·전환·처치 중엔 닿아도 아프지 않다)
	_rim_on = _ph >= 1 and _ph <= 3 and not in_tr
	# 그리는 방향: 포효(등장 3단계) 동안 무당 쪽으로 고개를 돌린다(렌더만)
	var face_to: float = 1.0 if (_ph == 0 and (_est == 3 or (_est == 2 and _et > 0.75))) else 0.0
	_face_w = move_toward(_face_w, face_to, 1.0 if _settle else _fdt * FACE_RATE)
	var dd: Vector2 = hdir
	if _face_w > 0.001:
		var pl: Vector2 = _player_pos()
		if pl.x < INF and pl.distance_squared_to(hp) > 1.0:
			var pd: Vector2 = (pl - hp).normalized()
			var ww: float = _face_w * _face_w * (3.0 - 2.0 * _face_w)
			dd = hdir.slerp(pd, ww).normalized()
	# 처치 자세(M5 반복 2 리뷰 수정, 심사 4): 몸 쪽으로 접힌 목이 널빤지처럼 보였다 → 0.3초에 머리를 몸 반대쪽으로 펴고 앞 마디를 고른다(렌더만)
	_dead_w = smoothstep(0.0, 0.3, _death_t) if _ph == 9 else 0.0
	if _dead_w > 0.0 and spc.size() > 2:
		var away: Vector2 = hp - (spc[1] + spc[2]) * 0.5
		if away.length_squared() > 1.0 and dd.dot(away.normalized()) < 0.75:
			dd = dd.slerp(away.normalized(), _dead_w).normalized()
	_dd = dd
	_update_flip(dd)
	# 그림 위치: 하늘이면 위로 + 크게
	var lift: float = hh * SKY_LIFT_PX
	var scw: float = 1.0 + hh * SKY_SCALE
	var lv: Vector2 = Vector2(0.0, -lift)
	_hd_pos = hp + lv
	_hs = scw * _head_k
	var n_seg: int = mini(spc.size(), SEG_N)
	var n_alive: int = 0
	for k in n_seg:
		if k < pop.size() and pop[k] != 0:
			break
		var pc: Vector2 = spc[k]
		_sp[k] = (spp[k].lerp(pc, a) if k < spp.size() else pc) + lv
		_sr[k] = srd[k] if k < srd.size() else lerpf(28.0, 10.0, float(k) / 17.0)
		n_alive += 1
	if _dead_w > 0.0:
		_unfold(n_alive)
	elif _ph >= 1 and _ph <= 3:
		_undulate(n_alive)
	var gt: int = Game.game_tick
	var head_fl: int = _flash_lv(gt, ft[0]) if ft.size() > 0 else 0
	if _ph == 9 and _death_t >= _d_head_burst - 0.15 and _death_t < _d_head_burst:
		head_fl = 1                                                    # 머리 폭발 직전 흰 반짝
	var full_tail: bool = n_alive == SEG_N
	var shadow_only: bool = _ph == 0 and _est <= 1
	# 제어점 → 표본
	_controls(_hd_pos, dd, n_alive, scw, full_tail, ft, gt, head_fl)
	_samples(dd)
	_find_vis0()
	# 바닥 그림자(판정 자리)
	var shk: float = 0.95 - 0.35 * hh
	var sha: float = 0.5 * (1.0 - 0.4 * hh) + 0.2 * _sky_k                     # 하늘에 뜬 동안은 판정 자리가 또렷하게
	if shadow_only:
		shk = 0.6 + 0.8 * clampf(_et, 0.0, 1.0)
		sha = 0.5 * clampf(_et * 1.5, 0.0, 1.0)
	var body_vis: bool = n_alive > 0 or not _head_gone
	if body_vis and (_ph != 9 or _death_t < _d_head_burst):
		_emit_shadow(lift, shk, sha, hp, hdir)
		if cracked and _crack_spread > 0.0:
			_emit_firelight(n_alive)
	if shadow_only:
		_has_black = true
		return true
	if not body_vis:
		return false                                   # 다 터짐 + 머리 감춤 → 흰 용 차례
	_has_black = true
	if not _head_gone:
		_set_head(dd, head_fl)
	# ── 몸 층(z 2) ──
	if n_alive > 0:
		if full_tail:
			_set_fin(scw)
		_emit_tube()
		_emit_scales()
		if cracked and _crack_spread > 0.0:
			_emit_ember(n_alive)
		_emit_tufts(n_alive)
		_emit_legs(n_alive)
	if not _head_gone:
		_emit_mane(n_alive)
		_emit_whiskers()
		_emit_mouth()
	# ── 위협 층(7) ──
	if n_alive > 0:
		if _rim_on:
			_emit_rim()
		if cracked and _crack_spread > 0.0:
			_emit_cracks(n_alive, burning or _ph == 9)
	if not _head_gone:
		_emit_eye()
		if _breath_tell and _mouth > 0.25:
			_emit_mouth_glow()
	if yq.x < INF and _ph == 2:
		_emit_yeouiju(yq, ych)
	# ── 장식 불씨 ──
	if burning or (_ph == 9 and _burn > 0.0 and _burn < 1.0):
		# 리뷰 수정: P3 불씨 30/초(주황 장식이 자홍 위협 옆에서 위험처럼 읽혔다). 처치 때 타는 비늘은 55
		_spawn_embers(n_alive, ((30.0 if _ph != 9 else 55.0) if burning else 70.0), _ph == 9)
	_update_marker()
	return true


## 죽은 목 펴기: 앞 DEAD_FOLD 마디를 이웃 평균 쪽으로 몇 번 고른다(꺾인 곳이 둥글게). 터지는 자리(시뮬)와 몇 px 만 다르다.
const DEAD_FOLD: int = 9
const DEAD_PASS: int = 5
var _dead_w: float = 0.0


func _unfold(n: int) -> void:
	var m: int = mini(n - 1, DEAD_FOLD)
	for _p in DEAD_PASS:
		for k in m:
			var a: Vector2 = _hd_pos if k == 0 else _sp[k - 1]
			_sp[k] = _sp[k].lerp((a + _sp[k + 1]) * 0.5, 0.6 * _dead_w)


## 몸 물결(심사 8 — 곧게 뻗은 몸이 관처럼 보였다): 마디를 몸 옆으로 판정 반지름의 UND_K 만큼(앞 7px · 꼬리 3px) 흔든다. 자홍 테도 같은
## 표본을 쓰므로 그림과 테는 함께 움직인다. 머리 곁(0~3)은 작게.
const UND_K: float = 0.26


func _undulate(n: int) -> void:
	var prev: Vector2 = _hd_pos
	for k in n:
		var here: Vector2 = _sp[k]
		var tv: Vector2 = prev - here
		prev = here
		if tv.length_squared() < 1.0:
			continue
		tv = tv.normalized()
		var amp: float = _sr[k] * UND_K * clampf(float(k) / 4.0, 0.0, 1.0)
		_sp[k] = here + Vector2(-tv.y, tv.x) * (amp * sin(float(k) * 0.95 - _t * 2.2))


## 머리 뒤집기: 가는 쪽 x 부호(데드존 ±FLIP_DEAD)를 목표로 _flip_s 를 이어서 옮긴다. 세로 배율 = sin(_flip_s·π/2).
func _update_flip(dd: Vector2) -> void:
	if dd.x > FLIP_DEAD:
		_flip_to = 1.0
	elif dd.x < -FLIP_DEAD:
		_flip_to = -1.0
	_flip_s = move_toward(_flip_s, _flip_to, 2.0 if _settle else _fdt * FLIP_RATE)
	# 가운데(|sin| < FLIP_MIN_FY)는 건너뛴다: 납작(−0.42) → 반대쪽 납작(+0.42) 한 프레임에. 0 근처를 지나면
	# 머리가 옆으로 선 한 줄(약 7프레임)로 보였다(M4 반복 2 심사 11 — it2_flip_strip 3번 장).
	var f: float = sin(_flip_s * PI * 0.5)
	if _flip_s == 0.0:
		_fy = FLIP_MIN_FY * signf(_flip_to)
	else:
		_fy = signf(f) * maxf(absf(f), FLIP_MIN_FY)
	_settle = false


## 제어점: [0] 목(머리 판정 중심 조금 뒤) · [1+k] 마디 k · [마지막] 꼬리 끝(꼬리가 다 있을 때).
func _controls(head: Vector2, hdir: Vector2, n_alive: int, scw: float, full_tail: bool, ft: PackedInt32Array, gt: int, head_fl: int) -> void:
	var breath: float = 1.0
	_cp[0] = head - hdir * NECK_BACK * scw
	var r0: float = _sr[0] if n_alive > 0 else 24.0
	_cw[0] = r0 * scw * 0.86
	_cfl[0] = head_fl
	for k in n_alive:
		breath = 1.0 + BREATHE * sin(_t * 2.4 - float(k) * 0.5)
		_cp[1 + k] = _sp[k]
		_cw[1 + k] = _sr[k] * scw * breath
		var f: int = ft[1 + k] if 1 + k < ft.size() else -100000
		_cfl[1 + k] = _flash_lv(gt, f)
	var nc: int = 1 + n_alive
	if full_tail and n_alive >= 2:
		var last: Vector2 = _sp[n_alive - 1]
		var bk: Vector2 = last - _sp[n_alive - 2]
		bk = bk.normalized() if bk.length_squared() > 0.01 else -hdir
		_cp[nc] = last + bk * _sr[n_alive - 1] * scw * 1.25
		_cw[nc] = 2.0
		_cfl[nc] = _cfl[nc - 1]
		nc += 1
	_nc = nc


func _samples(hdir: Vector2) -> void:
	var nc: int = _nc
	if nc < 2:
		_ns = 0
		return
	var ns: int = 2 * nc - 1
	for j in nc:
		_q[2 * j] = _cp[j]
		_qw[2 * j] = _cw[j]
		_qfl[2 * j] = _cfl[j]
	for j in nc - 1:
		var p0: Vector2 = _cp[j - 1] if j > 0 else _cp[0] * 2.0 - _cp[1]
		var p3: Vector2 = _cp[j + 2] if j + 2 < nc else _cp[nc - 1] * 2.0 - _cp[nc - 2]
		_q[2 * j + 1] = ((_cp[j] + _cp[j + 1]) * 9.0 - (p0 + p3)) * 0.0625
		_qw[2 * j + 1] = (_cw[j] + _cw[j + 1]) * 0.5
		_qfl[2 * j + 1] = maxi(_cfl[j], _cfl[j + 1])
	var tprev: Vector2 = hdir
	for i in ns:
		var tv: Vector2
		if i == 0:
			tv = hdir
		elif i == ns - 1:
			tv = _q[i - 1] - _q[i]
		else:
			tv = _q[i - 1] - _q[i + 1]
		if tv.length_squared() < 0.0001:
			tv = tprev
		tv = tv.normalized()
		tprev = tv
		_qt[i] = tv
		_qn[i] = Vector2(-tv.y, tv.x)
	_ns = ns


## 머리 그림이 덮는 표본(머리 중심에서 HEAD_COVER·배율 안) 다음 첫 표본.
func _find_vis0() -> void:
	_i_vis0 = 0
	if _head_gone:
		return
	var r: float = HEAD_COVER * _hs
	var r2: float = r * r
	var i: int = 0
	while i < _ns - 1 and _q[i].distance_squared_to(_hd_pos) < r2:
		i += 1
	_i_vis0 = i


# ─── 몸통 ───────────────────────────────────────────────────────────────

func _emit_tube() -> void:
	var ns: int = _ns
	if ns < 2:
		return
	_tube_on = true
	var flare_band: float = -1.0
	if _flare > 0.05 and not _white_mode:
		flare_band = fposmod(_t * 1.6, 1.4) - 0.2              # 흰 테가 머리 → 꼬리로 흐름
	var rim_w: Color = _skins[SK_WHITE][P_HI]
	for i in NS_MAX:
		var ii: int = mini(i, ns - 1)
		var q: Vector2 = _q[ii]
		var n: Vector2 = _qn[ii]
		var w: float = _qw[ii]
		var pal: PackedColorArray = _pal_for(_qfl[ii])
		var ny: float = n.y
		var aa: float = absf(ny)
		var wi: float = maxf(w - 1.0, 0.5)
		var fb: float = 0.38 * aa
		var fs: float = 0.26 * aa
		var cl: Color
		var cr: Color
		var fl: float
		var fr: float
		if ny >= 0.0:
			cl = pal[P_SHADE]
			fl = fs
			cr = pal[P_BELLY]
			fr = fb
		else:
			cl = pal[P_BELLY]
			fl = fb
			cr = pal[P_SHADE]
			fr = fs
		var rim: Color = pal[P_RIM]
		if flare_band > -0.5:
			var u: float = float(ii) / float(maxi(1, ns - 1))
			var kk: float = clampf(1.0 - absf(u - flare_band) * 5.0, 0.0, 1.0) * _flare
			if kk > 0.0:
				rim = rim.lerp(rim_w, kk)
		var b: int = i * TUBE_V
		var top2: float = aa if _body_skin == SK_SKY and w > 5.0 else 0.0      # 하늘: 위쪽 달빛 테 2px(땅의 용과 다르게)
		var xl: float = -wi + 2.0 * wi * fl
		var xr: float = wi - 2.0 * wi * fr
		_uv[b] = q - n * (w + 1.0)
		_uv[b + 1] = q + n * (w + 1.0)
		_uv[b + 2] = q - n * w
		_uv[b + 3] = q + n * w
		_uv[b + 4] = q - n * (wi - (top2 if ny >= 0.0 else 0.0))
		_uv[b + 5] = q + n * xl
		_uv[b + 6] = _uv[b + 5]
		_uv[b + 7] = q + n * xr
		_uv[b + 8] = _uv[b + 7]
		_uv[b + 9] = q + n * (wi - (top2 if ny < 0.0 else 0.0))
		var co: Color = pal[P_OUT]
		var cb: Color = pal[P_BASE]
		_uc[b] = co
		_uc[b + 1] = co
		_uc[b + 2] = rim
		_uc[b + 3] = rim
		_uc[b + 4] = cl
		_uc[b + 5] = cl
		_uc[b + 6] = cb
		_uc[b + 7] = cb
		_uc[b + 8] = cr
		_uc[b + 9] = cr


## 비늘: 기와처럼 겹친 비늘 끝선(V 자, 꼬리 쪽으로 뾰족) 1px — 가운데 띠(등 그늘과 배 띠 사이)에 엇갈려 1~2 줄.
## 배 띠에는 가로줄을 긋지 않는다(마디 줄처럼 보여 지네로 읽혔다 — 반복 1 판정).
func _emit_scales() -> void:
	var ns: int = _ns
	for i in range(maxi(2, _i_vis0), ns - 2):
		var q: Vector2 = _q[i]
		var tv: Vector2 = _qt[i]
		var n: Vector2 = _qn[i]
		var w: float = _qw[i]
		if w < 7.0:
			continue
		var pal: PackedColorArray = _pal_for(_qfl[i])
		var ny: float = n.y
		var aa: float = absf(ny)
		var wi: float = maxf(w - 1.0, 0.5)
		var sg: float = 1.0 if ny >= 0.0 else -1.0
		var s_up: float = -wi + 2.0 * wi * 0.26 * aa
		var s_dn: float = wi - 2.0 * wi * 0.38 * aa
		var lo: float = s_up if sg > 0.0 else -s_dn
		var hi: float = s_dn if sg > 0.0 else -s_up
		var c: float = (lo + hi) * 0.5
		var hs: float = (hi - lo) * 0.5 - 2.0
		if hs < 3.0:
			continue
		var nsc: int = 2 if hs >= 8.0 else 1
		var cell: float = 2.0 * hs / float(nsc)
		var sw: float = cell * 0.46
		var sd: float = minf(5.5, 2.5 + w * 0.12)
		var off: float = cell * 0.5 if (i & 1) == 1 else 0.0
		var col: Color = pal[P_LINE]
		for j in nsc:
			var y: float = -hs + cell * (float(j) + 0.5) + off
			if y > hs:
				y -= 2.0 * hs
			var pr: Vector2 = q + n * (c + y)
			var pb: Vector2 = pr - tv * sd
			_line_a(pr - n * sw, pb, col)
			_line_a(pb, pr + n * sw, col)


func _line_a(a: Vector2, b: Vector2, col: Color) -> void:
	if _anl >= LA_N:
		return
	var k: int = _anl * 2
	_av[k] = (a + H).floor() + H
	_av[k + 1] = (b + H).floor() + H
	_ac[_anl] = col
	_anl += 1


## 등 먹 불꽃: TUFT_SEG 마디의 등(화면 위쪽) 가장자리에서 뒤·위로 서는 작은 먹 불꽃(회청 테, 캐시 메시). 몸이 세로로 설수록 작게(옆이 바뀌는 곳).
func _emit_tufts(n_alive: int) -> void:
	var cf: float = (1.0 + 0.25 * _flare) * (1.0 - 0.5 * _burn)
	for j in range(TUFT_SEG.size() - 1, -1, -1):
		var k: int = TUFT_SEG[j]
		if k >= n_alive:
			continue
		var si: int = 2 * (1 + k)
		if si >= _ns - 1:
			continue
		var w: float = _qw[si]
		if w < 5.0:
			continue
		var n: Vector2 = _qn[si]
		var m: Vector2 = n if n.y < 0.0 else -n
		var big: float = clampf(_sr[k] / 24.0, 0.45, 1.0)
		var vk: float = (0.3 + 0.7 * absf(n.y)) * cf
		var ln: float = (10.0 + 9.0 * big) * vk
		if ln < 3.0:
			continue
		var base: Vector2 = _q[si] + m * (w * 0.8)
		var dirv: Vector2 = (-_qt[si] * 0.8 + m * 0.62).normalized().rotated(sin(_t * 3.6 - float(k) * 0.7) * 0.1)
		_mf.add(ML_TUFT, _skin_for(_qfl[si]), dirv * ln, Vector2(-dirv.y, dirv.x) * ((6.0 + 4.0 * big) * vk), base)


## 목 갈기: 마디 0~3 등(머리 위쪽 = 머리 뒤집기 부호를 따름)에서 뒤로 흐르는 먹 불꽃 7 올(캐시 메시) + 안쪽 자홍 빛(위협 층, 작게).
## 머리를 뒤집는 동안(|_fy| 작음) 짧아졌다가 반대쪽에서 다시 자란다(한 프레임 튐 없음).
func _emit_mane(n_alive: int) -> void:
	var cf: float = (1.0 + 0.45 * _flare + 0.15 * _recoil) * (1.0 - 0.45 * _burn) * absf(_fy) * _hs
	if cf < 0.05:
		return
	var sgn: float = 1.0 if _fy >= 0.0 else -1.0
	var last: int = mini(MANE_S1, mini(_ns - 2, 2 * n_alive))
	var r2: float = (HEAD_COVER * _hs) * (HEAD_COVER * _hs)
	var gsk: int = 1 if _flare >= 0.5 else 0
	var k1: float = 1.0 - _burn
	for si in range(last, MANE_S0 - 1, -1):
		var u: float = float(si - MANE_S0) / float(MANE_S1 - MANE_S0)
		var w: float = _qw[si]
		var top: Vector2 = -_qn[si] * sgn
		var base: Vector2 = _q[si] + top * (w * 0.55)
		var sway: float = sin(_t * 4.4 - float(si) * 0.8) * 0.12
		var dirv: Vector2 = (-_qt[si] + top * 0.62).normalized().rotated(sway * sgn)
		var big: float = 1.0 if (si & 1) == 1 else 0.72
		var ln: float = lerpf(28.0, 17.0, u) * big * cf
		if ln < 2.0:
			continue
		var wd: float = lerpf(12.0, 8.0, u) * big * (0.8 + 0.2 * absf(_fy)) * _hs * (1.0 + 0.2 * _flare)
		var nx: Vector2 = Vector2(-dirv.y, dirv.x)
		_mf.add(ML_LOCK, _skin_for(_qfl[si]), dirv * ln, nx * wd, base)
		# 안쪽 빛: 머리 그림 밖에서만(위협 층은 머리 위에 그려지므로) — 다발 가운데 결(같은 물결, 가늘게)
		if not _white_mode and ln >= 8.0 and k1 > 0.05:
			var cb: Vector2 = base + dirv * (ln * 0.1)
			if cb.distance_squared_to(_hd_pos) > r2:
				_mx.add(ML_GLOW, gsk, dirv * (ln * 0.7 * k1), nx * (wd * 0.32 * k1), cb)


# ─── 다리 ───────────────────────────────────────────────────────────────

## 다리 4(마디 4·12 좌우): 배(화면 아래) 쪽 다리는 몸 앞(_gf), 등 쪽 다리는 몸 뒤(_gb, 어둡게).
## 어깨 → 팔꿈치(옆·뒤, 먹 불꽃) → 손목(앞으로 꺾임) → 발톱 4. 헤엄치듯 번갈아 젓는다.
func _emit_legs(n_alive: int) -> void:
	for pair in 2:
		var k: int = LEG_SEG[pair]
		if k >= n_alive:
			continue
		var si: int = 2 * (1 + k)
		if si >= _ns - 1:
			continue
		var ny: float = _qn[si].y
		if absf(ny) > 0.25:
			_leg_side[pair] = 1.0 if ny > 0.0 else -1.0
		var near_n: Vector2 = _qn[si] * _leg_side[pair]
		var ph0: float = _t * 4.4 + (PI if pair == 1 else 0.0)
		_leg(_mb, si, -near_n, ph0 + PI, true)
		_leg(_mf, si, near_n, ph0, false)
		_rim_skip_si[pair] = si
		_rim_skip_sg[pair] = _leg_side[pair]


## 다리 하나 = 캐시 메시 2(위팔 + 팔꿈치 먹 불꽃 / 아래팔 + 발톱 4). 로컬 x = 뼈 방향, y = 꼬리 쪽(발톱·불꽃이 뒤로 휨).
func _leg(lst: MeshList, si: int, nrm: Vector2, ph: float, far: bool) -> void:
	var q: Vector2 = _q[si]
	var tq: Vector2 = _qt[si]
	var w: float = _qw[si]
	var sk: int = _skin_for(_qfl[si])
	var sz: float = clampf(w / 20.0, 0.85, 1.35)
	var a0: Vector2 = q + nrm * (w * 0.74) + tq * (2.0 * sz)      # 어깨 = 몸 테(다리 전체가 몸 밖 바닥 위로 나와 읽히게 — 반복 2)
	var ang1: float = 0.32 + 0.36 * sin(ph)                     # 위팔: 바깥(0)에서 뒤(+)로 젓기
	var d1: Vector2 = nrm * cos(ang1) - tq * sin(ang1)
	var y1: Vector2 = Vector2(-d1.y, d1.x)
	if y1.dot(tq) > 0.0:
		y1 = -y1
	var kn: Vector2 = a0 + d1 * (LEG_UP_LEN * sz)
	var ang2: float = -0.78 + 0.4 * cos(ph)                     # 아래팔: 앞(−)으로 꺾임
	var d2: Vector2 = nrm * cos(ang2) - tq * sin(ang2)
	var y2: Vector2 = Vector2(-d2.y, d2.x)
	if y2.dot(tq) > 0.0:
		y2 = -y2
	lst.add(ML_LEG_UP_F if far else ML_LEG_UP, sk, d1 * sz, y1 * sz, a0)
	lst.add(ML_LEG_LO_F if far else ML_LEG_LO, sk, d2 * sz, y2 * sz, kn)


# ─── 머리 ───────────────────────────────────────────────────────────────

func _set_head(dd: Vector2, head_fl: int) -> void:
	_head_vis = true
	var o: Vector2 = _hd_pos
	if _recoil > 0.01:
		o -= dd * (RECOIL_PX * _recoil)
		var trem: float = 1.0 if (Game.anim_tick() & 2) == 0 else -1.0
		o += Vector2(-dd.y, dd.x) * (trem * _recoil)
	var hs: float = _hs
	_xf_head = Transform2D(dd * hs, Vector2(-dd.y, dd.x) * (hs * _fy), o.round())
	var th: float = JAW_REST + _mouth * JAW_OPEN
	if _mouth > 0.5:
		th += sin(_t * 40.0) * 0.03 * _mouth                  # 숨결·포효 떨림
	_xf_up = _rot_about(_xf_head, HINGE, -th * SNOUT_SHARE)
	_xf_lo = _rot_about(_xf_head, HINGE, th * (1.0 - SNOUT_SHARE))
	_head_skin = SK_FLASH if head_fl == 1 else (SK_FLASH2 if head_fl == 2 else _body_skin)


static func _rot_about(xf: Transform2D, hg: Vector2, phi: float) -> Transform2D:
	var c: float = cos(phi)
	var s: float = sin(phi)
	var ax: Vector2 = xf.x * c + xf.y * s
	var ay: Vector2 = -xf.x * s + xf.y * c
	var o: Vector2 = xf.origin + xf.x * hg.x + xf.y * hg.y - (ax * hg.x + ay * hg.y)
	return Transform2D(ax, ay, o)


## 수염 2(2px, 끝 1px): 조종점을 캣멀롬으로 잇고(고정 개수 표본 → draw_polyline), 끝으로 갈수록 크게 흔들린다.
## 먼 수염은 머리 뒤(어둡게), 가까운 수염은 머리 앞.
func _emit_whiskers() -> void:
	var pal: PackedColorArray = _skins[_head_skin]
	_whf_c = C_GOLD_DK if _white_mode else pal[P_RIM]
	_whn_c = C_GOLD if _white_mode else pal[P_WHISK]
	_whisker(_wh_far, false, 1.6)
	_whisker(_wh_near, true, 0.0)
	_wh_on = true


func _whisker(cpl: PackedVector2Array, near: bool, ph: float) -> void:
	var n: int = cpl.size()
	# 조종점(월드): [0]·[1] 은 윗턱을 따라, 나머지는 머리를 따라 + 흔들림
	for j in n:
		var lp: Vector2 = cpl[j]
		if j > 0:
			var fj: float = float(j)
			lp += Vector2(sin(_t * 2.1 + fj * 0.7 + ph) * fj * 0.7, sin(_t * 3.0 + fj * 0.9 + ph) * fj * 1.3)
		_wk[j] = _xf_up * lp if j < 2 else _xf_head * lp
	var idx: int = 0
	for j in n - 1:
		var p0: Vector2 = _wk[j - 1] if j > 0 else _wk[0] * 2.0 - _wk[1]
		var p1: Vector2 = _wk[j]
		var p2: Vector2 = _wk[j + 1]
		var p3: Vector2 = _wk[j + 2] if j + 2 < n else _wk[n - 1] * 2.0 - _wk[n - 2]
		var c1: Vector2 = (p2 - p0) * 0.5
		var c2: Vector2 = p0 - p1 * 2.5 + p2 * 2.0 - p3 * 0.5
		var c3: Vector2 = (p1 - p2) * 1.5 + (p3 - p0) * 0.5
		for st in 3:
			var u: float = float(st) / 3.0
			_wput(near, idx, p1 + (c1 + (c2 + c3 * u) * u) * u)
			idx += 1
	_wput(near, idx, _wk[n - 1])


func _wput(near: bool, idx: int, pt: Vector2) -> void:
	if near:
		if idx < WH_NA:
			_whn_a[idx] = pt
		if idx >= WH_NA - 1 and idx - WH_NA + 1 < _whn_b.size():
			_whn_b[idx - WH_NA + 1] = pt
	else:
		if idx < WH_FA:
			_whf_a[idx] = pt
		if idx >= WH_FA - 1 and idx - WH_FA + 1 < _whf_b.size():
			_whf_b[idx - WH_FA + 1] = pt


## 입 안: 경첩 → 윗입술 끝 → 아랫입술 끝(먹자주). 윗턱·아랫턱이 위에 그려져 벌린 틈만 보인다.
func _emit_mouth() -> void:
	var pal: PackedColorArray = _skins[_head_skin]
	var a: Vector2 = _xf_head * Vector2(0.0, 5.0)
	var b: Vector2 = _xf_up * Vector2(66.0, 3.0)
	var c: Vector2 = _xf_lo * Vector2(62.0, 7.0)
	var m: Vector2 = (_xf_up * Vector2(36.0, 4.0) + _xf_lo * Vector2(36.0, 7.0)) * 0.5
	_gf.tri(a, b, m, pal[P_MOUTH])
	_gf.tri(a, m, c, pal[P_MOUTH])
	_gf.tri(m, b, c, pal[P_MOUTH])


## 눈(위협 층): 먹자홍 테 → 자홍 홍채 → 세로 동공(먹자홍) → 흰 눈빛 2px. 흰 용이면 금빛 눈(_gt).
func _emit_eye() -> void:
	var xf: Transform2D = _xf_head
	if _white_mode:
		_gt.put(_eye, _eye_tri, xf.origin, xf.x, xf.y, C_GOLD_EYE)
		return
	var hot: bool = _recoil > 0.3 or _flare > 0.5 or _breath_tell
	var k1: float = 1.0 - 0.6 * _burn
	_xb.put(_eye_o, _eye_tri, xf.origin, xf.x, xf.y, K.THREAT_DARK)
	_xb.put(_eye, _eye_tri, xf.origin, xf.x, xf.y, (K.THREAT_HI if hot else K.THREAT).lerp(K.THREAT_MID, 1.0 - k1))
	var p0: Vector2 = xf * Vector2(8.0, -26.0)
	var p1: Vector2 = xf * Vector2(8.0, -20.0)
	_xb.limb(p0, p1, 0.8, 0.8, K.THREAT_DARK)
	var gp: Vector2 = (xf * Vector2(11.0, -24.5)).floor()
	_xb.quad(gp, gp + Vector2(2, 0), gp + Vector2(2, 2), gp + Vector2(0, 2), K.THREAT_CORE)


## 몸 외곽 자홍 1px 테(위협 층): "닿으면 아프다" — 덩어리 없이 테두리만. 머리 그림 안·가까운 다리 어깨·목 갈기 쪽은 건너뛴다.
func _emit_rim() -> void:
	var ns: int = _ns
	if ns < 4:
		return
	var sgn: float = 1.0 if _fy >= 0.0 else -1.0
	for side in 2:
		var sg: float = -1.0 if side == 0 else 1.0
		for i in range(maxi(_i_vis0, RIM_S0), ns - 2):
			var w1: float = _qw[i + 1]
			if w1 < 3.0:
				break
			if i <= MANE_S1 and -sg * sgn > 0.0:
				continue                                                      # 목 갈기 쪽(머리 위쪽)
			var skip: bool = false
			for p in 2:
				var ss: int = _rim_skip_si[p]
				if ss >= 0 and (i == ss or i == ss - 1) and sg * _rim_skip_sg[p] > 0.0:
					skip = true
			if skip:
				continue
			var w0: float = _qw[i]
			var n0: Vector2 = _qn[i] * sg
			var n1: Vector2 = _qn[i + 1] * sg
			var fl: int = maxi(_qfl[i], _qfl[i + 1])
			if _rmn >= RIM_N:
				return
			var col: Color = K.THREAT_MID if fl == 0 else (K.THREAT_CORE if fl == 1 else K.THREAT_HI)
			# M5 반복 2 V: 먹 외곽 자리(바깥 1px)에 — 안쪽의 찬 테가 가려지지 않게(자홍 1px | 찬 테 1px | 검은 몸)
			_rmv[2 * _rmn] = (_q[i] + n0 * (w0 + 0.5)).floor() + H
			_rmv[2 * _rmn + 1] = (_q[i + 1] + n1 * (w1 + 0.5)).floor() + H
			_rmc[_rmn] = col
			_rmn += 1


## 숨결 예고 동안 입 안 자홍 빛(예고의 일부). 포효·처치 때 벌린 입은 먹자주 그대로.
func _emit_mouth_glow() -> void:
	var m: float = clampf(_mouth, 0.0, 1.0)
	var c: Vector2 = (_xf_up * Vector2(40.0, 4.0) + _xf_lo * Vector2(40.0, 7.0)) * 0.5
	var r: float = (2.5 + 4.0 * m) * _hs
	_xb.disc(_u_circle, c, r + 1.0, K.THREAT_DARK)
	_xb.disc(_u_circle, c, r, K.THREAT_MID)
	_xb.disc(_u_circle, c, r * 0.6, K.THREAT)
	_xb.disc(_u_circle, c, r * 0.28, K.THREAT_CORE)


# ─── 꼬리 지느러미 ──────────────────────────────────────────────────────

func _set_fin(scw: float) -> void:
	var i: int = _ns - 1
	if i < 1:
		return
	var back: Vector2 = -_qt[i]
	var ang: float = sin(_t * 3.0) * 0.16
	back = back.rotated(ang)
	var fs: float = scw * clampf(_sr[SEG_N - 1] / 10.0, 0.7, 1.6) * (1.0 + 0.3 * _fin_flare)
	var o: Vector2 = _q[i] - back * 3.0
	_xf_fin = Transform2D(back * fs, Vector2(-back.y, back.x) * fs, o.round())
	_fin_vis = true


# ─── 그림자(z −1) ───────────────────────────────────────────────────────

func _emit_shadow(lift: float, shk: float, alpha: float, head_true: Vector2, hdir: Vector2) -> void:
	_sh_on = true
	var col: Color = Color(C_SHADOW.r, C_SHADOW.g, C_SHADOW.b, alpha)
	var ns: int = _ns
	# 머리 그림자 타원과 겹쳐 두 겹으로 진해지지 않게, 띠는 타원 밖 표본부터 시작한다(앞쪽은 그 표본에 접는다)
	var i0: int = 0
	if not _head_gone:
		var hr: float = 34.0 * shk
		while i0 < ns - 1 and (_q[i0] - Vector2(0.0, -lift)).distance_squared_to(head_true) < hr * hr:
			i0 += 1
	for i in NS_MAX:
		var ii: int = clampi(i, i0, maxi(0, ns - 1))
		var w: float = _qw[ii] * shk
		var n: Vector2 = _qn[ii]
		var c: Vector2 = _q[ii] + Vector2(0.0, lift + _qw[ii] * 0.3)
		var e: Vector2 = Vector2(n.x, n.y * 0.55) * w
		if ns < 2:
			e = Vector2.ZERO
		_sv[2 * i] = c - e
		_sv[2 * i + 1] = c + e
		_sc[2 * i] = col
		_sc[2 * i + 1] = col
	var hc: int = NS_MAX * 2
	var hcen: Vector2 = head_true + hdir * 8.0 + Vector2(0.0, 16.0)
	var rx: float = 48.0 * shk
	var ry: float = 20.0 * shk
	if _head_gone:
		rx = 0.0
		ry = 0.0
	_sv[hc] = hcen
	_sc[hc] = col
	for k in 13:
		var u: Vector2 = _u_c13[k]
		_sv[hc + 1 + k] = hcen + Vector2(u.x * rx, u.y * ry)
		_sc[hc + 1 + k] = col


## 불빛(P3): 몸 둘레 바닥에 번지는 숯불빛(그림자 밑) — 몸 폭의 1.9배 띠, 가운데만 밝고 가장자리 0. 불의 단계가 한눈에 읽히게.
func _emit_firelight(n_alive: int) -> void:
	var ns: int = _ns
	if ns < 2 or n_alive < 2:
		return
	_gl_on = true
	var a: float = (0.30 + 0.05 * sin(_t * 5.0)) * _crack_spread * (1.0 - _burn)
	var c1: Color = Color(C_FIRE_GLOW, a)
	var c0: Color = Color(C_FIRE_GLOW, 0.0)
	for i in NS_MAX:
		var ii: int = mini(i, ns - 1)
		var w: float = _qw[ii] * 1.1 + 22.0
		var e: Vector2 = _qn[ii] * w
		var c: Vector2 = _q[ii] + Vector2(0.0, _qw[ii] * 0.3)
		_gv[3 * i] = c - e
		_gv[3 * i + 1] = c
		_gv[3 * i + 2] = c + e
		_gc[3 * i] = c0
		_gc[3 * i + 1] = c1
		_gc[3 * i + 2] = c0


# ─── 위협 층(자홍) ──────────────────────────────────────────────────────

## 균열(전환 2 부터): 마디마다 비스듬히 가로지르는 꺾인 금 하나(번짐 자홍 4px + 밝은 심 1px, 캐시 메시 2 모양 번갈아).
## 머리부터 _crack_spread 만큼(머리 그림 안 마디는 건너뜀). 불탈 때(P3·처치)는 심이 흰 자홍으로 깜박인다.
func _emit_cracks(n_alive: int, hot: bool) -> void:
	var sk: int = 1 if (hot and sin(_t * 9.0) > -0.2) else 0
	for k in range(1, n_alive):
		if float(k) / float(SEG_N) > _crack_spread:
			break
		var si: int = 2 * (1 + k)
		if si >= _ns:
			break
		if si <= _i_vis0:
			continue
		var w: float = _qw[si]
		if w < 6.0:
			continue
		var n: Vector2 = _qn[si]
		var m: Vector2 = n if n.y >= 0.0 else -n
		var sc: float = clampf(w / 28.0, 0.4, 1.25)
		_mx.add(ML_CRACK_A if (k & 1) == 0 else ML_CRACK_B, sk, -_qt[si] * sc, m * sc, _q[si])


## 균열 밑 불빛(몸 층): 균열과 같은 자리·같은 퍼짐, 숯불처럼 천천히 숨쉬는 주황(자홍 아님 — 몸 안의 불).
func _emit_ember(n_alive: int) -> void:
	for k in range(1, n_alive):
		if float(k) / float(SEG_N) > _crack_spread:
			break
		var si: int = 2 * (1 + k)
		if si >= _ns:
			break
		if si <= _i_vis0:
			continue
		var w: float = _qw[si]
		if w < 6.0:
			continue
		var n: Vector2 = _qn[si]
		var m: Vector2 = n if n.y >= 0.0 else -n
		var sc: float = clampf(w / 28.0, 0.4, 1.25) * 0.86
		_mf.add(ML_EMBER_A if (k & 1) == 0 else ML_EMBER_B, SK_FIRE, -_qt[si] * (sc * (1.25 + 0.2 * sin(_t * 3.0 - float(k) * 0.6))), m * sc, _q[si])


## 여의주(P2): 먹자홍 테 → 자홍 → 밝은 자홍 → 흰 심 + 둘레 불꽃 3(돎). 압박(charge)만큼 크고 빠르게 맥동.
func _emit_yeouiju(c: Vector2, charge: float) -> void:
	var ch: float = clampf(charge, 0.0, 1.0)
	var r: float = 6.0 + 4.0 * ch + sin(_t * (4.0 + 4.0 * ch)) * 0.8
	var cc: Vector2 = c.round()
	for j in 3:
		var a: float = _t * (2.2 + 2.0 * ch) + TAU * float(j) / 3.0
		var u: Vector2 = Vector2(cos(a), sin(a))
		var tg: Vector2 = Vector2(-u.y, u.x)
		_xb.tuft(_u_flame, _u_flame_tri, cc + u * (r * 0.7), (tg * 0.8 - u * 0.2).normalized(), r * 1.25, r * 0.7, K.THREAT_DARK, K.THREAT)
	_xb.disc(_u_circle, cc, r + 1.0, K.THREAT_DARK)
	_xb.disc(_u_circle, cc, r, K.THREAT)
	_xb.disc(_u_circle, cc, r * 0.68, K.THREAT_HI)
	_xb.disc(_u_circle, cc + Vector2(-0.15, -0.2) * r, r * 0.34, K.THREAT_CORE)


# ─── 연출(불씨·팡) ──────────────────────────────────────────────────────

## 불씨·재 조각·팡을 진행하고 버퍼에 넣는다. 그릴 것이 있으면 true.
func _step_fx() -> bool:
	var any: bool = false
	var dt: float = _fdt
	# 불씨·재(고정 자리: 꺼진 불씨는 한 번만 화면 밖으로, 색은 상태가 바뀔 때만)
	_emb_any = false
	for k in EMB_N:
		var vb: int = k * 8
		if _emb_l[k] > 0.0:
			_emb_l[k] -= dt
		if _emb_l[k] <= 0.0:
			if _emb_on[k] != 0:
				_emb_on[k] = 0
				for j in 8:
					_ev[vb + j] = FAR
			continue
		any = true
		_emb_any = true
		var ash: bool = _emb_k[k] == 1
		var v: Vector2 = _emb_v[k]
		if ash:
			v.y += 60.0 * dt                                       # 재는 떨어진다
		else:
			v.x += sin(_t * 7.0 + float(k)) * 20.0 * dt
		_emb_v[k] = v
		var p: Vector2 = _emb_p[k] + v * dt
		_emb_p[k] = p
		var life: float = _emb_l[k]
		var st: int = 3 if ash else (1 if life > 0.45 else (2 if life > 0.18 else 4))
		if st != _emb_on[k]:
			_emb_on[k] = st
			var col: Color = C_ASH if ash else (C_EMBER_HI if st == 1 else C_EMBER)
			if st == 4:
				col.a = 0.5
			for j in 4:
				_ec[vb + j] = col
				_ec[vb + 4 + j] = C_EMBER
			if not ash:
				for j in 4:
					_ev[vb + 4 + j] = FAR
		var pp: Vector2 = p.floor()
		var sz: float = 2.0 if (ash or (k % 3) != 0) else 1.0
		_ev[vb] = pp
		_ev[vb + 1] = pp + Vector2(sz, 0.0)
		_ev[vb + 2] = pp + Vector2(sz, sz)
		_ev[vb + 3] = pp + Vector2(0.0, sz)
		if ash:
			_ev[vb + 4] = pp + Vector2(2.0, 0.0)
			_ev[vb + 5] = pp + Vector2(3.0, 0.0)
			_ev[vb + 6] = pp + Vector2(3.0, 1.0)
			_ev[vb + 7] = pp + Vector2(2.0, 1.0)
	# 팡(층 6 — 후처리 위라 시간대 어둠을 받지 않는다): 불투명 흰 심 번쩍 + 금 달무리 → 4 갈래 빛살(+ / × 번갈아) →
	#   짧고 굵은 금 고리 → 흰·금 불티 12~20(빠르게 퍼지며 느려짐). 반복 2: 반복 1 은 옅은 원이 오래 남아 "거품"처럼 보였다.
	_pop_any = false
	for k in POP_N:
		var e: float = _t - _pop_t[k]
		if e < 0.0 or e > POP_DUR:
			continue
		any = true
		_pop_any = true
		var u: float = e / POP_DUR
		var r: float = _pop_r[k]
		var c: Vector2 = _pop_p[k].round()
		var big: bool = r >= 40.0
		# 금 달무리 + 흰 심(0.2초)
		if e < 0.2:
			var uc: float = e / 0.2
			var ha: float = (1.0 - uc) * 0.7
			_pb.disc(_u_circle, c, r * (1.25 + 0.6 * uc), Color(C_GOLD, ha))
			var wa: float = 1.0 if e < 0.07 else clampf(1.0 - (e - 0.07) / 0.13, 0.0, 1.0)
			_pb.disc(_u_circle, c, r * (0.9 + 0.45 * uc), Color(C_POP, wa))
		# 빛살 4 갈래(0.18초)
		if e < 0.18:
			var us: float = e / 0.18
			var sl: float = r * ((2.6 if big else 2.2) + 1.2 * us)
			var sw: float = (2.5 if big else 1.6) * (1.0 - 0.6 * us)
			var a0: float = 0.0 if (k & 1) == 0 else PI * 0.25
			var scc: Color = Color(C_POP, 1.0 - us * us)
			for j in 2:
				var dv: Vector2 = Vector2.from_angle(a0 + PI * 0.5 * float(j))
				var nv: Vector2 = Vector2(-dv.y, dv.x) * sw
				_pb.quad(c - dv * sl, c - nv, c + dv * sl, c + nv, scc)
		# 짧고 굵은 금 고리(0.36초)
		if e < 0.36:
			var ur: float = e / 0.36
			var ue: float = 1.0 - (1.0 - ur) * (1.0 - ur)
			var rr: float = r * (0.9 + (2.6 if big else 1.5) * ue)
			var th: float = maxf(1.0, (6.0 if big else 4.0) * (1.0 - ur))
			_pb.ring(_u_circle, c, rr, rr + th, Color(C_GOLD, 1.0 - ur * ur))
		# 불티(흰 → 금)
		var nsp: int = 20 if big else 12
		var ue2: float = 1.0 - (1.0 - u) * (1.0 - u)
		var sp: float = r * 0.6 + (240.0 if big else 150.0) * POP_DUR * ue2
		var scol: Color = C_POP.lerp(C_GOLD, u)
		scol.a = 1.0 - u * u
		var ss: float = maxf(1.0, (4.0 if big else 3.0) * (1.0 - 0.6 * u))
		for j in nsp:
			var ang: float = TAU * (float(j) + 0.37 * float(k % 3)) / float(nsp)
			var spj: float = sp * (0.75 + 0.25 * float((j * 7 + k) % 4) / 3.0)
			var pp2: Vector2 = (c + Vector2(cos(ang), sin(ang)) * spj).floor()
			_pb.quad(pp2, pp2 + Vector2(ss, 0.0), pp2 + Vector2(ss, ss), pp2 + Vector2(0.0, ss), scol)
	return any


func _spawn_embers(n_alive: int, rate: float, ash: bool) -> void:
	if n_alive <= 0:
		return
	_emb_acc += rate * _fdt
	while _emb_acc >= 1.0:
		_emb_acc -= 1.0
		var slot: int = -1
		for k in EMB_N:
			if _emb_l[k] <= 0.0:
				slot = k
				break
		if slot < 0:
			_emb_acc = 0.0
			return
		var seg: int = _rng.randi_range(0, n_alive - 1)
		var si: int = 2 * (1 + seg)
		if si >= _ns:
			continue
		var w: float = _qw[si]
		var mm: Vector2 = _qn[si] if _qn[si].y < 0.0 else -_qn[si]          # 화면 위쪽(등) 테에서 주로 오른다
		_emb_p[slot] = _q[si] + mm * (w * _rng.randf_range(0.2, 1.0)) + _qt[si] * _rng.randf_range(-10.0, 10.0)
		var is_ash: bool = ash and _rng.randf() < 0.45
		_emb_k[slot] = 1 if is_ash else 0
		if is_ash:
			_emb_v[slot] = Vector2(_rng.randf_range(-14.0, 14.0), _rng.randf_range(-20.0, 0.0))
			_emb_l[slot] = _rng.randf_range(0.5, 0.8)
		else:
			_emb_v[slot] = Vector2(_rng.randf_range(-10.0, 10.0), _rng.randf_range(-38.0, -18.0))
			_emb_l[slot] = _rng.randf_range(0.45, 0.85)


func _add_pop(p: Vector2, r: float) -> void:
	var best: int = 0
	var bt: float = INF
	for k in POP_N:
		if _pop_t[k] < bt:
			bt = _pop_t[k]
			best = k
	_pop_p[best] = p
	_pop_r[best] = r
	_pop_t[best] = _t


# ─── 흰 용 승천 ─────────────────────────────────────────────────────────

## 흰 용 출발 자리(승천 시작 프레임에 한 번): 죽은 자리를 지금 화면 안으로 끼운다(가로 여백 WHITE_MX, 위 80 · 아래 34px).
## 빛기둥(dragon_cinematics._pillar_x/_pillar_base_y)과 같은 여백이다.
func _white_origin(p: Vector2) -> Vector2:
	var vp: Viewport = get_viewport()
	if vp == null:
		return p
	var inv: Transform2D = vp.get_canvas_transform().affine_inverse()
	var a: Vector2 = inv * Vector2.ZERO
	var b: Vector2 = inv * vp.get_visible_rect().size
	return Vector2(roundf(clampf(p.x, a.x + WHITE_MX, b.x - WHITE_MX)), roundf(clampf(p.y, a.y + 80.0, b.y - 34.0)))


## 흰 용 길: 머리는 출발 자리에서 위로 오르며 빛기둥 안에서 조금 휘고(±WHITE_SWAY), 몸은 머리가 지나간 자리를 따른다.
## 출발 전(s < 0) 몸은 출발 자리 아래로 짧게(화면 밖으로 길게 늘어지지 않게).
func _white_path(s: float) -> Vector2:
	var sw: float = sin(s * 6.0) * WHITE_SWAY * (1.0 - 0.4 * clampf(s, 0.0, 1.0))
	var y: float = -(s * 230.0 + s * s * 260.0) if s >= 0.0 else -s * 110.0
	return _white_o + Vector2(sw, y - 8.0)


func _build_white() -> void:
	var t: float = _white_t
	var lag: float = 0.052
	var shrink: float = clampf(1.0 - 0.35 * t, 0.45, 1.0)
	var hp: Vector2 = _white_path(t)
	var hd: Vector2 = (hp - _white_path(t - 0.01))
	hd = hd.normalized() if hd.length_squared() > 0.0001 else Vector2.UP
	if _white_side == 0.0:
		var vp: Viewport = get_viewport()
		var cx: float = (vp.get_canvas_transform().affine_inverse() * (vp.get_visible_rect().size * 0.5)).x if vp != null else _white_o.x
		_white_side = 1.0 if _white_o.x <= cx else -1.0
	hd = (hd + Vector2(_white_side * WHITE_TILT, 0.0)).normalized()        # 위·옆을 보며 오른다(옆모습 머리가 읽히게)
	_white_head = hp
	for k in SEG_N:
		var s: float = t - lag * float(k + 1) * shrink
		_sp[k] = _white_path(s)
		_sr[k] = lerpf(22.0, 8.0, float(k) / 17.0) * shrink
	var save_mouth: float = _mouth
	var save_recoil: float = _recoil
	var save_flare: float = _flare
	var save_fy: float = _fy
	var save_burn: float = _burn
	_mouth = 0.15
	_recoil = 0.0
	_flare = 0.0
	_burn = 0.0
	_fy = _white_side
	_white_mode = true
	_body_skin = SK_WHITE
	_pal = _skins[SK_WHITE]
	_hd_pos = hp
	_hs = shrink * _head_k * 0.9
	_controls(hp, hd, SEG_N, 1.0, true, _no_flash, 0, 0)
	_samples(hd)
	_find_vis0()
	_set_fin(shrink)
	_emit_tube()
	_emit_scales()
	_emit_tufts(SEG_N)
	_emit_legs(SEG_N)
	_set_head(hd, 0)
	_emit_mane(SEG_N)
	_emit_whiskers()
	_emit_mouth()
	_emit_eye()
	_mouth = save_mouth
	_recoil = save_recoil
	_flare = save_flare
	_fy = save_fy
	_burn = save_burn


# ─── 화면 밖 표지 ───────────────────────────────────────────────────────

func _update_marker() -> void:
	_mk_on = false
	if _head_gone or not ((_ph >= 1 and _ph <= 3) or (_ph == 0 and _est >= 2)):
		return
	var vp: Viewport = get_viewport()
	if vp == null:
		return
	var sp: Vector2 = vp.get_canvas_transform() * _hd_pos
	var vs: Vector2 = vp.get_visible_rect().size
	if sp.x > -14.0 and sp.x < vs.x + 14.0 and sp.y > -14.0 and sp.y < vs.y + 14.0:
		return
	var c: Vector2 = vs * 0.5
	var v: Vector2 = sp - c
	if v.length_squared() < 1.0:
		return
	var kx: float = (c.x - 16.0) / maxf(absf(v.x), 0.001)
	# 위: HUD 보스 막대·목표 글(≈ y 58 까지)을 피해 78px 안쪽, 아래 22px, 옆 16px
	var ky: float = ((c.y - MK_TOP) if v.y < 0.0 else (c.y - 22.0)) / maxf(absf(v.y), 0.001)
	_mk_pos = (c + v * minf(kx, ky)).round()
	_mk_dir = v.normalized()
	_mk_on = true


# ─── 그리기 ─────────────────────────────────────────────────────────────

func _draw() -> void:
	var t0: int = Time.get_ticks_usec()
	var ci: RID = get_canvas_item()
	var cmds: int = 0
	if not _white_mode:
		cmds = _draw_body(ci, self)
	if _emb_any:
		RenderingServer.canvas_item_add_triangle_array(ci, _ei, _ev, _ec)
		cmds += 1
	stat_draw_cmds = cmds
	_pf_us += Time.get_ticks_usec() - t0


## 흰 용(처치 승천)은 층 6 노드에 같은 순서로 그린다.
func _draw_white_layer() -> void:
	if not _white_mode:
		return
	var t0: int = Time.get_ticks_usec()
	stat_draw_cmds = _draw_body(_wln.get_canvas_item(), _wln)
	_pf_us += Time.get_ticks_usec() - t0


## 몸·머리 그리기(순서: 먼 다리 → 꼬리 지느러미 → 몸통 → 비늘 → 먼 뿔 → 등 불꽃·목 갈기·가까운 다리 → 먼 수염 → 입 안 →
## 아랫턱 → 윗턱 → 머리뼈 → 가까운 뿔 → 가까운 수염 → 흰 용 눈). n = 그리는 노드(그 노드의 draw 콜백 안에서만 부른다).
func _draw_body(ci: RID, n: CanvasItem) -> int:
	var cmds: int = _mb.draw(ci, _ml)
	if _fin_vis:
		n.draw_mesh(_m_fin.meshes[_body_skin], null, _xf_fin)
		cmds += 1
	if _tube_on:
		RenderingServer.canvas_item_add_triangle_array(ci, _ui, _uv, _uc)
		cmds += 1
	if _anl > 0:
		n.draw_multiline_colors(_av, _ac)
		cmds += 1
	var sk: int = _head_skin
	if _head_vis:
		n.draw_mesh(_m_ant_far.meshes[sk], null, _xf_head)
		cmds += 1
	cmds += _mf.draw(ci, _ml)
	if _wh_on:
		n.draw_polyline(_whf_a, _whf_c, 2.0)
		n.draw_polyline(_whf_b, _whf_c, 1.0)
		cmds += 2
	if _gf.draw(ci):
		cmds += 1
	if _head_vis:
		n.draw_mesh(_m_jaw.meshes[sk], null, _xf_lo)
		n.draw_mesh(_m_snout.meshes[sk], null, _xf_up)
		n.draw_mesh(_m_cran.meshes[sk], null, _xf_head)
		n.draw_mesh(_m_ant.meshes[sk], null, _xf_head)
		cmds += 4
	if _wh_on:
		n.draw_polyline(_whn_a, _whn_c, 2.0)
		n.draw_polyline(_whn_b, _whn_c, 1.0)
		cmds += 2
	if _gt.draw(ci):
		cmds += 1
	return cmds


func _draw_shadow() -> void:
	if not _sh_on:
		return
	var t0: int = Time.get_ticks_usec()
	if _gl_on:
		RenderingServer.canvas_item_add_triangle_array(_shadow.get_canvas_item(), _gi, _gv, _gc)
	RenderingServer.canvas_item_add_triangle_array(_shadow.get_canvas_item(), _si, _sv, _sc)
	_pf_us += Time.get_ticks_usec() - t0


func _draw_threat() -> void:
	var t0: int = Time.get_ticks_usec()
	var ci: RID = _threat.get_canvas_item()
	_mx.draw(ci, _ml)
	if _rmn > 0:
		_threat.draw_multiline_colors(_rmv, _rmc)
	_xb.draw(ci)
	_pf_us += Time.get_ticks_usec() - t0


func _draw_pop() -> void:
	if not _pop_any:
		return
	var t0: int = Time.get_ticks_usec()
	_pb.draw(_popn.get_canvas_item())
	_pf_us += Time.get_ticks_usec() - t0


## 화면 밖 머리 표지(화면 px): 자홍 화살표(먹자홍 외곽, 맥동) + 작은 옆모습 용 머리 그림(24×15, 뿔·갈기·눈·벌린 입 — 1 그리기).
func _draw_sig() -> void:
	if not _mk_on:
		return
	var p: Vector2 = _mk_pos
	var d: Vector2 = _mk_dir
	var pr: Vector2 = Vector2(-d.y, d.x)
	var pulse: float = 1.0 + 0.15 * sin(_t * 9.0)
	var ap: Vector2 = p + d * 5.0
	_arrow_tmp[0] = ap + d * (10.0 * pulse + 2.0)
	_arrow_tmp[1] = ap - d * 1.5 + pr * 8.0
	_arrow_tmp[2] = ap - d * 1.5 - pr * 8.0
	_sig.draw_colored_polygon(_arrow_tmp, K.THREAT_DARK)
	_arrow_tmp[0] = ap + d * (10.0 * pulse)
	_arrow_tmp[1] = ap + pr * 6.0
	_arrow_tmp[2] = ap - pr * 6.0
	_sig.draw_colored_polygon(_arrow_tmp, K.THREAT)
	if _icon_tex.size() == 2:
		var tex: ImageTexture = _icon_tex[0] if d.x >= 0.0 else _icon_tex[1]
		var ic: Vector2 = p - d * 14.0
		_sig.draw_texture(tex, (ic - Vector2(12.0, 7.0)).round())


## 표지 머리 그림(오른쪽을 보는 옆모습, 24×15 — 반복 2 새 머리와 같게: 뒤로 뻗은 사슴뿔 · 뒷머리 갈기 · 눈빛 · 긴 주둥이 ·
## 벌린 입 이): o 먹자홍 외곽 · m 자홍 · d 짙은 자홍(갈기) · h 밝은 자홍(뿔·이) · w 흰 심(눈빛).
const ICON_ROWS: PackedStringArray = [
	"o...o..o................",
	"ho..ho.oho..............",
	".hoohhoohho.............",
	"..ohhhhhho..............",
	".o..ohhoo...............",
	"odo..ommmooooooooo......",
	".oddommmmmmmmmmmmmoooo..",
	"oddddmmwwmmmmmmmmmmmmhoo",
	".oddmmmmowmmmmmmmmmmmmmo",
	"odddmmmmmmmmmmmmmmmmmoo.",
	".oddmmmmmmohohohohooo...",
	"odddmmmmoo..............",
	".oddmmmmmhohohoooo......",
	"..odmmmmmmmmmmmmmmo.....",
	"...oo.ooooooooooooo.....",
]


func _make_icon() -> void:
	var w: int = ICON_ROWS[0].length()
	var h: int = ICON_ROWS.size()
	var img: Image = Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in h:
		var row: String = ICON_ROWS[y]
		for x in w:
			var ch: String = row[x]
			if ch == "o":
				img.set_pixel(x, y, K.THREAT_DARK)
			elif ch == "m":
				img.set_pixel(x, y, K.THREAT)
			elif ch == "d":
				img.set_pixel(x, y, K.THREAT_MID)
			elif ch == "h":
				img.set_pixel(x, y, K.THREAT_HI)
			elif ch == "w":
				img.set_pixel(x, y, K.THREAT_CORE)
	_icon_tex.clear()
	_icon_tex.append(ImageTexture.create_from_image(img))
	var img2: Image = img.duplicate() as Image
	img2.flip_x()
	_icon_tex.append(ImageTexture.create_from_image(img2))


# ─── 신호 ───────────────────────────────────────────────────────────────

func _on_died(pos: Vector2) -> void:
	_dead = true
	_death_pos = pos
	_head_gone = false
	_burn = 0.0
	_flare_until = _t + 0.3
	_white_side = 0.0
	if not _cine:
		_white_o = Vector2.INF


func _on_death_step(step: StringName, index: int, pos: Vector2) -> void:
	if step == &"seg":
		var r: float = _sr[clampi(index, 0, SEG_N - 1)] if index >= 0 and index < SEG_N else 16.0
		_add_pop(pos, maxf(12.0, r))
	elif step == &"head":
		_add_pop(pos, 48.0)
		if not _cine:
			_head_gone = true


func _on_left(_reason: StringName) -> void:
	cine_clear()


func _on_phase(phase: int, _r: float) -> void:
	if phase == 2 or phase == 3:
		_flare_until = maxf(_flare_until, _t + 0.4)
	elif phase == 1:
		_head_gone = false
		_dead = false


func _on_entrance(stage: int, _params: Dictionary) -> void:
	if stage == 3:
		_flare_until = maxf(_flare_until, _t + 0.8)


# ─── N·D 연출 훅(05 §7.6 M 칸) ───────────────────────────────────────────

func cine_take(on: bool) -> void:
	_cine = on


func cine_burn(amount: float) -> void:
	_burn = clampf(amount, 0.0, 1.0)


func cine_pop(index: int, pos: Vector2) -> void:
	if index < 0:
		_add_pop(pos, 48.0)
		_head_gone = true
	else:
		_add_pop(pos, maxf(12.0, _sr[clampi(index, 0, SEG_N - 1)]))


func cine_white(t: float, origin: Vector2) -> void:
	_white_t = t
	if t >= 0.0:
		_white_o = origin
	else:
		_white_head = Vector2.INF


func cine_flare(sec: float) -> void:
	_flare_until = maxf(_flare_until, _t + maxf(0.0, sec))


func cine_clear() -> void:
	_cine = false
	_white_side = 0.0
	_burn = 0.0
	_white_t = -1.0
	_white_o = Vector2.INF
	_white_head = Vector2.INF
	_head_gone = false
	_dead = false
	_flare_until = -1.0
	_crack_spread = 0.0
	_death_pos = Vector2.INF
	_pop_t.fill(-100.0)
	_emb_l.fill(0.0)


## 흰 용 출발 자리(월드 px). 승천이 시작됐으면 그때 고정한 자리, 처치 연출 중 아직 전이면 "지금 시작하면 쓸 자리"(화면 안으로 끼움),
## 승천 시각이 됐는데 아직 이 노드가 고정하지 않았으면 지금 고정한다(같은 프레임에 먼저 부른 쪽과 어긋나지 않게). 그 밖에는 Vector2.INF.
func white_origin() -> Vector2:
	if _white_o.x < INF:
		return _white_o
	if not _dead or _death_pos.x == INF:
		return Vector2.INF
	var d: Node = _dragon()
	if d != null and not _cine and float(d.call(&"death_t")) >= _d_ascend_at:
		_white_o = _white_origin(_death_pos)
		return _white_o
	return _white_origin(_death_pos)


func white_head_pos() -> Vector2:
	return _white_head


func head_screen_pos() -> Vector2:
	if not _has_black or _head_gone:
		return Vector2.INF
	return get_viewport().get_canvas_transform() * _hd_pos


## 검은 용 머리 그림이 덮는 원(월드 px: x, y = 가운데, z = 반지름). 머리가 없으면 z = 0. 렌더 전용(M4 반복 2 심사 5):
## damage_numbers 가 이 원 안에 생기는 피해 숫자를 원 위로 옮긴다(금 '112' 가 눈·입·여의주를 덮었다).
## 머리 그림은 머리 방향으로 뒤 −24 ~ 코끝 +62px(배율 1) → 가운데 +19 · 반지름 HEAD_COVER.
func head_cover() -> Vector3:
	if not _has_black or _head_gone or not _head_vis:
		return Vector3.ZERO
	var c: Vector2 = _hd_pos + _dd * (19.0 * _hs)
	return Vector3(c.x, c.y, HEAD_COVER * _hs)


## 미리보기용: 다음 프레임에 머리 뒤집기·고개 돌림·하늘 높이를 목표 값으로 바로 맞춘다(장면을 건너뛴 뒤 지난 장면 상태가 남지 않게).
func debug_settle() -> void:
	_settle = true


## 미리보기·검사용: 위협 층 그리기 노드(무당 몸 구멍 재질 확인).
func debug_threat_node() -> Node2D:
	return _threat
