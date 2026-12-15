class_name ProjectilePool
extends Node2D
## 투사체 풀(SoA, 노드 없음). 플레이어 탄 + 적 탄. 소유: combat (적 탄 패턴 생성은 enemies 가 spawn_enemy 호출).
## 상한: tech/perf_budgets caps.projectile_capacity(4096), weapons.json globals.projectile_pool(soft 600 / hard 768 플레이어 탄).
##
## 공개 API
##   spawn_player(weapon_slot, pos, vel, life_s, radius_px, dmg, pierce(-1 무한), returning, tag := 0, red := false, track := false) -> int
##       tag: 무구 안에서 투사체 종류 구분(0 본탄, 1.. 보조탄). red: 붉은 탄 — 풀릴 기색 일반 잡귀는 관통 소모 없이 지나간다
##       (weapons.json globals.red_vs_pullil_common: 판정은 하되 pierce_consumed=false, 대상당 1회).
##   spawn_enemy(pos, vel, life_s, radius_px, dmg, kind=&"prj_wonhon_tan") -> int
##   sim_step(dt)  틱 11 (이동 + 충돌 → WeaponManager.on_projectile_hit / Player.take_hit)
##   clear_all() / clear_slot(weapon_slot) / remap_slot(old, new)   (결합으로 슬롯이 줄 때 WeaponManager 가 호출)
##   alive_count, player_alive
## 콜백(WeaponManager): on_projectile_hit(wslot, enemy_slot, dmg, dir, tag, proj_index)
##                     on_projectile_end(wslot, tag, pos, vel, reason)   reason: 0 사거리 끝 · 1 손에 귀환 · 2 관통 소진
## 그리기(GAME_FEEL 3.3, 렌더 단계 R5 = render(alpha)): 보간 좌표를 K.rndv 로 정수화하고 lift(아군 16 / 적 10px)만큼 위에 그린다
##   (충돌은 지면 좌표끼리). 비정수 배율 금지(정수 1|2). 회전은 640×360 내부 해상도라 화면 픽셀 격자에 맞는다(design/19 §5.2 B):
##   proj_visual(tag) -> {fx, orient: none|spin|dir4|dir8|dir16, fps, scale(1|2), lift_px, trail, tint, core_len, ghosts, ghost_col}. spin = 사전 렌더 시트 프레임(age × fps), 단일 그림은 90° 단위 스냅(픽셀 정확 회전)만, 둥근 탄은 방향 없음.
##   ★ M7(docs/redesign/10): fx 가 16 방향 줄(dir_rows)·크기 사다리 시트면 배율·스냅을 쓰지 않고 탄마다 속도 각도 줄 + rad[i] 사다리 칸을 1배로
##   (_m7_fx · _m7_push → _draw_m7_layer). 추가 키: vis_r_px(그림 원 반지름, 측정용), desync(탄 번호로 프레임 어긋남 — 부채꼴 종이돈이 같이 펄럭이지 않게).
##   M7 몸통은 자식 PlayerShotM7 에 그린다: 같은 거름 셰이더(fx_budget 재질의 위협·무당 값을 매 프레임 베낀다)지만 '가까이 흐림'은
##   무당 몸 상자 둘레만(feedback_matrix fx_budget.shot_near_*, 기본 10~22px) — 붙어 오는 무리에 1~2칸 만에 꽂히는 Lv1 탄이
##   비행 내내 16~60% 로 흐려 '무엇을 던졌는지' 안 보이던 문제(리뷰 12-16). 시트가 제 꼬리·물결을 그리니 틱 잔상도 쓰지 않는다.
## 적 탄(design/18 §1.1·1.3 위험 층): 자식 EnemyShots(z8 절대, 내 VFX z5·재 z6·무당 테 z7 위)에서 그린다.
##   탄마다 청 링(Juice.bullet_emphasis 1 = #5f93de 1px / 2 = #a9caf5 2px, 0 = 링 없음) + 먹 1px 테(±1px 4번) + 탄 그림.
##   원귀 탄(kind 이름에 'wongwi')은 링이 jk_dk #8c1f22. 링·테는 렌더 전용(시뮬 무관).
## ★ 재설계 M1-B(docs/redesign/04 §2·§4, 2026-12-10) — 위 청 탄(vfx_cheonyeo_bullet 스프라이트 + 청 링)은 **대체됨**:
##   적 탄은 위협 층 CanvasLayer(K.THREAT_SHOT_LAYER = 9(M1 반복 2: 8 → 9, 무당 금 테 층 8 위), follow_viewport — 후처리·예고 위, HUD 아래)의 EnemyShots 에서
##   코드로 만든 자홍 탄(THREAT_CORE 심 → THREAT_HI → THREAT 링 → THREAT_DARK 1px 외곽)을 draw_texture 로 그린다
##   (같은 그림끼리 이어 그려 크기 등급마다 묶음 1개). 작은 탄 지름 13px, 원귀 탄 15px, 큰 탄(보스·정예 방사탄 prj_pox · 반지름 ≥8px) 19px.
##   진행 반대쪽 짧은 꼬리(THREAT_MID 1px)로 방향을 읽게 한다. Juice.bullet_emphasis 2(강하게) = 모든 탄 +2px. 0 도 1 과 같다(위협은 늘 보인다).

const CAPACITY: int = 4096
const HIT_MEM: int = 8
const F_ALIVE: int = 1
const F_ENEMY: int = 2
const F_RETURN: int = 4
const F_RETURNING: int = 8
const F_RED: int = 16
const F_TRACK: int = 32           # 틱마다 WeaponManager.on_projectile_step 호출(별 표식·꽃잎·거울 반사)
const END_RANGE: int = 0
const END_RETURNED: int = 1
const END_PIERCE: int = 2
const ETAG_WONGWI: int = 1        # 적 탄 ptag: 원귀 탄(재설계: 한 단계 큰 자홍 탄)
const ETAG_BIG: int = 2           # 적 탄 ptag 비트: 큰 탄(보스·정예 방사탄 prj_pox, 반지름 ≥ BIG_R_PX) — 렌더 전용
const BIG_R_PX: float = 8.0
const ENEMY_Z: int = 8
const TL = preload("res://vfx/threat_layer.gd")
## 탄 그림 반지름(px, 바깥 외곽선 끝): 작은 / 원귀 / 큰. 지름 = 2r(13 / 15 / 19px). 강조 2 면 +1(지름 +2).
const SHOT_R: PackedFloat32Array = [6.5, 7.5, 9.5]
const SHOT_CORE_R: PackedFloat32Array = [2.3, 2.6, 3.4]     # THREAT_CORE 심(1프레임째는 0.7 작게 — 2프레임 숨쉬기)
const SHOT_HI_W: PackedFloat32Array = [1.0, 1.2, 1.6]       # THREAT_HI 띠 두께
const COL_INK: Color = Color(0.0549, 0.0431, 0.0863)          # 먹 #0e0b16
const COL_RING1: Color = Color(95.0 / 255.0, 147.0 / 255.0, 222.0 / 255.0)   # 청 #5f93de
const COL_RING2: Color = Color(169.0 / 255.0, 202.0 / 255.0, 245.0 / 255.0)  # 청 밝음 #a9caf5
const COL_JK_DK: Color = Color(140.0 / 255.0, 31.0 / 255.0, 34.0 / 255.0)    # jk_dk #8c1f22

var px: PackedFloat32Array
var py: PackedFloat32Array
var vx: PackedFloat32Array
var vy: PackedFloat32Array
var life: PackedFloat32Array
var life0: PackedFloat32Array
var rad: PackedFloat32Array
var dmg: PackedFloat32Array
var born: PackedFloat32Array
var ppx: PackedFloat32Array          # 보간용 직전 틱 좌표
var ppy: PackedFloat32Array
var pdir: PackedByteArray            # 90° 스냅 방향(0 E,1 S,2 W,3 N) — 경계 히스테리시스용
var pierce: PackedInt32Array
var wslot: PackedInt32Array
var flags: PackedInt32Array
var ptag: PackedInt32Array
var hit_mem: PackedInt32Array        # CAPACITY * HIT_MEM, 적 핸들
var hit_head: PackedByteArray
var alive_count: int = 0
var player_alive: int = 0
var _free: PackedInt32Array
var _free_n: int = 0
# 재설계 M4 반복 2 B(성능, P2 요청 4): 살아 있는 탄의 가장 높은 칸 + 1(상한). 빈 칸 스택이 LIFO·낮은 칸부터라 탄이 앞쪽에 모인다 →
# 모든 훑기를 CAPACITY(4096) 대신 여기서 끊는다. 늘리기 = _alloc, 줄이기 = sim_step 끝에서 위에서부터 죽은 칸을 걷어낸다(게으르게).
# 같은 칸을 같은 순서로 도니 시뮬은 그대로(sim_step 은 도중에 생긴 더 높은 칸도 예전처럼 같은 틱에 돈다).
var _hi: int = 0
var _q: PackedInt32Array = PackedInt32Array()
var _cull_px: float = 40.0 * 32.0
var _vis_cache: Dictionary = {}       # wslot*16+tag -> {fx dict + 표시 옵션}
var _enemy_fx: Dictionary = {}
var _anim_t: float = 0.0
var _hard_cap: int = 768
var _alpha: float = 0.0
var _lift_player: float = 16.0
var _lift_enemy: float = 10.0
var _scale_warned: bool = false
var _eshots: Node2D = null            # 적 탄 층(재설계 M1-B: CanvasLayer K.THREAT_SHOT_LAYER 의 자식)
var _core_pts: PackedVector2Array = PackedVector2Array()   # 탄 한지 심선(선분 쌍) — _draw 끝에서 draw_multiline 1번
var _ring_tex: Dictionary = {}        # [mode, wongwi] -> ImageTexture(가운데 맞춤) — 예전 청 링(쓰지 않음)
var _shot_tex: Dictionary = {}        # (등급 × 2 + 프레임) × 2 + 강조 -> ImageTexture(자홍 탄, 가운데 맞춤)
var _es_pos: PackedVector2Array = PackedVector2Array()     # 적 탄 그리기 버퍼(프레임마다 재사용)
var _es_cls: PackedByteArray = PackedByteArray()
var _es_tail: PackedVector2Array = PackedVector2Array()
var _es_tail_col: PackedColorArray = PackedColorArray()
## 재설계 M2-F 내 탄 시각 단계(Lv1-2 / 3-5 / 6-7 / 8 / 진화): 그림 배율 1.0→2.0(비정수 허용, 한 변 40px 상한) · 잔상 2→6장
## (가까운 잔상은 금 밝음/한지, 먼 잔상은 무구 색) · 단계 2+ 가산 빛 원(흰 심 → 금 밝음 가장자리)을 자식 _glow(BLEND_ADD)에 한 묶음으로.
var _glow: Node2D = null
var _glow_tex: Dictionary = {}          # 지름 px → 빛 원 텍스처(정수 크기 그대로 — 픽셀 늘림 없이)
var _glow_pos: PackedVector2Array = PackedVector2Array()
var _glow_sz: PackedFloat32Array = PackedFloat32Array()
var _glow_a: PackedFloat32Array = PackedFloat32Array()
const TIER_GLOW_PX: PackedFloat32Array = [0.0, 0.0, 12.0, 16.0, 20.0]
const TIER_GLOW_A: PackedFloat32Array = [0.0, 0.0, 0.3, 0.38, 0.45]
const VIS_MAX_PX: float = 40.0
const COL_GOLD_HI: Color = Color(1.0, 233.0 / 255.0, 168.0 / 255.0)     # #ffe9a8
## M7 몸통 층(자식): 거름 셰이더 사본 + 몸 상자만 흐리는 near_f. 그리기 묶음 = [텍스처, 칸 Rect2, 왼위 정수 좌표, 색] × n
const M7_SYNC: Array[StringName] = [&"pl", &"th_n", &"th_a", &"th_p", &"th_q"]
var _m7n: Node2D = null
var _m7_mat: ShaderMaterial = null
var _m7_near: Vector4 = Vector4(10.0, 22.0, 0.35, 1.2)
var _m7_q: Array = []


func _ready() -> void:
	z_index = 4
	for n: String in ["px", "py", "vx", "vy", "life", "life0", "rad", "dmg", "born", "ppx", "ppy"]:
		var a: PackedFloat32Array = PackedFloat32Array()
		a.resize(CAPACITY)
		set(n, a)
	for n: String in ["pierce", "wslot", "flags", "ptag"]:
		var b: PackedInt32Array = PackedInt32Array()
		b.resize(CAPACITY)
		set(n, b)
	hit_mem.resize(CAPACITY * HIT_MEM)
	pdir.resize(CAPACITY)
	_lift_player = Data.num("combat_core", "feel.proj.lift_player", 16.0)
	_lift_enemy = Data.num("combat_core", "feel.proj.lift_enemy", 10.0)
	hit_head.resize(CAPACITY)
	_free.resize(CAPACITY)
	for i in CAPACITY:
		_free[i] = CAPACITY - 1 - i
	_free_n = CAPACITY
	_q.resize(64)
	_hard_cap = int(Data.num("weapons", "globals.projectile_pool.global_hard_cap", 768))
	# 재설계 M1-B: 청 탄 스프라이트(vfx_cheonyeo_bullet)는 쓰지 않는다 — 코드로 그린 자홍 탄(_make_shot_tex).
	# 적 탄 층은 후처리 뒤 위협 층 CanvasLayer(follow_viewport)로: 내 VFX·어둠이 적 탄을 가리지 못한다.
	_eshots = TL.make_layer(self, K.THREAT_SHOT_LAYER, "EnemyShots")
	_eshots.draw.connect(_draw_enemy_shots)
	Events.weapon_added.connect(func(_id: StringName, _s: int) -> void: _vis_cache.clear())
	Events.weapon_evolved.connect(func(_a: StringName, _b: StringName) -> void: _vis_cache.clear())
	Events.weapon_leveled.connect(func(_id: StringName, _l: int) -> void: _vis_cache.clear())   # M2-F: 단계가 바뀌면 배율·잔상도
	_glow = Node2D.new()
	_glow.name = "PlayerShotGlow"
	var gm: CanvasItemMaterial = CanvasItemMaterial.new()
	gm.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_glow.material = gm
	add_child(_glow)
	_glow.draw.connect(_draw_glow)
	_m7_near = Vector4(Data.num("feedback_matrix", "fx_budget.shot_near_r0_px", _m7_near.x),
		Data.num("feedback_matrix", "fx_budget.shot_near_r1_px", _m7_near.y),
		Data.num("feedback_matrix", "fx_budget.shot_near_a", _m7_near.z),
		Data.num("feedback_matrix", "fx_budget.near_tall", _m7_near.w))
	_m7n = Node2D.new()
	_m7n.name = "PlayerShotM7"
	add_child(_m7n)
	_m7n.draw.connect(_draw_m7_layer)


func _alloc() -> int:
	if _free_n <= 0:
		return -1
	_free_n -= 1
	var i: int = _free[_free_n]
	alive_count += 1
	if i >= _hi:
		_hi = i + 1
	hit_head[i] = 0
	for k in HIT_MEM:
		hit_mem[i * HIT_MEM + k] = -1
	return i


func _release(i: int) -> void:
	if (flags[i] & F_ALIVE) == 0:
		return
	if (flags[i] & F_ENEMY) == 0:
		player_alive -= 1
	flags[i] = 0
	_free[_free_n] = i
	_free_n += 1
	alive_count -= 1


func spawn_player(weapon_slot: int, pos: Vector2, vel: Vector2, life_s: float, radius_px: float, damage: float, p_pierce: int, returning: bool = false, tag: int = 0, red: bool = false, track: bool = false) -> int:
	if player_alive >= _hard_cap:
		return -1
	var i: int = _alloc()
	if i < 0:
		return -1
	player_alive += 1
	px[i] = pos.x
	py[i] = pos.y
	ppx[i] = pos.x
	ppy[i] = pos.y
	vx[i] = vel.x
	vy[i] = vel.y
	pdir[i] = _dir4(vel, 0)
	life[i] = life_s * (2.2 if returning else 1.0)
	life0[i] = life_s
	rad[i] = radius_px
	dmg[i] = damage
	born[i] = Game.time_sec()
	pierce[i] = p_pierce
	wslot[i] = weapon_slot
	ptag[i] = tag
	flags[i] = F_ALIVE | (F_RETURN if returning else 0) | (F_RED if red else 0) | (F_TRACK if track else 0)
	return i


func spawn_enemy(pos: Vector2, vel: Vector2, life_s: float, radius_px: float, damage: float, _kind: StringName = &"prj_wonhon_tan") -> int:
	var i: int = _alloc()
	if i < 0:
		return -1
	px[i] = pos.x
	py[i] = pos.y
	ppx[i] = pos.x
	ppy[i] = pos.y
	vx[i] = vel.x
	vy[i] = vel.y
	life[i] = life_s
	life0[i] = life_s
	rad[i] = radius_px
	dmg[i] = damage
	born[i] = Game.time_sec()
	pierce[i] = 1
	wslot[i] = -1
	var ks: String = String(_kind)
	ptag[i] = (ETAG_WONGWI if ks.contains("wongwi") else 0) | (ETAG_BIG if (radius_px >= BIG_R_PX or ks.contains("pox")) else 0)   # 렌더 전용
	flags[i] = F_ALIVE | F_ENEMY
	return i


func clear_all() -> void:
	for i in _hi:
		_release(i)
	_hi = 0


## M4-L dragon(docs/redesign/05 §7.1 조정②): 적 탄(F_ENEMY)만 모두 없앤다 — 흑룡 처치 순간(내 탄은 그대로). 반환 = 지운 수.
func clear_enemy() -> int:
	var n: int = 0
	for i in _hi:
		if (flags[i] & (F_ALIVE | F_ENEMY)) == (F_ALIVE | F_ENEMY):
			_release(i)
			n += 1
	return n


## 해당 무구 슬롯의 플레이어 탄 전부 제거(진화·결합 교체 시).
func clear_slot(weapon_slot: int) -> void:
	for i in _hi:
		if (flags[i] & F_ALIVE) != 0 and (flags[i] & F_ENEMY) == 0 and wslot[i] == weapon_slot:
			_release(i)
	_vis_cache.clear()


## 결합으로 슬롯 번호가 당겨질 때.
func remap_slot(old_slot: int, new_slot: int) -> void:
	for i in _hi:
		if (flags[i] & F_ALIVE) != 0 and (flags[i] & F_ENEMY) == 0 and wslot[i] == old_slot:
			wslot[i] = new_slot
	_vis_cache.clear()


func sim_step(dt: float) -> void:
	var em: EnemyManager = Game.enemies as EnemyManager
	var wm: WeaponManager = Game.weapons as WeaponManager
	var pp: Vector2 = Game.player.global_position if Game.player != null else Vector2.ZERO
	var player_r: float = Data.num("enemies", "global_rules.player_hitbox_u", 0.3) * K.UNIT_PX
	# 칸 0.._hi-1 를 오름차순으로. _hi 는 매 칸 다시 읽는다 — 도중에 _alloc 이 더 높은 칸을 쓰면 예전 for CAPACITY 처럼 같은 틱에 돈다.
	var i: int = -1
	while true:
		i += 1
		if i >= _hi:
			break
		var f: int = flags[i]
		if (f & F_ALIVE) == 0:
			continue
		ppx[i] = px[i]
		ppy[i] = py[i]
		# 부메랑: 사거리 끝에서 감속 후 플레이어로 귀환(귀환 궤적도 타격, 귀환 시 적중 기록 초기화)
		if (f & F_RETURN) != 0:
			var elapsed: float = life0[i] * 2.2 - life[i]
			if (f & F_RETURNING) == 0 and elapsed >= life0[i]:
				_begin_return(i)
				f = flags[i]
			if (f & F_RETURNING) != 0:
				var to: Vector2 = pp - Vector2(px[i], py[i])
				var sp: float = Vector2(vx[i], vy[i]).length()
				var nv: Vector2 = Vector2(vx[i], vy[i]).lerp(to.normalized() * maxf(sp, 200.0), 1.0 - exp(-dt * 8.0))
				vx[i] = nv.x
				vy[i] = nv.y
				if to.length() < 12.0:
					if wm != null:
						wm.on_projectile_end(wslot[i], ptag[i], Vector2(px[i], py[i]), nv, END_RETURNED)
					_release(i)
					continue
		px[i] += vx[i] * dt
		py[i] += vy[i] * dt
		life[i] -= dt
		var dx: float = px[i] - pp.x
		var dy: float = py[i] - pp.y
		if life[i] <= 0.0 or dx * dx + dy * dy > _cull_px * _cull_px:
			if (f & F_ENEMY) == 0 and wm != null:
				wm.on_projectile_end(wslot[i], ptag[i], Vector2(px[i], py[i]), Vector2(vx[i], vy[i]), END_RANGE)
			_release(i)
			continue
		if (f & F_TRACK) != 0 and wm != null:
			wm.on_projectile_step(wslot[i], ptag[i], i, Vector2(px[i], py[i]))
			if (flags[i] & F_ALIVE) == 0:
				continue
		if (f & F_ENEMY) != 0:
			var rr: float = rad[i] + player_r
			if dx * dx + dy * dy <= rr * rr and Game.player != null:
				Game.player.call("take_hit", dmg[i], &"enemy_projectile")
				_release(i)
			continue
		if em == null or wm == null:
			continue
		var n: int = em.query_circle(Vector2(px[i], py[i]), rad[i], _q)
		for k in n:
			var e: int = _q[k]
			if not em.is_alive(e):
				continue
			var h: int = em.handle_of(e)
			if _in_mem(i, h):
				continue
			_remember(i, h)
			var dir: Vector2 = Vector2(vx[i], vy[i]).normalized()
			wm.on_projectile_hit(wslot[i], e, dmg[i], dir, ptag[i], i)
			if (flags[i] & F_ALIVE) == 0:
				break  # 콜백이 탄을 소모시킴
			# 붉은 탄 vs 풀릴 기색 일반 잡귀: 판정만 하고 관통을 쓰지 않고 지나간다(02 5.2, R11)
			var ef: int = em.flags[e]
			if (f & F_RED) != 0 and (ef & EnemyManager.F_PULLIL) != 0 and (ef & EnemyManager.F_ELITE_PLUS) == 0:
				continue
			if pierce[i] > 0:
				pierce[i] -= 1
				if pierce[i] == 0:
					if (f & F_RETURN) != 0 and (f & F_RETURNING) == 0:
						_begin_return(i)  # 신칼: 관통 소진 시 즉시 귀환
						pierce[i] = 1
					else:
						wm.on_projectile_end(wslot[i], ptag[i], Vector2(px[i], py[i]), Vector2(vx[i], vy[i]), END_PIERCE)
						_release(i)
					break
	while _hi > 0 and (flags[_hi - 1] & F_ALIVE) == 0:
		_hi -= 1


func _begin_return(i: int) -> void:
	flags[i] |= F_RETURNING
	for k in HIT_MEM:
		hit_mem[i * HIT_MEM + k] = -1


## 외부(무구)에서 탄 소모.
func kill(i: int) -> void:
	if i >= 0 and i < CAPACITY:
		_release(i)


func _in_mem(i: int, h: int) -> bool:
	var b: int = i * HIT_MEM
	for k in HIT_MEM:
		if hit_mem[b + k] == h:
			return true
	return false


func _remember(i: int, h: int) -> void:
	hit_mem[i * HIT_MEM + hit_head[i]] = h
	hit_head[i] = (hit_head[i] + 1) % HIT_MEM


## 히트스톱·일시정지 프레임: prev = cur 동결(run.gd).
func freeze_prev() -> void:
	for i in _hi:
		if (flags[i] & F_ALIVE) != 0:
			ppx[i] = px[i]
			ppy[i] = py[i]


## 렌더 단계 R5(run.gd). 연출 시계(Game.anim_time) 기준이라 히트스톱에서 시트 프레임도 멈춘다.
func render(alpha: float) -> void:
	_alpha = alpha
	_anim_t = Game.anim_time()
	queue_redraw()
	if _m7n != null:
		_sync_m7_mat()
		_m7n.queue_redraw()
	if _glow != null:
		_glow.queue_redraw()
	if _eshots != null:
		_eshots.queue_redraw()


## 90° 단위 방향(0 E, 1 S, 2 W, 3 N). 경계 ±5° 히스테리시스(곡선 귀환 탄 떨림 방지).
static func _dir4(v: Vector2, cur: int) -> int:
	if v.length_squared() < 0.0001:
		return cur
	var a: float = rad_to_deg(atan2(v.y, v.x))
	var c: float = float(cur) * 90.0
	if absf(wrapf(a - c, -180.0, 180.0)) <= 45.0 + 5.0:
		return cur
	return int(roundf(a / 90.0)) & 3


func _visual(ws: int, tag: int, wm: WeaponManager) -> Dictionary:
	var key: int = ws * 16 + tag
	var v: Variant = _vis_cache.get(key)
	if v != null:
		return v
	var out: Dictionary = {}
	var w: WeaponBase = wm.weapon_at(ws) if wm != null else null
	if w != null:
		out = w.proj_visual(tag).duplicate()
	if not out.has("fx") or StringName(out.get("fx", &"")) == &"":
		out["tex"] = w.projectile_texture() if w != null else SpriteLib.dot(6, K.COL_JEOK_HI)
	else:
		var fxd: Dictionary = VfxLib.get_fx(StringName(out["fx"]))
		if bool(fxd.get("placeholder", false)):
			out["tex"] = w.projectile_texture() if w != null else SpriteLib.dot(6, K.COL_JEOK_HI)  # 시트 없음 → 기본 그림
		else:
			out["fxd"] = fxd
	if out.has("trail"):
		var trd: Dictionary = VfxLib.get_fx(StringName(out["trail"]))
		if not bool(trd.get("placeholder", false)):
			out["trd"] = trd
	# 배율은 정수 1 또는 2만(그 외는 1 + 경고 1회)
	var sc: Variant = out.get("scale", 1)
	var si: int = int(sc) if (sc is int or sc is float) else 1
	if (sc is float and float(sc) != float(si)) or (si != 1 and si != 2):
		if not _scale_warned:
			_scale_warned = true
			push_warning("[ProjectilePool] proj_visual scale %s → 1 (정수 1|2만 허용)" % str(sc))
		si = 1
	out["scale_i"] = si
	out["evo"] = w != null and w.kind != WeaponBase.KIND_WEAPON    # 진화·결합 탄(크게: 잔상 3장)
	# M2-F 시각 단계: 배율 = max(정수 배율, 단계 배율), 그림 한 변이 VIS_MAX_PX 를 넘지 않게(32px 진화 시트 ×2 = 무당을 덮는 덩어리 방지)
	var tier: int = w.vis_tier() if w != null else 0
	var side: float = 16.0
	var fxd0: Variant = out.get("fxd")
	if fxd0 != null and not ((fxd0 as Dictionary)["regions"] as Array).is_empty():
		var r0: Rect2 = ((fxd0 as Dictionary)["regions"] as Array)[0]
		side = maxf(r0.size.x, r0.size.y)
	elif out.get("tex") != null:
		var t1: Texture2D = out.get("tex")
		side = float(maxi(t1.get_width(), t1.get_height()))
	var ts: float = maxf(float(si), WeaponBase.TIER_SCALE[tier])
	ts = minf(ts, maxf(float(si), VIS_MAX_PX / maxf(side, 1.0)))
	out["tscale"] = ts
	out["tier"] = tier
	out["vis_r"] = side * ts * 0.5
	out["ghosts_t"] = maxi(int(out.get("ghosts", 0)), WeaponBase.TIER_GHOSTS[tier]) if int(out.get("ghosts", 0)) > 0 else 0
	out["edge_col"] = w.tier_edge_col() if w != null else COL_GOLD_HI
	var orient0: StringName = StringName(out.get("orient", &"none"))
	var snap: bool = orient0 == &"dir8" or orient0 == &"dir16" or orient0 == &"dir4"
	var t0: Texture2D = out.get("tex")
	if orient0 == &"none" and not out.has("orient") and t0 != null and t0.get_width() != t0.get_height():
		snap = true                               # 길쭉한 단일 그림(화살 등): 90° 스냅
	# M7 재제작 시트(docs/redesign/10 §2·§5): 16 방향 줄(dir_rows)·크기 사다리(ladder_ids) 시트는 판정 크기·방향마다 1배로 따로 그렸다 —
	# 배율(TIER_SCALE)·90° 스냅·회전 없이, 탄마다 속도 각도로 줄을 고르고(VfxLib.regions_for) 판정 반경 rad[i] 로 사다리 칸을 고른다.
	# 몸통 한지 심(core_len)은 시트가 제 몸통·꼬리를 그리니 끈다. 그림 원(vis_r) = 판정 반경(사다리) 또는 proj_visual vis_r_px.
	if fxd0 != null and ((fxd0 as Dictionary).has("dir_rows") or (fxd0 as Dictionary).has("ladder_ids")):
		out["m7"] = true
		out["m7_lad"] = {}                        # 반올림 rad px -> 사다리 칸 fx(첫 그리기 때 채운다)
		out["tscale"] = 1.0
		out["core_len"] = 0
		out["vis_r"] = float(out.get("vis_r_px", 14))
		out["ghosts_t"] = 0                       # 시트가 제 꼬리·물결을 그린다 — 1틱 잔상 복사본은 칼날·호를 두세 겹으로 번지게 했다
		snap = false
	out["snap"] = snap
	_vis_cache[key] = out
	return out


## M7: i 번 탄의 사다리 칸 시트(판정 반경 rad[i] px 에 가장 가까운 칸). 사다리 없으면 바탕 시트.
func _m7_fx(vis: Dictionary, i: int) -> Dictionary:
	var base: Dictionary = vis["fxd"]
	if not base.has("ladder_ids"):
		return base
	var lad: Dictionary = vis["m7_lad"]
	var rk: int = roundi(rad[i])
	var v: Variant = lad.get(rk)
	if v == null:
		var fx: Dictionary = VfxLib.get_fx(VfxLib.variant(StringName(vis["fx"]), rad[i]))
		v = base if bool(fx.get("placeholder", true)) else fx
		lad[rk] = v
	return v


func _draw() -> void:
	var wm: WeaponManager = Game.weapons as WeaponManager
	var al: float = _alpha
	# 잔상(design/19 §5.1): 내 탄 60개 이하일 때 2장 — 군중이면 1장(후반 무리 속에서도 내 탄 궤적이 남게, 검토 11-26). 몸통 한지 심은 늘.
	var ghosts_ok: bool = player_alive <= 120
	# M2-F: 잔상 수는 단계(2→6장). 내 탄 60개 넘으면 2장, 120 넘으면 끈다(무리 속 가독성·묶음 수)
	var ghost_cap: int = 6 if player_alive <= 60 else 2
	_glow_pos.resize(0)
	_m7_q.clear()
	_glow_sz.resize(0)
	_glow_a.resize(0)
	var fxa: float = WeaponBase.fx_alpha()   # 설정 '내 무기 효과' — 잔상(궤적)에만 곱한다
	var big: bool = WeaponBase.fx_big()       # 크게(2회차): 진화·결합 탄은 잔상 3장(60개 넘으면 위 ghosts_ok 가 끈다 — 그대로)
	# 재설계 M4 반복 2 B(성능, 렌더 전용): 화면 밖 내 탄은 건너뛴다(그림 최대 VIS_MAX_PX + 잔상 6장·들림 여유). 살아 있는 칸 상한(_hi)에서 끊는다.
	var view: Rect2 = _view_rect(VIS_MAX_PX + 64.0)
	var left: int = player_alive
	for i in _hi:
		if left <= 0:
			break
		var f: int = flags[i]
		if (f & F_ALIVE) == 0:
			continue
		if (f & F_ENEMY) != 0:
			continue                              # 적 탄은 EnemyShots(z8)에서
		left -= 1
		var p: Vector2 = K.rndv(Vector2(lerpf(ppx[i], px[i], al), lerpf(ppy[i], py[i], al)))
		if not view.has_point(p):
			continue
		var vis: Dictionary = _visual(wslot[i], ptag[i], wm)
		var lift: float = float(vis.get("lift_px", _lift_player))
		var pp: Vector2 = p - Vector2(0, lift)
		var age: float = maxf(0.0, _anim_t - born[i])
		var scl: float = float(vis.get("tscale", float(int(vis["scale_i"]))))
		var tint: Color = vis.get("tint", Color.WHITE)
		var tier: int = int(vis.get("tier", 0))
		var ang: float = 0.0
		var m7: bool = bool(vis.get("m7", false))
		var m7fx: Dictionary = {}
		var m7rows: Array = []
		var m7f: int = -1
		if m7:
			# M7: 1배·회전 없음 — 방향 줄 = 속도 각도(16방향), 프레임 = 나이 × fps(+ desync 면 탄마다 어긋나게)
			m7fx = _m7_fx(vis, i)
			m7rows = VfxLib.regions_for(m7fx, atan2(vy[i], vx[i]))
			if not m7rows.is_empty():
				var nf: int = m7rows.size()
				m7f = int(age * float(m7fx["fps"])) + (i * 3 if bool(vis.get("desync", false)) else 0)
				m7f = m7f % nf if bool(m7fx["loop"]) else mini(m7f, nf - 1)
		elif bool(vis["snap"]):
			var d4: int = _dir4(Vector2(vx[i], vy[i]), pdir[i])
			pdir[i] = d4
			ang = float(d4) * (PI * 0.5)           # 90° 단위만(픽셀 정확). dir8/dir16 시트가 생기면 프레임 선택으로 교체
		var trd: Variant = vis.get("trd")
		if trd != null:
			_draw_sheet(trd, pp, ang, scl, age, tint, true)
		var fxd: Variant = vis.get("fxd")
		var gn: int = mini(int(vis.get("ghosts_t", vis.get("ghosts", 0))), ghost_cap) if ghosts_ok else 0
		if big and gn > 0 and bool(vis.get("evo", false)):
			gn = maxi(gn, 3)
		var vdir: Vector2 = Vector2(vx[i], vy[i])
		if gn > 0 and vdir.length_squared() > 1.0:
			# 잔상: 직전 자리(속도 1틱분, 최소 3px)마다 같은 그림. 단계가 높을수록 길게(2→6장), 앞쪽 잔상은 금 밝음(붉은)/한지(흰) →
			# 뒤로 갈수록 무구 색으로 옅어진다(04 §6 '흰 심 → 금/적 → 사라짐').
			var stp: Vector2 = vdir.normalized() * maxf(3.0, vdir.length() / float(K.TICK_HZ))
			var gc: Color = vis.get("ghost_col", K.COL_JEOK_HI)
			var gc_hi: Color = vis.get("edge_col", COL_GOLD_HI)
			for g in range(gn, 0, -1):
				var gpos: Vector2 = K.rndv(pp - stp * float(g))
				var gu: float = float(g - 1) / float(maxi(1, gn))
				var gcol: Color = Color(gc_hi if (tier >= 2 and g <= 2) else gc, (0.6 - 0.5 * gu) / (1.0 if tier > 0 else float(g)) * fxa)
				if m7:
					_m7_push(m7fx, m7rows, m7f, gpos, gcol)
				elif fxd != null:
					_draw_sheet(fxd, gpos, ang, scl, age, gcol, false, _phase_frame(i, f, vis, fxd))
				else:
					var tex0: Texture2D = vis.get("tex")
					if tex0 != null:
						draw_set_transform(gpos, ang, Vector2(scl, scl))
						draw_texture(tex0, -K.rndv(tex0.get_size() * 0.5), gcol)
		if m7:
			_m7_push(m7fx, m7rows, m7f, pp, tint)
		elif fxd != null:
			_draw_sheet(fxd, pp, ang, scl, age, tint, false, _phase_frame(i, f, vis, fxd))
		else:
			var tex: Texture2D = vis.get("tex")
			if tex != null:
				draw_set_transform(pp, ang, Vector2(scl, scl))
				draw_texture(tex, -K.rndv(tex.get_size() * 0.5), tint)
		if tier >= 2 and not m7:                  # M7 시트는 제 밝은 날·별이 있다 — 가산 빛 원은 1배 픽셀을 뭉갠다
			_glow_pos.append(pp)
			_glow_sz.append(TIER_GLOW_PX[tier])
			_glow_a.append(TIER_GLOW_A[tier] * fxa)
		var cl: int = int(roundf(float(vis.get("core_len", 0)) * (1.0 + 0.5 * float(tier) / 4.0)))
		if cl > 0 and vdir.length_squared() > 1.0:
			# 몸통 한지 심(진행 방향 1px 선): 어두운 붉은 탄도 L ≥0.5 로 읽힌다 — 모았다가 루프 뒤 한 번에(탄마다 draw_line 1개였다)
			var hd: Vector2 = vdir.normalized() * (float(cl) * 0.5)
			_core_pts.append(K.rndv(pp - hd))
			_core_pts.append(K.rndv(pp + hd))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if not _core_pts.is_empty():
		draw_multiline(_core_pts, K.COL_HANJI, -1.0)
		_core_pts.resize(0)


## M2-F 가산 빛 원(단계 2+): 가운데 흰 심 → 가장자리 금 밝음. 같은 텍스처라 한 묶음.
func _draw_glow() -> void:
	var n: int = _glow_pos.size()
	if n == 0:
		return
	for k in n:
		var sz: int = int(_glow_sz[k])
		var tx: Texture2D = _glow_tex.get(sz)
		if tx == null:
			tx = _make_glow_tex(sz)
			_glow_tex[sz] = tx
		_glow.draw_texture(tx, K.rndv(_glow_pos[k] - Vector2(sz, sz) * 0.5), Color(1, 1, 1, _glow_a[k]))


## sz×sz 빛 원: 반지름 비율 d 로 흰 심(#fffaf0) → 금 밝음(#ffe9a8) → 0. 4단 계단(픽셀 아트 — 부드러운 그라데이션 금지).
static func _make_glow_tex(sz: int) -> Texture2D:
	var img: Image = Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var h: float = float(sz) * 0.5
	for y in sz:
		for x in sz:
			var d: float = Vector2(float(x) + 0.5 - h, float(y) + 0.5 - h).length() / h
			var c: Color = Color(0, 0, 0, 0)
			if d < 0.3:
				c = Color(1.0, 0.98, 0.94, 1.0)
			elif d < 0.55:
				c = Color(1.0, 0.913, 0.659, 0.75)
			elif d < 0.8:
				c = Color(1.0, 0.913, 0.659, 0.4)
			elif d < 1.0:
				c = Color(1.0, 0.85, 0.5, 0.15)
			img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)


## 화면 덮음 측정(vis_probe, M2-F): 화면 안 내 탄마다 그림 원(vis_r) + 잔상 띠(잔상 수 × 1틱 이동, 폭 = 그림 지름).
## out_c (x, y, r) · out_s (ax, ay, bx, by, w) 에 붙인다(TierFx.measure 의 추가 모양). 렌더 전용 읽기.
func footprint(view: Rect2, out_c: PackedVector3Array, out_s: PackedFloat32Array) -> void:
	var wm: WeaponManager = Game.weapons as WeaponManager
	for i in _hi:
		var f: int = flags[i]
		if (f & F_ALIVE) == 0 or (f & F_ENEMY) != 0:
			continue
		var p: Vector2 = Vector2(px[i], py[i])
		if not view.grow(24.0).has_point(p):
			continue
		var vis: Dictionary = _visual(wslot[i], ptag[i], wm)
		var vr: float = maxf(float(vis.get("vis_r", 8.0)), rad[i] * (1.0 if vis.has("m7_lad") and (vis["fxd"] as Dictionary).has("ladder_ids") else 0.5))
		out_c.append(Vector3(p.x, p.y, vr))
		var gn: int = mini(int(vis.get("ghosts_t", 0)), 6 if player_alive <= 60 else 2) if player_alive <= 120 else 0
		var vv: Vector2 = Vector2(vx[i], vy[i])
		if gn > 0 and vv.length_squared() > 1.0:
			var stp: float = maxf(3.0, vv.length() / float(K.TICK_HZ))
			var q: Vector2 = p - vv.normalized() * stp * float(gn)
			out_s.append_array(PackedFloat32Array([q.x, q.y, p.x, p.y, vr * 1.4]))


## 적 탄 층(위협 층 EnemyShots)의 draw 신호(재설계 M1-B). 꼬리 선 1번(draw_multiline_colors) → 크기 등급별 자홍 탄 그림.
## 같은 그림끼리 이어 그려 묶음(draw call)은 등급 수(≤3)만큼. 화면 밖 탄은 건너뛴다.
func _draw_enemy_shots() -> void:
	var left: int = alive_count - player_alive
	if left <= 0:
		return
	var v: Variant = Juice.get(&"bullet_emphasis")
	var emph: int = 1 if ((v is int or v is float) and int(v) >= 2) else 0
	var al: float = _alpha
	var fr: int = int(_anim_t * 6.0) & 1                       # 2프레임 숨쉬기(모든 탄 같은 프레임 → 묶음 유지)
	var view: Rect2 = _view_rect(24.0)
	_es_pos.clear()
	_es_cls.clear()
	_es_tail.clear()
	_es_tail_col.clear()
	var tail_col: Color = Color(K.THREAT_MID, 0.9)
	var tail_col2: Color = Color(K.THREAT_DARK, 0.7)
	for i in _hi:
		var f: int = flags[i]
		if (f & F_ALIVE) == 0 or (f & F_ENEMY) == 0:
			continue
		left -= 1
		var gp: Vector2 = Vector2(lerpf(ppx[i], px[i], al), lerpf(ppy[i], py[i], al))
		if view.has_point(gp):
			var c: Vector2 = K.rndv(gp) - Vector2(0, _lift_enemy)
			var t: int = ptag[i]
			var cls: int = 2 if (t & ETAG_BIG) != 0 else (1 if (t & ETAG_WONGWI) != 0 else 0)
			_es_pos.append(c)
			_es_cls.append(cls)
			var vv: Vector2 = Vector2(vx[i], vy[i])
			if vv.length_squared() > 4.0:
				# 꼬리: 몸 뒤 6px(THREAT_MID) + 그 뒤 3px(THREAT_DARK) — 진행 방향을 읽게
				var u: Vector2 = vv.normalized()
				var r0: float = SHOT_R[cls] + float(emph) - 1.5
				var a: Vector2 = c - u * r0
				var b: Vector2 = c - u * (r0 + 6.0)
				var b2: Vector2 = c - u * (r0 + 9.0)
				_es_tail.append(TL.pc(a))
				_es_tail.append(TL.pc(b))
				_es_tail_col.append(tail_col)
				_es_tail.append(TL.pc(b))
				_es_tail.append(TL.pc(b2))
				_es_tail_col.append(tail_col2)
		if left <= 0:
			break
	if not _es_tail.is_empty():
		_eshots.draw_multiline_colors(_es_tail, _es_tail_col, -1.0)
	var n: int = _es_pos.size()
	for cls2 in 3:
		var tex: ImageTexture = null
		for k in n:
			if _es_cls[k] != cls2:
				continue
			if tex == null:
				tex = _make_shot_tex(cls2, fr, emph)
			var hw: float = floorf(float(tex.get_width()) * 0.5)
			_eshots.draw_texture(tex, _es_pos[k] - Vector2(hw, hw))


## 이번 프레임 화면(월드 좌표) + 여유. 카메라가 없으면 무한.
func _view_rect(margin: float) -> Rect2:
	var cam: Camera2D = Game.camera
	if cam == null or not is_instance_valid(cam):
		return Rect2(Vector2(-1.0e7, -1.0e7), Vector2(2.0e7, 2.0e7))
	var half: Vector2 = get_viewport_rect().size * 0.5 / cam.zoom + Vector2(margin, margin)
	return Rect2(cam.get_screen_center_position() - half + Vector2(0, _lift_enemy), half * 2.0)


## 자홍 탄 그림(픽셀 정확, 한 번 만들어 둠, 새 PNG 아님): THREAT_CORE 심 → THREAT_HI 띠 → THREAT 링 → THREAT_DARK 1px 외곽.
## cls 0 작은 / 1 원귀 / 2 큰, frame 0·1(1 은 심이 조금 작음 = 숨쉬기), emph 1 = 반지름 +1.
func _make_shot_tex(cls: int, frame: int, emph: int) -> ImageTexture:
	var key: int = ((cls * 2 + frame) * 2) + emph
	var t: Variant = _shot_tex.get(key)
	if t != null:
		return t
	var r_out: float = SHOT_R[cls] + float(emph)
	var r_dark: float = r_out - 1.0
	var r_core: float = SHOT_CORE_R[cls] + 0.5 * float(emph) - (0.7 if frame == 1 else 0.0)
	var r_hi: float = r_core + SHOT_HI_W[cls] + (0.5 if frame == 1 else 0.0)
	var sz: int = int(ceilf(r_out)) * 2 + 1
	var h: float = float(sz / 2)
	var img: Image = Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in sz:
		for x in sz:
			var d: float = Vector2(float(x) - h, float(y) - h).length()
			if d < r_core:
				img.set_pixel(x, y, K.THREAT_CORE)
			elif d < r_hi:
				img.set_pixel(x, y, K.THREAT_HI)
			elif d < r_dark:
				img.set_pixel(x, y, K.THREAT)
			elif d < r_out:
				img.set_pixel(x, y, K.THREAT_DARK)
	var tex: ImageTexture = ImageTexture.create_from_image(img)
	_shot_tex[key] = tex
	return tex


## (재설계 M1-B 전) 청 탄 스프라이트 + 청 링 그리기 — 쓰지 않음. 되돌릴 때만 _draw_enemy_shots 대신 연결.
func _draw_enemy_shots_legacy() -> void:
	var left: int = alive_count - player_alive
	if left <= 0:
		return
	if _enemy_fx.is_empty():
		_enemy_fx = VfxLib.get_fx(&"vfx_cheonyeo_bullet")
	var e_regions: Array = _enemy_fx.get("regions", [])
	var tex: Texture2D = _enemy_fx.get("texture") as Texture2D
	var v: Variant = Juice.get(&"bullet_emphasis")
	var mode: int = clampi(int(v), 0, 2) if (v is int or v is float) else 1
	var al: float = _alpha
	var er: Rect2 = Rect2()
	var piv: Vector2 = Vector2.ZERO
	if not e_regions.is_empty():
		er = e_regions[int(_anim_t * 8.0) % e_regions.size()]
		piv = K.rndv(er.size * 0.5)
	# 위치를 먼저 모은 뒤 층별로 그린다(링 전부 → 먹 테 전부 → 탄 전부): 같은 텍스처끼리 이어 그려 묶음(draw call)이 늘지 않게.
	var cs: PackedVector2Array = PackedVector2Array()
	var wons: PackedByteArray = PackedByteArray()
	for i in CAPACITY:
		var f: int = flags[i]
		if (f & F_ALIVE) == 0 or (f & F_ENEMY) == 0:
			continue
		left -= 1
		if left < 0:
			break
		cs.append(K.rndv(Vector2(lerpf(ppx[i], px[i], al), lerpf(ppy[i], py[i], al))) - Vector2(0, _lift_enemy))
		wons.append(1 if ptag[i] == ETAG_WONGWI else 0)
	var n: int = cs.size()
	for k in n:
		if mode > 0 or wons[k] == 1:
			var rt: ImageTexture = _ring(maxi(mode, 1), wons[k] == 1)
			_eshots.draw_texture(rt, cs[k] - Vector2(rt.get_width() / 2, rt.get_height() / 2))
	if tex == null or e_regions.is_empty():
		for k2 in n:
			_eshots.draw_rect(Rect2(cs[k2] - Vector2(2, 2), Vector2(4, 4)), COL_INK)
			_eshots.draw_rect(Rect2(cs[k2] - Vector2(1, 1), Vector2(2, 2)), COL_RING2)
		return
	for k3 in n:
		var r0: Rect2 = Rect2(cs[k3] - piv, er.size)
		for d: Vector2 in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
			_eshots.draw_texture_rect_region(tex, Rect2(r0.position + d, r0.size), er, COL_INK)
	for k4 in n:
		_eshots.draw_texture_rect_region(tex, Rect2(cs[k4] - piv, er.size), er)


## 링 그림(픽셀 정확, 한 번 만들어 둠). mode 1: 반지름 5 청 1px + 바깥 먹 1px / mode 2: 반지름 5~6 밝은 청 2px + 먹 1px.
func _ring(mode: int, won: bool) -> ImageTexture:
	var key: int = mode * 2 + (1 if won else 0)
	var t: Variant = _ring_tex.get(key)
	if t != null:
		return t
	var r_in: float = 4.5
	var r_mid: float = 5.5 if mode == 1 else 6.5
	var r_out: float = r_mid + 1.0
	var col: Color = COL_JK_DK if won else (COL_RING1 if mode == 1 else COL_RING2)
	var sz: int = int(ceilf(r_out)) * 2 + 1
	var h: float = float(sz / 2)
	var img: Image = Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in sz:
		for x in sz:
			var d: float = Vector2(float(x) - h, float(y) - h).length()
			if d >= r_in and d < r_mid:
				img.set_pixel(x, y, col)
			elif d >= r_mid and d < r_out:
				img.set_pixel(x, y, COL_INK)
	var tex: ImageTexture = ImageTexture.create_from_image(img)
	_ring_tex[key] = tex
	return tex


## 구간별 orient(proj_visual: orient_out / orient_apex / orient_ret, apex_frac). 8프레임 사전 렌더 시트에서
## dir8 = 진행 방향 프레임(frame k = k×45° 시계, 동쪽 0 — 칼끝이 진행 방향, 술이 뒤로 끌림), spin = -1(시간 프레임).
## 귀환 탄(F_RETURN): 나감(경과 < life0×apex_frac) → orient_out, 정점 구간 → orient_apex, 귀환 중 → orient_ret.
func _phase_frame(i: int, f: int, vis: Dictionary, fxd: Dictionary) -> int:
	if not vis.has("orient_out"):
		return -1
	var o: StringName = StringName(vis.get("orient_out", &"spin"))
	if (f & F_RETURN) != 0:
		if (f & F_RETURNING) != 0:
			o = StringName(vis.get("orient_ret", vis.get("orient", &"spin")))
		else:
			var elapsed: float = life0[i] * 2.2 - life[i]
			if elapsed >= life0[i] * float(vis.get("apex_frac", 0.7)):
				o = StringName(vis.get("orient_apex", vis.get("orient", &"spin")))
	if o != &"dir8":
		return -1
	var n: int = (fxd["regions"] as Array).size()
	if n != 8:
		return -1
	var a: float = atan2(vy[i], vx[i])
	return int(roundf(a / (PI / 4.0))) & 7


## 꼬리(trail)는 피벗을 탄 뒤쪽에 맞춰 반대 방향(180° = 픽셀 정확)으로 그린다. spin 시트는 회전 없이 프레임만 넘긴다.
func _draw_sheet(fx: Dictionary, p: Vector2, ang: float, scl: float, age: float, tint: Color, trail: bool, force_frame: int = -1) -> void:
	var regions: Array = fx["regions"]
	if regions.is_empty():
		return
	var n: int = regions.size()
	var fi: int = int(age * float(fx["fps"]))
	fi = fi % n if bool(fx["loop"]) else mini(fi, n - 1)
	if force_frame >= 0 and force_frame < n:
		fi = force_frame
	var r: Rect2 = regions[fi]
	var piv: Vector2 = K.rndv(fx["pivot"])
	draw_set_transform(p, ang + (PI if trail else 0.0), Vector2(scl, scl))
	draw_texture_rect_region(fx["texture"], Rect2(-piv, r.size), r, tint)


## M7 시트 한 프레임을 PlayerShotM7 층 묶음에 넣는다(그리기는 _draw_m7_layer). rows = 방향 줄(regions_for), fi = 프레임.
func _m7_push(fx: Dictionary, rows: Array, fi: int, p: Vector2, tint: Color) -> void:
	if rows.is_empty() or fi < 0:
		return
	_m7_q.append(fx["texture"])
	_m7_q.append(rows[fi])
	_m7_q.append(K.rndv(p) - K.rndv(fx["pivot"]))
	_m7_q.append(tint)


## PlayerShotM7 층: M7 시트 프레임을 1배로(회전·배율 없음, 피벗 = 판정 중심 정수 좌표). 부모 _draw 가 먼저 묶음을 채운다.
func _draw_m7_layer() -> void:
	var n: int = _m7_q.size()
	var k: int = 0
	while k + 3 < n:
		var r: Rect2 = _m7_q[k + 1]
		_m7n.draw_texture_rect_region(_m7_q[k], Rect2(_m7_q[k + 2], r.size), r, _m7_q[k + 3])
		k += 4


## 거름 재질 사본(fx_budget 이 부모에 단 ShaderMaterial 의 무당 위치·위협 모양을 베끼고 near_f 만 몸 상자 둘레로).
## 부모에 거름 재질이 없으면(시험 장면 등) 사본도 없다 — 흐림 없이 그린다.
func _sync_m7_mat() -> void:
	var pm: ShaderMaterial = material as ShaderMaterial
	if pm == null or pm.shader == null:
		if _m7n.material != null:
			_m7n.material = null
		return
	if _m7_mat == null or _m7_mat.shader != pm.shader:
		_m7_mat = ShaderMaterial.new()
		_m7_mat.shader = pm.shader
		_m7_mat.set_shader_parameter(&"near_f", _m7_near)
	if _m7n.material != _m7_mat:
		_m7n.material = _m7_mat
	for nm: StringName in M7_SYNC:
		_m7_mat.set_shader_parameter(nm, pm.get_shader_parameter(nm))
