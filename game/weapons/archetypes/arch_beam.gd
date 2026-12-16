class_name ArchBeam
extends WeaponBase
## 원형 beam: 공전 거울 + 즉발 광명 빛줄기(명두·일월명두). 소유: combat.
## 거울마다 area(u) 안 가장 가까운 적(어둑시니 최우선)에게 관통 빛줄기. reflect: 마지막 적에서 4u(진화 5u) 안 다음 적으로 연쇄(회당 −reflect_decay).
## 레벨 필드: dmg, mirrors, area(u: 길이·사거리), width(u), reflect, reflect_decay, dark, orbit_r(u), light_r(u)
## 연출(M7 재제작, docs/redesign/10 §5): 거울 = 놋거울 시트(1배 루프), 선딜 = 거울 번쩍(황 1px 십자),
## 타격 = 판정 폭(width) 사다리 × 32 방향 빛줄기 조각 시트를 거울 → 판정 끝(사거리 끝)까지 이어 붙임 + 끝 마개 시트,
## 쏜 거울 자리에 번쩍 시트, 맞은 잡귀마다 햇살 시트. 시트가 스스로 가늘어지며 꺼진다(7f @20fps). 전부 렌더 전용.
const FX_TIP: StringName = &"vfx_myeongdu_beam_tip"
const FX_FLASH: StringName = &"vfx_myeongdu_flash"
const FX_HIT: StringName = &"vfx_myeongdu_hit"
const BEAM_DIRS: int = 32                 # 빛줄기 조각 시트 방향 줄 수(조각 한 칸 = 16px 정수 걸음 — 이음매 0)
const BEAM_STEP: float = 16.0
const BEAM_Y: float = -16.0               # 빛줄기 높이(거울 그림 중심과 같다 — 양 끝 같은 높이라 판정 선과 평행)
const HIT_CAP: int = 16
## 반사 선분은 조각 시트 2f(절반 폭 + 금 물결)부터 — 진화(거울 6·반사 3)에서 판정 폭 흰 막대 수십 개가 화면을 덮어
## 잡귀가 묻혔다(캡처 misc_irwol). 거울에서 나간 첫 선분만 0f 에 판정 폭·길이를 꽉 채워 보인다. 렌더 전용.
const REFLECT_SKIP: float = 0.1
## M7 재제작 4차(docs/redesign/10): 진화의 새 시트(1배). 진화 feel 이 비어 있어 원본 거울·흰 빛줄기·십자 별 끝·번쩍·햇살을 그대로
## 물려받았다 → 일월명두가 명두와 똑같이 보였다. 일월명두 = 해·달 놋거울(21px) + 금·흰 두 가닥이 꼬인 빛 새끼줄(판정 폭 사다리 × 32 방향)
## + 판정 끝의 붉은 해 + 광명 구역(light_r) 금 점선 테 루프 시트. data 진화 feel(또는 params.feel)에 같은 키가 있으면 그 값이 먼저 —
## weapons.json 이 이 키들로 바뀌면 이 표는 같은 값을 넣을 뿐이다. 시트가 없으면(placeholder) 넣지 않는다.
const M7_FEEL: Dictionary = {
	"evo_irwol_myeongdu": {"fx_beam": &"vfx_irwol_myeongdu_beam", "fx_prop": &"vfx_irwol_myeongdu_mirror",
		"fx_beam_tip": &"vfx_irwol_myeongdu_beam_tip", "fx_cast": &"vfx_irwol_myeongdu_flash",
		"fx_hit": &"vfx_irwol_myeongdu_hit", "fx_zone": &"vfx_irwol_myeongdu_zone"},
}

const SEG_CAP: int = 32
var seg_a: PackedVector2Array = PackedVector2Array()
var seg_b: PackedVector2Array = PackedVector2Array()
## 판정 끝(렌더 전용, M3-G2): 빛줄기는 사거리 끝까지 관통한다 — 옅은 빛 기둥·측정은 여기까지, 밝은 선(seg_b)은 가장 먼 적까지.
var seg_c: PackedVector2Array = PackedVector2Array()
var seg_n: int = 0
var seg_m: PackedByteArray = PackedByteArray()        # 1 = 거울에서 쏜 선분(번쩍 시트 자리), 0 = 반사 선분 — 렌더 전용
## 맞은 잡귀 자리(렌더 전용, 햇살 시트): 이번 발사에서 처음 맞은 순서대로 HIT_CAP 개까지.
var _hit_p: PackedVector2Array = PackedVector2Array()
var _hit_n: int = 0
var _from_mirror: bool = true                         # _line 기록용: 지금 쏘는 선분이 거울에서 나가는가(렌더 전용)
var _phase: float = 0.0
var _hit_mark: PackedInt32Array = PackedInt32Array()


func _on_setup() -> void:
	_apply_m7_feel()
	seg_a.resize(SEG_CAP)
	seg_b.resize(SEG_CAP)
	seg_c.resize(SEG_CAP)
	seg_m.resize(SEG_CAP)
	_hit_p.resize(HIT_CAP)
	_hit_mark.resize(EnemyManager.CAPACITY)
	_hit_mark.fill(-1)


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


## feel 키 시트, 없으면 원본 상수(명두).
func _fx_or(key: String, fallback: StringName) -> StringName:
	var f: StringName = fx_name(key)
	return f if f != &"" else fallback


func _mirrors() -> int:
	return clampi(int(s("mirrors", 2)) + sinjang(), 1, 6)


func _mirror_pos(k: int, n: int) -> Vector2:
	return player_pos() + Vector2.from_angle(_phase + TAU * float(k) / float(n)) * s("orbit_r", 2.5) * K.UNIT_PX


func tick(dt: float) -> void:
	_phase += 1.4 * dt


## 거울에서 가장 가까운 대상(어둑시니 등 자동조준 제외 개체를 최우선 — 명두 특효).
func _beam_target(src: Vector2, max_r: float) -> int:
	var em: EnemyManager = enemies()
	var best: int = -1
	var best_d: float = max_r * max_r
	var best_x: int = -1
	var best_xd: float = best_d
	for k in em.active_count:
		var i: int = em.active[k]
		var f: int = em.flags[i]
		if (f & EnemyManager.F_DYING) != 0:
			continue
		var dx: float = em.px[i] - src.x
		var dy: float = em.py[i] - src.y
		var d: float = dx * dx + dy * dy
		if (f & EnemyManager.F_AUTO_TARGET_EXEMPT) != 0:
			if d < best_xd:
				best_xd = d
				best_x = i
			continue
		if d < best_d:
			best_d = d
			best = i
	return best_x if best_x >= 0 else best


func fire() -> void:
	var em: EnemyManager = enemies()
	if em == null:
		return
	seg_n = 0
	_hit_n = 0
	var n: int = _mirrors()
	var length: float = s("area", 7.0) * K.UNIT_PX * area_mult()
	var w: float = maxf(s("width", 0.5), 0.3) * K.UNIT_PX * sqrt(area_mult())
	var stamp: int = Game.game_tick
	for k in n:
		var src: Vector2 = _mirror_pos(k, n)
		_from_mirror = true
		var t: int = _beam_target(src, length)
		if boss_first(src, length, t) and boss_pt().distance_squared_to(src) > 1.0:
			_line(src, (boss_pt() - src).normalized(), length, w, s("dmg", 8.0), stamp)   # 신령의 시험: 빛줄기를 신령에게
			continue
		if t < 0:
			continue
		var d: Vector2 = (em.pos_of(t) - src).normalized()
		var last: int = _line(src, d, length, w, s("dmg", 8.0), stamp)
		# 반사 연쇄
		var refl: int = int(s("reflect", 0))
		var m: float = 1.0
		var from: int = last if last >= 0 else t
		_from_mirror = false
		for _r in refl:
			m *= 1.0 - s("reflect_decay", 0.1)
			var a: Vector2 = em.pos_of(from)
			var nx: int = _next_target(a, (5.0 if s("reflect", 0) >= 3 else 4.0) * K.UNIT_PX, stamp)
			if nx < 0:
				break
			var d2: Vector2 = (em.pos_of(nx) - a).normalized()
			var l2: int = _line(a, d2, a.distance_to(em.pos_of(nx)) + 4.0, w, s("dmg", 8.0) * m, stamp)
			from = l2 if l2 >= 0 else nx


## 직선 관통 판정 + 연출 선분 기록. 반환: 가장 먼 맞은 적.
func _line(src: Vector2, d: Vector2, length: float, w: float, dmg: float, stamp: int) -> int:
	var em: EnemyManager = enemies()
	var c: int = em.query_circle(src + d * length * 0.5, length * 0.5 + w, _q)
	var far: int = -1
	var far_a: float = -1.0
	for j in c:
		var i: int = _q[j]
		if (em.flags[i] & EnemyManager.F_DYING) != 0:
			continue
		var rel: Vector2 = em.pos_of(i) - src
		var along: float = rel.dot(d)
		if along < 0.0 or along > length or absf(rel.cross(d)) > w * 0.5 + em.radius[i]:
			continue
		if _hit_mark[i] != stamp:
			_hit_mark[i] = stamp
			deal(i, dmg, d, 0.0)
			if _hit_n < HIT_CAP:
				_hit_p[_hit_n] = em.pos_of(i)
				_hit_n += 1
		if along > far_a:
			far_a = along
			far = i
	if seg_n < SEG_CAP:
		seg_a[seg_n] = src
		seg_b[seg_n] = src + d * (far_a + 6.0 if far >= 0 else length)
		seg_c[seg_n] = src + d * length
		seg_m[seg_n] = 1 if _from_mirror else 0
		seg_n += 1
	return far


func _next_target(a: Vector2, r: float, stamp: int) -> int:
	var em: EnemyManager = enemies()
	var c: int = em.query_circle(a, r, _q)
	var best: int = -1
	var bd: float = r * r
	for j in c:
		var i: int = _q[j]
		if _hit_mark[i] == stamp or (em.flags[i] & EnemyManager.F_DYING) != 0:
			continue
		var d: float = em.pos_of(i).distance_squared_to(a)
		if d < bd:
			bd = d
			best = i
	return best


## 광명 구역(light_r): feel.fx_zone 루프 시트가 있으면 그것(돌아가는 금 점선 테 = 판정 반경 64px, 해·달 표식, 안에 오르는 빛 알갱이 —
## 10 §5 '지속 구역은 수명 내내 루프 시트'), 없으면 예전 2px 점선 호. 기준점 = 거울 바닥 자리(빛줄기 높이 BEAM_Y 없음). 렌더 전용.
func draw_ground(ci: CanvasItem) -> void:
	if s("light_r", 0.0) <= 0.0:
		return
	var n: int = _mirrors()
	var rp: Vector2 = render_origin() - player_pos()
	var fz: StringName = fx_name("fx_zone")
	var r_px: float = s("light_r", 2.0) * K.UNIT_PX
	for k in n:
		var p: Vector2 = _mirror_pos(k, n) + rp
		if fz != &"" and draw_sheet(ci, fz, K.rndv(p), Game.anim_time() + float(k) * 0.4, 0, Color.WHITE, true, r_px):
			continue
		var r: float = r_px
		var seg: int = 24
		for q in seg:
			if q % 3 == 0:
				var a0: float = TAU * float(q) / float(seg) + _phase
				ci.draw_arc(K.rndv(p), roundf(r), a0, a0 + TAU / float(seg), 2, K.COL_HWANG, 1.0)


func draw(ci: CanvasItem) -> void:
	var now: int = Game.anim_tick()
	var n: int = _mirrors()
	var rp: Vector2 = render_origin() - player_pos()
	var wp: float = windup_prog()
	var sf: float = since_fire()
	var live: bool = seg_n > 0 and sf >= 0.0 and sf < 0.6
	# 1) 빛줄기: 판정 폭 사다리 × 32 방향 조각을 거울 → 판정 끝(seg_c)까지 정수 걸음으로 이어 붙이고 끝에 마개
	if live:
		var w: float = _beam_w()
		var fxb: StringName = fx_name("fx_beam")
		var fx_tip: StringName = _fx_or("fx_beam_tip", FX_TIP)
		var fxa: float = fx_alpha()
		var hole: Rect2 = body_hole()
		var vol_done: int = 0
		for k2 in seg_n:
			var bt: float = sf + (0.0 if seg_m[k2] == 1 else REFLECT_SKIP)
			var tint: Color = Color.WHITE if bt < 0.05 else Color(1, 1, 1, fxa)   # 설정 '내 무기 효과' α — 첫 프레임 제외
			var a: Vector2 = K.rndv(seg_a[k2] + rp + Vector2(0, BEAM_Y))
			var c: Vector2 = seg_c[k2] + rp + Vector2(0, BEAM_Y)
			var dv: Vector2 = c - a
			var di: int = posmod(roundi(dv.angle() / TAU * float(BEAM_DIRS)), BEAM_DIRS)
			var th: float = TAU * float(di) / float(BEAM_DIRS)
			var st: Vector2 = Vector2(roundf(BEAM_STEP * cos(th)), roundf(BEAM_STEP * sin(th)))
			var hv: Vector2 = Vector2(floorf(st.x * 0.5), floorf(st.y * 0.5))
			var cnt: int = maxi(1, roundi(dv.length() / st.length()))
			# 묶음(거울 선분 / 반사 선분)마다 첫 조각 한 장만 draw_sheet(첫 프레임 겹침) — 나머지 조각·끝 마개는 바로 그린다.
			var vb: int = 1 if seg_m[k2] == 1 else 2
			for i in cnt:
				var via_sheet: bool = (vol_done & vb) == 0
				vol_done |= vb
				if not _beam_tile(ci, fxb, a + st * float(i) + hv, bt, tint, w, th, hole, not via_sheet):
					break
			_beam_tile(ci, fx_tip, a + st * float(cnt) + hv, bt, tint, w, th, hole, true)
	# 2) 거울(1배 루프 — 단계 배율 없음) + 선딜 번쩍 십자
	for k in n:
		var p: Vector2 = K.rndv(_mirror_pos(k, n) + rp + Vector2(0, BEAM_Y))
		if not draw_sheet(ci, fx_name("fx_prop"), p, Game.anim_time() + float(k) * 0.25, 0, Color.WHITE, true):
			ci.draw_rect(Rect2(p - Vector2(3, 3), Vector2(7, 7)), K.COL_HWANG)
		if wp > 0.4 and (now / 2) % 2 == 0:
			ci.draw_rect(Rect2(p + Vector2(-5, 0), Vector2(11, 1)), K.COL_HWANG)
			ci.draw_rect(Rect2(p + Vector2(0, -5), Vector2(1, 11)), K.COL_HWANG)
	if not live:
		return
	# 3) 쏜 거울 자리 번쩍(빛줄기가 시작한 자리 — 거울은 그새 공전으로 조금 옮겨 간다). 진화 = 붉은 해 번쩍.
	var fx_fl: StringName = _fx_or("fx_cast", FX_FLASH)
	var fx_ht: StringName = _fx_or("fx_hit", FX_HIT)
	for k3 in seg_n:
		if seg_m[k3] == 1:
			draw_sheet(ci, fx_fl, K.rndv(seg_a[k3] + rp + Vector2(0, BEAM_Y)), sf)
	# 4) 맞은 잡귀마다 햇살(놋 테두리라 흰 빛줄기 위에서도 읽힌다). 진화 = 금 테 붉은 해 도장.
	for h in _hit_n:
		draw_sheet(ci, fx_ht, K.rndv(_hit_p[h] + rp + Vector2(0, -12)), sf)


## 빛줄기 조각 한 장(렌더 전용). 조각 상자가 무당 몸 상자(hole)에 걸리면 그 칸만 비우고 네 조각으로 그린다 —
## 거울이 무당 반대편 잡귀를 겨누면 판정 폭(Lv8 29px) 흰 띠가 무당 몸을 그대로 덮었다(검토 review_misc_md8, 10 §2 '몸 상자 위를 덮지 않는다').
## 띠는 무당 뒤로 지나가는 것처럼 끊김 없이 이어진다. 몸 상자에 안 걸리면 draw_sheet 그대로(진화 첫 프레임 겹침 포함).
## direct(선분의 둘째 조각부터): draw_sheet 를 거치지 않고 바로 그린다 — 일월명두 조각(판정 폭 34px 이상 칸 = 66~76px)은 64px 를 넘어
## M7 큰 시트 예산(무구당 프레임 20장)에 걸려 첫 빛줄기 하나(320px = 조각 20장+)만 그려지고 나머지 거울·반사 빛줄기가 통째로 빠졌다
## (캡처 misc_evo_irwol). 조각 띠는 한 그림이라 예산 대상이 아니다. 첫 조각은 draw_sheet 로(첫 프레임 겹침·예산 한 칸).
func _beam_tile(ci: CanvasItem, fx_id: StringName, pos: Vector2, t: float, tint: Color, w: float, th: float, hole: Rect2,
		direct: bool = false) -> bool:
	var fx: Dictionary = VfxLib.get_fx(VfxLib.variant(fx_id, w))
	if bool(fx.get("placeholder", true)):
		return false
	var regions: Array = VfxLib.regions_for(fx, th)
	if regions.is_empty():
		return false
	var r0: Rect2 = regions[0]
	var xf: Transform2D = Transform2D(0.0, K.rndv(pos))
	var dst: Rect2 = Rect2(-K.rndv(fx["pivot"]), r0.size)
	var holed: bool = (xf * dst).intersects(hole)
	if not holed and not direct:
		return draw_sheet(ci, fx_id, pos, t, 0, tint, false, w, th)
	var fi: int = int(maxf(t, 0.0) * float(fx["fps"]))
	if fi >= regions.size():
		return false
	var r: Rect2 = regions[fi]
	if holed:
		_draw_holed(ci, fx["texture"], Rect2(dst.position, r.size), r, xf, tint, hole)
	else:
		ci.draw_set_transform_matrix(xf)
		ci.draw_texture_rect_region(fx["texture"], Rect2(dst.position, r.size), r, tint)
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	return true


## 판정 폭(px): 빛줄기 조각 시트 사다리 칸·발자국 폭. (M7: 예전 붓 획 빛 기둥은 뺐다 — 시트 0~2f 가 판정 폭·길이를 그대로
## 꽉 채워 보이고 3~6f 가 1px 심으로 줄며 꺼진다. 붓 가닥이 시트 바깥으로 흩어진 외톨이 선으로 보였다.)
func _beam_w() -> float:
	return maxf(s("width", 0.5), 0.3) * K.UNIT_PX * sqrt(area_mult())


## M2-F 발자국: 거울 = 작은 원, 빛줄기(홀드+후딜+여운) = 판정 폭 선분(M3-G2: 예전 3+단계 px → 판정 폭).
func footprint(fp: TierFx) -> void:
	var t: int = vis_tier()
	var n: int = _mirrors()
	var rp: Vector2 = render_origin() - player_pos()
	for k in n:
		fp.circle(_mirror_pos(k, n) + rp + Vector2(0, BEAM_Y), 9.0, t, col_hi(), TierFx.M_SMALL)
	var sf: float = since_fire()
	var total: float = maxf(0.05, hold_s() + recovery_s() + linger_s())
	if sf > total or seg_n == 0:
		return
	var life: float = 1.0 - sf / total
	var w: float = maxf(3.0, _beam_w())
	for k2 in seg_n:
		fp.seg(seg_a[k2] + rp + Vector2(0, BEAM_Y), seg_c[k2] + rp + Vector2(0, BEAM_Y), w, t, col_hi(), life, false, sf)


## 원샷 시트 겹침(고리 정리 켬일 때): 이 원형의 시트는 전부 M7 1배 그림(판정 크기 사다리·방향 줄)이다 — 진화 ×2 겹침(ff2)을 뺀다.
## ff2 는 첫 2f 를 두 배로 키워 판정의 두 배 자리에 가짜 고리를 그렸다(일월명두 번쩍·햇살 60px 시트가 120px 로). 첫 프레임 1배 가산 겹침(ovl)은 그대로.
func sheet_overlay_mask(_fx_id: StringName) -> int:
	return 1
