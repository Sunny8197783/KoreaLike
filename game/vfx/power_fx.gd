extends Node2D
## PowerFx — 무당 힘 아우라 + 레벨업·진화 사건 연출(재설계 M2-F, docs/redesign/06 M2 · 04 §6). 소유: 성장(F). 렌더 전용.
## WeaponManager 가 자식으로 만든다(Game.weapons.power_fx). 시뮬(밀어내기·슬로모션)은 부르는 쪽(run.gd·WeaponManager)이 하고
## 여기는 그림·소리만 — 시뮬 상태를 바꾸지 않고 난수를 쓰지 않는다.
##
## ① 힘 아우라(z −1, 몹·픽업 아래): 무당 발밑 얇은 금 타원(rx 19, ry 8, 점선) + 그 위를 도는 반짝 N개(N = 무구 수),
##    밝기 = 무구 평균 시각 단계(0..4). 무당 발밑 금 고리(player.gd FootMark)보다 한 겹 바깥 — 적·위협을 덮지 않는다.
## ② 레벨업 사건(level_burst): 금빛 충격파 고리(2~3px 금 + 1px 흰 심)가 실시간 0.35초에 r 까지 퍼지고 0.15초 사라짐,
##    앞머리 빛살 16가닥, 가운데 금빛 번쩍(α ≤ 0.22, 0.1초), 화음 'sfx_levelup_burst'(있으면 SfxRouter 가 sfx_plr_levelup_ready 를 생략, 없으면 그 스웰만),
##    무당 금 테 맥동(테 2px 금 밝음, 0.45초) — 몰아받은 점지(n ≥ 2)는 고리 두 겹 + 더 굵게.
## ③ 진화 사건(evolve_burst): 흰 금 고리 두 겹(0.6초) + 빛살 24가닥 + 반짝 흩뿌림 + 'sfx_evolve_burst' + 흰 금 테 맥동 0.7초.
##    화면 섬광(α 0.28)은 WeaponManager._evolve_burst 가 Juice.flash 로(초당 상한·α 상한 그쪽 규칙).
## 사건 고리는 월드 z 5(내 공격 층) — 위협 층(CanvasLayer 7·9) 아래라 적 탄·예고를 가리지 않는다. 시간은 실시간(슬로모션 중에도 제 속도).

const COL_GOLD: Color = Color(245.0 / 255.0, 214.0 / 255.0, 107.0 / 255.0)    # 금 #f5d66b (PLAYER_RIM)
const COL_GOLD_HI: Color = Color(1.0, 233.0 / 255.0, 168.0 / 255.0)       # 금 밝음 #ffe9a8
const COL_CORE: Color = Color(1.0, 250.0 / 255.0, 240.0 / 255.0)          # 흰 심 #fffaf0
const COL_INK: Color = Color(0.0706, 0.0549, 0.0941)                      # 먹 #120e18
const AURA_RX: float = 19.0
const AURA_RY: float = 8.0

var _burst: Node2D = null
var _rim_layer: CanvasLayer = null
var _rim: Sprite2D = null
var _rim_mat: ShaderMaterial = null
var _rim_t: float = -1.0
var _rim_len: float = 0.45
var _rim_col: Color = COL_GOLD_HI

# 사건(동시에 최대 4개)
const EV_CAP: int = 4
var ev_t: PackedFloat32Array = PackedFloat32Array()      # 경과 실시간(초), < 0 비어 있음
var ev_len: PackedFloat32Array = PackedFloat32Array()
var ev_r: PackedFloat32Array = PackedFloat32Array()
var ev_kind: PackedInt32Array = PackedInt32Array()       # 0 레벨업 · 1 레벨업 몰아받기 · 2 진화
var ev_pos: PackedVector2Array = PackedVector2Array()
var stat_level: int = 0
var stat_evolve: int = 0
# 아우라 단계 캐시(무구가 바뀔 때만 다시 잰다)
var _aura_n: int = 0
var _aura_tier: float = 0.0
var _aura_dirty: bool = true
var _pts: PackedVector2Array = PackedVector2Array()


func _ready() -> void:
	z_as_relative = false
	z_index = -1
	ev_t.resize(EV_CAP)
	ev_t.fill(-1.0)
	ev_len.resize(EV_CAP)
	ev_r.resize(EV_CAP)
	ev_kind.resize(EV_CAP)
	ev_pos.resize(EV_CAP)
	_burst = Node2D.new()
	_burst.name = "PowerBurst"
	_burst.z_as_relative = false
	_burst.z_index = 5
	add_child(_burst)
	_burst.draw.connect(_draw_burst)
	_rim_layer = CanvasLayer.new()
	_rim_layer.name = "PowerRimPulse"
	_rim_layer.layer = K.PLAYER_ECHO_LAYER
	_rim_layer.follow_viewport_enabled = true
	add_child(_rim_layer)
	_rim = Sprite2D.new()
	_rim.visible = false
	_rim.centered = false
	_rim.region_enabled = true
	_rim_layer.add_child(_rim)
	Events.weapon_added.connect(func(_i: StringName, _s: int) -> void: _aura_dirty = true)
	Events.weapon_leveled.connect(func(_i: StringName, _l: int) -> void: _aura_dirty = true)
	Events.weapon_evolved.connect(func(_a: StringName, _b: StringName) -> void: _aura_dirty = true)


# ─── 사건 ────────────────────────────────────────────────────────────

func level_burst(pos: Vector2, r_px: float, n: int) -> void:
	var big: bool = n >= 2
	_add_event(1 if big else 0, pos, r_px, 0.55 if big else 0.5)
	_rim_pulse(0.55 if big else 0.45, COL_GOLD_HI)
	# 통합: sfx_levelup_burst 가 있으면 SfxRouter 는 level_up 때 sfx_plr_levelup_ready 를 생략한다(겹침 없음). 없으면 그쪽 스웰만.
	_play_first([&"sfx_levelup_burst"], -1.0 if big else -3.0)
	Juice.light_pulse(pos, r_px * 0.6, 0.9, 2, 0.5)
	stat_level += 1


func evolve_burst(pos: Vector2, r_px: float, _weapon_id: StringName) -> void:
	_add_event(2, pos, r_px, 0.8)
	_rim_pulse(0.7, COL_CORE)
	_play_first([&"sfx_evolve_burst"], 0.0)
	Juice.light_pulse(pos, r_px * 0.7, 1.0, 2, 0.8)
	_aura_dirty = true
	stat_evolve += 1


func _add_event(kind: int, pos: Vector2, r_px: float, len_s: float) -> void:
	var best: int = 0
	for k in EV_CAP:
		if ev_t[k] < 0.0:
			best = k
			break
		if ev_t[k] > ev_t[best]:
			best = k
	ev_t[best] = 0.0
	ev_len[best] = len_s
	ev_r[best] = r_px
	ev_kind[best] = kind
	ev_pos[best] = pos


## 있는 첫 소리를 울린다(패키지 H 의 새 소리가 아직 없으면 대체 소리).
func _play_first(ids: Array, vol: float) -> void:
	for id: StringName in ids:
		if Audio.def_of(id) >= 0:
			Audio.play_sfx(id, &"SFX", vol)
			return


## 무당 금 테 맥동: player.rim(금 테 스프라이트)과 같은 셀·셰이더를 테 2px·금 밝음으로 한 장 더(같은 층 8). 렌더 전용.
func _rim_pulse(len_s: float, col: Color) -> void:
	var p: Player = Game.player as Player
	if p == null or p.rim == null or not (p.rim.material is ShaderMaterial):
		return
	_rim_mat = (p.rim.material as ShaderMaterial).duplicate() as ShaderMaterial
	_rim_mat.set_shader_parameter("rim_mode", 1)
	_rim_mat.set_shader_parameter("rim_w", 2)
	_rim_mat.set_shader_parameter("col_rim", col)
	_rim_mat.set_shader_parameter("col_ink", COL_GOLD)
	_rim.material = _rim_mat
	_rim_t = 0.0
	_rim_len = len_s
	_rim_col = col


const RIM_PARAMS: Array[StringName] = [&"cell_origin", &"cell_size", &"pivot", &"hinge_y", &"sq_dy", &"sq_dx", &"shear", &"shear_max"]


func _sync_rim_pulse() -> void:
	var p: Player = Game.player as Player
	if _rim_t < 0.0 or p == null or p.rim == null or p.dead:
		_rim.visible = false
		return
	var src: Sprite2D = p.rim
	_rim.texture = src.texture
	_rim.region_rect = src.region_rect
	_rim.offset = src.offset
	_rim.flip_h = src.flip_h
	_rim.position = src.position
	var sm: ShaderMaterial = src.material as ShaderMaterial
	if sm != null:
		for k: StringName in RIM_PARAMS:
			_rim_mat.set_shader_parameter(k, sm.get_shader_parameter(k))
	var u: float = clampf(_rim_t / _rim_len, 0.0, 1.0)
	# 앞 30% 는 또렷이, 뒤로 갈수록 사라짐(2프레임 깜빡임 없이 매끄럽게)
	_rim.self_modulate = Color(1, 1, 1, 1.0 if u < 0.3 else 1.0 - (u - 0.3) / 0.7)
	_rim.visible = true


func _process(delta: float) -> void:
	for k in EV_CAP:
		if ev_t[k] >= 0.0:
			ev_t[k] += delta
			if ev_t[k] > ev_len[k]:
				ev_t[k] = -1.0
	if _rim_t >= 0.0:
		_rim_t += delta
		if _rim_t > _rim_len:
			_rim_t = -1.0
	_sync_rim_pulse()
	queue_redraw()
	_burst.queue_redraw()


# ─── ① 힘 아우라 ──────────────────────────────────────────────────────

func _refresh_aura() -> void:
	_aura_dirty = false
	var wm: WeaponManager = Game.weapons as WeaponManager
	_aura_n = 0
	_aura_tier = 0.0
	if wm == null:
		return
	var sum: int = 0
	for i in wm.slot_count():
		var w: WeaponBase = wm.weapon_at(i)
		if w == null:
			continue
		_aura_n += 1
		sum += w.vis_tier()
	_aura_tier = float(sum) / float(maxi(1, _aura_n))


func _draw() -> void:
	var p: Player = Game.player as Player
	if p == null or p.dead or not p.is_visible_in_tree():
		return
	if _aura_dirty:
		_refresh_aura()
	var c: Vector2 = K.rndv(p.render_pos) + Vector2(0, 1)
	var at: float = Game.anim_time()
	if Game.sinmyeong_oreum:
		_draw_oreum(c, at)
	if _aura_n <= 0:
		return
	var lv: float = clampf(_aura_tier / 4.0, 0.0, 1.0)      # 0..1 밝기
	# 점선 금 타원(24 조각 중 짝수만) — α 0.22 → 0.5
	var seg: int = 28
	_pts.resize(0)
	for k in seg:
		if k % 2 == 1:
			continue
		var a0: float = TAU * float(k) / float(seg) + at * 0.35
		var a1: float = a0 + TAU / float(seg)
		_pts.append(K.rndv(c + Vector2(cos(a0) * AURA_RX, sin(a0) * AURA_RY)))
		_pts.append(K.rndv(c + Vector2(cos(a1) * AURA_RX, sin(a1) * AURA_RY)))
	draw_multiline(_pts, Color(COL_GOLD, 0.22 + 0.28 * lv), 1.0)
	# 도는 반짝: 무구 수만큼, 꼬리 2점. 단계가 높으면 금 밝음 + 흰 심.
	var gcol: Color = COL_GOLD.lerp(COL_GOLD_HI, lv)
	var ga: float = 0.45 + 0.55 * lv
	var spd: float = 1.1 + 0.5 * lv
	for k2 in _aura_n:
		var a: float = at * spd + TAU * float(k2) / float(_aura_n)
		var q: Vector2 = K.rndv(c + Vector2(cos(a) * AURA_RX, sin(a) * AURA_RY))
		if sin(a) < -0.2:
			continue                       # 타원 뒤쪽(몸 뒤)은 몸에 가려지는 쪽 — 그리지 않는다
		for tl in 2:
			var at2: float = a - 0.16 * float(tl + 1)
			var q2: Vector2 = K.rndv(c + Vector2(cos(at2) * AURA_RX, sin(at2) * AURA_RY))
			draw_rect(Rect2(q2, Vector2(1, 1)), Color(gcol, ga * (0.55 - 0.2 * float(tl))))
		draw_rect(Rect2(q - Vector2(1, 0), Vector2(3, 1)), Color(gcol, ga))
		draw_rect(Rect2(q - Vector2(0, 1), Vector2(1, 3)), Color(gcol, ga))
		if lv >= 0.5:
			draw_rect(Rect2(q, Vector2(1, 1)), Color(COL_CORE, ga))


## 신명 오름(M5 반복 2 V): 예전엔 몸을 통째로 두르는 노란 불길 시트가 60초 내내 무당을 덮어 금 테·홍철릭이 사라졌다(9:30·흑룡 P2 캡처).
## 이제 시작 순간만 시트(몸 뒤)로 번쩍하고, 이어지는 동안은 발밑 타원을 따라 낮은 불꽃 혀 OR_N 개만 — 허리 위는 비운다.
const OR_N: int = 11
const COL_FIRE: Color = Color(1.0, 138.0 / 255.0, 58.0 / 255.0)           # 장식 불 #ff8a3a(04 §2)
var _or_pts: PackedVector2Array = PackedVector2Array()
var _or_tip: PackedVector2Array = PackedVector2Array()


func _draw_oreum(c: Vector2, at: float) -> void:
	_or_pts.resize(0)
	_or_tip.resize(0)
	var fr: int = int(at * 12.0)
	for k in OR_N:
		var a: float = TAU * float(k) / float(OR_N) + 0.2
		var h: int = 4 + (TierFx._hash(k * 131 + fr) % 5) + (3 if sin(a) < 0.0 else 0)   # 4~8px, 몸 뒤쪽은 조금 더 높이
		var q: Vector2 = K.rndv(c + Vector2(cos(a) * (AURA_RX + 1.0), sin(a) * (AURA_RY + 1.0)))
		for x: int in 3:
			var hh: int = h if x == 1 else h / 2
			_or_pts.append(q + Vector2(float(x) - 0.5, 0.5))
			_or_pts.append(q + Vector2(float(x) - 0.5, 0.5 - float(hh)))
		_or_tip.append(q + Vector2(0.5, 0.5))
		_or_tip.append(q + Vector2(0.5, 0.5 - float(h) * 0.6))
	draw_multiline(_or_pts, Color(COL_FIRE, 0.75), 1.0)
	draw_multiline(_or_tip, Color(COL_GOLD_HI, 0.9), 1.0)


# ─── ②③ 사건 고리 ────────────────────────────────────────────────────

func _draw_burst() -> void:
	var p: Player = Game.player as Player
	var hole: Rect2 = Rect2()
	if p != null:
		hole = Rect2(K.rndv(p.render_pos) + Vector2(-14, -40), Vector2(28, 44))
	for k in EV_CAP:
		if ev_t[k] < 0.0:
			continue
		var kind: int = ev_kind[k]
		var c: Vector2 = K.rndv(p.render_pos if p != null else ev_pos[k]) + Vector2(0, -8)
		var t: float = ev_t[k]
		var L: float = ev_len[k]
		if kind == 2:
			_ring_wave(c, t, L * 0.75, ev_r[k], COL_CORE, COL_GOLD_HI, 3.0, 24, hole)
			_ring_wave(c, t - 0.12, L * 0.75, ev_r[k] * 0.72, COL_GOLD_HI, COL_GOLD, 2.0, 0, hole)
			_flash_core(c, t, 0.14, 30.0, COL_CORE, 0.3)
			_sparkle_spray(c, t, L, ev_r[k], 18, k)
		else:
			var big: bool = kind == 1
			_ring_wave(c, t, 0.35 if not big else 0.4, ev_r[k], COL_GOLD, COL_CORE, 3.0 if big else 2.0, 16, hole)
			if big:
				_ring_wave(c, t - 0.1, 0.4, ev_r[k] * 0.75, COL_GOLD_HI, COL_CORE, 2.0, 0, hole)
			_flash_core(c, t, 0.1, 22.0, COL_GOLD_HI, 0.22)


## 퍼지는 고리 하나: 0..grow 초에 ease-out 으로 r_max 까지, 그 뒤 0.15초 사라짐. edge 색 굵기 w + 안쪽 1px core 색 + 앞머리 빛살 rays 가닥.
func _ring_wave(c: Vector2, t: float, grow: float, r_max: float, edge: Color, core: Color, w: float, rays: int, hole: Rect2) -> void:
	if t < 0.0:
		return
	var fade: float = 0.15
	if t > grow + fade:
		return
	var u: float = clampf(t / grow, 0.0, 1.0)
	var e: float = 1.0 - (1.0 - u) * (1.0 - u) * (1.0 - u)
	var r: float = roundf(lerpf(10.0, r_max, e))
	var a: float = 1.0 if t <= grow else 1.0 - (t - grow) / fade
	var ww: float = maxf(1.0, roundf(w * (1.0 - 0.5 * u)))
	var seg: int = clampi(int(r / 3.0), 24, 96)
	# 먹 받침 1px(밝은 바닥·무리 위에서도 고리가 끊기지 않게) → 금 테 → 흰 심
	_burst.draw_arc(c, r + ww * 0.5 + 1.0, 0.0, TAU, seg, Color(COL_INK, 0.45 * a), 1.0)
	_burst.draw_arc(c, r, 0.0, TAU, seg, Color(edge, 0.95 * a), ww)
	_burst.draw_arc(c, r - ww * 0.5 - 0.5, 0.0, TAU, seg, Color(core, 0.85 * a), 1.0)
	if rays > 0 and u < 1.0:
		_pts.resize(0)
		var ln: float = 6.0 + 10.0 * (1.0 - u)
		for k in rays:
			var ang: float = TAU * float(k) / float(rays) + 0.13
			var d: Vector2 = Vector2.from_angle(ang)
			var q0: Vector2 = K.rndv(c + d * (r + 2.0))
			if hole.has_point(q0):
				continue
			_pts.append(q0)
			_pts.append(K.rndv(c + d * (r + 2.0 + ln)))
		if not _pts.is_empty():
			_burst.draw_multiline(_pts, Color(core, 0.9 * a), 1.0)


## 가운데 번쩍(원판, α ≤ amax, len 초).
func _flash_core(c: Vector2, t: float, len_s: float, r: float, col: Color, amax: float) -> void:
	if t < 0.0 or t > len_s:
		return
	var a: float = amax * (1.0 - t / len_s)
	_burst.draw_circle(c, r * (0.6 + 0.4 * t / len_s), Color(col, a))


## 진화: 고리를 따라 흩어지는 반짝(위치 해시 — 난수 없음).
func _sparkle_spray(c: Vector2, t: float, L: float, r_max: float, n: int, seed_k: int) -> void:
	if t < 0.05 or t > L:
		return
	var u: float = clampf((t - 0.05) / (L - 0.05), 0.0, 1.0)
	for k in n:
		var h: int = TierFx._hash(seed_k * 131 + k * 7919 + stat_evolve * 17)
		var ang: float = float(h & 1023) / 1023.0 * TAU
		var rr: float = r_max * (0.35 + 0.65 * float((h >> 10) & 255) / 255.0) * (0.4 + 0.6 * u)
		var q: Vector2 = K.rndv(c + Vector2.from_angle(ang) * rr)
		var a: float = 1.0 - u
		var col: Color = COL_CORE if (k % 3 == 0) else COL_GOLD_HI
		_burst.draw_rect(Rect2(q - Vector2(1, 0), Vector2(3, 1)), Color(col, a))
		_burst.draw_rect(Rect2(q - Vector2(0, 1), Vector2(1, 3)), Color(col, a))
