class_name PlayerBot
extends RefCounted
## --autotest 봇 입력. 소유: core(리드).
## 16초 주기: 10초 제자리 원 돌기(무기가 저절로 친다) → 6초 원혼 구슬 줍기. 항상 가까운 적 회피를 섞는다.
## 시각은 게임 시각(Game.time_sec) 기준 — --speed 배속에서도 같은 궤적.
## 시련(deities): 강림 원이 뜨면 (슬롯 짝/홀로) 왼쪽/오른쪽 원에 들어가 고르고, 시련 중에는 화신 둘레(사거리 6.5u 안)를 돈다.
## 중간보스·보스: 매듭이 없으면 bot_engage(enemies) 가 준 큰 적 둘레(2.2~4u)를 돈다(해결 시간 측정, 11-24 waves 요청).
## 흑룡(M4 L, docs/redesign/05 §7.2): 용이 있으면 _dragon_input 이 대신한다 — 자홍 예고(용·잡귀) 밖으로 피하고, 굿청 안에 머물고,
## 머리나 가장 가까운 마디를 4u 남짓에서 돈다(P2 는 굿청 가운데 쪽). 똬리는 금색 틈으로 나가고, 여의주 탄막은 고리 틈에 선다.

const ORBIT_R_U: float = 2.4
const TRIAL_ORBIT_U: float = 4.0      # 화신 사거리(reach 6.5u) 안쪽
const Hz: GDScript = preload("res://enemies/enemy_hazards.gd")
const TrialBot := preload("res://player/trial_bot.gd")     # 스테이지 시험(--bot-trial=fight|task|idle)

var _t: float = 0.0
var _q: PackedInt32Array = PackedInt32Array()
var _orbit_center: Vector2 = Vector2.INF
var _orbit_dir: float = 1.0
var _trial_bot: TrialBot = null


func _init() -> void:
	_q.resize(64)


func input(p: Node2D) -> Vector2:
	_t = Game.time_sec()
	var pos: Vector2 = p.global_position
	var dr: DragonBoss = DragonBoss.active()
	if dr != null and dr.phase() <= 3:
		return _dragon_input(pos, dr)
	if Game.sky_on:
		return _sky_input(pos)
	var rt: Node = Game.run_root
	var st: TrialDirector = rt.get("trials") as TrialDirector if rt != null else null
	if st != null and st.st_live and st.ph == TrialDirector.Ph.TRIAL:
		if _trial_bot == null:
			_trial_bot = TrialBot.new()
		return _trial_bot.input(pos, st)
	var desire: Vector2
	var cycle: float = fmod(_t, 16.0)
	var orbiting: bool = false
	var trial_goal: Vector2 = _trial_goal(pos)
	var obj_goal: Vector2 = _nearest_obj(pos, 40.0 * K.UNIT_PX) if trial_goal == Vector2.INF else Vector2.INF
	var eng: Vector3 = _engage_goal(pos) if trial_goal == Vector2.INF and obj_goal == Vector2.INF else Vector3.INF
	# 정예·중간보스 상자: 첫 진화가 상자에 묶여 있으므로 사람처럼 주우러 간다(리드 11-24, progression 요청).
	var box_goal: Vector2 = _nearest_box(pos, 14.0 * K.UNIT_PX) if trial_goal == Vector2.INF and obj_goal == Vector2.INF and eng == Vector3.INF else Vector2.INF
	if trial_goal != Vector2.INF:
		_orbit_center = Vector2.INF
		desire = trial_goal
		orbiting = true
	elif obj_goal != Vector2.INF:
		# 보스 고풀이 매듭·정산 살 덩어리: 밟으러 간다(보스전·정산 경로 시험)
		_orbit_center = Vector2.INF
		desire = (obj_goal - pos).normalized() if pos.distance_to(obj_goal) > 4.0 else Vector2.ZERO
		orbiting = true
	elif eng != Vector3.INF:
		# 중간보스·보스(열림 창): 붙어서 둘레를 돈다(enemies/enemy_bigs.gd bot_engage — 해결 시간 측정용)
		_orbit_center = Vector2.INF
		var ec: Vector2 = Vector2(eng.x, eng.y)
		if eng.z <= 0.0:
			desire = (ec - pos).normalized() if pos.distance_to(ec) > 4.0 else Vector2.ZERO
		else:
			desire = _orbit(pos, ec, eng.z)
		orbiting = true
	elif box_goal != Vector2.INF:
		_orbit_center = Vector2.INF
		desire = (box_goal - pos).normalized()
	elif cycle < 10.0:
		# 제자리 원(무기가 저절로 친다 — 해원 제거 뒤 고리 대상 찾기는 없앴다)
		_orbit_center = Vector2.INF
		var ang: float = _t * (4.0 / ORBIT_R_U)
		desire = Vector2(-sin(ang), cos(ang))
	else:
		_orbit_center = Vector2.INF
		desire = Vector2(cos(_t * 0.3), sin(_t * 0.21)).normalized()
		# 원 그리기 사이에는 가까운 원혼 구슬을 주우러 간다(레벨업·점지 경로 시험)
		var orb: Vector2 = _nearest_orb(pos, 8.0 * K.UNIT_PX)
		if orb != Vector2.INF:
			desire = (orb - pos).normalized()
	# 가까운 적 회피(고리를 도는 중에는 약하게 — 대상 둘레를 지켜야 닫힌다)
	var em: EnemyManager = Game.enemies as EnemyManager
	if em != null:
		var n: int = em.query_circle(pos, (1.2 if orbiting else 2.2) * K.UNIT_PX, _q)
		var away: Vector2 = Vector2.ZERO
		for k in n:
			var i: int = _q[k]
			var d: Vector2 = pos - em.pos_of(i)
			away += d.normalized() / maxf(d.length() / K.UNIT_PX, 0.3)
		if away.length_squared() > 0.0:
			var w: float = 0.25 if orbiting else 1.0
			desire = (desire * 0.6 + away.normalized() * minf(away.length(), 1.5) * w).normalized()
	# 결계(!귀신): 벽 1.5칸 앞에서는 안쪽으로 꺾는다(벽에 닿으면 하트가 깎인다)
	var gg: Node2D = Game.gyeolgye
	if gg != null and bool(gg.get("on")):
		var gv: Vector2 = pos - (gg.get("center") as Vector2)
		var edge: float = float(gg.get("radius")) - gv.length()
		if edge < 1.5 * K.UNIT_PX and gv.length_squared() > 1.0:
			var inward: Vector2 = -gv.normalized()
			desire = (desire * clampf(edge / (1.5 * K.UNIT_PX), 0.0, 1.0) + inward * 1.2).normalized()
	return desire


## 하늘 보스전(검은 청룡, 기획 2026-12 3단계): 예고(천둥 원·불 뿜기) 밖으로 피하고, 용이 지쳐 내려오면 곁에 붙는다.
## 가까운 고리부터 16방향을 보고 예고에 걸리지 않는 자리 가운데 목표에 가장 가까운 곳으로 간다.
func _sky_input(pos: Vector2) -> Vector2:
	var em: EnemyManager = Game.enemies as EnemyManager
	if em == null or em.hazards == null:
		return Vector2.ZERO
	var hz: Node2D = em.hazards
	var u: float = K.UNIT_PX
	var goal: Vector2 = Game.sky_rect.get_center() + Vector2(0.0, Game.sky_rect.size.y * 0.22)
	var sd: Node = em.get_node_or_null(^"Bigs/Dragon")
	if sd != null and sd.has_method(&"vulnerable") and bool(sd.call(&"vulnerable")):
		var bp: Vector2 = em.pos_of(int(sd.call(&"head_slot")))
		var off: Vector2 = pos - bp
		goal = bp + (off.normalized() if off.length_squared() > 1.0 else Vector2.DOWN) * 3.6 * u
	var r: float = 16.0
	var here_safe: bool = not bool(hz.call("overlaps_threat", pos, r, &""))
	if here_safe and pos.distance_to(goal) < 0.5 * u:
		return Vector2.ZERO
	var best: Vector2 = Vector2.INF
	var best_c: float = INF
	if here_safe:
		best = pos
		best_c = pos.distance_to(goal) + 0.3 * u          # 지금 자리도 후보(괜히 예고 가장자리로 가지 않게)
	for ring: float in [1.2, 2.5, 4.5, 7.0, 10.0, 14.0]:
		for k in 16:
			var c: Vector2 = Game.clamp_to_map(pos + Vector2.from_angle(TAU * float(k) / 16.0) * ring * u, 12.0)
			if bool(hz.call("overlaps_threat", c, r, &"")):
				continue
			var cost: float = c.distance_to(goal) + (0.0 if here_safe else c.distance_to(pos) * 4.0)   # 위험하면 가까운 안전한 곳부터
			if cost < best_c:
				best_c = cost
				best = c
		if best.x < INF and (not here_safe or ring >= 2.5):
			break
	if best.x == INF or best.distance_to(pos) < 2.0:
		return Vector2.ZERO
	return (best - pos).normalized()


## 시련 참여: 강림·확정 단계면 고를 원 쪽으로, 시련 중이면 화신 둘레를 도는 방향. 시련이 아니면 INF.
func _trial_goal(pos: Vector2) -> Vector2:
	var rr: Node = Game.run_root
	if rr == null:
		return Vector2.INF
	var td: TrialDirector = rr.get("trials") as TrialDirector
	if td == null:
		return Vector2.INF
	if td.ph == TrialDirector.Ph.DESCEND or td.ph == TrialDirector.Ph.CONFIRM:
		var k: int = td.slot_next % 2 if td.pick < 0 else td.pick
		var c: Vector2 = td.circle[k]
		if pos.distance_to(c) < 1.0:
			return Vector2.ZERO
		return (c - pos).normalized()
	if td.ph == TrialDirector.Ph.TRIAL and td.avatar != null:
		var ap: Variant = td.avatar.get("pos")
		if ap is Vector2:
			return _orbit(pos, ap as Vector2, TRIAL_ORBIT_U)
	return Vector2.INF


## 붙어 싸울 큰 적(enemies 공개 조회 bot_engage, 없으면 INF). x,y = 중심, z = 돌 반지름(u).
func _engage_goal(pos: Vector2) -> Vector3:
	var em: EnemyManager = Game.enemies as EnemyManager
	if em == null or em.bigs == null or not em.bigs.has_method("bot_engage"):
		return Vector3.INF
	return em.bigs.call("bot_engage", pos) as Vector3


## 중심 c 둘레 반지름 r_u 를 도는 방향(접선 + 반지름 보정).
func _orbit(pos: Vector2, c: Vector2, r_u: float = ORBIT_R_U) -> Vector2:
	var rel: Vector2 = pos - c
	var dist: float = rel.length()
	if dist < 1.0:
		return Vector2.RIGHT
	var radial: Vector2 = rel / dist
	var tangent: Vector2 = Vector2(-radial.y, radial.x) * _orbit_dir
	var err: float = (dist - r_u * K.UNIT_PX) / K.UNIT_PX
	return (tangent - radial * clampf(err * 0.8, -1.0, 1.0)).normalized()


## 적 장판 노드(enemies/enemy_hazards.gd)의 매듭(0)·덩어리(1) 오브젝트 중 가장 가까운 것.
func _nearest_obj(from: Vector2, max_r: float) -> Vector2:
	var em: EnemyManager = Game.enemies as EnemyManager
	if em == null:
		return Vector2.INF
	var hz: Node = em.get("hazards") as Node
	if hz == null:
		return Vector2.INF
	var alive: PackedByteArray = hz.get("o_alive")
	var kind: PackedByteArray = hz.get("o_kind")
	var ox: PackedFloat32Array = hz.get("o_x")
	var oy: PackedFloat32Array = hz.get("o_y")
	var best: float = max_r * max_r
	var out: Vector2 = Vector2.INF
	for k in alive.size():
		if alive[k] != 1 or kind[k] > 1:
			continue
		var d2: float = from.distance_squared_to(Vector2(ox[k], oy[k]))
		if d2 < best:
			best = d2
			out = Vector2(ox[k], oy[k])
	return out


## 가장 가까운 상자(길흉함·넋함). 없으면 INF.
func _nearest_box(from: Vector2, max_r: float) -> Vector2:
	var pm: PickupManager = Game.pickups as PickupManager
	if pm == null:
		return Vector2.INF
	var best: float = max_r * max_r
	var out: Vector2 = Vector2.INF
	for i in PickupManager.SP_CAP:
		if pm.s_alive[i] == 0:
			continue
		var k: int = pm.s_kind[i]
		if k != PickupManager.Pk.BOX_GIL and k != PickupManager.Pk.BOX_NEOK:
			continue
		var dx: float = pm.s_x[i] - from.x
		var dy: float = pm.s_y[i] - from.y
		var d2: float = dx * dx + dy * dy
		if d2 < best:
			best = d2
			out = Vector2(pm.s_x[i], pm.s_y[i])
	return out


func _nearest_orb(from: Vector2, max_r: float) -> Vector2:
	var pm: PickupManager = Game.pickups as PickupManager
	if pm == null or pm.count == 0:
		return Vector2.INF
	var best: float = max_r * max_r
	var out: Vector2 = Vector2.INF
	for i in PickupManager.CAPACITY:
		if pm.alive[i] == 0:
			continue
		var dx: float = pm.px[i] - from.x
		var dy: float = pm.py[i] - from.y
		var d2: float = dx * dx + dy * dy
		if d2 < best:
			best = d2
			out = Vector2(pm.px[i], pm.py[i])
	return out


# ─── 점지 정책(--bot-pick=greedy|random|pair) ─────────────────────────
## greedy = 맨 왼쪽(기존 동작), random = Rng "bot_pick", pair = 집중하는 사람(재설계 M2-G):
##   짝 무구 Lv8 짝 패시브 > 짝 무구 Lv5+ 짝 패시브(진화 길 열기) > (목표 무구 수 아래면) 결합 짝 새 무구 > 새 무구
##   > 진화 길(짝 패시브 보유) 무구 강화 > 높은 레벨 무구 강화 > 다른 짝 패시브 > 기타 패시브 > (목표 이상) 새 무구.
static func pick_offer(choices: Array, policy: String) -> int:
	var n: int = choices.size()
	if n <= 1 or policy == "greedy" or policy == "":
		return 0
	if policy == "random":
		return Rng.int_s(&"bot_pick", 0, n - 1)
	var wm: WeaponManager = Game.weapons as WeaponManager
	# 새 무구는 목표 무구 수(weapon_manager.weapon_target — stats.json jeomji.weapon_target) 아래일 때만 반긴다
	var want_new: bool = wm != null and wm.below_weapon_target()
	var best: int = 0
	var best_s: float = -1e9
	for i in n:
		var c: Dictionary = choices[i]
		var s: float = _offer_score(c, wm, want_new)
		if s > best_s:
			best_s = s
			best = i
	return best


static func _offer_score(c: Dictionary, wm: WeaponManager, want_new: bool) -> float:
	var kind: String = String(c.get("kind", ""))
	var is_new: bool = bool(c.get("is_new", false))
	var lv: int = int(c.get("level", 1))
	if kind == "passive":
		if bool(c.get("pair_lv8", false)):
			return 100.0
		var pw_lv: int = _pair_weapon_level(StringName(String(c.get("id", ""))), wm)
		if pw_lv > 0 and lv <= 1:
			# 진화 조건은 짝 패시브 Lv1 — 짝 무구가 Lv5+ 면 진화 길을 연다(새 무구보다 먼저), 아니면 강화 뒤
			var min_lv: int = int(Data.num("stats", "jeomji.evo_path.bot_pair_min_weapon_level", 5.0))
			return 90.0 if pw_lv >= min_lv else 30.0
		if pw_lv > 0:
			return 25.0 - float(lv)              # 이미 가진 짝 패시브 강화: 진화와 무관 — 강화 뒤
		return 10.0 - float(lv)
	if kind == "weapon":
		# 카드에 적힌 진화·결합 길(weapon_manager desc)을 읽는 플레이어: 결합 짝 새 무구 > 새 무구,
		# 강화는 진화 길(짝 패시브 보유) 먼저, 그다음 높은 레벨부터(좁고 깊게 — 단계 그림 Lv3/6/8 이 빨리 보인다),
		# 같은 레벨이면 오래 쓴 무구(앞 칸) 먼저
		var u_path: bool = bool(c.get("union_path", false))
		if is_new:
			return (80.0 if u_path else 75.0) if want_new else 5.0
		return 40.0 + float(lv) * 1.5 + (15.0 if bool(c.get("evo_path", false)) else 0.0) - 0.1 * float(_slot_of(StringName(String(c.get("id", ""))), wm))
	return 0.0


static func _slot_of(wid: StringName, wm: WeaponManager) -> int:
	if wm != null:
		for i in wm.slot_count():
			var w: WeaponBase = wm.weapon_at(i)
			if w != null and w.id == wid:
				return i
	return WeaponManager.MAX_SLOTS


## 이 패시브의 짝 무구 중 가장 높은 보유 레벨(진화형·미보유 = 0).
static func _pair_weapon_level(pid: StringName, wm: WeaponManager) -> int:
	if wm == null:
		return 0
	var plist: Variant = Data.get_value("passives", "passives", [])
	if not (plist is Array):
		return 0
	for p: Variant in plist:
		if not (p is Dictionary) or StringName(String((p as Dictionary).get("id", ""))) != pid:
			continue
		var best: int = 0
		var pw: Variant = (p as Dictionary).get("pair_weapons", [])
		if pw is Array:
			for wid: Variant in pw:
				best = maxi(best, wm.level_of(StringName(String(wid))))
		return best
	return 0



# ─── 흑룡(M4 L) ────────────────────────────────────────────────────────

func _dragon_input(pos: Vector2, dr: DragonBoss) -> Vector2:
	var u: float = K.UNIT_PX
	var ph: int = dr.phase()
	var ac: Vector2 = dr.arena_center()
	var ar: float = dr.arena_radius()
	if ar <= 0.0:
		ar = 9.0 * u
	var goal: Vector2 = Vector2.ZERO
	var cs: Vector4 = dr.coil_state()
	var og: float = dr.orb_gap_for(pos.distance_to(ac)) if ph == 2 else INF
	if cs.x != INF:
		goal = _coil_goal(pos, cs)
	elif og != INF:
		# 여의주 탄막: 다음 고리의 틈 방향, 가운데에서 4.5u~(굿청 − 2.5u)
		# (벽이 조여 오면 그 안쪽 1.9u 까지만 — M5 반복 2 D)
		var rmax: float = maxf(2.5 * u, minf(ar - 2.5 * u, dr.rim_radius() - 1.9 * u))
		var rr: float = clampf(pos.distance_to(ac), minf(4.5 * u, rmax), rmax)
		var gp: Vector2 = ac + Vector2.from_angle(og) * rr
		goal = (gp - pos).normalized() if pos.distance_to(gp) > 6.0 else Vector2.ZERO
	elif ph == 0:
		goal = _orbit(pos, ac, 3.0)
	elif ph == 2:
		goal = _orbit(pos, ac, clampf(dr.rim_radius() / u - 2.6, 2.0, maxf(2.0, ar / u - 3.2)))
	else:
		goal = _orbit(pos, _nearest_part(pos, dr), 4.2)
	var esc: Vector2 = _threat_escape(pos, dr, goal)
	var desire: Vector2 = goal
	if esc != Vector2.ZERO:
		# 예고 여럿(불비 등)이 겹치면 밀어내기 합이 다른 원 안으로 이끈다 → 16방향 후보를 재어 가장 덜 위험한 쪽
		desire = _safe_dir(pos, dr, goal, esc, ac, ar) * 1.6 + goal * 0.15
	desire += _part_repel(pos, dr) * 1.3
	# 굿청 안에 머문다
	var rel: Vector2 = pos - ac
	var dist: float = rel.length()
	var edge: float = ar - 1.2 * u
	if dist > edge and dist > 1.0:
		desire -= rel / dist * clampf((dist - edge) / u + 0.6, 0.6, 2.5)
	if ph == 2:
		desire += _bullet_repel(pos)
	# 잡귀(소환) 가볍게 피하기
	var em: EnemyManager = Game.enemies as EnemyManager
	if em != null:
		var n: int = em.query_circle(pos, 1.0 * u, _q)
		var away: Vector2 = Vector2.ZERO
		for k in n:
			var i: int = _q[k]
			if em.big[i] != null:
				continue
			var d: Vector2 = pos - em.pos_of(i)
			away += d.normalized() / maxf(d.length() / u, 0.3)
		if away.length_squared() > 0.0:
			desire += away.normalized() * 0.3
	return desire.normalized() if desire.length_squared() > 0.0001 else Vector2.ZERO


func _nearest_part(pos: Vector2, dr: DragonBoss) -> Vector2:
	var best: Vector2 = dr.head_pos()
	var bd: float = pos.distance_squared_to(best)
	var sp: PackedVector2Array = dr.seg_pos()
	var pop: PackedByteArray = dr.seg_popped()
	for k in DragonBoss.SEG_N:
		if pop[k] != 0:
			continue
		var d2: float = pos.distance_squared_to(sp[k])
		if d2 < bd:
			bd = d2
			best = sp[k]
	return best


## 용 몸(머리·마디) 가까이 가지 않는다(접촉 10).
func _part_repel(pos: Vector2, dr: DragonBoss) -> Vector2:
	var u: float = K.UNIT_PX
	var out: Vector2 = Vector2.ZERO
	var sp: PackedVector2Array = dr.seg_pos()
	var pop: PackedByteArray = dr.seg_popped()
	for k in DragonBoss.SEG_N + 1:
		var p: Vector2 = dr.head_pos() if k == 0 else sp[k - 1]
		if k > 0 and pop[k - 1] != 0:
			continue
		var lim: float = dr.hit_radius(k - 1) + 9.6 + 0.9 * u
		var d: Vector2 = pos - p
		var l: float = d.length()
		if l < lim and l > 0.5:
			out += d / l * ((lim - l) / lim) * 2.0
	return out


## 자홍 예고(이로운 표지·고리 띠·방사 예고 제외)와 남은 불 숨결 안이면 밖으로 나가는 방향, 아니면 ZERO.
func _threat_escape(pos: Vector2, _dr: DragonBoss, goal: Vector2) -> Vector2:
	var em: EnemyManager = Game.enemies as EnemyManager
	if em == null or em.hazards == null:
		return Vector2.ZERO
	var hz: Node = em.hazards
	var u: float = K.UNIT_PX
	var m: float = 0.5 * u
	var alive: PackedByteArray = hz.get("tg_alive")
	var ally: PackedByteArray = hz.get("tg_ally")
	var canc: PackedFloat32Array = hz.get("tg_cancel_t")
	var shp: PackedByteArray = hz.get("tg_shape")
	var tx: PackedFloat32Array = hz.get("tg_x")
	var ty: PackedFloat32Array = hz.get("tg_y")
	var tdx: PackedFloat32Array = hz.get("tg_dx")
	var tdy: PackedFloat32Array = hz.get("tg_dy")
	var ta: PackedFloat32Array = hz.get("tg_a")
	var tb: PackedFloat32Array = hz.get("tg_b")
	var tdur: PackedFloat32Array = hz.get("tg_dur")
	var fb: Vector2 = goal if goal.length_squared() > 0.0001 else Vector2.RIGHT
	var out: Vector2 = Vector2.ZERO
	var n: int = mini(int(hz.get("_tg_n")), alive.size())
	for i in n:
		if alive[i] == 0 or ally[i] != 0 or canc[i] > 0.0 or tdur[i] < 0.2:
			continue
		var c: Vector2 = Vector2(tx[i], ty[i])
		var d: Vector2 = pos - c
		var sh: int = int(shp[i])
		if sh == Hz.Shape.CIRCLE or sh == Hz.Shape.MARK or sh == Hz.Shape.RING:
			var l: float = d.length()
			var lim: float = ta[i] + 9.6 + m
			if l < lim:
				out += (d / l if l > 2.0 else fb) * ((lim - l) / u + 0.5)
		elif sh == Hz.Shape.LINE:
			var dir: Vector2 = Vector2(tdx[i], tdy[i])
			var along: float = d.dot(dir)
			var nrm: Vector2 = Vector2(-dir.y, dir.x)
			var side: float = d.dot(nrm)
			var hw: float = tb[i] * 0.5 + 9.6 + m
			if along >= -m and along <= ta[i] + m and absf(side) < hw:
				var sg: float = signf(side) if absf(side) > 2.0 else (1.0 if fb.dot(nrm) >= 0.0 else -1.0)
				out += nrm * sg * ((hw - absf(side)) / u + 0.5)
		elif sh == Hz.Shape.CONE:
			var dir2: Vector2 = Vector2(tdx[i], tdy[i])
			var l2: float = d.length()
			if l2 < ta[i] + 9.6 + m:
				var ca: float = d.dot(dir2) / maxf(l2, 0.001)
				if l2 < 1.2 * u or ca >= cos(tb[i] + 0.35):
					var nrm2: Vector2 = Vector2(-dir2.y, dir2.x)
					var sg2: float = signf(d.dot(nrm2)) if absf(d.dot(nrm2)) > 2.0 else 1.0
					out += (nrm2 * sg2 + (d / l2 if l2 > 2.0 else Vector2.ZERO) * 0.3) * 1.5
	# 불 숨결(지속 부채꼴)
	if int(hz.get("su_count")) > 0:
		var sal: PackedByteArray = hz.get("su_alive")
		for s in sal.size():
			if sal[s] == 0:
				continue
			var sx: float = (hz.get("su_x") as PackedFloat32Array)[s]
			var sy: float = (hz.get("su_y") as PackedFloat32Array)[s]
			var sdx: float = (hz.get("su_dx") as PackedFloat32Array)[s]
			var sdy: float = (hz.get("su_dy") as PackedFloat32Array)[s]
			var sa: float = (hz.get("su_a") as PackedFloat32Array)[s]
			var sb: float = (hz.get("su_b") as PackedFloat32Array)[s]
			var d3: Vector2 = pos - Vector2(sx, sy)
			var l3: float = d3.length()
			if l3 < sa + 9.6 + m and (l3 < 1.2 * u or d3.dot(Vector2(sdx, sdy)) / maxf(l3, 0.001) >= cos(sb + 0.35)):
				var nrm3: Vector2 = Vector2(-sdy, sdx)
				out += nrm3 * (signf(d3.dot(nrm3)) if absf(d3.dot(nrm3)) > 2.0 else 1.0) * 1.5
	return out


## 위험 표본: 16방향 × (0.7, 1.4, 2.4u) 점마다 예고·불 숨결·용 몸·굿청 밖을 세고, 탈출 방향·목표 쪽을 조금 더 친다.
func _safe_dir(pos: Vector2, dr: DragonBoss, goal: Vector2, esc: Vector2, ac: Vector2, ar: float) -> Vector2:
	var u: float = K.UNIT_PX
	var en: Vector2 = esc.normalized()
	var best: Vector2 = en
	var bs: float = INF
	if not _hz_load():
		return en
	for k in 16:
		var dir: Vector2 = Vector2.from_angle(TAU * float(k) / 16.0)
		var sc: float = 0.0
		for st: float in [0.7, 1.4, 2.4]:
			var p: Vector2 = pos + dir * st * u
			sc += _danger_at(p, dr) * (1.0 if st < 2.0 else 0.6)
			if p.distance_to(ac) > ar - 0.6 * u:
				sc += 1.5
		sc -= 0.3 * dir.dot(en) + 0.1 * dir.dot(goal)
		if sc < bs:
			bs = sc
			best = dir
	return best


var _hz_ref: Node = null
var _h_alive: PackedByteArray
var _h_ally: PackedByteArray
var _h_canc: PackedFloat32Array
var _h_shp: PackedByteArray
var _h_x: PackedFloat32Array
var _h_y: PackedFloat32Array
var _h_dx: PackedFloat32Array
var _h_dy: PackedFloat32Array
var _h_a: PackedFloat32Array
var _h_b: PackedFloat32Array
var _h_dur: PackedFloat32Array
var _h_n: int = 0


func _hz_load() -> bool:
	var em: EnemyManager = Game.enemies as EnemyManager
	if em == null or em.hazards == null:
		return false
	var hz: Node = em.hazards
	_hz_ref = hz
	_h_alive = hz.get("tg_alive")
	_h_ally = hz.get("tg_ally")
	_h_canc = hz.get("tg_cancel_t")
	_h_shp = hz.get("tg_shape")
	_h_x = hz.get("tg_x")
	_h_y = hz.get("tg_y")
	_h_dx = hz.get("tg_dx")
	_h_dy = hz.get("tg_dy")
	_h_a = hz.get("tg_a")
	_h_b = hz.get("tg_b")
	_h_dur = hz.get("tg_dur")
	_h_n = mini(int(hz.get("_tg_n")), _h_alive.size())
	return true


## 점 p 를 덮는 위협 수(+ 불 숨결, 용 몸 가까이 0.7).
func _danger_at(p: Vector2, dr: DragonBoss) -> float:
	var u: float = K.UNIT_PX
	var m: float = 0.4 * u
	var r: float = 9.6 + m
	var out: float = 0.0
	for i in _h_n:
		if _h_alive[i] == 0 or _h_ally[i] != 0 or _h_canc[i] > 0.0 or _h_dur[i] < 0.2:
			continue
		var d: Vector2 = p - Vector2(_h_x[i], _h_y[i])
		var sh: int = int(_h_shp[i])
		if sh == Hz.Shape.CIRCLE or sh == Hz.Shape.MARK or sh == Hz.Shape.RING:
			if d.length() < _h_a[i] + r:
				out += 1.0
		elif sh == Hz.Shape.LINE:
			var dir: Vector2 = Vector2(_h_dx[i], _h_dy[i])
			var along: float = d.dot(dir)
			if along >= -m and along <= _h_a[i] + m and absf(d.dot(Vector2(-dir.y, dir.x))) < _h_b[i] * 0.5 + r:
				out += 1.0
		elif sh == Hz.Shape.CONE:
			var l: float = d.length()
			if l < _h_a[i] + r and (l < 1.2 * u or d.dot(Vector2(_h_dx[i], _h_dy[i])) / maxf(l, 0.001) >= cos(_h_b[i] + 0.3)):
				out += 1.0
	if _hz_ref != null and int(_hz_ref.get("su_count")) > 0:
		for s in 8:
			if _hz_ref.call("point_in_sustain", s, p):
				out += 1.0
	var sp: PackedVector2Array = dr.seg_pos()
	var pop: PackedByteArray = dr.seg_popped()
	for k in DragonBoss.SEG_N + 1:
		if k > 0 and pop[k - 1] != 0:
			continue
		var q: Vector2 = dr.head_pos() if k == 0 else sp[k - 1]
		if p.distance_to(q) < dr.hit_radius(k - 1) + 9.6 + 0.4 * u:
			out += 0.7
	return out


## 똬리: 고리 안이면 먼저 틈 안쪽 점으로, 틈 앞이면 밖으로. 고리 밖이면 더 멀어진다.
func _coil_goal(pos: Vector2, cs: Vector4) -> Vector2:
	var u: float = K.UNIT_PX
	var c: Vector2 = Vector2(cs.x, cs.y)
	var r: float = cs.z
	var gdir: Vector2 = Vector2.from_angle(cs.w)
	var rel: Vector2 = pos - c
	var dist: float = rel.length()
	if dist > r + 1.0 * u:
		return rel / dist if dist < r + 3.0 * u else _orbit(pos, c, r / u + 3.5)
	var ang: float = absf(wrapf(rel.angle() - cs.w, -PI, PI)) if dist > 2.0 else PI
	if ang > deg_to_rad(16.0) and dist > 0.8 * u:
		var gi: Vector2 = c + gdir * maxf(r - 1.6 * u, 0.6 * u)
		return (gi - pos).normalized()
	return (c + gdir * (r + 2.5 * u) - pos).normalized()


## 적 탄(여의주 고리) 가까이 오면 옆으로 비킨다.
func _bullet_repel(pos: Vector2) -> Vector2:
	var pj: ProjectilePool = Game.projectiles as ProjectilePool
	if pj == null:
		return Vector2.ZERO
	var u: float = K.UNIT_PX
	var out: Vector2 = Vector2.ZERO
	var fl: PackedInt32Array = pj.flags
	var bx: PackedFloat32Array = pj.px
	var by: PackedFloat32Array = pj.py
	var bvx: PackedFloat32Array = pj.vx
	var bvy: PackedFloat32Array = pj.vy
	var want: int = ProjectilePool.F_ALIVE | ProjectilePool.F_ENEMY
	for i in ProjectilePool.CAPACITY:
		if (fl[i] & want) != want:
			continue
		var d: Vector2 = pos - Vector2(bx[i], by[i])
		var l: float = d.length()
		if l > 1.8 * u or l < 0.5:
			continue
		var v: Vector2 = Vector2(bvx[i], bvy[i])
		if v.dot(d) <= 0.0:
			continue                      # 멀어지는 탄
		var vn: Vector2 = v.normalized()
		var side: Vector2 = Vector2(-vn.y, vn.x)
		var sg: float = signf(d.dot(side)) if absf(d.dot(side)) > 1.0 else 1.0
		out += side * sg * ((1.8 * u - l) / u)
	return out
