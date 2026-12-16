class_name ArchMeleeArc
extends WeaponBase
## 원형 melee_arc: 360° 회전 베기(spin) / 전방 부채꼴(cone) / 3갈래 찌르기(prong) / 이동 방향 연타(thrust). 소유: combat.
## params: shape(spin|cone|prong|thrust), pull_pullil(부채: 풀릴 기색은 끌어옴), fan_deg(갈래 전체각, 기본 30)
##   crescents(만월도: 마지막 회전 뒤 반달 검기 waves개) · quake(벽력편곤: 착지 고리 + 정기 비례 피해) · whirls(일월선풍: 회오리 공전 + 끌어오기 돌진)
##   lunge(파진창: 이동 중 창기 잔상 투사체)
## 레벨 필드: dmg, area(u 반경/길이), angle(deg), width(u), kb(u), spins, spin_time, prongs, thrusts, thrust_iv, mark, gusts, back …
## 연출(GAME_FEEL 3.1): 선딜 = 판정 범위 예고(어두운 팔레트 1px) + 손 반짝, 타격 = 시트(4방향, 90° 회전·좌우 반전) + 정수 스미어, 후딜 = 시트 소멸.

const C_SWING: int = 1
const C_CRESCENT: int = 2
const C_BACK: int = 3
const C_THRUST: int = 4
const C_PRONG: int = 5
const C_GUST: int = 6
const C_QUAKE: int = 7

const SW_CAP: int = 12
var sw_tick: PackedInt32Array = PackedInt32Array()
var sw_dir: PackedVector2Array = PackedVector2Array()
var sw_org: PackedVector2Array = PackedVector2Array()
var sw_len: PackedFloat32Array = PackedFloat32Array()
var sw_kind: PackedInt32Array = PackedInt32Array()
var sw_flip: PackedByteArray = PackedByteArray()
var _sw_head: int = 0
var _dir_cnt: PackedInt32Array = PackedInt32Array()
var _whirl_phase: float = 0.0
var _whirl_hit_t: float = 0.0
var _dash_t: float = 0.0
var _dash_from: Vector2 = Vector2.ZERO
var _dash_to: Vector2 = Vector2.ZERO
var _dash_tick: int = -100000
var _spin_n: int = 0
# 파진창(진화, M7): 한 번 쏜 연타의 첫 찌르기 틱 — 2번째부터는 시트 f0(판정 띠 전체 번쩍)을 건너뛴다(0.1초마다 5번 번쩍이던 점멸). 렌더 전용.
var _vol_tick: int = -100000
var _thr_late: bool = false
# 큰 호(후반 보강, 렌더 전용 기록): 한 번에 4마리 이상 베면 54틱에 한 번 바깥 3겹 호 + 검광. 예산은 WeaponManager.moment_grant.
var _ba_tick: int = -100000
var _ba_dir: Vector2 = Vector2.RIGHT
var _ba_r: float = 0.0
# 큰 찌름(크게, 2회차 — 장창·삼지창): 한 줄에 3마리 이상 꿰면 54틱에 한 번 굵은 3겹 획 + 끝 검광. 같은 틱의 다른 갈래도 함께(최대 5).
const BT_CAP: int = 5
var _bt_tick: int = -100000
var _bt_n: int = 0
var _bt_dir: PackedVector2Array = PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
var _bt_len: PackedFloat32Array = PackedFloat32Array([0, 0, 0, 0, 0])
var _bt_org: Vector2 = Vector2.ZERO
# 정예 표식(삼지창, M7): 표식을 건 정예 슬롯·핸들·건 시각(anim) — 수명 내내 머리 위 루프 시트를 직접 그린다(play_fx 는 루프를 못 튼다). 렌더 전용.
const MK_CAP: int = 16
var _mk_slot: PackedInt32Array = PackedInt32Array()
var _mk_h: PackedInt32Array = PackedInt32Array()
var _mk_t0: PackedFloat32Array = PackedFloat32Array()
const PULL_FX_CAP: int = 6               # 부채 끌어오기 바람 올가미: 한 번 부칠 때 최대 수
## M7 재제작 2차(docs/redesign/10): 진화 5종의 새 시트(크기 사다리·방향 줄, 1배). 진화 feel 은 원본 무구 feel 위에 덮이므로
## 진화 자기 feel 에 없는 키는 원본 시트(월도·삼지창·편곤·부채)를 물려받아 그림 ≠ 판정이었다. data 진화 feel(또는 params.feel)에
## 같은 키가 있으면 그 값이 먼저다 — weapons.json 이 이 키들로 바뀌면 이 표는 같은 값을 넣을 뿐이다. 시트가 없으면(placeholder) 넣지 않는다.
const M7_FEEL: Dictionary = {
	"evo_manwoldo": {"fx_cast": &"vfx_manwoldo_spin"},
	"evo_saseulchang": {"fx_cast": &"vfx_saseulchang_thrust"},
	"evo_pajinchang": {"fx_wave": &"vfx_pajinchang_wave"},
	"evo_byeongnyeok_pyeongon": {"fx_cast": &"vfx_byeongnyeok_swing"},
	"evo_irwolseonpung": {"fx_cast": &"vfx_irwolseonpung_gust", "fx_whirl_moon": &"vfx_irwolseonpung_whirl_moon", "fx_gather": &"vfx_irwolseonpung_gather"},
}
## 갈래 시트가 구워 둔 최대 갈래각(도, 15° 간격): 삼지창 ±15°, 사슬창 ±30°(5갈래 전부). 이 각 안의 15° 배수 갈래는 정수 획을 더하지 않는다.
const PRONG_BAKED_DEG: Dictionary = {&"vfx_saseulchang_thrust": 30.0}


func _on_setup() -> void:
	_apply_m7_feel()
	sw_tick.resize(SW_CAP)
	sw_tick.fill(-100000)
	sw_dir.resize(SW_CAP)
	sw_org.resize(SW_CAP)
	sw_len.resize(SW_CAP)
	sw_kind.resize(SW_CAP)
	sw_flip.resize(SW_CAP)
	_dir_cnt.resize(8)
	_mk_slot.resize(MK_CAP)
	_mk_slot.fill(-1)
	_mk_h.resize(MK_CAP)
	_mk_t0.resize(MK_CAP)


## M7_FEEL 을 진화 feel 에 넣는다(진화 자기 feel·params.feel 에 없는 키만, 시트가 있을 때만).
func _apply_m7_feel() -> void:
	if kind == KIND_WEAPON:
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


func _shape() -> String:
	return String(params.get("shape", "cone"))


func _radius() -> float:
	return s("area", 2.0) * K.UNIT_PX * area_mult()


func _dmg() -> float:
	var d: float = s("dmg", 8.0)
	if bool(params.get("quake", false)):
		d += s("hp_scale", 0.0) * Game.hp_max
	if bool(params.get("lunge", false)):
		# 도무 100% 초과분 1%당 +1%(상한 domu_cap)
		d *= 1.0 + clampf((Game.stat(&"stat_domu", 1.0) - 1.0) * s("domu_scale", 1.0), 0.0, s("domu_cap", 0.6))
	return d


func _attack_dir() -> Vector2:
	match _shape():
		"spin":
			return Vector2.RIGHT
		"prong":
			return _best_octant(player_pos(), s("area", 4.0) + 0.5, -1)
	return _face_dir()


## 앞을 베는 무구의 방향 = 걷는 쪽. 신령의 시험에서 신령이 닿는 거리에 있으면 신령 쪽(재설계 M6).
func _face_dir() -> Vector2:
	if boss_first(player_pos(), _radius() + BOSS_REACH_PX, -1) and boss_pt().distance_squared_to(player_pos()) > 1.0:
		return (boss_pt() - player_pos()).normalized()
	return move_dir()


## 신령의 시험: 도는 베기는 사방, 나머지는 벤 쪽에 있어야 닿는다.
func boss_hit_s(ap: Vector2, body_r: float, min_r: float, max_r: float) -> float:
	var rel: Vector2 = ap - player_pos()
	var d: float = rel.length()
	if d - body_r > clampf(_radius(), min_r, max_r):
		return -1.0
	if _shape() == "spin" or d <= body_r:
		return 0.0
	var half: float = deg_to_rad(s("angle", 45.0)) * 0.5 if _shape() == "cone" else PI / 8.0
	return 0.0 if absf(fire_dir.angle_to(rel)) <= half + atan2(body_r, d) else -1.0


## 반경 안 8방위 중 적이 가장 많은 방위(삼지창). skip: 제외할 방위(-1 없음).
func _best_octant(o: Vector2, r_u: float, skip: int) -> Vector2:
	var em: EnemyManager = enemies()
	if em == null:
		return move_dir()
	_dir_cnt.fill(0)
	var n: int = em.query_circle(o, r_u * K.UNIT_PX, _q)
	for k in n:
		var i: int = _q[k]
		if (em.flags[i] & EnemyManager.F_DYING) != 0:
			continue
		var d: Vector2 = em.pos_of(i) - o
		var oc: int = int(roundf(atan2(d.y, d.x) / (PI / 4.0))) & 7
		_dir_cnt[oc] += 1
	if skip < 0 and boss_first(o, r_u * K.UNIT_PX + BOSS_REACH_PX, -1):
		var bd: Vector2 = boss_pt() - o
		_dir_cnt[int(roundf(atan2(bd.y, bd.x) / (PI / 4.0))) & 7] += 100      # 신령이 닿는 거리에 있으면 첫 찌르기는 신령 쪽
	var best: int = -1
	var bc: int = 0
	for k2 in 8:
		if k2 != skip and _dir_cnt[k2] > bc:
			bc = _dir_cnt[k2]
			best = k2
	if best < 0:
		# 헛찌르기도 8방위로 — M7 시트는 8 방향 줄이라 이동 방향(최대 22.5° 어긋남)이면 그림 ≠ 판정이었다(리뷰)
		return _octant(move_dir()) if skip < 0 else Vector2.ZERO
	return Vector2.from_angle(float(best) * PI / 4.0)


## 가장 가까운 8방위 단위 벡터.
static func _octant(v: Vector2) -> Vector2:
	return _snap_dir(v, 8)


## 가장 가까운 n 방위 단위 벡터(M7 방향 시트 줄 수에 판정 방향을 맞춘다 — 그림 = 판정).
static func _snap_dir(v: Vector2, n: int) -> Vector2:
	if v.length_squared() < 0.0001:
		return Vector2.RIGHT
	var st: float = TAU / float(n)
	return Vector2.from_angle(roundf(v.angle() / st) * st)


## M7 방향 시트면 그 줄 수(8·16)로 맞춘 방향, 아니면 그대로.
func _sheet_dir(fx_id: StringName, v: Vector2) -> Vector2:
	if not _is_m7(fx_id):
		return v
	var n: int = int(VfxLib.get_fx(fx_id).get("dirs", 0))
	return _snap_dir(v, n) if n >= 4 else v


func fire() -> void:
	var dir: Vector2 = _attack_dir()
	fire_dir = dir
	match _shape():
		"spin":
			var spins: int = maxi(1, int(s("spins", 1)))
			var extra: int = mini(sinjang(), int(limit("amt_cap", 4)))
			_spin_n = 0
			_swing(C_SWING, dir, 1.0)
			for k in range(1, spins + extra):
				schedule_action(0.15 * float(k), C_SWING, dir, 1.0 if k < spins else 0.6)
			if bool(params.get("crescents", false)):
				schedule_action(0.15 * float(spins + extra - 1) + 0.1, C_CRESCENT, dir, 1.0)
		"prong":
			var th: int = maxi(1, int(s("thrusts", 1)))
			_prong_set(dir, 1.0)
			for k in range(1, th):
				schedule_action(0.2 * float(k), C_PRONG, dir, 1.0)
			# 신장 수 1당 다음으로 적이 많은 방위에 찌르기 1세트(상한 +4)
			var skip: int = int(roundf(atan2(dir.y, dir.x) / (PI / 4.0))) & 7
			for k2 in mini(sinjang(), 4):
				var d2: Vector2 = _best_octant(player_pos(), s("area", 4.0) + 0.5, skip)
				if d2 == Vector2.ZERO:
					break
				schedule_action(0.05 * float(k2 + 1), C_PRONG, d2, 1.0)
		"thrust":
			_vol_tick = Game.game_tick
			var th2: int = maxi(1, int(s("thrusts", 3)))
			var iv: float = maxf(0.05, s("thrust_iv", 0.1))
			for k in th2:
				if k == 0:
					_thrust(dir, 1.0)
				else:
					schedule_action(iv * float(k), C_THRUST, Vector2.ZERO, 1.0)
		_:
			var gusts: int = maxi(1, int(s("gusts", 1)))
			_swing(C_SWING, dir, 1.0)
			for k in range(1, gusts):
				schedule_action(0.25 * float(k), C_GUST, dir, 1.0)
			if s("back", 0.0) > 0.0:
				schedule_action(0.12, C_BACK, -dir, 0.7)
			if bool(params.get("quake", false)):
				schedule_action(0.08, C_QUAKE, dir, 1.0)
			# 편곤: 신장 수 1당 0.2초 뒤 같은 방향 재타격(50%, 상한 +3)
			if not bool(params.get("pull_pullil", false)):
				for k3 in mini(sinjang(), int(limit("amt_cap", 3))):
					schedule_action(0.2 * float(k3 + 1), C_GUST, dir, 0.5)


func _action(code: int, dir: Vector2, mult: float) -> void:
	match code:
		C_SWING, C_GUST, C_BACK:
			_swing(code, dir if dir != Vector2.ZERO else _attack_dir(), mult)
		C_CRESCENT:
			_crescents()
		C_THRUST:
			_thrust(_face_dir(), mult)
		C_PRONG:
			_prong_set(dir, mult)
		C_QUAKE:
			var c: Vector2 = player_pos() + dir * s("ring_offset", 2.0) * K.UNIT_PX
			var r: float = s("ring_r", 2.0) * K.UNIT_PX * area_mult()
			var em: EnemyManager = enemies()
			if em != null:
				var n: int = em.query_circle(c, r, _q)
				for k in n:
					apply_status(_q[k], &"st_gyeongjik", s("ring_stun", 0.6))
			deal_circle(c, r, _dmg() * s("ring_mult", 0.5), 0.6)
			_play_ring_fx(c, r)
			Juice.add_trauma(0.15)


## 벽력편곤 착지 고리(M7): 판정 반경 r(도량·단계 곱한 값) 사다리 칸 — 그림 테 = 판정 원. 렌더 전용.
## 새 시트는 먹 테두리가 있는 일반 블렌드(옛 목록 행은 add) — 사다리 시트면 일반으로 못 박는다. 루프·placeholder 는 원샷 재생기에 넣지 않는다.
func _play_ring_fx(c: Vector2, r: float) -> void:
	var fid: StringName = fx_name("fx_ring")
	var v: VfxPlayer = Game.vfx as VfxPlayer
	if v == null or fid == &"":
		return
	var fx: Dictionary = VfxLib.get_fx(fid)
	if bool(fx.get("loop", false)) or bool(fx.get("placeholder", true)):
		return
	if fx.has("ladder_ids"):
		v.play(fid, c, 0.0, 1.0, {"value": r, "additive": false})
	else:
		v.play(fid, c, 0.0, 1.0, {})


func _record(kind_v: int, o: Vector2, dir: Vector2, ln: float, flip: bool) -> void:
	var k: int = _sw_head % SW_CAP
	_sw_head += 1
	sw_tick[k] = Game.game_tick
	sw_dir[k] = dir
	sw_org[k] = o
	sw_len[k] = ln
	sw_kind[k] = kind_v
	sw_flip[k] = 1 if flip else 0


## 회전·부채꼴 베기 1회.
func _swing(code: int, dir: Vector2, mult: float) -> void:
	var em: EnemyManager = enemies()
	if em == null:
		return
	var origin: Vector2 = player_pos()
	var spin: bool = _shape() == "spin"
	if not spin:
		dir = _sheet_dir(_cone_fx(fx_name("fx_cast")), dir)   # M7 16 방향 줄에 판정 방향을 맞춘다(그림 = 판정, 어긋남 ≤ 11.25° 제거)
	var r: float = _radius()
	var ang: float = s("angle", 90.0)
	if bool(params.get("pull_pullil", false)):
		ang = minf(ang + 15.0 * float(sinjang()), ang + 45.0)
	var half: float = deg_to_rad(ang) * 0.5
	var kb: float = s("kb", 0.0)
	var pull: bool = bool(params.get("pull_pullil", false))
	var n: int = em.query_circle(origin, r, _q)
	var hits: int = 0
	var pulls: int = 0
	for k in n:
		var i: int = _q[k]
		if (em.flags[i] & EnemyManager.F_DYING) != 0:
			continue
		var d: Vector2 = em.pos_of(i) - origin
		if not spin and absf(dir.angle_to(d)) > half and d.length() >= 12.0:
			continue
		if not can_hit(i, 0.0):
			continue
		var kd: Vector2 = d.normalized() if d.length_squared() > 0.01 else dir
		if pull and (em.flags[i] & EnemyManager.F_PULLIL) != 0:
			# 백 무구는 풀릴 기색을 밀지 않는다 — 부채는 0.5u 끌어온다
			deal(i, _dmg(), -kd, minf(0.5, d.length() / K.UNIT_PX), mult, F_PULL)
			if pulls < PULL_FX_CAP:
				pulls += 1
				_play_pull_fx(em, i, origin)
		else:
			deal(i, _dmg(), kd, kb, mult)
		hits += 1
	batch_feedback(hits, dir)
	if hits >= 4 and Game.game_tick - _ba_tick >= 54 and mgr != null:
		if (mgr as WeaponManager).moment_grant(3 if held_weight() == "heavy" else 2, 12, &"big_arc"):
			_ba_tick = Game.game_tick
			_ba_dir = dir
			_ba_r = r
	_spin_n += 1
	_record(code, origin, dir, r, spin and (_spin_n % 2 == 0))
	if code != C_SWING:
		Audio.play_sfx(StringName("sfx_wpn_" + stem), &"SFX", -9.0, 0.08)


## 부채(M7): 끌려오는 풀릴 기색 몸에 바람 올가미(16 방향, 무당 쪽이 +x). 렌더 전용 — 판정·난수 무관.
func _play_pull_fx(em: EnemyManager, i: int, origin: Vector2) -> void:
	var v: VfxPlayer = Game.vfx as VfxPlayer
	if v == null:
		return
	var pid: StringName = fx_name("fx_pull") if feel.has("fx_pull") else &"vfx_buchae_pull"
	var p: Vector2 = em.pos_of(i) + Vector2(0, -roundf(float(em.body_h_of(i)) * 0.5))
	v.play(pid, p, 0.0, 1.0, {"angle": (origin - em.pos_of(i)).angle(), "snap": false})


## 만월도: 반달 검기 waves개 사방 발사.
func _crescents() -> void:
	var pp: ProjectilePool = pool()
	if pp == null:
		return
	var n: int = maxi(1, int(s("waves", 8)))
	var spd: float = s("wave_spd", 9.0) * K.UNIT_PX * speed_mult()
	for k in n:
		var d: Vector2 = Vector2.from_angle(TAU * float(k) / float(n))
		pp.spawn_player(slot, player_pos(), d * spd, s("wave_range", 6.0) * K.UNIT_PX / spd, s("wave_width", 1.0) * 0.5 * K.UNIT_PX, s("wave_dmg", 18.0), int(s("wave_pierce", 2)), false, 1, true)


## 장창 직선 찌르기(관통). 신장 수 1당 ±20° 창 추가(상한 +4).
func _thrust(dir: Vector2, mult: float) -> void:
	_thr_late = kind != KIND_WEAPON and Game.game_tick != _vol_tick
	dir = _sheet_dir(fx_name("fx_cast"), dir)        # M7 16 방향 줄에 판정 방향을 맞춘다(그림 = 판정)
	var extra: int = mini(sinjang(), 4)
	# 덧 창 간격: 20°(옛) → M7 16 방향 시트면 22.5°(한 줄 간격) — 덧 창도 그림 = 판정
	var step: float = 22.5 if _is_m7(fx_name("fx_cast")) else 20.0
	_line_hit(dir, s("area", 4.0) * K.UNIT_PX * area_mult(), s("width", 0.4) * K.UNIT_PX, mult, false)
	for k in extra:
		var sgn: float = 1.0 if k % 2 == 0 else -1.0
		var d2: Vector2 = dir.rotated(deg_to_rad(step * float(k / 2 + 1)) * sgn)
		_line_hit(d2, s("area", 4.0) * K.UNIT_PX * area_mult(), s("width", 0.4) * K.UNIT_PX, mult, false)
	if bool(params.get("lunge", false)) and moving_speed() >= s("run_threshold", 3.5) * K.UNIT_PX * 0.98:
		var pp: ProjectilePool = pool()
		if pp != null:
			var spd: float = s("lunge_spd", 16.0) * K.UNIT_PX * speed_mult()
			pp.spawn_player(slot, player_pos(), dir * spd, s("lunge_range", 8.0) * K.UNIT_PX / spd, 0.4 * K.UNIT_PX, s("lunge_dmg", 10.0), -1, false, 1, true)
	if fires_total > 0:
		Audio.play_sfx(StringName("sfx_wpn_" + stem), &"SFX", -10.0, 0.1)


## 삼지창 3갈래(진화 5갈래) 동시 찌르기 + 정예 표식.
func _prong_set(dir: Vector2, mult: float) -> void:
	var n: int = maxi(1, int(s("prongs", 3)))
	var fan: float = deg_to_rad(float(params.get("fan_deg", 30.0)))
	var ln: float = s("area", 3.5) * K.UNIT_PX * area_mult()
	for k in n:
		var t: float = 0.0 if n == 1 else (float(k) / float(n - 1) - 0.5)
		_line_hit(dir.rotated(fan * t), ln, s("width", 0.5) * K.UNIT_PX, mult, true, false)
	# M7: 시트 한 장이 세 갈래(±15°)를 다 그린다 — 세트마다 가운데 방향으로 1번만 기록(갈래마다 3장 겹치지 않게).
	_record(C_PRONG, player_pos(), dir, ln, false)


## 갈래 k 의 각(라디안, 가운데 기준).
func _prong_ang(k: int, n: int) -> float:
	var t: float = 0.0 if n == 1 else (float(k) / float(n - 1) - 0.5)
	return deg_to_rad(float(params.get("fan_deg", 30.0))) * t


func _line_hit(dir: Vector2, ln: float, width: float, mult: float, mark: bool, rec: bool = true) -> void:
	var em: EnemyManager = enemies()
	if em == null:
		return
	var origin: Vector2 = player_pos()
	var n: int = em.query_circle(origin + dir * ln * 0.5, ln * 0.5 + width, _q)
	var wm: WeaponManager = mgr as WeaponManager
	var hits: int = 0
	for k in n:
		var i: int = _q[k]
		if (em.flags[i] & EnemyManager.F_DYING) != 0:
			continue
		var d: Vector2 = em.pos_of(i) - origin
		var along: float = d.dot(dir)
		if along < -8.0 or along > ln or absf(d.cross(dir)) > width * 0.5 + em.radius[i]:
			continue
		if not can_hit(i, 0.0):
			continue
		deal(i, _dmg(), dir, s("kb", 0.0), mult)
		hits += 1
		if mark and (em.flags[i] & EnemyManager.F_ELITE_PLUS) != 0 and s("mark", 0.0) > 0.0:
			if not wm.is_marked(i):
				# 표식이 붙는 순간 = 잠금 도장(원샷). 그 뒤 수명 내내 draw() 가 루프 시트를 머리 위에 그린다.
				play_fx(_mark_on_id(), em.pos_of(i) + Vector2(0, -float(em.body_h_of(i)) - 4.0))
				_mk_add(i, em.handle_of(i))
			wm.set_mark(i, 5.0 * dur_mult(), s("mark", 0.15))
	batch_feedback(hits, dir)
	if rec:
		_record(C_THRUST, origin, dir, ln, _thr_late and _shape() == "thrust")   # flip = 연타 뒤 찌르기(f0 건너뜀)
	# 큰 찌름 기록(렌더 전용 — 판정·난수 무관). 크게 층에서만 그린다.
	if hits >= 3 and mgr != null and WeaponBase.fx_big():
		if Game.game_tick == _bt_tick:
			if _bt_n < BT_CAP:
				_bt_dir[_bt_n] = dir
				_bt_len[_bt_n] = ln
				_bt_n += 1
		elif Game.game_tick - _bt_tick >= 54 and (mgr as WeaponManager).moment_grant(3 if held_weight() == "heavy" else 2, 10, &"big_thrust"):
			_bt_tick = Game.game_tick
			_bt_org = origin
			_bt_n = 1
			_bt_dir[0] = dir
			_bt_len[0] = ln


## 표식 잠금 도장 id: feel.fx_mark_on, 없으면 fx_mark + "_on"(vfx_samjichang_mark_on).
func _mark_on_id() -> StringName:
	if feel.has("fx_mark_on"):
		return fx_name("fx_mark_on")
	var m: String = String(fx_name("fx_mark"))
	return StringName(m + "_on") if m != "" else &""


## 표식 건 정예 기록(렌더 전용). 같은 슬롯이면 갱신, 아니면 빈 칸·끝난 칸에.
func _mk_add(i: int, h: int) -> void:
	var wm: WeaponManager = mgr as WeaponManager
	var free: int = -1
	for k in MK_CAP:
		if _mk_slot[k] == i:
			free = k
			break
		if free < 0 and (_mk_slot[k] < 0 or wm == null or not wm.is_marked(_mk_slot[k])):
			free = k
	if free < 0:
		return
	_mk_slot[free] = i
	_mk_h[free] = h
	_mk_t0[free] = Game.anim_time()


## 표식 루프(M7): 표식 수명 내내 정예 머리 위(몸 높이 + 4)에 부적 루프 시트. 잠금 도장이 끝난 뒤부터.
func _draw_marks(ci: CanvasItem) -> void:
	var fx: StringName = fx_name("fx_mark")
	if fx == &"":
		return
	var wm: WeaponManager = mgr as WeaponManager
	var em: EnemyManager = enemies()
	if wm == null or em == null:
		return
	var on_t: float = float(VfxLib.get_fx(_mark_on_id()).get("total", 0.0))
	var now_t: float = Game.anim_time()
	for k in MK_CAP:
		var i: int = _mk_slot[k]
		if i < 0:
			continue
		if em.handle_of(i) != _mk_h[k] or not wm.is_marked(i) or not em.is_alive(i):
			_mk_slot[k] = -1
			continue
		var age: float = now_t - _mk_t0[k] - on_t
		if age < 0.0:
			continue
		draw_sheet(ci, fx, K.rndv(em.pos_of(i) + Vector2(0, -float(em.body_h_of(i)) - 4.0)), age, 0, Color.WHITE, true)


func tick(dt: float) -> void:
	if not bool(params.get("whirls", false)):
		return
	# 일월선풍: 일·월 회오리 공전 + 4초마다 풀릴 기색 무리 끌어오기
	_whirl_phase += 2.2 * dt
	_whirl_hit_t -= dt
	if _whirl_hit_t <= 0.0:
		_whirl_hit_t = maxf(0.1, s("whirl_tick", 0.25))
		var nw: int = maxi(1, int(s("whirl", 2)))
		for k in nw:
			deal_circle(_whirl_pos(k, nw), s("whirl_r", 1.2) * K.UNIT_PX * area_mult(), s("whirl_dmg", 8.0), 0.0, s("whirl_tick", 0.25) * 0.9)
	_dash_t -= dt
	if _dash_t <= 0.0:
		_dash_t = s("dash_every", 4.0)
		_pull_cluster()


func _whirl_pos(k: int, n: int) -> Vector2:
	return player_pos() + Vector2.from_angle(_whirl_phase + TAU * float(k) / float(n)) * s("orbit_r", 3.0) * K.UNIT_PX


func _pull_cluster() -> void:
	var em: EnemyManager = enemies()
	if em == null:
		return
	var o: Vector2 = player_pos()
	var n: int = em.query_circle(o, 8.0 * K.UNIT_PX, _q)
	var best: int = -1
	var best_c: int = 0
	var step: int = maxi(1, n / 12)
	for k in range(0, n, step):
		var i: int = _q[k]
		if (em.flags[i] & EnemyManager.F_PULLIL) == 0:
			continue
		var c: int = 0
		var p: Vector2 = em.pos_of(i)
		for k2 in n:
			var j: int = _q[k2]
			if (em.flags[j] & EnemyManager.F_PULLIL) != 0 and em.pos_of(j).distance_squared_to(p) <= 9.0 * K.UNIT_PX * K.UNIT_PX:
				c += 1
		if c > best_c:
			best_c = c
			best = i
	if best < 0:
		return
	var center: Vector2 = em.pos_of(best)
	var pr: float = s("pull_r", 3.0) * K.UNIT_PX
	for k3 in n:
		var j2: int = _q[k3]
		if (em.flags[j2] & EnemyManager.F_PULLIL) == 0 or em.pos_of(j2).distance_to(center) > pr:
			continue
		var to: Vector2 = o - em.pos_of(j2)
		deal(j2, 1.0, to.normalized(), minf(2.5, to.length() / K.UNIT_PX * 0.7), 1.0, F_PULL | F_NO_SFX)
	_dash_from = o
	_dash_to = center
	_dash_tick = Game.game_tick
	_play_gather_fx(center, o)


## 일월선풍 무리 올가미(M7, 렌더 전용): 끌어온 무리 중심에 끌어오기 반경(pull_r, area_mult 없음 — 판정과 같은 값) 고리 +
## 무당 쪽(+x) 깔때기. 16 방향 줄. 시트가 없으면 아무것도 하지 않는다(10틱 점선은 그대로).
func _play_gather_fx(center: Vector2, o: Vector2) -> void:
	var fid: StringName = fx_name("fx_gather")
	var v: VfxPlayer = Game.vfx as VfxPlayer
	if v == null or fid == &"" or bool(VfxLib.get_fx(fid).get("placeholder", true)):
		return
	var ang: float = (o - center).angle() if o.distance_squared_to(center) > 1.0 else 0.0
	v.play(fid, center, 0.0, 1.0, {"angle": ang, "snap": false, "additive": false})


# ─── 연출 ────────────────────────────────────────────────────────────

## 보조탄(tag 1): 만월도 반달 검기(시트) / 파진창 창기 잔상(절차적 창날).
func proj_visual(tag: int) -> Dictionary:
	# 검기·창기(design/19 §5.3 만월도·파진창): 한지 심 + 잔상 2(내 탄 60개·군중이면 끔은 풀이 본다)
	if tag == 1 and _is_m7(fx_name("fx_wave")):
		# M7(만월도 반달·파진창 창기): 16 방향 줄 시트를 1배로 — 풀이 속도 각도로 줄을 고르고 심·잔상은 끈다(시트가 제 꼬리를 그린다).
		# vis_r_px = 판정 반경(검기 wave_width/2 · 창기 0.4u — area_mult 와 무관, _crescents·_thrust 의 spawn 반경과 같은 값).
		var vr: float = s("wave_width", 1.0) * 0.5 * K.UNIT_PX if bool(params.get("crescents", false)) else 0.4 * K.UNIT_PX
		return {"fx": fx_name("fx_wave"), "orient": &"dir16", "vis_r_px": roundi(vr), "core_len": 0, "ghosts": 0, "ghost_col": K.COL_HANJI}
	if tag == 1 and fx_name("fx_wave") != &"":
		return {"fx": fx_name("fx_wave"), "orient": &"dir4", "core_len": 10, "ghosts": 2, "ghost_col": K.COL_HANJI}   # M3 반복 2: 잔상은 한지(붉음은 탄 그림만)
	if tag == 1:
		return {"orient": &"dir4", "core_len": 12, "ghosts": 2, "ghost_col": K.COL_HANJI}
	return super.proj_visual(tag)


func projectile_texture() -> Texture2D:
	if _proc_tex == null:
		_proc_tex = make_blade_texture(20, 5)
	return _proc_tex


func draw(ci: CanvasItem) -> void:
	var now: int = Game.anim_tick()
	var o: Vector2 = render_origin()
	var body: Vector2 = o + Vector2(0, -14)
	# 선딜: 판정 범위 예고(어두운 팔레트, 2틱 점멸) + 손 반짝
	var wp: float = windup_prog()
	if wp >= 0.0:
		var pd: Vector2 = _attack_dir()
		draw_windup_hand(ci, -pd if _shape() == "spin" else pd)
		var c: Color = col_dk()
		if (now / 2) % 2 == 0 or wp > 0.6:
			var r: float = _radius()
			match _shape():
				"spin":
					draw_ring(ci, o, r * (0.6 + 0.4 * wp), c)
				"cone":
					var half: float = deg_to_rad(_cone_deg()) * 0.5
					var a: float = pd.angle()
					ci.draw_arc(K.rndv(o), roundf(r), a - half, a + half, 16, c, 1.0)
				_:
					var ln: float = s("area", 4.0) * K.UNIT_PX * area_mult() * wp
					_stroke(ci, body, pd, ln, c, K.COL_HEUK, 1)
	# 타격·후딜 기록
	for k in SW_CAP:
		var age: float = float(now - sw_tick[k]) / K.TICK_HZ
		if age < 0.0 or age > 0.6:
			continue
		var d: Vector2 = sw_dir[k]
		var org: Vector2 = o if _shape() != "thrust" else K.rndv(sw_org[k] - player_pos() + o)
		match sw_kind[k]:
			C_THRUST:
				var a0: float = age
				if sw_flip[k] == 1 and _is_m7(fx_name("fx_cast")):
					a0 += 1.0 / maxf(1.0, sheet_fps(fx_name("fx_cast")))   # 연타 2번째부터 f1(창·나선)부터 — 첫 찌르기만 판정 띠 번쩍
				_draw_thrust(ci, org, d, sw_len[k], a0)
			C_PRONG:
				_draw_prong(ci, org, d, sw_len[k], age)
			_:
				_draw_swing(ci, body, d, sw_len[k], age, sw_flip[k] == 1, sw_kind[k] == C_BACK)
	# 일월선풍 회오리·끌어오기
	if bool(params.get("whirls", false)):
		var nw: int = maxi(1, int(s("whirl", 2)))
		var wfx: StringName = fx_name("fx_whirl")
		if _is_m7(wfx):
			# M7: 회오리 판정 원 중심(= _whirl_pos, -8 없음)에 판정 반경(deal_circle 과 같은 값) 사다리 칸을 1배로, 루프 시트라 수명 내내.
			# 짝수 = 해(日), 홀수 = 달(月) 회오리(fx_whirl_moon 이 있을 때).
			var wr: float = s("whirl_r", 1.2) * K.UNIT_PX * area_mult()
			var moon: StringName = fx_name("fx_whirl_moon")
			for k2 in nw:
				var wc: Vector2 = K.rndv(_whirl_pos(k2, nw) - player_pos() + o)
				var wid: StringName = moon if (k2 % 2 == 1 and _is_m7(moon)) else wfx
				if not draw_sheet(ci, wid, wc, Game.anim_time() + float(k2) * 0.2, 0, Color.WHITE, true, wr):
					draw_ring(ci, wc, wr, K.COL_HANJI)
		else:
			for k2 in nw:
				var wp2: Vector2 = _whirl_pos(k2, nw) - player_pos() + o + Vector2(0, -8)
				if not draw_sheet_t(ci, wfx, wp2, Game.anim_time() + float(k2) * 0.2, 0, Color.WHITE, false, tier_scale()):
					draw_ring(ci, wp2, 8.0, K.COL_HANJI)
		if now - _dash_tick < 10:
			_stroke(ci, _dash_to, (_dash_from - _dash_to).normalized(), _dash_from.distance_to(_dash_to), K.COL_HANJI, K.COL_HANJI_DK, 1)
	if s("mark", 0.0) > 0.0:
		_draw_marks(ci)
	_draw_big_arc(ci, o, now)


## 큰 호 12틱(후반 보강): 0~1틱 r+3 3겹(먹 · jk-hi(흰 무구 한지_dk) · 한지) — spin 은 8방위 6px 한지 검광, cone 은 a±half 호만.
## 2~3틱 r+6 1px 한지_dk. 고리·호·검광은 RingBatch(색마다 1번). 무당 몸 상자 안 선분은 버린다.
func _draw_big_arc(ci: CanvasItem, o: Vector2, now: int) -> void:
	var rb: RingBatch = ring_batch(ci)
	if rb == null:
		return
	# M7 시트(크기 사다리)는 첫 프레임이 판정 원·부채꼴·창 길이 그 자체 — 바깥 r+3~20 에 겹 호·검광을 더 그리면
	# '그림 끝 = 판정 끝'이 깨진다(캡처 melee_woldo_l1: 금 원 바깥 붉은 2겹 + 8방위 검광). 옛 시트일 때만 그린다.
	if _is_m7(fx_name("fx_cast")):
		return
	if fx_big():
		_draw_big_arc_big(rb, o, now - _ba_tick)
		_draw_big_thrust(rb, o, now - _bt_tick)
		return
	var age: int = now - _ba_tick
	if age < 0 or age > 3:
		return
	var spin: bool = _shape() == "spin"
	var c: Vector2 = o                           # 판정 중심 = 발(부채꼴 꼭짓점도 발 — M7 시트와 같은 자리)
	var hole: Rect2 = body_hole()
	var a0: float = 0.0
	var a1: float = TAU
	if not spin:
		var half: float = deg_to_rad(_cone_deg()) * 0.5
		a0 = _ba_dir.angle() - half
		a1 = _ba_dir.angle() + half
	var rr: float = roundf(_ba_r)
	if age <= 1:
		var mid: Color = K.COL_JEOK_HI if is_red() else K.COL_HANJI_DK
		rb.arc(c, rr + 4.0, a0, a1, 48, COL_RING_INK, false, hole, true)
		rb.arc(c, rr + 3.0, a0, a1, 48, mid, false, hole)
		rb.arc(c, rr + 2.0, a0, a1, 48, K.COL_HANJI, false, hole)
		if spin:
			var gl: PackedVector2Array = PackedVector2Array()
			var cc: Vector2 = K.rndv(c)
			for k in 8:
				var d: Vector2 = Vector2.from_angle(TAU * float(k) / 8.0 + float(_spin_n % 2) * PI / 8.0)
				gl.append(K.rndv(cc + d * (rr + 5.0)))
				gl.append(K.rndv(cc + d * (rr + 11.0)))
			rb.lines(RingBatch._clip(gl, hole), K.COL_HANJI)
	else:
		rb.arc(c, rr + 6.0, a0, a1, 48, K.COL_HANJI_DK, false, hole)


## 큰 호(크게, 2회차) 6틱: 0~1틱 반경 r+4 에 5px 호(먹 5 · jk-hi 3(흰 무구 한지_dk) · 한지 1 심) →
## 1~4틱 r+8 한지 1px(바깥 먹) → 검광 8방위(cone 은 호 안쪽 방위만) 10px: 1~2틱 2px(먹 4 받침), 3틱 1px. RingBatch, 몸 상자 구멍.
func _draw_big_arc_big(rb: RingBatch, o: Vector2, age: int) -> void:
	if age < 0 or age > 4:
		return
	var spin: bool = _shape() == "spin"
	var c: Vector2 = K.rndv(o)
	var hole: Rect2 = body_hole()
	var a0: float = 0.0
	var a1: float = TAU
	if not spin:
		var half: float = deg_to_rad(_cone_deg()) * 0.5
		a0 = _ba_dir.angle() - half
		a1 = _ba_dir.angle() + half
	var rr: float = roundf(_ba_r)
	var seg: int = 64 if spin else 40
	if age <= 1:
		var mid: Color = K.COL_JEOK_HI if is_red() else K.COL_HANJI_DK
		rb.ink_lines(RingBatch.arc_pts(c, rr + 4.0, a0, a1, seg), 5, hole, 0.0)
		rb.arc(c, rr + 4.0, a0, a1, seg, mid, false, hole, false, 3.0)
		rb.top_lines(RingBatch.arc_pts(c, rr + 4.0, a0, a1, seg), K.COL_HANJI, hole)   # 한지 심은 윗겹(색 칸 순서와 무관하게 위)
	if age >= 1 and (not ring_tidy() or rt_num("arc_outer", 0.0) > 0.0):   # 고리 정리(4회차): r+8 1px 겹은 뺀다(같은 무구 2겹)
		rb.arc(c, rr + 8.0, a0, a1, seg, K.COL_HANJI, true, hole)
	if age >= 1 and age <= 3:
		var gl: PackedVector2Array = PackedVector2Array()
		var rot: float = float(_spin_n % 2) * PI / 8.0
		for k in 8:
			var ang: float = TAU * float(k) / 8.0 + rot
			if not spin:
				ang = _ba_dir.angle() + PI / 4.0 * (float(k) - 3.5) * 0.5
				if ang < a0 - 0.01 or ang > a1 + 0.01:
					continue
			var d: Vector2 = Vector2.from_angle(ang)
			gl.append(K.rndv(c + d * (rr + 10.0)))
			gl.append(K.rndv(c + d * (rr + 20.0)))
		if age <= 2:
			rb.ink_lines(gl, 4, hole)
			rb.lines(gl, K.COL_HANJI, 2.0, hole)
		else:
			rb.lines(RingBatch.half(gl), K.COL_HANJI, 1.0, hole)


## 큰 찌름(크게, 2회차) 5틱: 0~2틱 손(몸 −14)에서 끝+4 까지 5px 획(먹 5 · 무구색 3 · 한지 1 심) → 1~4틱 끝에 8방위 검광(가로세로 10px, 대각 6px; 1~3틱 2px).
func _draw_big_thrust(rb: RingBatch, o: Vector2, age: int) -> void:
	if age < 0 or age > 4 or _bt_n <= 0:
		return
	var hole: Rect2 = body_hole()
	var org: Vector2 = K.rndv(_bt_org - player_pos() + o) + Vector2(0, -14)
	var mid: Color = K.COL_JEOK_HI if is_red() else K.COL_HANJI_DK
	var body: PackedVector2Array = PackedVector2Array()
	var star: PackedVector2Array = PackedVector2Array()
	for k in _bt_n:
		var d: Vector2 = _bt_dir[k].normalized()
		var tip: Vector2 = K.rndv(org + d * (_bt_len[k] + 4.0))
		# 시작점은 무당 몸 상자(먹 굵기만큼 넓힘) 밖으로 — 선분 하나라 끝점이 상자 안이면 통째로 잘렸다
		var hg: Rect2 = hole.grow(4.0)
		var s0: float = 10.0
		while s0 < _bt_len[k] and hg.has_point(org + d * s0):
			s0 += 2.0
		body.append(K.rndv(org + d * s0))
		body.append(tip)
		for m in 8:
			var sd: Vector2 = Vector2.from_angle(d.angle() + PI / 4.0 * float(m))
			var l2: float = 10.0 if m % 2 == 0 else 6.0
			star.append(K.rndv(tip + sd * 3.0))
			star.append(K.rndv(tip + sd * (3.0 + l2)))
	if age <= 2:
		var bh: PackedVector2Array = RingBatch.half(body)    # 홀수 굵기(5·3·1)는 반 픽셀 옮겨 화소 줄에 맞춘다
		rb.ink_lines(bh, 5, hole, 1.0)
		rb.lines(bh, mid, 3.0, hole)
		rb.top_lines(bh, K.COL_HANJI, hole)
	if age >= 1:
		if age <= 3:
			rb.ink_lines(star, 4, hole)
			rb.lines(star, K.COL_HANJI, 2.0, hole)
		else:
			rb.lines(RingBatch.half(star), K.COL_HANJI, 1.0, hole)


func _draw_swing(ci: CanvasItem, body: Vector2, d: Vector2, r: float, age: float, flip: bool, back: bool) -> void:
	var hold: float = hold_s()
	var fx: StringName = fx_name("fx_cast")
	var feet: Vector2 = body + Vector2(0, 14)    # 판정 중심(player_pos) = 발
	if _shape() == "spin":
		# M7: 판정 원 중심(발)에 판정 반경 r 크기 사다리 칸을 1배로. 첫 프레임이 판정 원 전체(금 2px)라 따로 그리는 판정 원은 시트가 없을 때만.
		var m7s: bool = _is_m7(fx)
		if not draw_sheet(ci, fx, feet, age, 2 if flip else 0, Color.WHITE, false, r):
			if not m7s and age < hold + recovery_s():
				draw_ring(ci, feet, r, col_main(), 2.0)
		# 판정 원(옛 시트): 타격 홀드 동안 2px 테(바깥 jk-hi + 안 한지, 먹 받침 — design/19 §5.2 A ③).
		if not m7s and age < hold:
			_judge_arc(ci, feet, r, 0.0, TAU, 48)
		return
	# 부채꼴(M7): 꼭짓점 = 발, 판정 반경 r 사다리 칸 · 16 방향 줄 · 판정 각에 가장 가까운 각 변형(_a120/_a150). 회전·배율 없음.
	var half: float = deg_to_rad(_cone_deg()) * 0.5
	var a: float = d.angle()
	var gid: StringName = _cone_fx(fx)
	var m7: bool = _is_m7(gid)
	var drew: bool
	if m7:
		drew = draw_sheet(ci, gid, feet, age, 0, Color.WHITE, false, r, a)
	else:
		drew = draw_sheet_t(ci, fx, body + K.rndv(K.dir8(d) * 6.0), age, dir4_of(d), Color.WHITE, false, tier_scale_half())
	if m7:
		return                                   # 시트 첫 프레임 = 판정 부채꼴 테두리·양 변(정확한 각·반경) — 따로 그리는 호는 겹칠 뿐
	if not drew and age < hold + recovery_s():
		ci.draw_arc(K.rndv(feet), roundf(r), a - half, a + half, 18, col_main(), 3.0)
	# 판정 호(옛 시트, design/19 §5.2 A ②③): 타격 1f 는 한지 2px, 그 뒤 홀드 동안 2px(바깥 jk-hi + 안 한지) + 먹 1px 받침
	if age < maxf(hold, 0.05) and not back:
		if age < 0.034:
			var rb0: RingBatch = ring_batch(ci)
			if rb0 != null:
				rb0.arc(feet, roundf(r), a - half, a + half, 24, K.COL_HANJI, true, Rect2(), false, 2.0)   # ② 첫 프레임 군중도 2px
			else:
				ci.draw_arc(K.rndv(feet), roundf(r) + 1.5, a - half, a + half, 24, COL_RING_INK, 1.0)
				ci.draw_arc(K.rndv(feet), roundf(r) + 0.5, a - half, a + half, 24, K.COL_HANJI, 2.0)
		else:
			_judge_arc(ci, feet, r, a - half, a + half, 24)


## 원샷 시트 겹침(고리 정리 켬일 때): M7 시트(사다리 칸·방향 줄)는 ×2 겹침(ff2)을 뺀다 — 1배 그림을 두 배로 키워
## 판정 원 바깥(만월도 r·2 의 흐린 금 고리·큰 날 조각)에 그렸다(캡처 melee_evo_mw f57·f59, docs/redesign/10 §2 '배율 금지', §6-1 '그림 끝 = 판정 끝').
## 첫 프레임 1배 가산 겹침(ovl)은 그대로 — 뜨거운 첫 프레임.
var _ovm_cache: Dictionary = {}


func sheet_overlay_mask(fx_id: StringName) -> int:
	var c: Variant = _ovm_cache.get(fx_id, null)
	if c != null:
		return int(c)
	var m: int = 3
	if _is_m7(_ladder_base(fx_id)):
		# 흰 무구 진화(일월선풍 돌풍) M7 시트: 첫 프레임이 이미 연금·한지 부채살이 번갈아 가는 가장 밝은 그림이다.
		# 1배 가산 겹침까지 얹으면 한지(210,193,156)·연금(255,241,184)이 둘 다 (255,242~248,158~185)로 포화돼
		# 부채살·해·달이 사라진 납작한 노란 판이 됐다(캡처 review2_melee_iw f56~58). 붉은 진화는 첫 프레임 겹침을 그대로 둔다.
		m = 1 if is_red() else 0
	_ovm_cache[fx_id] = m
	return m


## 사다리 칸 id(…_r131 · …_len266)면 바탕 id, 아니면 그대로.
static func _ladder_base(fx_id: StringName) -> StringName:
	var sid: String = String(fx_id)
	var cut: int = sid.rfind("_")
	if cut > 0:
		var tail: String = sid.substr(cut + 1)
		var num: String = tail.trim_prefix("len").trim_prefix("r")
		if num != tail and num.is_valid_int():
			return StringName(sid.substr(0, cut))
	return fx_id


## M7 재제작 시트인가(크기 사다리 또는 방향 줄). get_fx 는 캐시.
func _is_m7(fx_id: StringName) -> bool:
	if fx_id == &"":
		return false
	var fx: Dictionary = VfxLib.get_fx(fx_id)
	return not bool(fx.get("placeholder", true)) and (fx.has("ladder_ids") or fx.has("dir_rows"))


## 부채꼴 판정 전체각(도) — _swing 과 같은 값(부채: 신장 1당 +15°, 상한 +45°). 렌더 전용.
func _cone_deg() -> float:
	var ang: float = s("angle", 90.0)
	if bool(params.get("pull_pullil", false)):
		ang = minf(ang + 15.0 * float(sinjang()), ang + 45.0)
	return ang


var _cone_key: String = ""
var _cone_id: StringName = &""


## 부채꼴 시트 각 변형: 기본 시트(부채 90°, 편곤 150°) · _a120 · _a150 중 판정 각에 가장 가까운 것(있는 것만).
func _cone_fx(fx: StringName) -> StringName:
	var deg: float = _cone_deg()
	var key: String = "%s@%d" % [fx, roundi(deg)]
	if key == _cone_key:
		return _cone_id
	var base_deg: float = float(params.get("sheet_deg", 90.0 if bool(params.get("pull_pullil", false)) else 150.0))
	var best: StringName = fx
	var bd: float = absf(deg - base_deg)
	for v: Array in [["_a120", 120.0], ["_a150", 150.0]]:
		var vid: StringName = StringName(String(fx) + String(v[0]))
		if absf(deg - float(v[1])) < bd and not bool(VfxLib.get_fx(vid).get("placeholder", true)):
			bd = absf(deg - float(v[1]))
			best = vid
	_cone_key = key
	_cone_id = best
	return best


## 판정 호 2px: 먹 받침(바깥 1px) → jk-hi(바깥, 흰 무구는 한지) → 한지(안). 먹 받침은 늘 — 군중이면 안쪽 먹(rr−2)도 더한다
## (후반 무리 속에서 2색 호가 잡귀 테와 섞였다). 묶음 경로(RingBatch)면 색마다 1번에 그린다.
func _judge_arc(ci: CanvasItem, c: Vector2, r: float, a0: float, a1: float, seg: int) -> void:
	var cc: Vector2 = K.rndv(c)
	var rr: float = roundf(r)
	var outer: Color = K.COL_JEOK_HI if is_red() else K.COL_HANJI
	var crowd: bool = fx_crowd()
	var rb: RingBatch = ring_batch(ci)
	if rb != null:
		rb.arc(cc, rr, a0, a1, seg, outer, true)
		rb.arc(cc, rr - 1.0, a0, a1, seg, K.COL_HANJI)
		if crowd:
			rb.arc(cc, rr - 2.0, a0, a1, seg, COL_RING_INK, false, Rect2(), true)
		return
	ci.draw_arc(cc, rr + 1.0, a0, a1, seg, COL_RING_INK, 1.0)
	ci.draw_arc(cc, rr, a0, a1, seg, outer, 1.0)
	ci.draw_arc(cc, rr - 1.0, a0, a1, seg, K.COL_HANJI, 1.0)
	if crowd:
		ci.draw_arc(cc, rr - 2.0, a0, a1, seg, COL_RING_INK, 1.0)


func _draw_thrust(ci: CanvasItem, org: Vector2, d: Vector2, ln: float, age: float) -> void:
	var hand: Vector2 = org + Vector2(0, -14)
	var fx: StringName = fx_name("fx_cast")
	if _is_m7(fx):
		# M7(장창): 피벗 = 판정 선분 가운데(손 + d·ln/2), 판정 길이 사다리 칸 · 16 방향 줄. 창끝 = 판정 끝. 시트가 끝나면 끝.
		# 피벗이 무당에서 멀어 draw_sheet 의 자동 구멍(피벗 20px 안)이 안 걸린다 — 몸 상자 구멍을 직접 넘겨 창 자루가 무당 몸을 덮지 않게.
		draw_sheet(ci, fx, K.rndv(hand + d * ln * 0.5), age, 0, Color.WHITE, false, ln, d.angle(), tidy_hole())
		return
	if age > hold_s() + recovery_s():
		return
	# 옛 시트(파진창 등): 축 정렬(±12°)이면 4방향 시트, 아니면 정수 획
	var a: float = rad_to_deg(d.angle())
	var off: float = absf(wrapf(a, -45.0, 45.0))
	var drew: bool = false
	if off < 12.0:
		drew = draw_sheet_t(ci, fx, hand, age, dir4_of(d), Color.WHITE, false, tier_scale_half())
	if not drew:
		_thrust_stroke(ci, hand, d, ln, age)


## 정수 획 찌르기(시트가 없거나 시트가 그리지 않는 갈래): 홀드 동안 뻗고 후딜 동안 줄어든다.
## total > 0: 그 길이(초)까지 남긴다(M7 시트와 같이 사라지게) — 홀드 뒤 남은 시간 동안 줄어든다.
## RingBatch 경로: 먹 4px 받침 + 무구색 2px(정수 중심 1px draw_line 은 꼭짓점 맞춤에서 사라졌다 — 캡처 melee_saseul). 시작점은 무당 몸 상자 밖.
func _thrust_stroke(ci: CanvasItem, hand: Vector2, d: Vector2, ln: float, age: float, total: float = -1.0) -> void:
	var hold: float = hold_s()
	var rec: float = maxf(recovery_s(), total - hold) if total > 0.0 else recovery_s()
	if age > hold + rec:
		return
	var ext: float = clampf(age / 0.05, 0.0, 1.0) if age < hold else clampf(1.0 - (age - hold) / maxf(0.01, rec), 0.0, 1.0)
	var l1: float = roundf(ln * ext)
	var rb: RingBatch = ring_batch(ci)
	if rb == null:
		_stroke(ci, hand, d, l1, col_main(), col_dk(), 2)
	else:
		var hole: Rect2 = body_hole()
		var hg: Rect2 = hole.grow(3.0)
		var s0: float = 6.0
		while s0 < l1 and hg.has_point(hand + d * s0):
			s0 += 2.0
		if s0 < l1:
			var pts: PackedVector2Array = PackedVector2Array([K.rndv(hand + d * s0), K.rndv(hand + d * l1)])
			rb.ink_lines(pts, 4, hole)
			rb.lines(pts, col_main(), 2.0, hole)
	if age < hold:
		var tip: Vector2 = K.rndv(hand + d * l1)
		ci.draw_rect(Rect2(tip - Vector2(1, 1), Vector2(3, 3)), K.COL_HANJI)


## 삼지창 한 세트(M7): 손(피벗)에서 세 갈래(±15°)가 구워진 시트 1장 — 판정 길이 사다리 칸 · 8 방향 줄(세트 방향은 늘 8방위).
## 시트에 없는 갈래(삼지창 시트일 때 ±7.5°·±30° 등)는 정수 획으로 더한다. 사슬창 시트(PRONG_BAKED_DEG)는 5갈래 ±30° 를 다 그렸다.
func _draw_prong(ci: CanvasItem, org: Vector2, d: Vector2, ln: float, age: float) -> void:
	var hand: Vector2 = org + Vector2(0, -14)
	var fx: StringName = fx_name("fx_cast")
	var n: int = maxi(1, int(s("prongs", 3)))
	var m7: bool = _is_m7(fx)
	var tot: float = -1.0
	var baked: float = deg_to_rad(float(PRONG_BAKED_DEG.get(fx, 15.0))) + 0.02
	if m7:
		draw_sheet(ci, fx, hand, age, 0, Color.WHITE, false, ln, d.angle())
		tot = float(VfxLib.get_fx(VfxLib.variant(fx, ln)).get("total", 0.0))   # 덧 갈래 획도 시트만큼 남는다
	for k in n:
		var pa: float = _prong_ang(k, n)
		var st15: float = absf(pa) / (PI / 12.0)
		if m7 and absf(pa) <= baked and absf(st15 - roundf(st15)) * (PI / 12.0) < 0.02:
			continue                             # 시트가 그린 갈래(15° 배수 — 삼지창 0°·±15°, 사슬창 0°·±15°·±30°)
		if m7:
			_thrust_stroke(ci, hand, d.rotated(pa), ln, age, tot)
		else:
			_draw_thrust(ci, org, d.rotated(pa), ln, age)


## 정수 픽셀 획(Bresenham 대신 반올림 스텝): 코어 c, 가장자리 edge, 굵기 w(1|2).
func _stroke(ci: CanvasItem, from: Vector2, d: Vector2, ln: float, c: Color, edge: Color, w: int) -> void:
	if ln < 1.0:
		return
	var perp: Vector2 = Vector2(0, 1) if absf(d.x) >= absf(d.y) else Vector2(1, 0)
	var a: Vector2 = K.rndv(from)
	var e: Vector2 = K.rndv(from + d * ln)
	var rb: RingBatch = ring_batch(ci)
	if rb != null:
		# 1px 선은 반 픽셀 옮겨 화소 줄에 맞춘다(정수 중심 draw_line 은 꼭짓점 맞춤에서 사라졌다)
		if w >= 2:
			rb.lines(RingBatch.half(PackedVector2Array([a + perp, e + perp, a - perp, e - perp])), edge)
		rb.lines(RingBatch.half(PackedVector2Array([a, e])), c)
		ci.draw_rect(Rect2(e, Vector2(1, 1)), K.COL_HANJI)
		return
	if w >= 2:
		ci.draw_line(a + perp, e + perp, edge, 1.0)
		ci.draw_line(a - perp, e - perp, edge, 1.0)
	ci.draw_line(a, e, c, 1.0)
	ci.draw_rect(Rect2(e, Vector2(1, 1)), K.COL_HANJI)


## M2-F 발자국: 타격 기록(홀드+후딜 동안) — 회전 = 순간 원, 부채꼴 = 호(부채꼴 넓이), 찌르기·갈래 = 선분. 회오리 = 작은 원.
## M3-G2: 후딜 뒤 여운(cover.linger, 단계별 초) 동안 같은 모양이 남는다 — M3 반복 2: 단계 장식은 친 뒤 0.35초 안에 사라지고(획),
## 그 뒤 여운은 TierFx 가 한지 갈필 잔상(α ≤ 0.08)으로 그린다(나이 age 를 넘김). 측정도 보이는 동안만.
func footprint(fp: TierFx) -> void:
	var t: int = vis_tier()
	var now: int = Game.anim_tick()
	var o: Vector2 = render_origin()
	var total: float = maxf(0.05, hold_s() + recovery_s() + linger_s())
	var shp: String = _shape()
	var ch: Color = col_hi()
	for k in SW_CAP:
		var age: float = float(now - sw_tick[k]) / K.TICK_HZ
		if age < 0.0 or age > total:
			continue
		var life: float = 1.0 - age / total
		var d: Vector2 = sw_dir[k]
		if sw_kind[k] == C_THRUST:
			var org: Vector2 = (o if shp != "thrust" else sw_org[k] - player_pos() + o) + Vector2(0, -14)
			fp.seg(org, org + d * sw_len[k], maxf(4.0, s("width", 0.4) * K.UNIT_PX), t, ch, life, true, age)
		elif sw_kind[k] == C_PRONG:
			var po: Vector2 = o + Vector2(0, -14)
			var np: int = maxi(1, int(s("prongs", 3)))
			for kp in np:
				var dp: Vector2 = d.rotated(_prong_ang(kp, np))
				fp.seg(po, po + dp * sw_len[k], maxf(4.0, s("width", 0.5) * K.UNIT_PX), t, ch, life, true, age)
		elif shp == "spin":
			fp.circle(o + Vector2(0, -2), sw_len[k], t, ch, TierFx.M_PULSE, life, age)
		else:
			var half: float = deg_to_rad(_cone_deg()) * 0.5
			var a: float = d.angle()
			fp.arc(o, sw_len[k], a - half, a + half, t, ch, life, age)      # 꼭짓점 = 발(판정 중심, M7 시트와 같은 자리)
	# M7 회오리 시트는 판정 원 테(2px 빛 고리)를 수명 내내 그린다 — 같은 원을 TierFx 로 또(옛 −8px 어긋난 자리) 그리지 않는다.
	if bool(params.get("whirls", false)) and not _is_m7(fx_name("fx_whirl")):
		var nw: int = maxi(1, int(s("whirl", 2)))
		for k2 in nw:
			fp.circle(_whirl_pos(k2, nw) - player_pos() + o + Vector2(0, -8), s("whirl_r", 1.2) * K.UNIT_PX * area_mult(), t, ch, TierFx.M_SMALL)
