class_name ArchTrail
extends WeaponBase
## 원형 trail: 이동 경로 뒤에 설치물 살포(철질려 마름쇠). 소유: combat.
## params: formation(철질려진: 3회 발동마다 무당 둘레 formation_r 에 formation 개 진형), salgi(철질려진: 피해 ×(1+살기/100), 상한 ×2)
## 레벨 필드: dmg, amt(발사당 개수), dur(s), charges(타격 횟수), root(s: 봉박), max_act, hitbox(u)
## 연출(M7 재제작, docs/redesign/10 §5): 뒤로 흩뿌림(착지까지 3틱 동안 손→지점 직선 이동) → 착지 시트(달군 마름쇠 + 판정 반경 고리) →
## 바닥 마름쇠 루프 시트(판정 반경 사다리, 1배) → 밟히면 가시 조임 시트(판정 반경 고리 + 봉박) → 소진 시 부서짐 시트.
## 착지·조임은 잡귀 위 층(draw)에 그려 무리 속에서도 '어디서 물었는지'가 보이고, 쉬는 마름쇠는 바닥 층(draw_ground). 전부 렌더 전용.
const FX_LAND: StringName = &"vfx_cheoljillyeo_land"
const FX_SNAP: StringName = &"vfx_cheoljillyeo_snap"
const FX_BREAK: StringName = &"vfx_cheoljillyeo_break"
const FLY_T: int = 3                       # 손 → 바닥 비행 틱(판정은 착지 뒤부터 — tick() 의 3 과 같다)
const LAND_T: int = 21                     # 착지 시트 7f @20fps = 0.35초(틱)
const SNAP_T: int = 18                     # 조임 시트 6f @20fps = 0.3초(틱)
## M7 재제작 4차(docs/redesign/10): 진화의 새 시트(판정 반경 사다리 11~21px, 1배). 진화 feel 은 원본 무구 feel 위에 덮이므로
## 진화 자기 feel 에 없는 키는 원본 마름쇠·착지·조임·부서짐을 물려받아 철질려진 바닥이 철질려와 똑같이 보였다.
## 철질려진 = 25% 큰 금 능선 마름쇠 + 어두운 붉은 결계 꺾쇠 넷, 착지·조임·부서짐은 금 매듭·금 별. data 진화 feel(또는 params.feel)에
## 같은 키가 있으면 그 값이 먼저 — weapons.json 이 이 키들로 바뀌면 이 표는 같은 값을 넣을 뿐이다. 시트가 없으면(placeholder) 넣지 않는다.
## 착지 7f · 조임 6f @20fps — LAND_T·SNAP_T 그대로.
const M7_FEEL: Dictionary = {
	"evo_cheoljillyeojin": {"fx_prop": &"vfx_cheoljillyeojin_caltrop", "fx_land": &"vfx_cheoljillyeojin_land",
		"fx_hit": &"vfx_cheoljillyeojin_snap", "fx_break": &"vfx_cheoljillyeojin_break"},
}

const MAX_ITEMS: int = 128
var ix: PackedFloat32Array = PackedFloat32Array()
var iy: PackedFloat32Array = PackedFloat32Array()
var ilife: PackedFloat32Array = PackedFloat32Array()
var icharges: PackedInt32Array = PackedInt32Array()
var itick: PackedInt32Array = PackedInt32Array()
var ihit: PackedInt32Array = PackedInt32Array()
var ifrom: PackedVector2Array = PackedVector2Array()
var _head: int = 0
var _q2: PackedInt32Array = PackedInt32Array()
var _form_tick: int = -100000
var _brk_tick: int = -100000                # 부서짐 시트 예산 창 시작(렌더 전용): 6틱에 BRK_CAP 장 — 무리 한가운데 겹쳐 부서질 때 붉은 부스러기 덩어리 방지
var _brk_n: int = 0
const BRK_CAP: int = 3
## 조임 시트 예산(렌더 전용): 6틱에 SNAP_CAP 장. Lv8(마름쇠 11개)이 빽빽한 무리 한가운데 한꺼번에 물면 판정 고리 수십 개가
## 겹쳐 잡귀가 붉은 고리 더미에 묻혔다(검토 review_misc_cj8). 예산 밖 물림은 고리 없이 달군 마름쇠만 위 층에 그린다.
const SNAP_CAP: int = 3
var isnap: PackedByteArray = PackedByteArray()   # 1 = 이번 물림에 조임 시트를 받았다(렌더 전용)
var _snap_tick: int = -100000
var _snap_n: int = 0


func _on_setup() -> void:
	_apply_m7_feel()
	ix.resize(MAX_ITEMS)
	iy.resize(MAX_ITEMS)
	ilife.resize(MAX_ITEMS)
	icharges.resize(MAX_ITEMS)
	itick.resize(MAX_ITEMS)
	ihit.resize(MAX_ITEMS)
	ihit.fill(-100000)
	ifrom.resize(MAX_ITEMS)
	isnap.resize(MAX_ITEMS)
	ilife.fill(0.0)
	_q2.resize(32)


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


## feel 키 시트, 없으면 원본 상수(철질려).
func _fx_or(key: String, fallback: StringName) -> StringName:
	var f: StringName = fx_name(key)
	return f if f != &"" else fallback


func _cap() -> int:
	return clampi(int(s("max_act", 40)), 1, MAX_ITEMS)


func _place(p: Vector2, from: Vector2) -> void:
	var z: int = _head % _cap()
	_head += 1
	ix[z] = p.x
	iy[z] = p.y
	ilife[z] = maxf(s("dur", 6.0), 0.5) * dur_mult()
	icharges[z] = maxi(1, int(s("charges", 3)))
	itick[z] = Game.game_tick
	ifrom[z] = from


func fire() -> void:
	var n: int = clampi(int(s("amt", 2)) + sinjang(), 1, int(s("amt", 2)) + int(limit("amt_cap", 12)))
	var o: Vector2 = player_pos()
	var back: Vector2 = -move_dir()
	for k in n:
		var a: float = Rng.range_s(&"combat", 0.0, TAU)
		var r: float = sqrt(Rng.randf_s(&"combat")) * 1.2 * K.UNIT_PX
		_place(o + back * 1.2 * K.UNIT_PX + Vector2.from_angle(a) * r, o)
	if bool(params.get("formation", false)) and fires_total % 3 == 0:
		var nf: int = maxi(1, int(s("formation", 12)))
		for k2 in nf:
			_place(o + Vector2.from_angle(TAU * float(k2) / float(nf)) * s("formation_r", 3.0) * K.UNIT_PX, o)
		_form_tick = Game.game_tick
		play_fx(fx_name("fx_ring"), o)


func _dmg() -> float:
	var d: float = s("dmg", 4.0)
	if bool(params.get("salgi", false)):
		d *= minf(1.0 + Game.salgi / maxf(1.0, s("salgi_cap", 100.0)), 2.0)
	return d


func tick(dt: float) -> void:
	var em: EnemyManager = enemies()
	var hr: float = maxf(s("hitbox", 0.3), 0.2) * K.UNIT_PX * sqrt(area_mult())
	var root: float = s("root", 0.0)
	for z in MAX_ITEMS:
		if ilife[z] <= 0.0:
			continue
		ilife[z] -= dt
		if em == null or Game.game_tick - itick[z] < 3:
			continue
		var n: int = em.query_circle(Vector2(ix[z], iy[z]), hr, _q2)
		for k in n:
			var i: int = _q2[k]
			if (em.flags[i] & EnemyManager.F_DYING) != 0 or (em.flags[i] & EnemyManager.F_FLYING) != 0:
				continue
			if icharges[z] > 0 and can_hit(i, 0.5):
				deal(i, _dmg(), Vector2.ZERO, 0.0)
				if root > 0.0:
					apply_status(i, &"st_bongbak", root * dur_mult())
				icharges[z] -= 1
				if Game.game_tick - ihit[z] >= SNAP_T:
					isnap[z] = 1 if _snap_grant() else 0     # 조임 중 또 물면 예산을 다시 묻지 않는다(렌더 전용)
				ihit[z] = Game.game_tick
				if icharges[z] <= 0:
					ilife[z] = 0.0
					_break_fx(Vector2(ix[z], iy[z]), hr)
					break


## 소진: 달군 마름쇠가 하얗게 번쩍 → 가시 넷이 튕겨 나가 식는다(판정 반경 사다리, 기준점 = 바닥 판정 중심). 렌더 전용.
func _break_fx(p: Vector2, hr: float) -> void:
	var v: VfxPlayer = Game.vfx as VfxPlayer
	if v == null:
		return
	if Game.game_tick - _brk_tick >= 6:
		_brk_tick = Game.game_tick
		_brk_n = 0
	if _brk_n >= BRK_CAP:
		return
	_brk_n += 1
	v.play(_fx_or("fx_break", FX_BREAK), p, 0.0, 1.0, {"value": hr})


## 조임 시트 칸(렌더 전용): 6틱 창에 SNAP_CAP 장까지.
func _snap_grant() -> bool:
	if Game.game_tick - _snap_tick >= 6:
		_snap_tick = Game.game_tick
		_snap_n = 0
	if _snap_n >= SNAP_CAP:
		return false
	_snap_n += 1
	return true


func _hit_r() -> float:
	return maxf(s("hitbox", 0.3), 0.2) * K.UNIT_PX * sqrt(area_mult())


## 마름쇠 하나가 지금 위 층(착지·조임 시트) 차례인가.
func _top_phase(z: int, now: int) -> bool:
	var age: int = now - itick[z]
	return (age >= FLY_T and age < FLY_T + LAND_T) or (now - ihit[z] >= 0 and now - ihit[z] < SNAP_T)


func draw_ground(ci: CanvasItem) -> void:
	var now: int = Game.anim_tick()
	var at: float = Game.anim_time()
	var fx: StringName = fx_name("fx_prop")
	var hr: float = _hit_r()
	for z in MAX_ITEMS:
		if ilife[z] <= 0.0:
			continue
		if ilife[z] < 0.5 and (now / 3) % 2 == 0:
			continue
		var age: int = now - itick[z]
		if age < FLY_T or _top_phase(z, now):
			continue                                   # 비행·착지·조임은 draw()(잡귀 위)에서
		var p: Vector2 = Vector2(ix[z], iy[z])
		# 쉬는 마름쇠: 판정 반경(hr) 사다리 칸 1배 루프(단계 배율 없음 — 넓이가 커지면 그림이 커진다)
		if not draw_sheet(ci, fx, p, at + float(z) * 0.31, 0, Color.WHITE, true, hr):
			var q: Vector2 = K.rndv(p)
			ci.draw_line(q + Vector2(-2, -2), q + Vector2(2, 2), K.COL_JEOK_HI, 1.0)
			ci.draw_line(q + Vector2(-2, 2), q + Vector2(2, -2), K.COL_JEOK_HI, 1.0)


func draw(ci: CanvasItem) -> void:
	var now: int = Game.anim_tick()
	var at: float = Game.anim_time()
	var fx: StringName = fx_name("fx_prop")
	var fx_snap: StringName = _fx_or("fx_hit", FX_SNAP)
	var fx_land: StringName = _fx_or("fx_land", FX_LAND)
	var hr: float = _hit_r()
	for z in MAX_ITEMS:
		if ilife[z] <= 0.0:
			continue
		var age: int = now - itick[z]
		var p: Vector2 = Vector2(ix[z], iy[z])
		if age < FLY_T:
			# 비행: 손 → 바닥 직선(3틱), 위로 6px 뜬 채 내려앉는다
			var fp: Vector2 = ifrom[z].lerp(p, float(maxi(age, 0)) / float(FLY_T)) + Vector2(0, -6.0 * float(FLY_T - maxi(age, 0)) / float(FLY_T))
			draw_sheet(ci, fx, fp, at + float(z) * 0.31, 0, Color.WHITE, true, hr)
			continue
		var ht: int = now - ihit[z]
		var drawn: bool = false
		if ht >= 0 and ht < SNAP_T and isnap[z] == 1:
			# 밟힘: 판정 반경 고리 + 가시가 안으로 조인다(마름쇠 포함 — 바닥 그림 대신)
			drawn = draw_sheet(ci, fx_snap, p, float(ht) / K.TICK_HZ, 0, Color.WHITE, false, hr)
		if not drawn and age < FLY_T + LAND_T:
			# 착지: 0f 흰 달군 마름쇠 + 판정 반경 고리 → 식으며 바닥 루프로 넘긴다
			drawn = draw_sheet(ci, fx_land, p, float(age - FLY_T) / K.TICK_HZ, 0, Color.WHITE, false, hr)
		if not drawn and _top_phase(z, now):
			draw_sheet(ci, fx, p, at + float(z) * 0.31, 0, Color.WHITE, true, hr)   # 바닥 층이 건너뛴 자리(시트 끝 ~ 틱 끝)
	# 진형 고리: fx_ring 진형 시트(철질려진 = 0f 에 판정 96px 진형 원 + 마름쇠 12개 자리 매듭을 발밑 시전 자리에 그린다)가 있으면
	# 같은 원을 또 긋지 않는다 — 예전 0.3초 붉은 1px 고리는 무당을 따라가 시트 원과 두 겹으로 어긋났다. 시트가 없을 때만.
	var ft: float = float(now - _form_tick) / K.TICK_HZ
	if ft >= 0.0 and ft < 0.3 and bool(VfxLib.get_fx(fx_name("fx_ring")).get("placeholder", true)):
		draw_ring(ci, render_origin(), s("formation_r", 3.0) * K.UNIT_PX, col_hi())


## M2-F 발자국: 깔린 물체마다 작은 원(측정 + 단계 반짝 고리 — 많으면 측정만).
func footprint(fp: TierFx) -> void:
	var t: int = vis_tier()
	var hr: float = _hit_r()
	var n: int = 0
	for z in MAX_ITEMS:
		if ilife[z] <= 0.0:
			continue
		n += 1
		if n <= 16:
			fp.circle(Vector2(ix[z], iy[z]), hr, t, col_hi(), TierFx.M_SMALL)
		else:
			fp.mcircle(Vector2(ix[z], iy[z]), hr)


## 원샷 시트 겹침(고리 정리 켬일 때): 이 원형의 시트는 전부 M7 1배 그림(판정 크기 사다리·방향 줄)이다 — 진화 ×2 겹침(ff2)을 뺀다.
## ff2 는 첫 2f 를 두 배로 키워 판정의 두 배 자리에 가짜 고리를 그렸다(철질려진 착지·조임 판정 고리가 반경 두 배로). 첫 프레임 1배 가산 겹침(ovl)은 그대로.
func sheet_overlay_mask(_fx_id: StringName) -> int:
	return 1
