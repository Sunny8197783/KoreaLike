class_name HudTimeline
extends RefCounted
## 상단 진행 바 '용이 내려오기까지'(재설계 M3 J · 03 §2 · 기둥 4 '시간이 느껴지고 예고된다'). 소유: ui. hud.gd 가 만들고 그린다.
##  · 0:00 → boss_time_sec 바(지난 부분 한지 · 남은 부분 먹) + 1분 눈금 + 지금 자리 표시
##  · 사건 아이콘(코드로 그린 픽셀 그림): 상자·떼몰이·강한 귀신·포위·강철이·부적·구슬 모으기·불씨·신령의 시험(신장대) · 끝에 용 머리
##    지난 표지는 흐리게, 다음 표지는 pulse_sec(5초) 전부터 맥박. 겹치는 표지(6px 안)는 중요한 것 하나만.
##  · next_*: '다음 · 강한 귀신 0:24' 한 줄에 쓸 다음 표지(시각·이름·위협 여부)
## 데이터: waves_stage1.hud_marks[] {t|time_sec, kind, label|label_ko}. 없으면 elites·events·midboss·pickups_timed·boss 시각으로 만든다.
## 그리기는 할당 없음(표지 목록은 열 때 한 번). HUD 는 draw_static(값이 바뀔 때만)·draw_anim(맥박 틱마다)으로 나눠 부른다(재설계 M3 H). 색: 한지·먹·금 + 위협(자홍)은 용·임박한 위험 표지에만(04 §2 'HUD 자홍은 보스·위험 경고에만').

const K_CHEST: int = 0
const K_SWARM: int = 1
const K_ELITE: int = 2
const K_RING: int = 3
const K_MIDBOSS: int = 4
const K_TALISMAN: int = 5
const K_VACUUM: int = 6
const K_DRAGON: int = 7
const K_FIRE: int = 8
const K_OMEN: int = 9
const K_TRIAL: int = 10        # 신령의 시험(재설계 M6): 시각은 stage_trial.time_sec 를 따른다
## 겹칠 때 남길 순위(높을수록 먼저)
const PRIO: Array[int] = [3, 2, 4, 2, 6, 3, 3, 9, 2, 1, 5]
## 위협 종류(임박하면 자홍)
const THREAT_KIND: Array[int] = [0, 1, 1, 1, 1, 0, 0, 1, 1, 0, 0]
## 종류 이름(UiCopy.MARK_LABEL 키)
const KIND_NAME: Array[String] = ["chest", "swarm", "elite", "ring", "midboss", "talisman", "vacuum", "dragon", "fire", "omen", "trial"]

## 이번 판 흑룡 싸움 요약(재설계 M4 반복 2 C — 결과 화면 진행 막대·요약 줄용, 메모리에만 두고 세이브에 쓰지 않는다).
## hud.gd 가 판 시작에 비우고 싸움 중에 채운다: {start: 싸움 시작 게임 초, end: 처치·끝 게임 초, killed: bool, hp: 마지막 체력 비율 0..1}.
## result.gd 가 읽는다. 시뮬은 읽지 않는다(렌더·UI 전용).
static var fight: Dictionary = {}

var boss_time: float = 600.0
var _t: PackedFloat32Array = PackedFloat32Array()
var _k: PackedInt32Array = PackedInt32Array()
var _lbl: PackedStringArray = PackedStringArray()
var _show: PackedByteArray = PackedByteArray()     # 그릴 표지(겹침 정리 뒤) — 바 폭이 바뀔 때만 다시 계산
var _show_w: float = -1.0
var hold_i: int = -1                               # 이 표지를 '다음'으로 붙들어 둔다(시험이 강한 귀신을 기다리는 동안, hud.gd)
var skip_i: int = -1                               # 이 표지는 '다음'으로 고르지 않는다(이미 치른 시험, hud.gd)
var _end_dragon: bool = true                       # 끝(boss_time)에 용 머리 — 표지 목록의 dragon 은 바 끝에 따로 그린다


## 표지 읽기(열 때 한 번). bt = 보스 시각(초). quiet = 자동 시험 로그 줄을 찍지 않는다(결과 화면).
func load_marks(bt: float, quiet: bool = false) -> void:
	boss_time = maxf(bt, 1.0)
	_t.clear()
	_k.clear()
	_lbl.clear()
	hold_i = -1
	skip_i = -1
	var raw: Variant = Data.get_value("waves_stage1", "hud_marks", null)
	if raw is Array and not (raw as Array).is_empty():
		for e: Variant in raw:
			if not (e is Dictionary):
				continue
			var d: Dictionary = e
			var tt: float = _num(d, ["t", "time_sec", "time", "at"], -1.0)
			if tt < 0.0:
				continue
			var kd: int = kind_of(_str(d, ["kind", "type", "icon", "id"], ""))
			if kd == K_TRIAL:
				# 시험 시각의 정본은 stage_trial 이다(표지의 time_sec 은 대체값). 꺼진 판이면 표지도 없다 — 옛 시련(trials_enabled)이 켜진 판도 그렇다(TrialDirector.st_enabled 와 같은 규칙).
				if not TrialDirector.stage_flag("stage_trial.enabled", false) or TrialDirector.stage_flag("trials_enabled", true):
					continue
				tt = Data.num("waves_stage1", "stage_trial.time_sec", tt)
			_add(tt, kd, _str(d, ["label", "label_ko", "name_ko", "title_ko"], ""))
	else:
		_fallback()
	var has_dragon: bool = false
	for i in _k.size():
		if _k[i] == K_DRAGON:
			has_dragon = true
	if not has_dragon:
		_add(boss_time, K_DRAGON, "")
	_sort()
	_show_w = -1.0
	if Game.autotest and not quiet:
		var parts: PackedStringArray = PackedStringArray()
		for i in _t.size():
			parts.append("%s@%d" % [label_of(i), int(_t[i])])
		print("[ui] hud_marks n=%d src=%s %s" % [_t.size(), "data" if (raw is Array and not (raw as Array).is_empty()) else "fallback", " ".join(parts)])


## hud_marks 가 없을 때: 정예·이벤트·중간보스·시간 픽업·보스 시각으로 만든다(첫 판 길잡이 시범 이벤트는 뺀다).
func _fallback() -> void:
	var el: Variant = Data.get_value("waves_stage1", "elites", [])
	if el is Array:
		for e: Variant in el:
			if not (e is Dictionary):
				continue
			var d: Dictionary = e
			var tt: float = _num(d, ["time_sec", "t"], -1.0)
			if tt < 0.0 or tt >= boss_time:
				continue
			var id: String = String(d.get("id", ""))
			var chest: bool = bool(d.get("chest", false)) or id.contains("glow") or id.contains("chest") or String(d.get("role", "")) == "chest"
			_add(tt, K_CHEST if chest else K_ELITE, "")
	var ev: Variant = Data.get_value("waves_stage1", "events", [])
	if ev is Array:
		for e: Variant in ev:
			if not (e is Dictionary):
				continue
			var d: Dictionary = e
			var tt: float = _num(d, ["time_sec", "t"], -1.0)
			if tt < 0.0 or tt >= boss_time:
				continue
			var id: String = String(d.get("id", d.get("type", "")))
			if id.contains("pullil") or id.contains("sangcharim"):
				continue
			var kd: int = kind_of(id)
			if kd == K_OMEN:
				continue
			_add(tt, kd, "")
	var mt: float = Data.num("waves_stage1", "midboss.time_sec", -1.0)
	if mt > 0.0 and mt < boss_time:
		var pool: Variant = Data.get_value("waves_stage1", "midboss.pool", [])
		var nm: String = ""
		if pool is Array and (pool as Array).size() == 1:
			nm = UiKit.enemy_name(String((pool as Array)[0]))
		var sp: String = String(Data.get_value("waves_stage1", "midboss.species", Data.get_value("waves_stage1", "midboss.id", "")))
		if sp != "":
			nm = UiKit.enemy_name(sp)
		_add(mt, K_MIDBOSS, nm)
	var pk: Variant = Data.get_value("waves_stage1", "pickups_timed", [])
	if pk is Array:
		for e: Variant in pk:
			if not (e is Dictionary):
				continue
			var d: Dictionary = e
			var tt: float = _num(d, ["t", "time_sec"], -1.0)
			if tt < 0.0 or tt >= boss_time:
				continue
			_add(tt, kind_of(_str(d, ["kind", "id", "type"], "talisman")), "")


## 종류 이름 → K_*. 모르는 이름은 K_OMEN(작은 마름모).
static func kind_of(s: String) -> int:
	var k: String = s.to_lower()
	if k.contains("trial"):
		return K_TRIAL
	if k.contains("chest") or k.contains("box") or k.contains("glow"):
		return K_CHEST
	if k.contains("midboss") or k.contains("mboss") or k.contains("gangcheori"):
		return K_MIDBOSS
	if k.contains("dragon") or k.contains("heukryong") or k == "boss":
		return K_DRAGON
	if k.contains("swarm") or k.contains("march") or k.contains("ttemolli") or k.contains("changgwi"):
		return K_SWARM
	if k.contains("ring") or k.contains("ewossagi") or k.contains("encircle") or k.contains("siege"):
		return K_RING
	if k.contains("elite"):
		return K_ELITE
	if k.contains("talisman") or k.contains("bujeok"):
		return K_TALISMAN
	if k.contains("vacuum") or k.contains("chohon") or k.contains("magnet"):
		return K_VACUUM
	if k.contains("fire") or k.contains("ember"):
		return K_FIRE
	return K_OMEN


func _add(tt: float, kd: int, lbl: String) -> void:
	_t.append(tt)
	_k.append(kd)
	_lbl.append(lbl)


func _sort() -> void:
	# 삽입 정렬(표지 수십 개, 열 때 한 번)
	for i in range(1, _t.size()):
		var j: int = i
		while j > 0 and _t[j - 1] > _t[j]:
			var tt: float = _t[j]
			_t[j] = _t[j - 1]
			_t[j - 1] = tt
			var kk: int = _k[j]
			_k[j] = _k[j - 1]
			_k[j - 1] = kk
			var ll: String = _lbl[j]
			_lbl[j] = _lbl[j - 1]
			_lbl[j - 1] = ll
			j -= 1


static func _num(d: Dictionary, keys: Array, def: float) -> float:
	for k: Variant in keys:
		if d.has(k):
			var v: Variant = d[k]
			if v is float or v is int:
				return float(v)
	return def


static func _str(d: Dictionary, keys: Array, def: String) -> String:
	for k: Variant in keys:
		if d.has(k) and String(d[k]) != "":
			return String(d[k])
	return def


func size() -> int:
	return _t.size()


func time_at(i: int) -> float:
	return _t[i]


func kind_at(i: int) -> int:
	return _k[i]


func is_threat(i: int) -> bool:
	return THREAT_KIND[_k[i]] != 0


## 표지 이름(데이터 label → 쉬운 말 기본값).
func label_of(i: int) -> String:
	if _lbl[i] != "":
		return _lbl[i]
	return String(UiCopy.MARK_LABEL.get(KIND_NAME[_k[i]], "사건"))


## t 뒤 첫 표지 번호(없으면 -1). 같은 시각 여럿이면 순위가 높은 것.
func next_index(t: float) -> int:
	if hold_i >= 0 and hold_i < _t.size():
		return hold_i
	var best: int = -1
	for i in _t.size():
		if _t[i] <= t or i == skip_i:
			continue
		if best < 0:
			best = i
			continue
		if _t[i] > _t[best] + 0.01:
			break
		if PRIO[_k[i]] > PRIO[_k[best]]:
			best = i
	return best


## 겹침 정리: 바 위 x 가 6px 안이면 순위가 높은 표지 하나만(같은 순위면 먼저 오는 것).
func _layout(w: float) -> void:
	_show_w = w
	_show.resize(_t.size())
	var last_x: float = -100.0
	var last_i: int = -1
	for i in _t.size():
		_show[i] = 0
		if _k[i] == K_DRAGON and _t[i] >= boss_time - 0.5:
			continue      # 끝의 용 머리는 바 끝에 따로
		var x: float = w * clampf(_t[i] / boss_time, 0.0, 1.0)
		if last_i >= 0 and x - last_x < 6.0:
			if PRIO[_k[i]] > PRIO[_k[last_i]]:
				_show[last_i] = 0
				_show[i] = 1
				last_i = i
				last_x = x
			continue
		_show[i] = 1
		last_i = i
		last_x = x


# ─── 그리기 ─────────────────────────────────────────────────────────────

## 진행 바 + 표지 + 끝 용 머리(한 번에). r = 바 사각형(정수), t = 게임 시각, now = 실시간(맥박), pulse_sec = 다음 표지 맥박 시작,
## dragon_hot = 용 머리 맥박(전조·9:00 이후).
func draw(ci: CanvasItem, r: Rect2, t: float, now: float, pulse_sec: float, dragon_hot: bool) -> void:
	var nx: int = next_index(t)
	var hot: bool = nx >= 0 and _t[nx] - t <= pulse_sec
	draw_static(ci, r, t, nx, hot)
	draw_anim(ci, r, t, now, pulse_sec, dragon_hot, nx, hot)


## 움직이지 않는 부분(재설계 M3 H — HUD 가 값이 바뀔 때만 다시 그린다): 바 · 1분 눈금 · 표지(맥박 중인 다음 표지는 빼고).
## nx = 다음 표지 번호(next_index), hot = 그 표지가 맥박 중인가.
func draw_static(ci: CanvasItem, r: Rect2, t: float, nx: int, hot: bool) -> void:
	if not is_equal_approx(_show_w, r.size.x):
		_layout(r.size.x)
	var x0: float = r.position.x
	var y: float = r.position.y
	var w: float = r.size.x
	var h: float = r.size.y
	var k: float = clampf(t / boss_time, 0.0, 1.0)
	# 바: 먹 테 + 남은 부분 먹 + 지난 부분 한지(위 1px 밝게)
	ci.draw_rect(r.grow(1.0), Color(UiKit.MEOK, 0.92))
	ci.draw_rect(r, UiKit.MEOK_3)
	var fw: float = roundf(w * k)
	if fw > 0.0:
		ci.draw_rect(Rect2(x0, y, fw, h), UiKit.HANJI_3)
		ci.draw_rect(Rect2(x0, y, fw, 1.0), UiKit.HANJI_2)
	# 1분 눈금(먹 1px, 지난 쪽은 한지 어둠) — 몇 분째인지 눈금으로도 읽힌다
	var mins: int = int(boss_time / 60.0)
	for m in range(1, mins + 1):
		var mx: float = roundf(x0 + w * (float(m) * 60.0) / boss_time)
		if mx >= x0 + w - 1.0:
			break
		ci.draw_rect(Rect2(mx, y + h - 2.0, 1.0, 2.0), UiKit.HANJI_5 if mx < x0 + fw else UiKit.MEOK_5)
	# 표지(지난 것 흐리게). 맥박 중인 다음 표지는 draw_anim 이 그린다.
	var cy: float = roundf(y + h * 0.5)
	for i in _t.size():
		if _show[i] == 0 or (hot and i == nx):
			continue
		var mx2: float = roundf(x0 + w * clampf(_t[i] / boss_time, 0.0, 1.0))
		draw_icon(ci, _k[i], Vector2(mx2, cy), 0.62 if _t[i] <= t else 0.0, false)


## 움직이는 부분: 맥박 중인 다음 표지(테 + 위아래 1px) · 지금 자리(한지 세로 줄) · 끝 용 머리(전조 뒤 맥박).
func draw_anim(ci: CanvasItem, r: Rect2, t: float, now: float, _pulse_sec: float, dragon_hot: bool, nx: int, hot: bool) -> void:
	if not is_equal_approx(_show_w, r.size.x):
		_layout(r.size.x)
	var x0: float = r.position.x
	var y: float = r.position.y
	var w: float = r.size.x
	var h: float = r.size.y
	var k: float = clampf(t / boss_time, 0.0, 1.0)
	var cy: float = roundf(y + h * 0.5)
	if hot and nx >= 0 and nx < _t.size() and _show[nx] != 0:
		var mx2: float = roundf(x0 + w * clampf(_t[nx] / boss_time, 0.0, 1.0))
		var ph: float = fposmod(now * 2.5, 1.0)
		var bob: float = -1.0 if ph < 0.5 else 0.0
		var fc: Color = K.THREAT if THREAT_KIND[_k[nx]] != 0 else UiKit.HWANG_HI
		fc.a = 0.55 + 0.45 * (1.0 - ph)
		ci.draw_rect(Rect2(mx2 - 7.0, cy - 7.0 + bob, 14.0, 14.0), fc, false, 1.0)
		draw_icon(ci, _k[nx], Vector2(mx2, cy + bob), 0.0, true)
	# 지금 자리: 한지 밝은 세로 1px(바 위아래 2px 넘침)
	var nxp: float = clampf(roundf(x0 + w * k), x0, x0 + w - 1.0)
	ci.draw_rect(Rect2(nxp - 1.0, y - 2.0, 3.0, h + 4.0), UiKit.MEOK)
	ci.draw_rect(Rect2(nxp, y - 2.0, 1.0, h + 4.0), UiKit.HANJI_UI)
	# 끝: 용 머리(전조 뒤 맥박)
	var dc: Vector2 = Vector2(roundf(x0 + w + 9.0), cy)
	if dragon_hot:
		var ph2: float = fposmod(now * 1.6, 1.0)
		var gc: Color = K.THREAT
		gc.a = 0.35 + 0.5 * (1.0 - ph2)
		var gr: float = 8.0 + roundf(ph2 * 3.0)
		ci.draw_rect(Rect2(dc.x - gr, dc.y - gr, gr * 2.0, gr * 2.0), gc, false, 1.0)
	draw_icon(ci, K_DRAGON, dc, 0.0, dragon_hot)


## 결과 화면(재설계 M4 반복 2 C): 바 r 위에 사건 표지만 그린다(바 채움·지금 자리·끝 용 머리는 결과 화면이 그린다).
## reached_t 까지 간 표지는 또렷이, 못 간 표지는 dim_k 로 흐리게(HUD 와 반대 — '어디까지 갔나'). 겹침 정리는 HUD 와 같다.
func draw_marks(ci: CanvasItem, r: Rect2, reached_t: float, dim_k: float) -> void:
	if not is_equal_approx(_show_w, r.size.x):
		_layout(r.size.x)
	var cy: float = roundf(r.position.y + r.size.y * 0.5)
	for i in _t.size():
		if _show[i] == 0:
			continue
		var mx: float = roundf(r.position.x + r.size.x * clampf(_t[i] / boss_time, 0.0, 1.0))
		draw_icon(ci, _k[i], Vector2(mx, cy), 0.0 if _t[i] <= reached_t else dim_k, false)


## 첫 kd 표지 번호(없으면 -1).
func first_of(kd: int) -> int:
	for i in _k.size():
		if _k[i] == kd:
			return i
	return -1


## 풀려 흰 용이 된 머리(결과 화면 승리 끝 표지): 같은 옆얼굴을 흰·금으로. 먹 외곽은 그대로(한지 위에서도 모양이 남게).
func draw_dragon_white(ci: CanvasItem, c: Vector2) -> void:
	_draw_dragon(ci, c.floor(), 0.0, false, true)


## 표지 그림(코드 픽셀, 가운데 c). dim 0..1 = 지난 표지 흐림, hot = 임박(밝게).
func draw_icon(ci: CanvasItem, kd: int, c: Vector2, dim: float, hot: bool) -> void:
	var o: Vector2 = c.floor()
	var ink: Color = _dim(UiKit.MEOK, dim)
	match kd:
		K_CHEST:
			_r(ci, o, -4, -3, 9, 7, ink)
			_r(ci, o, -3, -2, 7, 5, _dim(UiKit.HWANG, dim))
			_r(ci, o, -3, -2, 7, 1, _dim(UiKit.HWANG_HI, dim))
			_r(ci, o, -3, 0, 7, 1, _dim(UiKit.HWANG_DK, dim))
			_r(ci, o, 0, 0, 1, 2, _dim(UiKit.MEOK_2, dim))
			if hot:
				_r(ci, o, -1, -5, 3, 1, UiKit.HWANG_HI)      # 빛기둥 끝
				_r(ci, o, 0, -6, 1, 1, UiKit.HANJI_UI)
		K_TALISMAN:
			_r(ci, o, -3, -5, 7, 11, ink)
			_r(ci, o, -2, -4, 5, 9, _dim(UiKit.HWANG_HI, dim))
			_r(ci, o, 0, -3, 1, 6, _dim(UiKit.JEOK, dim))
			_r(ci, o, -1, -2, 3, 1, _dim(UiKit.JEOK, dim))
			_r(ci, o, -1, 1, 3, 1, _dim(UiKit.JEOK, dim))
		K_VACUUM:
			UiKit.px_dot(ci, c, 4.6, ink)
			UiKit.px_dot(ci, c, 3.6, _dim(UiKit.HWANG, dim))
			UiKit.px_dot(ci, c, 2.2, _dim(UiKit.MEOK_2, dim))
			_r(ci, o, 0, 0, 1, 1, _dim(UiKit.HWANG_HI, dim))
		K_SWARM:
			# 떼: 작은 귀신 셋 + 앞 갈매기(진행)
			var body: Color = _dim(UiKit.HANJI_2, dim)
			_r(ci, o, -5, -3, 11, 7, ink)
			_r(ci, o, -4, -2, 2, 2, body)
			_r(ci, o, -4, 1, 2, 2, body)
			_r(ci, o, -1, -1, 2, 2, body)
			var ch: Color = _dim(K.THREAT_HI if hot else UiKit.JEOK_HI, dim)
			_r(ci, o, 2, -2, 1, 1, ch)
			_r(ci, o, 3, -1, 1, 1, ch)
			_r(ci, o, 4, 0, 1, 1, ch)
			_r(ci, o, 3, 1, 1, 1, ch)
			_r(ci, o, 2, 2, 1, 1, ch)
		K_RING:
			UiKit.px_dot(ci, c, 4.8, ink)
			UiKit.px_dot(ci, c, 3.8, _dim(K.THREAT_HI if hot else UiKit.HANJI_2, dim))
			UiKit.px_dot(ci, c, 2.4, _dim(UiKit.MEOK_2, dim))
			_r(ci, o, -4, 0, 2, 1, ink)      # 틈 두 곳(뚫고 나갈 자리)
			_r(ci, o, 3, -1, 2, 1, ink)
			_r(ci, o, 0, 0, 1, 1, _dim(UiKit.HWANG_HI, dim))
		K_ELITE:
			# 강한 귀신: 뿔 둘 + 큰 머리 + 붉은 눈
			_r(ci, o, -4, -4, 9, 8, ink)
			_r(ci, o, -5, -6, 2, 4, ink)
			_r(ci, o, 4, -6, 2, 4, ink)
			_r(ci, o, -4, -5, 1, 2, _dim(UiKit.HANJI_3, dim))
			_r(ci, o, 4, -5, 1, 2, _dim(UiKit.HANJI_3, dim))
			_r(ci, o, -3, -3, 7, 6, _dim(UiKit.MEOK_5, dim))
			_r(ci, o, -3, -3, 7, 1, _dim(UiKit.HANJI_4, dim))
			var ey: Color = _dim(K.THREAT_HI if hot else UiKit.JEOK_HI, dim)
			_r(ci, o, -2, -1, 2, 1, ey)
			_r(ci, o, 1, -1, 2, 1, ey)
			_r(ci, o, -1, 1, 3, 1, ink)
		K_MIDBOSS:
			# 강철이(용의 전령): 금 갈기 + 먹 머리 + 금 눈
			_r(ci, o, -5, -4, 11, 10, ink)
			_r(ci, o, -4, -6, 3, 3, ink)
			_r(ci, o, -1, -7, 3, 4, ink)
			_r(ci, o, 3, -6, 3, 3, ink)
			var mn: Color = _dim(UiKit.HWANG_DK if not hot else UiKit.HWANG, dim)
			_r(ci, o, -3, -5, 1, 2, mn)
			_r(ci, o, 0, -6, 1, 3, mn)
			_r(ci, o, 4, -5, 1, 2, mn)
			_r(ci, o, -4, -3, 9, 8, _dim(UiKit.MEOK_4, dim))
			_r(ci, o, -4, -3, 9, 1, _dim(UiKit.MEOK_5, dim))
			var ey2: Color = _dim(UiKit.HWANG_HI, dim)
			_r(ci, o, -3, -1, 2, 1, ey2)
			_r(ci, o, 2, -1, 2, 1, ey2)
			_r(ci, o, -2, 2, 5, 1, _dim(UiKit.JEOK, dim))
		K_FIRE:
			_r(ci, o, -3, -4, 7, 9, ink)
			_r(ci, o, -2, -2, 5, 6, _dim(UiKit.JEOK_HI, dim))
			_r(ci, o, -1, -3, 3, 1, _dim(UiKit.JEOK_HI, dim))
			_r(ci, o, 0, -4, 1, 1, _dim(UiKit.HWANG, dim))
			_r(ci, o, -1, 0, 3, 3, _dim(UiKit.HWANG, dim))
			_r(ci, o, 0, 1, 1, 2, _dim(UiKit.HWANG_HI, dim))
		K_TRIAL:
			# 신장대: 나무 대 + 흰 종이술 + 오방색 천 — 신령이 내려오는 자리
			_r(ci, o, -4, -6, 9, 8, ink)
			_r(ci, o, -1, 1, 3, 6, ink)
			_r(ci, o, 0, -5, 1, 11, _dim(UiKit.HANJI_3, dim))
			_r(ci, o, -1, -5, 3, 1, _dim(UiKit.HWANG_HI, dim))
			_r(ci, o, -3, -4, 2, 5, _dim(UiKit.JEOK_HI if not hot else UiKit.HWANG_HI, dim))
			_r(ci, o, -1, -4, 1, 4, _dim(UiKit.HANJI_UI, dim))
			_r(ci, o, 1, -4, 1, 4, _dim(UiKit.HWANG_HI, dim))
			_r(ci, o, 2, -4, 2, 5, _dim(UiKit.CHEONGNOK, dim))
		K_DRAGON:
			_draw_dragon(ci, o, dim, hot)
		_:
			UiKit.px_diamond(ci, c, 3.0, ink)
			UiKit.px_diamond(ci, c, 2.0, _dim(UiKit.HANJI_3, dim))


## 용 머리(오른쪽을 보는 옆얼굴, 약 15×12): 사슴뿔(한지) · 먹 머리 · 자홍 갈기와 눈(보스 = 위협). hot 이면 눈·갈기가 밝다.
## white = 풀려 흰 용이 된 머리(결과 화면): 머리 흰빛 · 뿔·갈기 금 · 눈 먹(자홍 없음 — 더는 위협이 아니다).
func _draw_dragon(ci: CanvasItem, o: Vector2, dim: float, hot: bool, white: bool = false) -> void:
	var ink: Color = _dim(UiKit.MEOK, dim)
	var head: Color = _dim(UiKit.MEOK_3, dim)
	var head_hi: Color = _dim(UiKit.MEOK_5, dim)
	var horn: Color = _dim(UiKit.HANJI_2, dim)
	var mane: Color = _dim(K.THREAT if hot else K.THREAT_MID, dim)
	var eye: Color = _dim(K.THREAT_CORE if hot else K.THREAT, dim)
	if white:
		head = UiKit.HANJI_2
		head_hi = UiKit.BAEK
		horn = UiKit.HWANG_HI
		mane = UiKit.HWANG
		eye = UiKit.MEOK
	# 외곽(먹)
	_r(ci, o, -6, -3, 12, 7, ink)       # 머리·주둥이
	_r(ci, o, 5, -1, 3, 5, ink)         # 코끝
	_r(ci, o, -7, -1, 2, 6, ink)        # 뒷머리
	_r(ci, o, -5, -8, 2, 6, ink)        # 뿔 줄기
	_r(ci, o, -2, -9, 2, 7, ink)
	_r(ci, o, -7, -9, 4, 2, ink)        # 뿔 가지
	_r(ci, o, 0, -8, 3, 2, ink)
	# 뿔(한지)
	_r(ci, o, -4, -7, 1, 5, horn)
	_r(ci, o, -6, -8, 2, 1, horn)
	_r(ci, o, -1, -8, 1, 6, horn)
	_r(ci, o, 0, -7, 2, 1, horn)
	# 머리
	_r(ci, o, -5, -2, 10, 5, head)
	_r(ci, o, -5, -2, 10, 1, head_hi)
	_r(ci, o, 5, 0, 2, 3, head)
	_r(ci, o, -6, 0, 1, 4, head)
	# 입(먹 줄) + 이빨(한지 점)
	_r(ci, o, 0, 2, 7, 1, ink)
	_r(ci, o, 2, 3, 1, 1, horn)
	_r(ci, o, 5, 3, 1, 1, horn)
	# 갈기(자홍) · 눈
	_r(ci, o, -7, 0, 1, 3, mane)
	_r(ci, o, -8, 2, 1, 3, mane)
	_r(ci, o, -6, 4, 2, 1, mane)
	_r(ci, o, 0, -1, 2, 1, eye)


func _r(ci: CanvasItem, o: Vector2, x: int, y: int, w: int, h: int, col: Color) -> void:
	ci.draw_rect(Rect2(o.x + float(x), o.y + float(y), float(w), float(h)), col)


## 지난 표지 흐림: 먹 쪽으로 섞고 조금 투명하게.
static func _dim(c: Color, k: float) -> Color:
	if k <= 0.0:
		return c
	var d: Color = c.lerp(UiKit.MEOK_4, k)
	d.a = c.a * (1.0 - 0.35 * k)
	return d
