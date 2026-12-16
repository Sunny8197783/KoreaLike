class_name ArchProjectile
extends WeaponBase
## 원형 projectile: 조준 탄/산탄/부메랑/직선 관통 검기 + 진화·결합 변형. 소유: combat.
## params:
##   return(bool 신칼) · spread_deg(기본 12) · fan_field("angle" → 레벨 angle 이 부채 전체각) · aim(nearest|distinct|elite|move)
##   amt_sinjang(신장 수 1당 +sinjang_per) · blade(절차적 검기 그림) · elite_bonus(정예 이상 ×elite)
##   catch(신장칼: 귀환 순간 catch_r 원형 참격) · blast(마지막 관통/사거리 끝 폭발 blast_r/blast_dmg) · burn(화상 burn_dps·burn_dur)
##   chain(노잣돈: 해원 시 chain_r 내 풀릴 기색 1체 연쇄 해원) · stars(이십팔수: 3u마다 별 → 0.5초 뒤 낙뢰, 28번째 검기 일제 낙뢰)
##   petals(넋신칼: 칼 경로 백 꽃잎) · sub_orbit(넋전 공전 부속) · sub_barrier(약화 결계 부속) · mirrors(칠성: 공전 거울 반사 검기 + 낙뢰)
## 레벨 필드: dmg, amt, spd(u/s), area(u: 사거리), pierce(-1 무한), hitbox(u), width(u, 검기 폭), kb(u), crit, elite

const NEAR_HIT_PX: float = 24.0        # 발사 지점에서 이 안에서 발사 틱에 맞으면 스미어 + 접촉점 칼
const SMEAR_TICKS: int = 1
const CONTACT_TICKS: int = 2
const WINDUP_REACH: float = 13.0       # 선딜 칼은 로브(적색) 밖에 — 같은 적색 위에서 사라지지 않게
const TAG_MAIN: int = 0
const TAG_REFLECT: int = 1

var _near_tick: int = -100000
var _near_to: Vector2 = Vector2.ZERO
var _near_from: Vector2 = Vector2.ZERO
var _targets: PackedInt32Array = PackedInt32Array()
var _trav: PackedFloat32Array = PackedFloat32Array()      # 풀 인덱스별 마지막 표식 이후 이동 거리
var _lastp: PackedVector2Array = PackedVector2Array()
var _marks: PackedByteArray = PackedByteArray()            # 풀 인덱스별 표식/반사 횟수
var _waves: int = 0
var _catch_tick: int = -100000
var _mirror_phase: float = 0.0
var _flash_t: float = -1.0
# 손 무기·날리는 것 연출(design/19 §5.2 B, 렌더 전용)
var _out_n: int = 0                    # 손을 떠난 귀환 탄 수(신칼: 0 이 되면 손에 다시 잡힌다)
const HS_CAP: int = 8                  # 꽂힘 hit_spark scale 2 1f 링 버퍼
var _hs_pos: PackedVector2Array = PackedVector2Array()
var _hs_tick: PackedInt32Array = PackedInt32Array()
var _hs_slot: PackedInt32Array = PackedInt32Array()     # 크게(2회차): 맞은 적 슬롯 — 그리는 틱에 처치(해원)로 이어졌으면 scale 3
var _hs_head: int = 0
## M7 재제작(docs/redesign/10 §4·§5): 기본 무구 4종의 새 시트(16 방향 줄·크기 사다리, 1배). 판정 = 그림:
##   fx 탄 몸통(ProjectilePool M7 길: 속도 각도 줄 + rad[i] 사다리) · fx_cast 손 시전(16방향) · fx_hit 꽂힘(16방향 또는 1방향)
##   · fx_turn 신칼 되돌아섬(사거리 끝 정점, 나가던 방향 줄 + 판정 반경 사다리) · fx_windup 신칼 선딜(손 = 피벗).
## data feel 에 같은 키가 있으면 그 값이 먼저다(옛 공용 hit_spark 는 빼고) — weapons.json 이 M7 키로 바뀌면 이 표는 같은 값을 돌려줄 뿐이다.
const M7_FEEL: Dictionary = {
	"wpn_sinkal": {"fx": &"vfx_sinkal_proj", "fx_cast": &"vfx_sinkal_cast", "fx_hit": &"vfx_sinkal_hit", "fx_turn": &"vfx_sinkal_turn", "fx_windup": &"vfx_sinkal_windup"},
	# 각궁 fx_cast(최종 감사): 붙어 선 귀신에게 쏘면 화살 몸이 0~1프레임이라 '활이 쐈다'가 안 읽혔다 → 손에서 시위 초승달 + 쏜 방향 빛살(16방향)
	"wpn_gakgung": {"fx": &"vfx_gakgung_arrow", "fx_cast": &"vfx_gakgung_cast", "fx_hit": &"vfx_gakgung_hit", "vis_r_px": 16},
	"wpn_jijeon": {"fx": &"vfx_jijeon_bill", "fx_cast": &"vfx_jijeon_cast", "fx_hit": &"vfx_jijeon_hit", "desync": true},
	"wpn_sainsageom": {"fx": &"vfx_sainsageom_blade", "fx_cast": &"vfx_sainsageom_wave", "fx_hit": &"vfx_sainsageom_hit"},
	# ── 진화·결합(M7 2차): 바탕 무구 가족 그림을 더 크고 겹이 많게. 이 표가 data feel 보다 먼저다(weapons.json 의 옛 id —
	#    vfx_neokkkotbi_column·vfx_bujeong_gasim_blast·vfx_myeongdu_mirror·바탕 무구에서 물려받은 시전/꽂힘 — 를 덮는다).
	#    data 가 같은 값으로 바뀌면(shared_requests) 이 표는 같은 값을 돌려줄 뿐이다.
	#    추가 키: fx_catch(신장칼 귀환 참격, catch_r 사다리) · fx_blast(폭발, blast_r 사다리) · fx_bolt/fx_petal(지연 타격, 반경 사다리)
	#    · fx_grand(28수 일제) · fx_chain(노잣돈 연쇄, a→b 길이 사다리 + 방향 줄) · fx_prop(칠성 거울) · fx_reflect(거울 반사 섬광)
	#    · fx_reflect_proj(반사 검기 몸통, TAG_REFLECT) · fx_zone(소금살 약화 결계 부속 루프) · hit_iv(관통 무한 탄: 탄마다 꽂힘 시트 최소 틱 간격)
	"evo_sinjangkal": {"fx": &"vfx_sinjangkal_proj", "fx_cast": &"vfx_sinkal_cast", "fx_catch": &"vfx_sinjangkal_return_arc",
		"fx_hit": &"vfx_sinkal_hit", "fx_turn": &"vfx_sinjangkal_turn", "fx_windup": &"vfx_sinkal_windup", "hit_iv": 4},
	# ↑ 신장칼은 desync 를 끈다(리뷰 2): 12° 부채 4자루가 88px 칼 그림으로 겹치는데, 위상이 90°씩 어긋나면 초승달 궤적이 엇갈려
	#   붉은 매듭 한 덩이가 됐다. 같은 위상이면 바탕 신칼 Lv8 처럼 큰 칼 네 자루가 나란한 호로 읽힌다(바탕보다 1.5배 큰 일제 투척).
	"evo_jusahwajeon": {"fx": &"vfx_jusahwajeon_arrow", "fx_hit": &"vfx_jusahwajeon_hit", "fx_blast": &"vfx_jusahwajeon_blast", "vis_r_px": 16},
	"evo_nojatdon": {"fx": &"vfx_nojatdon_bill", "fx_cast": &"vfx_nojatdon_cast", "fx_hit": &"vfx_nojatdon_hit", "fx_chain": &"vfx_nojatdon_chain", "desync": true},
	"evo_isippalsugeom": {"fx": &"vfx_isippalsu_blade", "fx_cast": &"vfx_isippalsu_wave", "fx_hit": &"vfx_sainsageom_hit",
		"fx_bolt": &"vfx_isippalsu_bolt", "fx_grand": &"vfx_isippalsu_constellation"},
	"union_neoksinkal": {"fx": &"vfx_union_neoksinkal", "fx_cast": &"vfx_union_neoksinkal_cast", "fx_hit": &"vfx_union_neoksinkal_hit",
		"fx_turn": &"vfx_union_neoksinkal_turn", "fx_windup": &"vfx_sinkal_windup", "fx_petal": &"vfx_union_neoksinkal_petal", "desync": true, "hit_iv": 4},
	"union_sogeumsal": {"fx": &"vfx_union_sogeumsal", "fx_hit": &"vfx_gakgung_hit", "fx_blast": &"vfx_union_sogeumsal_blast",
		"fx_zone": &"vfx_union_sogeumsal_barrier", "vis_r_px": 18},
	"union_chilseong_myeonggyeonggeom": {"fx": &"vfx_chilseonggeom_blade", "fx_reflect_proj": &"vfx_chilseonggeom_reflect",
		"fx_cast": &"vfx_chilseonggeom_cast", "fx_hit": &"vfx_chilseonggeom_hit", "fx_bolt": &"vfx_chilseonggeom_bolt",
		"fx_prop": &"vfx_chilseonggeom_mirror", "fx_reflect": &"vfx_chilseonggeom_bounce"},
}
var _m7: Dictionary = {}
## 손 시전 시트 방향(렌더 전용). 서로 다른 표적을 쏘는 각궁(aim distinct)은 fire_dir(가장 가까운 쪽 겨눔)이 실제 첫 화살과
## 어긋날 수 있어(파일럿: 빛살이 화살 반대쪽으로) 첫 화살 방향을 따로 둔다. 판정·보스 계산은 fire_dir 그대로.
var _cast_dir: Vector2 = Vector2.RIGHT
var _m7_hit_tick: PackedInt32Array = PackedInt32Array()   # 관통 무한 진화·결합: 풀 칸별 마지막 꽂힘 시트 틱(렌더 전용)
var _chain_fx: bool = false                                 # 노잣돈 연쇄: 시트로 그렸다(절차 점선은 끈다)
# 신칼 되돌아섬(렌더 전용): 풀 칸별 나가던 속도·born — F_RETURNING 으로 바뀐 첫 프레임에 fx_turn 을 한 번
var _turn_v: PackedVector2Array = PackedVector2Array()
var _turn_born: PackedFloat32Array = PackedFloat32Array()
var _turn_done: PackedFloat32Array = PackedFloat32Array()
var _proc_w: int = -1


func _on_setup() -> void:
	# M7: 기본 무구 4종 + 진화·결합 7종(id 로 찾는다 — 부속 무구는 제 원형 그림을 쓴다)
	_m7 = M7_FEEL.get(String(id), {}) if not is_sub else {}
	if _m7.has("hit_iv"):
		_m7_hit_tick.resize(ProjectilePool.CAPACITY)
		_m7_hit_tick.fill(-100000)
	if _m7.has("fx_turn"):
		_turn_v.resize(ProjectilePool.CAPACITY)
		_turn_born.resize(ProjectilePool.CAPACITY)
		_turn_born.fill(-1.0)
		_turn_done.resize(ProjectilePool.CAPACITY)
		_turn_done.fill(-1.0)
	_targets.resize(16)
	_hs_pos.resize(HS_CAP)
	_hs_tick.resize(HS_CAP)
	_hs_tick.fill(-100000)
	_hs_slot.resize(HS_CAP)
	_hs_slot.fill(-1)
	if _tracks():
		_trav.resize(ProjectilePool.CAPACITY)
		_lastp.resize(ProjectilePool.CAPACITY)
		_marks.resize(ProjectilePool.CAPACITY)
	if bool(params.get("sub_orbit", false)):
		add_sub(&"orbit", {"permanent": true}, {"dmg": s("orbit_dmg", 12.0), "amt": s("orbit", 3.0), "area": 2.2, "omega": 216, "hit_iv": 0.5, "cd": 4}, "white")
	if bool(params.get("sub_barrier", false)):
		var zp: Dictionary = {"place": "follow", "push": true, "base": "wpn_sogeum"}
		if _m7.has("fx_zone"):
			# 소금살 결계: 결합 제 울타리(꽂힌 소금 화살 기둥) 루프 — 판정 원 사다리. 렌더 전용 feel 만 넘긴다(수치 동일).
			zp["feel"] = {"fx_zone": String(_m7["fx_zone"])}
		add_sub(&"drop_zone", zp, {"dmg": s("aura_dmg", 8.0), "area": s("aura_r", 2.6), "push": 0.8, "tick": 0.5, "dur": 1.0, "cd": 1.0}, "white")


func _tracks() -> bool:
	return bool(params.get("stars", false)) or bool(params.get("petals", false)) or bool(params.get("mirrors", false))


func _count() -> int:
	var n: int = maxi(1, int(s("amt", 1)))
	if bool(params.get("amt_sinjang", false)):
		n += sinjang() * int(params.get("sinjang_per", 1))
		n = mini(n, int(limit("amt_cap", 10)))
	return mini(n, int(Data.num("weapons", "globals.amount_cap_global", 10)) + 5)


func fire() -> void:
	var pp: ProjectilePool = pool()
	if pp == null:
		return
	var n: int = _count()
	var o: Vector2 = player_pos()
	var aim: String = String(params.get("aim", "nearest"))
	var range_u: float = s("area", 6.0)
	var base: Vector2
	if aim == "move":
		base = move_dir()
	elif aim == "elite":
		base = aim_dir(maxf(range_u, 10.0), true)
	else:
		base = aim_dir(range_u + 2.0)
	fire_dir = base
	var fan: float
	if String(params.get("fan_field", "")) == "angle":
		fan = deg_to_rad(s("angle", 30.0))
	else:
		fan = deg_to_rad(float(params.get("spread_deg", 12.0))) * float(n - 1)
	var spd: float = s("spd", 10.0) * K.UNIT_PX * speed_mult()
	var range_px: float = range_u * K.UNIT_PX
	var hit_r: float = maxf(s("hitbox", 0.3), s("width", 0.0) * 0.5) * K.UNIT_PX * sqrt(area_mult())
	var ret: bool = bool(params.get("return", false))
	var red: bool = is_red()
	var track: bool = _tracks()
	var nt: int = 0
	var bk: int = -1                       # 신령의 시험: 신령에게 가는 화살(각궁처럼 서로 다른 표적을 쏠 때)
	if aim == "distinct":
		nt = nearest_n(o, range_px, n, _targets)
		if boss_first(o, range_px, _targets[0] if nt == 1 and n == 1 else -1):
			bk = mini(nt, n - 1)
			fire_dir = (boss_pt() - o).normalized()
	for k in n:
		var dir: Vector2
		if k == bk:
			dir = fire_dir
		elif k < nt:
			dir = (enemies().pos_of(_targets[k]) - o).normalized()
		else:
			var t: float = 0.0 if n == 1 else (float(k) / float(n - 1) - 0.5)
			dir = base.rotated(fan * t)
		var life: float = range_px / maxf(spd, 1.0)
		if not ret and int(s("pierce", 1)) == 1:
			life = boss_cut_life(o, dir, spd, life)     # 신령의 시험: 꿰뚫지 않는 탄은 신령 몸에서 멈춘다
		var i: int = pp.spawn_player(slot, o, dir * spd, life, hit_r, s("dmg", 5.0), int(s("pierce", 1)), ret, TAG_MAIN, red, track)
		if ret and i >= 0:
			_out_n += 1
		if track and i >= 0:
			_trav[i] = 0.0
			_lastp[i] = o
			_marks[i] = 0
	_cast_dir = fire_dir
	if aim == "distinct" and nt > 0 and bk != 0:
		_cast_dir = (enemies().pos_of(_targets[0]) - o).normalized()
	_waves += 1
	if bool(params.get("stars", false)) and _waves % maxi(1, int(s("grand_every", 28))) == 0:
		_grand_bolts()
	_flash_t = 0.0


## 신령의 시험: 날아가는 탄이라 쏜 쪽에 신령이 있어야 닿고, 닿기까지 시간이 걸린다(불꽃·막대가 탄과 함께 움직이게).
func boss_hit_s(ap: Vector2, body_r: float, min_r: float, max_r: float) -> float:
	var rel: Vector2 = ap - player_pos()
	var d: float = rel.length()
	if d - body_r > clampf(s("area", 6.0) * K.UNIT_PX, min_r, max_r):
		return -1.0
	if d > body_r:
		var fan: float = deg_to_rad(s("angle", 30.0)) if String(params.get("fan_field", "")) == "angle" else deg_to_rad(float(params.get("spread_deg", 12.0))) * float(_count() - 1)
		if absf(fire_dir.angle_to(rel)) > fan * 0.5 + atan2(body_r, d):
			return -1.0
	return maxf(0.0, d - body_r) / maxf(1.0, s("spd", 10.0) * K.UNIT_PX * speed_mult())


## 이십팔수: 화면 안 적 28체 일제 낙뢰.
func _grand_bolts() -> void:
	var em: EnemyManager = enemies()
	if em == null:
		return
	var n: int = em.query_circle(player_pos(), 11.0 * K.UNIT_PX, _q)
	var cnt: int = mini(n, int(s("grand_bolts", 28)))
	for k in cnt:
		var i: int = _q[k]
		var gr: float = s("bolt_r", 1.2) * K.UNIT_PX
		schedule_strike(em.pos_of(i), 0.1 + 0.02 * float(k), gr, s("grand_dmg", 60.0), 0.0, _strike_fx("fx_bolt", gr))
	play_fx(fx_name("fx_grand"), player_pos())
	Juice.add_trauma(0.35)


func on_projectile_hit(enemy_slot: int, dmg: float, dir: Vector2, tag: int = 0, proj_index: int = -1) -> void:
	var em: EnemyManager = enemies()
	if em == null:
		return
	var f: int = em.flags[enemy_slot]
	var pull: bool = (f & EnemyManager.F_PULLIL) != 0
	var han_before: float = em.han[enemy_slot]
	deal(enemy_slot, dmg * (s("reflect_mult", 0.7) if tag == TAG_REFLECT else 1.0), dir, s("kb", 0.0))
	if bool(params.get("burn", false)):
		add_dot(enemy_slot, s("burn_dps", 6.0), s("burn_dur", 3.0) * dur_mult())
	if bool(params.get("chain", false)) and pull and (f & EnemyManager.F_ELITE_PLUS) == 0:
		var puri: float = minf(Game.stat(&"stat_puri", 3.0), 6.0)
		if dmg * puri * Game.stat(&"stat_sinppal", 1.0) >= han_before:
			_chain_from(enemy_slot)
	if tag == TAG_MAIN and Game.game_tick - fire_anim_tick <= 1:
		var ep: Vector2 = em.pos_of(enemy_slot)
		if ep.distance_to(fire_pos) <= NEAR_HIT_PX:
			var bh: int = em.body_h_of(enemy_slot)
			_near_tick = Game.game_tick
			_near_from = hand_point(dir)
			_near_to = K.rndv(ep + Vector2(0, -roundf(bh * 0.5)) - dir * 3.0)
	if proj_index >= 0 and not _m7.is_empty():
		# M7 꽂힘: 맞은 귀신 몸 가운데에 진행 방향 줄로 1배(공용 hit_spark ×2 는 겹치지 않게 뺀다). 신칼(되돌아오는 칼)도 꽂힐 때마다.
		# 관통 무한 칼(신장칼·넋신칼 4자루가 무리를 왕복): 탄마다 hit_iv 틱에 한 장 — 무리 속에서 꽂힘 시트가 칼날을 덮지 않게.
		if not _m7_hit_tick.is_empty() and proj_index < _m7_hit_tick.size():
			if Game.game_tick - _m7_hit_tick[proj_index] < int(_m7["hit_iv"]):
				return
			_m7_hit_tick[proj_index] = Game.game_tick
		_play_m7_hit(fx_name("fx_hit"), em.pos_of(enemy_slot) + Vector2(0, -roundf(em.body_h_of(enemy_slot) * 0.5)), dir)
	elif proj_index >= 0 and not bool(params.get("return", false)):
		if fx_name("fx_hit") != &"":
			play_fx(fx_name("fx_hit"), em.pos_of(enemy_slot) + Vector2(0, -8))
		# 꽂힘(design/19 §5.2 B③): hit_spark 첫 프레임 scale 2 를 1f — 관통 탄은 마지막 대상(관통 1 = 첫 대상)만
		_hs_pos[_hs_head] = em.pos_of(enemy_slot) + Vector2(0, -roundf(em.body_h_of(enemy_slot) * 0.5))
		_hs_tick[_hs_head] = Game.game_tick
		_hs_slot[_hs_head] = enemy_slot
		_hs_head = (_hs_head + 1) % HS_CAP


func _play_m7_hit(fid: StringName, pos: Vector2, dir: Vector2) -> void:
	var v: VfxPlayer = Game.vfx as VfxPlayer
	if v == null or fid == &"":
		return
	var fx: Dictionary = VfxLib.get_fx(fid)
	if bool(fx.get("loop", false)) or bool(fx.get("placeholder", true)):
		return
	if kind != KIND_WEAPON:
		_play_evo(fid, pos, dir.angle() if dir.length_squared() > 0.0001 else INF)
	elif fx.has("dir_rows") and dir.length_squared() > 0.0001:
		v.play(fid, pos, 0.0, 1.0, {"angle": dir.angle(), "near_shot": true})
	else:
		v.play(fid, pos, 0.0, 1.0, {"near_shot": true})


## 진화·결합 M7 원샷(꽂힘·폭발·낙뢰·연쇄·반사 섬광): 일반 블렌드 1배. 새 시트는 먹 테두리·붉은 사다리로 그렸다 —
## art_vfx_list 의 옛 'add'(isippalsu_bolt·constellation)로 재생하면 테두리가 사라지고 붉은빛이 옅은 노랑으로 바랜다.
## value(px) > 0 이면 크기 사다리 칸, ang 이 유한하면 16 방향 줄.
func _play_evo(fid: StringName, pos: Vector2, ang: float = INF, value: float = -1.0) -> void:
	var v: VfxPlayer = Game.vfx as VfxPlayer
	if v == null or fid == &"":
		return
	if value > 0.0:
		fid = VfxLib.variant(fid, value)
	var fx: Dictionary = VfxLib.get_fx(fid)
	if bool(fx.get("loop", false)) or bool(fx.get("placeholder", true)):
		return
	if is_finite(ang) and fx.has("dir_rows"):
		v.play(fid, pos, 0.0, 1.0, {"angle": ang, "additive": false, "near_shot": true})
	else:
		v.play(fid, pos, 0.0, 1.0, {"additive": false, "near_shot": true})


## 지연 타격(낙뢰·폭발·꽃잎)의 시트 id: 크기 사다리면 판정 반경 r_px 칸을 예약할 때 고른다(_tick_strikes → play_fx 는 value 를 넘기지 않는다).
func _strike_fx(key: String, r_px: float) -> StringName:
	var fid: StringName = fx_name(key)
	return VfxLib.variant(fid, r_px) if fid != &"" else fid


## 진화·결합 M7: 지연 타격·28수 일제 시트도 일반 블렌드로(_play_evo). 그 밖은 예전 그대로.
func play_fx(fx_id: StringName, pos: Vector2, flip: int = 0, angle: float = INF) -> void:
	if kind == KIND_WEAPON or _m7.is_empty():
		super.play_fx(fx_id, pos, flip, angle)
		return
	_play_evo(fx_id, pos, angle)


## M7: 기본 무구는 data feel 이 먼저(옛 공용 hit_spark 는 새 꽂힘 시트로 바꾼다), 없으면 M7_FEEL.
## 진화·결합은 M7_FEEL 이 먼저 — data feel 에 남은 옛 id(바탕 무구에서 물려받은 시전·꽂힘, neokkkotbi_column 등)를 덮는다.
## 최종 감사(M7): 기본 무구(신칼·각궁·지전·사인참사검)의 16방향 손 시전 시트는 WeaponManager 'Markers' 층(무당 둘레 흐림 없음,
## 무당 z6 아래 z4)에 그린다. 무구 층에서는 손이 무당 둘레 20px 흐림 안이라 0f 시전 섬광이 16% 로 꺼져, 붙어 선 귀신에게 쏠 때
## '무엇이 나갔는지'가 보이지 않았다(review_proj 공유 요청 1). 무당 아래 층이라 몸 상자는 덮지 않고, 몸 밖으로 뻗은 빛살만 제 세기로 보인다.
## 진화·결합의 시전은 그대로 무구 층(진화 담당이 따로 판단).
func _cast_on_markers() -> bool:
	if kind != KIND_WEAPON or not _m7.has("fx_cast"):
		return false
	return VfxLib.get_fx(fx_name("fx_cast")).has("dir_rows")


func draw_markers(ci: CanvasItem) -> void:
	if not _cast_on_markers():
		return
	var sf: float = since_fire()
	if sf < 0.6:
		draw_sheet(ci, fx_name("fx_cast"), hand_point(_cast_dir, 4.0), sf, 0, Color.WHITE, false, -1.0, _cast_dir.angle())


func fx_name(key: String) -> StringName:
	if _m7.has(key):
		if kind != KIND_WEAPON:
			return _m7[key]
		var fv: String = String(feel.get(key, ""))
		if fv == "" or fv.begins_with("vfx_hit_spark"):
			return _m7[key]
	return super.fx_name(key)


## 꽂힌 적이 그 틱에 쓰러졌나(죽음·해원 대기·사라짐). 렌더 전용 읽기.
static func _hs_killed(em: EnemyManager, i: int) -> bool:
	if i < 0 or i >= em.flags.size():
		return false
	var f: int = em.flags[i]
	return (f & EnemyManager.F_ALIVE) == 0 or (f & (EnemyManager.F_DYING | EnemyManager.F_PENDING_HAEWON)) != 0


## 노잣돈 연쇄 해원: chain_r 안 다른 풀릴 기색 일반 잡귀 1체(연쇄의 연쇄 없음).
func _chain_from(src: int) -> void:
	var em: EnemyManager = enemies()
	var c: Vector2 = em.pos_of(src)
	var n: int = em.query_circle(c, s("chain_r", 3.0) * K.UNIT_PX, _q)
	for k in n:
		var i: int = _q[k]
		if i == src:
			continue
		var f: int = em.flags[i]
		if (f & EnemyManager.F_PULLIL) != 0 and (f & (EnemyManager.F_ELITE_PLUS | EnemyManager.F_DYING)) == 0:
			em.force_haewon(i, &"white")
			_chain_a = c
			_chain_b = em.pos_of(i)
			_chain_tick = Game.game_tick
			# 노잣돈 엽전 꾸러미(M7): 풀린 귀신 a → 연쇄된 귀신 b(몸 높이 −10 = 그리던 점선 자리). 피벗 = a·b 가운데,
			# value = a→b 길이(길이 사다리 칸 끝이 b 에 닿는다), 줄 = (b − a) 방향. 시트가 있으면 절차 점선은 끈다.
			var ca: Vector2 = c + Vector2(0, -10)
			var cb: Vector2 = _chain_b + Vector2(0, -10)
			_chain_fx = false
			var cid: StringName = fx_name("fx_chain") if _m7.has("fx_chain") else &""
			if cid != &"" and not bool(VfxLib.get_fx(cid).get("placeholder", true)) and ca.distance_to(cb) >= 1.0:
				_play_evo(cid, (ca + cb) * 0.5, (cb - ca).angle(), ca.distance_to(cb))
				_chain_fx = true
			return


var _chain_a: Vector2 = Vector2.ZERO
var _chain_b: Vector2 = Vector2.ZERO
var _chain_tick: int = -100000


## 손 무기(design/19 §6): 귀환 탄이 날아가 있는 동안 손에서 숨긴다(4초 넘으면 안전하게 다시 보임).
func held_out() -> bool:
	return _out_n > 0 and since_fire() < 4.0


func on_projectile_end(tag: int, pos: Vector2, _vel: Vector2, reason: int) -> void:
	if tag == TAG_MAIN and bool(params.get("return", false)):
		_out_n = maxi(0, _out_n - 1)
	if reason == ProjectilePool.END_RETURNED:
		if bool(params.get("catch", false)):
			deal_circle(player_pos(), s("catch_r", 1.5) * K.UNIT_PX * area_mult(), s("dmg", 20.0), 0.3)
			_catch_tick = Game.game_tick
		if stem == "sinkal":
			Audio.play_sfx(&"sfx_wpn_sinkal__return", &"SFX", -14.0, 0.05)
	elif bool(params.get("blast", false)):
		var br: float = s("blast_r", 1.5) * K.UNIT_PX * area_mult()
		schedule_strike(pos, 0.0, br, s("blast_dmg", 14.0), 0.2, _strike_fx("fx_blast", br))


func on_projectile_step(tag: int, i: int, pos: Vector2) -> void:
	if i < 0 or i >= _trav.size():
		return
	_trav[i] += pos.distance_to(_lastp[i])
	_lastp[i] = pos
	if bool(params.get("stars", false)) and tag == TAG_MAIN:
		if _trav[i] >= 3.0 * K.UNIT_PX and int(_marks[i]) < int(s("bolts_per_wave", 3)):
			_trav[i] = 0.0
			_marks[i] += 1
			var sr: float = s("bolt_r", 1.2) * K.UNIT_PX * area_mult()
			schedule_strike(pos, 0.5, sr, s("bolt_dmg", 24.0), 0.0, _strike_fx("fx_bolt", sr))
	if bool(params.get("petals", false)):
		if _trav[i] >= 1.5 * K.UNIT_PX and int(_marks[i]) < 8:
			_trav[i] = 0.0
			_marks[i] += 1
			var pr: float = s("petal_r", 1.0) * K.UNIT_PX * area_mult()
			schedule_strike(pos, 0.3, pr, s("petal_dmg", 10.0), 0.0, _strike_fx("fx_petal", pr), 1)
	if bool(params.get("mirrors", false)) and tag == TAG_MAIN and _marks[i] == 0:
		var nm: int = maxi(1, int(s("mirrors", 4)))
		for k in nm:
			var mp: Vector2 = _mirror_pos(k, nm)
			if mp.distance_squared_to(pos) <= 196.0:
				_marks[i] = 1
				var pp: ProjectilePool = pool()
				var t: int = find_target(mp, 9.0 * K.UNIT_PX)
				var d: Vector2 = (enemies().pos_of(t) - mp).normalized() if t >= 0 else (mp - player_pos()).normalized()
				var spd: float = s("spd", 14.0) * K.UNIT_PX * speed_mult()
				pp.spawn_player(slot, mp, d * spd, s("area", 8.0) * K.UNIT_PX / spd, maxf(s("width", 1.0) * 0.5, 0.3) * K.UNIT_PX, s("dmg", 30.0), -1, false, TAG_REFLECT, false, false)
				# 칠성: 거울에서 빛으로 꺾이는 순간(렌더 전용) — 거울 그림 가운데(_mirror_pos + (0,-14))에서 나가는 방향 줄로 한 번
				_play_evo(fx_name("fx_reflect"), mp + Vector2(0, -14), d.angle())
				if t >= 0:
					var mr: float = s("bolt_r", 1.3) * K.UNIT_PX
					schedule_strike(enemies().pos_of(t), 0.25, mr, s("bolt_dmg", 28.0), 0.0, _strike_fx("fx_bolt", mr))
				break


## 넋신칼 꽃잎(code 1): 백 꽃잎 — 결합이라도 꽃잎은 백.
func _strike(code: int, p: Vector2, r_px: float, dmg: float, kb_u: float) -> void:
	if code == 1:
		var save: int = color
		color = K.DmgColor.WHITE
		deal_circle(p, r_px, dmg, 0.0)
		color = save
	else:
		deal_circle(p, r_px, dmg, kb_u)


func _mirror_pos(k: int, n: int) -> Vector2:
	return player_pos() + Vector2.from_angle(_mirror_phase + TAU * float(k) / float(n)) * 2.5 * K.UNIT_PX


func tick(dt: float) -> void:
	_mirror_phase += 1.6 * dt


# ─── 렌더 전용 연출(파일럿 r3: GAME_FEEL 3.1·3.2) — 시뮬을 바꾸지 않는다 ─────────────

func proj_visual(tag: int) -> Dictionary:
	var out: Dictionary = super.proj_visual(tag)
	if not _m7.is_empty() and (tag == TAG_MAIN or (tag == TAG_REFLECT and _m7.has("fx_reflect_proj"))):
		# M7: 16 방향 줄 시트를 1배로(풀이 탄마다 속도 각도 줄·rad[i] 사다리 칸을 고른다). 옛 신칼 구간 orient(dir8/spin)·배율은 쓰지 않는다.
		# 칠성 반사 검기(TAG_REFLECT): 붉은 날 없이 빛으로만 된 같은 가족 검기 — 거울을 지나 '빛이 된 칼'.
		out["fx"] = _m7["fx_reflect_proj"] if tag == TAG_REFLECT else _m7["fx"]
		out["orient"] = &"dir16"
		for k: String in ["orient_out", "orient_apex", "orient_ret", "apex_frac", "scale", "fps"]:
			out.erase(k)
		if _m7.has("vis_r_px"):
			out["vis_r_px"] = int(_m7["vis_r_px"])
		out["desync"] = bool(_m7.get("desync", false))
		out["core_len"] = 0                 # 시트가 제 몸통·꼬리(술·깃·종이 꼬리·잔물결)를 그린다 — 한지 심선은 겹친다
		out["ghosts"] = 0
		out["ghost_col"] = K.COL_HANJI
		return out
	if bool(params.get("blade", false)) and not out.has("fx"):
		out["orient"] = &"dir4"
	# 날아감(design/19 §5.2 B②): 몸통 한지 심(진행 방향 선) + 잔상 2장(붉은·결합 = jk-hi, 흰 = 한지) — 날리는 무구 전부.
	#   신칼 10px · 각궁 화살 몸통 · 검기 12px · 지전 6px. 진화·결합 탄은 scale 2 기본(32px 이하 시트·절차 그림).
	out["core_len"] = int(CORE_LEN.get(stem, 8))
	# M3 반복 2: 풀이 그리던 잔상 그림(같은 붉은 탄 그림 2~6장 겹쳐 찍기)은 끈다 — 단계가 오르면 붉은 사다리·쐐기 면이 됐다(6:30 신장칼·9:00 넋신칼).
	# 지나간 길은 붓 획(brush_pass: 옅은 금 갈필 + 머리의 가는 심)이 맡는다. 측정도 획(measure_stroke)이 센다.
	out["ghosts"] = 0
	out["ghost_col"] = K.COL_HANJI
	if kind != KIND_WEAPON and not out.has("scale"):
		var fxd: Dictionary = VfxLib.get_fx(StringName(out["fx"])) if out.has("fx") else {}
		var big: bool = false
		if not fxd.is_empty() and not bool(fxd.get("placeholder", true)):
			for rr: Rect2 in fxd["regions"]:
				big = big or maxf(rr.size.x, rr.size.y) > 16.0   # 32px 회전 칼 시트 ×2 는 무당 몸을 덮는 큰 덩어리가 됐다(setD)
		if not big:
			out["scale"] = 2
			out["core_len"] = int(out["core_len"]) * 2
	return out


const CORE_LEN: Dictionary = {"sinkal": 10, "gakgung": 9, "sainsageom": 12, "jijeon": 6}


func projectile_texture() -> Texture2D:
	# 검기 폭은 레벨 width 를 따른다(예전: Lv1 폭으로 굳었다). 풀의 그림 캐시는 레벨업마다 비워지니 여기서 폭이 바뀌면 다시 만든다.
	var w: int = clampi(int(s("width", 0.8) * 24.0), 16, 28) if bool(params.get("blade", false)) else 10
	if _proc_tex == null or w != _proc_w:
		_proc_w = w
		_proc_tex = make_blade_texture(w, 5 if bool(params.get("blade", false)) else 3)
	return _proc_tex


# ─── 획(stroke): 내 탄이 지나온 길(M3-G2 → M3 반복 2 붓 획) ────────────────────────────
## 탄마다 지나온 길(던질 때 속도 × cover.stroke_s, 날아간 시간 이하)을 붓 획 하나로(04 §6, WeaponBase.BrushBatch):
## 넓은 자리(머리 폭 = 판정 지름 × stroke_w → 꼬리 STROKE_TAIL 배)는 옅은 금 → 한지 갈필 가닥(α ≤ 0.15), 붉음·흰빛은 머리의 가는 심만
## (흰 → 금 → 붉은 무구 #e4604f → 사라짐, 나이 0.16~0.24초). 길 위 한 점은 탄이 지난 뒤 0.35초 안에 한지 잔상(α ≤ 0.07)으로 내려가고
## stroke_s 에 사라진다. 가닥은 고르지 않게 끊기고 조금 휜다(STROKE_BOW) — 신칼 세 자루 부채가 손에 모이는 붉은 쐐기 면이 되지 않게.
## 진화·결합 = 심 2px·흰 금(붉음 대신 금). 렌더 전용(풀 배열 읽기 — 시뮬·난수 무관). footprint 는 같은 나이 곡선에서 보이는 토막만 잰다.
## 층: 무구 본 층 맨 아래 붓 묶음(WeaponManager.brush_main, 월드 z4) — 위협 층(CanvasLayer 7·9)보다 아래.
const STROKE_TAIL: float = 0.3
const STROKE_BOW: float = 0.05


## i 번 탄의 획 길이·폭·속도(배열을 만들지 않게 멤버에 남긴다): _so_ln 길이 px(0 = 획 없음), _so_d 뒤쪽 단위 방향, _so_w 머리 폭 px,
## _so_sp 던질 때 속도 px/s, _so_seed 무늬 씨앗.
var _so_ln: float = 0.0
var _so_d: Vector2 = Vector2.ZERO
var _so_w: float = 0.0
var _so_sp: float = 1.0
var _so_seed: int = 0


func _stroke_of(pp: ProjectilePool, i: int, te: float, ww: float, sp0: float) -> void:
	var v: Vector2 = Vector2(pp.vx[i], pp.vy[i])
	var sp: float = v.length()
	_so_ln = 0.0
	if sp < 1.0:
		return
	var age: float = maxf(0.0, Game.time_sec() - pp.born[i])
	# 길이는 '던질 때 속도'(레벨 spd) 기준 — 지금 속도로 재면 신칼처럼 꼭짓점에서 느려지는 탄의 획이 뭉툭한 토막이 된다
	_so_sp = maxf(sp, sp0)
	_so_ln = _so_sp * minf(te, age)
	_so_d = -v / sp
	_so_w = maxf(2.0, roundf(2.0 * pp.rad[i] * ww))
	_so_seed = brush_seed(i) + int(pp.born[i] * 60.0) * 31


## 획 잔상(cover.stroke_fade 초): 탄이 사라진(꽂힘·사거리 끝·되돌아옴) 뒤 마지막 획이 그 자리에 남아 계속 나이 들며 옅어진다 — 빠른 화살·검기도
## 지나간 길이 읽힌다. 프레임마다 한 번(그리기·측정 어느 쪽이 먼저 불러도) 살아 있는 탄의 획을 기억해 두고, 사라진 칸의 획을 잔상으로 옮긴다.
## 렌더 전용(풀 배열 읽기, 연출 시계 Game.anim_time). 내 탄 칸 목록은 WeaponManager.proj_idx(프레임마다 한 번 4096칸을 훑어 무구별로 나눔).
const FADE_CAP: int = 24
var _fd: Array = []                 # [머리(지면), 뒤 방향, 길이, 머리 폭, 시작(anim 초), 속도, 씨앗]
var _live: Dictionary = {}          # 풀 칸 → [born, 머리, 뒤 방향, 길이, 머리 폭, 속도, 씨앗]
var _trk_frame: int = -1


func _my_idx(pp: ProjectilePool) -> PackedInt32Array:
	var wm: WeaponManager = mgr as WeaponManager
	if wm == null:
		return PackedInt32Array()
	return wm.proj_idx(pp, slot)


func _track_strokes(pp: ProjectilePool) -> void:
	var fr: int = Engine.get_process_frames()
	if fr == _trk_frame:
		return
	_trk_frame = fr
	var fade: float = cover_v("stroke_fade", 0.0)
	var now: float = Game.anim_time()
	var k: int = 0
	while k < _fd.size():
		if now - float(_fd[k][4]) > fade or now < float(_fd[k][4]):
			_fd.remove_at(k)
		else:
			k += 1
	if fade <= 0.0:
		_live.clear()
		return
	var te: float = cover_v("stroke_s", 0.0)
	var ww: float = cover_v("stroke_w", 1.0)
	var sp0: float = s("spd", 10.0) * K.UNIT_PX * speed_mult()
	var seen: Dictionary = {}
	for i: int in _my_idx(pp):
		_stroke_of(pp, i, te, ww, sp0)
		seen[i] = [pp.born[i], Vector2(pp.px[i], pp.py[i]), _so_d, _so_ln, _so_w, _so_sp, _so_seed]
	for i2: int in _live:
		var o: Array = _live[i2]
		if seen.has(i2) and float(seen[i2][0]) == float(o[0]):
			continue
		if float(o[3]) >= 3.0:
			_fd.append([o[1], o[2], o[3], o[4], now, o[5], o[6]])
			if _fd.size() > FADE_CAP:
				_fd.remove_at(0)
	_live = seen


func brush_pass(bb: BrushBatch) -> void:
	var te: float = cover_v("stroke_s", 0.0)
	if te <= 0.0:
		return
	var pp: ProjectilePool = pool()
	if pp == null or (pp.player_alive <= 0 and _fd.is_empty()):
		return
	var fxa: float = fx_alpha()
	if fxa <= 0.02:
		return
	var t: int = vis_tier()
	var red: bool = not is_white()
	var al: float = pp._alpha
	var hole: Rect2 = body_hole()
	var lift: Vector2 = Vector2(0, -pp._lift_player)
	_track_strokes(pp)
	if not _fd.is_empty():
		var fade: float = maxf(0.01, cover_v("stroke_fade", 0.0))
		var now: float = Game.anim_time()
		for e: Array in _fd:
			var dt: float = now - float(e[4])
			var u: float = clampf(1.0 - dt / fade, 0.0, 1.0)
			if u <= 0.0:
				continue
			# 사라진 탄의 획: 길 위 점들이 계속 나이 든다(+dt) — 심은 0.1초 안에 꺼진다
			bb.stroke_straight(e[0] + lift, e[1], e[2], dt, e[5], te, e[3], STROKE_TAIL, red, t, int(e[6]), hole, fxa * u, STROKE_BOW,
				clampf(1.0 - dt / 0.1, 0.0, 1.0))
	var ww: float = cover_v("stroke_w", 1.0)
	var sp0: float = s("spd", 10.0) * K.UNIT_PX * speed_mult()
	for i: int in _my_idx(pp):
		_stroke_of(pp, i, te, ww, sp0)
		if _so_ln < 3.0:
			continue
		var gp: Vector2 = Vector2(lerpf(pp.ppx[i], pp.px[i], al), lerpf(pp.ppy[i], pp.py[i], al)) + lift
		bb.stroke_straight(gp, _so_d, _so_ln, 0.0, _so_sp, te, _so_w, STROKE_TAIL, red, t, _so_seed, hole, fxa, STROKE_BOW)


## 발자국: 획(측정 전용, 붓 획과 같은 중심선·폭·나이 곡선 — 보이는 토막만) — 탄 그림 원은 vis_probe 가 ProjectilePool 에서 칸별로 더한다.
func footprint(fp: TierFx) -> void:
	var te: float = cover_v("stroke_s", 0.0)
	if not fp.record_m or te <= 0.0:
		return
	var pp: ProjectilePool = pool()
	if pp == null:
		return
	_track_strokes(pp)
	var fade: float = maxf(0.01, cover_v("stroke_fade", 0.0))
	var now: float = Game.anim_time()
	for e: Array in _fd:
		var dt: float = now - float(e[4])
		BrushBatch.measure_straight(fp, e[0], e[1], e[2], dt, e[5], te, e[3], STROKE_TAIL, clampf(1.0 - dt / fade, 0.0, 1.0))
	var ww: float = cover_v("stroke_w", 1.0)
	var sp0: float = s("spd", 10.0) * K.UNIT_PX * speed_mult()
	for i: int in _my_idx(pp):
		_stroke_of(pp, i, te, ww, sp0)
		if _so_ln < 3.0:
			continue
		BrushBatch.measure_straight(fp, Vector2(pp.px[i], pp.py[i]), _so_d, _so_ln, 0.0, _so_sp, te, _so_w, STROKE_TAIL)


func draw(ci: CanvasItem) -> void:
	var now: int = Game.anim_tick()
	# 선딜: 신칼 시트(파일럿) 또는 공통 손 반짝
	if wu_target >= 0.0:
		var d: Vector2 = aim_dir(s("area", 8.0) + 2.0, String(params.get("aim", "")) == "elite")
		var drew: bool = false
		if _m7.has("fx_windup") and HeldWeapon.def_for(self).is_empty():
			# M7 신칼 선딜: 손(피벗) = 칼자루 가운데, 16 방향 줄 — 뒤집기·손 앞 밀기 없이 1배(3f @30fps = windup_f 2).
			drew = draw_sheet(ci, _m7["fx_windup"], hand_point(d), Game.anim_time() - wu_anim_t0, 0, Color.WHITE, false, -1.0, d.angle())
			if not drew:
				drew = draw_sheet_frame_m7(ci, _m7["fx_windup"], hand_point(d), d.angle())
		elif stem == "sinkal" and HeldWeapon.def_for(self).is_empty():
			var fx: Dictionary = VfxLib.get_fx(&"vfx_sinkal_windup")
			var regions: Array = fx.get("regions", [])
			if not bool(fx.get("placeholder", true)) and not regions.is_empty():
				var fi: int = mini(int((Game.anim_time() - wu_anim_t0) * float(fx["fps"])), regions.size() - 1)
				var r: Rect2 = regions[maxi(fi, 0)]
				var hp: Vector2 = hand_point(d) + K.rndv(K.dir8(d) * (WINDUP_REACH - 6.0))
				var flip: bool = d.x < 0.0
				ci.draw_set_transform(hp, 0.0, Vector2(-1.0 if flip else 1.0, 1.0))
				ci.draw_texture_rect_region(fx["texture"], Rect2(-K.rndv(fx["pivot"]), r.size), r)
				ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
				drew = true
		if not drew and HeldWeapon.def_for(self).is_empty():
			draw_windup_hand(ci, d)
			if bool(params.get("blade", false)):
				# 칼날 기 모음: 손 앞 검기 예고선(진행에 따라 길어짐)
				var wp: float = windup_prog()
				var hp2: Vector2 = hand_point(d, 8.0)
				var ln: float = roundf(6.0 + 10.0 * wp)
				ci.draw_line(hp2, hp2 + K.rndv(K.dir8(d) * ln), col_dk(), 1.0)
	# 발사 섬광(손 16px 1f) + 검기 시전 시트
	var sf: float = since_fire()
	var hd: Dictionary = HeldWeapon.def_for(self)
	if not hd.is_empty():
		# 손 무기가 있으면 출발 십자 6px(2f): 손 기준점에서 한지 십자 + 붉은 무기는 jk-hi 테(design/19 §5.2 B①). 활은 HeldWeapon 이 활 끝에.
		var age: int = Game.anim_tick_cur - fire_anim_tick
		if age >= 0 and age < 2 and String(hd.get("anim", "")) != "bow" and not _m7.has("fx_cast"):   # M7 시전 시트 첫 프레임이 출발 십자를 그린다
			var pl: Player = Game.player as Player
			var hw: Vector2 = pl.hand_world(&"main") if pl != null else hand_point(fire_dir, 8.0)
			var hp4: Vector2 = K.rndv(hw + K.dir8(fire_dir) * 3.0)
			if age == 0:
				ci.draw_rect(Rect2(hp4 + Vector2(-4, -1), Vector2(9, 3)), col_hi())
				ci.draw_rect(Rect2(hp4 + Vector2(-1, -4), Vector2(3, 9)), col_hi())
				ci.draw_rect(Rect2(hp4 + Vector2(-3, 0), Vector2(7, 1)), K.COL_HANJI)
				ci.draw_rect(Rect2(hp4 + Vector2(0, -3), Vector2(1, 7)), K.COL_HANJI)
			else:
				ci.draw_rect(Rect2(hp4 + Vector2(-2, 0), Vector2(5, 1)), col_hi())
				ci.draw_rect(Rect2(hp4 + Vector2(0, -2), Vector2(1, 5)), col_hi())
	elif sf < 0.05 and fx_name("fx_cast") == &"":
		var hp3: Vector2 = hand_point(fire_dir, 8.0)
		ci.draw_rect(Rect2(hp3 - Vector2(2, 2), Vector2(5, 5)), col_hi())
		ci.draw_rect(Rect2(hp3 - Vector2(0, 4), Vector2(1, 9)), K.COL_HANJI)
		ci.draw_rect(Rect2(hp3 - Vector2(4, 0), Vector2(9, 1)), K.COL_HANJI)
	# 꽂힘 1f: hit_spark 첫 프레임 scale 2(24~32px)
	# 크게(2회차): 처치(해원)로 이어진 꽂힘은 첫 틱 scale 3(36~48px). 흰 스파크 심이 순백이라 무당 몸 상자 +16px 에 닿으면 2 그대로.
	var big: bool = fx_big()
	var em5: EnemyManager = enemies() if big else null
	var hole5: Rect2 = body_hole().grow(16.0)
	for k5 in HS_CAP:
		var ha: int = Game.anim_tick_cur - _hs_tick[k5]
		if ha >= 0 and ha < 2:
			var sfx5: StringName = &"vfx_hit_spark_white" if is_white() else &"vfx_hit_spark_red"
			var sc5: int = 2
			if ha == 0 and em5 != null and _hs_killed(em5, _hs_slot[k5]) and not hole5.intersects(Rect2(_hs_pos[k5] - Vector2(24, 24), Vector2(48, 48))):
				sc5 = 3
			draw_sheet_frame(ci, sfx5, _hs_pos[k5], 0, sc5)
	# 손 시전 시트. 신장칼(catch)은 예전 data 의 fx_cast 가 귀환 참격이라 막았다 — M7 은 귀환 참격을 fx_catch 로 따로 둔다.
	if fx_name("fx_cast") != &"" and sf < 0.6 and (not bool(params.get("catch", false)) or _m7.has("fx_catch")):
		var cid: StringName = fx_name("fx_cast")
		if VfxLib.get_fx(cid).has("dir_rows"):
			if not _cast_on_markers():   # 기본 무구 M7 시전은 draw_markers(상태 표 층)에서 그린다
				draw_sheet(ci, cid, hand_point(_cast_dir, 4.0), sf, 0, Color.WHITE, false, -1.0, _cast_dir.angle())   # M7: 16 방향 줄 1배
		else:
			draw_sheet(ci, cid, hand_point(fire_dir, 4.0), sf, dir4_of(fire_dir))
	if _m7.has("fx_turn"):
		_turn_marks()
	# 신장칼 귀환 참격
	if bool(params.get("catch", false)):
		var ct: float = float(now - _catch_tick) / K.TICK_HZ
		if ct >= 0.0 and ct < 0.4:
			var cr: float = s("catch_r", 1.5) * K.UNIT_PX * area_mult()
			if _m7.has("fx_catch"):
				# M7: 판정 원 = deal_circle(player_pos(), catch_r × area_mult) — 발(피벗 = 캔버스 가운데)에 catch_r 사다리 칸, 1배
				if not draw_sheet(ci, fx_name("fx_catch"), render_origin(), ct, 0, Color.WHITE, false, cr):
					draw_ring(ci, render_origin(), cr, col_hi())
			elif not draw_sheet(ci, fx_name("fx_cast"), render_origin() + Vector2(0, -12), ct):
				draw_ring(ci, render_origin(), cr, col_hi())
	# 노잣돈 연쇄선(종이돈 줄)
	if now - _chain_tick < 12 and not _chain_fx:
		var a: Vector2 = K.rndv(_chain_a + Vector2(0, -10))
		var b: Vector2 = K.rndv(_chain_b + Vector2(0, -10))
		var steps: int = maxi(1, int(a.distance_to(b) / 4.0))
		for k in steps + 1:
			var q: Vector2 = K.rndv(a.lerp(b, float(k) / float(steps)))
			ci.draw_rect(Rect2(q, Vector2(2, 1)), K.COL_HANJI if k % 2 == 0 else K.COL_HWANG)
	# 칠성 거울
	if bool(params.get("mirrors", false)):
		var nm: int = maxi(1, int(s("mirrors", 4)))
		for k2 in nm:
			var mp: Vector2 = _mirror_pos(k2, nm) + Vector2(0, -14)
			# M7 칠성 거울(fx_prop): 일곱 별 징이 거울마다 어긋나게 켜지도록 위상 0.29초씩(14f @12fps 루프 1.17초)
			var mid: StringName = fx_name("fx_prop") if _m7.has("fx_prop") else &"vfx_myeongdu_mirror"
			var mph: float = 0.29 if _m7.has("fx_prop") else 0.1
			if not draw_sheet(ci, mid, mp, Game.anim_time() + float(k2) * mph):
				ci.draw_rect(Rect2(K.rndv(mp) - Vector2(3, 3), Vector2(7, 7)), K.COL_HWANG)
	# 근접 적중: 발사 틱 1f 스미어(3px, 무구 팔레트) + 접촉점 칼 2틱 (신칼 계열)
	if stem != "sinkal":
		return
	var e: int = now - _near_tick
	if e >= 0 and e < CONTACT_TICKS:
		var dv: Vector2 = _near_to - _near_from
		if e < SMEAR_TICKS:
			var n: int = maxi(1, int(maxf(absf(dv.x), absf(dv.y))))
			for k3 in n + 1:
				var q2: Vector2 = K.rndv(_near_from + dv * (float(k3) / float(n)))
				ci.draw_rect(Rect2(q2 - Vector2(1, 1), Vector2(3, 3)), K.COL_JEOK)
			for k4 in n + 1:
				var q3: Vector2 = K.rndv(_near_from + dv * (float(k4) / float(n)))
				ci.draw_rect(Rect2(q3, Vector2(1, 1)), K.COL_JEOK_HI)
		if not _m7.is_empty():
			# M7 접촉점 칼: 판정 반경 사다리 칸 · 진행 방향 줄 첫 프레임(칼날 = 진행 방향), 1배
			var hr: float = maxf(s("hitbox", 0.3), s("width", 0.0) * 0.5) * K.UNIT_PX * sqrt(area_mult())
			var mfx: Dictionary = VfxLib.get_fx(VfxLib.variant(_m7["fx"], hr))
			if not bool(mfx.get("placeholder", true)) and dv.length_squared() > 0.01:
				var mr: Array = VfxLib.regions_for(mfx, dv.angle())
				if not mr.is_empty():
					var r0: Rect2 = mr[0]
					ci.draw_texture_rect_region(mfx["texture"], Rect2(K.rndv(_near_to) - K.rndv(mfx["pivot"]), r0.size), r0)
			return
		var sfx: Dictionary = VfxLib.get_fx(&"vfx_sinkal_proj")
		var sr: Array = sfx.get("regions", [])
		if sr.size() == 8 and not bool(sfx.get("placeholder", true)):
			var k8: int = int(roundf(atan2(dv.y, dv.x) / (PI / 4.0))) & 7
			var rr: Rect2 = sr[k8]
			ci.draw_texture_rect_region(sfx["texture"], Rect2(_near_to - K.rndv(sfx["pivot"]), rr.size), rr)


## M7 시트 첫 프레임(선딜이 시트 길이를 넘을 때 마지막 프레임을 붙잡아 둔다): 16 방향 줄, 1배.
func draw_sheet_frame_m7(ci: CanvasItem, fid: StringName, pos: Vector2, ang: float) -> bool:
	var fx: Dictionary = VfxLib.get_fx(fid)
	if bool(fx.get("placeholder", true)):
		return false
	var rows: Array = VfxLib.regions_for(fx, ang)
	if rows.is_empty():
		return false
	var r: Rect2 = rows[rows.size() - 1]
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	ci.draw_texture_rect_region(fx["texture"], Rect2(K.rndv(pos) - K.rndv(fx["pivot"]), r.size), r)
	return true


## 신칼 되돌아섬(렌더 전용, 풀 배열 읽기): 나가던 칼이 F_RETURNING 으로 바뀐 첫 프레임에 그 자리(그린 칼 자리 = 지면 − 들림)에서
## fx_turn 을 나가던 방향 줄 · 판정 반경 사다리로 한 번. 사거리 끝 = 판정이 닿는 가장 먼 곳을 보여 준다.
func _turn_marks() -> void:
	var pp: ProjectilePool = pool()
	if pp == null or _turn_v.is_empty():
		return
	var lift: Vector2 = Vector2(0, -pp._lift_player)
	for i: int in _my_idx(pp):
		if pp.ptag[i] != TAG_MAIN or (pp.flags[i] & ProjectilePool.F_RETURN) == 0:
			continue
		var b: float = pp.born[i]
		if (pp.flags[i] & ProjectilePool.F_RETURNING) == 0:
			_turn_v[i] = Vector2(pp.vx[i], pp.vy[i])
			_turn_born[i] = b
		elif _turn_done[i] != b:
			_turn_done[i] = b
			var v0: Vector2 = _turn_v[i] if _turn_born[i] == b else Vector2(pp.vx[i], pp.vy[i])
			var gv: VfxPlayer = Game.vfx as VfxPlayer
			if gv != null and v0.length_squared() > 1.0:
				if kind != KIND_WEAPON:
					_play_evo(_m7["fx_turn"], Vector2(pp.px[i], pp.py[i]) + lift, v0.angle(), pp.rad[i])
				else:
					gv.play(_m7["fx_turn"], Vector2(pp.px[i], pp.py[i]) + lift, 0.0, 1.0, {"value": pp.rad[i], "angle": v0.angle()})
