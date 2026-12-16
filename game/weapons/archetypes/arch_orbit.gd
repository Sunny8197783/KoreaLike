class_name ArchOrbit
extends WeaponBase
## 원형 orbit: 공전체 N개(넋전 종이 인형). 소유: combat.
## params: permanent(넋꽃비·결합 부속: 상시 공전), petals(넋꽃비: petal_every_beats 박마다 넋전마다 꽃잎 낙하)
## 레벨 필드: dmg, amt, area(u: 공전 반경), omega(deg/s), dur(s: 유지), hit_iv(s), hitbox(u), petal_dmg, petal_r
## 연출(M7 재제작, docs/redesign/10 §5): 발동 = 궤도 고리 시트(vfx_neokjeon_cast, 판정 공전 반경 사다리) →
## 공전 = 넋전 시트(판정 반경 사다리 × 16 방향, 진행 방향으로 술·종이 조각이 날린다, 1배) → 접촉 = 종이꽃 시트(vfx_neokjeon_hit) →
## 끝 = 넋전마다 찢겨 흩어지는 시트(vfx_neokjeon_vanish). 전부 렌더 전용(판정·밸런스 무관).
const FX_DOLL: StringName = &"vfx_neokjeon_doll"
const FX_HIT: StringName = &"vfx_neokjeon_hit"
const FX_CAST: StringName = &"vfx_neokjeon_cast"
const FX_VANISH: StringName = &"vfx_neokjeon_vanish"
const CAST_S: float = 7.0 / 16.0                 # 발동 고리 시트 길이(7f @16fps)
const HIT_FX_GAP: int = 6                        # 같은 넋전의 접촉 꽃 간격(틱) — 무리 속에서 꽃이 겹겹이 쌓이지 않게
## M7 재제작 4차(docs/redesign/10): 진화의 새 시트(1배). 진화 feel 은 원본 무구 feel 위에 덮이므로 진화 자기 feel 에 없는 키는
## 원본 넋전 인형·발동 고리·접촉 꽃을 물려받아 넋꽃비가 넋전과 똑같이 보였다. data 진화 feel(또는 params.feel)에 같은 키가 있으면
## 그 값이 먼저다 — weapons.json 이 이 키들로 바뀌면 이 표는 같은 값을 넣을 뿐이다. 시트가 없으면(placeholder) 넣지 않는다.
## 넋꽃비 = 산호 종이꽃 관 + 금 테·금 후광(판정 반경)을 두른 같은 흰 넋전, 발동 = 손잡은 넋전·종이꽃 화환 고리(판정 공전 반경 사다리).
const M7_FEEL: Dictionary = {
	"evo_neokkkotbi": {"fx_prop": &"vfx_neokkkotbi_doll", "fx_cast": &"vfx_neokkkotbi_cast", "fx_hit": &"vfx_neokkkotbi_hit"},
}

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
var _hitfx_tick: PackedInt32Array = PackedInt32Array()   # 넋전마다 마지막 접촉 꽃 틱(렌더 전용)


func _on_setup() -> void:
	_apply_m7_feel()
	_contact_tick.resize(16)
	_contact_tick.fill(-100000)
	_hitfx_tick.resize(16)
	_hitfx_tick.fill(-100000)
	if _permanent():
		_active_t = 1e9
		_spawn_tick = Game.game_tick


## M7_FEEL 을 진화 feel 에 넣는다(진화 자기 feel·params.feel 에 없는 키만, 시트가 있을 때만).
func _apply_m7_feel() -> void:
	if kind == KIND_WEAPON or is_sub:
		return
	var t: Dictionary = M7_FEEL.get(String(id), {})
	if t.is_empty():
		return
	var own: Variant = def.get("feel", null)
	var pf: Variant = params.get("feel", null)
	for k: String in t:
		if (own is Dictionary and (own as Dictionary).has(k)) or (pf is Dictionary and (pf as Dictionary).has(k)):
			continue
		if bool(VfxLib.get_fx(t[k]).get("placeholder", true)):
			continue
		feel[k] = String(t[k])


## feel 키 시트, 없으면 원본 상수(넋전).
func _fx_or(key: String, fallback: StringName) -> StringName:
	var f: StringName = fx_name(key)
	return f if f != &"" else fallback


## 원샷 시트 길이(초, 사다리 칸 기준). 시트가 없으면 fallback.
func _sheet_len(fx_id: StringName, value: float, fallback: float) -> float:
	var fx: Dictionary = VfxLib.get_fx(VfxLib.variant(fx_id, value))
	if bool(fx.get("placeholder", true)):
		return fallback
	return float((fx["regions"] as Array).size()) / maxf(1.0, float(fx["fps"]))


## 꽃잎 낙하(넋꽃비): schedule_strike → _tick_strikes 가 play_fx(id, 자리) 로 부른다(값 없음 → 바탕 칸 r040 고정이었다).
## 꽃잎 판정 반경(petal_r × 도량 — schedule_strike 에 넘긴 값과 같은 식)을 value 로 넘겨 그림 고리 = 판정 고리(사다리 36~70px). 렌더 전용.
func play_fx(fx_id: StringName, pos: Vector2, flip: int = 0, angle: float = INF) -> void:
	if not bool(params.get("petals", false)) or fx_id != fx_name("fx_petal") or is_finite(angle):
		super.play_fx(fx_id, pos, flip, angle)
		return
	var v: VfxPlayer = Game.vfx as VfxPlayer
	if v == null or fx_id == &"":
		return
	var fx: Dictionary = VfxLib.get_fx(fx_id)
	if bool(fx.get("loop", false)) or bool(fx.get("placeholder", true)):
		return
	v.play(fx_id, pos, 0.0, 1.0, {"flip": flip, "value": s("petal_r", 1.0) * K.UNIT_PX * area_mult()})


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
	if _active_t <= 0.0:
		_vanish_fx()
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
				if k < 16 and Game.game_tick - _hitfx_tick[k] >= HIT_FX_GAP:
					_hitfx_tick[k] = Game.game_tick
					_play_fx(_fx_or("fx_hit", FX_HIT), p.lerp(em.pos_of(i), 0.35) + Vector2(0, -12), -1.0)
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


## 렌더 전용 원샷(VfxPlayer: 무구 수명·후딜보다 오래 남는다). value > 0 이면 크기 사다리 칸.
func _play_fx(fx_id: StringName, pos: Vector2, value: float) -> void:
	var v: VfxPlayer = Game.vfx as VfxPlayer
	if v == null:
		return
	if value > 0.0:
		v.play(fx_id, pos, 0.0, 1.0, {"value": value})
	else:
		v.play_flip(fx_id, pos)


## 유지 끝: 넋전마다 흰 번쩍 → 접힌 자리로 찢어져 위로 흩어지는 시트(판정 반경 사다리, 기준점 = 넋전 중심).
func _vanish_fx() -> void:
	var n: int = _count()
	var hr: float = _hit_r()
	for k in n:
		_play_fx(FX_VANISH, K.rndv(_orbit_pos(k, n) + Vector2(0, -12)), hr)


func _hit_r() -> float:
	return maxf(s("hitbox", 0.35), 0.25) * K.UNIT_PX * sqrt(area_mult())


func _doll_fx() -> StringName:
	var f: StringName = fx_name("fx_prop")
	return f if f != &"" else FX_DOLL                 # 넋신칼 부속(원본 신칼 feel 에 fx_prop 없음)도 넋전으로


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
	var rp: Vector2 = render_origin() - player_pos()
	var fage: int = now - _flare_tick
	var flare: bool = fage >= 0 and fage < 8
	var big: bool = flare and fx_big()                       # 크게(2회차): 번쩍 동안 궤도 고리 2px
	var hr: float = _hit_r()
	var r_orbit: float = s("area", 1.6) * K.UNIT_PX * area_mult()
	# 발동: 판정 공전 반경 그대로 고리 → 이어진 종이 인형 띠(넋전 7f · 넋꽃비 9f 화환). 0f 가 궤도 전체를 뜨겁게 보여 준다.
	# 기준점 = 공전 중심(붓 획과 같은 oc). 넋꽃비(상시 공전)는 진화를 얻은 순간 한 번.
	var fc: StringName = _fx_or("fx_cast", FX_CAST)
	if age >= 0.0 and age < _sheet_len(fc, r_orbit, CAST_S):
		draw_sheet(ci, fc, render_origin() + Vector2(0, -12), age, 0, Color.WHITE, false, r_orbit)
	if _active_t <= 0.0:
		return                                               # 끝: 넋전은 VfxPlayer 소멸 시트(_vanish_fx)가 이어 그린다
	var fx: StringName = _doll_fx()
	var travel: float = PI * 0.5 if _omega_eff() >= 0.0 else -PI * 0.5
	for k in n:
		var lift: Vector2 = Vector2(0, -12.0 + 6.0 * rise)
		var p: Vector2 = K.rndv(_orbit_pos(k, n) + rp + lift)
		# 넋전 = 판정 원(반경 hr) 크기 사다리 × 진행 방향 16 줄, 1배(인형은 늘 서 있고 술·기울기·종이 조각만 방향을 따른다)
		var ang: float = _phase + TAU * float(k) / float(n) + travel
		if not draw_sheet(ci, fx, p, Game.anim_time() + float(k) * 0.13, 0, Color.WHITE, true, hr, ang):
			var r: Rect2 = Rect2(p - Vector2(3, 5), Vector2(6, 10))
			ci.draw_rect(r, K.COL_HANJI)
			ci.draw_rect(r, K.COL_HEUK, false, 1.0)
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


## M2-F 발자국: 공전체마다 판정 원(넋전 시트가 판정 반경 사다리로 1배 — 그림 = 판정).
func footprint(fp: TierFx) -> void:
	if _active_t <= 0.0:
		return
	var n: int = _count()
	var t: int = vis_tier()
	var rp: Vector2 = render_origin() - player_pos() + Vector2(0, -12)
	var hr: float = maxf(s("hitbox", 0.35), 0.25) * K.UNIT_PX * sqrt(area_mult())
	for k in n:
		fp.circle(_orbit_pos(k, n) + rp, hr, t, col_hi(), TierFx.M_SMALL)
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


## 원샷 시트 겹침(고리 정리 켬일 때): 이 원형의 시트는 전부 M7 1배 그림(판정 크기 사다리·방향 줄)이다 — 진화 ×2 겹침(ff2)을 뺀다.
## ff2 는 첫 2f 를 두 배로 키워 판정의 두 배 자리에 가짜 고리를 그렸다(캡처 misc_evo_neokkkotbi f2~5: 넋꽃비 발동 화환이 공전 반경 144px 의 두 배 ~290px 에 갈색 고리로). 첫 프레임 1배 가산 겹침(ovl)은 그대로.
func sheet_overlay_mask(_fx_id: StringName) -> int:
	return 1
