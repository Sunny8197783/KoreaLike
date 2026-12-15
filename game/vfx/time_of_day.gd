extends RefCounted
## (class_name 없음: 새 전역 클래스는 편집기 재색인 전에는 headless 실행에서 안 보인다 → 쓰는 쪽이
##  `const TOD := preload("res://vfx/time_of_day.gd")` 로 불러 static 필드·함수를 쓴다. preload 는 같은 스크립트 자원이라 static 값이 공유된다.)
## 시간대 색보정(스테이지 1 재설계 M1, docs/redesign/04 §3 · 03 §1). 소유: vfx(M1 패키지 A).
## 키 {t(런 시각 초 = Game.time_sec()), tint[r,g,b] 곱, sat, bright, ember 0..1} 를 시각으로 선형 보간한다.
## 선택 키(없으면 코드가 채운다):
##   ground[r,g,b]  — 이 시각에 '화면에 보일' 바닥 바탕색(후처리 뒤 최종색, 0..1). 바닥이 시간대 보정을 가장 세게 받는다.
##   sky[r,g,b]     — 화면 위쪽에서 내려오는 하늘빛 곱(노을 분홍·달빛 청). 가운데 아래로 갈수록 1.
##   scorch 0..1    — 불탄 땅(그을음 얼룩 + 잉걸불 점, 장식·무해). 없으면 ember 와 같다.
## 출처: data/waves_stage1.json → "tod_keys"(M3 에서 추가) 가 있으면 그것, 없으면 DEFAULT_KEYS(03 타임라인).
## 보스가 살아 있으면 boss_k(screen_fx 가 0→1 로 올림)만큼 BOSS_KEY 쪽으로 섞는다(시각과 무관하게 '보스 밤').
## 연출 전용(L3): 시각을 읽기만 하고 난수를 쓰지 않는다. 결과는 static 필드(할당 없음) — sample() 뒤에 읽는다.

const DUSK_GROUND: Color = Color(0.239, 0.227, 0.200)     # #3d3a33 (04 §2 땅(해 질 녘) #3c382f ±6, 채도 ≤ 0.18)
const NIGHT_GROUND: Color = Color(0.141, 0.149, 0.188)    # #242630 (04 §2 땅(밤) #23252f ±5)

## 코드 기본값: docs/redesign/03-stage1-timeline.md §1 (해 질 녘 0:00 → 노을 3:00 → 땅거미 5:30 → 밤 7:30 → 불타는 밤 9:00 → 보스 밤 10:00+).
## 같은 값을 두 번 두는 키(유지 구간)는 '그 사이 동안 그대로'라는 뜻이다.
const DEFAULT_KEYS: Array = [
	{"t": 0.0, "name": "dusk", "tint": [1.00, 0.98, 0.95], "sat": 0.95, "bright": 1.00, "ember": 0.0,
		"ground": [0.239, 0.227, 0.200], "sky": [1.04, 1.00, 0.96]},
	{"t": 100.0, "name": "dusk_hold", "tint": [1.00, 0.98, 0.95], "sat": 0.95, "bright": 1.00, "ember": 0.0,
		"ground": [0.239, 0.227, 0.200], "sky": [1.04, 1.00, 0.96]},
	{"t": 180.0, "name": "sunset", "tint": [1.07, 0.95, 0.91], "sat": 1.00, "bright": 0.97, "ember": 0.0,
		"ground": [0.255, 0.227, 0.204], "sky": [1.22, 1.00, 0.95]},
	{"t": 270.0, "name": "sunset_hold", "tint": [1.07, 0.95, 0.91], "sat": 1.00, "bright": 0.96, "ember": 0.0,
		"ground": [0.255, 0.227, 0.204], "sky": [1.20, 0.99, 0.95]},
	{"t": 330.0, "name": "dusk_blue", "tint": [0.90, 0.92, 1.04], "sat": 0.90, "bright": 0.88, "ember": 0.0,
		"ground": [0.196, 0.196, 0.220], "sky": [0.94, 0.98, 1.12]},
	{"t": 450.0, "name": "night", "tint": [0.82, 0.86, 1.04], "sat": 0.85, "bright": 0.80, "ember": 0.0,
		"ground": [0.141, 0.149, 0.188], "sky": [0.90, 0.96, 1.16]},
	{"t": 510.0, "name": "night_hold", "tint": [0.82, 0.86, 1.04], "sat": 0.85, "bright": 0.80, "ember": 0.0,
		"ground": [0.141, 0.149, 0.188], "sky": [0.90, 0.96, 1.16]},
	{"t": 540.0, "name": "burning_night", "tint": [0.96, 0.88, 0.86], "sat": 0.88, "bright": 0.76, "ember": 1.0,
		"ground": [0.157, 0.141, 0.129], "sky": [1.08, 0.94, 0.90], "scorch": 1.0},
	{"t": 590.0, "name": "burning_hold", "tint": [0.96, 0.88, 0.86], "sat": 0.88, "bright": 0.74, "ember": 1.0,
		"ground": [0.157, 0.141, 0.129], "sky": [1.08, 0.94, 0.90], "scorch": 1.0},
	{"t": 600.0, "name": "boss_night", "tint": [0.86, 0.82, 0.94], "sat": 0.85, "bright": 0.76, "ember": 0.45,
		"ground": [0.145, 0.133, 0.161], "sky": [1.02, 0.90, 1.06], "scorch": 0.8},
]
## 보스가 살아 있는 동안의 목표(시각과 무관). 10:00 키와 같다.
const BOSS_KEY: Dictionary = {"t": 0.0, "tint": [0.86, 0.82, 0.94], "sat": 0.85, "bright": 0.76, "ember": 0.45,
	"ground": [0.145, 0.133, 0.161], "sky": [1.02, 0.90, 1.06], "scorch": 0.8}
## 재설계 M4(흑룡, 05 §2·§5 — N 연출): 보스 밤 위에 차례로 섞는 하늘 셋. 값은 vfx/dragon_cinematics.gd 가 dr_* 로 넣는다.
##  먹구름(P2 하늘): 화면 위쪽 하늘빛을 먹-청으로 눌러 '먹구름', 번개는 dr_flash(위쪽부터 밝힘). HUD·위협 층은 후처리 뒤라 색이 그대로다.
##  불타는 용(P3): 잉걸 테 최대 + 붉은 주황 하늘(장식 불 #ff8a3a 계열 — 자홍 아님).
##  새벽(처치 뒤 승천): 따뜻한 분홍·금 하늘, 밝기 해 질 녘 수준, 잉걸 꺼짐.
const STORM_KEY: Dictionary = {"t": 0.0, "tint": [0.78, 0.84, 1.0], "sat": 0.66, "bright": 0.68, "ember": 0.1,
	"ground": [0.118, 0.125, 0.157], "sky": [0.46, 0.52, 0.70], "scorch": 0.6}
const FIRE_KEY: Dictionary = {"t": 0.0, "tint": [1.00, 0.86, 0.82], "sat": 0.90, "bright": 0.74, "ember": 1.0,
	"ground": [0.165, 0.137, 0.129], "sky": [1.22, 0.88, 0.80], "scorch": 1.0}
const DAWN_KEY: Dictionary = {"t": 0.0, "tint": [1.06, 0.98, 0.93], "sat": 0.96, "bright": 1.00, "ember": 0.0,
	"ground": [0.239, 0.220, 0.208], "sky": [1.26, 1.06, 0.94], "scorch": 0.35}

# ─── 결과(sample 뒤에 읽는다) ───
static var tint: Color = Color.WHITE
static var sat: float = 1.0
static var bright: float = 1.0
static var ember: float = 0.0
static var ground: Color = DUSK_GROUND
static var sky: Color = Color.WHITE
static var scorch: float = 0.0
## 보스 밤 섞기 0..1 (screen_fx 가 보스 생존 여부로 천천히 올리고 내린다)
static var boss_k: float = 0.0
## 흑룡 하늘(M4, dragon_cinematics 가 매 프레임 넣는다 — 0 이면 아무 일 없음). 보스 밤 위에 먹구름 → 불 → 새벽 순으로 섞는다.
static var dr_storm: float = 0.0
static var dr_fire: float = 0.0
static var dr_dawn: float = 0.0
## 번개 번쩍 0..1(그 프레임 값, 계단 감쇠는 연출이 한다): 밝기 +, 하늘빛을 흰 청으로.
static var dr_flash: float = 0.0
## 신령의 무대(재설계 M6, vfx/arena_look.gd 가 넣는다): 무대가 열린 정도와 예고 동안 낮추는 밝기. 시각·보스와 무관하게 같은 신령은 같은 빛으로 보인다.
static var trial_k: float = 0.0
static var trial_omen: float = 0.0
## 디버그·캡처: ≥ 0 이면 이 시각으로 고정(명령줄 --tod=<초>)
static var force_t: float = -1.0

static var _keys: Array = []          # 정규화된 키(Dictionary: t, tint Color, sat, bright, ember, ground Color, sky Color, scorch)
static var _boss: Dictionary = {}
static var _storm: Dictionary = {}
static var _fire: Dictionary = {}
static var _dawn: Dictionary = {}
static var _src_ref: Variant = null    # 키를 만든 원본 배열(Data) — 데이터가 다시 읽히면(다른 배열) 다시 만든다
static var _last_t: float = -1.0e9
static var _last_boss: float = -1.0
static var _last_dr: Vector4 = Vector4(-1.0, -1.0, -1.0, -1.0)
static var _trial: Dictionary = {}     # 지금 무대의 빛(trial_key 로 만든 것)
static var _last_trial: Vector2 = Vector2(-1.0, -1.0)
static var _args_read: bool = false


## t(초) 의 보정값을 계산해 static 필드에 넣는다. 같은 t·boss_k 면 다시 계산하지 않는다.
static func sample(t: float) -> void:
	_ensure_keys()
	if force_t >= 0.0:
		t = force_t
	var dr: Vector4 = Vector4(dr_storm, dr_fire, dr_dawn, dr_flash)
	var tr: Vector2 = Vector2(trial_k, trial_omen)
	if t == _last_t and boss_k == _last_boss and dr == _last_dr and tr == _last_trial:
		return
	_last_t = t
	_last_trial = tr
	_last_boss = boss_k
	_last_dr = dr
	var n: int = _keys.size()
	var a: Dictionary = _keys[0]
	var b: Dictionary = a
	var u: float = 0.0
	if t >= float((_keys[n - 1] as Dictionary)["t"]):
		a = _keys[n - 1]
		b = a
	elif t > float(a["t"]):
		for i in range(1, n):
			var k: Dictionary = _keys[i]
			if t < float(k["t"]):
				a = _keys[i - 1]
				b = k
				var span: float = maxf(0.001, float(b["t"]) - float(a["t"]))
				u = clampf((t - float(a["t"])) / span, 0.0, 1.0)
				u = u * u * (3.0 - 2.0 * u)            # 부드럽게 들고 나기(키 경계에서 꺾이지 않게)
				break
	tint = (a["tint"] as Color).lerp(b["tint"], u)
	sat = lerpf(float(a["sat"]), float(b["sat"]), u)
	bright = lerpf(float(a["bright"]), float(b["bright"]), u)
	ember = lerpf(float(a["ember"]), float(b["ember"]), u)
	ground = (a["ground"] as Color).lerp(b["ground"], u)
	sky = (a["sky"] as Color).lerp(b["sky"], u)
	scorch = lerpf(float(a["scorch"]), float(b["scorch"]), u)
	if boss_k > 0.0:
		var q: Dictionary = _boss
		tint = tint.lerp(q["tint"], boss_k)
		sat = lerpf(sat, float(q["sat"]), boss_k)
		bright = lerpf(bright, float(q["bright"]), boss_k)
		ember = lerpf(ember, float(q["ember"]), boss_k)
		ground = ground.lerp(q["ground"], boss_k)
		sky = sky.lerp(q["sky"], boss_k)
		scorch = lerpf(scorch, float(q["scorch"]), boss_k)
	if trial_k > 0.0 and not _trial.is_empty():
		# 무대의 빛. 바닥색(ground)은 섞지 않는다 — 무대 안 바닥은 셰이더가 제 색으로 그리고, 밖은 그 시각의 바닥이 어두워진다.
		var tk: float = clampf(trial_k, 0.0, 1.0)
		tint = tint.lerp(_trial["tint"], tk)
		sat = lerpf(sat, float(_trial["sat"]), tk)
		bright = lerpf(bright, float(_trial["bright"]), tk)
		ember = lerpf(ember, 0.0, tk)
		sky = sky.lerp(_trial["sky"], tk)
	if trial_omen > 0.0:
		bright *= 1.0 - trial_omen            # 신령이 오기 전 세상이 조금 어두워진다(바닥도 같이)
		ground = ground.darkened(trial_omen)
	if dr_storm > 0.0:
		_mix(_storm, clampf(dr_storm, 0.0, 1.0))
	if dr_fire > 0.0:
		_mix(_fire, clampf(dr_fire, 0.0, 1.0))
	if dr_dawn > 0.0:
		_mix(_dawn, clampf(dr_dawn, 0.0, 1.0))
	if dr_flash > 0.0:
		# 번개: 화면 위쪽(하늘빛 띠)부터 희게 밝히고 전체 밝기를 조금 올린다(먹구름 속 번쩍).
		var f: float = clampf(dr_flash, 0.0, 1.0)
		sky = sky.lerp(Color(1.7, 1.75, 1.9), f)
		tint = tint.lerp(Color(0.92, 0.96, 1.08), f)
		bright = bright + 0.5 * f
		sat = lerpf(sat, 0.45, 0.6 * f)


## 흑룡 하늘 키 하나를 k 만큼 섞는다(sample 안에서만, 할당 없음).
static func _mix(q: Dictionary, k: float) -> void:
	tint = tint.lerp(q["tint"], k)
	sat = lerpf(sat, float(q["sat"]), k)
	bright = lerpf(bright, float(q["bright"]), k)
	ember = lerpf(ember, float(q["ember"]), k)
	ground = ground.lerp(q["ground"], k)
	sky = sky.lerp(q["sky"], k)
	scorch = lerpf(scorch, float(q["scorch"]), k)


## 흑룡 하늘을 모두 끈다(판 시작·용이 사라짐).
static func reset_dragon() -> void:
	dr_storm = 0.0
	dr_fire = 0.0
	dr_dawn = 0.0
	dr_flash = 0.0


## 무대의 빛 하나(data/deities.json arena.<신령>.sky {tint, sat, bright, sky}) → 섞을 값.
static func trial_key(d: Dictionary) -> Dictionary:
	return {"tint": _col(d.get("tint"), Color.WHITE), "sat": float(d.get("sat", 1.0)), "bright": float(d.get("bright", 0.96)), "sky": _col(d.get("sky"), Color.WHITE)}


static func set_trial(key: Dictionary) -> void:
	_trial = key
	_last_trial = Vector2(-1.0, -1.0)         # 정도가 같아도 다시 계산한다


## 무대의 빛을 끈다(판 시작·무대가 다 걷힘).
static func reset_trial() -> void:
	trial_k = 0.0
	trial_omen = 0.0


## 밤 정도 0..1 (해 질 녘 바닥 → 밤 바닥 사이 어디쯤인지; 소품 광원·불티 양 등에 쓴다)
static func night() -> float:
	var d0: float = DUSK_GROUND.get_luminance()
	var d1: float = NIGHT_GROUND.get_luminance()
	return clampf((d0 - ground.get_luminance()) / maxf(0.001, d0 - d1), 0.0, 1.0)


static func _ensure_keys() -> void:
	if not _args_read:
		_args_read = true
		for a: String in OS.get_cmdline_user_args():
			if a.begins_with("--tod="):
				force_t = float(a.substr(6))
	var src: Variant = Data.get_value("waves_stage1", "tod_keys", null)
	if not _keys.is_empty() and is_same(src, _src_ref):
		return
	_src_ref = src
	_keys.clear()
	var raw: Array = DEFAULT_KEYS
	if src is Array and not (src as Array).is_empty():
		raw = src
	for v: Variant in raw:
		if v is Dictionary:
			_keys.append(_norm(v))
	if _keys.is_empty():
		for v2: Variant in DEFAULT_KEYS:
			_keys.append(_norm(v2))
	_keys.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return float(x["t"]) < float(y["t"]))
	_boss = _norm(BOSS_KEY)
	_storm = _norm(STORM_KEY)
	_fire = _norm(FIRE_KEY)
	_dawn = _norm(DAWN_KEY)
	_last_t = -1.0e9


static func _col(v: Variant, def: Color) -> Color:
	if v is Array and (v as Array).size() >= 3:
		return Color(float(v[0]), float(v[1]), float(v[2]))
	if v is String and Color.html_is_valid(v):
		return Color.html(v)
	return def


static func _norm(d: Dictionary) -> Dictionary:
	var e: float = clampf(float(d.get("ember", 0.0)), 0.0, 1.0)
	var tn: Color = _col(d.get("tint"), Color.WHITE)
	var br: float = float(d.get("bright", 1.0))
	# ground 가 없으면: 해 질 녘 바닥에 이 키의 색·밝기를 그대로 실은 값(후처리와 같은 방향, 두 배로 세게)
	var gdef: Color = Color(DUSK_GROUND.r * tn.r * br * br, DUSK_GROUND.g * tn.g * br * br, DUSK_GROUND.b * tn.b * br * br)
	return {
		"t": float(d.get("t", d.get("time_sec", 0.0))),
		"tint": tn,
		"sat": float(d.get("sat", 1.0)),
		"bright": br,
		"ember": e,
		"ground": _col(d.get("ground"), gdef),
		"sky": _col(d.get("sky"), Color.WHITE),
		"scorch": clampf(float(d.get("scorch", e)), 0.0, 1.0),
	}
