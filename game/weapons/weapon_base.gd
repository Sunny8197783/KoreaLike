class_name WeaponBase
extends RefCounted
## 무구 행동 원형(archetype)의 기반. 소유: combat.
## 하나의 무구 = WeaponBase 하위 원형 스크립트 + weapons.json 레벨 테이블(진화·결합은 stats) + 원형 파라미터(archetype_registry.gd).
## 하위 원형이 구현하는 것: fire() / tick(dt) / draw(ci) (+선택: on_projectile_hit / on_projectile_end / on_projectile_step / proj_visual / _action / _strike)
## 발사 시각은 Beat.try_fire 가 정한다(장단 박 양자화 phase_carry, 판정 없음). 하위 클래스는 박을 직접 보지 않는다.
##
## 피해 파이프라인: deal() → (결합 색 결정 · 표식/공포 증폭 · 정예 배율) → DamageCalc.roll(신빨·결단) → EnemyManager.queue_hit
##   (틱 13 resolve_hits 가 풀이 배율·매듭 잠금·결단타·넉백 거리 해석). 붉은 무구는 풀릴 기색 일반 잡귀를 조준하지 않는다(02 5.2).
## 연출(GAME_FEEL 3.1·3.2): feel.windup_f 선딜은 박 앞당김으로 재생, 타격 = 박 틱, impact_hold_f 홀드 + recovery_f 후딜. 전부 렌더 전용.
##   좌표는 정수(K.rndv), 회전은 90° 단위(픽셀 정확)만, 배율 1.

const KIND_WEAPON: StringName = &"weapon"
const KIND_EVO: StringName = &"evo"
const KIND_UNION: StringName = &"union"
const F_PULL: int = 1                # deal opts: 백 무구지만 풀릴 기색을 끌어온다(부채)
const F_NO_CRIT: int = 2             # 지속 피해 등: 결단 판정 없음
const F_NO_SFX: int = 4
const BOSS_REACH_PX: float = 26.0         # 신령의 시험: 화신 몸 반지름 어림(0.8u) — 벨 방향을 정할 때 더한다

var id: StringName = &""
var base_id: StringName = &""        # 원본 무구 id(진화·결합은 대표 무구) — SFX·feel 기준
var stem: String = ""                # "sinkal" (sfx_wpn_<stem>)
var kind: StringName = KIND_WEAPON
var def: Dictionary = {}
var params: Dictionary = {}          # archetype_registry 파라미터
var feel: Dictionary = {}            # weapons.json feel(진화·결합은 원본 feel 위에 덮어씀)
var level: int = 1
var max_level: int = 8
var slot: int = 0
var color: int = K.DmgColor.RED
var downbeat: bool = false
var beat_key: StringName = &""
var mgr: Node2D = null               # WeaponManager
var lv: Dictionary = {}              # 현재 레벨 행(진화·결합: 원본 Lv8 행 + stats)
var is_sub: bool = false             # 결합 무구의 부속(넋전 공전 등): weapon_fired 를 내지 않는다
var subs: Array[WeaponBase] = []
var _hit_last: PackedInt32Array = PackedInt32Array()   # 적 슬롯별 마지막 타격 game_tick (같은 무구 재타격 간격)
var _q: PackedInt32Array = PackedInt32Array()          # 공용 쿼리 버퍼
var fires_total: int = 0
var hits_total: int = 0              # 디버그 집계(봇 리포트): 적중 수 · 요청 피해 합
var dmg_total: float = 0.0


func setup(p_def: Dictionary, p_slot: int, p_mgr: Node2D, p_params: Dictionary, p_kind: StringName = KIND_WEAPON) -> void:
	def = p_def
	kind = p_kind
	id = StringName(String(def.get("id", "")))
	params = p_params
	slot = p_slot
	mgr = p_mgr
	base_id = StringName(String(params.get("base", id)))
	stem = String(base_id).trim_prefix("wpn_")
	var c: String = String(def.get("color", "red"))
	color = K.DmgColor.WHITE if c == "white" else (K.DmgColor.UNION if c == "dual" else K.DmgColor.RED)
	downbeat = bool(params.get("downbeat", false))
	beat_key = StringName("w:%s%s" % [id, String(params.get("sub_key", ""))])
	_hit_last.resize(EnemyManager.CAPACITY)
	_hit_last.fill(-100000)
	_q.resize(512)
	_strike_alloc()
	_build_feel()
	if kind == KIND_WEAPON:
		max_level = int(def.get("max_level", 8))
	else:
		max_level = 1
	set_level(1)
	_on_setup()


func _build_feel() -> void:
	feel = {}
	var bd: Dictionary = Data.weapon(String(base_id))
	var bf: Variant = bd.get("feel", null)
	if bf is Dictionary:
		feel = (bf as Dictionary).duplicate()
	if kind != KIND_WEAPON:
		var own: Variant = def.get("feel", null)
		if own is Dictionary:
			for k: String in own:
				feel[k] = own[k]
	var pf: Variant = params.get("feel", null)
	if pf is Dictionary:
		for k2: String in pf:
			feel[k2] = pf[k2]


func set_level(p_level: int) -> void:
	level = clampi(p_level, 1, max_level)
	if kind == KIND_WEAPON:
		var levels: Variant = def.get("levels", [])
		if levels is Array and not levels.is_empty():
			lv = levels[mini(level, levels.size()) - 1]
	else:
		# 진화·결합: 원본 무구 Lv8 행을 바탕으로 stats 를 덮는다(빠진 필드 — spd 등 — 는 원본값)
		lv = {}
		var bd: Dictionary = Data.weapon(String(base_id))
		var bl: Variant = bd.get("levels", [])
		if bl is Array and not bl.is_empty():
			lv = (bl[bl.size() - 1] as Dictionary).duplicate()
		var st: Variant = def.get("stats", {})
		if st is Dictionary:
			for k: String in st:
				lv[k] = st[k]
		var ov: Variant = params.get("stats", null)
		if ov is Dictionary:
			for k2: String in ov:
				lv[k2] = ov[k2]
	_on_level()
	for sw in subs:
		sw._on_level()


## 현재 레벨 수치(없으면 default).
func s(field: String, default: float = 0.0) -> float:
	var v: Variant = lv.get(field, default)
	return float(v) if (v is float or v is int) else default


func has_field(field: String) -> bool:
	return lv.has(field)


func limit(field: String, default: float) -> float:
	var l: Variant = def.get("limits", null)
	if l is Dictionary and (l as Dictionary).has(field):
		return float(l[field])
	var bd: Dictionary = Data.weapon(String(base_id))
	var bl: Variant = bd.get("limits", null)
	if bl is Dictionary and (bl as Dictionary).has(field):
		return float(bl[field])
	return default


## 쿨다운(05 3.2.2a): P = max(min_period, cd × max(floor, 장단)) — 그리드 하한·신명 하한은 Beat 가 적용.
func cooldown() -> float:
	var jd: float = maxf(Data.num("weapons", "globals.cooldown.floor", 0.4), Game.stat(&"stat_jangdan", 1.0))
	if Game.sinmyeong_oreum:
		# 신명 오름: 장단 −15%p(HaewonSystem.jangdan_bonus), 하한 0.25 (core 통합, haewon 요청)
		jd = maxf(Data.num("weapons", "globals.cooldown.floor_sinmyeong_oreum", 0.25), Game.stat(&"stat_jangdan", 1.0) + HaewonSystem.jangdan_bonus())
	var mp: float = s("min_period", limit("min_period", 0.05))
	return maxf(mp, s("cd", 1.0) * jd)


func area_mult() -> float:
	return Game.stat(&"stat_doryang", 1.0) * tier_area()


# ─── 시각 단계(재설계 M2-F: 성장이 눈에 보이게) ────────────────────
## 단계 0..4 = Lv1-2 / Lv3-5 / Lv6-7 / Lv8 / 진화·결합. 그림 배율·궤적 길이·흰 심·금 테·꽂힘 조각 수가 단계마다 바뀐다(TierFx·ProjectilePool).
## 판정도 정직하게 조금 큰다: area_mult × TIER_AREA(원형별 비중 tier_area_k — 레벨 표가 이미 반경을 키우는 오라·장판은 절반).
const TIER_SCALE: PackedFloat32Array = [1.0, 1.25, 1.5, 1.75, 2.0]
const TIER_AREA: PackedFloat32Array = [1.0, 1.06, 1.12, 1.18, 1.25]
## 잔상 그림 수(풀): M3 반복 2 — 날리는 무구는 잔상 대신 붓 획(arch_projectile ghosts 0), 남은 건 베기 검기·창기(한지)뿐이라 3장까지만.
const TIER_GHOSTS: PackedInt32Array = [2, 2, 3, 3, 3]
const TIER_SPARKS: PackedInt32Array = [0, 1, 2, 3, 4]


func vis_tier() -> int:
	if kind != KIND_WEAPON:
		return 4
	if level >= 8:
		return 3
	if level >= 6:
		return 2
	if level >= 3:
		return 1
	return 0


func tier_scale() -> float:
	return TIER_SCALE[vis_tier()]


## 그리기 배율(렌더 전용): 원형 draw() 가 소품 시트(공전체·거울·회오리) 앞에서 걸고 뒤에서 1 로 되돌린다.
var sheet_mul: float = 1.0
const SHEET_MUL_MAX_PX: float = 72.0


## draw_sheet + 단계 배율(렌더 전용 sheet_mul 을 걸고 곧 되돌린다).
func draw_sheet_t(ci: CanvasItem, fx_id: StringName, pos: Vector2, t: float, d4: int = 0, tint: Color = Color.WHITE, force_loop: bool = false, mul: float = 1.0) -> bool:
	sheet_mul = mul
	var ok: bool = draw_sheet(ci, fx_id, pos, t, d4, tint, force_loop)
	sheet_mul = 1.0
	return ok


## 시트 배율 반쪽(베기·고리 시트처럼 판정 반경을 그대로 그리는 그림): 판정이 TIER_AREA 만큼만 크니 그림도 절반만 키운다.
func tier_scale_half() -> float:
	return 1.0 + (tier_scale() - 1.0) * 0.5


## 판정 배율(단계). 원형별 비중 tier_area_k(0..1).
func tier_area() -> float:
	return lerpf(1.0, TIER_AREA[vis_tier()], tier_area_k())


func tier_area_k() -> float:
	return 1.0


## 화면 장악 예산 수단(재설계 M3-G2, docs/redesign/99 "M3 G2 무구별 화면 장악 예산"): weapons.json 무구 정의의 "cover" 사전.
## 값은 숫자 하나 또는 시각 단계(vis_tier 0..4 = Lv1-2 / 3-5 / 6-7 / 8 / 진화·결합)별 배열. 진화·결합·부속은 자기 정의에 키가 없으면
## 원본 무구(base_id) 것을 쓴다. 렌더 전용 값만 둔다(그림 길이·여운·폭) — 판정·시뮬을 바꾸는 값은 레벨 행(area·amt·dur…)에.
##   linger  : 베기·파동·빛줄기의 여운(초) — 후딜이 끝난 뒤 그 모양이 단계 장식(TierFx)으로 남는 시간.
##   stroke_s: 날아가는 것·공전체의 획 길이(초 × 속도) · stroke_w: 획 머리 폭(판정 지름 배수).
func cover_v(key: String, default: float) -> float:
	var c: Variant = def.get("cover", null)
	if not (c is Dictionary) or not (c as Dictionary).has(key):
		c = Data.weapon(String(base_id)).get("cover", null)
	if not (c is Dictionary):
		return default
	var v: Variant = (c as Dictionary).get(key, null)
	if v is Array and not (v as Array).is_empty():
		var a: Array = v
		var e: Variant = a[mini(vis_tier(), a.size() - 1)]
		return float(e) if (e is float or e is int) else default
	if v is float or v is int:
		return float(v)
	return default


## 베기·파동·빛줄기 여운(초, cover.linger). 부속은 0(결합 본체가 주인공).
func linger_s() -> float:
	return 0.0 if is_sub else maxf(0.0, cover_v("linger", 0.0))


# ─── 붓 획(재설계 M3 반복 2, 04 §6 '획: 시작이 굵고 끝이 가늘다 · 흰 심 → 금/적 → 사라짐') ─────────────
## 넓은 자리 = 옅은 한지·금 갈필 가닥(α ≤ 0.16), 붉음·흰빛 = 머리의 가는 심만, 0.35초 뒤엔 한지 잔상(α ≤ 0.08)만(BrushBatch).
## 획은 무구 층마다 한 묶음(WeaponManager.brush_main — 본 층 맨 아래, 한 번에 그림). 측정은 같은 나이 곡선에서 보이는 토막만.
## (예전 M3-G2 taper_* 는 알파를 ⅓ 단위로 올려 자른 색(TierFx.qa)으로 꽉 찬 띠를 그려, α0.06 바탕이 0.33 붉은 쐐기 면이 됐다.)
const BrushBatch = preload("res://weapons/brush_batch.gd")
## 내 VFX 예산(M5 반복 2 V): load_k 0..1 · sec(두 번째 소리 배율) — 원형 그리기가 읽는다.
const FXB = preload("res://vfx/fx_budget.gd")


## 이 무구 층의 붓 묶음(본 층 = WeaponManager.brush_main, 바닥 층 = brush_ground). 그 밖의 ci 면 null.
func brush(ci: CanvasItem) -> BrushBatch:
	var wm: WeaponManager = mgr as WeaponManager
	if wm == null:
		return null
	if ci == wm:
		return wm.brush_main
	if ci == wm._ground:
		return wm.brush_ground
	return null


## 붓 획 칸(WeaponManager._draw 가 무구 그림보다 먼저 부른다): 원형이 덮어써 bb 에 획을 넣는다. 렌더 전용.
func brush_pass(_bb: BrushBatch) -> void:
	pass


func brush_all(bb: BrushBatch) -> void:
	brush_pass(bb)
	for sw in subs:
		sw.brush_pass(bb)


## 획 무늬 씨앗(가닥 끊김·휨 방향): 무구 칸·번호의 고정 해시 — 프레임마다 흔들리지 않는다.
func brush_seed(k: int) -> int:
	return (slot + 1) * 7349 + k * 104729 + (0 if not is_sub else 31)



## 공격 발자국(렌더 전용, 재설계 M2-F): 지금 화면에 보이는 내 공격 모양을 fp 에 넣는다 — TierFx 가 단계 장식(금 테·흰 심·반짝)을
## 그리고 vis_probe 가 화면 덮음(atk_cover)을 잰다. 시뮬을 바꾸지 않는다. 좌표는 월드(지면) 좌표.
func footprint(_fp: TierFx) -> void:
	pass


## 단계 장식 색: 붉은 무구 = 금 밝음 #ffe9a8, 흰 무구 = 한지 #e9dcc0(백 #f2ece0 은 해원 전용). 진화는 흰 심 쪽으로.
func tier_edge_col() -> Color:
	return TierFx.COL_GOLD_HI if not is_white() else K.COL_HANJI


## 꽂힘 조각(렌더 전용 기록): deal() 이 부른다. 단계가 높을수록 많이. 시뮬·난수 무관(방향은 해시).
func _note_impact(enemy_slot: int, dir: Vector2) -> void:
	var t: int = vis_tier()
	if t <= 0:
		return
	var wm: WeaponManager = mgr as WeaponManager
	if wm == null or wm.tier_fx == null:
		return
	var em: EnemyManager = enemies()
	wm.tier_fx.impact(em.pos_of(enemy_slot) + Vector2(0, -roundf(float(em.body_h_of(enemy_slot)) * 0.5)), dir, TIER_SPARKS[t], tier_edge_col(), t)


func dur_mult() -> float:
	return Game.stat(&"stat_yeongheom", 1.0)


func speed_mult() -> float:
	return Game.stat(&"stat_gise", 1.0)


## 신장 수(Amount): 원형마다 해석이 다르다(amount_rule). 상한 limits.amt_cap.
func sinjang() -> int:
	return clampi(int(Game.stat(&"stat_sinjang", 0.0)), 0, 10)


## 개수 필드 + 신장 수(상한 amt_cap).
func amount(field: String = "amt", default: float = 1.0) -> int:
	var cap: int = int(limit("amt_cap", 10))
	return clampi(int(s(field, default)) + sinjang(), 1, maxi(cap, int(s(field, default))))


func is_white() -> bool:
	return color == K.DmgColor.WHITE


func is_red() -> bool:
	return color == K.DmgColor.RED


## 이 무구 연출의 주색(팔레트). 적 = jk 계열, 백·결합 = 한지 계열(순백 #f2ece0 금지).
func col_main() -> Color:
	return K.COL_JEOK if is_red() else K.COL_HANJI


func col_hi() -> Color:
	return K.COL_JEOK_HI if is_red() else K.COL_HANJI


func col_dk() -> Color:
	return K.COL_JEOK_DK if is_red() else K.COL_HANJI_DK


func player_pos() -> Vector2:
	return Game.player.global_position if Game.player != null else Vector2.ZERO


func move_dir() -> Vector2:
	var p: Player = Game.player as Player
	return p.last_move_dir if p != null else Vector2.DOWN


func moving_speed() -> float:
	var p: Player = Game.player as Player
	return p.vel.length() if p != null else 0.0


func enemies() -> EnemyManager:
	return Game.enemies as EnemyManager


func pool() -> ProjectilePool:
	return Game.projectiles as ProjectilePool


# ─── 조준 ────────────────────────────────────────────────────────────

## 조준 대상 슬롯. 붉은 무구: 풀릴 기색 일반 잡귀·자동조준 제외·소멸 중 제외(02 5.2).
## 백 무구: 풀릴 기색을 거리 ×0.6 으로 우대(지전 "풀릴 기색 우선"). elite_first: 정예 이상 우선(사인참사검).
func find_target(origin: Vector2, max_r: float, elite_first: bool = false) -> int:
	var em: EnemyManager = enemies()
	if em == null:
		return -1
	var best: int = -1
	var best_d: float = max_r * max_r
	var best_e: int = -1
	var best_ed: float = best_d
	var red: bool = is_red()
	for k in em.active_count:
		var i: int = em.active[k]
		var f: int = em.flags[i]
		if (f & (EnemyManager.F_DYING | EnemyManager.F_AUTO_TARGET_EXEMPT)) != 0:
			continue
		var pull: bool = (f & EnemyManager.F_PULLIL) != 0
		var elite: bool = (f & EnemyManager.F_ELITE_PLUS) != 0
		if red and pull and not elite:
			continue
		var dx: float = em.px[i] - origin.x
		var dy: float = em.py[i] - origin.y
		var d: float = dx * dx + dy * dy
		if not red and pull:
			d *= 0.36
		if d < best_d:
			best_d = d
			best = i
		if elite_first and elite and d < best_ed:
			best_ed = d
			best_e = i
	return best_e if best_e >= 0 else best


## 시험을 보는 신령의 자리(없으면 INF) — 빈 무대에서도 무구가 신령을 겨눈다(재설계 M6).
func boss_pt() -> Vector2:
	return (mgr as WeaponManager).boss_pt if mgr != null else Vector2.INF


## 화신이 origin 에서 max_r 안에 있고, 고른 적(best, 없으면 -1)보다 먼저 겨눌 차례인가. 거리에는 boss_bias 를 곱해 견준다.
func boss_first(origin: Vector2, max_r: float, best: int) -> bool:
	var bp: Vector2 = boss_pt()
	if bp == Vector2.INF:
		return false
	var d: float = origin.distance_to(bp)
	if d > max_r:
		return false
	if best < 0:
		return true
	return d * (mgr as WeaponManager).boss_bias <= origin.distance_to(enemies().pos_of(best))


## 이번 발사가 화신(자리 ap, 몸 반지름 body_r)에게 닿는 데 걸리는 시간(초). 안 닿으면 -1. 닿는 거리 = 무구 area 를 [min_r, max_r] 로 자른 값(px).
## 기본 = 둘레를 때리는 무구(오라·파동·회전·장판). 방향이 있는 무구는 하위 원형이 덮어쓴다.
func boss_hit_s(ap: Vector2, body_r: float, min_r: float, max_r: float) -> float:
	return 0.0 if player_pos().distance_to(ap) - body_r <= clampf(s("area", 2.0) * K.UNIT_PX * area_mult(), min_r, max_r) else -1.0


## 신령에게 곧장 가는 탄의 수명(초): 신령 몸에서 멈추게 줄인다 — 빈 무대에서 탄이 신령을 꿰뚫고 지나가 보이지 않게. 안 닿으면 life 그대로.
func boss_cut_life(o: Vector2, dir: Vector2, spd: float, life: float) -> float:
	var bp: Vector2 = boss_pt()
	if bp == Vector2.INF or spd <= 1.0:
		return life
	var rel: Vector2 = bp - o
	var d: float = rel.length()
	if d <= BOSS_REACH_PX or absf(dir.angle_to(rel)) > atan2(BOSS_REACH_PX, d):
		return life
	return minf(life, (d - BOSS_REACH_PX * 0.5) / spd)


## 발사 신호를 내지 않는 무구(늘 도는 것·따라다니는 장판)가 곁에 있는 대상에게 초당 주는 피해. x = 초당 피해, y = 닿는 거리(px). 쏘는 무구는 0.
func steady_rate() -> Vector2:
	return Vector2.ZERO


## 가장 가까운 적 방향(없으면 마지막 이동 방향).
func aim_dir(max_range_u: float = 14.0, elite_first: bool = false) -> Vector2:
	var em: EnemyManager = enemies()
	if em != null:
		var o: Vector2 = player_pos()
		var i: int = find_target(o, max_range_u * K.UNIT_PX, elite_first)
		if boss_first(o, max_range_u * K.UNIT_PX, i):
			return (boss_pt() - o).normalized() if boss_pt().distance_squared_to(o) > 1.0 else move_dir()
		if i >= 0:
			var d: Vector2 = em.pos_of(i) - o
			if d.length_squared() > 1.0:
				return d.normalized()
	return move_dir()


var _nn_d: PackedFloat32Array = PackedFloat32Array()


## 가장 가까운 서로 다른 n체(각궁). out 에 슬롯, 반환 개수.
func nearest_n(origin: Vector2, max_r: float, n: int, out: PackedInt32Array) -> int:
	var em: EnemyManager = enemies()
	if em == null or n <= 0:
		return 0
	if _nn_d.size() < out.size():
		_nn_d.resize(out.size())
	n = mini(n, out.size())
	var cnt: int = 0
	var lim: float = max_r * max_r
	var red: bool = is_red()
	for k in em.active_count:
		var i: int = em.active[k]
		var f: int = em.flags[i]
		if (f & (EnemyManager.F_DYING | EnemyManager.F_AUTO_TARGET_EXEMPT)) != 0:
			continue
		if red and (f & EnemyManager.F_PULLIL) != 0 and (f & EnemyManager.F_ELITE_PLUS) == 0:
			continue
		var dx: float = em.px[i] - origin.x
		var dy: float = em.py[i] - origin.y
		var d: float = dx * dx + dy * dy
		if d >= lim:
			continue
		if cnt < n:
			out[cnt] = i
			_nn_d[cnt] = d
			cnt += 1
		else:
			var worst: int = 0
			for j in range(1, cnt):
				if _nn_d[j] > _nn_d[worst]:
					worst = j
			if d < _nn_d[worst]:
				out[worst] = i
				_nn_d[worst] = d
	return cnt


## 4방향 인덱스(0 E, 1 S, 2 W, 3 N).
static func dir4_of(v: Vector2) -> int:
	if absf(v.x) >= absf(v.y):
		return 0 if v.x >= 0.0 else 2
	return 1 if v.y > 0.0 else 3


static func dir4_vec(d4: int) -> Vector2:
	match d4:
		1:
			return Vector2.DOWN
		2:
			return Vector2.LEFT
		3:
			return Vector2.UP
	return Vector2.RIGHT


# ─── 피해 파이프라인 ────────────────────────────────────────────────

## 재타격 간격 확인 + 기록. interval_s <= 0 이면 같은 틱 중복만 막는다.
func can_hit(enemy_slot: int, interval_s: float) -> bool:
	var t: int = Game.game_tick
	var iv: int = maxi(1, int(interval_s * K.TICK_HZ))
	if t - _hit_last[enemy_slot] < iv:
		return false
	_hit_last[enemy_slot] = t
	return true


## 적에게 피해 요청(이번 틱 resolve_hits 에서 일괄 해석).
## level_dmg: 레벨 피해(적 기준). 결합(양면) 무구는 대상이 풀릴 기색이면 백 모드로 white_dmg 비율을 쓴다.
## kb_u: 넉백 거리(u). 백 무구는 풀릴 기색을 밀지 않는다(globals.knockback_vs_pullil.white = 0) — F_PULL 이면 끌어온다.
func deal(enemy_slot: int, level_dmg: float, kb_dir: Vector2 = Vector2.ZERO, kb_u: float = 0.0, special_mult: float = 1.0, opts: int = 0) -> void:
	var em: EnemyManager = enemies()
	if em == null or not em.is_alive(enemy_slot):
		return
	var f: int = em.flags[enemy_slot]
	var pull: bool = (f & EnemyManager.F_PULLIL) != 0
	var elite: bool = (f & EnemyManager.F_ELITE_PLUS) != 0
	var col: int = color
	var dmg: float = level_dmg
	if col == K.DmgColor.UNION:
		if pull:
			col = K.DmgColor.WHITE
			var rd: float = s("dmg", 1.0)
			dmg = level_dmg * (s("white_dmg", rd * 0.4) / maxf(rd, 1.0))
		else:
			col = K.DmgColor.RED
	var white: bool = col == K.DmgColor.WHITE
	if white and pull and (opts & F_PULL) == 0:
		kb_u = 0.0
	var mult: float = special_mult * (mgr as WeaponManager).target_mult(enemy_slot)
	if elite and bool(params.get("elite_bonus", false)):
		mult *= maxf(1.0, s("elite", 1.0))
	var extra_crit: float = s("crit", 0.0) if (opts & F_NO_CRIT) == 0 else -1.0
	var r: Vector2 = DamageCalc.roll(dmg, white, extra_crit, mult)
	em.queue_hit(enemy_slot, r.x, col, r.y > 0.5, kb_dir, kb_u, slot)
	hits_total += 1
	dmg_total += r.x
	if (opts & F_NO_SFX) == 0:
		_note_impact(enemy_slot, kb_dir)
	if (opts & F_NO_SFX) == 0:
		(mgr as WeaponManager).note_hit(self, enemy_slot)


## 원형 범위 피해(장판·파동·폭발). 반환: 맞힌 수.
func deal_circle(center: Vector2, r_px: float, level_dmg: float, kb_u: float = 0.0, interval_s: float = 0.0, special_mult: float = 1.0, opts: int = 0) -> int:
	var em: EnemyManager = enemies()
	if em == null:
		return 0
	var n: int = em.query_circle(center, r_px, _q)
	var hit: int = 0
	for k in n:
		var i: int = _q[k]
		if (em.flags[i] & EnemyManager.F_DYING) != 0:
			continue
		if not can_hit(i, interval_s):
			continue
		var d: Vector2 = em.pos_of(i) - center
		deal(i, level_dmg, d.normalized() if d.length_squared() > 0.01 else Vector2.RIGHT, kb_u, special_mult, opts)
		hit += 1
	return hit


## 상태이상 요청(enemies 소유 API, 있으면 호출). id: st_bongbak 봉박 · st_gyeongak 경악(공포) · st_gyeongjik 경직 · st_dunhwa 둔화.
func apply_status(enemy_slot: int, st: StringName, dur_s: float, strength: float = 1.0) -> void:
	var em: EnemyManager = enemies()
	if em == null or not em.is_alive(enemy_slot):
		return
	if em.has_method(&"apply_status"):
		em.call(&"apply_status", enemy_slot, st, dur_s, strength)
		return
	# TODO(enemies): apply_status(slot, st, dur_s, strength) 공개 API(둔화·경악 포함). 그때까지 봉박·경직만 freeze 로 대체(일반 잡귀 한정).
	if (st == &"st_bongbak" or st == &"st_gyeongjik") and (em.flags[enemy_slot] & EnemyManager.F_ELITE_PLUS) == 0:
		em.freeze(enemy_slot, maxi(1, int(dur_s * K.TICK_HZ)))


# ─── 지연 타격(낙뢰·꽃잎·후속 충격파) ──────────────────────────────

const STRIKE_CAP: int = 64
var st_t: PackedFloat32Array = PackedFloat32Array()      # 남은 시간(s), <= -1 비어 있음
var st_x: PackedFloat32Array = PackedFloat32Array()
var st_y: PackedFloat32Array = PackedFloat32Array()
var st_r: PackedFloat32Array = PackedFloat32Array()
var st_dmg: PackedFloat32Array = PackedFloat32Array()
var st_kb: PackedFloat32Array = PackedFloat32Array()
var st_code: PackedInt32Array = PackedInt32Array()
var st_fx: Array[StringName] = []
var st_live: int = 0


func _strike_alloc() -> void:
	st_t.resize(STRIKE_CAP)
	st_t.fill(-1.0)
	st_x.resize(STRIKE_CAP)
	st_y.resize(STRIKE_CAP)
	st_r.resize(STRIKE_CAP)
	st_dmg.resize(STRIKE_CAP)
	st_kb.resize(STRIKE_CAP)
	st_code.resize(STRIKE_CAP)
	st_fx.resize(STRIKE_CAP)
	ac_t.resize(ACT_CAP)
	ac_t.fill(-1.0)
	ac_code.resize(ACT_CAP)
	ac_x.resize(ACT_CAP)
	ac_y.resize(ACT_CAP)
	ac_m.resize(ACT_CAP)
	dot_h.resize(DOT_CAP)
	dot_h.fill(-1)
	dot_t.resize(DOT_CAP)
	dot_dps.resize(DOT_CAP)
	dot_acc.resize(DOT_CAP)


## delay_s 뒤 pos 에 반경 r_px 원형 피해(code: 하위 _strike 훅 구분, 0 = 기본 원형 피해).
func schedule_strike(pos: Vector2, delay_s: float, r_px: float, dmg: float, kb_u: float = 0.0, fx: StringName = &"", code: int = 0) -> void:
	var best: int = -1
	for k in STRIKE_CAP:
		if st_t[k] < -0.5:
			best = k
			break
	if best < 0:
		return
	st_t[best] = maxf(0.0, delay_s)
	st_x[best] = pos.x
	st_y[best] = pos.y
	st_r[best] = r_px
	st_dmg[best] = dmg
	st_kb[best] = kb_u
	st_code[best] = code
	st_fx[best] = fx
	st_live += 1


func _tick_strikes(dt: float) -> void:
	if st_live <= 0:
		return
	for k in STRIKE_CAP:
		if st_t[k] < -0.5:
			continue
		st_t[k] -= dt
		if st_t[k] <= 0.0:
			st_t[k] = -1.0
			st_live -= 1
			var p: Vector2 = Vector2(st_x[k], st_y[k])
			if st_code[k] == 0:
				deal_circle(p, st_r[k], st_dmg[k], st_kb[k])
			else:
				_strike(st_code[k], p, st_r[k], st_dmg[k], st_kb[k])
			if st_fx[k] != &"":
				play_fx(st_fx[k], p)


## 하위 원형: 특수 지연 타격(code > 0).
func _strike(_code: int, p: Vector2, r_px: float, dmg: float, kb_u: float) -> void:
	deal_circle(p, r_px, dmg, kb_u)


## 대기 중인 지연 타격 표시(작은 별 표식, 발동 직전 깜빡임). 하위 원형이 원할 때 draw() 에서 호출.
func draw_pending_strikes(ci: CanvasItem, c: Color) -> void:
	if st_live <= 0:
		return
	var blink: bool = (Game.anim_tick() / 3) % 2 == 0
	for k in STRIKE_CAP:
		if st_t[k] < -0.5 or st_t[k] > 0.6:
			continue
		var p: Vector2 = K.rndv(Vector2(st_x[k], st_y[k]))
		var cc: Color = c if (st_t[k] > 0.15 or blink) else K.COL_HWANG
		ci.draw_rect(Rect2(p + Vector2(-1, -3), Vector2(3, 7)), cc)
		ci.draw_rect(Rect2(p + Vector2(-3, -1), Vector2(7, 3)), cc)
		ci.draw_rect(Rect2(p, Vector2(1, 1)), K.COL_HANJI)


# ─── 예약 동작(연속 찌르기·2회전·후속 고리) ───────────────────────

const ACT_CAP: int = 24
var ac_t: PackedFloat32Array = PackedFloat32Array()
var ac_code: PackedInt32Array = PackedInt32Array()
var ac_x: PackedFloat32Array = PackedFloat32Array()
var ac_y: PackedFloat32Array = PackedFloat32Array()
var ac_m: PackedFloat32Array = PackedFloat32Array()


func schedule_action(delay_s: float, code: int, dir: Vector2 = Vector2.ZERO, mult: float = 1.0) -> void:
	for k in ACT_CAP:
		if ac_t[k] < -0.5:
			ac_t[k] = maxf(0.0, delay_s)
			ac_code[k] = code
			ac_x[k] = dir.x
			ac_y[k] = dir.y
			ac_m[k] = mult
			return


func _tick_actions(dt: float) -> void:
	for k in ACT_CAP:
		if ac_t[k] < -0.5:
			continue
		ac_t[k] -= dt
		if ac_t[k] <= 0.0:
			ac_t[k] = -1.0
			_action(ac_code[k], Vector2(ac_x[k], ac_y[k]), ac_m[k])


func _action(_code: int, _dir: Vector2, _mult: float) -> void:
	pass


# ─── 지속 피해(화상: 적, 결단 없음) ────────────────────────────────

const DOT_CAP: int = 128
var dot_h: PackedInt32Array = PackedInt32Array()
var dot_t: PackedFloat32Array = PackedFloat32Array()
var dot_dps: PackedFloat32Array = PackedFloat32Array()
var dot_acc: PackedFloat32Array = PackedFloat32Array()
var dot_live: int = 0


## 갱신형 지속 피해(같은 대상이면 시간 갱신, 더 강한 값 유지).
func add_dot(enemy_slot: int, dps: float, dur_s: float) -> void:
	var em: EnemyManager = enemies()
	if em == null:
		return
	var h: int = em.handle_of(enemy_slot)
	var free: int = -1
	for k in DOT_CAP:
		if dot_h[k] == h:
			dot_t[k] = maxf(dot_t[k], dur_s)
			dot_dps[k] = maxf(dot_dps[k], dps)
			return
		if free < 0 and dot_h[k] < 0:
			free = k
	if free < 0:
		return
	dot_h[free] = h
	dot_t[free] = dur_s
	dot_dps[free] = dps
	dot_acc[free] = 0.0
	dot_live += 1


func _tick_dots(dt: float) -> void:
	if dot_live <= 0:
		return
	var em: EnemyManager = enemies()
	for k in DOT_CAP:
		if dot_h[k] < 0:
			continue
		var i: int = em.slot_of(dot_h[k]) if em != null else -1
		dot_t[k] -= dt
		if i < 0 or not em.is_alive(i) or dot_t[k] <= 0.0:
			dot_h[k] = -1
			dot_live -= 1
			continue
		dot_acc[k] += dt
		if dot_acc[k] >= 0.5:
			dot_acc[k] -= 0.5
			deal(i, dot_dps[k] * 0.5, Vector2.ZERO, 0.0, 1.0, F_NO_CRIT | F_NO_SFX)


# ─── 선딜·타격·후딜 (GAME_FEEL 3.1·3.2, 렌더 전용) ────────────────

var wu_target: float = -1.0          # 선딜 중인 발사 박 시각(박 시계 초), -1 없음
var wu_anim_t0: float = 0.0          # 선딜 시작 연출 시각(Game.anim_time 단위)
var wu_len: float = 0.0
var fire_anim_tick: int = -100000    # 마지막 발사 틱(game_tick)
var fire_pos: Vector2 = Vector2.ZERO
var fire_dir: Vector2 = Vector2.RIGHT


func _feel_f(key: String, default: float) -> float:
	var v: Variant = feel.get(key, default)
	return float(v) if (v is float or v is int) else default


## 선딜 길이(초). feel.windup_f(20fps 프레임). 규칙: 선딜 + 타격 홀드 ≤ 그리드 간격의 80% → 넘으면 1f씩 줄임(최소 1f).
func windup_s() -> float:
	var wf: float = _feel_f("windup_f", 2.0 if id == &"wpn_sinkal" else 0.0)
	if wf <= 0.0:
		return 0.0
	var hold: float = _feel_f("impact_hold_f", 2.0)
	var step: float = Beat.beat_len_sec() if downbeat else Beat.grid_sec()
	var lim: float = step * 0.8 / 0.05
	while wf > 1.0 and wf + hold > lim:
		wf -= 1.0
	return wf * 0.05


func hold_s() -> float:
	return _feel_f("impact_hold_f", 2.0) * 0.05


func recovery_s() -> float:
	return _feel_f("recovery_f", 3.0) * 0.05


## 발사 후 경과(연출 시계, 초). 발사 전이면 큰 값.
func since_fire() -> float:
	return maxf(0.0, Game.anim_time() - float(fire_anim_tick) / K.TICK_HZ)


## 선딜 진행(0..1), 선딜 중이 아니면 -1.
func windup_prog() -> float:
	if wu_target < 0.0 or wu_len <= 0.0:
		return -1.0
	return clampf((Game.anim_time() - wu_anim_t0) / wu_len, 0.0, 1.0)


## 손 무기 동작 단계(design/19 §6.1, 렌더 전용). phase: idle | windup | hit | recover, t: 그 단계 진행 0..1.
## 선딜 진행값은 draw_windup_hand 가 쓰는 windup_prog() 그대로다. 타격 틱 = Events.weapon_fired.
func held_phase() -> Dictionary:
	var wp: float = windup_prog()
	if wp >= 0.0:
		return {"phase": &"windup", "t": wp}
	if fire_anim_tick < 0:
		return {"phase": &"idle", "t": 0.0}
	var sf: float = since_fire()
	var h: float = maxf(hold_s(), 0.05)
	if sf < h:
		return {"phase": &"hit", "t": sf / h}
	var r: float = maxf(recovery_s(), 0.05)
	if sf < h + r:
		return {"phase": &"recover", "t": (sf - h) / r}
	return {"phase": &"idle", "t": 0.0}


## 던진 무구가 아직 손에 돌아오지 않았는가(신칼 등 귀환형: 손 무기를 숨긴다). 기본 false.
func held_out() -> bool:
	return false


## 군중(화면 일반 잡귀 ≥40, 이력 40/30 — design/19 §5.1): 잔상·원판 끔, 고리 1px. 첫 프레임은 남긴다.
## Juice.fx_crowd(hud 분할이 만든 이력 판정)가 있으면 그것을, 없으면 숫자 군중·분위기 수로 대신한다.
static func fx_crowd() -> bool:
	var jc: Variant = Juice.get(&"fx_crowd")
	if jc is bool:
		return jc as bool
	if Juice.number_crowd:
		return true
	var v: VfxPlayer = Game.vfx as VfxPlayer
	return v != null and v.atmosphere != null and v.atmosphere.crowd_n >= 40


## '크게' 층(후반 2회차 — 연출 하나하나를 전체 화면에서 한눈에): Juice.fx_big(명령줄 --fx-big=0 이면 false). 없으면 true.
## 같은 실행 안 A/B·되돌리기용 — 끄면 1회차 그림 그대로다. 렌더 전용(시뮬·판정·난수 무관).
## 디버그 빌드의 --fx-big-wpn=0 은 무구 쪽 크게 층만 끈다(처치·해원 쪽 크게 층은 그대로 — 같은 실행 A/B 로 무구 몫만 보기).
static var _fxb_wpn: int = -1
static func fx_big() -> bool:
	var v: Variant = Juice.get(&"fx_big")
	if v is bool and not (v as bool):
		return false
	if _fxb_wpn < 0:
		_fxb_wpn = 0 if (OS.is_debug_build() and DebugTools.arg("fx-big-wpn") == "0") else 1
	return _fxb_wpn == 1


## 설정 '내 무기 효과'(a11y.my_fx 100/70/40%) 배율: ③궤적·④여운·원판 채움 α 에 곱한다(손 무기·②첫 프레임 제외).
static func fx_alpha() -> float:
	var v: Variant = Juice.get(&"my_fx_alpha")
	return clampf(float(v), 0.0, 1.0) if (v is float or v is int) else 1.0


## 고리 정리(후반 4회차, feedback_matrix ring_tidy.rings): 무당 둘레 고리를 한눈에 읽히는 2~3겹으로 — 같은 무구 1겹,
## 상시 범위 표시는 옅게 1겹, 맥동 순간만 진하게(짧고 굵게, 빠르게 사라짐), 진한 고리 동시 2칸(WeaponManager), 무당 몸 상자+16 안 0.
## Juice.ring_tidy(명령줄 --ring-tidy=0 이면 false). Juice 에 없으면 명령줄을 직접 보고, 그것도 없으면 켬.
## 끄면 3회차 그림 그대로다. 렌더 전용(시뮬·판정·난수 무관).
static var _rtd: int = -1
static func ring_tidy() -> bool:
	var v: Variant = Juice.get(&"ring_tidy")
	if v is bool:
		return v as bool
	if _rtd < 0:
		_rtd = 1
		for ua: String in OS.get_cmdline_user_args():
			if ua.begins_with("--ring-tidy="):
				_rtd = 0 if ua.get_slice("=", 1) == "0" else 1
	return _rtd == 1


## 고리 정리 수치(feedback_matrix ring_tidy.rings.<key>, 없으면 기본값). 처음 읽을 때 담아 둔다.
static var _rtn: Dictionary = {}
static func rt_num(key: String, default: float) -> float:
	var v: Variant = _rtn.get(key, null)
	if v == null:
		v = Data.num("feedback_matrix", "ring_tidy.rings." + key, default)
		_rtn[key] = v
	return float(v)


## 내 고리·시트가 비우는 구멍: 고리 정리 켬이면 무당 몸 상자 +body_grow_px(16 — design/19 §5 '몸 상자+16 안 0'), 끔이면 몸 상자.
func tidy_hole() -> Rect2:
	if ring_tidy():
		return body_hole().grow(rt_num("body_grow_px", 16.0))
	return body_hole()


## 진한 고리 칸 요청(고리 정리, 렌더 전용): 이번 프레임 진하게 그릴 무당 중심 고리가 있으면 우선순위(>0, 클수록 먼저). 기본 0.
func strong_want() -> int:
	return 0


## 이번 프레임 진한 고리 칸을 받았는가(고리 정리 꺼짐·관리자 없음이면 늘 true). 못 받으면 1px α0.25 로 낮춰 그린다.
func strong_ok() -> bool:
	var wm: WeaponManager = mgr as WeaponManager
	return wm == null or wm.strong_ok(self)


## 칸을 못 받은 고리 색(1px, α ring_tidy.rings.weak_alpha 0.25).
static func weak_col(c: Color) -> Color:
	return Color(c, rt_num("weak_alpha", 0.25))


## 원샷 시트 겹침(고리 정리 켬일 때만 묻는다): 1 = 첫 프레임 가산 겹침(ovl), 2 = 진화·결합 ×2 겹침(ff2, ovl 이 있을 때만). 하위 원형이 덮어쓴다.
func sheet_overlay_mask(_fx_id: StringName) -> int:
	return 3


## 시트 재생 fps(시트 없으면 0).
func sheet_fps(fx_id: StringName) -> float:
	if fx_id == &"":
		return 0.0
	var fx: Dictionary = VfxLib.get_fx(fx_id)
	if bool(fx.get("placeholder", true)):
		return 0.0
	return float(fx["fps"])


## 손 무기 무게(design/19 §5.0 J 단계): heavy | mid | light. 표에 없으면 light.
func held_weight() -> String:
	return String(HeldWeapon.def_for(self).get("weight", "light"))


var _j_tick: int = -100000


## 묶음 타격감(design/19 §5.0 J 단계): 한 번에 hits 마리 이상(기본 3)을 맞혔을 때 무게대로 — heavy J2(16ms + 킥 1px),
## mid J1(킥 1px), light J0(없음). 무구당 0.5초 쿨다운. 개별 타격(hits < 3)은 늘 J0(군중 P6 유지).
func batch_feedback(hits: int, dir: Vector2, min_hits: int = 3) -> void:
	if hits < min_hits or Game.game_tick - _j_tick < 30:
		return
	var wt: String = held_weight()
	if wt == "light":
		return
	_j_tick = Game.game_tick
	var kd: Vector2 = K.dir8(dir) if dir.length_squared() > 0.01 else Vector2.DOWN
	if wt == "heavy":
		if new_hitstop_on():
			Juice.hitstop(16, 2)
		# 무거운 무기 J2 소리: 작두 계열 저음 레이어 1개(design/19 §5.0 소리 문법)
		if Audio.get(&"bank") != null and Audio.has_method(&"play_def"):
			_sfx_layer(&"sfx_wpn_jakdu_hit", -11.0, pow(2.0, -2.0 / 12.0))
	Juice.kick(kd, 1)


## 새 타격 멈춤(J2: 작두 첫 적중·다중 처치, design/19 §5.0)을 쓰는가. 디버그 빌드의 --no-new-hitstop 은 전후 캡처를
## 같은 시뮬로 맞출 때만 쓴다(히트스톱은 프레임↔틱 묶음을 바꿔 봇 입력 시점이 달라진다).
static func new_hitstop_on() -> bool:
	return not (OS.is_debug_build() and DebugTools.arg("no-new-hitstop") != "")


## 하위 원형이 상시형(발사 없이 tick 만)일 때 false.
func uses_fire() -> bool:
	return true


## WeaponManager.sim_step 이 틱마다 호출.
func sim_step(dt: float) -> void:
	tick(dt)
	_tick_actions(dt)
	_tick_strikes(dt)
	_tick_dots(dt)
	for sw in subs:
		sw.sim_step(dt)
	if not uses_fire():
		return
	if mgr != null and (mgr as WeaponManager).fire_hold:
		wu_target = -1.0                     # 흑룡 처치 연출 중: 새로 쏘지 않는다(이미 나간 것·지속 효과는 그대로, 재설계 M4 반복 2 심사 7)
		return
	var ws: float = windup_s()
	if ws > 0.0 and wu_target < 0.0:
		var tf: float = Beat.request_fire(beat_key, cooldown(), downbeat)
		if tf - Game.beat_sec() <= ws + 0.0005:
			wu_target = tf
			wu_len = ws
			wu_anim_t0 = float(Game.game_tick) / K.TICK_HZ
			_windup_start()
	if Beat.try_fire(beat_key, cooldown(), downbeat):
		wu_target = -1.0
		fire_anim_tick = Game.game_tick
		fire_pos = player_pos()
		fires_total += 1
		fire()
		if not is_sub:
			_fire_sfx()
			Events.weapon_fired.emit(id, slot, player_pos())
	elif wu_target >= 0.0 and Game.beat_sec() > wu_target + 0.05:
		wu_target = -1.0                     # 박을 건너뜀(히트스톱) → 선딜 취소, 중립 복귀


func _fire_sfx() -> void:
	Audio.play_sfx(StringName("sfx_wpn_" + stem), &"SFX", -5.0, 0.05)
	_fire_sfx_layers()


## 소리 문법(design/19 §5.0): 진화 = 원래 무기 적중음을 −3반음 +2dB 짧은 레이어로 덧댐, 결합 = 짝 무기 발동음을 −6dB 로 겹침.
## 같은 sfx 0.1초 3개 상한은 SfxBank.gate 가 본다(넘치면 −6dB 하나만). 렌더·소리 전용(시뮬 무관).
func _fire_sfx_layers() -> void:
	if kind == KIND_WEAPON or Audio.get(&"bank") == null or not Audio.has_method(&"play_def"):
		return
	if kind == KIND_EVO:
		_sfx_layer(StringName("sfx_wpn_%s_hit" % stem), -9.0 + 2.0, pow(2.0, -3.0 / 12.0))
	elif kind == KIND_UNION:
		var partner: String = _union_partner_stem()
		if partner != "":
			_sfx_layer(StringName("sfx_wpn_" + partner), -5.0 - 6.0, 1.0)


func _sfx_layer(id: StringName, vol: float, pitch: float) -> void:
	var bank: Object = Audio.get(&"bank")
	var d: int = int(Audio.call(&"def_of", id))
	if d < 0:
		return
	var adj: float = 0.0
	if bank.has_method(&"gate"):
		adj = float(bank.call(&"gate", d, Game.anim_time()))
		if adj < -60.0:
			return
	Audio.call(&"play_def", d, vol + adj, pitch)


var _partner_stem: String = "?"


## 결합 무구의 짝(둘째 재료 진화의 원무구) stem. 없으면 "".
func _union_partner_stem() -> String:
	if _partner_stem != "?":
		return _partner_stem
	_partner_stem = ""
	var evs: Variant = (def.get("recipe", {}) as Dictionary).get("evolutions", []) if def.get("recipe", {}) is Dictionary else []
	if evs is Array:
		for e: Variant in evs:
			var w: String = String((Data.evolution(String(e)).get("recipe", {}) as Dictionary).get("weapon", ""))
			if w != "" and w != String(base_id):
				_partner_stem = w.trim_prefix("wpn_")
				break
	return _partner_stem


func _windup_start() -> void:
	pass


# ─── 연출 도우미(정수 좌표·90° 회전·배율 1) ──────────────────────

## angle(라디안, 유한할 때만): M7 방향 줄 시트(꽂힘·파편 등)가 그 방향 줄을 고른다 — VfxPlayer.play opts "angle".
func play_fx(fx_id: StringName, pos: Vector2, flip: int = 0, angle: float = INF) -> void:
	var v: VfxPlayer = Game.vfx as VfxPlayer
	if v == null or fx_id == &"":
		return
	var fx: Dictionary = VfxLib.get_fx(fx_id)
	if bool(fx.get("loop", false)) or bool(fx.get("placeholder", true)):
		return                                   # 원샷 재생기에 루프 시트를 넣으면 끝나지 않는다
	if is_finite(angle):
		v.play(fx_id, pos, 0.0, 1.0, {"flip": flip, "angle": angle})
	else:
		v.play(fx_id, pos, 0.0, 1.0, {"flip": flip})


func fx_name(key: String) -> StringName:
	return StringName(String(feel.get(key, "")))


## 손 앵커(렌더 좌표): 플레이어 보간 위치 + 손 높이 16 + 방향 reach px.
func hand_point(dir: Vector2, reach: float = 6.0) -> Vector2:
	var p: Player = Game.player as Player
	var base: Vector2 = p.render_pos if p != null else player_pos()
	return K.rndv(base + Vector2(0, -16) + K.dir8(dir) * reach)


func render_origin() -> Vector2:
	var p: Player = Game.player as Player
	return p.render_pos if p != null else player_pos()


## 시트 한 프레임 그리기. d4: 0 E(원본), 1 S(+90°), 2 W(좌우 반전), 3 N(−90°). t: 재생 시각(초).
## 반환 false = 비루프 시트가 끝났거나 시트 없음.
## M7: value > 0 이면 크기 사다리에서 판정 크기(px)에 맞는 칸을, dir_ang 이 유한하면 16 방향 줄을 골라 1배로 그린다(회전·배율 없음).
## hole(월드 사각형, 넓이 있을 때만): 피벗이 무당에서 멀어도(장창 찌르기 = 판정 선분 가운데) 그 안을 비우고 그린다 — 보통 tidy_hole().
## 비우면 피벗이 무당 20px 안인 큰 시트만 tidy_hole() 로 비운다(예전 그대로).
func draw_sheet(ci: CanvasItem, fx_id: StringName, pos: Vector2, t: float, d4: int = 0, tint: Color = Color.WHITE, force_loop: bool = false,
		value: float = -1.0, dir_ang: float = INF, hole: Rect2 = Rect2()) -> bool:
	if fx_id == &"":
		return false
	if value > 0.0:
		fx_id = VfxLib.variant(fx_id, value)
	var fx: Dictionary = VfxLib.get_fx(fx_id)
	if bool(fx.get("placeholder", true)):
		return false
	var regions: Array = VfxLib.regions_for(fx, dir_ang)
	var m7: bool = value > 0.0 or fx.has("dir_rows")
	if fx.has("dir_rows") and is_finite(dir_ang):
		d4 = 0
	_ov_ang = dir_ang
	if regions.is_empty():
		return false
	var n: int = regions.size()
	var fi: int = int(maxf(t, 0.0) * float(fx["fps"]))
	if bool(fx["loop"]) or force_loop:
		fi = fi % n
	elif fi >= n:
		return false
	var r: Rect2 = regions[fi]
	var ang: float = 0.0
	var sx: float = 1.0
	if d4 == 1:
		ang = PI * 0.5
	elif d4 == 2:
		sx = -1.0
	elif d4 == 3:
		ang = -PI * 0.5
	var one_shot: bool = not (bool(fx["loop"]) or force_loop)
	# 진화·결합(design/19 §5.2 H): 원샷 시트는 scale 2(정수 배율). 단 32px 넘는 시트는 1 그대로 + 첫 프레임 겹침 2f —
	# 64px 시트를 ×2(128px)로 키우면 무당 몸을 덮고 판정 원보다 커 보였다(final_held setD 캡처).
	var big_side: float = maxf(r.size.x, r.size.y)
	var scl: int = 2 if (one_shot and kind != KIND_WEAPON and big_side <= 32.0) else 1
	# M2-F 시각 단계: 원형이 그리기 직전에 sheet_mul(단계 배율)을 걸면 그만큼 키운다 — 한 변 SHEET_MUL_MAX_PX 상한.
	if m7:
		scl = 1                                  # M7 시트는 판정 크기·방향마다 따로 그렸다 — 키우지 않는다(1배 픽셀)
	var sclf: float = float(scl)
	if sheet_mul > 1.0 and not m7:
		sclf = maxf(sclf, minf(sheet_mul, SHEET_MUL_MAX_PX / maxf(big_side, 1.0)))
	# 64px 넘는 원샷 시트 동시 4장(군중 3) — 넘치면 이번 프레임은 그리지 않는다(재생은 계속: true).
	# M7 시트(사다리·방향 줄)는 한 무구의 한 프레임 묶음(한 번 쏜 장창 1+신장 4 · 삼지창 두 세트+신장 · 편곤 덧치기·뒤치기)을
	# 한 장으로 센다 — 묶음 첫 장이 칸을 받으면 나머지도 그린다(덧 창만 프레임이 빠지지 않게). 전체 상한 M7_BIG_MAX(군중 _CROWD).
	var wm: WeaponManager = mgr as WeaponManager
	if one_shot and wm != null and big_side * sclf > 64.0:
		if m7:
			if not _m7_big_ok(wm):
				return true
		else:
			if wm.big_sheets >= (3 if fx_crowd() else 4):
				return true
			wm.big_sheets += 1
	# 가산 지정(art_vfx_list add) 시트도 본체는 일반 블렌드로 그린다 — 붉은 시트의 먹 테두리가 무리 위에서 선을 지켜 준다(11-26 전후 비교).
	# 대신 첫 1~2f 를 가산 층(_add_ci)에 한 번 더 얹어 '강한 첫 프레임'을 낸다(design/19 §5.0 ②) — 붉은 무구·진화·결합 원샷 시트 공통.
	# 무당 발밑에 놓이는 큰 시트(오라 맥동·공명·결합 고리, 작두 충격파): 몸 상자를 비우고 네 조각으로 — 고리가 무당 몸·홍철릭을
	# 덮지 않게(design/19 §5.1 '몸 상자 안 손 무기만 불투명', 검토 11-26 p_red 최소 162→25).
	var xf0: Transform2D = Transform2D(ang, Vector2(sx * sclf, sclf), 0.0, K.rndv(pos))
	var dst0: Rect2 = Rect2(-K.rndv(fx["pivot"]), r.size)
	# 고리 정리(4회차): 구멍을 몸 상자+16 으로(tidy_hole), 오라형 시트는 ovl·ff2 를 뺀다(sheet_overlay_mask).
	var tidy: bool = ring_tidy()
	var hole_on: bool = hole.has_area()
	if hole_on or (big_side * sclf > 32.0 and pos.distance_squared_to(render_origin()) < 400.0):
		_draw_holed(ci, fx["texture"], dst0, r, xf0, tint, hole if hole_on else tidy_hole())
	else:
		ci.draw_set_transform_matrix(xf0)
		ci.draw_texture_rect_region(fx["texture"], dst0, r, tint)
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var om: int = sheet_overlay_mask(fx_id) if tidy else 3
	if one_shot and (is_red() or kind != KIND_WEAPON) and (om & 1) != 0:
		var two_f: bool = kind != KIND_WEAPON and big_side > 32.0
		# 진화·결합의 M7 방향 줄 시트(명두 빛줄기 조각 ~15장 · 찌르기 묶음): 겹침 두 층은 한 묶음(같은 프레임·같은 시작 시각)에 한 번만 —
		# 조각마다 얹으면 겹친 조각끼리 가산이 포화되고 ×2 겹침이 15장 생겼다(검토 misc shared_requests).
		var vol_ok: bool = kind == KIND_WEAPON or not fx.has("dir_rows") or _ovl_volley_first(t)
		if vol_ok and fi <= (1 if two_f else 0) and _first_frame_ok(fx_id, t):
			add_overlay(fx_id, pos, fi, d4, 0.6, sclf, hole if hole_on else tidy_hole())
			# 진화·결합 발동 순간(크게, 2회차): 32px 넘는 시트는 첫 2f 겹침을 scale 2 로 한 장 더 — 화면 전체 1초에 2번까지(WeaponManager.evo_ff_grant).
			# 바깥 고리만: 안쪽(본 겹침 자리)과 무당 몸 상자 +16px 은 비운다(가산 두 겹 포화·순백 방지). α0.5.
			# M7 시트(사다리·방향 줄)는 빼다 — 그림 = 판정이라 ×2 겹침은 판정 밖을 칠하고 1배 격자를 깬다(M7 2차 통합: 원형 전부 공통).
			if two_f and not m7 and scl == 1 and sclf <= 1.0 and fx_big() and (om & 2) != 0 and _evo_ff_ok(wm, fx_id, t):
				var inner: Rect2 = xf0 * dst0
				var bh: Rect2 = body_hole().grow(16.0)
				var big_r: Rect2 = Rect2(K.rndv(pos) - dst0.size, dst0.size * 2.0)
				add_overlay(fx_id, pos, fi, d4, 0.5, 2, inner.merge(bh) if big_r.intersects(bh) else inner)
	return true


## M7 큰 원샷 시트 묶음 예산(렌더 전용): 한 무구의 한 프레임 M7 큰 시트 = big_sheets 한 칸(첫 장이 받으면 묶음 전부, 못 받으면 묶음 전부 쉼).
## 병적인 수(신장·덧치기가 쌓인 진화 여럿)를 막는 전체 상한: 프레임당 M7_BIG_MAX 장(군중 M7_BIG_MAX_CROWD).
const M7_BIG_MAX: int = 20
const M7_BIG_MAX_CROWD: int = 14
static var _m7b_frame: int = -1          # 전체 상한을 센 프레임(Engine process frame)
static var _m7b_n: int = 0
var _m7b_own_frame: int = -1             # 이 무구 묶음이 칸을 물어본 프레임
var _m7b_own_ok: bool = false


func _m7_big_ok(wm: WeaponManager) -> bool:
	var fr: int = Engine.get_process_frames()
	if fr != _m7b_frame:
		_m7b_frame = fr
		_m7b_n = 0
	if _m7b_own_frame != fr:
		_m7b_own_frame = fr
		_m7b_own_ok = wm.big_sheets < (3 if fx_crowd() else 4)
		if _m7b_own_ok:
			wm.big_sheets += 1
	if not _m7b_own_ok or _m7b_n >= (M7_BIG_MAX_CROWD if fx_crowd() else M7_BIG_MAX):
		return false
	_m7b_n += 1
	return true


## 진화·결합 M7 방향 줄 시트의 첫 프레임 겹침: 이 무구가 이번 프레임 같은 시작 시각(재생 묶음)에 처음 그리는 장이면 true(기록).
var _ovv_frame: int = -1
var _ovv_t0: PackedFloat32Array = PackedFloat32Array()


func _ovl_volley_first(t: float) -> bool:
	var fr: int = Engine.get_process_frames()
	if fr != _ovv_frame:
		_ovv_frame = fr
		_ovv_t0.clear()
	var t0: float = Game.anim_time() - maxf(t, 0.0)
	for v: float in _ovv_t0:
		if absf(v - t0) < 0.02:
			return false
	_ovv_t0.append(t0)
	return true


var _eff_t0: float = -100.0              # 크게 첫 프레임 겹침을 받은 재생의 시작 시각(anim time)
var _eff_fx: StringName = &""


## 이 재생이 크게(scale 2) 첫 프레임 겹침을 받는가. 같은 재생이면 첫 2f 동안 계속 true. 렌더 전용.
func _evo_ff_ok(wm: WeaponManager, fx_id: StringName, t: float) -> bool:
	var t0: float = Game.anim_time() - maxf(t, 0.0)
	if fx_id == _eff_fx and absf(t0 - _eff_t0) < 0.02:
		return true
	if wm == null or not wm.evo_ff_grant():
		return false
	_eff_t0 = t0
	_eff_fx = fx_id
	return true


# ─── 첫 프레임 겹침 예산(design/19 §5.1): 무구당 0.25초 1회 · 전체 0.25초 창 6회(군중 4). 렌더 전용 ───────
static var _ffw_tick: int = -100000      # 전체 창 시작(anim tick)
static var _ffw_n: int = 0
var _ff_t0: float = -100.0               # 이 무구가 마지막으로 받은 재생의 시작 시각(anim time)
var _ff_fx: StringName = &""


## 지금 그리는 재생(fx_id, 재생 시각 t)이 첫 프레임 겹침을 받는가. 같은 재생이면 첫 프레임 동안 계속 true.
func _first_frame_ok(fx_id: StringName, t: float) -> bool:
	var now_t: float = Game.anim_time()
	var t0: float = now_t - maxf(t, 0.0)
	if fx_id == _ff_fx and absf(t0 - _ff_t0) < 0.02:
		return true
	if now_t - _ff_t0 < 0.25:
		return false
	var nowk: int = Game.anim_tick_cur
	if nowk - _ffw_tick >= 15:
		_ffw_tick = nowk
		_ffw_n = 0
	if _ffw_n >= 6:   # 첫 프레임 겹침은 군중에서도 줄이지 않는다(design/19 §5.1 ②, 검토 11-26) — 예산은 여운(④) 쪽에서 맞춘다
		return false
	_ffw_n += 1
	_ff_t0 = t0
	_ff_fx = fx_id
	return true


## 무당 몸 상자(design/19 §5.1: ±14, −40~+4) — 내 VFX 가산 채움을 비우는 구멍(월드 좌표).
func body_hole() -> Rect2:
	var ro: Vector2 = K.rndv(render_origin())
	return Rect2(ro + Vector2(-14, -40), Vector2(28, 44))


## 첫 프레임 가산 물들임: 붉은 무구 = 한지(1.3배, 어두운 시트를 한지 쪽으로), 진화 = 황 어둠, 결합 = 적/한지 2f 번갈아.
## 진화·결합은 채널 ≤1.0 — 1을 넘는 황(1.25, 0.98, 0.32)은 한지 시트에 더해지면 무당 금 #f5d66b ±12 로 떠
## 무당 금 테와 섞였다(design/18 '금 = 무당 전용', 검토 11-26 몸 밖 금 1→144).
func overlay_tint(alpha: float) -> Color:
	if kind == KIND_EVO:
		return Color(169.0 / 255.0, 124.0 / 255.0, 27.0 / 255.0, alpha)   # 황 어둠 #a97c1b
	if kind == KIND_UNION and (Game.anim_tick_cur / 3) % 2 == 1:
		return Color(K.COL_JEOK_HI, alpha)
	if kind == KIND_UNION:
		return Color(K.COL_HANJI_DK, alpha)
	return Color(1.3, 1.2, 1.0, alpha)


## 시트 한 장을 hole(월드 사각형) 안만 비우고 네 조각으로 그린다(일반 블렌드). 회전·반전·배율은 xf 로.
func _draw_holed(ci: CanvasItem, tex: Texture2D, dst: Rect2, r: Rect2, xf: Transform2D, tint: Color, hole: Rect2) -> void:
	ci.draw_set_transform_matrix(xf)
	var hc: Rect2 = dst.intersection(xf.affine_inverse() * hole)
	if not hc.has_area():
		ci.draw_texture_rect_region(tex, dst, r, tint)
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		return
	var parts: Array[Rect2] = [
		Rect2(dst.position, Vector2(dst.size.x, hc.position.y - dst.position.y)),
		Rect2(Vector2(dst.position.x, hc.end.y), Vector2(dst.size.x, dst.end.y - hc.end.y)),
		Rect2(Vector2(dst.position.x, hc.position.y), Vector2(hc.position.x - dst.position.x, hc.size.y)),
		Rect2(Vector2(hc.end.x, hc.position.y), Vector2(dst.end.x - hc.end.x, hc.size.y))]
	for pr: Rect2 in parts:
		var p0: Vector2 = pr.position.round()
		var ps: Vector2 = pr.end.round() - p0
		if ps.x >= 1.0 and ps.y >= 1.0:
			ci.draw_texture_rect_region(tex, Rect2(p0, ps), Rect2(r.position + (p0 - dst.position), ps), tint)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## 첫 프레임 겹침(design/19 §5.0 ② '강한 한 장'): 시트의 frame 번째 그림을 단색 가산으로 한 번 더(배율 정수).
## 본 층(_draw) 안에서만 부른다. alpha 0.6 기본. hole(월드 사각형)이 있으면 그 안은 비운다(회전·반전·배율 모두 —
## 구멍을 시트 로컬 좌표로 되돌려 위·아래·좌·우 네 조각으로 나눈다).
var _ov_ang: float = INF                 # 지금 그리는 draw_sheet 의 방향(겹침 층이 같은 방향 줄을 쓰게)


func add_overlay(fx_id: StringName, pos: Vector2, frame: int = 0, d4: int = 0, alpha: float = 0.6, scl: float = 1.0, hole: Rect2 = Rect2()) -> void:
	var wm: WeaponManager = mgr as WeaponManager
	if wm == null or fx_id == &"":
		return
	var fx: Dictionary = VfxLib.get_fx(fx_id)
	if bool(fx.get("placeholder", true)):
		return
	var regions: Array = VfxLib.regions_for(fx, _ov_ang)
	if regions.is_empty():
		return
	var r: Rect2 = regions[clampi(frame, 0, regions.size() - 1)]
	var ang: float = 0.0
	var sx: float = scl
	if d4 == 1:
		ang = PI * 0.5
	elif d4 == 2:
		sx = -sx
	elif d4 == 3:
		ang = -PI * 0.5
	var xf: Transform2D = Transform2D(ang, Vector2(sx, scl), 0.0, K.rndv(pos))
	var dst: Rect2 = Rect2(-K.rndv(fx["pivot"]), r.size)
	var col: Color = overlay_tint(alpha)
	if hole.has_area():
		var hl: Rect2 = xf.affine_inverse() * hole
		var hc: Rect2 = dst.intersection(hl)
		if hc.has_area():
			var parts: Array[Rect2] = [
				Rect2(dst.position, Vector2(dst.size.x, hc.position.y - dst.position.y)),
				Rect2(Vector2(dst.position.x, hc.end.y), Vector2(dst.size.x, dst.end.y - hc.end.y)),
				Rect2(Vector2(dst.position.x, hc.position.y), Vector2(hc.position.x - dst.position.x, hc.size.y)),
				Rect2(Vector2(hc.end.x, hc.position.y), Vector2(dst.end.x - hc.end.x, hc.size.y))]
			for pr: Rect2 in parts:
				if pr.size.x >= 1.0 and pr.size.y >= 1.0:
					var p0: Vector2 = pr.position.round()
					var ps: Vector2 = (pr.end.round() - p0)
					if ps.x >= 1.0 and ps.y >= 1.0:
						wm.push_add(fx["texture"], Rect2(p0, ps), Rect2(r.position + (p0 - dst.position), ps), xf, col)
			return
	wm.push_add(fx["texture"], dst, r, xf, col)


## 시트 한 프레임을 정수 배율로(꽂힘 1f scale 2 등). 일반 블렌드.
func draw_sheet_frame(ci: CanvasItem, fx_id: StringName, pos: Vector2, frame: int, scl: int = 1, tint: Color = Color.WHITE) -> void:
	var fx: Dictionary = VfxLib.get_fx(fx_id)
	if bool(fx.get("placeholder", true)):
		return
	var regions: Array = fx["regions"]
	if regions.is_empty():
		return
	var r: Rect2 = regions[clampi(frame, 0, regions.size() - 1)]
	ci.draw_set_transform(K.rndv(pos), 0.0, Vector2(scl, scl))
	ci.draw_texture_rect_region(fx["texture"], Rect2(-K.rndv(fx["pivot"]), r.size), r, tint)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## 시트 길이(초). 시트 없으면 0.
func sheet_len(fx_id: StringName) -> float:
	if fx_id == &"":
		return 0.0
	var fx: Dictionary = VfxLib.get_fx(fx_id)
	if bool(fx.get("placeholder", true)):
		return 0.0
	return float((fx["regions"] as Array).size()) / maxf(1.0, float(fx["fps"]))


## 고리 밑 먹 받침(design/18 §1.6): 흰·회색 무리 위에서도 내 고리 선이 끊겨 보이지 않게 바깥 1px 먹. 어두운 색 선은 생략.
## 실선 고리(draw_ring)만 받친다. 점선 고리는 조각마다 호가 하나씩 늘어 묶음(draw call)이 크게 늘어서 뺐다(측정: 14:00 +55).
const COL_RING_INK: Color = Color(0.0549, 0.0431, 0.0863)    # 먹 #0e0b16


static func _ring_needs_ink(col: Color) -> bool:
	return col.a > 0.5 and (0.299 * col.r + 0.587 * col.g + 0.114 * col.b) > 0.3


## 무구 층(본 층·바닥 층)의 고리 묶음(RingBatch). 그 밖의 ci 면 null(즉시 그리기).
func ring_batch(ci: CanvasItem) -> RingBatch:
	var wm: WeaponManager = mgr as WeaponManager
	if wm == null:
		return null
	if ci == wm:
		return wm.rb_main
	if ci == wm._ground:
		return wm.rb_ground
	return null


## 1px 점선 원(장판 경계: 불투명 팔레트색, 반투명 금지). every: 몇 조각마다 하나 그릴지. seg ≤0 이면 반경으로(12~72).
## 무구 층이면 RingBatch 로 모아 색마다 한 번에 그린다(점선 조각마다 draw_arc 1개였다 — 방울 여운 한 바퀴 32개).
func draw_dotted_ring(ci: CanvasItem, c: Vector2, r: float, col: Color, every: int = 2, phase: float = 0.0, seg: int = -1) -> void:
	var sg: int = seg if seg > 0 else clampi(int(r / 3.0), 12, 72)
	var rb: RingBatch = ring_batch(ci)
	if rb != null:
		rb.dotted(c, r, col, every, phase, sg)
		return
	for k in sg:
		if k % every == 0:
			var a0: float = TAU * float(k) / float(sg) + phase
			ci.draw_arc(K.rndv(c), roundf(r), a0, a0 + TAU / float(sg), 2, col, 1.0)


## 정수 원(점선 없이). 선딜 예고·판정 원. 굵기 w 선(draw_arc 와 같은 두께, 묶음 경로도 같다). hole: 그 안 선분은 버린다(묶음 경로만).
func draw_ring(ci: CanvasItem, c: Vector2, r: float, col: Color, w: float = 1.0, hole: Rect2 = Rect2()) -> void:
	var rb: RingBatch = ring_batch(ci)
	if rb != null:
		rb.ring(c, r, col, maxi(1, int(roundf(w))), r >= 3.0 and _ring_needs_ink(col), hole)
		return
	var seg: int = clampi(int(r * 0.5), 12, 64)
	if r >= 3.0 and _ring_needs_ink(col):
		ci.draw_arc(K.rndv(c), roundf(r) + (w + 1.0) * 0.5, 0.0, TAU, seg, COL_RING_INK, 1.0)
	ci.draw_arc(K.rndv(c), roundf(r), 0.0, TAU, seg, col, w)


## 선딜 공통 표시: 손 앵커 반짝(#f5d66b 대신 팔레트 황) + 진행 중 예고선. 하위 원형이 draw() 첫머리에서 호출.
func draw_windup_hand(ci: CanvasItem, dir: Vector2) -> void:
	var wp: float = windup_prog()
	if wp < 0.0:
		return
	var hd: Dictionary = HeldWeapon.def_for(self)
	if not hd.is_empty() and String(hd.get("hand", "main")) != "none":
		return                        # 손 무기가 선딜 자세(젖힘·들어 올림)를 직접 보여 준다(design/19 §6)
	var hp: Vector2 = hand_point(dir, 6.0 + roundf(wp * 3.0))
	var c: Color = K.COL_HWANG if wp > 0.5 else col_hi()
	ci.draw_rect(Rect2(hp - Vector2(1, 1), Vector2(3, 3)), c)
	if wp > 0.5:
		ci.draw_rect(Rect2(hp + Vector2(-3, 0), Vector2(7, 1)), K.COL_HWANG)
		ci.draw_rect(Rect2(hp + Vector2(0, -3), Vector2(1, 7)), K.COL_HWANG)


# ─── 하위 원형이 덮어쓰는 훅 ───────────────────────────────────────

func _on_setup() -> void:
	pass


func _on_level() -> void:
	pass


func fire() -> void:
	pass


func tick(_dt: float) -> void:
	pass


func draw(_ci: CanvasItem) -> void:
	pass


## 바닥 층(지면 위·적 아래, z −2): 장판·마름쇠·예고 원.
func draw_ground(_ci: CanvasItem) -> void:
	pass


## WeaponManager._draw 가 호출: 본 무구 + 부속 + 대기 타격.
func draw_all(ci: CanvasItem) -> void:
	draw(ci)
	for sw in subs:
		sw.draw(ci)
	draw_pending_strikes(ci, col_main())


func draw_ground_all(ci: CanvasItem) -> void:
	draw_ground(ci)
	for sw in subs:
		sw.draw_ground(ci)


## 슬롯에서 빠질 때(진화·결합 교체). 신호 연결 해제 등.
func dispose() -> void:
	for sw in subs:
		sw.dispose()
	_on_dispose()


func _on_dispose() -> void:
	pass


## 부속 무구 생성(결합: 넋전 공전·약화 결계·길베 트레일 등). 같은 슬롯·자기 박 키.
func add_sub(arch_key: StringName, sub_params: Dictionary, sub_stats: Dictionary, sub_color: String) -> WeaponBase:
	var script: GDScript = ArchetypeRegistry.script_for(arch_key)
	var w: WeaponBase = script.new() as WeaponBase
	var d: Dictionary = {"id": String(id), "color": sub_color, "stats": sub_stats}
	var p: Dictionary = sub_params.duplicate()
	p["base"] = String(sub_params.get("base", base_id))
	p["sub_key"] = ":" + String(arch_key)
	w.is_sub = true
	w.setup(d, slot, mgr, p, KIND_UNION)
	subs.append(w)
	return w


## ProjectilePool 이 이 무구의 투사체가 적에 닿았을 때 호출.
## tag: spawn_player 의 tag(0 본탄, 1.. 보조탄). proj_index: 풀 인덱스(콜백 안에서 ProjectilePool.kill 로 소모 가능).
func on_projectile_hit(enemy_slot: int, dmg: float, dir: Vector2, _tag: int = 0, _proj_index: int = -1) -> void:
	deal(enemy_slot, dmg, dir, s("kb", 0.0))


## ProjectilePool 이 이 무구의 투사체가 사라질 때 호출. reason: ProjectilePool.END_RANGE/END_RETURNED/END_PIERCE.
func on_projectile_end(_tag: int, _pos: Vector2, _vel: Vector2, _reason: int) -> void:
	pass


## track=true 로 쏜 투사체가 틱마다(이동 후) 호출.
func on_projectile_step(_tag: int, _proj_index: int, _pos: Vector2) -> void:
	pass


## 투사체 표시 계약(GAME_FEEL 3.3): {fx, trail, orient: none|spin|dir4|dir8|dir16, fps, scale(1|2), lift_px, spark, recoil_px}.
## 원본은 feel(있으면 그대로), 없으면 projectile_texture() 를 그린다. 하위 원형이 덮어써도 된다.
func proj_visual(_tag: int) -> Dictionary:
	var out: Dictionary = {}
	for k: String in ["fx", "trail", "orient", "spark"]:
		if feel.has(k):
			out[k] = StringName(String(feel[k]))
	for k: String in ["fps", "scale", "lift_px", "recoil_px"]:
		if feel.has(k):
			out[k] = int(feel[k])
	return out


var _proc_tex: Texture2D = null


## 투사체 텍스처(플레이스홀더). assets/sprites/<weapon_id>/proj.png 가 있으면 그걸 쓴다.
func projectile_texture() -> Texture2D:
	var t: Texture2D = SpriteLib.tex("res://assets/sprites/%s/proj.png" % id)
	if t != null:
		return t
	if _proc_tex == null:
		_proc_tex = make_blade_texture(10, 3)
	return _proc_tex


## 절차적 칼날/검기 텍스처(팔레트 색만, 동쪽 향함). 무구 설정 시 1회 생성.
func make_blade_texture(w: int, h: int) -> Texture2D:
	var img: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var mid: int = h / 2
	for x in w:
		var tip: bool = x >= w - 2
		for y in h:
			var dy: int = absi(y - mid)
			var half: int = 0 if tip else (mid if x > 1 else maxi(0, mid - 1))
			if dy > half:
				continue
			var c: Color = col_dk()
			if dy == 0:
				c = K.COL_HANJI if x >= w - 4 else col_hi()
			elif dy == 1:
				c = col_main()
			img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)
