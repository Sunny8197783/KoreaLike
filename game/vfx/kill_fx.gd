class_name KillFx
extends Node2D
## 처치 순간 연출(design/19 §5.2 I — 렌더 전용, 난수 없음). 소유: kill_ability_fx. HitFeedback 이 VfxPlayer 자식으로 붙인다(z5 절대).
##   퇴치 파열 틱(toechi_seq 2+4 = 틱 6)에: 한지 십자(가로·세로 11px, 정예·치명 15px) 2틱 + 터지는 고리 2px(바깥 jk-hi·안 한지)
##   → (vfx_toechi_burst 는 HitFeedback 이 VfxPlayer 로, 정예·다중·치명은 첫 1f 가산 겹침) → 주 조각 4개 0.22초
##   → 넋 빠짐 0.35초: vfx_neok_pickup 한지 심 + jk-hi 테 2색(테 = 같은 그림을 jk-hi 로 물들여 상하좌우 1px), 12px 떠올랐다가 무당 쪽으로 빨려 듦.
##   군중이면 넋은 5px 넋불(한지 심 1px + jk-hi 십자 테)로 작게. 무당 몸 상자(±16, −42~+6) 둘레 SOUL_KILL_PX 안에 닿으면 그 자리에서 즉시 소멸
##   — 견본 19:30 에서 넋들이 무당 머리 위 같은 길로 모여 붉은 세로 막대('피 기둥')로 보였다(검토 11-26).
## 해원 표지(release, 후반 처치의 98% — 예전에는 처치 연출이 없었다): 풀림 점 2틱 + 한지 고리(한지_dk 바깥) 0.18초 + 넋 오름 점 0.35초.
##   위로 오르기만 한다(무당 쪽으로 빨려 들지 않음). 피격 표지(hit_mark): 스파크 예산에서 깎인 타격에 5px 십자 2틱.
## 그리기: 모든 도장을 코드로 그린 아틀라스 1장(_build_atlas, 새 그림 아님)에서 draw_texture_rect_region 으로 — 노드 전체 1 draw call.
##   경로 흔들기는 적 핸들 해시 _h(게임 난수 금지, design/18 §6). ④여운(조각·넋·넋 오름)의 α 에 Juice.my_fx_alpha 를 곱한다.
##   새 표지·십자·고리는 무당 몸 상자(±14, −40~+4)에 1px 이라도 걸리면 그리지 않는다(design/19 §5.1 — 상자 안 0px).
## 예산(design/19 §5.1): 파열 동시 20(군중 14) · 넋 빠짐 0.25초 창 6(군중 3) · 해원 표지 동시 24(군중 16) · 피격 표지 화면 24. 정예 이상은 상한 밖.
## '크게' 층(Juice.fx_big, 후반 2회차 — 값은 data/feedback_matrix.json big_fx): 1회차 표지가 3~9px 라 170마리 무리에 묻혔다.
##   풀어 줌 = 빛 터짐(값은 big_fx.release — 판정 3회차: 0~1틱 빛살(순백 심은 정예만) / 한지 2px 고리(군중 보통은 없음)
##   / 종이 조각 8개 터져 흩어짐 / 넋 그림(금빛 한지 테 — M2-E 청록 폐지) 떠오름, 화면 6개는 ×2 / 정예 24px 빛기둥 도장). 무당 곁 40px 은 조각·넋만.
##   동시 28(군중 18), 넘치면 작은 판(1회차)으로 — 잘라 버리지 않는다.
##   연쇄 풀림: big_fx.chain 창·반경 안 풀어 줌 min_n 이상 → 무리 중심에 큰 풀림(고리 + 꽃잎 6장), 동시 2.
##   처치 = 십자 15px(정예·치명 21px) · 고리 r ≤18 · 조각 8개 0.3초, 동시 24(군중 16) — 넘치면 작은 판. 피격 표지 8×8(2px 십자).
##   큰 고리·꽃잎·빛기둥은 무당 몸 상자를 잘라 내고 그린다(_mark_clip — 상자 안 0px). 순백 심은 몸 상자 +16px 안이면 한지 심.
##   z5(적 탄 z8 아래)라 새 연출이 적 탄을 덮지 않는다. 모두 같은 아틀라스 도장 — 여전히 1 dc.

const BURST_CAP: int = 48
const SOUL_CAP: int = 16
const REL_CAP: int = 64
const HIT_CAP: int = 24
const BLOOM_CAP: int = 2
const HIST_N: int = 32                       # 연쇄 풀림 판정용 최근 풀어 줌 자리
const BURST_LIVE: int = 20
const BURST_LIVE_CROWD: int = 14
const REL_LIVE: int = 24
const REL_LIVE_CROWD: int = 16
const SOUL_LIFE: float = 0.35
const SHARD_LIFE: float = 0.22
const CROSS_LIFE: float = 2.5 / 60.0        # 십자 2틱(1.5틱은 60fps 캡처에서 거의 안 잡혔다)
const RING_LIFE: float = 0.12               # 터지는 고리
const REL_LIFE: float = 0.35                # 해원 표지 전체
const REL_DOT_LIFE: float = 2.5 / 60.0      # 풀림 점 2틱
const REL_RING_LIFE: float = 0.18
const REL_MOTE_T0: float = 0.05
const REL_MOTE_DK: float = 0.2              # 이때부터 넋 오름이 한지_dk 로 식고 α 감쇠
const REL_RISE: float = 18.0
const HIT_LIFE: float = 2.5 / 60.0          # 피격 표지 2틱
const SOUL_KILL_PX: float = 6.0             # 몸 상자 둘레 이만큼 안이면 소멸
const HANJI_CORE: Color = Color(0.86, 0.84, 0.80, 1.0)    # 한지 그림 × 이 값 ≈ L 0.74(P 층 근처, 순백 아님)
const JKHI_TINT: Color = Color(0.98, 0.436, 0.41, 1.0)   # 한지 그림 × 이 값 ≈ jk-hi #e4604f
const COL_HANJI: Color = Color(233.0 / 255.0, 220.0 / 255.0, 192.0 / 255.0)
const COL_HANJI_DK: Color = Color(178.0 / 255.0, 157.0 / 255.0, 118.0 / 255.0)
const COL_JKHI: Color = Color(228.0 / 255.0, 96.0 / 255.0, 79.0 / 255.0)
const COL_JK: Color = Color(200.0 / 255.0, 50.0 / 255.0, 45.0 / 255.0)
const COL_INK: Color = Color(0.0549, 0.0431, 0.0863)

# 아틀라스 도장 번호(_build_atlas 가 이 순서로 넣는다)
const ID_CROSS_S: int = 0          # 13×13 먹 받침 + 한지 11px 십자
const ID_CROSS_B: int = 1          # 17×17, 가운데 3×3
const ID_SOUL_S: int = 2           # 5px 넋불
const ID_HIT_R: int = 3            # 5×5 jk-hi 십자 + 한지 심 + 먹 테
const ID_HIT_W: int = 4            # 5×5 한지 십자 + 끝 한지_dk + 먹 테
const ID_REL_DOT: int = 5          # 풀림 점: 먹 5×5(모서리 뺌) + 한지 3×3
const ID_RING_JK: int = 6          # r4..r15 (12)
const RING_JK_R0: int = 4
const RING_JK_N: int = 12
const ID_RING_HW: int = 18         # r3..r13 (11)
const RING_HW_R0: int = 3
const RING_HW_N: int = 11
const ID_SHARD4: int = 29          # 4형 × 5단계, 4조각
const ID_SHARD3: int = 49          # 4형 × 5단계, 군중 3조각
const ID_SHARDB: int = 69          # 2형 × 5단계, 정예·치명(반경 14)
const ID_MOTE3: int = 79           # 4형 × 5단계, 점 3개
const ID_MOTE5: int = 99           # 4형 × 5단계, 정예 점 5개
const ID_SOUL_F: int = 119         # vfx_neok_pickup 프레임(테째 구움), 최대 SOUL_F_MAX
const SOUL_F_MAX: int = 8
const ATLAS_W: int = 512
const COL_WHITE: Color = Color(1, 1, 1, 1)                                  # 순백 — 풀어 줌 심(0~1틱)에만
const PETAL_COLS: Array[Color] = [
	Color(233.0 / 255.0, 220.0 / 255.0, 192.0 / 255.0),   # 한지
	Color(200.0 / 255.0, 50.0 / 255.0, 45.0 / 255.0),     # 적 #c8322d
	Color(232.0 / 255.0, 185.0 / 255.0, 49.0 / 255.0),    # 황 #e8b931 (금 #f5d66b 아님)
	Color(1.0, 244.0 / 255.0, 196.0 / 255.0)]             # 연금 #fff4c4 (M2-E: 예전 청록 #55b8aa 폐지 — 청록은 작은 구슬·적 탄 청과 헷갈렸다)

# '크게' 층 도장 번호(_build_atlas 가 넋 그림 뒤에 채운다)
static var _id_star: int = -1          # [틱0 빛살 7, 틱1 빛살 12] × [순백 심, 한지 심]
static var _id_rring: int = -1         # 풀어 줌 고리 3px(바깥 한지_dk + 한지 2px) r _rring_r0..
static var _rring_r0: int = 4
static var _rring_n: int = 0
static var _id_bmote: int = -1         # [n 4, n 6] × 4형 × 5단계
static var _id_pillar: int = -1        # 5단계
static var _id_bloom: int = -1         # 큰 풀림 고리(먹 바깥 + 한지 2px + 안쪽 한지_dk 1px) r _bloom_r0.. 2px 간격
static var _bloom_r0: int = 8
static var _bloom_n: int = 0
static var _id_petal: int = -1         # 꽃잎 4색
static var _id_bcross: int = -1        # [작은 15px, 큰 21px]
static var _id_bring_jk: int = -1      # 처치 고리 r 4..
static var _bring_n: int = 0
static var _id_bshard: int = -1        # 8조각 4형 × 5단계, 큰 8조각 2형 × 5단계
static var _id_bhit: int = -1          # [붉은, 흰] 8×8
static var _id_rsoul: int = -1         # 풀어 줌 넋 오름: vfx_neok_pickup 프레임을 한지_dk 테로 구운 것(_soul_f_n 장)
const RSOUL_RIM: Color = Color(1.0, 0.86, 0.50, 1.0)     # 넋 그림 × 이 값 ≈ 금빛 한지 #e8c87a(M2-E: 예전 청록 #55b8aa 폐지 — 고리 정리 층을 끈 3회차 그림에서도 청록 없음)
const RSOUL_CORE: Color = Color(0.97, 0.95, 0.90, 1.0)   # 심: 한지보다 밝게(순백 아님)
const RSOUL_RIM_TIDY: Color = Color(1.0, 0.93, 0.80, 1.0)  # 고리 정리 층(4회차) 기본값: 따뜻한 한지 테 ≈ #e9cd9a(청·청록·무당 금 아님)
const RSOUL_CORE_TIDY: Color = Color(1.1, 1.16, 1.33, 1.0) # 심: 흰 쪽(한지 #e9dcc0 → 순백 — 해원 넋)
static var _id_rshard: int = -1        # 풀어 줌 종이 조각 8개(한지 → 한지_dk) 4형 × 5단계 — 군중에서 고리 대신 '터져 흩어짐'

# ─── 처치 파편(3회차 kill_react.debris — Juice.kill_react 끄면 전부 없음 = 2회차 그림) ───
## 퇴치: 그 적 몸 색(종 그림에서 한 번 뽑아 캐시) 덩어리가 처치 방향 부채꼴로 튕겨 날아가 중력으로 떨어지고 바닥에서 튄 뒤 사라진다
##   + jk 붉은 조각 몇 개. 해원(풀어 줌): 몸 색 '넋 조각'이 처치 방향으로 떨어져 나와 위로 흩날리며 한지색으로 바랜다.
## 도장 = 아틀라스의 흰 사각(먹 1px 테, 모서리 뺌)을 modulate 로 물들인다(같은 텍스처 — 1 dc 그대로). 시뮬 무관(해시 _h 만, 난수 없음).
## 무당 몸 상자 + clip_px 안에 걸리는 조각은 그리지 않는다. 무당 near_px 안 처치는 무당 반대쪽 부채꼴로만.
const FXB = preload("res://vfx/fx_budget.gd")
const DEB_CAP: int = 384
## M5 반복 2 V: 먹 테 두른 사각(색종이처럼 보였다 — 9:30 무당이 네모 더미에 묻힘) → 모난 '몸 파편' 윤곽. H 밝은 면 · m 어두운 면 · d 그늘(먹 테 없음).
##   개수는 줄이고 크기는 키운다(번호가 클수록 큰 파편).
const DEB_CHUNK: Array[String] = [
	"HH.|.Hm",
	".H.|HHm|.m.",
	"HHH.|.Hmm",
	"..H|.Hm|Hm.",
	"HHHm.|.HHmm|...m.",
	"..HH|.HHm|HHm.|Hm..",
	".HHH..|HHHmm.|..mmmd",
	"...HH|..HHm|.HHm.|HHmm.|md...",
	"HHHH...|.HHHmm.|..mmmmd|....md.",
	"....HH.|...HHHm|..HHHm.|.HHHmm.|HHmmd..|mmd....",
]
## 넋 조각·금박: 납작한 종이 조각이 뒤집히며 떨어진다 — [큰 3, 보통 3, 작은 3] 펄럭임(누움 · 비낌 · 섬)
const DEB_FLAKE: Array[String] = [
	".HHHH|HHHH.", "..HH|.HHm|HHm.", ".H|HH|HH|H.",
	".HHH|HHH.", ".HH|HHm", ".H|HH|H.",
	"HH", ".H|H.", "H|H",
]
static var _id_dchunk: int = -1        # DEB_CHUNK 순서
static var _id_dflake: int = -1        # DEB_FLAKE 순서 — [큰 3, 보통 3, 작은 3] 펄럭임
static var _id_dpair: int = -1         # 군중 넋 조각 짝(조각 2장을 한 도장에 — 그리기 수 절반) [짝 2벌] × DEB_FLAKE
const DEB_PAIR_OFF: Array = [Vector2i(5, -4), Vector2i(-6, -3)]
static var _pal: Dictionary = {}       # 종 id → PackedColorArray(몸 대표 색 2~3, 처음 처치 때 한 번)
var dk_n: Vector3i = Vector3i(8, 14, 6)          # 퇴치 덩어리 수 [보통, 정예, 군중]
var dk_red: Vector2i = Vector2i(3, 2)            # 그중 jk 붉은 조각 [보통, 군중]
var dk_fan: float = deg_to_rad(50.0)
var dk_dist: Vector2 = Vector2(18, 36)
var dk_dist_el: Vector2 = Vector2(24, 44)
var dk_z0: Vector2 = Vector2(8, 16)
var dk_vz: Vector2 = Vector2(70, 130)
var dk_g: float = 900.0
var dk_bounce: float = 0.4
var dk_life: Vector2 = Vector2(0.4, 0.6)
var dk_size: Vector2i = Vector2i(3, 8)           # DEB_CHUNK 번호 범위(보통)
var dk_size_el: Vector2i = Vector2i(6, 9)
var dk_delay: float = 0.1                        # 퇴치: 파열 틱(몸이 터지는 때)까지 기다림
var df_n: Vector3i = Vector3i(7, 12, 5)          # 해원 넋 조각 수 [보통, 정예, 군중]
var df_rise: Vector2 = Vector2(20, 36)
var df_push: Vector2 = Vector2(8, 16)
var df_life: Vector2 = Vector2(0.5, 0.7)
var df_sway: float = 2.5
var df_stagger: float = 0.03
var df_fade: float = 1.4                          # 몸 색 → 한지 바램 속도(u × 이 값)
var df_grp: int = 1                                # 넋 조각 크기 단(0 큰 4~5px / 1 보통 3~4px): 한 가지로 — 크기가 제각각이라 색종이 같았다(r3 블라인드 미술)
var df_pair: bool = true                          # 군중 보통 풀어 줌: 넋 조각 2장을 짝 도장 1개로(같은 수가 보이고 그리기는 절반)
var d_cap: int = 320
var d_cap_crowd: int = 200
var d_near: float = 40.0
var d_clip: float = 16.0
var kr_rel_rshard: bool = false                   # kill_react 켬: 2회차 종이 조각(넋 조각이 대신)
var kr_rel_star: bool = false                     # kill_react 켬: 보통 풀어 줌 빛살(정예는 유지)
var kr_rel_ring: bool = false                     # kill_react 켬: 보통 풀어 줌 고리(정예·연쇄 큰 풀림은 유지)
var kr_rel_soul: bool = true                      # kill_react 켬: 넋 그림 오름
var kr_rel_soul_small: bool = false               # kill_react 켬·군중: ×2 가 아닌 작은 넋 그림(정예는 유지)
var _d_g: PackedVector2Array = PackedVector2Array()     # 바닥 시작점(발) 또는 해원 시작점
var _d_v: PackedVector2Array = PackedVector2Array()     # 바닥 이동(전체)
var _d_t0: PackedFloat32Array = PackedFloat32Array()
var _d_t1: PackedFloat32Array = PackedFloat32Array()
var _d_z0: PackedFloat32Array = PackedFloat32Array()    # 퇴치: 시작 높이 / 해원: 오름 px
var _d_vz: PackedFloat32Array = PackedFloat32Array()    # 퇴치: 처음 위 속도 / 해원: 흔들림 위상
var _d_tl: PackedFloat32Array = PackedFloat32Array()    # 퇴치: 첫 착지 시각(상대)
var _d_vb: PackedFloat32Array = PackedFloat32Array()    # 퇴치: 첫 튐 속도
var _d_col: PackedColorArray = PackedColorArray()
var _d_id: PackedInt32Array = PackedInt32Array()        # 퇴치: 도장 번호 / 해원: 펄럭임 크기(0 큰, 1 보통)
var _d_k: PackedByteArray = PackedByteArray()           # 0 퇴치 덩어리, 1 해원 넋 조각
var _d_tail: int = 0
var _d_cnt: int = 0
var _d_until: float = -1.0
var _d_live: int = 0                                     # 지난 그리기에서 산 조각 수(+ 그 뒤 낸 것 = 예산 판정)
var _d_new: int = 0
var _kr_draw: bool = false
var _rt_draw: bool = false                        # 고리 정리 층(4회차, Juice.ring_tidy) — 이 프레임 값
var rt_soul_grow: float = 16.0                    # ring_tidy.souls.body_grow_px: 해원 넋 오름은 무당 몸 상자 + 이만큼 안에서 ×2 없이 near_tint 로만
var rt_soul_near_tint: Color = Color(0.94, 0.90, 0.82, 1.0)   # ring_tidy.souls.near_tint: 그 안 ×1 넋 물들임(심 순백 0 — 3회차처럼 넋이 그 밑 몸 디졸브 순백을 덮게)
var _deb_off: bool = false                               # 디버그 A/B: --kfx-deb-off 면 파편만 끈다(2회차 정리·몸 반응은 그대로)
# ─── M2-E 금박·흰 팡(퇴치 처치 — feedback_matrix kill_react.debris.gold_*·pop_ticks) ───
## 금박: 처치 방향 부채꼴로 날아가 떠올랐다가 펄럭이며 내려앉는 금 조각(파편 링 버퍼 _d_k 2 — 같은 아틀라스 넋 조각 도장, 1 dc 그대로).
## 흰 팡: 처치 순간 몸 가운데 5px #fffaf0 + 순백 심 2틱(_mark — 무당 몸 상자에 걸리면 생략). 군중 flash_keep 으로 몸 번쩍이 빠져도 '터졌다'.
const GOLD_COLS: Array[Color] = [Color(1.0, 200.0 / 255.0, 50.0 / 255.0), Color(1.0, 215.0 / 255.0, 90.0 / 255.0)]   # 금 #ffc832 · 밝은 금 #ffd75a(무당 #f5d66b 아님 — 2회차: #e8b931 은 저녁 색보정에서 올리브로 죽었다)
const GOLD_GLINT: Color = Color(1.0, 244.0 / 255.0, 196.0 / 255.0)   # 반짝 연금 #fff4c4
const POP_CAP: int = 32
var dg_n: Vector3i = Vector3i(3, 5, 2)            # 금박 수 [보통, 정예, 군중]
var dg_dist: Vector2 = Vector2(26, 46)
var dg_rise: Vector2 = Vector2(10, 18)
var dg_fall: float = 34.0
var dg_life: Vector2 = Vector2(0.5, 0.7)
var pop_life: float = 2.5 / 60.0
static var _id_pop: int = -1                       # [보통 0틱, 보통 1틱, 큰 0틱, 큰 1틱]
var _p_pos: PackedVector2Array = PackedVector2Array()
var _p_t: PackedFloat32Array = PackedFloat32Array()
var _p_big: PackedByteArray = PackedByteArray()
var _p_head: int = 0
var _p_until: float = -1.0
var stat_gold: int = 0
var stat_pop: int = 0
var _em_dir: int = -1                                    # EnemyManager.kill_dir_of 있음(1)/없음(0)/모름(-1)
var stat_deb: int = 0
var stat_deb_kill: int = 0
var stat_deb_thin: int = 0
var stat_deb_over: int = 0
var stat_deb_clip: int = 0
var stat_deb_dir: int = 0
var stat_deb_us: float = 0.0          # 파편 그리기만(µs, 지수 평균 — kfx_us 에 포함)

# '크게' 층 값(data/feedback_matrix.json big_fx — _ready 에서 읽는다)
var bf_rel_life: float = 0.4
var bf_ray_glow: float = 3.0 / 60.0
var bf_rring_life: float = 0.25
var bf_rring: Vector2 = Vector2(4, 16)
var bf_rring_el: Vector2 = Vector2(6, 24)
var bf_mote_t0: float = 0.05
var bf_rise: float = 28.0
var bf_rel_live: int = 28
var bf_rel_live_crowd: int = 18
var bf_rel_sep: float = 32.0          # 뭉침: 이 거리 안에 막 시작한(bf_rel_sep_s) 큰 빛 터짐이 있으면 작은 판(고리 해원 때 큰 고리가 여러 겹 겹치지 않게)
var bf_rel_sep_s: float = 0.25
var bf_rshard_life: float = 0.4
var bf_soul2_max: int = 6             # ×2 넋 오름 화면 동시 상한(넘으면 ×1)
var _soul2_n: int = 0
var bf_rel_near: float = 48.0         # 무당 몸 가운데에서 이 거리 안 풀어 줌은 작은 판(무당 곁 흰 고리·빛살이 몸을 찾기 어렵게 했다 — 블라인드 0:40)
var bf_rel_ring_crowd: bool = false   # 군중이면 보통 풀어 줌 고리를 그리지 않는다(종이 조각이 터져 흩어진다 — 작은 대상마다 흰 테가 떠 지저분했다)
var bf_ch_win: float = 0.25
var bf_ch_rad: float = 48.0
var bf_ch_n: int = 5
var bf_ch_life: float = 0.5
var bf_ch_ring: Vector2 = Vector2(8, 40)
var bf_ch_petals: int = 6
var bf_ch_live: int = 2
var bf_ch_iv: float = 1.0
var bf_tc_ring_life: float = 0.16
var bf_tc_ring: Vector2 = Vector2(5, 14)
var bf_tc_ring_big: Vector2 = Vector2(6, 18)
var bf_tc_life: float = 0.3
var bf_tc_live: int = 24
var bf_tc_live_crowd: int = 16

static var _atlas: ImageTexture = null
static var _rc: Dictionary = {}                     # 도장 이름 → Rect2(아틀라스 안 자리, 디버그·확인용)
static var _src: Array[Rect2] = []                  # 번호 → 아틀라스 자리
static var _off: PackedVector2Array = PackedVector2Array()   # 번호 → 중심에서 왼쪽 위까지(정수)
static var _soul_f_n: int = 0

var _b_pos: PackedVector2Array = PackedVector2Array()
var _b_t: PackedFloat32Array = PackedFloat32Array()        # 시작 연출 시각(초), <0 비어 있음
var _b_big: PackedByteArray = PackedByteArray()
var _b_seed: PackedInt32Array = PackedInt32Array()
var _s_pos: PackedVector2Array = PackedVector2Array()
var _s_t: PackedFloat32Array = PackedFloat32Array()
var _s_seed: PackedInt32Array = PackedInt32Array()
var _r_pos: PackedVector2Array = PackedVector2Array()      # 해원 표지
var _r_t: PackedFloat32Array = PackedFloat32Array()
var _r_big: PackedByteArray = PackedByteArray()
var _r_seed: PackedInt32Array = PackedInt32Array()
var _h_pos: PackedVector2Array = PackedVector2Array()      # 피격 표지
var _h_t: PackedFloat32Array = PackedFloat32Array()
var _h_id: PackedByteArray = PackedByteArray()
var _b_sz: PackedByteArray = PackedByteArray()             # 1 = 크게 층
var _r_sz: PackedByteArray = PackedByteArray()
var _bl_pos: PackedVector2Array = PackedVector2Array()     # 큰 풀림(연쇄)
var _bl_t: PackedFloat32Array = PackedFloat32Array()
var _bl_seed: PackedInt32Array = PackedInt32Array()
var _bl_last: float = -100.0
var _hist_pos: PackedVector2Array = PackedVector2Array()   # 최근 풀어 줌(연쇄 판정)
var _hist_t: PackedFloat32Array = PackedFloat32Array()
var _hist_head: int = 0
var _bl_until: float = -1.0
var stat_rel_big: int = 0
var stat_rel_small: int = 0
var stat_rel_clump: int = 0
var stat_bloom: int = 0
var stat_burst_big: int = 0
var _b_until: float = -1.0                                # 칸별 '마지막으로 살아 있는 시각' — 빈 버퍼는 루프를 건너뛴다
var _s_until: float = -1.0
var _r_until: float = -1.0
var _h_until: float = -1.0
var _drew_last: bool = false
var _win_t0: int = -1000
var _win_souls: int = 0
var _soul_fx: Dictionary = {}
var _hole: Rect2 = Rect2()
var _hole_on: bool = false
var stat_bursts: int = 0
var stat_souls: int = 0
var stat_cut: int = 0
var stat_soul_absorbed: int = 0
var stat_release: int = 0
var stat_release_cut: int = 0
var stat_release_body: int = 0
var stat_hit_marks: int = 0
var stat_hit_cut: int = 0
var stat_draw_us: float = 0.0          # _draw 평균(µs, 지수 평균) — 자동 시험 [juice] 줄 참고값
var stat_draw_us_max: int = 0
var _crowd: bool = false


func _ready() -> void:
	z_as_relative = false
	z_index = 5
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_b_pos.resize(BURST_CAP)
	_b_t.resize(BURST_CAP)
	_b_t.fill(-1.0)
	_b_big.resize(BURST_CAP)
	_b_seed.resize(BURST_CAP)
	_s_pos.resize(SOUL_CAP)
	_s_t.resize(SOUL_CAP)
	_s_t.fill(-1.0)
	_s_seed.resize(SOUL_CAP)
	_r_pos.resize(REL_CAP)
	_r_t.resize(REL_CAP)
	_r_t.fill(-1.0)
	_r_big.resize(REL_CAP)
	_r_seed.resize(REL_CAP)
	_h_pos.resize(HIT_CAP)
	_h_t.resize(HIT_CAP)
	_h_t.fill(-1.0)
	_h_id.resize(HIT_CAP)
	_b_sz.resize(BURST_CAP)
	_r_sz.resize(REL_CAP)
	_bl_pos.resize(BLOOM_CAP)
	_bl_t.resize(BLOOM_CAP)
	_bl_t.fill(-1.0)
	_bl_seed.resize(BLOOM_CAP)
	_hist_pos.resize(HIST_N)
	_hist_t.resize(HIST_N)
	_hist_t.fill(-100.0)
	_p_pos.resize(POP_CAP)
	_p_t.resize(POP_CAP)
	_p_t.fill(-1.0)
	_p_big.resize(POP_CAP)
	_load_big()
	_load_debris()
	_deb_off = DebugTools.arg("kfx-deb-off") != ""
	_d_g.resize(DEB_CAP)        # (Packed 배열은 값 형식이라 하나씩)
	_d_v.resize(DEB_CAP)
	_d_t0.resize(DEB_CAP)
	_d_t1.resize(DEB_CAP)
	_d_t1.fill(-1.0)
	_d_z0.resize(DEB_CAP)
	_d_vz.resize(DEB_CAP)
	_d_tl.resize(DEB_CAP)
	_d_vb.resize(DEB_CAP)
	_d_col.resize(DEB_CAP)
	_d_id.resize(DEB_CAP)
	_d_k.resize(DEB_CAP)
	_soul_fx = VfxLib.get_fx(&"vfx_neok_pickup")
	_build_atlas(_soul_fx)


static func _bf(path: String, def: float) -> float:
	return Data.num("feedback_matrix", "big_fx." + path, def)


static func _bf2(path: String, def: Vector2) -> Vector2:
	var v: Variant = Data.get_value("feedback_matrix", "big_fx." + path, null)
	if v is Array and v.size() >= 2:
		return Vector2(float(v[0]), float(v[1]))
	return def


func _load_big() -> void:
	bf_rel_life = _bf("release.life_s", 0.4)
	bf_ray_glow = _bf("release.ray_glow_ticks", 3.0) / 60.0
	bf_rring_life = _bf("release.ring_life_s", 0.25)
	bf_rring = _bf2("release.ring_r", Vector2(4, 16))
	bf_rring_el = _bf2("release.ring_r_elite", Vector2(6, 24))
	bf_mote_t0 = _bf("release.mote_t0_s", 0.05)
	bf_rise = _bf("release.mote_rise_px", 28.0)
	bf_rel_live = int(_bf("release.live", 28))
	bf_rel_live_crowd = int(_bf("release.live_crowd", 18))
	bf_rel_sep = _bf("release.sep_px", 32.0)
	bf_rel_sep_s = _bf("release.sep_s", 0.25)
	bf_rel_near = _bf("release.near_px", 48.0)
	bf_rshard_life = _bf("release.shard_life_s", 0.4)
	bf_soul2_max = int(_bf("release.soul_x2_live", 6))
	bf_rel_ring_crowd = _bf("release.ring_crowd", 0.0) > 0.5
	bf_ch_win = _bf("chain.window_s", 0.25)
	bf_ch_rad = _bf("chain.radius_px", 48.0)
	bf_ch_n = int(_bf("chain.min_n", 5))
	bf_ch_life = _bf("chain.life_s", 0.5)
	bf_ch_ring = _bf2("chain.ring_r", Vector2(8, 40))
	bf_ch_petals = int(_bf("chain.petals", 6))
	bf_ch_live = clampi(int(_bf("chain.live", 2)), 0, BLOOM_CAP)
	bf_ch_iv = _bf("chain.interval_s", 1.0)
	bf_tc_ring_life = _bf("toechi.ring_life_s", 0.16)
	bf_tc_ring = _bf2("toechi.ring_r", Vector2(5, 14))
	bf_tc_ring_big = _bf2("toechi.ring_r_big", Vector2(6, 18))
	bf_tc_life = _bf("toechi.shard_life_s", 0.3)
	bf_tc_live = int(_bf("toechi.live", 24))
	bf_tc_live_crowd = int(_bf("toechi.live_crowd", 16))


static func _fx_big() -> bool:
	return Juice.fx_big


## 처치 반응 층(3회차): Juice.kill_react(A 가 만든다 — 없으면 켬).
static func _kr_on() -> bool:
	var v: Variant = Juice.get(&"kill_react")
	return v == null or bool(v)


## 고리 정리 층(4회차): Juice.ring_tidy(없으면 끔 — 3회차 그림).
static func _rt_on() -> bool:
	var v: Variant = Juice.get(&"ring_tidy")
	return v != null and bool(v)


static func _rt_col(path: String, def: Color) -> Color:
	var v: Variant = Data.get_value("feedback_matrix", "ring_tidy.souls." + path, null)
	if v is Array and v.size() >= 3:
		return Color(float(v[0]), float(v[1]), float(v[2]), 1.0)
	return def


static func _kd(path: String, def: float) -> float:
	return Data.num("feedback_matrix", "kill_react.debris." + path, def)


static func _kd2(path: String, def: Vector2) -> Vector2:
	var v: Variant = Data.get_value("feedback_matrix", "kill_react.debris." + path, null)
	if v is Array and v.size() >= 2:
		return Vector2(float(v[0]), float(v[1]))
	return def


static func _kd3(path: String, def: Vector3i) -> Vector3i:
	var v: Variant = Data.get_value("feedback_matrix", "kill_react.debris." + path, null)
	if v is Array and v.size() >= 3:
		return Vector3i(int(v[0]), int(v[1]), int(v[2]))
	return def


func _load_debris() -> void:
	rt_soul_grow = Data.num("feedback_matrix", "ring_tidy.souls.body_grow_px", rt_soul_grow)
	rt_soul_near_tint = _rt_col("near_tint", rt_soul_near_tint)
	dk_n = _kd3("toechi_n", dk_n)
	var rd: Vector2 = _kd2("toechi_red_n", Vector2(dk_red))
	dk_red = Vector2i(int(rd.x), int(rd.y))
	dk_fan = deg_to_rad(_kd("fan_deg", 50.0))
	dk_dist = _kd2("toechi_dist_px", dk_dist)
	dk_dist_el = _kd2("toechi_dist_px_elite", dk_dist_el)
	dk_z0 = _kd2("toechi_z0_px", dk_z0)
	dk_vz = _kd2("toechi_vz_px_s", dk_vz)
	dk_g = _kd("gravity_px_s2", dk_g)
	dk_bounce = _kd("bounce", dk_bounce)
	dk_life = _kd2("toechi_life_s", dk_life)
	var sz: Vector2 = _kd2("toechi_size_i", Vector2(dk_size))
	dk_size = Vector2i(clampi(int(sz.x), 0, DEB_CHUNK.size() - 1), clampi(int(sz.y), 0, DEB_CHUNK.size() - 1))
	var sze: Vector2 = _kd2("toechi_size_i_elite", Vector2(dk_size_el))
	dk_size_el = Vector2i(clampi(int(sze.x), 0, DEB_CHUNK.size() - 1), clampi(int(sze.y), 0, DEB_CHUNK.size() - 1))
	dk_delay = _kd("toechi_delay_s", dk_delay)
	df_n = _kd3("haewon_n", df_n)
	df_rise = _kd2("haewon_rise_px", df_rise)
	df_push = _kd2("haewon_push_px", df_push)
	df_life = _kd2("haewon_life_s", df_life)
	df_sway = _kd("haewon_sway_px", df_sway)
	df_stagger = _kd("haewon_stagger_s", df_stagger)
	df_fade = _kd("haewon_fade", df_fade)
	df_pair = _kd("haewon_pair_crowd", 1.0) > 0.5
	d_cap = clampi(int(_kd("cap", d_cap)), 16, DEB_CAP)
	d_cap_crowd = clampi(int(_kd("cap_crowd", d_cap_crowd)), 16, DEB_CAP)
	d_near = _kd("near_px", d_near)
	d_clip = _kd("clip_px", d_clip)
	kr_rel_rshard = _kd("r2_release_paper", 0.0) > 0.5
	kr_rel_star = _kd("r2_release_star_common", 0.0) > 0.5
	kr_rel_ring = _kd("r2_release_ring_common", 0.0) > 0.5
	kr_rel_soul = _kd("r2_release_soul", 1.0) > 0.5
	kr_rel_soul_small = _kd("r2_release_soul_small_crowd", 0.0) > 0.5
	_guard_no_teal = _kd("no_teal", 1.0) > 0.5
	df_grp = clampi(int(_kd("haewon_flake_grp", 1.0)), 0, 1)
	dg_n = _kd3("gold_n", dg_n)
	dg_dist = _kd2("gold_dist_px", dg_dist)
	dg_rise = _kd2("gold_rise_px", dg_rise)
	dg_fall = _kd("gold_fall_px_s", dg_fall)
	dg_life = _kd2("gold_life_s", dg_life)
	pop_life = (maxf(1.0, _kd("pop_ticks", 2.0)) + 0.5) / 60.0


## 처치 파편 한 건(hit_feedback._on_killed 에서 처치 순간에). haewon = 풀어 줌(흰), big = 정예 이상·치명·결단.
##   delay: 퇴치는 파열 틱까지(dk_delay). 난수 없음 — 변주는 핸들 해시 _h. 예산을 넘으면 조각 수를 줄인다(최소 2, 잘라 버리지 않음).
##   wait_s: 큰 쓸기(M5 반복 2 V) — 물결 앞머리가 그 자리에 닿는 때까지 늦춘다(흰 팡·조각 모두).
func debris(h: int, sid: StringName, pos: Vector2, haewon: bool, big: bool, crowd: bool, wait_s: float = 0.0) -> void:
	if _atlas == null or _id_dchunk < 0 or not _kr_on() or _deb_off:
		return
	var now: float = Game.anim_time() + wait_s
	var pal: PackedColorArray = _palette(sid)
	var pl: Player = Game.player as Player
	var dir: Vector2 = _kill_dir(h, pos, pl)
	var fan: float = dk_fan
	if pl != null:
		var away: Vector2 = pos - pl.render_pos
		var dl: float = away.length()
		# 무당 곁: 무당 반대쪽 부채꼴만(시체·파편이 무당 위로 날아와 덮지 않게). 조금 떨어져도 무당 쪽을 향하면 뒤집는다
		if dl < d_near and dl > 0.01:
			dir = away / dl
			fan = minf(fan, deg_to_rad(35.0))
		elif dl < d_near * 2.0 and dl > 0.01 and dir.dot(away) < 0.0:
			dir = away / dl
	var n: int
	if haewon:
		n = df_n.y if big else (df_n.z if crowd else df_n.x)
	else:
		n = dk_n.y if big else (dk_n.z if crowd else dk_n.x)
	# M5 반복 2 V: 짐이 크면 낱개 조각을 줄이고(무당·위협이 먼저), 큰 쓸기 동안(hush)은 물결이 말하게 한 조각만
	if not big:
		n = maxi(1, int(roundf(float(n) * lerpf(1.0, 0.6, FXB.load_k) * (1.0 - 0.7 * FXB.hush))))
	# 예산: 산 조각이 상한의 절반을 넘으면 비례로 줄인다(정예도 같은 규칙, 최소 1)
	var cap: int = int(float(d_cap_crowd if crowd else d_cap) * lerpf(1.0, 0.6, FXB.load_k))
	var live: int = _d_live + _d_new
	if live > cap / 2:
		var k: float = clampf(float(cap - live) / float(maxi(1, cap / 2)), 0.0, 1.0)
		var n2: int = maxi(1, int(roundf(float(n) * k)))
		if n2 < n:
			stat_deb_thin += 1
			n = n2
	stat_deb_kill += 1
	var base_ang: float = dir.angle()
	var foot: Vector2 = pos
	# 퇴치 파편은 날아가는 몸에서 터진다: 파열 틱(toechi_delay_s)에 몸이 가 있는 자리(EnemyManager.kill_body_off × 그때 진행 0.84)
	var boff: Vector2 = Vector2.ZERO
	if not haewon and _em_dir == 1 and Game.enemies != null and Game.enemies.has_method(&"kill_body_off"):
		var bo: Variant = Game.enemies.call(&"kill_body_off", h)
		if bo is Vector2:
			boff = (bo as Vector2) * 0.84
	var nred: int = 0 if haewon else mini(n - 1, dk_red.y if crowd else dk_red.x)
	# M2-E 금박(퇴치만): 조각 수와 같은 비율로 줄인다(최소 1)
	var ngold: int = 0
	if not haewon:
		var nfull: int = dk_n.y if big else (dk_n.z if crowd else dk_n.x)
		var ng0: int = dg_n.y if big else (dg_n.z if crowd else dg_n.x)
		ngold = ng0 if n >= nfull else maxi(1, int(roundf(float(ng0) * float(n) / float(maxi(1, nfull)))))
		ngold = mini(ngold, ng0)
		if not big and FXB.hush > 0.3:
			ngold = 0                           # 큰 쓸기: 금은 앞머리 고리 한 줄에만
	var pair: bool = haewon and crowd and not big and df_pair and _id_dpair >= 0
	if pair:
		n = (n + 1) / 2                     # 짝 도장 1개 = 조각 2장
	for i in n:
		var s0: int = h * 31 + i * 7
		# 부채꼴 안에 고르게(+해시 흔들림) — 한쪽으로 몰리지 않게
		var fi: float = (float(i) + 0.5) / float(n) * 2.0 - 1.0
		var ang: float = base_ang + fan * clampf(fi + (_h(s0, 1) - 0.5) * (1.6 / float(n)), -1.0, 1.0)
		var dv: Vector2 = Vector2.from_angle(ang)
		var col: Color
		if i < nred:
			col = COL_JK if (i & 1) == 0 else COL_JKHI
		else:
			col = pal[(i - nred) % pal.size()] if (i - nred) < pal.size() * 2 else pal[int(_h(s0, 2) * float(pal.size())) % pal.size()]
		var j: int = _d_slot()
		_d_k[j] = 1 if haewon else 0
		_d_col[j] = col
		if haewon:
			var life: float = lerpf(df_life.x, df_life.y, _h(s0, 3)) * (1.2 if big else 1.0)
			var t0: float = now + float(i) * df_stagger
			_d_t0[j] = t0
			_d_t1[j] = t0 + life
			_d_g[j] = foot + Vector2(roundf((_h(s0, 4) - 0.5) * 8.0), -lerpf(6.0, 20.0, _h(s0, 5)))   # 몸 여기저기서 떨어져 나온다
			_d_v[j] = dv * lerpf(df_push.x, df_push.y, _h(s0, 6)) * (1.3 if big else 1.0)
			_d_z0[j] = lerpf(df_rise.x, df_rise.y, _h(s0, 7)) * (1.25 if big else 1.0)
			_d_vz[j] = _h(s0, 8) * TAU
			_d_id[j] = (0 if big else df_grp) | (((1 + (i & 1)) << 2) if pair else 0)
			if pair:
				stat_deb += 1
				_d_new += 1
			_d_until = maxf(_d_until, t0 + life)
		else:
			var life2: float = lerpf(dk_life.x, dk_life.y, _h(s0, 3)) * (1.15 if big else 1.0)
			var t02: float = now + dk_delay
			var dist: Vector2 = dk_dist_el if big else dk_dist
			var z0: float = lerpf(dk_z0.x, dk_z0.y, _h(s0, 5))
			var vz: float = lerpf(dk_vz.x, dk_vz.y, _h(s0, 7))
			var g: float = maxf(100.0, dk_g)
			var tl: float = (vz + sqrt(vz * vz + 2.0 * g * z0)) / g          # 첫 착지
			_d_t0[j] = t02
			_d_t1[j] = t02 + life2
			_d_g[j] = foot + boff + Vector2(roundf((_h(s0, 4) - 0.5) * 6.0), 0.0)
			_d_v[j] = dv * lerpf(dist.x, dist.y, _h(s0, 6))
			_d_z0[j] = z0
			_d_vz[j] = vz
			_d_tl[j] = tl
			_d_vb[j] = (g * tl - vz) * dk_bounce                              # 착지 속도 × 반발
			var sr: Vector2i = dk_size_el if big else dk_size
			_d_id[j] = _id_dchunk + clampi(sr.x + int(_h(s0, 9) * float(sr.y - sr.x + 1)), sr.x, sr.y)
			_d_until = maxf(_d_until, t02 + life2)
		stat_deb += 1
		_d_new += 1
	# 금박: 파열 틱에 몸에서 처치 방향(±부채꼴 0.8)으로 — 떠올랐다가(0.25초) 펄럭이며 내려앉는다
	for gi in ngold:
		var s1: int = h * 37 + gi * 11 + 5
		var gf: float = (float(gi) + 0.5) / float(ngold) * 2.0 - 1.0
		var gang: float = base_ang + fan * 0.8 * clampf(gf + (_h(s1, 1) - 0.5) * 0.6, -1.0, 1.0)
		var jg: int = _d_slot()
		var glife: float = lerpf(dg_life.x, dg_life.y, _h(s1, 3)) * (1.15 if big else 1.0)
		var gt0: float = now + dk_delay
		_d_k[jg] = 2
		_d_col[jg] = GOLD_COLS[gi & 1]
		_d_t0[jg] = gt0
		_d_t1[jg] = gt0 + glife
		_d_g[jg] = foot + boff + Vector2(roundf((_h(s1, 4) - 0.5) * 6.0), 0.0)
		_d_v[jg] = Vector2.from_angle(gang) * lerpf(dg_dist.x, dg_dist.y, _h(s1, 6)) * (1.2 if big else 1.0)
		_d_z0[jg] = lerpf(8.0, 14.0, _h(s1, 5))                      # 시작 높이(몸 가운데쯤)
		_d_vz[jg] = _h(s1, 8) * TAU                                   # 펄럭임 위상
		_d_tl[jg] = lerpf(dg_rise.x, dg_rise.y, _h(s1, 7))            # 떠오름 px
		_d_vb[jg] = dg_fall * lerpf(0.8, 1.2, _h(s1, 9))              # 내려앉는 속도 px/s
		_d_id[jg] = 0 if big else 1                                   # 넋 조각 도장 단(0 큰 / 1 보통)
		_d_until = maxf(_d_until, gt0 + glife)
		stat_gold += 1
		_d_new += 1
	# 흰 팡(처치 순간 2틱): 퇴치만 — 해원은 풀림 점·빛살이 같은 자리를 맡는다
	if not haewon and _id_pop >= 0:
		var bh: float = 24.0
		var emn: Node = Game.enemies
		if emn != null and emn.has_method(&"body_h_of"):
			bh = float(int(emn.call(&"body_h_of", h & 4095)))
		_p_pos[_p_head] = foot + Vector2(0.0, -roundf(minf(bh, 48.0) * 0.5))
		_p_t[_p_head] = now
		_p_big[_p_head] = 1 if big else 0
		_p_head = (_p_head + 1) % POP_CAP
		_p_until = maxf(_p_until, now + pop_life)
		stat_pop += 1


## 링 버퍼 다음 칸(가득 차면 가장 오래된 칸을 덮는다 — 거의 끝난 조각).
func _d_slot() -> int:
	if _d_cnt >= DEB_CAP:
		_d_tail = (_d_tail + 1) % DEB_CAP
		_d_cnt -= 1
		stat_deb_over += 1
	var j: int = (_d_tail + _d_cnt) % DEB_CAP
	_d_cnt += 1
	return j


## 처치 방향: EnemyManager.kill_dir_of(handle)(있으면), 없거나 0 이면 무당 → 적, 그것도 0 이면 해시 각.
func _kill_dir(h: int, pos: Vector2, pl: Player) -> Vector2:
	var em: Node = Game.enemies
	if em != null:
		if _em_dir < 0:
			_em_dir = 1 if em.has_method(&"kill_dir_of") else 0
		if _em_dir == 1:
			var v: Variant = em.call(&"kill_dir_of", h)
			if v is Vector2 and (v as Vector2).length_squared() > 0.0001:
				stat_deb_dir += 1
				return (v as Vector2).normalized()
	if pl != null:
		var a: Vector2 = pos - pl.render_pos
		if a.length_squared() > 0.01:
			return a.normalized()
	return Vector2.from_angle(_h(h, 41) * TAU)


## 종의 몸 대표 색 2~3개: 그 종 MultiMesh 아틀라스(EnemyManager 가 이미 만든 텍스처)의 첫 칸을 한 번만 읽어 캐시.
##   먹 테(어두운 픽셀)는 빼고 4비트 양자화 빈도순, 서로 다른 색만. 규칙 색 지키기(_guard_col). 못 읽으면(웹 되읽기 실패 등) 무채 기본.
func _palette(sid: StringName) -> PackedColorArray:
	if _pal.has(sid):
		return _pal[sid]
	var out: PackedColorArray = PackedColorArray()
	var em: Node = Game.enemies
	if em != null:
		var idx: int = int((em.get("sp_index") as Dictionary).get(sid, -1)) if em.get("sp_index") is Dictionary else -1
		var mms: Variant = em.get("sp_mm")
		if idx >= 0 and mms is Array and idx < (mms as Array).size():
			var mmi: MultiMeshInstance2D = (mms as Array)[idx] as MultiMeshInstance2D
			if mmi != null and mmi.texture != null:
				var cell: Vector2 = Vector2.ZERO
				var mat: ShaderMaterial = mmi.material as ShaderMaterial
				if mat != null:
					var cv: Variant = mat.get_shader_parameter("cell_size")
					if cv is Vector2:
						cell = cv
				out = _palette_from(mmi.texture.get_image(), cell)
	if out.is_empty():
		out = PackedColorArray([Color(0.62, 0.58, 0.52), Color(0.45, 0.42, 0.40), COL_HANJI_DK])
	_pal[sid] = out
	if Game.autotest:
		var hs: PackedStringArray = PackedStringArray()
		for c: Color in out:
			hs.append(c.to_html(false))
		print("[kill_fx] pal %s %s" % [sid, ",".join(hs)])
	return out


static func _palette_from(img: Image, cell: Vector2) -> PackedColorArray:
	var out: PackedColorArray = PackedColorArray()
	if img == null or img.is_empty():
		return out
	if img.is_compressed():
		img.decompress()
	if img.get_format() != Image.FORMAT_RGBA8:
		img.convert(Image.FORMAT_RGBA8)
	var w: int = img.get_width()
	var cw: int = mini(w, int(cell.x)) if cell.x > 0.0 else mini(w, 64)
	var ch: int = mini(img.get_height(), int(cell.y)) if cell.y > 0.0 else mini(img.get_height(), 64)
	var data: PackedByteArray = img.get_data()
	var cnt: Dictionary = {}
	var sums: Dictionary = {}
	for y in ch:
		var row: int = y * w * 4
		for x in cw:
			var o: int = row + x * 4
			if data[o + 3] < 128:
				continue
			var r: int = data[o]
			var g: int = data[o + 1]
			var b: int = data[o + 2]
			if maxi(r, maxi(g, b)) < 48:
				continue                     # 먹 테·그림자
			var key: int = ((r >> 4) << 8) | ((g >> 4) << 4) | (b >> 4)
			cnt[key] = int(cnt.get(key, 0)) + 1
			var sm: Vector3i = sums.get(key, Vector3i.ZERO)
			sums[key] = sm + Vector3i(r, g, b)
	var keys: Array = cnt.keys()
	keys.sort_custom(func(a: int, b: int) -> bool: return int(cnt[a]) > int(cnt[b]) or (int(cnt[a]) == int(cnt[b]) and a < b))
	var picked: Array[Color] = []
	for kk: int in keys:
		var n: int = int(cnt[kk])
		var s3: Vector3i = sums[kk]
		var c: Color = Color(float(s3.x) / (255.0 * n), float(s3.y) / (255.0 * n), float(s3.z) / (255.0 * n), 1.0)
		var ok: bool = true
		for pc: Color in picked:
			if Vector3(c.r - pc.r, c.g - pc.g, c.b - pc.b).length() < 0.16:
				ok = false
				break
		if ok:
			picked.append(c)
			if picked.size() >= 3:
				break
	for pc2: Color in picked:
		out.append(_guard_col(pc2))
	return out


## 규칙 색 지키기(design/18·19): 순백 없음(흰 몸은 한지 쪽 회백, v ≤ 0.82), 청(#2a5caa 계열 = 적 탄) → 청록/보라로,
##   금(#f5d66b 계열 = 무당) → 황토로 어둡게. 명도는 한 단 올린다(v×1.15+0.06, 0.42~0.86 — 같은 색 무리 위·어두운 바닥에서 읽히게).
static var _guard_no_teal: bool = false


static func _guard_col(c: Color) -> Color:
	var hh: float = c.h
	var ss: float = c.s
	var vv: float = c.v
	if ss < 0.18 and vv > 0.78:
		var w: Color = c.lerp(COL_HANJI_DK, 0.35)
		hh = w.h
		ss = w.s
		vv = minf(w.v, 0.82)
	if hh >= 0.53 and hh <= 0.70 and ss > 0.25:
		# 청(적 탄) 쪽 몸 색: 보라 쪽은 보라로, 청록 쪽은 무채(한지 회백)로 — M2-E: 청록 파편 없음(예전 0.48 청록 이동 폐지)
		if hh > 0.615:
			hh = 0.75
			ss *= 0.8
		else:
			ss = minf(ss, 0.12)
	if _guard_no_teal and hh >= 0.40 and hh <= 0.70:
		ss = minf(ss, 0.12)                          # kill_react 켬: 청록·청 파편 없음(적 탄 청과 헷갈렸다 — r3 블라인드 가시성) → 무채(먹·회백)
	if hh >= 0.10 and hh <= 0.175 and ss > 0.30 and vv > 0.72:
		hh = 0.085
		vv = 0.64
	vv = clampf(vv * 1.15 + 0.06, 0.42, 0.86)          # 무리 몸(같은 색) 위에서 읽히게 한 단 밝게
	return Color.from_hsv(hh, ss, vv, 1.0)


## 처치 한 건(퇴치 파열 틱). big = 정예 이상·치명(파열 scale 2 는 호출자가). seed = 적 핸들.
func burst(pos: Vector2, big: bool, seed: int, crowd: bool) -> void:
	var now: float = Game.anim_time()
	_crowd = crowd
	var live: int = 0
	var live_big: int = 0
	var free: int = -1
	for k in BURST_CAP:
		var t0: float = _b_t[k]
		if t0 >= 0.0 and now >= t0 and now - t0 < (bf_tc_life if _b_sz[k] != 0 else SHARD_LIFE):
			live += 1
			live_big += int(_b_sz[k])
		elif free < 0:
			free = k
	var cap: int = BURST_LIVE_CROWD if crowd else BURST_LIVE   # 정예·결단(big)은 상한 밖
	var sz: int = 0
	if _fx_big():
		# 크게: 동시 24(군중 16)까지 큰 판, 넘치면 작은 판(작은 판은 1회차 상한을 따로 센다)
		if big or live_big < (bf_tc_live_crowd if crowd else bf_tc_live):
			sz = 1
		elif live - live_big >= cap:
			free = -1
	elif live >= cap and not big:
		free = -1
	if free < 0:
		stat_cut += 1
	else:
		_b_pos[free] = pos
		_b_t[free] = now
		_b_big[free] = 1 if big else 0
		_b_seed[free] = seed
		_b_sz[free] = sz
		_b_until = maxf(_b_until, now + (bf_tc_life if sz != 0 else SHARD_LIFE))
		stat_bursts += 1
		stat_burst_big += sz
	# 넋 빠짐: 0.25초 창 6(군중 3), 정예 이상은 예외
	if Game.anim_tick() - _win_t0 >= 15:
		_win_t0 = Game.anim_tick()
		_win_souls = 0
	if _win_souls >= (3 if crowd else 6) and not big:
		return
	var sf: int = -1
	var oldest: float = INF
	for k2 in SOUL_CAP:
		if _s_t[k2] < 0.0 or now - _s_t[k2] >= SOUL_LIFE:
			sf = k2
			break
		if _s_t[k2] < oldest:
			oldest = _s_t[k2]
			sf = k2
	_win_souls += 1
	_s_pos[sf] = pos
	_s_t[sf] = now
	_s_seed[sf] = seed
	_s_until = maxf(_s_until, now + SOUL_LIFE)
	stat_souls += 1


## 해원 처치 표지(흰 무구 처치 — 빛기둥 시트 예산과 무관하게 처치마다). big = 정예 이상(상한 밖·큰 고리·점 5개).
## 무당 몸 상자 확장(±16, −42~+6) 안에서 난 해원은 전부 생략(그 자리는 빛기둥도 없다 — 몸을 덮지 않게).
func release(pos: Vector2, big: bool, seed: int, crowd: bool) -> void:
	var now: float = Game.anim_time()
	var fxb: bool = _fx_big()
	if fxb:
		_chain_note(pos, seed, now)
	var c: Vector2 = pos + Vector2(0, -12)
	var pl: Player = Game.player as Player
	if pl != null and _in_box_ext(c - pl.render_pos):
		stat_release_body += 1
		return
	var live: int = 0
	var live_big: int = 0
	var free: int = -1
	var oldest: float = INF
	var oi: int = 0
	var clump: bool = false
	var sep2: float = bf_rel_sep * bf_rel_sep
	for k in REL_CAP:
		var t0: float = _r_t[k]
		if t0 >= 0.0 and now >= t0 and now - t0 < (bf_rel_life if _r_sz[k] != 0 else REL_LIFE):
			live += 1
			live_big += int(_r_sz[k])
			if _r_sz[k] != 0 and now - t0 < bf_rel_sep_s and _r_pos[k].distance_squared_to(pos) < sep2:
				clump = true
			if t0 < oldest:
				oldest = t0
				oi = k
		elif free < 0:
			free = k
	var sz: int = 0
	if fxb:
		# 크게: 동시 28(군중 18)까지 빛 터짐, 넘치면 작은 판(1회차 크기)으로 대체 — 잘라 버리지 않는다(칸이 다 찼을 때만)
		# 뭉침(같은 무리에서 막 시작한 큰 판이 bf_rel_sep 안): 작은 판 — 무리 전체는 연쇄 풀림이 크게 대신 말한다
		if big or (live_big < (bf_rel_live_crowd if crowd else bf_rel_live) and not clump):
			sz = 1
		elif clump:
			stat_rel_clump += 1
	elif not big and live >= (REL_LIVE_CROWD if crowd else REL_LIVE):
		stat_release_cut += 1
		return
	if free < 0:
		if not big:
			stat_release_cut += 1
			return
		free = oi                                  # 정예: 가장 오래된 칸을 밀어낸다
	_r_pos[free] = pos
	_r_t[free] = now
	# 비트 1 정예 · 비트 2 군중 · 비트 4 무당 곁(크게 판 그림 고르기 — 곁이면 고리·빛살 없이 조각·넋만: 흰 고리가 무당을 찾기 어렵게 했다)
	var near: bool = pl != null and not big and (c - pl.render_pos - Vector2(0, -18)).length_squared() < bf_rel_near * bf_rel_near
	# 비트 8 무당 둘레(곁 바깥 ~ +24px): 3회차 켬이어도 2회차 고리·빛살 유지 — 빼면 그 밑 2회차 몸 디졸브의 순백이 무당 상자 가에 드러났다(white_body, 통합 검토)
	var rim_r: float = bf_rel_near + 24.0
	var rim: bool = pl != null and not near and (c - pl.render_pos - Vector2(0, -18)).length_squared() < rim_r * rim_r
	_r_big[free] = (1 if big else 0) | (2 if crowd else 0) | (4 if near else 0) | (8 if rim else 0)
	_r_seed[free] = seed
	_r_sz[free] = sz
	_r_until = maxf(_r_until, now + (bf_rel_life if sz != 0 else REL_LIFE))
	stat_release += 1
	if sz != 0:
		stat_rel_big += 1
	else:
		stat_rel_small += 1


## 연쇄 풀림 판정: 최근 bf_ch_win 초 안, 이 자리 반경 bf_ch_rad 안 풀어 줌이 bf_ch_n 이상이면 그 무리 중심에 큰 풀림.
##   화면 동시 bf_ch_live, bf_ch_iv 초 간격. 몸 상자에서 생략된 풀어 줌도 센다(무리는 무리다).
func _chain_note(pos: Vector2, seed: int, now: float) -> void:
	_hist_pos[_hist_head] = pos
	_hist_t[_hist_head] = now
	_hist_head = (_hist_head + 1) % HIST_N
	if now - _bl_last < bf_ch_iv or bf_ch_live <= 0:
		return
	var r2: float = bf_ch_rad * bf_ch_rad
	var n: int = 0
	var sum: Vector2 = Vector2.ZERO
	for k in HIST_N:
		var t: float = _hist_t[k]
		if now - t <= bf_ch_win and now >= t and _hist_pos[k].distance_squared_to(pos) <= r2:
			n += 1
			sum += _hist_pos[k]
	if n < bf_ch_n:
		return
	var slot: int = -1
	var live: int = 0
	for b in BLOOM_CAP:
		if _bl_t[b] >= 0.0 and now - _bl_t[b] < bf_ch_life:
			live += 1
		elif slot < 0:
			slot = b
	if slot < 0 or live >= bf_ch_live:
		return
	_bl_last = now
	_bl_pos[slot] = sum / float(n)
	_bl_t[slot] = now
	_bl_seed[slot] = seed
	_bl_until = maxf(_bl_until, now + bf_ch_life)
	stat_bloom += 1


## 피격 표지: 스파크 예산에 깎인 타격 자리에 5px 십자 2틱(흰 무구 = 한지, 붉은·치명 = jk-hi). 화면 동시 HIT_CAP.
func hit_mark(pos: Vector2, white: bool, crit: bool) -> void:
	var now: float = Game.anim_time()
	for k in HIT_CAP:
		var t0: float = _h_t[k]
		if t0 < 0.0 or now - t0 >= HIT_LIFE or now < t0:
			_h_pos[k] = pos
			_h_t[k] = now
			var hw: bool = white and not crit
			if _fx_big() and _id_bhit >= 0:
				_h_id[k] = _id_bhit + (1 if hw else 0)        # 크게: 8×8(2px 십자)
			else:
				_h_id[k] = ID_HIT_W if hw else ID_HIT_R
			_h_until = maxf(_h_until, now + HIT_LIFE)
			stat_hit_marks += 1
			return
	stat_hit_cut += 1


static func _h(seed: int, salt: int) -> float:
	var x: int = (seed * 2654435761 + salt * 40503) & 0x7fffffff
	x = ((x >> 13) ^ x) * 1274126177 & 0x7fffffff
	return float(x % 1000) / 1000.0


## 몸 상자 확장(±16, −42~+6): 중심 기준 생략 판정.
static func _in_box_ext(rel: Vector2) -> bool:
	return absf(rel.x) < 16.0 and rel.y > -42.0 and rel.y < 6.0


func _process(_dt: float) -> void:
	# 살아 있는 칸이 있거나 지난 프레임에 그렸을 때만(빈 프레임 다시 그리기 0)
	var now: float = Game.anim_time()
	if _drew_last or now < _b_until or now < _s_until or now < _r_until or now < _h_until or now < _bl_until or now < _d_until or now < _p_until:
		queue_redraw()


## 도장 1개(여운용 — 몸 상자 검사 없음).
func _stamp(id: int, c: Vector2, a: float) -> void:
	var r: Rect2 = _src[id]
	draw_texture_rect_region(_atlas, Rect2(c + _off[id], r.size), r, Color(1, 1, 1, a))


## 표지 도장(십자·고리·풀림 점·넋 오름·피격 표지): 무당 몸 상자(±14, −40~+4)에 1px 이라도 걸리면 생략.
func _mark(id: int, c: Vector2, a: float) -> void:
	var r: Rect2 = _src[id]
	var dst: Rect2 = Rect2(c + _off[id], r.size)
	if _hole_on and dst.intersects(_hole):
		return
	draw_texture_rect_region(_atlas, dst, r, Color(1, 1, 1, a))


## ×2 도장(정수 배 — 최근접이라 픽셀이 고르다). 무당 몸 상자 +8px 에 걸리면 그리지 않고 false(호출자가 ×1 로).
func _mark2(id: int, c: Vector2, a: float) -> bool:
	var r: Rect2 = _src[id]
	var dst: Rect2 = Rect2(c + _off[id] * 2.0, r.size * 2.0)       # 중심 기준 왼쪽 위 오프셋도 2배
	if _hole_on and dst.intersects(_hole.grow(8.0)):
		return false
	draw_texture_rect_region(_atlas, dst, r, Color(1, 1, 1, a))
	return true


## 큰 도장(고리·꽃잎·빛기둥): 무당 몸 상자를 잘라 내고 나머지만 그린다(상자 안 0px, 같은 텍스처라 묶음 그대로).
func _mark_clip(id: int, c: Vector2, a: float, tint: Color = Color.WHITE) -> void:
	var r: Rect2 = _src[id]
	var dst: Rect2 = Rect2(c + _off[id], r.size)
	var mod: Color = Color(tint.r, tint.g, tint.b, a)
	if not (_hole_on and dst.intersects(_hole)):
		draw_texture_rect_region(_atlas, dst, r, mod)
		return
	var hi: Rect2 = dst.intersection(_hole)
	var d0: Vector2 = dst.position
	var d1: Vector2 = dst.end
	# 위·아래 띠(전체 폭), 가운데 줄의 왼쪽·오른쪽
	if hi.position.y > d0.y:
		_sub(r, dst, Rect2(d0, Vector2(dst.size.x, hi.position.y - d0.y)), mod)
	if hi.end.y < d1.y:
		_sub(r, dst, Rect2(Vector2(d0.x, hi.end.y), Vector2(dst.size.x, d1.y - hi.end.y)), mod)
	if hi.position.x > d0.x:
		_sub(r, dst, Rect2(Vector2(d0.x, hi.position.y), Vector2(hi.position.x - d0.x, hi.size.y)), mod)
	if hi.end.x < d1.x:
		_sub(r, dst, Rect2(Vector2(hi.end.x, hi.position.y), Vector2(d1.x - hi.end.x, hi.size.y)), mod)


func _sub(src: Rect2, dst: Rect2, part: Rect2, mod: Color) -> void:
	draw_texture_rect_region(_atlas, part, Rect2(src.position + (part.position - dst.position), part.size), mod)


func _draw() -> void:
	if _atlas == null:
		return
	var us0: int = Time.get_ticks_usec() if Game.autotest else 0
	var now: float = Game.anim_time()
	var pl: Player = Game.player as Player
	var pfoot: Vector2 = K.rndv(pl.render_pos) if pl != null else Vector2.ZERO
	var tgt: Vector2 = (pl.render_pos + Vector2(0, -float(pl.cam_lift))) if pl != null else Vector2.ZERO
	var my_a: float = clampf(float(Juice.my_fx_alpha), 0.0, 1.0)
	_hole_on = pl != null
	_hole = Rect2(pfoot + Vector2(-14, -40), Vector2(29, 45))
	# 순백 금지 상자: 몸 상자 + 16px(design/19 §5.1 — 순백은 풀어 줌 심에만, 무당 곁에는 0px)
	var white_ok_box: Rect2 = _hole.grow(16.0) if pl != null else Rect2()
	var drew: bool = false
	_soul2_n = 0
	_kr_draw = _kr_on()
	_rt_draw = _rt_on()
	# 처치 파편(3회차): 맨 아래 층(십자·넋·고리가 위). 링 버퍼 산 구간만 돈다
	if now < _d_until and _d_cnt > 0:
		var dus0: int = Time.get_ticks_usec() if Game.autotest else 0
		drew = _draw_debris(now, my_a, _hole.grow(d_clip) if pl != null else Rect2()) or drew
		if Game.autotest:
			var dus: float = float(Time.get_ticks_usec() - dus0)
			stat_deb_us = dus if stat_deb_us <= 0.0 else lerpf(stat_deb_us, dus, 0.02)
	else:
		_d_live = 0
		_d_new = 0
	# 파열: 0~2틱 한지 십자 11px(정예·치명 15px, 먹 받침) + 터지는 고리 → 조각 4개(군중 3) 0.22초. 파열 1개 = 도장 ≤3
	#   크게(sz 1): 고리 r 5→14(정예·치명 6→18) 0.16초 → 조각 8개 0.3초 → 십자 15px(21px)가 맨 위. 고리·조각은 몸 상자만 잘라 낸다.
	if now < _b_until:
		for k in BURST_CAP:
			var t0: float = _b_t[k]
			if t0 < 0.0:
				continue
			var age: float = now - t0
			var bsz: bool = _b_sz[k] != 0
			var life: float = bf_tc_life if bsz else SHARD_LIFE
			if age >= life:
				_b_t[k] = -1.0
				continue
			if age < 0.0:
				continue
			drew = true
			var c: Vector2 = K.rndv(_b_pos[k] + Vector2(0, -12))
			var big: bool = _b_big[k] != 0
			var v: int = int(_h(_b_seed[k], 11) * 4.0) & 3
			if bsz:
				var in_box: bool = pl != null and _in_box_ext(c - pfoot)
				if age < bf_tc_ring_life and not in_box:
					var rk1: float = age / bf_tc_ring_life
					var rg: Vector2 = bf_tc_ring_big if big else bf_tc_ring
					var rr1: int = int(roundf(lerpf(rg.x, rg.y, 1.0 - (1.0 - rk1) * (1.0 - rk1))))
					_mark_clip(_id_bring_jk + clampi(rr1 - RING_JK_R0, 0, _bring_n - 1), c, 1.0 if rk1 < 0.6 else 0.55)
				var kt1: float = age / life
				var sa1: float = (1.0 if kt1 < 0.4 else (1.0 - kt1) / 0.6) * my_a
				if sa1 > 0.02:
					var st1: int = mini(4, int(kt1 * 5.0))
					_mark_clip(_id_bshard + (20 + (v & 1) * 5 if big else v * 5) + st1, c, sa1)
				if age < CROSS_LIFE and not in_box:
					_mark(_id_bcross + (1 if big else 0), c, 1.0)
				continue
			# 중심이 몸 상자 확장 안이면 십자·고리 생략(조각만)
			if not (pl != null and _in_box_ext(c - pfoot)):
				if age < CROSS_LIFE:
					_mark(ID_CROSS_B if big else ID_CROSS_S, c, 1.0)
				if age < RING_LIFE:
					# 터지는 고리: 반경 4 → 8(정예 11), 2px(바깥 jk-hi + 안 한지), 계단 감쇠
					var rk: float = age / RING_LIFE
					var rr: int = int(roundf(4.0 + ((11.0 if big else 8.0) - 4.0) * (1.0 - (1.0 - rk) * (1.0 - rk))))
					_mark(ID_RING_JK + clampi(rr - RING_JK_R0, 0, RING_JK_N - 1), c, 1.0 if rk < 0.5 else 0.5)
			var kt: float = age / SHARD_LIFE
			var sa: float = (1.0 - kt) * my_a
			if sa <= 0.02:
				continue
			var st: int = mini(4, int(kt * 5.0))
			var sid: int
			if big:
				sid = ID_SHARDB + (v & 1) * 5 + st
			elif _crowd:
				sid = ID_SHARD3 + v * 5 + st
			else:
				sid = ID_SHARD4 + v * 5 + st
			_mark(sid, c, sa)          # 조각도 몸 상자에 걸리면 생략(무당 몸 위 0px)
	# 넋 빠짐: 12px 떠오름(0.1초) → 무당 쪽으로 빨려 듦(ease-in) → 0.35초 또는 몸 상자 둘레에 닿으면 소멸. 넋 1개 = 도장 1
	if now < _s_until:
		var use_f: bool = _soul_f_n > 0 and not _crowd
		for k2 in SOUL_CAP:
			if _s_t[k2] < 0.0:
				continue
			var age2: float = now - _s_t[k2]
			if age2 >= SOUL_LIFE or age2 < 0.0:
				if age2 >= SOUL_LIFE:
					_s_t[k2] = -1.0
				continue
			drew = true
			var start: Vector2 = _s_pos[k2] + Vector2(0, -12)
			var up: Vector2 = start + Vector2(0, -12)
			var p: Vector2
			if age2 < 0.1:
				p = start.lerp(up, age2 / 0.1)
			else:
				var u: float = (age2 - 0.1) / (SOUL_LIFE - 0.1)
				p = up.lerp(tgt, u * u)
				p.x += sin(u * 9.0 + _h(_s_seed[k2], 7) * TAU) * 3.0 * (1.0 - u)
			var q2: Vector2 = K.rndv(p)
			# 무당 몸 상자(±16, −42~+6) + SOUL_KILL_PX 안: 즉시 소멸(슬롯 비움) — 몸 위 같은 길에 넋이 쌓여 기둥이 되지 않게
			if pl != null and age2 >= 0.1:
				var rel: Vector2 = q2 - pl.render_pos
				if absf(rel.x) < 16.0 + SOUL_KILL_PX and rel.y > -42.0 - SOUL_KILL_PX and rel.y < 6.0 + SOUL_KILL_PX:
					_s_t[k2] = -1.0
					stat_soul_absorbed += 1
					continue
			var a: float = (1.0 if age2 < 0.22 else clampf((SOUL_LIFE - age2) / 0.13, 0.0, 1.0)) * my_a
			if a <= 0.02:
				continue
			if use_f:
				_stamp(ID_SOUL_F + int(age2 * 16.0) % _soul_f_n, q2, a)    # 2색(jk-hi 테 + 한지 심)을 구운 그림 1장
			else:
				_stamp(ID_SOUL_S, q2, a)                                     # 군중: 5px 넋불
	# 해원 표지: 풀림 점 2틱 → 한지 고리 r 3→9(정예 4→13) 0.18초 → 넋 오름 점 0.05~0.35초(18px 위로). 표지 1개 = 도장 ≤3
	if now < _r_until:
		for k3 in REL_CAP:
			var t3: float = _r_t[k3]
			if t3 < 0.0:
				continue
			var age3: float = now - t3
			var rsz: bool = _r_sz[k3] != 0
			if age3 >= (bf_rel_life if rsz else REL_LIFE):
				_r_t[k3] = -1.0
				continue
			if age3 < 0.0:
				continue
			drew = true
			var c3: Vector2 = K.rndv(_r_pos[k3] + Vector2(0, -12))
			if pl != null and _in_box_ext(c3 - pfoot):
				continue                                   # 무당이 그 자리로 걸어 들어왔다 — 전부 생략
			var big3: bool = (_r_big[k3] & 1) != 0
			if rsz:
				_draw_release_big(c3, age3, big3, _r_seed[k3], white_ok_box, my_a, (_r_big[k3] & 2) != 0, (_r_big[k3] & 4) != 0, (_r_big[k3] & 8) != 0)
				continue
			if age3 < REL_DOT_LIFE:
				_mark(ID_REL_DOT, c3, 1.0)
			if age3 < REL_RING_LIFE:
				var rk3: float = age3 / REL_RING_LIFE
				var e3: float = 1.0 - (1.0 - rk3) * (1.0 - rk3)
				var r3: int = int(roundf(lerpf(4.0 if big3 else 3.0, 13.0 if big3 else 9.0, e3)))
				_mark(ID_RING_HW + clampi(r3 - RING_HW_R0, 0, RING_HW_N - 1), c3, 1.0 if rk3 < 0.5 else 0.5)
			if age3 >= REL_MOTE_T0:
				var u3: float = (age3 - REL_MOTE_T0) / (REL_LIFE - REL_MOTE_T0)
				var ma: float = my_a * (1.0 if age3 < REL_MOTE_DK else clampf((REL_LIFE - age3) / (REL_LIFE - REL_MOTE_DK), 0.0, 1.0))
				if ma > 0.02:
					var sd: int = _r_seed[k3]
					var mv: int = int(_h(sd, 9) * 4.0) & 3
					var mx: float = roundf((_h(sd, 5) * 2.0 - 1.0) * 2.0)
					var mc: Vector2 = c3 + Vector2(mx, -roundf(REL_RISE * (1.0 - (1.0 - u3) * (1.0 - u3))))
					_mark((ID_MOTE5 if big3 else ID_MOTE3) + mv * 5 + mini(4, int(u3 * 5.0)), mc, ma)
	# 큰 풀림(연쇄): 고리 r 8→40(먹 바깥 + 한지 2px + 안쪽 한지_dk 1px) 0.35초 ease-out + 꽃잎 6장이 고리를 따라 돌며 퍼진다, 0.5초
	if now < _bl_until:
		for b5 in BLOOM_CAP:
			var t5: float = _bl_t[b5]
			if t5 < 0.0:
				continue
			var age5: float = now - t5
			if age5 >= bf_ch_life:
				_bl_t[b5] = -1.0
				continue
			if age5 < 0.0:
				continue
			drew = true
			_draw_bloom(K.rndv(_bl_pos[b5] + Vector2(0, -12)), age5, _bl_seed[b5], my_a)
	# 피격 표지 2틱
	if now < _h_until:
		for k4 in HIT_CAP:
			var t4: float = _h_t[k4]
			if t4 < 0.0:
				continue
			var age4: float = now - t4
			if age4 >= HIT_LIFE:
				_h_t[k4] = -1.0
				continue
			if age4 < 0.0:
				continue
			drew = true
			_mark(int(_h_id[k4]), K.rndv(_h_pos[k4]), 1.0)
	# 흰 팡(M2-E, 처치 순간 2틱) — 맨 위
	if now < _p_until:
		drew = _draw_pops(now) or drew
	_drew_last = drew
	if Game.autotest and drew:
		var us: int = Time.get_ticks_usec() - us0
		stat_draw_us = float(us) if stat_draw_us <= 0.0 else lerpf(stat_draw_us, float(us), 0.02)
		stat_draw_us_max = maxi(stat_draw_us_max, us)


## 흰 팡(M2-E): 처치 순간 몸 가운데 2틱. 0틱째 마름모·1틱째 4갈래(같은 도장 번호 + 0/1). 무당 몸 상자에 걸리면 생략(_mark).
func _draw_pops(now: float) -> bool:
	var any: bool = false
	for k in POP_CAP:
		var t0: float = _p_t[k]
		if t0 < 0.0:
			continue
		var age: float = now - t0
		if age >= pop_life:
			_p_t[k] = -1.0
			continue
		if age < 0.0:
			continue
		any = true
		var fr: int = 0 if age < 1.0 / 60.0 else 1
		_mark(_id_pop + (2 if _p_big[k] != 0 else 0) + fr, K.rndv(_p_pos[k]), 1.0)
	return any


## 처치 파편 그리기. 산 조각 수를 _d_live 에(예산), 앞쪽 끝난 칸은 꼬리를 당긴다. 도장 1개/조각, 몸 상자+clip 에 걸리면 생략.
func _draw_debris(now: float, my_a: float, clip: Rect2) -> bool:
	var alive: int = 0
	var lead: int = 0
	var leading: bool = true
	var g: float = maxf(100.0, dk_g)
	var e: float = dk_bounce
	var clip_on: bool = clip.has_area()
	for jj in _d_cnt:
		var j: int = (_d_tail + jj) % DEB_CAP
		var t1: float = _d_t1[j]
		if now >= t1:
			if leading:
				lead += 1
			continue
		leading = false
		alive += 1
		var a: float = now - _d_t0[j]
		if a < 0.0:
			continue
		var col: Color = _d_col[j]
		var sid: int
		var p: Vector2
		var al: float
		if _d_k[j] == 0:
			# 퇴치 덩어리: 높이 z(처음 위 속도·중력·튐 2번), 바닥 이동은 착지 뒤 조금 더 미끄러지며 멈춘다
			var tl: float = _d_tl[j]
			var z: float = 0.0
			if a < tl:
				z = _d_z0[j] + _d_vz[j] * a - 0.5 * g * a * a
			else:
				var b: float = a - tl
				var vb: float = _d_vb[j]
				for _bi in 2:
					var fl: float = 2.0 * vb / g
					if b < fl:
						z = vb * b - 0.5 * g * b * b
						break
					b -= fl
					vb *= e
			var u: float = minf(1.0, a / (tl + 0.12))
			p = _d_g[j] + _d_v[j] * (1.0 - (1.0 - u) * (1.0 - u)) - Vector2(0.0, maxf(0.0, z))
			al = clampf((t1 - now) / 0.12, 0.0, 1.0) * my_a
			sid = _d_id[j]
		elif _d_k[j] == 2:
			# 금박(M2-E): 처치 방향으로 날아가며(0.25초 ease-out) 떠올랐다가 펄럭이며 내려앉는다. 도장 3장 돌림 = 뒤집히는 금박, 0장째는 연금 반짝
			var life3: float = t1 - _d_t0[j]
			var pu3: float = minf(1.0, a / 0.25)
			var ph3: float = _d_vz[j]
			var zr: float = _d_z0[j] + _d_tl[j] * (1.0 - (1.0 - pu3) * (1.0 - pu3)) - _d_vb[j] * maxf(0.0, a - 0.22)
			var sw3: float = sin(a * 11.0 + ph3) * 2.0 * minf(1.0, a * 5.0)
			p = _d_g[j] + _d_v[j] * (1.0 - (1.0 - pu3) * (1.0 - pu3)) + Vector2(sw3, -maxf(0.0, zr))
			var fr3: int = int(a * 15.0 + ph3 * 3.0) % 3
			if fr3 == 0 and a < life3 * 0.7:
				col = GOLD_GLINT
			al = clampf((t1 - now) / 0.15, 0.0, 1.0) * my_a
			sid = _id_dflake + mini(2, (_d_id[j] & 3) + (1 if a > life3 * 0.6 else 0)) * 3 + fr3
		else:
			# 해원 넋 조각: 처치 방향으로 떨어져 나와(0.22초) 위로 흩날리며 펄럭이고(크기 3장 돌림) 몸 색 → 한지로 바랜다
			var life: float = t1 - _d_t0[j]
			var u2: float = a / life
			var pu: float = minf(1.0, a / 0.22)
			var ph: float = _d_vz[j]
			var sway: float = sin(a * 9.0 + ph) * df_sway * minf(1.0, u2 * 2.0)
			p = _d_g[j] + _d_v[j] * (1.0 - (1.0 - pu) * (1.0 - pu)) + Vector2(sway, -_d_z0[j] * u2 * (2.0 - u2))
			col = col.lerp(COL_HANJI, clampf(u2 * df_fade, 0.0, 1.0))
			al = (1.0 if u2 < 0.55 else (1.0 - u2) / 0.45) * my_a
			var idv: int = _d_id[j]
			var grp: int = (idv & 3) + (1 if u2 > 0.7 else 0)
			var ps: int = idv >> 2
			sid = (_id_dflake if ps == 0 else _id_dpair + (ps - 1) * 9) + mini(2, grp) * 3 + (int(a * 14.0 + ph * 3.0) % 3)
		if al <= 0.02:
			continue
		var r: Rect2 = _src[sid]
		var dst: Rect2 = Rect2(Vector2(roundf(p.x), roundf(p.y)) + _off[sid], r.size)
		if clip_on and dst.intersects(clip):
			stat_deb_clip += 1
			continue
		col.a = al
		draw_texture_rect_region(_atlas, dst, r, col)
	if lead > 0:
		_d_tail = (_d_tail + lead) % DEB_CAP
		_d_cnt -= lead
	_d_live = alive
	_d_new = 0
	return alive > 0


## 풀어 줌 빛 터짐(크게): 고리 → 종이 조각(터져 흩어짐) → 넋 조각 → 빛살(맨 위). 정예 이상은 빛기둥 도장이 맨 아래.
## 군중(crowd)이면 보통 풀어 줌은 고리 없이 조각 8개가 터져 흩어진다(작은 대상마다 흰 테가 조준 표지처럼 떴다 — 블라인드 판정 3회차).
## 군중 정예 고리는 보통 크기(ring_r). 순백 심은 정예만(보통은 한지 심 — 순백 반짝이가 무리 위에서 하얗게 번졌다).
func _draw_release_big(c: Vector2, age: float, elite: bool, sd: int, no_white: Rect2, my_a: float, crowd: bool = false, near: bool = false, rim: bool = false) -> void:
	var life: float = bf_rel_life
	if elite and _id_pillar >= 0:
		var pk: float = age / life
		var pa: float = (1.0 if pk < 0.5 else (1.0 - pk) / 0.5) * my_a
		if pa > 0.02:
			_mark_clip(_id_pillar + mini(4, int(pk * 5.0)), c + Vector2(0, 12), pa)   # 발 기준 위로 선다
	# kill_react 켬(3회차): 보통 풀어 줌은 흰 고리·빛살·종이 조각 없이 몸 색 넋 조각(debris)이 대신 — '흰 원·흰 반짝이는 싸 보임'(r2 블라인드). 정예는 그대로
	var kr: bool = _kr_draw and not rim       # 무당 둘레 풀어 줌은 2회차 그림 그대로
	if age < bf_rring_life and not near and (elite or not crowd or bf_rel_ring_crowd) and (elite or not kr or kr_rel_ring):
		var rk: float = age / bf_rring_life
		var rg: Vector2 = bf_rring_el if (elite and not crowd) else bf_rring
		var rr: int = int(roundf(lerpf(rg.x, rg.y, 1.0 - (1.0 - rk) * (1.0 - rk))))
		_mark_clip(_id_rring + clampi(rr - _rring_r0, 0, _rring_n - 1), c, 1.0 if rk < 0.6 else 0.55)
	# 무당 곁(near) 풀어 줌은 2회차 그림 그대로(종이 조각·작은 넋) — 덮개가 빠지면 그 밑 몸 디졸브의 순백 테가 무당 곁에 드러났다(white_body, 통합 검토)
	if _id_rshard >= 0 and (not kr or kr_rel_rshard or near):
		# 종이 조각 8개: 반경 4 → shard_rad 로 터져 흩어지며 한지 → 한지_dk, 뒤 절반에 α 감쇠(④여운이라 my_fx_alpha)
		var kt: float = age / bf_rshard_life
		var sa: float = (1.0 if kt < 0.45 else clampf((1.0 - kt) / 0.55, 0.0, 1.0)) * my_a
		if kt < 1.0 and sa > 0.02:
			_mark_clip(_id_rshard + (int(_h(sd, 13) * 4.0) & 3) * 5 + mini(4, int(kt * 5.0)), c, sa)
	if age >= bf_mote_t0 and (not kr or kr_rel_soul or elite):
		var u: float = (age - bf_mote_t0) / (life - bf_mote_t0)
		var ma: float = my_a * (1.0 if u < 0.55 else clampf((1.0 - u) / 0.45, 0.0, 1.0))
		if ma > 0.02:
			var mv: int = int(_h(sd, 9) * 4.0) & 3
			var mx: float = roundf((_h(sd, 5) * 2.0 - 1.0) * 2.0)
			var rise: float = roundf(bf_rise * (1.0 - (1.0 - u) * (1.0 - u)))
			if _id_rsoul >= 0 and _soul_f_n > 0:
				# 넋 오름(크게): 풀린 넋 그림이 한지_dk 테로 떠올라 흔들리며 사라진다(해시 흔들기) — 점 4~5개는 전체 화면에서 안 보였다
				var sx: float = roundf(sin(u * 7.0 + _h(sd, 7) * TAU) * 3.0)
				var sid: int = _id_rsoul + int(age * 16.0 + _h(sd, 3) * 8.0) % _soul_f_n
				var sp: Vector2 = K.rndv(c + Vector2(mx + sx, -rise - 4.0))
				if _rt_draw and _hole_on:
					# 고리 정리 층(4회차): 넋 심이 흰 쪽이라 무당 몸 상자 + rt_soul_grow 에 걸리면 ×2 없이 ×1 을 near_tint 로 물들여(심 순백 0) 그린다.
					#   빼면 그 밑 몸 디졸브·피격 번쩍의 순백이 상자 가에 드러났다(통합 white_body 29→31). 몸 상자 안은 _mark_clip 이 잘라 낸다.
					var nb: Rect2 = _hole.grow(rt_soul_grow)
					if _soul2_n < bf_soul2_max and not Rect2(sp + _off[sid] * 2.0, _src[sid].size * 2.0).intersects(nb):
						if _mark2(sid, sp, ma):
							_soul2_n += 1
					elif not (kr and crowd and not elite and not kr_rel_soul_small and not near):
						if Rect2(sp + _off[sid], _src[sid].size).intersects(nb):
							_mark_clip(sid, sp, ma, rt_soul_near_tint)
						else:
							_mark_clip(sid, sp, ma)
				elif _soul2_n < bf_soul2_max and _mark2(sid, sp, ma):
					_soul2_n += 1                  # ×2 넋(화면 동시 bf_soul2_max — 무리 위에서 한눈에)
				elif not (kr and crowd and not elite and not kr_rel_soul_small and not near):
					_mark_clip(sid, sp, ma)     # (kill_react 켬·군중: 작은 ×1 넋은 생략 — 넋 조각이 위로 흩날리는 그림과 겹쳤다)
			else:
				_mark_clip(_id_bmote + (20 if elite else 0) + mv * 5 + mini(4, int(u * 5.0)), c + Vector2(mx, -rise), ma)
	if age < CROSS_LIFE and not near and (elite or not kr or kr_rel_star):
		var fr: int = 0 if age < 1.0 / 60.0 else 1          # 틱 0 짧은 빛살, 틱 1 긴 빛살 — 심은 정예만 순백
		var core: Rect2 = Rect2(c - Vector2(1, 1), Vector2(3, 3))
		var hanji_core: int = 1 if (not elite or (no_white.has_area() and core.intersects(no_white))) else 0
		_mark_clip(_id_star + fr * 2 + hanji_core, c, 1.0)
	elif age < CROSS_LIFE + bf_ray_glow and not crowd and not near and (elite or not kr or kr_rel_star):
		_mark_clip(_id_star + 1, c, 0.6)                    # 여운: 한지 심 짧은 빛살 α0.6(군중이면 생략 — 반짝이가 무리 위에 쌓였다)


## 큰 풀림 하나(연쇄): 고리 + 꽃잎 6장(한지·적·황·연금 차례 — M2-E 청록 폐지).
func _draw_bloom(c: Vector2, age: float, sd: int, my_a: float) -> void:
	var rl: float = bf_ch_life * 0.7
	var k: float = minf(1.0, age / rl)
	var e: float = 1.0 - (1.0 - k) * (1.0 - k)
	var r: float = lerpf(bf_ch_ring.x, bf_ch_ring.y, e)
	if age < rl:
		var ri: int = clampi(int(roundf((r - float(_bloom_r0)) * 0.5)), 0, _bloom_n - 1)
		_mark_clip(_id_bloom + ri, c, (1.0 if k < 0.6 else 0.6) * lerpf(0.9, 0.55, FXB.load_k))
	var fa: float = (1.0 if age < bf_ch_life * 0.6 else clampf((bf_ch_life - age) / (bf_ch_life * 0.4), 0.0, 1.0)) * my_a
	if fa <= 0.02:
		return
	var spin: float = _h(sd, 21) * TAU + age * 2.4
	var pr: float = r + 3.0 + maxf(0.0, age - rl) * 20.0
	var n: int = bf_ch_petals
	for i in n:
		var ang: float = spin + TAU * float(i) / float(n)
		var p: Vector2 = c + Vector2(cos(ang), sin(ang)) * pr + Vector2(0, maxf(0.0, age - rl) * 30.0)
		_mark_clip(_id_petal + (i % (3 if _kr_draw else 4)), K.rndv(p), fa)   # kill_react 켬: 3색(넷째 연금은 끔 그림에서만)


func stats_line() -> String:
	return "bursts=%d souls=%d cut=%d absorbed=%d release=%d rel_cut=%d rel_body=%d hitmk=%d hitmk_cut=%d kfx_us=%.1f/%d big=%d burst_big=%d rel_big=%d rel_small=%d rel_clump=%d bloom=%d" % [
		stat_bursts, stat_souls, stat_cut, stat_soul_absorbed, stat_release, stat_release_cut, stat_release_body,
		stat_hit_marks, stat_hit_cut, stat_draw_us, stat_draw_us_max, 1 if _fx_big() else 0, stat_burst_big, stat_rel_big, stat_rel_small, stat_rel_clump, stat_bloom] + " kr=%d deb=%d deb_k=%d deb_thin=%d deb_over=%d deb_clip=%d deb_dir=%d deb_live=%d pal=%d deb_us=%.1f" % [
		1 if _kr_on() else 0, stat_deb, stat_deb_kill, stat_deb_thin, stat_deb_over, stat_deb_clip, stat_deb_dir, _d_live, _pal.size(), stat_deb_us] + " gold=%d pop=%d" % [stat_gold, stat_pop]


# ─── 도장 아틀라스(코드로 그린다 — 새 그림 파일 아님) ───────────────────────────

static func _img(w: int, h: int) -> Image:
	return Image.create(w, h, false, Image.FORMAT_RGBA8)


static func _fill(im: Image, x: int, y: int, w: int, h: int, col: Color) -> void:
	var r: Rect2i = Rect2i(x, y, w, h).intersection(Rect2i(0, 0, im.get_width(), im.get_height()))
	if r.size.x > 0 and r.size.y > 0:
		im.fill_rect(r, col)


static func _pset(im: Image, x: int, y: int, col: Color) -> void:
	if x >= 0 and y >= 0 and x < im.get_width() and y < im.get_height():
		im.set_pixel(x, y, col)


## 거리 띠 원(틈 없는 1px 고리 2겹): 바깥 r(col_o), 안 r−1(col_i).
static func _ring_img(r: int, col_o: Color, col_i: Color) -> Image:
	var n: int = r * 2 + 1
	var im: Image = _img(n, n)
	for y in n:
		for x in n:
			var d: float = Vector2(x - r, y - r).length()
			if d >= float(r) - 0.5 and d < float(r) + 0.5:
				im.set_pixel(x, y, col_o)
			elif d >= float(r) - 1.5 and d < float(r) - 0.5:
				im.set_pixel(x, y, col_i)
	return im


static func _cross_img(h: int, big: bool) -> Image:
	var n: int = h * 2 + 3
	var im: Image = _img(n, n)
	_fill(im, 0, h, n, 3, COL_INK)
	_fill(im, h, 0, 3, n, COL_INK)
	_fill(im, 1, h + 1, h * 2 + 1, 1, COL_HANJI)
	_fill(im, h + 1, 1, 1, h * 2 + 1, COL_HANJI)
	if big:
		_fill(im, h, h, 3, 3, COL_HANJI)
	return im


## 5×5 표지(먹 테 + 십자). 가운데 c0, 팔 c1, 끝 c2.
static func _hit_img(c0: Color, c1: Color, c2: Color) -> Image:
	var im: Image = _img(5, 5)
	_fill(im, 1, 0, 3, 5, COL_INK)
	_fill(im, 0, 1, 5, 3, COL_INK)
	_fill(im, 2, 0, 1, 5, c1)
	_fill(im, 0, 2, 5, 1, c1)
	_pset(im, 2, 0, c2)
	_pset(im, 2, 4, c2)
	_pset(im, 0, 2, c2)
	_pset(im, 4, 2, c2)
	_pset(im, 2, 2, c0)
	return im


## 조각 묶음(지금 그리기를 그대로 굽는다): 먹 4×3(뒤 3×3) + 색 2×1(뒤 1×1), 한지 → jk-hi → jk. [그림, 왼쪽 위 오프셋]
static func _shard_img(v: int, stage: int, ns: int, rad: float, fat: bool = false, hanji: bool = false) -> Array:
	if fat:
		return _shard_streaks(v, stage, ns, rad, hanji)
	var kt: float = float(stage) * 0.2
	var e: float = 1.0 - (1.0 - kt) * (1.0 - kt)
	var qs: Array[Vector2i] = []
	var mn: Vector2i = Vector2i(9999, 9999)
	var mxv: Vector2i = Vector2i(-9999, -9999)
	for m in ns:
		var ang: float = TAU * (float(m) / float(ns) + _h(v * 7 + 1, m) * 0.2) + 0.4
		var qf: Vector2 = K.rndv(Vector2.from_angle(ang) * (4.0 + rad * e) + Vector2(0, 7.0 * kt * kt))
		var q: Vector2i = Vector2i(int(qf.x), int(qf.y))
		qs.append(q)
		mn = Vector2i(mini(mn.x, q.x - 1), mini(mn.y, q.y - 1))
		mxv = Vector2i(maxi(mxv.x, q.x + 3), maxi(mxv.y, q.y + (3 if fat else 2)))
	var im: Image = _img(mxv.x - mn.x, mxv.y - mn.y)
	var iw: int = 4 if kt < 0.5 else 3
	var cw: int = 2 if kt < 0.5 else 1
	var chh: int = 2 if (fat and kt < 0.5) else 1      # 크게: 앞 절반 조각 2×2(먹 4×4)
	var col: Color = COL_HANJI if kt < 0.15 else (COL_JKHI if kt < 0.5 else COL_JK)
	if hanji:
		col = COL_HANJI if kt < 0.5 else COL_HANJI_DK         # 풀어 줌 조각(흰 길): 붉은 색 없이 한지 → 한지_dk
	for q in qs:
		_fill(im, q.x - 1 - mn.x, q.y - 1 - mn.y, iw, chh + 2, COL_INK)
	for q in qs:
		_fill(im, q.x - mn.x, q.y - mn.y, cw, chh, col)
	return [im, Vector2(mn)]


## 크게 조각(M5 반복 2 V): 먹 테 네모 8개(작은 상자가 흩뿌려져 보였다) → 밖으로 뻗는 짧은 획 ns 개(길이 6 → 2px, 테 없음). [그림, 오프셋]
static func _shard_streaks(v: int, stage: int, ns: int, rad: float, hanji: bool) -> Array:
	var kt: float = float(stage) * 0.2
	var e: float = 1.0 - (1.0 - kt) * (1.0 - kt)
	var half: int = int(rad) + 14
	var im: Image = _img(half * 2 + 1, half * 2 + 1)
	var col: Color = COL_HANJI if kt < 0.15 else (COL_JKHI if kt < 0.5 else COL_JK)
	if hanji:
		col = COL_HANJI if kt < 0.5 else COL_HANJI_DK
	var ln: int = int(roundf(lerpf(6.0, 2.0, kt)))
	for m in ns:
		var ang: float = TAU * (float(m) / float(ns) + _h(v * 7 + 1, m) * 0.2) + 0.4
		var d: Vector2 = Vector2.from_angle(ang)
		var r0: float = 4.0 + rad * e
		for k in ln:
			var q: Vector2 = d * (r0 + float(k)) + Vector2(float(half), float(half) + 7.0 * kt * kt)
			_pset(im, int(roundf(q.x)), int(roundf(q.y)), col)
			if k < ln / 2 and kt < 0.5:
				_pset(im, int(roundf(q.x)), int(roundf(q.y)) + 1, col)      # 뿌리 쪽은 2px — 시작이 굵고 끝이 가늘다
	return [im, Vector2(-float(half), -float(half))]


## 넋 오름 점 묶음: 점 n개가 x ±5(해시)에 흩어져, 단계가 오를수록 위아래로 조금 벌어진다. 0~2단 한지 2×2, 3단 한지_dk 2×2, 4단 한지_dk 1×2.
static func _mote_img(v: int, stage: int, n: int) -> Array:
	var us: float = float(stage) * 0.2 + 0.1
	var pts: Array[Vector2i] = []
	var mn: Vector2i = Vector2i(9999, 9999)
	var mxv: Vector2i = Vector2i(-9999, -9999)
	var w: int = 2 if stage < 4 else 1
	for i in n:
		var dx: int = int(roundf((_h(v * 13 + 3, i) * 2.0 - 1.0) * 5.0))
		var dy: int = int(roundf((_h(v * 13 + 5, i) - 0.5) * 8.0 * (0.3 + 0.7 * us)))
		var p: Vector2i = Vector2i(dx, dy)
		pts.append(p)
		mn = Vector2i(mini(mn.x, p.x), mini(mn.y, p.y))
		mxv = Vector2i(maxi(mxv.x, p.x + w), maxi(mxv.y, p.y + 2))
	var im: Image = _img(mxv.x - mn.x, mxv.y - mn.y)
	var col: Color = COL_HANJI if stage <= 2 else COL_HANJI_DK
	for p in pts:
		_fill(im, p.x - mn.x, p.y - mn.y, w, 2, col)
	return [im, Vector2(mn)]


## vfx_neok_pickup 한 프레임을 2색(jk-hi 테 상하좌우 1px + 한지 심)으로 18×18 에 굽는다.
static func _soul_frame_img(src: Image, r: Rect2, rim: Color = JKHI_TINT, core: Color = HANJI_CORE) -> Image:
	var w: int = int(r.size.x)
	var h: int = int(r.size.y)
	var im: Image = _img(w + 2, h + 2)
	var ox: int = int(r.position.x)
	var oy: int = int(r.position.y)
	for pass_i in 5:
		var d: Vector2i = [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1), Vector2i.ZERO][pass_i]
		var tint: Color = rim if pass_i < 4 else core
		for y in h:
			for x in w:
				var s: Color = src.get_pixel(ox + x, oy + y)
				if s.a <= 0.0:
					continue
				var c: Color = Color(s.r * tint.r, s.g * tint.g, s.b * tint.b, s.a)
				var tx: int = x + 1 + d.x
				var ty: int = y + 1 + d.y
				im.set_pixel(tx, ty, im.get_pixel(tx, ty).blend(c))
	return im


## 칠한 픽셀(α>0) 둘레 4방향 빈칸에 먹 1px.
static func _ink_outline(im: Image) -> void:
	var w: int = im.get_width()
	var h: int = im.get_height()
	var sol: PackedByteArray = PackedByteArray()
	sol.resize(w * h)
	for y in h:
		for x in w:
			sol[y * w + x] = 1 if im.get_pixel(x, y).a > 0.0 else 0
	for y in h:
		for x in w:
			if sol[y * w + x] != 0:
				continue
			var nb: bool = (x > 0 and sol[y * w + x - 1] != 0) or (x < w - 1 and sol[y * w + x + 1] != 0)
			nb = nb or (y > 0 and sol[(y - 1) * w + x] != 0) or (y < h - 1 and sol[(y + 1) * w + x] != 0)
			if nb:
				im.set_pixel(x, y, COL_INK)


## 풀어 줌 빛살: 심 3×3(순백 또는 한지) + 한지 4갈래(심 곁 3px 폭 → 바깥 1px, 끝 한지_dk) + 먹 테. 반지름 len.
static func _star_img(len: int, white: bool) -> Image:
	var h: int = len + 1
	var n: int = h * 2 + 1
	var im: Image = _img(n, n)
	for d in range(2, len + 1):
		var wd: int = 3 if d <= maxi(3, len / 2) else 1
		var col: Color = COL_HANJI if d < len else COL_HANJI_DK
		for o in wd:
			var t: int = o - wd / 2
			_pset(im, h + d, h + t, col)
			_pset(im, h - d, h + t, col)
			_pset(im, h + t, h + d, col)
			_pset(im, h + t, h - d, col)
	_fill(im, h - 1, h - 1, 3, 3, COL_WHITE if white else COL_HANJI)
	_ink_outline(im)
	return im


## 띠 고리: 반지름 구간 [a, b) 를 col 로(여러 띠를 한 그림에). r_out = 그림 반지름.
static func _band_ring(r_out: int, bands: Array) -> Image:
	var n: int = r_out * 2 + 1
	var im: Image = _img(n, n)
	for y in n:
		for x in n:
			var d: float = Vector2(x - r_out, y - r_out).length()
			for bd: Array in bands:
				if d >= float(bd[0]) and d < float(bd[1]):
					im.set_pixel(x, y, bd[2])
					break
	return im


## 넋 조각(크게): n개가 x ±8·y ±5(해시)에 흩어진다. 0~2단 한지 2×2, 3단 한지_dk 2×2, 4단 한지_dk 1×1. [그림, 오프셋]
static func _bmote_img(v: int, stage: int, n: int) -> Array:
	var us: float = float(stage) * 0.2 + 0.1
	var pts: Array[Vector2i] = []
	var mn: Vector2i = Vector2i(9999, 9999)
	var mxv: Vector2i = Vector2i(-9999, -9999)
	var w: int = 2 if stage < 4 else 1
	for i in n:
		var dx: int = int(roundf((_h(v * 17 + 3, i) * 2.0 - 1.0) * 8.0))
		var dy: int = int(roundf((_h(v * 17 + 5, i) - 0.5) * 10.0 * (0.4 + 0.6 * us)))
		var p: Vector2i = Vector2i(dx, dy)
		pts.append(p)
		mn = Vector2i(mini(mn.x, p.x), mini(mn.y, p.y))
		mxv = Vector2i(maxi(mxv.x, p.x + w), maxi(mxv.y, p.y + w))
	var im: Image = _img(mxv.x - mn.x, mxv.y - mn.y)
	var col: Color = COL_HANJI if stage <= 2 else COL_HANJI_DK
	for p in pts:
		_fill(im, p.x - mn.x, p.y - mn.y, w, w, col)
	return [im, Vector2(mn)]


## 정예 빛기둥 도장(발 기준 위로): 한지 심 + 한지_dk 옆, 위 4px 가늘어짐. 단계마다 낮고 가늘어진다. [그림, 오프셋]
static func _pillar_img(stage: int, ph: int) -> Array:
	var hs: Array = [ph, ph, ph - 2, ph - 6, ph / 2]
	var ws: Array = [5, 5, 3, 3, 1]
	var h: int = maxi(4, int(hs[stage]))
	var w: int = int(ws[stage])
	var im: Image = _img(w, h)
	for y in h:
		var ww: int = w if y >= 4 else maxi(1, w - 2 * ((4 - y + 1) / 2))
		var x0: int = (w - ww) / 2
		for x in ww:
			var edge: bool = ww >= 3 and (x == 0 or x == ww - 1)
			var col: Color = COL_HANJI_DK if (edge or stage >= 3) else COL_HANJI
			im.set_pixel(x0 + x, y, col)
	return [im, Vector2(-(w / 2), -h)]


## 꽃잎: 마름모(|dx|+|dy| ≤ 2) col + 먹 테 → 7×7.
static func _petal_img(col: Color) -> Image:
	var im: Image = _img(7, 7)
	for y in 7:
		for x in 7:
			if absi(x - 3) + absi(y - 3) <= 2:
				im.set_pixel(x, y, col)
	_ink_outline(im)
	return im


## 피격 표지(크게) 8×8: 2px 십자 6px(가운데 2×2 c0, 끝 c2) + 먹 테.
static func _bhit_img(c0: Color, c1: Color, c2: Color) -> Image:
	var im: Image = _img(8, 8)
	_fill(im, 1, 3, 6, 2, c1)
	_fill(im, 3, 1, 2, 6, c1)
	_fill(im, 3, 3, 2, 2, c0)
	for e: Vector2i in [Vector2i(1, 3), Vector2i(1, 4), Vector2i(6, 3), Vector2i(6, 4), Vector2i(3, 1), Vector2i(4, 1), Vector2i(3, 6), Vector2i(4, 6)]:
		_pset(im, e.x, e.y, c2)
	_ink_outline(im)
	return im


## 처치 파편 도장: 글자판(H 밝음 1.0 · m 0.66 · d 0.4) → 흰 바탕 그림. modulate 로 몸 색을 입힌다.
static func _deb_img(spec: String) -> Image:
	var rows: PackedStringArray = spec.split("|")
	var im: Image = _img(rows[0].length() + 2, rows.size() + 2)
	for y in rows.size():
		for x in rows[y].length():
			var ch: String = rows[y][x]
			if ch == ".":
				continue
			var v: float = 1.0 if ch == "H" else (0.66 if ch == "m" else 0.4)
			im.set_pixel(x + 1, y + 1, Color(v, v, v))
	return im


## 흰 팡 도장(M2-E): [보통 0틱 5px 마름모, 보통 1틱 4갈래 11px, 큰 0틱 7px 마름모, 큰 1틱 4갈래 15px]. #fffaf0 + 순백 심 + 먹 테.
static func _add_pop_stamps(stamps: Array, ctr: Callable) -> void:
	_id_pop = stamps.size()
	var warm: Color = Color(1.0, 250.0 / 255.0, 240.0 / 255.0)
	for spec: Vector2i in [Vector2i(2, 5), Vector2i(3, 7)]:
		var r0: int = spec.x
		var r1: int = spec.y
		var n0: int = r0 * 2 + 1
		var im0: Image = _img(n0 + 2, n0 + 2)
		for y in n0:
			for x in n0:
				if absi(x - r0) + absi(y - r0) <= r0:
					im0.set_pixel(x + 1, y + 1, warm)
		_fill(im0, r0, r0, 3, 3, COL_WHITE)
		_ink_outline(im0)
		stamps.append(["pop0_%d" % r0, im0, ctr.call(im0)])
		var n1: int = r1 * 2 + 1
		var im1: Image = _img(n1 + 2, n1 + 2)
		for d in range(1, r1 + 1):
			var c1: Color = warm if d < r1 - 1 else COL_HANJI
			_pset(im1, r1 + 1 + d, r1 + 1, c1)
			_pset(im1, r1 + 1 - d, r1 + 1, c1)
			_pset(im1, r1 + 1, r1 + 1 + d, c1)
			_pset(im1, r1 + 1, r1 + 1 - d, c1)
		_pset(im1, r1 + 1, r1 + 1, COL_WHITE)
		_ink_outline(im1)
		stamps.append(["pop1_%d" % r1, im1, ctr.call(im1)])


static func _add_debris_stamps(stamps: Array) -> void:
	_id_dchunk = stamps.size()
	for ci in DEB_CHUNK.size():
		var im: Image = _deb_img(DEB_CHUNK[ci])
		stamps.append(["dchunk_%d" % ci, im, -Vector2(float(im.get_width() / 2), float(im.get_height() / 2))])
	_id_dflake = stamps.size()
	for fi in DEB_FLAKE.size():
		var im2: Image = _deb_img(DEB_FLAKE[fi])
		stamps.append(["dflake_%d" % fi, im2, -Vector2(float(im2.get_width() / 2), float(im2.get_height() / 2))])
	# 짝: 앞 조각(중심 기준) + 뒤에 한 단 작은 조각을 DEB_PAIR_OFF 만큼 떨어뜨려(뒤 조각 먼저, 앞 조각이 위)
	_id_dpair = stamps.size()
	for ps: int in DEB_PAIR_OFF.size():
		var po: Vector2i = DEB_PAIR_OFF[ps]
		for k in DEB_FLAKE.size():
			var ia: Image = _deb_img(DEB_FLAKE[k])
			var ib: Image = _deb_img(DEB_FLAKE[mini(k + 3, 6 + k % 3)])
			var a0: Vector2i = Vector2i(-(ia.get_width() / 2), -(ia.get_height() / 2))          # 앞 조각 왼쪽 위(중심 기준)
			var b0: Vector2i = po + Vector2i(-(ib.get_width() / 2), -(ib.get_height() / 2))
			var mn: Vector2i = Vector2i(mini(a0.x, b0.x), mini(a0.y, b0.y))
			var mx: Vector2i = Vector2i(maxi(a0.x + ia.get_width(), b0.x + ib.get_width()), maxi(a0.y + ia.get_height(), b0.y + ib.get_height()))
			var pim: Image = _img(mx.x - mn.x, mx.y - mn.y)
			pim.blend_rect(ib, Rect2i(0, 0, ib.get_width(), ib.get_height()), b0 - mn)
			pim.blend_rect(ia, Rect2i(0, 0, ia.get_width(), ia.get_height()), a0 - mn)
			stamps.append(["dpair%d_%d" % [ps, k], pim, Vector2(mn)])


## '크게' 층 도장을 stamps 끝에 붙이고 번호를 적는다(값은 feedback_matrix big_fx — 처음 한 번).
static func _add_big_stamps(stamps: Array, ctr: Callable) -> void:
	var rl: Vector2 = _bf2("release.ray_len", Vector2(7, 12))
	_id_star = stamps.size()
	for L: int in [int(rl.x), int(rl.y)]:
		for wh: bool in [true, false]:
			var st: Image = _star_img(L, wh)
			stamps.append(["star_%d_%s" % [L, "w" if wh else "h"], st, ctr.call(st)])
	var rr_max: int = int(maxf(_bf2("release.ring_r", Vector2(4, 16)).y, _bf2("release.ring_r_elite", Vector2(6, 24)).y))
	_rring_r0 = 4
	_rring_n = maxi(1, rr_max - _rring_r0 + 1)
	_id_rring = stamps.size()
	for i in _rring_n:
		var r: int = _rring_r0 + i
		var im: Image = _band_ring(r + 1, [[r + 0.5, r + 1.5, COL_INK], [r - 0.5, r + 0.5, COL_HANJI_DK], [r - 2.5, r - 0.5, COL_HANJI]])
		stamps.append(["rring_r%d" % r, im, ctr.call(im)])
	_id_bmote = stamps.size()
	for nn: int in [int(_bf("release.mote_n", 4)), int(_bf("release.mote_n_elite", 6))]:
		for v in 4:
			for sg in 5:
				var mt: Array = _bmote_img(v, sg, nn)
				stamps.append(["bmote%d_%d_%d" % [nn, v, sg], mt[0], mt[1]])
	_id_pillar = stamps.size()
	var ph: int = int(_bf("release.pillar_h", 24))
	for sg2 in 5:
		var pi: Array = _pillar_img(sg2, ph)
		stamps.append(["pillar_%d" % sg2, pi[0], pi[1]])
	var br: Vector2 = _bf2("chain.ring_r", Vector2(8, 40))
	_bloom_r0 = int(br.x)
	_bloom_n = maxi(1, int((br.y - br.x) * 0.5) + 1)
	_id_bloom = stamps.size()
	for i2 in _bloom_n:
		var r2: int = _bloom_r0 + i2 * 2
		# M5 반복 2 V: 먹 + 한지 2px + 안쪽 1px 세 겹(9:00 무당 옆 크림 고리) → 한지 1px 한 줄. 무게는 꽃잎이 맡는다
		var im2: Image = _band_ring(r2 + 1, [[r2 - 0.5, r2 + 0.5, COL_HANJI]])
		stamps.append(["bloom_r%d" % r2, im2, ctr.call(im2)])
	_id_petal = stamps.size()
	for pc: Color in PETAL_COLS:
		var pim: Image = _petal_img(pc)
		stamps.append(["petal", pim, ctr.call(pim)])
	_id_bcross = stamps.size()
	for cp: int in [int(_bf("toechi.cross_px", 15)), int(_bf("toechi.cross_px_big", 21))]:
		var cim: Image = _cross_img(maxi(2, (cp - 1) / 2), true)
		stamps.append(["bcross_%d" % cp, cim, ctr.call(cim)])
	var bj_max: int = int(maxf(_bf2("toechi.ring_r", Vector2(5, 14)).y, _bf2("toechi.ring_r_big", Vector2(6, 18)).y))
	_bring_n = maxi(1, bj_max - RING_JK_R0 + 1)
	_id_bring_jk = stamps.size()
	for i3 in _bring_n:
		var jim: Image = _ring_img(RING_JK_R0 + i3, COL_JKHI, COL_HANJI)
		stamps.append(["bring_jk_r%d" % (RING_JK_R0 + i3), jim, ctr.call(jim)])
	_id_bshard = stamps.size()
	var nsh: int = int(_bf("toechi.shards", 8))
	for spec: Array in [[4, _bf("toechi.shard_rad", 16)], [2, _bf("toechi.shard_rad_big", 22)]]:
		for v2 in int(spec[0]):
			for s3 in 5:
				var sh: Array = _shard_img(v2 + 4, s3, nsh, float(spec[1]), true)
				stamps.append(["bshard_%d_%d" % [v2, s3], sh[0], sh[1]])
	_id_rshard = stamps.size()
	var rsn: int = int(_bf("release.shards", 8))
	var rsr: float = _bf("release.shard_rad", 22)
	for v3 in 4:
		for s4 in 5:
			var rsh: Array = _shard_img(v3 + 8, s4, rsn, rsr, true, true)
			stamps.append(["rshard_%d_%d" % [v3, s4], rsh[0], rsh[1]])
	_id_bhit = stamps.size()
	var hr: Image = _bhit_img(COL_HANJI, COL_JKHI, COL_JKHI)
	stamps.append(["bhit_r", hr, ctr.call(hr)])
	var hw: Image = _bhit_img(COL_HANJI, COL_HANJI, COL_HANJI_DK)
	stamps.append(["bhit_w", hw, ctr.call(hw)])


static func _build_atlas(soul_fx: Dictionary) -> void:
	if _atlas != null:
		return
	var stamps: Array = []        # [이름, 그림, 왼쪽 위 오프셋(중심 기준)]
	var ctr: Callable = func(im: Image) -> Vector2:
		return -Vector2(floorf(float(im.get_width() - 1) * 0.5), floorf(float(im.get_height() - 1) * 0.5))
	var im0: Image = _cross_img(5, false)
	stamps.append(["cross_s", im0, ctr.call(im0)])
	im0 = _cross_img(7, true)
	stamps.append(["cross_b", im0, ctr.call(im0)])
	im0 = _img(5, 5)
	_fill(im0, 1, 0, 3, 5, COL_JKHI)
	_fill(im0, 0, 1, 5, 3, COL_JKHI)
	_fill(im0, 1, 1, 3, 3, COL_HANJI * HANJI_CORE)
	stamps.append(["soul_s", im0, ctr.call(im0)])
	im0 = _hit_img(COL_HANJI, COL_JKHI, COL_JKHI)
	stamps.append(["hit_r", im0, ctr.call(im0)])
	im0 = _hit_img(COL_HANJI, COL_HANJI, COL_HANJI_DK)
	stamps.append(["hit_w", im0, ctr.call(im0)])
	im0 = _img(5, 5)
	_fill(im0, 1, 0, 3, 5, COL_INK)
	_fill(im0, 0, 1, 5, 3, COL_INK)
	_fill(im0, 1, 1, 3, 3, COL_HANJI)
	stamps.append(["rel_dot", im0, ctr.call(im0)])
	for i in RING_JK_N:
		im0 = _ring_img(RING_JK_R0 + i, COL_JKHI, COL_HANJI)
		stamps.append(["ring_jk_r%d" % (RING_JK_R0 + i), im0, ctr.call(im0)])
	for i in RING_HW_N:
		im0 = _ring_img(RING_HW_R0 + i, COL_HANJI_DK, COL_HANJI)
		stamps.append(["ring_hw_r%d" % (RING_HW_R0 + i), im0, ctr.call(im0)])
	for spec in [["shard4", 4, 4, 10.0], ["shard3", 4, 3, 10.0], ["shardb", 2, 4, 14.0]]:
		for v in int(spec[1]):
			for s in 5:
				var sh: Array = _shard_img(v, s, int(spec[2]), float(spec[3]))
				stamps.append(["%s_%d_%d" % [spec[0], v, s], sh[0], sh[1]])
	for spec2 in [["mote3", 3], ["mote5", 5]]:
		for v2 in 4:
			for s2 in 5:
				var mt: Array = _mote_img(v2, s2, int(spec2[1]))
				stamps.append(["%s_%d_%d" % [spec2[0], v2, s2], mt[0], mt[1]])
	assert(stamps.size() == ID_SOUL_F)
	# 넋 그림: get_image 가 되면 테째 구워 넣고, 안 되면 넋불(soul_s)로 그린다
	_soul_f_n = 0
	_id_rsoul = -1
	var tex: Texture2D = soul_fx.get("texture") as Texture2D
	var regions: Array = soul_fx.get("regions", [])
	if tex != null and not regions.is_empty() and not bool(soul_fx.get("placeholder", false)):
		var src: Image = tex.get_image()
		# 웹(WebGL2)에서는 GPU 되읽기라 빈 그림이 올 수 있다 — 비었거나 영역보다 작으면 넋불로
		var need: Vector2 = Vector2.ZERO
		for rg: Rect2 in regions.slice(0, SOUL_F_MAX):
			need = need.max(rg.end)
		if src != null and not src.is_empty() and src.get_width() >= int(need.x) and src.get_height() >= int(need.y):
			if src.is_compressed():
				src.decompress()
			src.convert(Image.FORMAT_RGBA8)
			for fi in mini(regions.size(), SOUL_F_MAX):
				var rr: Rect2 = regions[fi]
				var sim: Image = _soul_frame_img(src, rr)
				stamps.append(["soul_f%d" % fi, sim, -(K.rndv(rr.size * 0.5) + Vector2.ONE)])
				_soul_f_n += 1
			# 풀어 줌 넋 오름(크게): 같은 넋 그림을 한지_dk 테로 한 벌 더(붉은 테는 퇴치 넋 — 흰 길은 한지)
			#   고리 정리 층(4회차, ring_tidy.souls): 청록 테가 적 탄 청과 헷갈렸다(r3 블라인드) → 따뜻한 한지 테 + 흰 쪽 심(해원 넋 — 순백 허용)
			_id_rsoul = stamps.size()
			var rs_tidy: bool = _rt_on()
			var rs_rim: Color = _rt_col("rim", RSOUL_RIM_TIDY) if rs_tidy else RSOUL_RIM
			var rs_core: Color = _rt_col("core", RSOUL_CORE_TIDY) if rs_tidy else RSOUL_CORE
			for fi2 in _soul_f_n:
				var sim2: Image = _soul_frame_img(src, regions[fi2], rs_rim, rs_core)
				# 먹 테 1px(무리의 회색·황토 몸 위에서 한지 넋이 묻혔다 — 3회차 18:00 weak 확대)
				var pad: Image = _img(sim2.get_width() + 2, sim2.get_height() + 2)
				pad.blit_rect(sim2, Rect2i(0, 0, sim2.get_width(), sim2.get_height()), Vector2i(1, 1))
				_ink_outline(pad)
				stamps.append(["rsoul_f%d" % fi2, pad, -(K.rndv((regions[fi2] as Rect2).size * 0.5) + Vector2(2, 2))])
	_add_big_stamps(stamps, ctr)
	_add_debris_stamps(stamps)
	_add_pop_stamps(stamps, ctr)
	# 선반 배치(높은 것부터, 1px 간격)
	var n: int = stamps.size()
	var order: Array = range(n)
	order.sort_custom(func(a: int, b: int) -> bool:
		var ha: int = (stamps[a][1] as Image).get_height()
		var hb: int = (stamps[b][1] as Image).get_height()
		return ha > hb or (ha == hb and a < b))
	var at: Array[Vector2i] = []
	at.resize(n)
	var x: int = 0
	var y: int = 0
	var rh: int = 0
	for i in order:
		var im: Image = stamps[i][1]
		var w: int = im.get_width() + 1
		if x + w > ATLAS_W:
			y += rh
			x = 0
			rh = 0
		at[i] = Vector2i(x, y)
		x += w
		rh = maxi(rh, im.get_height() + 1)
	var ah: int = int(ceilf(float(y + rh) / 8.0)) * 8
	var atlas: Image = _img(ATLAS_W, maxi(8, ah))
	_src.clear()
	_src.resize(n)
	_off.resize(n)
	_rc.clear()
	for i in n:
		var im2: Image = stamps[i][1]
		atlas.blit_rect(im2, Rect2i(0, 0, im2.get_width(), im2.get_height()), at[i])
		_src[i] = Rect2(Vector2(at[i]), Vector2(im2.get_width(), im2.get_height()))
		_off[i] = stamps[i][2]
		_rc[stamps[i][0]] = _src[i]
	_atlas = ImageTexture.create_from_image(atlas)
	if Game.autotest:
		print("[kill_fx] atlas %dx%d stamps=%d soul_f=%d" % [ATLAS_W, atlas.get_height(), n, _soul_f_n])
		var dump: String = DebugTools.arg("kfx-dump")          # 디버그: 아틀라스를 PNG 로(도장 확인용)
		if dump != "":
			atlas.save_png(dump)
