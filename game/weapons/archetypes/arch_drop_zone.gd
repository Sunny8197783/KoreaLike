class_name ArchDropZone
extends WeaponBase
## 원형 drop_zone: 지점 장판(쑥물 투척·소금 결계·오방기·길베 천) + 진화·결합. 소유: combat.
## params: place(dense|self|follow|flag|obangjin|line|trail_only), push(소금 밀어내기)
##   sammul(삼물씻김: 맑은물·쑥물·향물 3연 장판) · gilbe_trail(베가르기·작두다리: 길베 트레일 자체가 0.5초마다 백 피해) · bursts(부정가심)
## 레벨 필드: dmg, amt, area(u: 반경 또는 길이), width(u: line), dur(s), tick(s), slow, push, buff, trail_dmg, trail_width
## 같은 무구의 장판은 한 대상에 겹치지 않는다(weapons.json globals.hit_lockout) — 무구 단위 재타격 간격으로 보장.
## 연출: 선딜 = 투척 포물선(쑥물)/예고 원, 타격 = 착지 시트, 장판은 자체 수명(바닥 층 z −2).

const MAX_ZONES: int = 24
var _line_dir: Vector2 = Vector2.RIGHT    # 마지막으로 깐 천의 방향(신령의 시험 적중 판정용 — 손에 든 무구 그림의 fire_dir 은 건드리지 않는다)
const COLORS: Array[StringName] = [&"cheong", &"jeok", &"hwang", &"baek", &"heuk"]
var zx: PackedFloat32Array = PackedFloat32Array()
var zy: PackedFloat32Array = PackedFloat32Array()
var zdx: PackedFloat32Array = PackedFloat32Array()
var zdy: PackedFloat32Array = PackedFloat32Array()
var zlife: PackedFloat32Array = PackedFloat32Array()     # 남은 수명(s), <= 0 비활성
var zdur: PackedFloat32Array = PackedFloat32Array()
var zland: PackedFloat32Array = PackedFloat32Array()     # 착지까지(s) — 삼물 순차 배치
var zr: PackedFloat32Array = PackedFloat32Array()        # 반경 px(동심 결계는 다름)
var zkind: PackedInt32Array = PackedInt32Array()         # flag 색 0..4 / 삼물 0 맑은물 1 쑥물 2 향물
var ztick: PackedInt32Array = PackedInt32Array()         # 생성 game_tick
var _wu_target: Vector2 = Vector2.INF
var _trail_t: float = 0.0
var _trail_flash: int = -100000
var _purge_t: float = 0.0


func _on_setup() -> void:
	_apply_m7_feel()
	for arr: String in ["zx", "zy", "zdx", "zdy", "zlife", "zdur", "zland", "zr"]:
		var a: PackedFloat32Array = PackedFloat32Array()
		a.resize(MAX_ZONES)
		set(arr, a)
	zlife.fill(0.0)
	zkind.resize(MAX_ZONES)
	ztick.resize(MAX_ZONES)
	if _place() == "follow":
		_spawn_zone(player_pos(), Vector2.RIGHT, 1e9, _radius(), 0, 0.0)


## M7_FEEL 을 진화 feel 에 넣는다(진화 자기 feel·params.feel 에 없는 키만, 시트가 있을 때만). 원본에서 물려받은 키는 덮는다.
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


func _place() -> String:
	return String(params.get("place", "self"))


func uses_fire() -> bool:
	return _place() != "follow" and _place() != "trail_only"


func _radius() -> float:
	return s("area", 1.5) * K.UNIT_PX * area_mult()


## 신령의 시험: 던지는 장판은 던지는 거리(6u) 안, 길게 까는 천은 깐 쪽, 나머지는 장판 둘레.
func boss_hit_s(ap: Vector2, body_r: float, min_r: float, max_r: float) -> float:
	var rel: Vector2 = ap - player_pos()
	var d: float = rel.length()
	if _place() == "dense":
		return 0.0 if d - body_r <= minf(6.0 * K.UNIT_PX, max_r) else -1.0
	if d - body_r > clampf(_radius(), min_r, max_r):
		return -1.0
	if _is_line() and d > body_r and absf(_line_dir.angle_to(rel)) > atan2(body_r + 0.5 * s("width", 1.0) * K.UNIT_PX, d):
		return -1.0
	return 0.0


## 따라다니는 장판(부정가심): 발사 신호가 없다 → 초당 피해로 싸움 막대를 채운다.
func steady_rate() -> Vector2:
	if _place() != "follow":
		return Vector2.ZERO
	return Vector2(s("dmg", 2.0) / maxf(s("tick", 0.5), 0.1), _radius())


func _is_line() -> bool:
	return _place() == "line"


func _spawn_zone(p: Vector2, d: Vector2, dur: float, r: float, kind_v: int, land: float) -> int:
	var z: int = _free_zone()
	zx[z] = p.x
	zy[z] = p.y
	zdx[z] = d.x
	zdy[z] = d.y
	zlife[z] = dur + land
	zdur[z] = dur
	zland[z] = land
	zr[z] = r
	zkind[z] = kind_v
	ztick[z] = Game.game_tick + int(land * K.TICK_HZ)
	return z


func _free_zone() -> int:
	var best: int = 0
	for z in MAX_ZONES:
		if zlife[z] <= 0.0:
			return z
		if zlife[z] < zlife[best]:
			best = z
	return best


## 쑥물 조준: 반경 6u 안 표본 8점 중 적 밀도 최대(풀릴 기색 가중 ×2).
func _dense_point(o: Vector2) -> Vector2:
	var em: EnemyManager = enemies()
	if em == null:
		return o + move_dir() * 3.0 * K.UNIT_PX
	if boss_first(o, 6.0 * K.UNIT_PX, -1):
		return boss_pt()                     # 신령의 시험: 신령 발밑에 던진다
	var n: int = em.query_circle(o, 6.0 * K.UNIT_PX, _q)
	if n == 0:
		return o + move_dir() * 3.0 * K.UNIT_PX
	var best: Vector2 = em.pos_of(_q[0])
	var best_s: float = -1.0
	var step: int = maxi(1, n / 8)
	var r2: float = _radius() * _radius()
	for k in range(0, n, step):
		var c: Vector2 = em.pos_of(_q[k])
		var sc: float = 0.0
		for j in n:
			var i: int = _q[j]
			if em.pos_of(i).distance_squared_to(c) <= r2:
				sc += 2.0 if (em.flags[i] & EnemyManager.F_PULLIL) != 0 else 1.0
		if sc > best_s:
			best_s = sc
			best = c
	return best


func _windup_start() -> void:
	if _place() == "dense":
		_wu_target = _dense_point(player_pos())


func fire() -> void:
	var o: Vector2 = player_pos()
	var dur: float = maxf(s("dur", 3.0), 0.2) * dur_mult()
	match _place():
		"dense":
			var n: int = clampi(int(s("amt", 1)) + sinjang(), 1, int(limit("amt_cap", 6)))
			for k in n:
				var p: Vector2 = _wu_target if (k == 0 and _wu_target != Vector2.INF) else _dense_point(o)
				if k > 0:
					p += Vector2.from_angle(TAU * float(k) / float(n)) * 1.5 * K.UNIT_PX
				if bool(params.get("sammul", false)):
					var d: Vector2 = (p - o).normalized() if p.distance_squared_to(o) > 1.0 else move_dir()
					for j in 3:
						_spawn_zone(p - d * 1.5 * K.UNIT_PX * float(2 - j), d, dur, _radius(), j, 0.3 * float(j))
				else:
					_spawn_zone(p, Vector2.RIGHT, dur, _radius(), 0, 0.0)
				# M7: 착지 물보라(vfx_ssukmul_splash)는 draw_ground 가 장판 나이로 그린다(판정 원 크기 사다리, 바닥 층)
			_wu_target = Vector2.INF
		"self":
			_spawn_zone(o, Vector2.RIGHT, dur, _radius(), 0, 0.0)
			if s("purge", 0.0) > 0.0:
				_purge(o, _radius(), int(s("purge_cap", 20.0)))
			for k2 in mini(sinjang(), int(limit("amt_cap", 2))):
				_spawn_zone(o, Vector2.RIGHT, dur, _radius() * pow(0.6, float(k2 + 1)), 0, 0.0)
		"flag":
			var nf: int = clampi(int(s("amt", 1)) + sinjang(), 1, 5)
			var used: int = 0
			for k3 in nf:
				var ci: int = Rng.int_s(&"combat", 0, 4)
				while (used & (1 << ci)) != 0:
					ci = (ci + 1) % 5
				used |= 1 << ci
				var p2: Vector2 = o
				if not Rng.chance(&"combat", 0.5):
					p2 += Vector2.from_angle(Rng.range_s(&"combat", 0.0, TAU)) * Rng.range_s(&"combat", 0.5, 3.0) * K.UNIT_PX
				_spawn_zone(p2, Vector2.RIGHT, dur, _radius(), ci, 0.0)
		"obangjin":
			_spawn_zone(o, Vector2.RIGHT, dur, _radius(), 2, 0.0)
			var em: EnemyManager = enemies()
			if em != null:
				var n2: int = em.query_circle(o, _radius(), _q)
				for k4 in n2:
					apply_status(_q[k4], &"st_gyeongjik", Beat.beat_len_sec() * s("stun_beats", 1.0))
			Juice.add_trauma(0.15)
		"line":
			var base: Vector2 = move_dir()
			if boss_first(o, _radius() + K.UNIT_PX, -1) and boss_pt().distance_squared_to(o) > 1.0:
				base = (boss_pt() - o).normalized()
			# M7: 천 시트는 16 방향 줄로 그렸다 → 판정 방향도 같은 16 방향으로 맞춘다(그림 = 판정, 오차 ≤ 11.25° 였던 것을 0 으로)
			base = _snap16(base).normalized()
			_line_dir = base
			var nl: int = maxi(1, int(s("amt", 1)))
			_spawn_zone(o, base, dur, _radius(), 0, 0.0)
			if nl >= 2:
				_spawn_zone(o, -base, dur, _radius() * 0.7, 0, 0.0)   # 뒤 천은 ×0.7 — 대칭 十·X 자를 깬다
			for k5 in mini(sinjang(), int(limit("amt_cap", 4))):
				var sgn: float = 1.0 if k5 % 2 == 0 else -1.0
				_spawn_zone(o, _snap16(base.rotated(deg_to_rad(30.0 * float(k5 / 2 + 1)) * sgn)).normalized(), dur, _radius(), 0, 0.0)


func tick(dt: float) -> void:
	var em: EnemyManager = enemies()
	var w: float = maxf(s("width", 0.8), 0.4) * K.UNIT_PX * sqrt(area_mult())
	var iv: float = maxf(s("tick", 0.5), 0.1)
	var push: float = s("push", 0.0) if bool(params.get("push", false)) else 0.0
	var line: bool = _is_line()
	var pp: Vector2 = player_pos()
	var buf_on: int = 0
	var follow: bool = _place() == "follow"
	for z in MAX_ZONES:
		if zlife[z] <= 0.0:
			continue
		zlife[z] -= dt
		if follow:
			zx[z] = pp.x
			zy[z] = pp.y
			zr[z] = _radius()
		if zland[z] > 0.0:
			zland[z] -= dt                     # 착지 물보라는 draw_ground 가 착지 순간(age 0)부터 그린다
			continue
		if em == null:
			continue
		var c: Vector2 = Vector2(zx[z], zy[z])
		var d: Vector2 = Vector2(zdx[z], zdy[z])
		var r: float = zr[z]
		var center: Vector2 = (c + d * r * 0.5) if line else c
		var qr: float = (r * 0.5 + w) if line else r
		var kind_v: int = zkind[z]
		var place: String = _place()
		# 플레이어 쪽 효과(오방 버프 · 맑은물 회복)
		if c.distance_squared_to(pp) <= r * r and not line:
			if place == "flag" and kind_v != 4:
				buf_on |= 1 << kind_v
			elif place == "obangjin":
				buf_on |= 15
			elif bool(params.get("sammul", false)) and kind_v == 0 and Game.player != null:
				(Game.player as Player).hit.heal(Game.hp_max * s("malgeun_heal", 0.005) * dt)
		var n: int = em.query_circle(center, qr, _q)
		var slow: float = s("slow", 0.0)
		if place == "flag" and kind_v == 4:
			slow = 0.25 * s("buff", 1.0)
		elif bool(params.get("sammul", false)):
			slow = s("ssuk_slow", 0.3) if kind_v == 1 else 0.0
		var mult: float = 1.0
		if bool(params.get("sammul", false)) and kind_v == 2:
			var puri: float = minf(Game.stat(&"stat_puri", 3.0), 6.0)
			mult = (puri + s("hyang_puri", 1.0)) / puri      # 향물: 풀이 +1.0(백 피해는 풀릴 기색에 ×풀이)
		for k in n:
			var i: int = _q[k]
			if (em.flags[i] & EnemyManager.F_DYING) != 0:
				continue
			if line:
				var rel: Vector2 = em.pos_of(i) - c
				var along: float = rel.dot(d)
				if along < 0.0 or along > r or absf(rel.cross(d)) > w * 0.5 + em.radius[i]:
					continue
			if slow > 0.0:
				apply_status(i, &"st_dunhwa", iv + 0.1, slow)
			if can_hit(i, iv):
				var m2: float = mult if (em.flags[i] & EnemyManager.F_PULLIL) != 0 else 1.0
				deal(i, s("dmg", 2.0), (em.pos_of(i) - c).normalized(), push, m2, F_NO_SFX if follow else 0)
	if _place() == "flag" or _place() == "obangjin":
		var wm: WeaponManager = mgr as WeaponManager
		var b: float = s("buff", 1.0)
		_buf_on = buf_on
		for ci in 4:
			wm.set_buff(COLORS[ci], b if (buf_on & (1 << ci)) != 0 else 0.0)
	if bool(params.get("bursts", false)):
		# 부정가심: 결계 둘레 purge_r 안 살 알갱이를 초당 purge_rate 개 정화, 정화할 때마다 백 폭발
		_purge_t -= dt
		if _purge_t <= 0.0:
			var hs: Object = _haewon_sys()
			var has_api: bool = hs != null and hs.has_method(&"cleanse_circle")
			_purge_t = (1.0 / maxf(0.5, s("purge_rate", 4.0))) if has_api else 1.5
			var pr: float = s("purge_r", 5.0) * K.UNIT_PX
			if (not has_api or _purge(pp, pr, 1) > 0) and em != null:
				var t: int = find_target(pp, pr)
				if t >= 0:
					# 폭발 시트는 _strike 가 판정 반경(사다리 값)과 함께 띄운다 — 공용 play_fx 에는 value 가 없어 r038 바탕 칸만 나왔다.
					schedule_strike(em.pos_of(t), 0.1, s("burst_r", 1.2) * K.UNIT_PX * area_mult(), s("burst_dmg", 20.0), 0.0, &"", STRIKE_PURGE)
	if bool(params.get("gilbe_trail", false)):
		_trail_t -= dt
		if _trail_t <= 0.0:
			_trail_t = 0.5
			_trail_damage()


## 부정가심 정화 폭발: 피해는 기본 원형 그대로(deal_circle), 시트(fx_blast)는 판정 반경 r_px 의 사다리 칸으로(그림 끝 = 판정 끝).
func _strike(code: int, p: Vector2, r_px: float, dmg: float, kb_u: float) -> void:
	deal_circle(p, r_px, dmg, kb_u)
	if code != STRIKE_PURGE:
		return
	var v: VfxPlayer = Game.vfx as VfxPlayer
	var fx_id: StringName = fx_name("fx_blast")
	if v == null or fx_id == &"":
		return
	var fx: Dictionary = VfxLib.get_fx(fx_id)
	if bool(fx.get("loop", false)) or bool(fx.get("placeholder", true)):
		return
	v.play(fx_id, p, 0.0, 1.0, {"value": r_px})


func _haewon_sys() -> Object:
	var rr: Run = Game.run_root as Run
	return rr.haewon if rr != null else null


## 소금 정화: 원 안 살 알갱이 제거(개당 살기 −0.02, 01 캐논 3.2.6). 반환: 제거 수.
## TODO(haewon): HaewonSystem.cleanse_circle(pos: Vector2, r_px: float, max_n: int) -> int 공개 API — 생기면 자동으로 쓴다.
func _purge(c: Vector2, r_px: float, max_n: int) -> int:
	var hs: Object = _haewon_sys()
	if hs == null or not hs.has_method(&"cleanse_circle"):
		return 0
	return int(hs.call(&"cleanse_circle", c, r_px, max_n))


## 길베 트레일 자체 피해(베가르기·작두다리): 4초 궤적을 0.5u 간격으로 표본, 폭 trail_width.
func _trail_damage() -> void:
	var rr: Run = Game.run_root as Run
	var em: EnemyManager = enemies()
	if rr == null or rr.gilbe == null or em == null:
		return
	var tr: GilbeTrail = rr.gilbe
	var cnt: int = tr.count
	if cnt < 2:
		return
	var r: float = s("trail_width", 0.8) * 0.5 * K.UNIT_PX
	var last: Vector2 = Vector2.INF
	for k in cnt:
		var p: Vector2 = tr.point(k)
		if last != Vector2.INF and p.distance_squared_to(last) < 256.0:
			continue
		last = p
		var n: int = em.query_circle(p, r, _q)
		for j in n:
			var i: int = _q[j]
			if (em.flags[i] & EnemyManager.F_DYING) == 0 and can_hit(i, 0.45):
				deal(i, s("trail_dmg", 10.0), Vector2.ZERO, 0.0, 1.0, F_NO_SFX)
	_trail_flash = Game.game_tick


# ─── 연출 ────────────────────────────────────────────────────────────

const FLAG_FX: Array[StringName] = [&"vfx_obanggi_flag_cheong", &"vfx_obanggi_flag_jeok", &"vfx_obanggi_flag_hwang", &"vfx_obanggi_flag_baek", &"vfx_obanggi_flag_heuk"]
const OBANG_OFFS: Array[Vector2] = [Vector2(1, 0), Vector2(0, 1), Vector2(0, 0), Vector2(-1, 0), Vector2(0, -1)]   # 청 동 · 적 남 · 황 중앙 · 백 서 · 흑 북
## 삼물씻김 세 웅덩이(M7, 검토 12-16): 맑은물(0) 바탕 빈 한지 물가 · 쑥물(1) · 향물(2) 금빛 — 셋 다 쑥물과 같은 그림(ssukmul_pool.js tone)의
## 판정 원 크기 사다리 루프. 옛 고정 크기 한지 웅덩이 + 1px 점선(§5 금지)을 대신한다.
## M7 3차(진화): 쑥물도 삼물 전용 웅덩이(검 쑥물 + 2px 청록 물가 + 세 갈래 씻김 물살 + 샘 고갱이) — 바탕 쑥물 웅덩이를 빌리지 않는다.
const SAM_POOL: Array[StringName] = [&"vfx_sammul_pool_clear", &"vfx_sammul_pool_ssuk", &"vfx_sammul_pool_hyang"]
## 삼물 착지 물보라(원샷, 0f = 판정 원 전체 2px 뜨거운 고리 + 물빛 터짐): 0.3초 간격 맑은물 → 쑥물 → 향물 세 번 친다.
const SAM_SPLASH: Array[StringName] = [&"vfx_sammul_splash_clear", &"vfx_sammul_splash_ssuk", &"vfx_sammul_splash_hyang"]
const SAM_GLOB: StringName = &"vfx_sammul_glob"            # 삼물 던지는 덩이(세 물빛 삼태극, 24×22 루프)
const PILLAR_FX: Array[StringName] = [&"vfx_obangjin_pillar_cheong", &"vfx_obangjin_pillar_jeok", &"vfx_obangjin_pillar_hwang", &"vfx_obangjin_pillar_baek", &"vfx_obangjin_pillar_heuk"]
## 오방진 기둥: 솟음(원샷 12f, 마지막 프레임 = 선 깃발) 뒤 서 있는 깃발 루프(0f = 솟음 마지막 프레임 → 이음매 없음).
const PILLAR_IDLE: Array[StringName] = [&"vfx_obangjin_pillar_cheong_idle", &"vfx_obangjin_pillar_jeok_idle", &"vfx_obangjin_pillar_hwang_idle", &"vfx_obangjin_pillar_baek_idle", &"vfx_obangjin_pillar_heuk_idle"]
const TRAIL_SHIMMER: StringName = &"vfx_begareugi_shimmer"  # 길베 트레일 피해 반짝(27×27, 피벗 = 표본점 = 판정 원 중심) — feel.fx_trail 없을 때
## M7 재제작 3차(docs/redesign/10): 진화 4종의 새 시트(크기 사다리, 1배). 진화 feel 은 원본 무구 feel 위에 덮이므로 진화 자기 feel 에 없는 키는
## 원본 시트(소금 고리·결계, 오방기 나침 장판·꽂힘, 길베 천)를 물려받아 진화가 원본과 똑같이 보였다. 진화 자기 feel·params.feel 에 같은 키가
## 있으면 그 값이 먼저 — weapons.json 이 이 키들로 바뀌면 이 표는 같은 값을 넣을 뿐이다. 시트가 없으면(placeholder) 넣지 않는다.
## 길베 천 갈래(fx_zone 천 칸 · fx_cast 깔림 · fx_prop 끝단 · fx_pillar 두루마리)는 _draw_cloth 가 읽는다(없으면 CLOTH* 바탕 길베).
const M7_FEEL: Dictionary = {
	"evo_bujeong_gasim": {"fx_cast": &"vfx_bujeong_gasim_cast", "fx_zone": &"vfx_bujeong_gasim_barrier"},
	"evo_obangjin": {"fx_cast": &"vfx_obangjin_cast", "fx_zone": &"vfx_obangjin_zone"},
	"evo_begareugi": {"fx_zone": &"vfx_begareugi_cloth", "fx_cast": &"vfx_begareugi_cloth_unfold", "fx_prop": &"vfx_begareugi_cloth_head", "fx_pillar": &"vfx_begareugi_cloth_roll"},
}
const STRIKE_PURGE: int = 1                                # schedule_strike code: 부정가심 정화 폭발(판정 반경을 시트 사다리 값으로 넘긴다)

## M7 시트(docs/redesign/10 §4·§5): 판정 반경·폭마다 따로 그린 크기 사다리 + 16 방향 줄, 1배. 그림 끝 = 판정 끝.
const SSUK_POOL: StringName = &"vfx_ssukmul_pool"          # 판정 원 크기 쑥물 웅덩이(루프, 수명 내내) — r = zr
const SSUK_SPLASH: StringName = &"vfx_ssukmul_splash"      # 착지 물보라(원샷, 0f = 판정 원 전체 2px 한지 고리)
const SSUK_GLOB: StringName = &"vfx_ssukmul_glob"          # 던지는 물 덩이(선딜 포물선)
const SALT_BARRIER: StringName = &"vfx_sogeum_barrier"     # 소금 결정 울타리(루프, 수명 내내) — feel.fx_zone 이 없을 때
const ZONE_FX: Array[StringName] = [&"vfx_obanggi_zone_cheong", &"vfx_obanggi_zone_jeok", &"vfx_obanggi_zone_hwang", &"vfx_obanggi_zone_baek", &"vfx_obanggi_zone_heuk"]
const OBANG_PLANT: StringName = &"vfx_obanggi_plant"       # 깃발 꽂힘(원샷, 0f = 판정 원 전체 흰 섬광)
const BUFF_FX: Array[StringName] = [&"vfx_obanggi_buff_cheong", &"vfx_obanggi_buff_jeok", &"vfx_obanggi_buff_hwang", &"vfx_obanggi_buff_baek"]
const CLOTH: StringName = &"vfx_gilbe_cloth"               # 천 한 칸(16px, 루프) — w = 판정 폭
const CLOTH_UNFOLD: StringName = &"vfx_gilbe_cloth_unfold" # 칸 깔림: 0f 판정 가장자리 예고선 · 1~3f 깔림
const CLOTH_HEAD: StringName = &"vfx_gilbe_cloth_head"     # 천 끝단 술(루프)
const CLOTH_ROLL: StringName = &"vfx_gilbe_cloth_roll"     # 말린 천 두루마리(펼침·걷힘)
const CLOTH_UNF_S: float = 0.25                            # 머리까지 펼치는 시간
const CLOTH_LAY_S: float = 0.15                            # 칸 하나가 내려앉는 시간(깔림 1~3f)
const CLOTH_ROLLUP_S: float = 0.3                          # 수명 끝 걷힘(소멸 예고)
var _buf_on: int = 0                                       # 무당이 서 있는 오방 버프 색 비트(tick 이 채운다, 렌더 전용)
const SHIMMER_RUN_S: float = 0.2                           # 베가르기 길 반짝이 무당 발 → 꼬리로 달리는 시간
var _shim_pts: PackedVector2Array = PackedVector2Array()   # 반짝 표본점(렌더 전용, 프레임마다 다시 채움 — 할당 재사용)


func draw_ground(ci: CanvasItem) -> void:
	var now: int = Game.anim_tick()
	var at: float = Game.anim_time()
	var place: String = _place()
	var rp: Vector2 = render_origin() - player_pos()
	var line: bool = place == "line"
	var lw: float = _line_w() if line else 0.0
	for z in MAX_ZONES:
		if zlife[z] <= 0.0 or zland[z] > 0.0:
			continue
		var age: float = float(now - ztick[z]) / K.TICK_HZ
		var c: Vector2 = Vector2(zx[z], zy[z]) + (rp if place == "follow" else Vector2.ZERO)
		if line:
			_draw_cloth(ci, z, c, age, at, lw)          # 길베: 걷힘이 소멸 예고(깜박이지 않는다)
			continue
		# 소멸 예고(design/19 §5.2 C): 사라지기 0.3초 전부터 2f 간격 깜박
		if zlife[z] < 0.3 and (now / 2) % 2 == 0:
			continue
		match place:
			"flag", "obangjin":
				# 오방기: 색마다 판정 원 크기 장판(불꽃 이빨 테 = 판정 끝). 오방진은 오방색 나침 장판.
				# 꽂힘 원샷(0f 판정 원 전체 흰 섬광 → 금 이빨)이 처음 0.1초는 홀로, 그 뒤 장판 위에 겹친다.
				# 오방진(M7 진화): 진 놓기 원샷(0f 판정 원 전체 흰 2px + 마름모·십자 + 네 방위 흰 빛기둥 → 네 머리가 테를 돌아 진을 닫음).
				var plant: StringName = OBANG_PLANT
				if place == "obangjin" and fx_name("fx_cast") != &"":
					plant = fx_name("fx_cast")
				var plant_on: bool = age < sheet_len(plant)
				if age >= 0.1 or not plant_on:
					var zfx: StringName = ZONE_FX[zkind[z]] if place == "flag" else fx_name("fx_zone")
					if not draw_sheet(ci, zfx, c, at + float(z) * 0.15, 0, Color.WHITE, true, zr[z]):
						draw_dotted_ring(ci, c, zr[z], K.COL_HANJI_DK, 2, at * 0.5)
				if plant_on and not draw_sheet(ci, plant, c, age, 0, Color.WHITE, true, zr[z]) and age < 0.1:
					draw_ring(ci, c, zr[z], K.COL_HANJI, 2.0)
			"dense":
				# 웅덩이: 판정 원 크기(물가 = 판정 끝), 수명 내내 루프. 삼물씻김은 종류마다 제 물빛(맑은물 · 쑥물 · 향물).
				var sam: bool = bool(params.get("sammul", false))
				var pool: StringName = SAM_POOL[clampi(zkind[z], 0, 2)] if sam else SSUK_POOL
				if not draw_sheet(ci, pool, c, at + float(z) * 0.1, 0, Color.WHITE, true, zr[z]):
					draw_dotted_ring(ci, c, zr[z], K.COL_HANJI_DK, 3, at)
				# 착지 물보라(원샷): 루프 강제 + 나이로 끊는다 — 64px 원샷 예산에 첫 프레임(판정 원 전체)이 잘리지 않게.
				# 삼물씻김은 물마다 제 물보라(맑은물 흰 · 쑥물 청록 · 향물 금) — 0.3초 간격 세 번.
				var spl: StringName = SAM_SPLASH[clampi(zkind[z], 0, 2)] if sam else SSUK_SPLASH
				if age < sheet_len(spl):
					draw_sheet(ci, spl, c, age, 0, Color.WHITE, true, zr[z])
			_:
				# 소금 결계(self · follow): 0.5초 놓기(0f 판정 원 전체 흰 2px → 결정이 시계 방향으로 솟음) → 결정 울타리 루프.
				var cast: StringName = fx_name("fx_cast")
				var cast_on: bool = age < sheet_len(cast) and draw_sheet(ci, cast, c, age, 0, Color.WHITE, true, zr[z])
				if not cast_on:
					var bar: StringName = fx_name("fx_zone")
					if bar == &"":
						bar = SALT_BARRIER
					if not draw_sheet(ci, bar, c, at + float(z) * 0.1, 0, Color.WHITE, true, zr[z]):
						draw_dotted_ring(ci, c, zr[z], K.COL_HANJI, 2, at)
	# 길베 트레일 피해 반짝(베가르기·작두다리): 피해 틱마다 원샷 한 번 — _trail_damage 와 같은 표본점(16px 간격)에, 피벗 = 판정 원 중심.
	# 0f = 흰 고갱이 + 네 갈래 별(팔 r12 ≈ 판정 반경 12.8) → 금실 불똥이 식는다. 이웃 별이 겹쳐 25px 반짝 띠가 궤적 전체를 덮는다.
	if bool(params.get("gilbe_trail", false)):
		var sfx: StringName = fx_name("fx_trail")
		if sfx == &"":
			sfx = TRAIL_SHIMMER
		var fa: float = float(now - _trail_flash) / K.TICK_HZ
		var rr: Run = Game.run_root as Run
		if fa >= 0.0 and fa < sheet_len(sfx) + SHIMMER_RUN_S and rr != null and rr.gilbe != null:
			var tr: GilbeTrail = rr.gilbe
			var last: Vector2 = Vector2.INF
			_shim_pts.clear()
			for k2 in tr.count:
				var p: Vector2 = tr.point(k2)
				if last != Vector2.INF and p.distance_squared_to(last) < 256.0:
					continue
				last = p
				_shim_pts.append(p)
			# 검토 12-16(2차): 반짝이 궤적 전체에서 한꺼번에 깜박이면 1배에서 '길이 벤다'가 안 읽혔다 →
			# 무당 발(가장 새 표본)에서 꼬리(가장 옛 표본)로 0.2초 동안 금빛이 달려 내려간다(피해 틱마다, 시트 0.25초 + 달림 0.2초 < 틱 0.5초).
			var np: int = _shim_pts.size()
			for k3 in np:
				var lag: float = float(np - 1 - k3) / float(maxi(np - 1, 1))
				var ts: float = fa - lag * SHIMMER_RUN_S
				if ts >= 0.0 and ts < sheet_len(sfx):
					draw_sheet(ci, sfx, _shim_pts[k3], ts, 0, Color.WHITE, true)


## 루프 시트 한 프레임(1배, 몸 상자 구멍·원샷 예산 없이). ang 이 유한하면 16 방향 줄. 반환 false = 시트 없음.
## 쓰는 곳: 무당 발밑 버프 표(구멍에 지워지면 안 됨) · 길베 천 칸(바닥 층, 무당 몸 아래 — draw_sheet 의 몸 상자 구멍이
## 천 가운데에 60×76 네모 빈칸을 냈다, 캡처 zone_gilbe_l8 f14).
func _draw_loop_frame(ci: CanvasItem, fx_id: StringName, pos: Vector2, t: float, ang: float = INF) -> bool:
	var fx: Dictionary = VfxLib.get_fx(fx_id)
	if bool(fx.get("placeholder", true)):
		return false
	var regs: Array = VfxLib.regions_for(fx, ang)
	if regs.is_empty():
		return false
	var r: Rect2 = regs[int(maxf(t, 0.0) * float(fx["fps"])) % regs.size()]
	ci.draw_texture_rect_region(fx["texture"], Rect2(K.rndv(pos) - K.rndv(fx["pivot"]), r.size), r)
	return true


## 판정 폭(px) — tick() 의 w 와 같은 식.
func _line_w() -> float:
	return maxf(s("width", 0.8), 0.4) * K.UNIT_PX * sqrt(area_mult())


## 16 방향 한 칸 벡터(정수, |S| = 15.6~16.2): 천 칸 간격이자 방향 줄. 각도 0 = 동, 시계 방향 +.
static func _snap16(d: Vector2) -> Vector2:
	var k: int = posmod(roundi(d.angle() / (TAU / 16.0)), 16)
	var a: float = float(k) * TAU / 16.0
	return Vector2(roundf(16.0 * cos(a)), roundf(16.0 * sin(a)))


## 길베 천(M7): 판정 선분(시작 c, 방향 zd, 길이 zr, 폭 w)을 16px 칸 n 개로 깐다 — 그림 폭 = 판정 폭(사다리), 방향 = 16 방향 줄.
## 0f: 아직 안 깔린 칸도 가장자리 예고선(흰 두 줄)을 그려 첫 프레임에 판정 길이·폭 전체가 보인다 → 두루마리가 0.25초에 머리까지
## 굴러가며 칸을 내려놓는다 → 수명 내내 주름이 살랑이는 루프 → 마지막 0.3초 두루마리가 머리에서 꼬리로 천을 걷는다.
func _draw_cloth(ci: CanvasItem, z: int, c: Vector2, age: float, at: float, w: float) -> void:
	var sv: Vector2 = _snap16(Vector2(zdx[z], zdy[z]))
	var ang: float = sv.angle()
	var n: int = maxi(1, roundi(zr[z] / sv.length()))
	var c0: Vector2 = K.rndv(c)
	# 천 갈래: 진화(베가르기)는 feel(M7_FEEL) 의 금실 단·찢김 천 — 바탕 길베와 같은 피벗·16 방향 줄·폭 사다리·프레임 수라 그대로 바꿔 낀다.
	var body: StringName = VfxLib.variant(_cloth_id("fx_zone", CLOTH), w)
	var lay: StringName = VfxLib.variant(_cloth_id("fx_cast", CLOTH_UNFOLD), w)
	var dt: float = CLOTH_UNF_S / float(n)
	var shown: int = n
	var roll_at: int = -1
	var rolling_up: bool = zlife[z] < CLOTH_ROLLUP_S
	if rolling_up:
		shown = n - int((1.0 - zlife[z] / CLOTH_ROLLUP_S) * float(n))
		roll_at = shown
	elif age < CLOTH_UNF_S:
		roll_at = mini(n, int(age / dt) + 1)
	for i in shown:
		var p: Vector2 = c0 + sv * float(i)
		var tk: float = age - float(i) * dt
		if tk < 0.0:
			_draw_loop_frame(ci, lay, p, 0.0, ang)
		elif tk < CLOTH_LAY_S:
			_draw_loop_frame(ci, lay, p, tk + 0.05, ang)
		else:
			_draw_loop_frame(ci, body, p, at, ang)   # 전역 시각: 칸이 이어져 주름 물결이 천 전체를 흐른다
	if roll_at >= 0:
		_draw_loop_frame(ci, VfxLib.variant(_cloth_id("fx_pillar", CLOTH_ROLL), w), c0 + sv * float(roll_at), age, ang)
	var head: StringName = VfxLib.variant(_cloth_id("fx_prop", CLOTH_HEAD), w)
	if not rolling_up:
		_draw_loop_frame(ci, head, c0 + sv * float(n), at, ang)
	_draw_loop_frame(ci, head, c0, at + 0.4, ang + PI)


## 천 갈래 시트 id: feel 키가 천 시트(이름에 "_cloth")면 그것, 아니면 바탕 길베 상수. 길베 원본 fx_cast(vfx_gilbe_cloth_unfold)는 상수와 같다.
func _cloth_id(key: String, fallback: StringName) -> StringName:
	var f: StringName = fx_name(key)
	if f == &"" or not String(f).contains("_cloth"):
		return fallback
	return f


## 오방 버프 표(WeaponManager 'Markers' 층 — 무당 둘레 흐림 없음, 무당 z6 아래): 무당 발밑 타원(금 고리 바깥) 1/4 씩 제 색 +
## 몸 옆(±20~25px, 몸 상자 밖) 같은 색 꺾쇠가 오른다. 작은 시트라 구멍 없이 한 프레임(몸과 겹치는 곳은 무당 그림이 덮는다).
func draw_markers(ci: CanvasItem) -> void:
	if _buf_on == 0:
		return
	var place: String = _place()
	if place == "flag" or place == "obangjin":
		var feet: Vector2 = render_origin()
		var at: float = Game.anim_time()
		for kb in 4:
			if (_buf_on & (1 << kb)) != 0:
				_draw_loop_frame(ci, BUFF_FX[kb], feet, at)


func draw(ci: CanvasItem) -> void:
	var now: int = Game.anim_tick()
	var place: String = _place()
	var wp: float = windup_prog()
	if wp >= 0.0:
		draw_windup_hand(ci, move_dir())
		if place == "dense" and _wu_target != Vector2.INF:
			# 투척 포물선: 손 → 목표, 정점 높이 24px
			var h: Vector2 = hand_point((_wu_target - player_pos()).normalized())
			var t: float = wp
			var q: Vector2 = h.lerp(_wu_target + Vector2(0, -4), t) + Vector2(0, -24.0 * 4.0 * t * (1.0 - t))
			var glob: StringName = SAM_GLOB if bool(params.get("sammul", false)) else SSUK_GLOB
			if not draw_sheet(ci, glob, q, Game.anim_time(), 0, Color.WHITE, true):   # M7: 쑥잎 든 물 덩이 · 삼물은 세 물빛 삼태극 덩이
				ci.draw_rect(Rect2(K.rndv(q) - Vector2(2, 2), Vector2(5, 4)), K.COL_HANJI_DK)
				ci.draw_rect(Rect2(K.rndv(q) - Vector2(1, 1), Vector2(3, 2)), K.COL_HANJI)
			if (now / 2) % 2 == 0:
				draw_dotted_ring(ci, _wu_target, _radius(), col_dk(), 2)
		elif place == "self" or place == "obangjin":
			if (now / 2) % 2 == 0:
				draw_ring(ci, render_origin(), _radius(), col_dk())
	# 서 있는 소품: 오방기 깃발 · 오방진 기둥
	var at: float = Game.anim_time()
	# 오방 버프 표는 draw_markers(상태 표 층)로 옮겼다.
	for z in MAX_ZONES:
		if zlife[z] <= 0.0 or zland[z] > 0.0:
			continue
		var c: Vector2 = Vector2(zx[z], zy[z])
		if zlife[z] < 0.3 and (now / 2) % 2 == 0:
			continue
		if place == "flag":
			if not draw_sheet(ci, FLAG_FX[zkind[z]], c, at + float(z) * 0.15, 0, Color.WHITE, true):
				draw_sheet(ci, fx_name("fx_prop"), c, at, 0, Color.WHITE, true)
		elif place == "obangjin":
			var age: float = float(now - ztick[z]) / K.TICK_HZ
			# 진이 무당 발밑에 서면(검토 11-26): 가운데 황 기둥은 무당 몸 한가운데를 세로로 가려 그리지 않는다.
			# M7 기둥(40×64 오방 깃발, 피벗 = 깃대 발): 남쪽 깃발은 판정 원 위(무당 r px 아래)에 서므로 옛 α0.5 '피 기둥' 처리는 없앴고,
			# 청 깃발은 시트가 이미 청록(cr)이라 옛 PILLAR_EAST_TINT 를 걸지 않는다(금 창끝·흰 고갱이가 연두로 변했다).
			# 솟음은 나이로 한 번(원샷) → 서 있는 깃발 루프(age − 솟음 길이, 0f = 솟음 끝 프레임). 둘 다 _draw_loop_frame 으로 그려
			# 진화 원샷 첫 2f ×2 가산 겹침(64px 기둥이 120px 갈색 빛줄기로 두 겹)을 받지 않는다.
			var on_pl: bool = c.distance_squared_to(render_origin()) < 24.0 * 24.0
			for k in 5:
				if k == 2 and on_pl:
					continue
				var pp: Vector2 = c + OBANG_OFFS[k] * zr[z]
				var rise_l: float = sheet_len(PILLAR_FX[k])
				if age < rise_l:
					_draw_loop_frame(ci, PILLAR_FX[k], pp, maxf(age, 0.0))
				elif not _draw_loop_frame(ci, PILLAR_IDLE[k], pp, age - rise_l):
					_draw_loop_frame(ci, PILLAR_FX[k], pp, maxf(rise_l - 0.01, 0.0))


func tier_area_k() -> float:
	return 0.5


## M2-F 발자국: 내려앉은 장판 = 원(상시 반짝) · 길베 천(줄) = 천 띠 선분(시작점에서 이동 방향으로 길이 zr, 폭 width).
## 길베 트레일(무당 고리 궤적)은 그 궤적이 실제로 피해를 줄 때(gilbe_trail: 베가르기·작두다리)만 측정 전용 선분으로 더한다.
## (M2-G 고침: 천을 반경 zr(6.5u = 208px) 원으로 재 9:00 덮음 0.66 이 나왔고, 피해 없는 고리 궤적까지 더했다.)
func footprint(fp: TierFx) -> void:
	var t: int = vis_tier()
	var line: bool = _is_line()
	var lw: float = maxf(s("width", 0.8), 0.4) * K.UNIT_PX * sqrt(area_mult())
	for z in MAX_ZONES:
		if zlife[z] <= 0.0 or zlife[z] > zdur[z]:
			continue
		var lf: float = clampf(zlife[z] / 0.3, 0.0, 1.0)
		var zc: Vector2 = Vector2(zx[z], zy[z])
		if line:
			fp.seg(zc, zc + Vector2(zdx[z], zdy[z]) * zr[z], lw, t, col_hi(), lf)
		else:
			fp.circle(zc, zr[z], t, col_hi(), TierFx.M_AREA, lf)
	if not bool(params.get("gilbe_trail", false)):
		return
	var rr: Run = Game.run_root as Run
	if rr == null or rr.gilbe == null:
		return
	var tr: GilbeTrail = rr.gilbe
	var w: float = s("trail_width", 0.8) * K.UNIT_PX
	var last: Vector2 = Vector2.INF
	for k in tr.count:
		var p: Vector2 = tr.point(k)
		if last == Vector2.INF:
			last = p
			continue
		if p.distance_squared_to(last) < 144.0:
			continue
		fp.mseg(last, p, w)
		last = p
