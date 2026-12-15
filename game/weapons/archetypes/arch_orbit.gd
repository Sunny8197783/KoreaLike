class_name ArchOrbit
extends WeaponBase
## 원형 orbit: 공전체 N개(넋전 종이 인형). 소유: combat.
## params: permanent(넋꽃비·결합 부속: 상시 공전), petals(넋꽃비: petal_every_beats 박마다 넋전마다 꽃잎 낙하)
## 레벨 필드: dmg, amt, area(u: 공전 반경), omega(deg/s), dur(s: 유지), hit_iv(s), hitbox(u), petal_dmg, petal_r
## 연출: 생성 2f(아래에서 떠오름) → 공전(시트 4f) → 소멸 2f(위로 흩어짐), 접촉 시 한지 스파크 1f.

var _active_t: float = 0.0
var _phase: float = 0.0
var _spawn_tick: int = -100000
var _contact_tick: PackedInt32Array = PackedInt32Array()
var _last_beat: int = -1
var _beats: int = 0
# 넋전 번쩍(후반 보강, 렌더 전용 기록): 6틱 안 접촉 3번 이상이면 순간 예산(prio 1, 8틱)을 받아 군중이어도 꼬리 1장 + 궤도 고리.
var _c_hist: PackedInt32Array = PackedInt32Array([-100000, -100000, -100000])   # 최근 접촉 틱 3개(고리 버퍼)
var _c_head: int = 0
var _flare_tick: int = -100000


func _on_setup() -> void:
	_contact_tick.resize(16)
	_contact_tick.fill(-100000)
	if _permanent():
		_active_t = 1e9
		_spawn_tick = Game.game_tick


func _permanent() -> bool:
	return bool(params.get("permanent", false)) or s("permanent", 0.0) > 0.0


func uses_fire() -> bool:
	return not _permanent()


## 늘 도는 넋전(넋꽃비): 발사 신호가 없다 → 스치는 피해 + 꽃잎을 초당 피해로(신령의 시험).
func steady_rate() -> Vector2:
	if not _permanent():
		return Vector2.ZERO
	var dps: float = s("dmg", 5.0) / maxf(s("hit_iv", 0.5), 0.1)
	var r: float = s("area", 1.6) * K.UNIT_PX * area_mult() + maxf(s("hitbox", 0.35), 0.25) * K.UNIT_PX
	if bool(params.get("petals", false)):
		dps += s("petal_dmg", 10.0) * float(_count()) / maxf(0.25, s("petal_every_beats", 2.0) * Beat.beat_len_sec())
	return Vector2(dps, r)


func _count() -> int:
	return clampi(int(s("amt", 2)) + (0 if is_sub else sinjang()), 1, mini(int(limit("amt_cap", 10)), 16))


func fire() -> void:
	var dur: float = s("dur", 0.0) * dur_mult()
	_active_t = dur if dur > 0.0 else 1e9
	_spawn_tick = Game.game_tick


func _orbit_pos(k: int, n: int) -> Vector2:
	var r: float = s("area", 1.6) * K.UNIT_PX * area_mult()
	return player_pos() + Vector2.from_angle(_phase + TAU * float(k) / float(n)) * r


func tick(dt: float) -> void:
	if _active_t <= 0.0:
		return
	_active_t -= dt
	_phase += deg_to_rad(s("omega", 180.0)) * dt * (1.0 + (speed_mult() - 1.0) * 0.5)
	var em: EnemyManager = enemies()
	if em == null:
		return
	var n: int = _count()
	var hr: float = maxf(s("hitbox", 0.35), 0.25) * K.UNIT_PX * sqrt(area_mult())
	var iv: float = maxf(s("hit_iv", 0.5), 0.1)
	for k in n:
		var p: Vector2 = _orbit_pos(k, n)
		var c: int = em.query_circle(p, hr, _q)
		for j in c:
			var i: int = _q[j]
			if (em.flags[i] & EnemyManager.F_DYING) != 0:
				continue
			if can_hit(i, iv):
				deal(i, s("dmg", 5.0), (em.pos_of(i) - player_pos()).normalized(), 0.3)
				_contact_tick[k] = Game.game_tick
				_c_hist[_c_head] = Game.game_tick
				_c_head = (_c_head + 1) % 3
	# 가장 오래된 접촉이 6틱 안이면 3번 이상(렌더 전용 — 예산 거절이어도 판정 무관). 무구당 30틱에 한 번만 묻는다.
	var gt: int = Game.game_tick
	if gt - _c_hist[_c_head] <= 6 and gt - _flare_tick >= 30 and mgr != null:
		if (mgr as WeaponManager).moment_grant(1, 8, &"orbit"):
			_flare_tick = gt
	if bool(params.get("petals", false)) and Beat.is_beat_tick and Beat.beat_index != _last_beat:
		_last_beat = Beat.beat_index
		_beats += 1
		if _beats % maxi(1, int(s("petal_every_beats", 2))) == 0:
			for k2 in n:
				var src: Vector2 = _orbit_pos(k2, n)
				var t: int = find_target(src, 6.0 * K.UNIT_PX)
				if boss_first(src, 6.0 * K.UNIT_PX, t):
					schedule_strike(boss_pt(), 0.35, s("petal_r", 1.0) * K.UNIT_PX * area_mult(), s("petal_dmg", 10.0), 0.0, fx_name("fx_petal"))
				elif t >= 0:
					schedule_strike(em.pos_of(t), 0.35, s("petal_r", 1.0) * K.UNIT_PX * area_mult(), s("petal_dmg", 10.0), 0.0, fx_name("fx_petal"))


# ─── 궤적 획: 공전체가 지나온 호(M3-G2 → M3 반복 2 붓 획) ───────────────────────────────
## 공전체마다 지나온 호(각속도 × cover.stroke_s)를 붓 획 하나로(04 §6, WeaponBase.BrushBatch): 머리 = 판정 지름 × stroke_w → 꼬리 TRAIL_TAIL 배.
## 넓은 자리는 옅은 금 → 한지 갈필 가닥(α ≤ 0.15), 머리에만 가는 심(흰 → 금 → 한지). 호 위 한 점은 공전체가 지난 뒤 0.35초 안에
## 한지 잔상(α ≤ 0.07)으로 내려간다 — 예전 한지 α0.5(⅓ 단위로 잘려 0.67) 꽉 찬 띠가 무당 둘레 두꺼운 황토 초승달로 보였다.
## 진화·결합은 궤도 바깥(머리 폭/2 + 5px)에 1px 금 밝음 메아리 호(머리 ⅔, 0.35 → 0). 렌더 전용. footprint 가 같은 띠(보이는 토막)를 잰다.
const TRAIL_TAIL: float = 0.3


## 꼬리 호 각(rad): 각속도 × stroke_s. 다음 공전체와의 사이(2π/n)의 85%를 넘지 않는다 — 꼬리끼리 겹치지 않고 틈이 남아 하나하나 읽힌다.
func _trail_span() -> float:
	return minf(_omega_eff() * cover_v("stroke_s", 0.0), TAU / float(maxi(1, _count())) * 0.85)


func _omega_eff() -> float:
	return deg_to_rad(s("omega", 180.0)) * (1.0 + (speed_mult() - 1.0) * 0.5)


func _trail_w() -> float:
	var hr: float = maxf(s("hitbox", 0.35), 0.25) * K.UNIT_PX * sqrt(area_mult())
	return maxf(2.0, roundf(2.0 * hr * cover_v("stroke_w", 1.0)))


func brush_pass(bb: BrushBatch) -> void:
	if _active_t <= 0.0:
		return
	var span: float = _trail_span()
	var fxa: float = fx_alpha()
	if span <= 0.01 or fxa <= 0.02:
		return
	var oc: Vector2 = render_origin() + Vector2(0, -12)
	var n: int = _count()
	var r: float = s("area", 1.6) * K.UNIT_PX * area_mult()
	var w: float = _trail_w()
	var t: int = vis_tier()
	var hole: Rect2 = body_hole()
	var te: float = cover_v("stroke_s", 0.0)
	var om: float = maxf(0.1, _omega_eff())
	for k in n:
		bb.stroke_arc(oc, r, _phase + TAU * float(k) / float(n), span, 0.0, om, te, w, TRAIL_TAIL, false, t, brush_seed(k), hole, fxa)
	if t >= 4:
		for k3 in n:
			var a1: float = _phase + TAU * float(k3) / float(n)
			bb.arc_strand(oc, r + roundf(w * 0.5) + 5.0, a1 - span * 0.67, a1, 1.0, Color(TierFx.COL_GOLD_HI, 0.35 * fxa), brush_seed(k3) + 5, hole, 0.15)


func draw(ci: CanvasItem) -> void:
	var now: int = Game.anim_tick()
	var wp: float = windup_prog()
	if wp >= 0.0 and _active_t <= 0.0:
		draw_windup_hand(ci, move_dir())
	if _active_t <= -recovery_s():
		return
	var n: int = _count()
	var age: float = float(now - _spawn_tick) / K.TICK_HZ
	var rise: float = clampf(1.0 - age / maxf(0.05, hold_s()), 0.0, 1.0)      # 생성: 6px 아래에서 떠오름
	var vanish: float = clampf(-_active_t / maxf(0.05, recovery_s()), 0.0, 1.0) if _active_t <= 0.0 else 0.0
	var rp: Vector2 = render_origin() - player_pos()
	var fage: int = now - _flare_tick
	var flare: bool = fage >= 0 and fage < 8
	var tail_ok: bool = not fx_crowd() or flare
	var fxa: float = fx_alpha()
	var lag: float = deg_to_rad(s("omega", 180.0)) * 0.06   # 꼬리: 0.06초 전 자리
	var big: bool = flare and fx_big()                       # 크게(2회차): 번쩍 동안 꼬리 2장(0.06·0.12초 전) + 궤도 고리 2px
	var tsc: float = tier_scale()                            # M2-F 시각 단계: 공전체 그림 1.0→2.0
	if vis_tier() >= 2:
		tail_ok = true                                       # 단계 2+: 군중이어도 꼬리 1장(성장이 보이게)
	for k in n:
		var lift: Vector2 = Vector2(0, -12.0 + 6.0 * rise - 8.0 * vanish)
		var p: Vector2 = K.rndv(_orbit_pos(k, n) + rp + lift)
		if vanish > 0.0 and (now / 2) % 2 == 0:
			continue
		# 꼬리 1장(design/19 §5.2 D): 직전 자리에 같은 그림 α0.4 — 군중이면 끔(번쩍 8틱 동안은 군중이어도)
		if tail_ok and fx_name("fx_prop") != &"":
			var r0: float = s("area", 1.6) * K.UNIT_PX * area_mult()
			if big:
				var tp2: Vector2 = K.rndv(player_pos() + Vector2.from_angle(_phase - lag * 2.0 + TAU * float(k) / float(n)) * r0 + rp + lift)
				draw_sheet_t(ci, fx_name("fx_prop"), tp2, Game.anim_time() + float(k) * 0.13, 0, Color(1, 1, 1, 0.22 * fxa), true, tsc)
			var tp: Vector2 = K.rndv(player_pos() + Vector2.from_angle(_phase - lag + TAU * float(k) / float(n)) * r0 + rp + lift)
			draw_sheet_t(ci, fx_name("fx_prop"), tp, Game.anim_time() + float(k) * 0.13, 0, Color(1, 1, 1, 0.4 * fxa), true, tsc)
		if not draw_sheet_t(ci, fx_name("fx_prop"), p, Game.anim_time() + float(k) * 0.13, 0, Color.WHITE, true, tsc):
			var r: Rect2 = Rect2(p - Vector2(3, 5), Vector2(6, 10))
			ci.draw_rect(r, K.COL_HANJI)
			ci.draw_rect(r, K.COL_HEUK, false, 1.0)
		# 한지 심 1px(종이 인형 가운데 세로선) — 무리 위에서도 공전체가 밝게 읽힌다
		ci.draw_rect(Rect2(p + Vector2(0, -3), Vector2(1, 5)), K.COL_HANJI)
		if flare and fage == 0 and k < 8 and now - _contact_tick[k] >= 3:
			add_overlay(fx_name("fx_prop"), p, 0, 0, 0.6, tsc)
		if now - _contact_tick[k] < 3:
			# 적중 1f 번쩍: 같은 그림 한지 가산 + 십자
			add_overlay(fx_name("fx_prop"), p, 0, 0, 0.6, tsc)
			ci.draw_rect(Rect2(p + Vector2(-4, 0), Vector2(9, 1)), K.COL_HANJI)
			ci.draw_rect(Rect2(p + Vector2(0, -4), Vector2(1, 9)), K.COL_HANJI)
	# 번쩍 0~1틱: 궤도 반경에 한지 1px 고리(공전체 높이, 몸 상자 안 선분은 버림)
	if big and fage < 4 and ring_tidy():
		# 고리 정리(4회차): 0~2틱 2px · 3틱 1px 한 겹(r+4 번짐은 orbit_halo>0 일 때만). 칸을 못 받으면 0~1틱 1px α0.25.
		var rr3: float = s("area", 1.6) * K.UNIT_PX * area_mult()
		var oc3: Vector2 = render_origin() + Vector2(0, -12.0 + 6.0 * rise)
		var th: Rect2 = tidy_hole()
		if not strong_ok():
			if fage < 2:
				draw_ring(ci, oc3, rr3, weak_col(K.COL_HANJI), 1.0, th)
		else:
			draw_ring(ci, oc3, rr3, K.COL_HANJI, 2.0 if fage < 3 else 1.0, th)
			if fage >= 2 and rt_num("orbit_halo", 0.0) > 0.0:
				draw_ring(ci, oc3, rr3 + 4.0, K.COL_HANJI_DK, 1.0, th)
	elif big and fage < 4:
		# 크게: 0~3틱 2px 한지(바깥 먹 받침) → 그 바깥 3px 에 1px 한지_dk 번짐(2~3틱)
		var rr2: float = s("area", 1.6) * K.UNIT_PX * area_mult()
		var oc: Vector2 = render_origin() + Vector2(0, -12.0 + 6.0 * rise)
		draw_ring(ci, oc, rr2, K.COL_HANJI, 2.0, body_hole())
		if fage >= 2:
			draw_ring(ci, oc, rr2 + 4.0, K.COL_HANJI_DK, 1.0, body_hole())
	elif flare and fage < 2:
		var rr: float = s("area", 1.6) * K.UNIT_PX * area_mult()
		draw_ring(ci, render_origin() + Vector2(0, -12.0 + 6.0 * rise), rr, K.COL_HANJI, 1.0, body_hole())


## 진한 고리 칸(고리 정리): 크게 번쩍 0~3틱 동안 궤도 고리 — 우선순위 1(작두 펄스·방울 박보다 뒤).
func strong_want() -> int:
	if not ring_tidy() or not fx_big():
		return 0
	var fage: int = Game.anim_tick() - _flare_tick
	return 1 if fage >= 0 and fage < 4 else 0


## M2-F 발자국: 공전체마다 작은 원(그림 반경 ≈ 8px × 단계 배율, 판정 반경 이상).
func footprint(fp: TierFx) -> void:
	if _active_t <= 0.0:
		return
	var n: int = _count()
	var t: int = vis_tier()
	var rp: Vector2 = render_origin() - player_pos() + Vector2(0, -12)
	var hr: float = maxf(s("hitbox", 0.35), 0.25) * K.UNIT_PX * sqrt(area_mult())
	var vr: float = maxf(hr, 7.0 * tier_scale())
	for k in n:
		fp.circle(_orbit_pos(k, n) + rp, vr, t, col_hi(), TierFx.M_SMALL)
	# M3-G2 궤적 획(측정 전용): 그린 붓 획 띠와 같은 넓이
	var span: float = _trail_span()
	if not fp.record_m or span <= 0.01:
		return
	var r: float = s("area", 1.6) * K.UNIT_PX * area_mult()
	var w: float = _trail_w()
	var c: Vector2 = player_pos() + Vector2(0, -12)
	var te: float = cover_v("stroke_s", 0.0)
	var om: float = maxf(0.1, _omega_eff())
	for k2 in n:
		BrushBatch.measure_arc(fp, c, r, _phase + TAU * float(k2) / float(n), span, 0.0, om, te, w, TRAIL_TAIL)
