extends RefCounted
## 내 VFX 예산(재설계 M5 반복 2 V, docs/redesign/04 §1 위계 · §6). 소유: vfx. (class_name 없음 — preload 로 쓴다)
## 9:30 캡처: 무당이 제 파편·획·잔상·고리·불길에 묻히고 그 밑으로 자홍 길이 지나갔다. 세 가지로 덜어 낸다.
##  ① load(짐) 0..1 = 화면 적 수 + 무구 단계 + 보스. 짐이 커질수록 잔조각·잔상·여운 같은 '두 번째 소리'가 옅고 적어진다(sec·cap()).
##     첫 소리(베는 획·터지는 몸·큰 물결)는 그대로 — 작은 것 여러 개 대신 큰 것 하나.
##  ② 무당 둘레 1.6u 안 · 살아 있는 위협 위에서 내 VFX 를 옅게(shaders/my_fx*.gdshader, 재질 2개를 모든 내 VFX 노드가 같이 쓴다).
##  ③ 흑룡 처치 연출(WeaponManager.fire_hold) 동안 무구 그림·영가 행렬·길베를 거둔다(주인공은 용).
##  ④ M7: 무당 곁 상태 표(오방기 버프·작두 무적 날·호작도 세화)는 WeaponManager 'Markers' 층(mat_mark)에 — ② 무당 둘레 흐림은 끄고
##     위협 위 흐림만 남긴다(위협이 먼저). 표는 작고 몸 상자를 덮지 않게 원형이 그린다(무당 z6 아래 층 z4).
## 렌더 전용: 시뮬 상태를 읽기만 하고 난수를 쓰지 않는다. 수치 = data/feedback_matrix.json fx_budget.

const HZ = preload("res://enemies/enemy_hazards.gd")
const TH_MAX: int = 16
const P_PL: StringName = &"pl"
const P_NEAR: StringName = &"near_f"
const P_THN: StringName = &"th_n"
const P_THP: StringName = &"th_p"
const P_THQ: StringName = &"th_q"

## 짐 0..1(부드럽게 따라간다). 무구·처치 연출이 읽는다.
static var load_k: float = 0.0
## 두 번째 소리(여운·잔상·메아리·궤도 반짝) 알파 배율 = lerp(1, sec_min, load).
static var sec: float = 1.0
## 큰 쓸기가 지나가는 동안 1 → 낱개 처치 조각을 줄인다(MassFx 가 올린다).
static var hush: float = 0.0

var mat: ShaderMaterial = null
var mat_add: ShaderMaterial = null
## 상태 표 층(WeaponManager 'Markers') 재질: 같은 셰이더, near_f.z = 1(무당 둘레 흐림 끔) — 위협 위 흐림(th_*)은 그대로.
var mat_mark: ShaderMaterial = null
## M7 무구 타격 원샷(VfxPlayer opts near_shot) 재질: 같은 셰이더, 무당 둘레 흐림을 몸 상자 둘레로만(projectile_pool M7 몸통 층과 같은
## fx_budget.shot_near_* 10~22px · 0.35). 최종 감사: 붙어 오는 무리에 꽂힌 각궁·지전·신칼 꽂힘이 무당 곁 16% 흐림에 묻혀 '쐈다'가 안 읽혔다.
var mat_shot: ShaderMaterial = null

var _p: PackedVector4Array = PackedVector4Array()
var _q: PackedVector4Array = PackedVector4Array()
var _n: int = 0
var _n_sent: int = -1
var _en0: float = 25.0
var _en1: float = 130.0
var _w_en: float = 0.65
var _w_tier: float = 0.35
var _w_boss: float = 0.35
var _sec_min: float = 0.4
var _gil_min: float = 0.5
var _yg_min: float = 0.6
var _near: Vector4 = Vector4(20.0, 52.0, 0.16, 1.2)
var _tier_k: float = 0.0
var _tier_t: float = 0.0
var _hold: float = 1.0
var _wm: Node2D = null
var _pool: Node2D = null
var _gil: CanvasItem = null
var _yg: CanvasItem = null
var _hz: Node = null


func _init() -> void:
	_p.resize(TH_MAX)
	_q.resize(TH_MAX)
	_en0 = _num("enemies0", _en0)
	_en1 = maxf(_en0 + 1.0, _num("enemies1", _en1))
	_w_en = _num("w_enemies", _w_en)
	_w_tier = _num("w_tier", _w_tier)
	_w_boss = _num("w_boss", _w_boss)
	_sec_min = _num("second_min", _sec_min)
	_gil_min = _num("gilbe_min", _gil_min)
	_yg_min = _num("yeongga_min", _yg_min)
	_near = Vector4(_num("near_r0_px", _near.x), _num("near_r1_px", _near.y), _num("near_a", _near.z), _num("near_tall", _near.w))
	mat = _make("res://shaders/my_fx.gdshader")
	mat_add = _make("res://shaders/my_fx_add.gdshader")
	mat_mark = _make("res://shaders/my_fx.gdshader")
	mat_mark.set_shader_parameter(P_NEAR, Vector4(_near.x, _near.y, 1.0, _near.w))
	mat_shot = _make("res://shaders/my_fx.gdshader")
	mat_shot.set_shader_parameter(P_NEAR, Vector4(_num("shot_near_r0_px", 10.0), _num("shot_near_r1_px", 22.0), _num("shot_near_a", 0.35), _near.w))
	load_k = 0.0
	sec = 1.0
	hush = 0.0


static func _num(path: String, def: float) -> float:
	return Data.num("feedback_matrix", "fx_budget." + path, def)


func _make(path: String) -> ShaderMaterial:
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = load(path) as Shader
	m.set_shader_parameter(P_NEAR, _near)
	m.set_shader_parameter(&"th_a", _num("threat_a", 0.35))
	m.set_shader_parameter(P_THN, 0)
	return m


## 동시 개수 상한: 짐 0 이면 hi, 1 이면 lo.
static func cap(hi: float, lo: float) -> int:
	return int(roundf(lerpf(hi, lo, load_k)))


## 무구 층·내 탄·처치 연출 노드에 거름 재질을 단다(한 판에 한 번 — 노드는 다른 패키지 소유라 여기서 밖에서 단다).
func attach(vfx: VfxPlayer, kfx: CanvasItem, mfx: CanvasItem, procs: CanvasItem) -> void:
	_wm = Game.weapons as Node2D
	_pool = Game.projectiles as Node2D
	if _wm != null:
		_wm.material = mat
		for c: Node in _wm.get_children():
			if c is CanvasItem and c.name != &"PowerFx":
				(c as CanvasItem).material = mat_add if c.name == &"WeaponAdd" else (mat_mark if c.name == &"Markers" else mat)
	if _pool != null:
		_pool.material = mat
		var g: CanvasItem = _pool.get_node_or_null(^"PlayerShotGlow") as CanvasItem
		if g != null:
			g.material = mat_add
	vfx.set_fade_materials(mat, mat_add)
	vfx.set_shot_material(mat_shot)
	kfx.material = mat
	mfx.material = mat
	if procs != null:
		procs.material = mat
	if Game.run_root != null:
		_gil = Game.run_root.get("gilbe") as CanvasItem
		_yg = Game.run_root.get("yeongga") as CanvasItem
	_hz = (Game.enemies as EnemyManager).hazards if Game.enemies is EnemyManager else null


## 매 프레임(hit_feedback._process). crowd = 화면 일반 잡귀 수(atmosphere.crowd_n, 0.25초마다 갱신).
func step(dt: float, crowd: int, boss: bool) -> void:
	_tier_t -= dt
	if _tier_t <= 0.0:
		_tier_t = 0.5
		_tier_k = 0.0
		var wm: WeaponManager = _wm as WeaponManager
		if wm != null:
			for w: WeaponBase in wm.slots:
				_tier_k += float(w.vis_tier())
			_tier_k = clampf((_tier_k - 3.0) / 11.0, 0.0, 1.0)
	var want: float = clampf((float(crowd) - _en0) / (_en1 - _en0), 0.0, 1.0) * _w_en + _tier_k * _w_tier + (_w_boss if boss else 0.0)
	load_k = move_toward(load_k, clampf(want, 0.0, 1.0), dt * 0.8)
	hush = move_toward(hush, 0.0, dt * 2.0)
	sec = lerpf(1.0, _sec_min, load_k) * (1.0 - 0.6 * hush)
	_send_player()
	_send_threats()
	_sync_hold(dt)


func _send_player() -> void:
	var p: Player = Game.player as Player
	if p == null:
		return
	var c: Vector2 = p.render_pos + Vector2(0.0, -18.0)
	mat.set_shader_parameter(P_PL, c)
	mat_add.set_shader_parameter(P_PL, c)
	mat_mark.set_shader_parameter(P_PL, c)
	mat_shot.set_shader_parameter(P_PL, c)


## 화면에 걸린 위협 모양(최대 TH_MAX)을 재질에 보낸다. 위협 층이 그리는 것과 같은 배열을 읽기만 한다.
func _send_threats() -> void:
	_n = 0
	if _hz != null:
		var vp: Viewport = _wm.get_viewport() if _wm != null else null
		if vp != null:
			_collect((vp.get_canvas_transform().affine_inverse() * vp.get_visible_rect()).grow(8.0))
	if _n == 0 and _n_sent == 0:
		return
	_n_sent = _n
	_send_to(mat)
	_send_to(mat_add)
	_send_to(mat_mark)
	_send_to(mat_shot)


func _send_to(m: ShaderMaterial) -> void:
	m.set_shader_parameter(P_THN, _n)
	if _n > 0:
		m.set_shader_parameter(P_THP, _p)
		m.set_shader_parameter(P_THQ, _q)


func _put(view: Rect2, c: Vector2, d: Vector2, ext: float, kind: float, a: float, b: float) -> void:
	if _n >= TH_MAX or not view.grow(ext).has_point(c):
		return
	_p[_n] = Vector4(c.x, c.y, d.x, d.y)
	_q[_n] = Vector4(kind, a, b, 0.0)
	_n += 1


func _collect(view: Rect2) -> void:
	var hz: HZ = _hz as HZ
	if hz == null:
		return
	for i in hz._tg_n:
		if hz.tg_alive[i] == 0 or hz.tg_ally[i] != 0 or hz.tg_cancel_t[i] > 0.0:
			continue
		var c: Vector2 = Vector2(hz.tg_x[i], hz.tg_y[i])
		var d: Vector2 = Vector2(hz.tg_dx[i], hz.tg_dy[i])
		var a: float = hz.tg_a[i]
		match hz.tg_shape[i]:
			HZ.Shape.LINE:
				_put(view, c, d, a, 1.0, a, hz.tg_b[i] * 0.5 + 2.0)
			HZ.Shape.CONE:
				_put(view, c, d, a, 2.0, a, cos(minf(hz.tg_b[i], PI)))
			HZ.Shape.BAND:
				_put(view, c, d, a + hz.tg_b[i], 3.0, a, hz.tg_b[i] * 0.5 + 1.0)
			HZ.Shape.RAYS:
				_put(view, c, d, 34.0, 0.0, 34.0, 0.0)
			_:
				_put(view, c, d, a, 0.0, a + 2.0, 0.0)
	if hz.su_count > 0:
		for s in HZ.SU_CAP:
			if hz.su_alive[s] == 1:
				_put(view, Vector2(hz.su_x[s], hz.su_y[s]), Vector2(hz.su_dx[s], hz.su_dy[s]), hz.su_a[s], 2.0, hz.su_a[s], cos(minf(hz.su_b[s], PI)))
	for k in hz._z_n:
		if hz.z_alive[k] == 0 or not HZ._is_threat_zone(hz.z_kind[k]):
			continue
		if hz.z_kind[k] == HZ.ZKind.WAVE:
			_put(view, Vector2(hz.z_x[k], hz.z_y[k]), Vector2.RIGHT, hz.z_r[k], 3.0, hz.z_r[k], hz.z_w[k] * 0.5 + 2.0)
		else:
			_put(view, Vector2(hz.z_x[k], hz.z_y[k]), Vector2.RIGHT, hz.z_r[k], 0.0, hz.z_r[k] + 1.0, 0.0)


## 흑룡 처치 연출 동안(fire_hold) 무구 그림·행렬·길베를 0.4초에 거두고, 끝나면 0.6초에 되돌린다. 짐이 크면 행렬·길베도 옅게.
func _sync_hold(dt: float) -> void:
	var held: bool = _wm != null and bool(_wm.get("fire_hold"))
	_hold = move_toward(_hold, 0.0 if held else 1.0, dt * (2.5 if held else 1.6))
	_set_a(_wm, _hold)
	_set_a(_pool, _hold)
	_set_a(_gil, _hold * lerpf(1.0, _gil_min, load_k))
	_set_a(_yg, _hold * lerpf(1.0, _yg_min, load_k))


static func _set_a(c: CanvasItem, a: float) -> void:
	if c == null or not is_instance_valid(c):
		return
	var q: float = roundf(a * 32.0) / 32.0
	if c.modulate.a != q:
		c.modulate.a = q
