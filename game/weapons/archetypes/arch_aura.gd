class_name ArchAura
extends WeaponBase
## 원형 aura: 상시 원형 오라(방울: mode "aura") / 주기 확산 파동(장구 덩·호작도·작두: mode "pulse"). 소유: combat.
## params: mode(aura|pulse), downbeat(박 머리 고정 — 장구), ring2(장구 L5 후속 "쿵"), fear(호작도: 경악·경직·공포 증폭·등 뒤 강화)
##   jakdu(작두: 저정기 역보정·무적·T2 히트스톱·후속 충격파) · wave2(대작두 2파) · ring_judge(작두다리: 원 안 풀릴 기색 즉시 해원)
##   resonance(천음방울: 2박마다 공명 파동 + 풀릴 기색 끌어오기) · gideok(합장단: 기덕 2연 + 피격 반격) · sub_trail(작두다리: 길베 트레일 피해)
## 레벨 필드: dmg, area(u), kb(u), expand(s), ring2, fear, fear_amp, stagger, invuln, lowhp_k, pull_slow …

const PULSE_CAP: int = 6
## 호작도 세화(족자): 한지 바탕 · 위아래 축목 · 소나무 · 까치 · 줄무늬 범 얼굴. 마스터 팔레트만(괴황지·붉은 符자 금지 — ART_STYLE 2.2).
## 바닥 층(z −2, 플레이어 아래)에 등 뒤 머리 위로 그려 얼굴을 가리는 프레임이 없다. 펼침 = 위 축목 고정, 아래로 풀림.
const SEHWA_ROWS: PackedStringArray = [
	"......ss......",
	"rRRRRRRRRRRRRr",
	".BhhhhhhhhhhB.",
	".BHGGgHHHHHHB.",
	".BGgGGgHHKKHB.",
	".BHTGHHHKKKCB.",
	".BHTHHHHHKHCB.",
	".BHTHHHHHHHHB.",
	".BHTHHHHHHHHB.",
	".BHHYYHHYYHHB.",
	".BHYYYYYYYYHB.",
	".BHYKYYYYKYHB.",
	".BYKKYYYYKKYB.",
	".BYYYYKKYYYYB.",
	".BHYKYYYYKYHB.",
	".BHYYKKKKYYHB.",
	".BHHyYYYYyHHB.",
	".BHHHyKKyHHHB.",
	".BhhhhhhhhhhB.",
	"rRRRRRRRRRRRRr",
]
const SEHWA_COLS: Dictionary = {
	"s": "857154", "r": "7c674b", "R": "433426", "B": "b29d76", "H": "e9dcc0", "h": "d2c19c",
	"G": "26402b", "g": "3a5a3c", "T": "6b3a2a", "K": "1a1a1a", "C": "2a5caa", "Y": "e8b931", "y": "a97c1b",
}
static var _sehwa_tex: ImageTexture = null
var p_t: PackedFloat32Array = PackedFloat32Array()        # 남은 확산 시간(<= 0 비활성)
var p_len: PackedFloat32Array = PackedFloat32Array()
var p_r: PackedFloat32Array = PackedFloat32Array()        # 최대 반경 px
var p_dmg: PackedFloat32Array = PackedFloat32Array()
var p_kb: PackedFloat32Array = PackedFloat32Array()
var p_tick: PackedInt32Array = PackedInt32Array()         # 시작 game_tick(연출)
var p_hits: PackedInt32Array = PackedInt32Array()
var p_slam: PackedInt32Array = PackedInt32Array()         # 작두 강타 피드백: 0 없음 · 1 내리침 · 2 대작두 2파 · -1 이미 냄
var _hit_pulse: PackedByteArray = PackedByteArray()   # PULSE_CAP × CAPACITY (펄스별 1회 타격)
var _last_beat: int = -1
var _beats: int = 0
var _counter_cd: float = 0.0
var _res_tick: int = -100000
var _aura_hits: int = 0
# 손 무기·화려함(design/19 §5.2 C, §5.3 작두·방울 — 렌더 전용)
const FLOWER_CAP: int = 8              # 흰 무기 적중 '풀림 꽃'(같은 적 1초 1회)
var _fl_pos: PackedVector2Array = PackedVector2Array()
var _fl_tick: PackedInt32Array = PackedInt32Array()
var _fl_head: int = 0
var _fl_last: PackedInt32Array = PackedInt32Array()      # 적 슬롯별 마지막 꽃 틱
var _j2_tick: int = -100000                              # 작두 J2 무구당 0.5초 쿨다운
# 후반 보강(렌더 전용 기록 — 판정·난수 무관, 흔들기는 KillFx._h 해시만):
# 방울 '큰 박' — 많이 맞힌 박(≥6)을 1.2초에 한 번 크게: 휩쓸기 r+6 + 맞은 자리 십자. 예산은 WeaponManager.moment_grant.
const BH_CAP: int = 16
const SWEEP_SLOW: int = 10            # 보통 박 휩쓸기 틱 수(렌더 전용, 큰 박은 5틱)
const SWEEP_BIG: int = 6              # 크게(2회차): 충격파 퍼짐 0~5틱(보통·큰 박 같다), 그 뒤 4틱 띠 여운
const BH_NEAR_PX: float = 40.0        # 크게 큰 박 십자: 이 거리 안(무당 곁)은 그리지 않는다
const BH_BIG_MAX: int = 3             # 크게 큰 박 십자 수 상한
const COL_HWANG_DK: Color = Color(169.0 / 255.0, 124.0 / 255.0, 27.0 / 255.0)   # #a97c1b 황 어둠(진화 강조)
var _big_tick: int = -100000
var _down_pend: bool = false                             # 박 머리 틱 이후 아직 발사 전
var _bh_pos: PackedVector2Array = PackedVector2Array()   # 큰 박에 맞은 자리(십자)
var _bh_d: PackedFloat32Array = PackedFloat32Array()     # 그 자리까지 거리(px) — 휩쓸기 앞쪽이 지난 뒤 3틱
var _bh_n: int = 0
var _hit_c: PackedInt32Array = PackedInt32Array()        # 이번 박 적중 슬롯(재사용)
# 작두 갈라짐(jakdu_slam 순간): 땅이 갈래 6(대작두·작두다리 8)로 갈라진다. 54틱 쿨다운.
var _crack_tick: int = -100000
var _crack_org: Vector2 = Vector2.ZERO
var _crack_seed: int = 0
# M7 재제작(docs/redesign/10 §5): 판정 반경마다 1배로 따로 그린 시트(크기 사다리). 그림 중심 = 발밑 = 판정 중심, value = 실제 반경 px.
# 사다리가 없는 옛 시트(결합 작두다리 고리 등)는 예전 경로 그대로. 처음 그릴 때 한 번 본다(렌더 전용).
var _m7_cast: int = -1                 # fx_cast 가 크기 사다리 시트인가(-1 아직 모름)
var _cast_len: float = 0.0             # fx_cast 한 바퀴 길이(초)
var _field_fx: StringName = &""        # 방울 상시 범위 루프(fx_field 또는 <fx_cast>_field)
# 호작도 공포 표지(렌더 전용 기록 — 판정·난수 무관): 경악을 건 귀신 머리 위 범 얼굴. 같은 귀신은 한 칸(기간만 늘린다).
const FEAR_MK_CAP: int = 40
var _fm_slot: PackedInt32Array = PackedInt32Array()
var _fm_h: PackedInt32Array = PackedInt32Array()
var _fm_until: PackedInt32Array = PackedInt32Array()
var _fm_head: int = 0
# M7 펄스 시트 렌더 기록(시작 틱·반경): 판정 칸 p_* 가 재사용돼도 시트를 끝까지 그린다.
const PV_CAP: int = 8
var _pv_tick: PackedInt32Array = PackedInt32Array()
var _pv_r: PackedFloat32Array = PackedFloat32Array()
var _pv_fx: Array[StringName] = []      # 펄스마다 그릴 시트(빈 값 = fx_cast) — 합장단 기덕은 가벼운 기덕 시트
var _pv_head: int = 0
var _m7_res: int = -1                   # fx_ring(천음 공명)이 크기 사다리 시트인가(-1 아직 모름)
var _res_len: float = 0.0               # 공명 시트 길이(초)
## M7 재제작 3차(docs/redesign/10): 진화·결합 5종의 새 시트(크기 사다리, 1배). 진화 feel 은 원본 무구 feel 위에 덮이므로
## 진화 자기 feel 에 없는 키는 원본 시트(방울 박·장구 덩·작두 충격파·호작도 세화)를 물려받아 진화가 원본과 똑같이 보였다.
## 진화·결합은 이 표가 먼저 — data feel 에 남은 옛 id(작두다리 fx_prop = 대작두 날)를 덮는다. params.feel(런타임 덮어쓰기)이 있으면 그것이 먼저.
## weapons.json 이 이 키들로 바뀌면 이 표는 같은 값을 넣을 뿐이다. 시트가 없으면(placeholder) 넣지 않는다.
const M7_FEEL: Dictionary = {
	"evo_cheoneum_bangul": {"fx_cast": &"vfx_cheoneum_aura", "fx_field": &"vfx_cheoneum_aura_field", "fx_ring": &"vfx_cheoneum_pulse"},
	"evo_hapjangdan": {"fx_cast": &"vfx_hapjangdan_deong", "fx_gideok": &"vfx_hapjangdan_gideok"},
	"evo_sangun_pohyodo": {"fx_cast": &"vfx_sangun_roar", "fx_prop": &"vfx_sangun_sehwa"},
	"evo_daejakdu": {"fx_cast": &"vfx_daejakdu_shockwave", "fx_prop": &"vfx_daejakdu_blades"},
	"union_jakdu_dari": {"fx_cast": &"vfx_union_jakdu_dari_ring", "fx_prop": &"vfx_union_jakdu_dari_blades"},
}


## M7_FEEL 을 진화·결합 feel 에 넣는다(params.feel 에 없는 키만, 시트가 있을 때만).
func _apply_m7_feel() -> void:
	if kind == KIND_WEAPON:
		return
	var t: Dictionary = M7_FEEL.get(String(id), {})
	var pf: Variant = params.get("feel", null)
	for k: String in t:
		if pf is Dictionary and (pf as Dictionary).has(k):
			continue
		if bool(VfxLib.get_fx(t[k]).get("placeholder", true)):
			continue
		feel[k] = String(t[k])


func _on_setup() -> void:
	_apply_m7_feel()
	if bool(params.get("fear", false)) and _sehwa_tex == null and not _sheet_ok(fx_name("fx_prop")):
		_sehwa_tex = _build_sehwa()
	if bool(params.get("fear", false)):
		_fm_slot.resize(FEAR_MK_CAP)
		_fm_slot.fill(-1)
		_fm_h.resize(FEAR_MK_CAP)
		_fm_until.resize(FEAR_MK_CAP)
	p_t.resize(PULSE_CAP)
	p_t.fill(0.0)
	p_len.resize(PULSE_CAP)
	p_r.resize(PULSE_CAP)
	p_dmg.resize(PULSE_CAP)
	p_kb.resize(PULSE_CAP)
	p_tick.resize(PULSE_CAP)
	p_tick.fill(-100000)
	p_hits.resize(PULSE_CAP)
	p_slam.resize(PULSE_CAP)
	p_slam.fill(0)
	_pv_tick.resize(PV_CAP)
	_pv_tick.fill(-100000)
	_pv_r.resize(PV_CAP)
	_pv_fx.resize(PV_CAP)
	_pv_fx.fill(&"")
	_hit_pulse.resize(PULSE_CAP * EnemyManager.CAPACITY)
	_bh_pos.resize(BH_CAP)
	_bh_d.resize(BH_CAP)
	_hit_c.resize(512)
	_fl_pos.resize(FLOWER_CAP)
	_fl_tick.resize(FLOWER_CAP)
	_fl_tick.fill(-100000)
	if _is_aura() and is_white():
		_fl_last.resize(EnemyManager.CAPACITY)
		_fl_last.fill(-100000)
	if bool(params.get("gideok", false)):
		Events.player_damaged.connect(_on_player_damaged)
	if bool(params.get("sub_trail", false)):
		add_sub(&"drop_zone", {"place": "trail_only", "gilbe_trail": true, "base": "wpn_gilbe"}, {"trail_dmg": s("trail_dmg", 8.0), "trail_width": s("trail_width", 0.8), "cd": 0.5, "tick": 0.5}, "white")


func _on_dispose() -> void:
	if Events.player_damaged.is_connected(_on_player_damaged):
		Events.player_damaged.disconnect(_on_player_damaged)


func _is_aura() -> bool:
	return String(params.get("mode", "aura")) == "aura"


## 반경(px): 도량 × (신장 수 1당 방울 +6% · 호작도 +8%, 상한 ×3).
func _radius() -> float:
	var per: float = 0.0
	if _is_aura():
		per = 0.06
	elif bool(params.get("fear", false)):
		per = 0.08
	var sj: float = minf(float(sinjang()), 3.0) * per
	return s("area", 2.5) * K.UNIT_PX * area_mult() * (1.0 + sj)


func _jakdu_mult() -> float:
	if not bool(params.get("jakdu", false)):
		return 1.0
	var miss: float = 1.0 - clampf(Game.hp / maxf(1.0, Game.hp_max), 0.0, 1.0)
	return 1.0 + (s("lowhp_k", 1.5) - 1.0) * miss


func fire() -> void:
	var em: EnemyManager = enemies()
	if em == null:
		return
	if _is_aura():
		_aura_hits = 0
		var r: float = _radius()
		var n: int = em.query_circle(player_pos(), r, _q)
		var slow: float = s("pull_slow", 0.0)
		for k in n:
			var i: int = _q[k]
			if (em.flags[i] & EnemyManager.F_DYING) != 0:
				continue
			deal(i, s("dmg", 3.0), (em.pos_of(i) - player_pos()).normalized(), s("kb", 0.0))
			if _aura_hits < _hit_c.size():
				_hit_c[_aura_hits] = i             # 큰 박 십자 자리(렌더 전용)
			_aura_hits += 1
			if not _fl_last.is_empty() and (em.flags[i] & EnemyManager.F_PULLIL) != 0 and Game.game_tick - _fl_last[i] >= K.TICK_HZ:
				_fl_last[i] = Game.game_tick       # 풀림 꽃(렌더 전용 기록 — 판정 무관)
				_fl_pos[_fl_head] = em.pos_of(i) + Vector2(0, -roundf(em.body_h_of(i) * 0.5) - 4.0)
				_fl_tick[_fl_head] = Game.game_tick
				_fl_head = (_fl_head + 1) % FLOWER_CAP
			if slow > 0.0 and (em.flags[i] & EnemyManager.F_PULLIL) != 0:
				apply_status(i, &"st_dunhwa", s("cd", 0.6) + 0.1, slow)
		_try_big_beat(em)
		return
	var mult: float = _jakdu_mult()
	var main_p: int = _start_pulse(_radius(), s("dmg", 8.0) * mult, s("kb", 0.5))
	if bool(params.get("jakdu", false)):
		p_slam[main_p] = 2 if bool(params.get("wave2", false)) else 1   # 적중 ≥3 이면 jakdu_slam — 헛치면 흔들지 않는다
	# 장구 L5 후속 "쿵"(반박 뒤 50%) · 신장 수 1당 후속 고리(70%, 상한 +3)
	var half_beat: float = Beat.beat_len_sec() * 0.5
	if bool(params.get("ring2", false)):
		var extra: int = (1 if s("ring2", 0.0) > 0.0 else 0)
		var m: float = 0.5
		for k in extra + mini(sinjang(), 3):
			schedule_action(half_beat * float(k + 1), 1, Vector2.ZERO, m)
			m = 0.7
	if bool(params.get("gideok", false)):
		schedule_action(half_beat, 2, Vector2.ZERO, 1.0)
		schedule_action(half_beat * 1.5, 2, Vector2.ZERO, 1.0)
	if bool(params.get("jakdu", false)):
		var p: Player = Game.player as Player
		if p != null:
			p.hit.iframe_left = maxf(p.hit.iframe_left, s("invuln", 0.5))
		if bool(params.get("wave2", false)):
			schedule_action(0.4, 3, Vector2.ZERO, s("wave2_mult", 0.6))
		for k2 in mini(sinjang(), int(limit("amt_cap", 2))):
			schedule_action(0.4 * float(k2 + 1) + (0.4 if bool(params.get("wave2", false)) else 0.0), 4, Vector2.ZERO, 0.5)


## 방울 큰 박 판정(렌더 전용): 적중 ≥6 · 지난 큰 박에서 72틱 · (박 머리 뒤 첫 발사 또는 120틱 넘김) · 순간 예산 통과.
## 통과하면 맞은 자리를 기록한다(64px 안 먼저, 16칸). 시뮬·판정·난수는 건드리지 않는다.
func _try_big_beat(em: EnemyManager) -> void:
	var down: bool = _down_pend
	_down_pend = false
	var gt: int = Game.game_tick
	if _aura_hits < 6 or gt - _big_tick < 72 or not (down or gt - _big_tick > 120):
		return
	var wm: WeaponManager = mgr as WeaponManager
	if wm == null or not wm.moment_grant(2, 14, &"big_beat"):
		return
	_big_tick = gt
	_bh_n = 0
	var o: Vector2 = player_pos()
	var m: int = mini(_aura_hits, _hit_c.size())
	for pass_i in 2:
		for k in m:
			if _bh_n >= BH_CAP:
				return
			var i: int = _hit_c[k]
			var d: float = em.pos_of(i).distance_to(o)
			if (pass_i == 0) != (d <= 64.0):
				continue
			_bh_pos[_bh_n] = em.pos_of(i) + Vector2(0, -roundf(float(em.body_h_of(i)) * 0.5))
			_bh_d[_bh_n] = d
			_bh_n += 1


func _action(code: int, _dir: Vector2, mult: float) -> void:
	match code:
		1:
			_start_pulse(_radius(), s("dmg", 8.0) * mult, s("kb", 0.5) * 0.5)
		2:
			_start_pulse(s("gideok_r", 3.6) * K.UNIT_PX * area_mult(), s("gideok_dmg", 12.0), 0.3)
			var gfx: StringName = fx_name("fx_gideok")
			if _sheet_ok(gfx):
				_pv_fx[(_pv_head + PV_CAP - 1) % PV_CAP] = gfx   # 덩-기-덕: 기덕은 가벼운 고리 시트(렌더 기록 — 판정 무관)
			Audio.play_sfx(&"sfx_wpn_janggu", &"SFX", -10.0, 0.15)
		3:
			var w2: int = _start_pulse(_radius() * s("wave2_area", 1.3), s("dmg", 30.0) * _jakdu_mult() * mult, s("kb", 1.0) * 0.6)
			p_slam[w2] = 2                      # 대작두 2파: 킥 2px
		4:
			_start_pulse(_radius() * 1.2, s("dmg", 30.0) * _jakdu_mult() * mult, s("kb", 1.0) * 0.5)


func _start_pulse(r: float, dmg: float, kb: float) -> int:
	var best: int = 0
	for k in PULSE_CAP:
		if p_t[k] <= 0.0:
			best = k
			break
		if p_t[k] < p_t[best]:
			best = k
	p_len[best] = maxf(s("expand", 0.25), 0.1)
	p_t[best] = p_len[best]
	p_r[best] = r
	p_dmg[best] = dmg
	p_kb[best] = kb
	p_tick[best] = Game.game_tick
	p_hits[best] = 0
	p_slam[best] = 0
	_pv_tick[_pv_head] = Game.game_tick      # 렌더 기록(M7 시트 끝까지) — 판정 무관
	_pv_r[_pv_head] = r
	_pv_fx[_pv_head] = &""
	_pv_head = (_pv_head + 1) % PV_CAP
	var b0: int = best * EnemyManager.CAPACITY
	for k2 in EnemyManager.CAPACITY:
		_hit_pulse[b0 + k2] = 0
	return best


func _on_player_damaged(_amount: float, _src: StringName, _hp: float, _hpm: float) -> void:
	if _counter_cd > 0.0:
		return
	_counter_cd = s("counter_icd", 1.0)
	_start_pulse(s("counter_r", 3.0) * K.UNIT_PX * area_mult(), s("counter_dmg", 30.0), 0.6)


func tick(dt: float) -> void:
	_counter_cd = maxf(0.0, _counter_cd - dt)
	if Beat.is_downbeat_tick:
		_down_pend = true
	if bool(params.get("resonance", false)) and Beat.is_beat_tick and Beat.beat_index != _last_beat:
		_last_beat = Beat.beat_index
		_beats += 1
		if _beats % maxi(1, int(s("res_beats", 2))) == 0:
			_resonance()
	var em: EnemyManager = enemies()
	if em == null:
		return
	var o: Vector2 = player_pos()
	var fear: bool = bool(params.get("fear", false))
	var judge: bool = bool(params.get("ring_judge", false))
	var back: Vector2 = -move_dir()
	for p in PULSE_CAP:
		if p_t[p] <= 0.0:
			continue
		p_t[p] -= dt
		var prog: float = 1.0 - clampf(p_t[p] / p_len[p], 0.0, 1.0)
		var r: float = p_r[p] * prog
		var n: int = em.query_circle(o, r, _q)
		var base_i: int = p * EnemyManager.CAPACITY
		for k in n:
			var i: int = _q[k]
			if _hit_pulse[base_i + i] != 0 or (em.flags[i] & EnemyManager.F_DYING) != 0:
				continue
			_hit_pulse[base_i + i] = 1
			var d: Vector2 = em.pos_of(i) - o
			var kd: Vector2 = d.normalized() if d.length_squared() > 0.01 else Vector2.RIGHT
			var f: int = em.flags[i]
			if judge and (f & EnemyManager.F_PULLIL) != 0 and (f & EnemyManager.F_ELITE_PLUS) == 0:
				em.force_haewon(i, &"ring")
				p_hits[p] += 1
				continue
			var m: float = 1.0
			if fear and kd.dot(back) > 0.3:
				m = 1.3                       # 등 뒤 반원 강화(세화)
			deal(i, p_dmg[p], kd, p_kb[p], m)
			p_hits[p] += 1
			if p_slam[p] > 0 and p_hits[p] == 1 and Game.game_tick - _j2_tick >= 30 and new_hitstop_on():
				# J2(design/19 §5.0): 무거운 무구 첫 적중 16ms + 킥 1px(무구당 0.5초). 3마리 이상이면 아래 J3(jakdu_slam)
				_j2_tick = Game.game_tick
				Juice.hitstop(16, 2)
				Juice.kick(Vector2.DOWN, 1)
			if fear:
				apply_status(i, &"st_gyeongak", s("fear", 1.5) * dur_mult())
				apply_status(i, &"st_gyeongjik", s("stagger", 0.3))
				_note_fear(em, i, s("fear", 1.5) * dur_mult())
				if s("fear_amp", 0.0) > 0.0:
					(mgr as WeaponManager).set_fear(i, s("fear", 1.5) * dur_mult(), s("fear_amp", 0.0))
		if p_slam[p] > 0 and p_hits[p] >= int(_feel_f("hitstop_min_hits", 3)):
			# GAME_FEEL 3.1·5.1: 작두 내리침 적중 ≥3 → jakdu_slam(T2 50ms · 아래 킥 1px · 트라우마 .25). 적중 순간에 한 번.
			Juice.feedback_event("jakdu_slam", Vector2.DOWN)
			if p_slam[p] == 2:
				Juice.kick(Vector2.DOWN, 2)      # 대작두(진화): 킥 2px(가장 무거운 무구)
			p_slam[p] = -1
			# 작두 갈라짐(렌더 전용 기록): 무구당 54틱, 순간 예산 통과 시
			if Game.game_tick - _crack_tick >= 54 and mgr != null and (mgr as WeaponManager).moment_grant(3, 21, &"crack"):
				_crack_tick = Game.game_tick
				_crack_org = o
				_crack_seed = fires_total


## 공포 표지 기록(렌더 전용): 경악을 건 귀신(슬롯·핸들)과 끝 틱. 같은 귀신이면 그 칸의 끝 틱만 늘린다. 판정·난수 무관.
func _note_fear(em: EnemyManager, i: int, dur: float) -> void:
	if _fm_slot.is_empty():
		return
	var h: int = em.handle_of(i)
	var until: int = Game.game_tick + int(dur * K.TICK_HZ)
	for k in FEAR_MK_CAP:
		if _fm_slot[k] == i and _fm_h[k] == h:
			_fm_until[k] = maxi(_fm_until[k], until)
			return
	_fm_slot[_fm_head] = i
	_fm_h[_fm_head] = h
	_fm_until[_fm_head] = until
	_fm_head = (_fm_head + 1) % FEAR_MK_CAP


## 천음방울 공명: 반경 res_r 피해 + 풀릴 기색 끌어오기(초당 pull_spd u, 2박 주기분을 한 번에).
func _resonance() -> void:
	var em: EnemyManager = enemies()
	if em == null:
		return
	var o: Vector2 = player_pos()
	var r: float = s("res_r", 6.0) * K.UNIT_PX * area_mult()
	var n: int = em.query_circle(o, r, _q)
	var pull_u: float = s("pull_spd", 0.8) * Beat.beat_len_sec() * float(s("res_beats", 2))
	for k in n:
		var i: int = _q[k]
		if (em.flags[i] & EnemyManager.F_DYING) != 0:
			continue
		var d: Vector2 = o - em.pos_of(i)
		if (em.flags[i] & EnemyManager.F_PULLIL) != 0:
			deal(i, s("res_dmg", 5.0), d.normalized(), minf(pull_u, d.length() / K.UNIT_PX * 0.8), 1.0, F_PULL | F_NO_SFX)
		else:
			deal(i, s("res_dmg", 5.0), -d.normalized(), 0.0, 1.0, F_NO_SFX)
	_res_tick = Game.game_tick
	var pk: PickupManager = Game.pickups as PickupManager
	if pk != null and s("orb_pull_r", 0.0) > 0.0:
		pk.pull_all(o, s("orb_pull_r", 6.0) * K.UNIT_PX)      # 공명: 원혼 구슬 흡인


# ─── 연출 ────────────────────────────────────────────────────────────

static func _build_sehwa() -> ImageTexture:
	var h: int = SEHWA_ROWS.size()
	var w: int = SEHWA_ROWS[0].length()
	var img: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in h:
		var row: String = SEHWA_ROWS[y]
		for x in w:
			var ch: String = row[x]
			if SEHWA_COLS.has(ch):
				img.set_pixel(x, y, Color.html(String(SEHWA_COLS[ch])))
	return ImageTexture.create_from_image(img)


## 세화 족자(등 뒤·머리 위). 선딜 동안 풀리고, 발사 뒤 홀드+후딜+0.35초 유지, 마지막 0.15초 점멸.
func _draw_sehwa(ci: CanvasItem, o: Vector2) -> void:
	if _sehwa_tex == null:
		return
	var wp: float = windup_prog()
	var sf: float = since_fire()
	var keep: float = hold_s() + recovery_s() + 0.35
	var unroll: float = 0.0
	if wp >= 0.0:
		unroll = clampf(wp * 1.5, 0.0, 1.0)
	elif sf < keep:
		unroll = clampf(sf / 0.1, 0.0, 1.0) if windup_s() <= 0.0 else 1.0
		if sf > keep - 0.15 and (Game.anim_tick() / 3) % 2 == 0:
			return
	else:
		return
	var tw: int = SEHWA_ROWS[0].length()
	var th: int = SEHWA_ROWS.size()
	var body: int = th - 3                                  # 끈·위 축목(2줄)과 아래 축목(1줄) 사이
	var shown: int = 2 + int(roundf(float(body) * unroll))   # 위에서부터 보이는 줄 수(끈+축목 포함)
	var bx: float = -move_dir().x
	var tl: Vector2 = K.rndv(o + Vector2(roundf(bx * 9.0) - float(tw) * 0.5, -58.0))   # 아래 축목이 흑립 뒤로 들어가 등에 멘 듯(얼굴과 겹침 0 — 플레이어가 위 층)
	ci.draw_texture_rect_region(_sehwa_tex, Rect2(tl, Vector2(tw, shown)), Rect2(0, 0, tw, shown))
	ci.draw_texture_rect_region(_sehwa_tex, Rect2(tl + Vector2(0, shown), Vector2(tw, 1)), Rect2(0, th - 1, tw, 1))
	if sf < 0.05 and wp < 0.0:
		# 경악 파동 1f: 족자 테두리 적 섬광
		ci.draw_rect(Rect2(tl + Vector2(-1, 0), Vector2(tw + 2, shown + 2)), K.COL_JEOK_HI, false, 1.0)


func draw_ground(ci: CanvasItem) -> void:
	var o: Vector2 = render_origin()
	if bool(params.get("fear", false)):
		if _sheet_ok(fx_name("fx_prop")):
			_draw_sehwa_sheet(ci, o)
		else:
			_draw_sehwa(ci, o)
	# 작두 날 바닥(소품 시트): 바닥 층(z−2)에서 — 무기 층(z4)에 그리면 선딜·후딜 동안 무당 다리·홍철릭 아랫단을 덮었다(design/19 §5.1 그리기 순서)
	# M7: 날이 달아오른 동안(f6~15) = 무적 시간. 무적(invuln)+가라앉음까지 시트가 끝날 때까지 그린다(예전엔 홀드+후딜 0.4초에서 잘렸다).
	# 몸 아래로 나온 날 아랫부분은 무기 층에서 한 번 더(_draw_blades_front) — 바닥 층만이면 무당 그림자에 가려 보이지 않았다.
	if fx_name("fx_prop") != &"" and not bool(params.get("fear", false)):
		var wp0: float = windup_prog()
		if wp0 >= 0.0:
			draw_sheet(ci, fx_name("fx_prop"), _blades_pos(o), (Game.anim_time() - wu_anim_t0) * 0.5, 0, Color.WHITE, true)
		elif bool(params.get("jakdu", false)) and since_fire() < _blades_keep():
			# value 1.0 = M7 1배 경로(사다리 없는 시트라 variant 는 그대로): 진화·결합의 32px 원샷 시트는 draw_sheet 가 ×2 로 키우고
			# 몸 상자+16 을 비워, 작두다리 날이 2배 조각 + 1배 앞줄(_draw_blades_front)이 겹친 '줄무늬 받침대'로 보였다(리뷰 2차).
			draw_sheet(ci, fx_name("fx_prop"), _blades_pos(o), since_fire() + 0.25, 0, Color.WHITE, false, 1.0)
	if _is_aura() and _cast_m7():
		return                          # M7: 상시 범위는 무기 층의 방울 끈 루프(_draw_aura_m7) — 점선·원판·물결 띠는 그 그림이 대신한다
	if _is_aura():
		_draw_wave_wake(ci, o)
		# 상시 오라 테: 1px 점선 한지 α0.35(평시는 낮게 — 박 순간만 밝다, design/19 §5.2 C)
		var r: float = _radius()
		# 박 맥동 원판(2f, 한지 α0.14): 바닥 층(z−2)이라 잡귀·무당 아래에서 땅만 밝힌다 — 적 실루엣은 또렷이 남고
		# 무당 몸 상자 채움은 0(design/19 §5.1 그리기 순서 '−2 장판 채움'). 군중이면 끔.
		# 견본 리뷰: 반경 전체 원판은 너무 컸다 → 원판은 반경 64px 까지만(그 너머는 고리만), 큰 반경이면 α0.12.
		var bage: int = Game.anim_tick_cur - fire_anim_tick
		# 고리 정리 조정(4회차): 회색 원판은 '흙탕물 얼룩'으로 읽혔다(r4 블라인드 0:40 미술) → beat_disc 0 이면 뺀다.
		if bage >= 0 and bage < 2 and not fx_crowd() and (not ring_tidy() or rt_num("beat_disc", 0.0) > 0.0):
			var dr: float = minf(roundf(r), 64.0)
			ci.draw_circle(K.rndv(o), dr, Color(K.COL_HANJI, (0.12 if r > 64.0 else 0.14) * fx_alpha()))
		# 묶음 경로(RingBatch): 조각마다 draw_arc 1개 → 색마다 1개. 군중이면 조각 반(4개마다 1개)
		if ring_tidy():
			# 고리 정리(4회차): 상시 범위 표시는 이 점선 하나(aura_dot_alpha). 휩쓸기·점선 여운이 끝 반경(같은 반경)에 머무는 동안·큰 박 동안은 생략.
			var ns: int = int(rt_num("beat_strong_ticks", 6.0))
			var nf: int = int(rt_num("beat_fade_ticks", 4.0)) + int(rt_num("beat_echo_ticks", 10.0))
			var bg: int = Game.anim_tick_cur - _big_tick
			if (bage >= ns - 1 and bage < ns + nf) or (bg >= 0 and bg < ns + nf):
				return
			draw_dotted_ring(ci, o, r, Color(K.COL_HANJI, rt_num("aura_dot_alpha", 0.22)), 2 if not fx_crowd() else 4, 0.0, clampi(int(r / 3.0), 16, 64))
			return
		draw_dotted_ring(ci, o, r, Color(K.COL_HANJI, 0.35), 2 if not fx_crowd() else 4, 0.0, clampi(int(r / 3.0), 16, 64))


## 방울 박 물결 — 한 박 = 한 모양(재설계 M3 반복 2): 휩쓸기 고리(본 층 _draw_sweep_tidy)와 같은 중심(발밑)·같은 반경 곡선(_wave_r)에서
## 고리 안쪽을 따라오는 옅은 금 갈필 띠(가닥 3겹, α ≤ cover.wake_a 0.14 → 안쪽일수록 옅게). 고리가 끝 반경에 닿으면 띠도 거기 머물며
## 고리·점선 여운과 함께 사라진다(박 뒤 ≤ 0.33초). 예전 M3-G2 종소리 물결(다른 시간 0.45초·금 1px 고리·오라 원판 금 채움)은
## 손 → 발로 옮겨 가는 휩쓸기 고리와 중심이 어긋나 황토 초승달 두 겹으로 보여 뺐다. 바닥 층(z −2): 잡귀·무당 아래. 렌더 전용.
func _wave_r(age: int, r_end: float) -> float:
	var ns: int = int(rt_num("beat_strong_ticks", 6.0))
	var g: int = mini(age, ns - 1)
	var k: float = 1.0 - pow(1.0 - float(g) / float(maxi(1, ns - 1)), 2.0)
	return roundf(lerpf(rt_num("sweep_r0", 24.0), r_end, k))


func _draw_wave_wake(ci: CanvasItem, o: Vector2) -> void:
	var bb: BrushBatch = brush(ci)
	var fxa: float = fx_alpha()
	if bb == null or fxa <= 0.02:
		return
	var nowc: int = Game.anim_tick_cur
	var ns: int = int(rt_num("beat_strong_ticks", 6.0))
	var nf: int = int(rt_num("beat_fade_ticks", 4.0))
	var ec: int = int(rt_num("beat_echo_ticks", 10.0))
	var bage: int = nowc - _big_tick
	var big: bool = bage >= 0 and bage < ns + nf + ec
	var at: int = bage if big else nowc - fire_anim_tick
	if at < 0 or at >= ns + nf + ec:
		return
	var r_end: float = _radius() + (6.0 if big else 0.0)
	var rr: float = _wave_r(at, r_end)
	var fade: float = 1.0 if at < ns else 1.0 - float(at - ns) / float(maxi(1, nf + ec))
	var wa: float = minf(0.16, cover_v("wake_a", 0.14)) * fade * fxa
	if wa <= 0.004:
		return
	var evo: bool = kind != KIND_WEAPON
	var hole: Rect2 = tidy_hole()
	var seed0: int = brush_seed(0) + (_big_tick if big else fire_anim_tick) * 13
	for j in 3:
		var rj: float = rr - 3.0 - 4.0 * float(j)
		if rj < 8.0:
			break
		var col: Color = (TierFx.COL_GOLD_HI if (evo and j == 0) else BrushBatch.COL_PALE_GOLD)
		col.a = wa * (1.0 - 0.3 * float(j))
		var ph: float = float((seed0 + j * 97) % 628) * 0.01
		bb.arc_strand(o, rj, ph, ph + TAU, 2.0 if j == 0 else 1.5, col, seed0 + j, hole, 0.25)


func draw(ci: CanvasItem) -> void:
	var o: Vector2 = render_origin()
	var now: int = Game.anim_tick()
	var wp: float = windup_prog()
	if wp >= 0.0:
		draw_windup_hand(ci, move_dir())
		if (now / 2) % 2 == 0 or wp > 0.6:
			draw_ring(ci, o, _radius(), col_dk())
	var sf: float = since_fire()
	if _is_aura() and _cast_m7():
		_draw_aura_m7(ci, o, sf)
		return
	if _is_aura() and ring_tidy():
		_draw_aura_tidy(ci, o, now, sf)
		return
	if _is_aura():
		if sf < 0.5:
			if not draw_sheet(ci, fx_name("fx_cast"), o + Vector2(0, -2), sf):
				if sf < 0.1:
					draw_ring(ci, o, _radius(), col_hi())
		_draw_beat_pulse(ci, o, Game.anim_tick_cur)
		var rt: float = float(now - _res_tick) / K.TICK_HZ
		if rt >= 0.0 and rt < 0.35:
			if not draw_sheet(ci, fx_name("fx_ring"), o, rt):
				draw_ring(ci, o, s("res_r", 6.0) * K.UNIT_PX * area_mult() * clampf(rt / 0.25, 0.0, 1.0), K.COL_HANJI_DK)
		_draw_flowers(ci, Game.anim_tick_cur)
		return
	var m7: bool = _cast_m7()
	if bool(params.get("jakdu", false)):
		_draw_slam(ci, o, Game.anim_tick_cur)
		if not m7:
			_draw_crack(ci, Game.anim_tick_cur)     # M7 충격파 시트가 테까지 닿는 갈라짐을 직접 그린다
	if bool(params.get("fear", false)):
		_draw_fear_marks(ci)
	var fxc: StringName = fx_name("fx_cast")
	if m7:
		# M7: 발밑(판정 중심)에 펄스마다 실제 반경(도량·후속 ×1.2·기덕 반경 포함) 사다리 칸을 1배로 — 그림 끝 = 판정 끝.
		# 첫 프레임이 판정 원 전체, 띠 앞쪽이 판정 앞쪽과 같이 퍼진다. 절차 고리(같은 정보의 겹)는 그리지 않는다.
		# 판정 칸(p_*)은 퍼짐이 끝나면 다음 펄스가 다시 쓰므로(장구 '쿵'·작두 후속) 시트는 렌더 기록(_pv_*)에서 끝까지 그린다.
		# 합장단 기덕 펄스는 자기 시트(_pv_fx — 덩보다 짧아 끝나면 draw_sheet 가 스스로 그친다).
		for k in PV_CAP:
			var pa: float = float(now - _pv_tick[k]) / K.TICK_HZ
			if pa >= 0.0 and pa < _cast_len:
				draw_sheet(ci, fxc if _pv_fx[k] == &"" else _pv_fx[k], o, pa, 0, Color.WHITE, false, _pv_r[k])
		return
	for p in PULSE_CAP:
		var age: float = float(now - p_tick[p]) / K.TICK_HZ
		var ln: float = maxf(p_len[p], 0.1)
		if age < 0.0 or age > ln + recovery_s():
			continue
		if age < 0.6:
			draw_sheet(ci, fxc, o + Vector2(0, -4), age)
		var prog: float = clampf(age / ln, 0.0, 1.0)
		var r: float = p_r[p] * prog
		if age <= ln and ring_tidy():
			# 고리 정리(4회차): 펄스는 2px 1겹(r−3 겹·손 고리 뺌), 몸 상자+16 안은 비움. 칸을 못 받으면 1px α0.25.
			var th: Rect2 = tidy_hole()
			if strong_ok():
				if age < 0.04:
					draw_ring(ci, o, maxf(r, 6.0), K.COL_HANJI, 2.0, th)
				else:
					draw_ring(ci, o, r, col_main(), 2.0, th)
					# 조정(r4 블라인드 12:00 '붉은 고리가 어둡고 가늘어 배경에 묻힘'): 퍼지는 동안 안쪽 3px 에 밝은 1px(같은 무구 한 겹으로 읽힌다)
					if rt_num("pulse_hi", 1.0) > 0.0 and r - 3.0 >= 6.0:
						draw_ring(ci, o, r - 3.0, col_hi(), 1.0, th)
			else:
				draw_ring(ci, o, r, weak_col(col_main()), 1.0, th)
		elif age <= ln:
			if age < 0.04:
				# 첫 프레임(design/19 §5.0 ②): 2px 한지 고리 — 장구는 손 악기에서 시작(손 고리 1f)
				draw_ring(ci, o, maxf(r, 6.0), K.COL_HANJI, 2.0)   # ② 첫 프레임은 군중이어도 2px(design/19 §5.1 '끄지 않는다')
				if not bool(params.get("jakdu", false)) and not bool(params.get("fear", false)):
					var pl: Player = Game.player as Player
					if pl != null:
						draw_ring(ci, pl.hand_world(&"off"), 5.0, K.COL_HANJI, 2.0)
			else:
				draw_ring(ci, o, r, col_main(), 2.0)
				draw_ring(ci, o, maxf(0.0, r - 3.0), col_hi())
		else:
			# 후딜: 최대 반경 테가 2f 간격으로 점멸하며 사라짐
			if (now / 3) % 2 == 0:
				draw_ring(ci, o, p_r[p], Color(col_dk(), rt_num("rec_alpha", 0.25)) if ring_tidy() else col_dk())


## 방울 박 맥동 3f(design/19 §5.2 C): 손 악기에서 시작 — 1f 2px 한지 고리 + 손 고리 + 안쪽 원판 한지 α0.14(바닥 층)
## → 2f 1px 한지 번짐 → 3f 점선 한지_dk. 군중이면 원판만 끔(고리는 그대로). 무당 몸 상자 안 채움 α ≤0.15.
func _draw_beat_pulse(ci: CanvasItem, o: Vector2, now: int) -> void:
	# 3단(애니 프레임 ≈ 4~6틱): ① 2px 한지(군중도 그대로) → ② 1px 한지가 3px 바깥으로 번짐 → ③ 점선 한지_dk.
	# 틱 단위(0.1초)로 끝나면 후반 무리 속에서 거의 보이지 않았다(검토 11-26 weak 18:00 myatk_px 158).
	# 박 사이(cd 0.5초 = 30틱)를 거의 다 채운다: 0.1초 굵은 고리 → 0.13초 2색 번짐 → 0.23초 2px 점선 여운.
	# 군중이어도 같다 — 예전 1px·16틱은 후반 무리(18:00 weak) 캡처에서 박 순간이 아니면 아무것도 남지 않았다(myatk_px 158).
	# 예산은 점선 여운(④)으로 맞춘다: 선 굵기는 2px 그대로, 마디 수만 반.
	var age: int = now - fire_anim_tick
	var bage: int = now - _big_tick
	var big: bool = bage >= 0 and bage < 14
	if big:
		_draw_big_beat(ci, o, bage)
	if age < 0 or age >= 28:
		return
	var r: float = _radius()
	var pl: Player = Game.player as Player
	var hp: Vector2 = pl.hand_world(&"off") if pl != null else o + Vector2(0, -16)
	# 보통 박 휩쓸기는 0.17초(SWEEP_SLOW 틱)에 걸쳐 퍼진다 — 0.08초(5틱)는 무리 한가운데(64px 안)를 1~2틱만 지나갔다(검토: myatk_px 7347720 과 같음).
	if age < SWEEP_SLOW and not (big and bage == age):
		if fx_big():
			# 크게(2회차): 충격파 — 0~5틱에 퍼지고 6~9틱은 끝 반경에서 띠만 옅어진다
			_draw_sweep(ci, o, hp, r, mini(age, SWEEP_BIG - 1), false, SWEEP_BIG, age)
		else:
			_draw_sweep(ci, o, hp, r, age, false, SWEEP_SLOW)
	# 손 고리는 손 앵커(몸 옆) 중심이라 몸 상자를 가로지른다 — 상자 안 선분은 버린다(design/19 §5 새 표지 0px).
	var hole: Rect2 = body_hole()
	if age < 6:
		# (안쪽 원판은 바닥 층 draw_ground 에서 — 잡귀 위에 덮으면 무리가 뿌옇게 바랜다)
		draw_ring(ci, o, r, K.COL_HANJI, 2.0, hole)
		draw_ring(ci, o, r - 4.0, K.COL_HANJI, 1.0, hole)
		draw_ring(ci, hp, 4.0, K.COL_HANJI, 2.0, hole)
	elif age < 14:
		var g: float = floorf(float(age - 6) * 0.5)
		draw_ring(ci, o, r + g, K.COL_HANJI, 2.0, hole)
		draw_ring(ci, hp, 7.0, K.COL_HANJI, 1.0, hole)       # 손 고리: 한지_dk 는 무리 위에서 묻혔다(후반 보강)
	else:
		var rr: float = r + 4.0
		# 점선 여운: 군중이면 끝까지 한지(한지_dk 로 내려가면 후반 무리 속에서 사라졌다)
		var dc: Color = K.COL_HANJI if (age < 24 or fx_crowd()) else K.COL_HANJI_DK
		draw_dotted_ring(ci, o, rr, dc, 2)
		draw_dotted_ring(ci, o, rr + 1.0, dc, 2)


## 박 휩쓸기(후반 보강, 렌더 전용): age 0~span−1(보통 박 SWEEP_SLOW=10, 큰 박 5) 에 손 앵커 hp → 발밑 o 로 중심이 옮겨 가며 반경 12 → r_end 로 ease-out.
## 먹 1px(바깥) · 한지 2px · 한지_dk 1px(안쪽 3px). 64px 안(무리 한가운데)을 고리가 지나가게. 무당 몸 상자 안 선분은 버린다.
## evo_hi(천음 큰 박): 0~1틱 바깥 겹을 황 어둠 #a97c1b, 2~3틱 황 #e8b931 1px 한 바퀴.
func _draw_sweep(ci: CanvasItem, o: Vector2, _hp: Vector2, r_end: float, age: int, evo_hi: bool, span: int = 5, real_age: int = -1) -> void:
	var t: float = float(age) / float(span)
	var k: float = 1.0 - (1.0 - t) * (1.0 - t)
	if span == SWEEP_BIG and fx_big():
		k = 1.0 - pow(1.0 - float(age) / float(span - 1), 2.0)    # 0~5틱: 5틱째 끝 반경에 닿는다
	var rr: float = roundf(lerpf(12.0, r_end, k))
	var c: Vector2 = K.rndv(o)          # M3 반복 2: 중심은 발밑 하나(손 → 발로 옮기면 물결 띠와 어긋나 초승달이 됐다)
	var hole: Rect2 = body_hole()
	var rb: RingBatch = ring_batch(ci)
	if rb == null:
		draw_ring(ci, c, rr, K.COL_HANJI, 2.0)
		return
	if fx_big():
		_draw_shock(rb, c, rr, evo_hi, real_age if real_age >= 0 else age, hole)
		return
	var gold: bool = evo_hi and kind != KIND_WEAPON
	if gold and age < 2:
		rb.ring(c, rr + 2.0, COL_HWANG_DK, 1, false, hole)
		rb.ring(c, rr, K.COL_HANJI, 2, false, hole)
	else:
		rb.ring(c, rr, K.COL_HANJI, 2, true, hole)
	if gold and age >= 2 and age < 4:
		rb.ring(c, rr + 3.0, K.COL_HWANG, 1, false, hole)
	if rr - 3.0 >= 4.0:
		rb.ring(c, rr - 3.0, K.COL_HANJI_DK, 1, false, hole)


## 충격파(크게, 2회차): 바깥 먹 1px · 한지 2px · 그 안쪽 한지 띠(보통 박 폭 6 α0.28, 큰 박 폭 10 α0.35 — draw_multiline 1번).
## 6~9틱(real_age)은 2px 선 없이 띠만 옅어진다. 무당 몸 상자 안(띠 굵기만큼 넓혀)은 비운다. 진화 큰 박은 0~1틱 바깥 겹 황 어둠.
func _draw_shock(rb: RingBatch, c: Vector2, rr: float, big: bool, real_age: int, hole: Rect2) -> void:
	var bw: int = 10 if big else 6
	var ba: float = (0.35 if big else 0.28) * fx_alpha()
	if real_age >= SWEEP_BIG:
		ba *= 1.0 - float(real_age - SWEEP_BIG + 1) / 5.0
	var br: float = rr - 1.0 - float(bw) * 0.5
	if br >= float(bw) * 0.5 + 2.0 and ba > 0.02:
		rb.band(c, br, Color(K.COL_HANJI, snappedf(ba, 0.01)), bw, hole)
	if real_age >= SWEEP_BIG:
		return
	var gold: bool = big and kind != KIND_WEAPON
	if gold and real_age < 2:
		rb.ring(c, rr + 2.0, COL_HWANG_DK, 1, false, hole)
	rb.ring(c, rr, K.COL_HANJI, 2, true, hole)
	if gold and real_age >= 2 and real_age < 4:
		rb.ring(c, rr + 3.0, K.COL_HWANG, 1, false, hole)


## 큰 박 14틱: 0~4 휩쓸기 r+6 · 5~8 r 한지 1px + 한지_dk(r−2) · 9~13 한지_dk. 휩쓸기 앞쪽이 지난 자리에 3틱 7px 십자.
func _draw_big_beat(ci: CanvasItem, o: Vector2, bage: int) -> void:
	var r: float = _radius()
	var pl: Player = Game.player as Player
	var hp: Vector2 = pl.hand_world(&"off") if pl != null else o + Vector2(0, -16)
	var hole: Rect2 = body_hole()
	var rb: RingBatch = ring_batch(ci)
	if fx_big() and rb != null:
		_draw_big_beat_big(rb, o, hp, r, bage, hole)
		return
	if bage < 5:
		_draw_sweep(ci, o, hp, r + 6.0, bage, true)
	elif bage < 9:
		draw_ring(ci, o, r, K.COL_HANJI, 1.0, hole)
		draw_ring(ci, o, r - 2.0, K.COL_HANJI_DK, 1.0, hole)
	else:
		draw_ring(ci, o, r, K.COL_HANJI_DK, 1.0, hole)
	# 맞은 자리 십자: 휩쓸기 반경이 그 거리를 넘은 틱부터 3틱(먹 3px 받침 + 한지 1px, rect 4개)
	var off: Vector2 = render_origin() - player_pos()
	for k in _bh_n:
		var a0: int = 4
		for a in 5:
			var kk: float = 1.0 - (1.0 - float(a) / 5.0) * (1.0 - float(a) / 5.0)
			if lerpf(12.0, r + 6.0, kk) >= _bh_d[k]:
				a0 = a
				break
		if bage < a0 or bage >= a0 + 3:
			continue
		var p: Vector2 = K.rndv(_bh_pos[k] + off)
		if hole.intersects(Rect2(p - Vector2(4, 4), Vector2(9, 9))):
			continue
		ci.draw_rect(Rect2(p + Vector2(-3, -1), Vector2(7, 3)), WeaponBase.COL_RING_INK)
		ci.draw_rect(Rect2(p + Vector2(-1, -3), Vector2(3, 7)), WeaponBase.COL_RING_INK)
		ci.draw_rect(Rect2(p + Vector2(-3, 0), Vector2(7, 1)), K.COL_HANJI)
		ci.draw_rect(Rect2(p + Vector2(0, -3), Vector2(1, 7)), K.COL_HANJI)


## 큰 박(크게, 2회차) 14틱: 0~5 충격파 r+6(띠 폭 10 α0.35) → 6~9 띠 여운 + 끝 반경 한지 1px + 4방위 빛살(2px, 먹 받침)
## → 10~13 한지_dk 1px. 맞은 자리 십자는 충격파 앞쪽이 지난 틱부터 3틱 7→9→11px(2px, 먹 4px 받침). 모두 RingBatch.
func _draw_big_beat_big(rb: RingBatch, o: Vector2, hp: Vector2, r: float, bage: int, hole: Rect2) -> void:
	var re: float = r + 6.0
	if bage < 10:
		_draw_sweep(rb_ci(), o, hp, re, mini(bage, SWEEP_BIG - 1), true, SWEEP_BIG, bage)
	if bage >= 6 and bage < 10:
		rb.ring(o, re, K.COL_HANJI, 1, false, hole)
		# 4방위 빛살: 끝 반경 바깥으로 12→6px(땅 원근 — 위아래는 반 길이)
		var ln: float = 12.0 if bage < 8 else 6.0
		var ray: PackedVector2Array = PackedVector2Array()
		var oc: Vector2 = K.rndv(o)
		for d: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.DOWN, Vector2.UP]:
			var f: float = 1.0 if d.y == 0.0 else 0.5
			ray.append(K.rndv(oc + d * (re + 3.0)))
			ray.append(K.rndv(oc + d * (re + 3.0 + ln * f)))
		rb.ink_lines(ray, 4, hole)
		rb.lines(ray, K.COL_HANJI, 2.0, hole)
	elif bage >= 10:
		rb.ring(o, r, K.COL_HANJI_DK, 1, false, hole)
	var off: Vector2 = render_origin() - player_pos()
	var cr: PackedVector2Array = PackedVector2Array()
	var nc: int = 0
	for k in _bh_n:
		# 크게: 십자는 무당에서 40px 밖 3개까지, 5→9px(2px, 먹 4px 받침 — 같은 묶음 칸) — 큰 흰 반짝이 6~8개가 무당 둘레에 하얗게 번졌다(블라인드 18:13)
		if _bh_d[k] <= BH_NEAR_PX or nc >= BH_BIG_MAX:
			continue
		var a0: int = SWEEP_BIG - 1
		for a in SWEEP_BIG:
			var kk: float = 1.0 - pow(1.0 - float(a) / float(SWEEP_BIG - 1), 2.0)
			if lerpf(12.0, re, kk) >= _bh_d[k]:
				a0 = a
				break
		var ca: int = bage - a0
		if ca < 0 or ca >= 3:
			continue
		var p: Vector2 = K.rndv(_bh_pos[k] + off)
		var h: int = 2 + ca                     # 반 길이 2 → 4 (5 → 9px)
		if hole.intersects(Rect2(p - Vector2(h + 2, h + 2), Vector2(h * 2 + 5, h * 2 + 5))):
			continue
		nc += 1
		cr.append(p + Vector2(-h, 0))
		cr.append(p + Vector2(h + 1, 0))
		cr.append(p + Vector2(0, -h))
		cr.append(p + Vector2(0, h + 1))
	if not cr.is_empty():
		rb.ink_lines(cr, 4)
		rb.lines(cr, K.COL_HANJI, 2.0)


# ─── 고리 정리(후반 4회차, Juice.ring_tidy — 렌더 전용) ─────────────────────────
# 방울·천음: 한 박 = 휩쓸기 고리 1겹(0~5틱 2px+먹·띠로 퍼짐 → 6~9틱 끝 반경 1px α0.6→0.15 로 빨리 사라짐).
#   박 고리 2겹·점선 여운·손 고리는 뺀다. 큰 박은 같은 휩쓸기를 r+6·띠 10 으로 + 빛살·십자(10~13틱 한지_dk 고리 뺌).
#   방울 시트는 bangul_sheet_from_frame(4)째부터(고리 r57 은 실제 범위의 절반이라 뺀다 — 방울 흩어짐만).
#   공명(천음): 박 휩쓸기와 res_delay_ticks(6) 시차 — 시트는 res_sheet_from_frame(2)째부터(f0 동심원 5겹·f1 3겹 뺌 — 방울 흩어짐만),
#   공명 범위(res_r)까지 퍼지는 고리 1겹(88 → res_r, 0~5틱 2px+먹 → 6~11틱 1px α0.6→0.1).
# 상시 범위 표시는 바닥 층 점선 하나(α0.22, draw_ground). 무당 몸 상자+16 안은 비운다(tidy_hole).

func strong_want() -> int:
	if not ring_tidy():
		return 0
	var nowc: int = Game.anim_tick_cur
	if _cast_m7():
		# M7: 박·펄스 고리는 시트가 그린다 — 진한 고리 칸은 방울 큰 박 빛살·공명 고리만 쓴다
		if not _is_aura():
			return 0
		var bgm: int = nowc - _big_tick
		var ra0: int = Game.anim_tick() - _res_tick - int(rt_num("res_delay_ticks", 6.0))
		if _res_m7():
			ra0 = -1                        # 공명 시트가 범위 고리를 대신한다 — 진한 고리 칸은 큰 박 빛살만
		if (bgm >= 0 and bgm < int(rt_num("beat_strong_ticks", 6.0)) + int(rt_num("beat_fade_ticks", 4.0))) or (ra0 >= 0 and ra0 < 12):
			return 2
		return 0
	if _is_aura():
		var span: int = int(rt_num("beat_strong_ticks", 6.0)) + int(rt_num("beat_fade_ticks", 4.0))
		var age: int = nowc - fire_anim_tick
		var bg: int = nowc - _big_tick
		if (age >= 0 and age < span) or (bg >= 0 and bg < span):
			return 2
		# 점선 여운(beat_echo_ticks): 칸은 뒤 순위(1) — 진한 칸이 남을 때만 밝게
		var ec: int = int(rt_num("beat_echo_ticks", 10.0))
		if ec > 0 and ((age >= span and age < span + ec) or (bg >= span and bg < span + ec)):
			return 1
		var ra: int = Game.anim_tick() - _res_tick - int(rt_num("res_delay_ticks", 6.0))
		if rt_num("res_range_ring", 1.0) > 0.0 and ra >= 0 and ra < 12:
			return 2
		return 0
	var now: int = Game.anim_tick()
	for p in PULSE_CAP:
		var a: float = float(now - p_tick[p]) / K.TICK_HZ
		if a >= 0.0 and a <= maxf(p_len[p], 0.1):
			return 3 if bool(params.get("jakdu", false)) else 2   # 작두 펄스가 방울 박보다 먼저
	return 0


func sheet_overlay_mask(_fx_id: StringName) -> int:
	if _cast_m7():
		# M7 사다리 시트(박·공명·펄스): 첫 프레임 1배 가산 겹침만 — ×2 겹침(진화 발동 '크게')은 판정의 두 배 반경에 금 고리를 내
		# '그림 끝 = 판정 끝'(docs/redesign/10 §2)을 깼다. 방울·천음의 1배 겹침은 예전처럼 rt 값으로.
		if _is_aura():
			return 1 if rt_num("aura_sheet_ovl", 0.0) > 0.0 else 0
		return 1
	if _is_aura():
		return (1 if rt_num("aura_sheet_ovl", 0.0) > 0.0 else 0) | (2 if rt_num("aura_sheet_ff2", 0.0) > 0.0 else 0)
	if bool(params.get("jakdu", false)):
		return 1 | (2 if rt_num("jakdu_ff2", 0.0) > 0.0 else 0)
	return 3


func _draw_aura_tidy(ci: CanvasItem, o: Vector2, now: int, sf: float) -> void:
	if sf < 0.5:
		var fx: StringName = fx_name("fx_cast")
		var fps: float = sheet_fps(fx)
		var f0: float = rt_num("bangul_sheet_from_frame", 4.0)
		if fps > 0.0 and rt_num("bangul_bells_early", 1.0) > 0.0:
			# 조정(r4 블라인드 0:40·12:00 '금색 불티가 빠져 밋밋'): 고리 있는 f0~f3 대신 첫 순간부터 방울 흩어짐(f4~)을 반 속도로 —
			# 범위를 잘못 알리는 r57 고리는 계속 뺀다. 같은 시트·같은 길이(0.5초).
			draw_sheet(ci, fx, o + Vector2(0, -2), f0 / fps + maxf(sf, 0.0) * rt_num("bangul_bell_speed", 0.5))
		elif fps > 0.0 and int(maxf(sf, 0.0) * fps) >= int(f0):
			draw_sheet(ci, fx, o + Vector2(0, -2), sf)
	var rb: RingBatch = ring_batch(ci)
	var hole: Rect2 = tidy_hole()
	var strong: bool = strong_ok()
	var nowc: int = Game.anim_tick_cur
	var ns: int = int(rt_num("beat_strong_ticks", 6.0))
	var nf: int = int(rt_num("beat_fade_ticks", 4.0))
	var age: int = nowc - fire_anim_tick
	var bage: int = nowc - _big_tick
	var big: bool = bage >= 0 and bage < 14
	var pl: Player = Game.player as Player
	var hp: Vector2 = pl.hand_world(&"off") if pl != null else o + Vector2(0, -16)
	var r: float = _radius()
	if rb != null:
		if big:
			var re: float = r + 6.0
			if bage < ns + nf:
				_draw_sweep_tidy(rb, o, hp, re, bage, true, hole, strong)
			if strong and bage >= ns and bage < ns + nf:
				# 4방위 빛살: 끝 반경 바깥으로 12→6px(땅 원근 — 위아래는 반 길이)
				var ln: float = 12.0 if bage < ns + 2 else 6.0
				var ray: PackedVector2Array = PackedVector2Array()
				var oc: Vector2 = K.rndv(o)
				for d: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.DOWN, Vector2.UP]:
					var f: float = 1.0 if d.y == 0.0 else 0.5
					ray.append(K.rndv(oc + d * (re + 3.0)))
					ray.append(K.rndv(oc + d * (re + 3.0 + ln * f)))
				if FXB.load_k < 0.5:
					rb.ink_lines(ray, 4, hole)
				rb.lines(ray, Color(K.COL_HANJI, snappedf(FXB.sec, 0.1)), 2.0, hole)
			_draw_bh_crosses_tidy(rb, re, bage, ns, hole)
		if age >= 0 and age < ns + nf and not (big and bage < ns + nf):
			_draw_sweep_tidy(rb, o, hp, r, age, false, hole, strong)
		elif not (big and bage < ns + nf):
			# 점선 여운: 큰 박이 끝난 뒤면 큰 박 끝 반경(r+6), 아니면 박 끝 반경
			var bgk: int = nowc - _big_tick
			var ec: int = int(rt_num("beat_echo_ticks", 10.0))
			if bgk >= ns + nf and bgk < ns + nf + ec:
				_draw_echo_tidy(rb, o, r + 6.0, bgk - ns - nf, hole, strong)
			else:
				_draw_echo_tidy(rb, o, r, age - ns - nf, hole, strong)
		_draw_res_tidy(ci, rb, o, hole, strong)
	_draw_flowers(ci, nowc)


## 공명(천음): 박과 시차를 두고 시트(f1~) + 범위 고리 1겹.
func _draw_res_tidy(ci: CanvasItem, rb: RingBatch, o: Vector2, hole: Rect2, strong: bool) -> void:
	var ra: int = Game.anim_tick() - _res_tick - int(rt_num("res_delay_ticks", 6.0))
	if ra < 0 or ra >= 21:
		return
	var fxr: StringName = fx_name("fx_ring")
	var fpr: float = sheet_fps(fxr)
	if fpr > 0.0:
		draw_sheet(ci, fxr, o, float(ra) / K.TICK_HZ + rt_num("res_sheet_from_frame", 2.0) / fpr)
	if rt_num("res_range_ring", 1.0) <= 0.0 or ra >= 12:
		return
	var rr_end: float = s("res_r", 6.0) * K.UNIT_PX * area_mult()
	var r0: float = minf(88.0, rr_end * 0.5)
	if ra < 6:
		var k: float = 1.0 - pow(1.0 - float(ra) / 5.0, 2.0)
		var rr: float = roundf(lerpf(r0, rr_end, k))
		if strong and rt_num("sweep_thin", 1.0) > 0.0:
			rb.ring(o, rr, Color(K.COL_HANJI, snappedf(lerpf(0.6, 0.35, FXB.load_k), 0.05)), 1, false, hole)
		elif strong:
			rb.ring(o, rr, K.COL_HANJI, 2, true, hole)
		else:
			rb.ring(o, rr, weak_col(K.COL_HANJI), 1, false, hole)
	elif strong:
		var a: float = snappedf(0.6 * FXB.sec * (1.0 - float(ra - 6) / 6.0), 0.05)
		if a > 0.02:
			rb.ring(o, rr_end, Color(K.COL_HANJI, a), 1, false, hole)


# ─── M7 재제작 시트(docs/redesign/10 §5, 렌더 전용) ─────────────────────────────

## 진짜 시트가 있는가(플레이스홀더 아님).
func _sheet_ok(fx_id: StringName) -> bool:
	return fx_id != &"" and not bool(VfxLib.get_fx(fx_id).get("placeholder", true))


## fx_cast 가 크기 사다리(M7) 시트인가. 처음 부를 때 길이·방울 범위 루프 id 도 정한다.
func _cast_m7() -> bool:
	if _m7_cast < 0:
		var fxc: StringName = fx_name("fx_cast")
		var fx: Dictionary = VfxLib.get_fx(fxc) if fxc != &"" else {}
		_m7_cast = 1 if (not bool(fx.get("placeholder", true)) and fx.has("ladder_ids")) else 0
		_cast_len = float(fx.get("total", 0.0))
		if _cast_len <= 0.0 and fx.has("fps"):
			_cast_len = float((fx["regions"] as Array).size()) / maxf(float(fx["fps"]), 1.0)
		if _is_aura() and _m7_cast == 1:
			var ff: StringName = fx_name("fx_field")
			if ff == &"":
				ff = StringName(String(fxc) + "_field")
			_field_fx = ff if _sheet_ok(ff) else &""
	return _m7_cast == 1


## 방울(M7): 박마다 한 번 박 시트(f0 = 판정 원 전체가 번쩍 · 한지 소리 고리 3겹이 테까지 · 방울에서 금 불이 끈을 따라 달림),
## 박 사이에는 같은 자리의 끈·방울 3개 루프(상시 범위 — 박 시트 끝 프레임과 같은 그림이라 이어진다). 둘 다 발밑 중심, value = 판정 반경.
## 큰 박 빛살·십자, 공명, 풀림 꽃은 그대로. 예전 휩쓸기·점선 여운·물결 띠·원판·바닥 점선은 이 그림이 대신한다.
func _draw_aura_m7(ci: CanvasItem, o: Vector2, sf: float) -> void:
	var r: float = _radius()
	var beat: bool = false
	if sf < _cast_len:
		beat = draw_sheet(ci, fx_name("fx_cast"), o, sf, 0, Color.WHITE, false, r)
	if not beat:
		if _field_fx != &"":
			draw_sheet(ci, _field_fx, o, Game.anim_time(), 0, Color.WHITE, true, r)
		else:
			draw_dotted_ring(ci, o, r, Color(K.COL_HANJI, 0.35), 2 if not fx_crowd() else 4, 0.0, clampi(int(r / 3.0), 16, 64))
	var rb: RingBatch = ring_batch(ci)
	var nowc: int = Game.anim_tick_cur
	if rb != null:
		var hole: Rect2 = tidy_hole()
		var strong: bool = strong_ok()
		var ns: int = int(rt_num("beat_strong_ticks", 6.0))
		var nf: int = int(rt_num("beat_fade_ticks", 4.0))
		var bage: int = nowc - _big_tick
		if bage >= 0 and bage < 14:
			var re: float = r + 6.0
			if strong and bage >= ns and bage < ns + nf:
				# 큰 박: 4방위 빛살(끝 반경 바깥으로 12→6px, 위아래는 반 길이)
				var ln: float = 12.0 if bage < ns + 2 else 6.0
				var ray: PackedVector2Array = PackedVector2Array()
				var oc: Vector2 = K.rndv(o)
				for d: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.DOWN, Vector2.UP]:
					var f: float = 1.0 if d.y == 0.0 else 0.5
					ray.append(K.rndv(oc + d * (re + 3.0)))
					ray.append(K.rndv(oc + d * (re + 3.0 + ln * f)))
				if FXB.load_k < 0.5:
					rb.ink_lines(ray, 4, hole)
				rb.lines(ray, Color(K.COL_HANJI, snappedf(FXB.sec, 0.1)), 2.0, hole)
			_draw_bh_crosses_tidy(rb, re, bage, ns, hole)
		if not _res_m7():
			_draw_res_tidy(ci, rb, o, hole, strong)
	if _res_m7():
		_draw_res_m7(ci, o)
	_draw_flowers(ci, nowc)


## fx_ring(천음 공명)이 크기 사다리(M7) 시트인가. 처음 부를 때 길이도 정한다.
func _res_m7() -> bool:
	if _m7_res < 0:
		var fxr: StringName = fx_name("fx_ring")
		var fx: Dictionary = VfxLib.get_fx(fxr) if fxr != &"" else {}
		_m7_res = 1 if (bool(params.get("resonance", false)) and not bool(fx.get("placeholder", true)) and fx.has("ladder_ids")) else 0
		if _m7_res == 1:
			_res_len = float((fx["regions"] as Array).size()) / maxf(float(fx["fps"]), 1.0)
	return _m7_res == 1


## 천음 공명(M7): 박과 res_delay_ticks 시차를 두고 공명 시트를 f0 부터 끝까지(0.45초) — 발밑 중심, value = 실제 공명 반경(res_r × 도량).
## f0 = 공명 원 전체가 흰 띠로 번쩍(어디까지 끌어오는지) → 소리 띠가 원까지 → 방울·갈고리 → 갈고리가 무당 쪽으로 미끄러짐(끌어오기).
## 예전 절차 범위 고리(88 → res_r)는 시트 f0~f4 와 같은 정보의 겹이라 그리지 않는다.
func _draw_res_m7(ci: CanvasItem, o: Vector2) -> void:
	var ra: int = Game.anim_tick() - _res_tick - int(rt_num("res_delay_ticks", 6.0))
	if ra < 0 or float(ra) / K.TICK_HZ >= _res_len:
		return
	draw_sheet(ci, fx_name("fx_ring"), o, float(ra) / K.TICK_HZ, 0, Color.WHITE, false, s("res_r", 6.0) * K.UNIT_PX * area_mult())


## 무당 곁 상태 표(WeaponManager 'Markers' 층 — 무당 둘레 흐림 없음, 무당 z6 아래): 작두 무적 날 · 호작도 세화의 몸 밖 줄.
## 바닥 층 전체 그림(흐림 받음)은 그대로 두고, 몸 상자 밖으로 나온 줄만 여기서 제 세기로 한 번 더 — 무당 몸은 덮지 않는다.
func draw_markers(ci: CanvasItem) -> void:
	if _is_aura():
		return
	var o: Vector2 = render_origin()
	if bool(params.get("jakdu", false)):
		_draw_blades_front(ci, o)
	if bool(params.get("fear", false)):
		_draw_sehwa_front(ci, o)


## 호작도 세화(M7 시트): 선딜 동안 f0~2 풀림 → 발사 순간 f3 범 눈 번쩍 → 노려봄 → 말려 올라감(시트 0.8초, 끝나면 스스로 사라짐).
## 아래 축목이 머리 뒤(o + (등 쪽 9, −38)), 바닥 층이라 무당 몸이 위를 덮는다. 재생 시각 −1 = 그리지 않음.
func _sehwa_t() -> float:
	var wp: float = windup_prog()
	if wp >= 0.0:
		return wp * 0.15
	var sf: float = since_fire()
	return 0.15 + sf if sf < 1.0 else -1.0


func _sehwa_pos(o: Vector2) -> Vector2:
	return K.rndv(o + Vector2(roundf(-move_dir().x * 9.0), -38.0))


func _draw_sehwa_sheet(ci: CanvasItem, o: Vector2) -> void:
	var t: float = _sehwa_t()
	if t >= 0.0:
		draw_sheet(ci, fx_name("fx_prop"), _sehwa_pos(o), t)


## 세화 앞쪽(상태 표 층): 흑립 꼭대기(발밑 −47)보다 위 줄 + 그 아래는 흑립 폭(±14) 바깥 열만 한 번 더 — 뒤쪽 잡귀가 족자·범 눈 번쩍을 가리지 않게. 무당 몸은 덮지 않는다.
func _draw_sehwa_front(ci: CanvasItem, o: Vector2) -> void:
	if not _sheet_ok(fx_name("fx_prop")):
		return
	var t: float = _sehwa_t()
	if t >= 0.0:
		_draw_sheet_rows(ci, fx_name("fx_prop"), _sehwa_pos(o), t, -INF, o.y - 47.0)
		_draw_sheet_rows(ci, fx_name("fx_prop"), _sehwa_pos(o), t, o.y - 47.0, o.y - 20.0, o.x - 14.0, o.x + 15.0)


## 작두 날 시트를 그리는 시간(발사 뒤 초): 무적(invuln) 동안 달아오른 날 + 식어 가라앉음 0.25초. 옛 시트면 홀드+후딜 이상.
func _blades_keep() -> float:
	return maxf(hold_s() + recovery_s(), s("invuln", 0.5) + 0.25)


## 작두 날 자리: 발밑 + (0, dy). M7 날(32px)은 발밑 7px 아래 — 바닥 층에서 아래 날이 몸·그림자 밖으로 나오고, 위 날은 발 밑으로 들어간다.
func _blades_pos(o: Vector2) -> Vector2:
	var fx: Dictionary = VfxLib.get_fx(fx_name("fx_prop"))
	var small: bool = (fx.get("size", Vector2(64, 32)) as Vector2).x <= 32.0
	return o + Vector2(0, 7 if small else 2)


## 작두 날 앞쪽(상태 표 층): 바닥 층 날 시트 중 무당 몸 상자 아래(발밑 +5 부터) 줄만 한 번 더 — 몸·다리는 덮지 않고
## 무당 그림자·발밑 금 테 위로 달아오른 아래 날·불티가 보이게(무적 표지, 시트 f6~15 = 무적 0.5초).
func _draw_blades_front(ci: CanvasItem, o: Vector2) -> void:
	if windup_prog() >= 0.0:
		return
	var sf: float = since_fire()
	if sf >= _blades_keep() or (VfxLib.get_fx(fx_name("fx_prop")).get("size", Vector2(64, 32)) as Vector2).x > 32.0:
		return                          # 옛 64px 날(대작두)은 바닥 층 그대로
	_draw_sheet_rows(ci, fx_name("fx_prop"), _blades_pos(o), sf + 0.25, o.y + 5.0, INF)


## 시트 한 프레임 중 화면 y 가 [wy0, wy1) 인 줄만 그린다(1배, 회전·배율 없음). 바닥 층 그림의 '몸 앞으로 나온 부분'을 무기 층에 한 번 더 얹을 때.
func _draw_sheet_rows(ci: CanvasItem, fx_id: StringName, pos: Vector2, t: float, wy0: float, wy1: float, wx0: float = INF, wx1: float = -INF) -> void:
	if fx_id == &"":
		return
	var fx: Dictionary = VfxLib.get_fx(fx_id)
	if bool(fx.get("placeholder", true)):
		return
	var regions: Array = fx["regions"]
	var fi: int = int(maxf(t, 0.0) * float(fx["fps"]))
	if fi >= regions.size():
		if not bool(fx["loop"]):
			return
		fi = fi % regions.size()
	var rg: Rect2 = regions[fi]
	var tl: Vector2 = K.rndv(pos) - K.rndv(fx["pivot"])
	var y0: float = clampf(roundf(wy0) - tl.y, 0.0, rg.size.y)
	var y1: float = clampf(roundf(wy1) - tl.y, 0.0, rg.size.y) if is_finite(wy1) else rg.size.y
	if y1 <= y0:
		return
	# 열 [wx0, wx1) 은 비운다(무당 흑립 자리) — 왼쪽·오른쪽 두 조각
	var x0: float = clampf(roundf(wx0) - tl.x, 0.0, rg.size.x) if is_finite(wx0) else rg.size.x
	var x1: float = clampf(roundf(wx1) - tl.x, 0.0, rg.size.x) if is_finite(wx1) else rg.size.x
	for seg: Vector2 in [Vector2(0.0, x0), Vector2(maxf(x0, x1), rg.size.x)]:
		if seg.y <= seg.x:
			continue
		var src: Rect2 = Rect2(rg.position + Vector2(seg.x, y0), Vector2(seg.y - seg.x, y1 - y0))
		ci.draw_texture_rect_region(fx["texture"], Rect2(tl + Vector2(seg.x, y0), src.size), src)


## 호작도 공포 표지: 경악이 걸린 동안 귀신 머리 위에 떨리는 범 얼굴(1배 루프). 군중이면 최근 16마리까지.
func _draw_fear_marks(ci: CanvasItem) -> void:
	if _fm_slot.is_empty():
		return
	var em: EnemyManager = enemies()
	if em == null:
		return
	var fxm: StringName = fx_name("fx_mark")
	if fxm == &"":
		fxm = &"vfx_hojakdo_fear_mark"
	if not _sheet_ok(fxm):
		return
	var cap: int = 16 if fx_crowd() else FEAR_MK_CAP
	var n: int = 0
	var gt: int = Game.game_tick
	var at: float = Game.anim_time()
	for j in FEAR_MK_CAP:
		var k: int = posmod(_fm_head - 1 - j, FEAR_MK_CAP)       # 최근 것부터
		var i: int = _fm_slot[k]
		if i < 0:
			continue
		if gt >= _fm_until[k] or em.handle_of(i) != _fm_h[k] or not em.is_feared(i):   # 실제 경악과 같은 때 꺼짐(정예 ×0.5·보스 면역)
			_fm_slot[k] = -1
			continue
		if n >= cap:
			continue
		n += 1
		draw_sheet(ci, fxm, K.rndv(em.pos_of(i) + Vector2(0, -float(em.body_h_of(i)) - 3.0)), at + float(i % 7) * 0.07, 0, Color.WHITE, true)


## 휩쓸기 1겹(고리 정리): 0~ns−1틱 발밑 중심(M3 반복 2 — 예전 손 → 발)에서 sweep_r0(24) → r_end 로 퍼짐(2px 한지 + 바깥 먹, 크게면 안쪽 띠) →
## ns~ns+nf−1틱 끝 반경 1px 한지 α0.6 → 0.15. 칸을 못 받으면(strong=false) 퍼지는 동안만 1px α0.25.
func _draw_sweep_tidy(rb: RingBatch, o: Vector2, _hp: Vector2, r_end: float, age: int, big: bool, hole: Rect2, strong: bool) -> void:
	var ns: int = int(rt_num("beat_strong_ticks", 6.0))
	var nf: int = int(rt_num("beat_fade_ticks", 4.0))
	var rr: float = _wave_r(age, r_end)
	var c: Vector2 = K.rndv(o)          # M3 반복 2: 물결 띠(_draw_wave_wake)와 같은 중심·같은 반경 = 한 모양
	if rt_num("sweep_thin", 1.0) > 0.0:
		# M5 반복 2 V: 박마다 크림색 겹고리 2~3줄이 무당을 감싸 위협·무당보다 먼저 보였다(9:00·9:30 캡처) → 1px 한 줄, 짐이 클수록 옅게.
		# 퍼지는 동안만 또렷하고 끝 반경에서는 바로 절반으로. 폭은 뒤따르는 옅은 물결 띠(_draw_wave_wake)가 맡는다.
		if age >= ns + nf or (age >= ns and not strong):
			return
		var ta: float = lerpf(rt_num("sweep_a0", 0.7), rt_num("sweep_a1", 0.4), FXB.load_k) * (1.0 if strong else 0.5)
		if age >= ns:
			ta *= 0.5 * (1.0 - float(age - ns) / float(maxi(1, nf)))
		ta = snappedf(ta * fx_alpha(), 0.05)
		if ta > 0.02:
			rb.ring(c, rr, Color(K.COL_HWANG if (big and kind != KIND_WEAPON and age < 3) else K.COL_HANJI, ta), 1, false, hole)
		return
	if age < ns:
		if not strong:
			rb.ring(c, rr, weak_col(K.COL_HANJI), 1, false, hole)
			return
		if fx_big() and rt_num("sweep_crisp", 1.0) > 0.0:
			# 조정(r4 블라인드 0:40·18:00 미술 '두꺼운 회색 반투명 띠·흐림 필터'): 띠 대신 정수 픽셀 겹선 —
			# 바깥 먹 1px + 한지 2px + 안쪽 2px 틈 뒤 한지 1px(큰 박은 그 안 1px 한지_dk 하나 더). 진화 큰 박은 0~1틱 바깥 황 어둠, 2~3틱 황 1px.
			var gold: bool = big and kind != KIND_WEAPON
			if gold and age < 2:
				rb.ring(c, rr + 2.0, COL_HWANG_DK, 1, false, hole)
			rb.ring(c, rr, K.COL_HANJI, 2, true, hole)
			if rr - 4.0 >= 6.0:
				rb.ring(c, rr - 4.0, K.COL_HANJI, 1, false, hole)
			if big and rr - 7.0 >= 6.0:
				rb.ring(c, rr - 7.0, K.COL_HANJI_DK, 1, false, hole)
			if gold and age >= 2 and age < 4:
				rb.ring(c, rr + 3.0, K.COL_HWANG, 1, false, hole)
			return
		if fx_big():
			var bw: int = 10 if big else 6
			var ba: float = (0.35 if big else 0.28) * fx_alpha()
			var br: float = rr - 1.0 - float(bw) * 0.5
			if br >= float(bw) * 0.5 + 2.0 and ba > 0.02:
				rb.band(c, br, Color(K.COL_HANJI, snappedf(ba, 0.01)), bw, hole)
		rb.ring(c, rr, K.COL_HANJI, 2, true, hole)
		return
	if not strong or age >= ns + nf:
		return
	var a: float = snappedf(0.6 * (1.0 - float(age - ns) / float(maxi(1, nf))), 0.05)
	if a > 0.02:
		rb.ring(c, rr, Color(K.COL_HANJI, a), 1, false, hole)


## 점선 여운 1겹(고리 정리 조정, r4 블라인드 18:13·12:00 '쓸어내는 흰 줄기가 사라져 밋밋'): 휩쓸기가 사라진 뒤 e = 0~beat_echo_ticks−1틱,
## 끝 반경 +3 에 2px 한지 점선(1px 점선 둘을 붙여 한 겹) — 3회차 여운(2겹·14틱)보다 짧고 한 겹. 뒤 절반은 한지_dk. 칸을 못 받으면 그리지 않는다.
func _draw_echo_tidy(rb: RingBatch, o: Vector2, r_end: float, e: int, hole: Rect2, strong: bool) -> void:
	var ec: int = int(rt_num("beat_echo_ticks", 10.0))
	if e < 0 or e >= ec or not strong or rt_num("sweep_thin", 1.0) > 0.0:
		return
	var dc: Color = K.COL_HANJI if (e * 2 < ec or fx_crowd()) else K.COL_HANJI_DK
	var rr: float = r_end             # M3 반복 2: 휩쓸기 고리가 멈춘 그 반경에서 여운(한 모양이 이어서 사라짐)
	var sg: int = clampi(int(rr / 3.0), 12, 72)
	var ph: float = float(e) * 0.012
	rb.dotted(o, rr, dc, 2, ph, sg, hole)
	rb.dotted(o, rr + 1.0, dc, 2, ph, sg, hole)


## 큰 박 맞은 자리 십자(고리 정리판 — _draw_big_beat_big 과 같은 그림, 휩쓸기 시작 반경만 sweep_r0).
func _draw_bh_crosses_tidy(rb: RingBatch, re: float, bage: int, ns: int, hole: Rect2) -> void:
	var off: Vector2 = render_origin() - player_pos()
	var cr: PackedVector2Array = PackedVector2Array()
	var nc: int = 0
	var r0: float = rt_num("sweep_r0", 24.0)
	for k in _bh_n:
		if _bh_d[k] <= BH_NEAR_PX or nc >= BH_BIG_MAX:
			continue
		var a0: int = ns - 1
		for a in ns:
			var kk: float = 1.0 - pow(1.0 - float(a) / float(maxi(1, ns - 1)), 2.0)
			if lerpf(r0, re, kk) >= _bh_d[k]:
				a0 = a
				break
		var ca: int = bage - a0
		if ca < 0 or ca >= 3:
			continue
		var p: Vector2 = K.rndv(_bh_pos[k] + off)
		var h: int = 2 + ca
		if hole.intersects(Rect2(p - Vector2(h + 2, h + 2), Vector2(h * 2 + 5, h * 2 + 5))):
			continue
		nc += 1
		cr.append(p + Vector2(-h, 0))
		cr.append(p + Vector2(h + 1, 0))
		cr.append(p + Vector2(0, -h))
		cr.append(p + Vector2(0, h + 1))
	if not cr.is_empty():
		rb.ink_lines(cr, 4)
		rb.lines(cr, K.COL_HANJI, 2.0)


## 본 층(묶음 고리가 있는 ci). _draw_sweep 에 넘길 ci — 묶음 경로만 쓰므로 무구 관리자 본 층이면 된다.
func rb_ci() -> CanvasItem:
	return mgr as CanvasItem


## 풀림 꽃: 흰 무기에 맞은 흰 테두리 귀신 위 3색 꽃잎(적·황·한지 — 청은 적 탄 전용이라 뺀다), 0.3초.
const FLOWER_COLS: Array[Color] = [Color(0.8941, 0.3765, 0.3098), Color(0.9098, 0.7255, 0.1922), Color(0.9137, 0.8627, 0.7529)]


func _draw_flowers(ci: CanvasItem, now: int) -> void:
	var cap: int = 6 if fx_crowd() else FLOWER_CAP   # 풀림 꽃(처치·풀림 순간)은 군중에서도 반은 남긴다(검토 11-26)
	var n: int = 0
	for k in FLOWER_CAP:
		var age: int = now - _fl_tick[k]
		if age < 0 or age >= 18 or n >= cap:
			continue
		n += 1
		var kk: float = float(age) / 18.0
		var pr: float = 2.0 + 3.0 * (1.0 - (1.0 - kk) * (1.0 - kk))
		for m in 3:
			var q: Vector2 = K.rndv(_fl_pos[k] + Vector2.from_angle(-PI * 0.5 + TAU * float(m) / 3.0 + kk) * pr)
			ci.draw_rect(Rect2(q - Vector2(1, 1), Vector2(3, 3)), Color(FLOWER_COLS[m], 1.0 - kk * kk))
		if age < 2:
			ci.draw_rect(Rect2(K.rndv(_fl_pos[k]), Vector2.ONE), K.COL_HANJI)


## 작두 내리찍기(design/19 §5.3): 내리찍는 틱에 충격파 첫 프레임 한지 가산 겹침(2f) + 한지 고리 2px 1f → jk-hi 1px 1f
## + 흙먼지 6(0.3초, 빠른 감쇠). 충격파·날 시트(기존)는 그대로. 위치는 무당 발밑 중심(판정 원과 같은 중심).
func _draw_slam(ci: CanvasItem, o: Vector2, now: int) -> void:
	var age: int = now - fire_anim_tick
	if age < 0 or age > 20:
		return
	var r: float = _radius()
	if ring_tidy() and rt_num("jakdu_slam_rings", 0.0) <= 0.0:
		# 고리 정리(4회차): 원판 r14·0.45r·0.6r 고리·발밑 획은 뺀다(펄스 1겹이 충격파). 흙먼지는 몸 상자+16 밖만.
		var th: Rect2 = tidy_hole()
		var k1: float = float(fires_total % 6) * 0.37
		var kt1: float = float(age) / 20.0
		var e1: float = 1.0 - (1.0 - kt1) * (1.0 - kt1)
		for m in 6:
			var ang1: float = k1 + TAU * float(m) / 6.0
			var d1: Vector2 = Vector2(cos(ang1), sin(ang1) * 0.5)
			var q1: Vector2 = K.rndv(o + d1 * (6.0 + 18.0 * e1) + Vector2(0, -2.0 - 4.0 * sin(kt1 * PI)))
			if th.has_point(q1):
				continue
			var c1: Color = K.COL_HANJI_DK if m % 2 == 0 else K.COL_JEOK_DK
			ci.draw_rect(Rect2(q1, Vector2(2, 1) if kt1 < 0.5 else Vector2.ONE), Color(c1, 1.0 - kt1))
		return
	if age <= 2 and fx_big():
		# 크게(2회차): 내려찍은 자리 지름 28px 한지 원판 α0.3(0~2틱, 몸 상자 구멍 — 발밑 아래 반달만 남는다)
		var rb: RingBatch = ring_batch(ci)
		if rb != null:
			rb.disc(o, 14.0, Color(K.COL_HANJI, snappedf(0.3 * fx_alpha(), 0.01)), body_hole())
	if age < 2:
		# 충격파 첫 프레임 한지 겹침은 draw_sheet 공통 경로(붉은 시트 전부, 예산 포함)가 낸다
		draw_ring(ci, o, r * 0.45, K.COL_HANJI, 2.0)
		ci.draw_rect(Rect2(K.rndv(o) + Vector2(-5, -1), Vector2(11, 1)), K.COL_HANJI)
	elif age < 4:
		draw_ring(ci, o, r * 0.6, K.COL_JEOK_HI, 1.0)
	# 흙먼지 6: 발밑에서 바깥으로(각도는 발사 횟수로 정함 — 난수 없음)
	var k0: float = float(fires_total % 6) * 0.37
	var kt: float = float(age) / 20.0
	var e: float = 1.0 - (1.0 - kt) * (1.0 - kt)
	for m in 6:
		var ang: float = k0 + TAU * float(m) / 6.0
		var d: Vector2 = Vector2(cos(ang), sin(ang) * 0.5)
		var q: Vector2 = K.rndv(o + d * (6.0 + 18.0 * e) + Vector2(0, -2.0 - 4.0 * sin(kt * PI)))
		var c: Color = K.COL_HANJI_DK if m % 2 == 0 else K.COL_JEOK_DK
		ci.draw_rect(Rect2(q, Vector2(2, 1) if kt < 0.5 else Vector2.ONE), Color(c, 1.0 - kt))


## 작두 갈라짐(후반 보강, 렌더 전용): 갈래 6(대작두·작두다리 8), 꺾임 4마디, y ×0.5(땅 원근).
## 0~2틱 먹(+1,+1) + 한지 2px → 3~5틱 jk-hi 1px → 6~20틱 jk 1px(끝에서부터 줄어듦). 몸 상자 밖에서 시작.
## 모양은 발사 횟수 해시(KillFx._h)로만 흔든다(난수 없음). 선은 RingBatch(색마다 1번)로.
func _draw_crack(ci: CanvasItem, now: int) -> void:
	var age: int = now - _crack_tick
	if age < 0 or age > 20:
		return
	var rb: RingBatch = ring_batch(ci)
	if rb == null:
		return
	var o: Vector2 = K.rndv(_crack_org - player_pos() + render_origin())
	var nb: int = 8 if (bool(params.get("wave2", false)) or bool(params.get("ring_judge", false))) else 6
	if fx_big():
		_draw_crack_big(rb, o, nb, age)
		return
	var ln: float = clampf(_radius() * 0.6, 24.0, 60.0)
	var keep: float = 1.0 if age < 6 else clampf(1.0 - float(age - 5) / 15.0, 0.0, 1.0)
	var total: float = ln * keep
	var k0: float = KillFx._h(_crack_seed, 97) * TAU
	var pts: PackedVector2Array = PackedVector2Array()
	for b in nb:
		var a: float = k0 + TAU * float(b) / float(nb) + (KillFx._h(_crack_seed, b * 7 + 1) - 0.5) * 0.5
		var ca: float = cos(a)
		var sa: float = sin(a)
		if sa < 0.0 and absf(ca) < 0.375:
			continue                                   # 바로 위로 가는 갈래는 무당 몸을 지난다 — 뺀다
		var r0: float = 18.0 if sa >= 0.0 else maxf(18.0, 15.0 / absf(ca))
		var dirv: Vector2 = Vector2(ca, sa * 0.5)
		var perp: Vector2 = Vector2(-sa, ca * 0.5)
		var prev: Vector2 = K.rndv(o + dirv * r0)
		for j in 4:
			var seg_from: float = ln * float(j) / 4.0
			if seg_from >= total:
				break
			var full_to: float = ln * float(j + 1) / 4.0
			var seg_to: float = minf(full_to, total)
			var jit: float = (KillFx._h(_crack_seed, b * 31 + j * 5 + 3) - 0.5) * 6.0 * (seg_to / full_to)
			var q: Vector2 = K.rndv(o + dirv * (r0 + seg_to) + perp * jit)
			pts.append(prev)
			pts.append(q)
			prev = q
	if pts.is_empty():
		return
	pts = RingBatch._clip(pts, body_hole())
	if pts.is_empty():
		return
	if age <= 2:
		rb.ink_lines(Transform2D(0.0, Vector2(1, 1)) * pts)
		rb.lines(pts, K.COL_HANJI)
		rb.lines(Transform2D(0.0, Vector2(0, 1)) * pts, K.COL_HANJI)   # 2px(아래로 1px 겹)
	elif age <= 5:
		rb.lines(pts, K.COL_JEOK_HI)
	else:
		rb.lines(pts, K.COL_JEOK)


## 작두 갈라짐(크게, 2회차) 21틱: 갈래 길이 최대 60px — 0~2틱 한지 2px · 3~8틱 jk-hi 2px(둘 다 먹 4px 받침) · 9~20틱 jk 1px(끝에서부터 줄어듦).
## (내려찍은 자리 원판은 _draw_slam — 내려찍을 때마다) 0~12틱 갈래 끝마다 흙먼지 점 3개(2×2 한지_dk, 바깥으로 번짐).
## 모양은 _crack_seed 해시(KillFx._h)로만 흔든다. 무당 몸 상자 안은 비운다(선은 굵기만큼 넓혀). 모두 RingBatch.
func _draw_crack_big(rb: RingBatch, o: Vector2, nb: int, age: int) -> void:
	var hole: Rect2 = body_hole()
	var ln: float = clampf(_radius() * 0.8, 36.0, 60.0)
	var keep: float = 1.0 if age < 9 else clampf(1.0 - float(age - 8) / 12.0, 0.0, 1.0)
	var total: float = ln * keep
	var k0: float = KillFx._h(_crack_seed, 97) * TAU
	var pts: PackedVector2Array = PackedVector2Array()
	var dust: PackedVector2Array = PackedVector2Array()
	var de: float = 1.0 - pow(1.0 - clampf(float(age) / 12.0, 0.0, 1.0), 2.0)
	for b in nb:
		var a: float = k0 + TAU * float(b) / float(nb) + (KillFx._h(_crack_seed, b * 7 + 1) - 0.5) * 0.5
		var ca: float = cos(a)
		var sa: float = sin(a)
		if sa < 0.0 and absf(ca) < 0.375:
			continue                                   # 바로 위로 가는 갈래는 무당 몸을 지난다 — 뺀다
		var r0: float = 18.0 if sa >= 0.0 else maxf(18.0, 15.0 / absf(ca))
		var dirv: Vector2 = Vector2(ca, sa * 0.5)
		var perp: Vector2 = Vector2(-sa, ca * 0.5)
		var bl: float = ln * (0.8 + 0.2 * KillFx._h(_crack_seed, b * 13 + 5))   # 갈래마다 80~100%
		var bt: float = minf(total, bl)
		var prev: Vector2 = K.rndv(o + dirv * r0)
		for j in 4:
			var seg_from: float = bl * float(j) / 4.0
			if seg_from >= bt:
				break
			var full_to: float = bl * float(j + 1) / 4.0
			var seg_to: float = minf(full_to, bt)
			var jit: float = (KillFx._h(_crack_seed, b * 31 + j * 5 + 3) - 0.5) * 8.0 * (seg_to / full_to)
			var q: Vector2 = K.rndv(o + dirv * (r0 + seg_to) + perp * jit)
			pts.append(prev)
			pts.append(q)
			prev = q
		if age <= 12:
			var tip: Vector2 = o + dirv * (r0 + bl)
			for m in 3:
				var da: float = a + (float(m) - 1.0) * 0.55
				var dd: Vector2 = Vector2(cos(da), sin(da) * 0.5) * (3.0 + 9.0 * de * (0.7 + 0.3 * float(m % 2)))
				var dp: Vector2 = K.rndv(tip + dd + Vector2(0, -3.0 * sin(de * PI)))
				dust.append(dp + Vector2(0, 1))
				dust.append(dp + Vector2(2, 1))
	if not pts.is_empty():
		if age <= 8:
			rb.ink_lines(pts, 4, hole)
			rb.lines(pts, K.COL_HANJI if age <= 2 else K.COL_JEOK_HI, 2.0, hole)
		else:
			rb.lines(RingBatch.half(pts), K.COL_JEOK, 1.0, hole)
	if not dust.is_empty():
		rb.lines(dust, K.COL_HANJI_DK, 2.0, hole)


## M2-F: 오라·장판은 레벨 표가 이미 반경을 키운다 — 단계 판정 배율은 절반만.
func tier_area_k() -> float:
	return 0.5


## M2-F 발자국: 방울(상시 오라) = 반경 원(테를 도는 반짝 혜성) · 작두(펄스) = 퍼지는 순간 원.
func footprint(fp: TierFx) -> void:
	var t: int = vis_tier()
	var o: Vector2 = render_origin()
	if _is_aura():
		fp.circle(o, _radius(), t, col_hi(), TierFx.M_AREA)
		return
	if _cast_m7():
		return      # M7 펄스 시트가 판정 원·퍼지는 띠·여운을 다 그린다 — 단계 금 테·흰 심이 띠 앞뒤로 두 번째 테가 됐다(Lv8 캡처)
	var now: int = Game.anim_tick()
	var rec: float = maxf(0.05, recovery_s() + linger_s())     # M3-G2: 파동이 끝 반경에 여운(cover.linger)으로 남는다
	for p in PULSE_CAP:
		var age: float = float(now - p_tick[p]) / K.TICK_HZ
		var ln: float = maxf(p_len[p], 0.1)
		if age < 0.0 or age > ln + rec:
			continue
		var prog: float = clampf(age / ln, 0.0, 1.0)
		var life: float = 1.0 if age <= ln else 1.0 - (age - ln) / rec
		# 나이는 끝 반경에 닿은 때부터(M3 반복 2): 퍼지는 동안은 획, 다 퍼진 뒤 0.35초 안에 장식이 사라지고 여운은 한지 잔상
		fp.circle(o, maxf(6.0, p_r[p] * prog), t, col_hi(), TierFx.M_PULSE, life, maxf(0.0, age - ln))
