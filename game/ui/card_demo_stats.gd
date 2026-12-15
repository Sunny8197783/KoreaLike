extends RefCounted
## 점지 카드 '보기 그림' — 아이템(패시브)·신령의 힘·보너스 카드(재설계 M7). 무구 움직임은 ui/card_demo.gd.
## 스탯 하나가 '무엇이 좋아지는지'를 한 장면으로: 범위면 고리가 커지고, 이동 속도면 무당이 빨리 달린다.
## d = card_demo.gd 인스턴스(ci·P·t·a·o 와 foe·sheet·ring 등을 빌린다). 그림 이름은 data/ui_card_demos.json stats·powers·fillers.


## 그렸으면 true(모르는 이름이면 false → card_demo 가 쉬운 맞힘을 그린다).
static func draw_move(d: RefCounted, move: String) -> bool:
	var ci: CanvasItem = d.ci
	var P: Vector2 = d.P
	var t: float = d.t
	var a: float = d.a
	match move:
		"power":
			d.foe(P + Vector2(44, -4), 0.62, 0)
			if t > 0.4 and t < 0.62:
				_slash(d, P + Vector2(8, -10), P + Vector2(44, -8), (t - 0.4) / 0.22, false)
			_burst(d, P + Vector2(44, -8), t - 0.62, 9.0, UiKit.JEOK_HI)
			up_arrow(d, P + Vector2(0, -22))
		"count":
			for k in 2:
				var tg: Vector2 = P + Vector2(56, -16.0 + 16.0 * float(k))
				var hit: float = 0.75
				d.foe(tg + Vector2(0, 4), hit, 0)
				if t > 0.35 and t < hit:
					d.sheet("vfx_sinkal_proj", t, (P + Vector2(4, -8)).lerp(tg, (t - 0.35) / (hit - 0.35)))
			_label(d, P + Vector2(-4, -30), "×2", UiKit.HWANG_HI)
		"guard":
			d.foe(P + Vector2(40, -2), 0.65, 0, Vector2(18, 0))
			if t > 0.55 and t < 1.0:
				var k2: float = (t - 0.55) / 0.45
				ci.draw_arc(P + Vector2(0, -6), 11.0, -1.0, 1.0, 12, Color(UiKit.HWANG_HI, a * (1.0 - k2)), 3.0)
			up_arrow(d, P + Vector2(-12, -22))
		"regen":
			_hp_bar(d, P + Vector2(-12, 4), 24.0, clampf(0.35 + t * 0.3, 0.0, 1.0))
			for k3 in 3:
				var ph: float = fmod(t * 1.4 + float(k3) * 0.33, 1.0)
				_plus(d, P + Vector2(-8.0 + 8.0 * float(k3), -10.0 - 14.0 * ph), Color(UiKit.CHEONGNOK, a * (1.0 - ph)))
		"maxhp":
			var w: float = 16.0 if t < 0.8 else 28.0
			_hp_bar(d, P + Vector2(-8, 4), w, 1.0)
			if t > 0.8 and t < 1.0:
				ci.draw_rect(Rect2(P + Vector2(-9, 3), Vector2(w + 2.0, 5)), Color(UiKit.HANJI_UI, a * (1.0 - (t - 0.8) * 5.0)), false, 1.0)
			up_arrow(d, P + Vector2(26, -2))
		"speed":
			d.P = Vector2(d.o.x + 18.0 + minf(t, 1.9) * 60.0, P.y)
			for k4 in 3:
				var y: float = -4.0 - 4.0 * float(k4)
				ci.draw_line(d.P + Vector2(-8, y), d.P + Vector2(-20.0 - 4.0 * float(k4), y), Color(UiKit.HANJI_3, 0.8 * a), 1.0)
			d.foe(Vector2(d.o.x + 128.0, P.y - 8.0), -1.0)
		"area":
			d.ring(0.25, 0.5, 14.0, false)
			d.ring(1.0, 0.5, 30.0, false)
			d.foe(P + Vector2(26, -4), 1.15, 0)
			d.foe(P + Vector2(-24, -8), 1.15, 0)
			up_arrow(d, P + Vector2(44, -24))
		"fast_shot":
			var hit2: float = 0.55
			d.foe(P + Vector2(100, -6), hit2, 0)
			if t > 0.4 and t < hit2:
				var p: Vector2 = (P + Vector2(4, -8)).lerp(P + Vector2(100, -10), (t - 0.4) / (hit2 - 0.4))
				ci.draw_line(p + Vector2(-26, 0), p, Color(UiKit.JEOK_HI, 0.7 * a), 2.0)
				d.sheet("vfx_sinkal_proj", t, p)
		"linger":
			d.pool(P + Vector2(44, -2), 0.2, Vector2(20, 6))
			var left: float = clampf(1.0 - (t - 0.5) / 4.0, 0.0, 1.0)
			if t > 0.5:
				ci.draw_rect(Rect2(P + Vector2(30, 6), Vector2(28.0 * left, 2)), Color(UiKit.HWANG_HI, a))
			d.foe(P + Vector2(70, -4), 1.5, 0)
			up_arrow(d, P + Vector2(62, -20))
		"rapid":
			for k5 in 4:
				var t0: float = 0.3 + 0.18 * float(k5)
				if t > t0 and t < t0 + 0.12:
					_slash(d, P + Vector2(10, -14), P + Vector2(26, -2), (t - t0) / 0.12, false)
			d.foe(P + Vector2(30, -4), 0.9, 0)
			_label(d, P + Vector2(-4, -30), "빨리", UiKit.HWANG_HI)
		"magnet":
			var rr: float = 12.0 + 40.0 * clampf((t - 0.3) / 0.4, 0.0, 1.0)
			ci.draw_arc(P + Vector2(0, -5), rr, 0.0, TAU, 32, Color(UiKit.CHEONGNOK, 0.5 * a), 1.0)
			for k6 in 4:
				var from: Vector2 = P + Vector2(30.0 + 14.0 * float(k6), -14.0 + 8.0 * float(k6 % 2))
				var start: float = 0.45 + 0.08 * float(k6)
				if t < start:
					UiKit.px_diamond(ci, from, 1.5, Color(UiKit.CHEONGNOK, a))
				else:
					d.orb_fly(from, t - start, 0.5)
		"free_more":
			var fp: Vector2 = d.foe(P + Vector2(44, -4), 0.55, 1)
			for k7 in 2:
				d.orb_fly(fp + Vector2(6.0 * float(k7), -2), t - 0.85 - 0.1 * float(k7), 0.5)
			_label(d, P + Vector2(56, -30), "+구슬", UiKit.CHEONGNOK)
		"coins":
			var cp: Vector2 = d.foe(P + Vector2(46, -4), 0.55, 0)
			for k8 in 2:
				var e: float = t - 0.75 - 0.12 * float(k8)
				if e > 0.0 and e < 0.55:
					d.sheet("vfx_yeopjeon_spin", t, (cp + Vector2(4.0 * float(k8), -6)).lerp(P + Vector2(0, -8), UiKit.ease_out_cubic(e / 0.55)) + Vector2(0, -8.0 * sin(PI * e / 0.55)))
		"crit":
			d.foe(P + Vector2(44, -4), 0.62, 0)
			if t > 0.45 and t < 0.62:
				_slash(d, P + Vector2(8, -10), P + Vector2(44, -8), (t - 0.45) / 0.17, false)
			_burst(d, P + Vector2(44, -8), t - 0.62, 12.0, UiKit.HWANG_HI)
			if t > 0.62 and t < 1.4:
				_label(d, P + Vector2(44, -30 - (t - 0.62) * 6.0), "치명!", UiKit.HWANG_HI)
		"crowd":
			for k9 in 5:
				d.foe(P + Vector2(30.0 + 16.0 * float(k9), -16.0 + 10.0 * float(k9 % 3)), 0.6 + 0.12 * float(k9), 0)
			_label(d, P + Vector2(-6, -30), "더 많이", UiKit.JEOK_HI)
		"souls":
			d._followers = 2 + int(clampf((t - 0.5) / 0.4, 0.0, 2.0))
			if t > 0.5 and t < 1.4:
				_label(d, P + Vector2(-28, -30), "+넋 동무", UiKit.BAEK)
			d.foe(P + Vector2(60, -6), -1.0)
		"claw":
			var hit3: float = 0.6
			d.foe(P + Vector2(40, -4), hit3, 0)
			if t > 0.45 and t < 0.8:
				var kc: float = clampf((t - 0.45) / 0.15, 0.0, 1.0)
				for s in 3:
					var off: Vector2 = Vector2(4.0 * float(s) - 4.0, 0)
					_slash(d, P + Vector2(32, -16) + off, P + Vector2(46, 0) + off, kc, false)
		"dash":
			var dk: float = clampf((t - 0.3) / 0.35, 0.0, 1.0)
			d.P = Vector2(d.o.x + 20.0 + 90.0 * UiKit.ease_out_cubic(dk), P.y)
			if dk > 0.0 and dk < 1.0:
				for g in 3:
					d.tex_at("player", d.P - Vector2(10.0 * float(g + 1), 0), Color(1, 1, 1, 0.3))
			d.foe(Vector2(d.o.x + 60.0, P.y - 4.0), 0.45, 0, Vector2(0, -6))
			d.foe(Vector2(d.o.x + 84.0, P.y - 8.0), 0.53, 0, Vector2(0, -6))
		"splash":
			var sp: Vector2 = d.foe(P + Vector2(44, -4), 0.55, 0)
			d.foe(P + Vector2(62, -12), 0.75, 0)
			d.foe(P + Vector2(60, 2), 0.78, 0)
			d.ring(0.55, 0.4, 22.0, true, sp + Vector2(0, -4))
		"stars":
			for k10 in 2:
				var tg2: Vector2 = P + Vector2(36.0 + 34.0 * float(k10), -4)
				var hit4: float = 0.7 + 0.35 * float(k10)
				d.foe(tg2, hit4, 0)
				if t > hit4 - 0.3 and t < hit4:
					var q: Vector2 = tg2 + Vector2(-10, -40).lerp(Vector2(0, -6), (t - (hit4 - 0.3)) / 0.3)
					ci.draw_line(q + Vector2(-6, -14), q, Color(UiKit.HWANG, 0.6 * a), 1.0)
					UiKit.px_diamond(ci, q, 3.0, Color(UiKit.HWANG_HI, a))
		"revive":
			var hp: float = 0.6 - t if t < 0.6 else (0.0 if t < 1.0 else 0.5)
			_hp_bar(d, P + Vector2(-12, 4), 24.0, clampf(hp, 0.0, 1.0))
			if t > 0.9 and t < 1.5:
				var k11: float = (t - 0.9) / 0.6
				ci.draw_arc(P + Vector2(0, -5), 6.0 + 16.0 * k11, 0.0, TAU, 24, Color(UiKit.HWANG_HI, a * (1.0 - k11)), 2.0)
				_label(d, P + Vector2(22, -26), "다시!", UiKit.HWANG_HI)
		"spirit":
			var fill: float = clampf(t / 1.0, 0.0, 1.0)
			ci.draw_arc(P + Vector2(0, -5), 13.0, PI * 0.5, PI * 0.5 + TAU * fill, 24, Color(UiKit.HWANG_HI, a), 2.0)
			if fill >= 1.0:
				for k12 in 8:
					var dd: Vector2 = Vector2.from_angle(TAU * float(k12) / 8.0 + t)
					ci.draw_line(P + Vector2(0, -5) + dd * 16.0, P + Vector2(0, -5) + dd * 20.0, Color(UiKit.HWANG_HI, a), 1.0)
		_:
			return false
	return true


## 위로 오르는 금 화살표(무엇인가 좋아진다).
static func up_arrow(d: RefCounted, c: Vector2) -> void:
	var ci: CanvasItem = d.ci
	var a: float = d.a
	var bob: float = roundf(sin(float(d.t) * 8.0))
	var p: Vector2 = c + Vector2(0, bob)
	ci.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -5), p + Vector2(5, 0), p + Vector2(-5, 0)]), Color(UiKit.HWANG_HI, a))
	ci.draw_rect(Rect2(p + Vector2(-1.5, 0), Vector2(3, 5)), Color(UiKit.HWANG_HI, a))


static func _slash(d: RefCounted, p0: Vector2, p1: Vector2, k: float, w: bool) -> void:
	if k <= 0.0 or k >= 1.0:
		return
	var ci: CanvasItem = d.ci
	var tip: Vector2 = p0.lerp(p1, k)
	ci.draw_line(p0.lerp(p1, maxf(0.0, k - 0.5)), tip, Color(UiKit.HANJI_UI if w else UiKit.JEOK_HI, d.a), 2.0)


## 맞은 자리의 별 모양 터짐(e = 맞은 뒤 시각).
static func _burst(d: RefCounted, c: Vector2, e: float, r: float, col: Color) -> void:
	if e < 0.0 or e > 0.25:
		return
	var k: float = e / 0.25
	for i in 8:
		var dir: Vector2 = Vector2.from_angle(TAU * float(i) / 8.0)
		var ln: float = r * (1.0 if i % 2 == 0 else 0.55)
		d.ci.draw_line(c + dir * ln * k * 0.4, c + dir * ln * (0.4 + 0.6 * k), Color(col, d.a * (1.0 - k)), 2.0)


static func _hp_bar(d: RefCounted, p: Vector2, w: float, k: float) -> void:
	var ci: CanvasItem = d.ci
	ci.draw_rect(Rect2(p - Vector2(1, 1), Vector2(w + 2.0, 5)), Color(UiKit.OUTLINE, d.a))
	ci.draw_rect(Rect2(p, Vector2(w, 3)), Color(UiKit.MEOK_4, d.a))
	ci.draw_rect(Rect2(p, Vector2(roundf(w * k), 3)), Color(UiKit.JEOK_HI, d.a))


static func _plus(d: RefCounted, c: Vector2, col: Color) -> void:
	d.ci.draw_rect(Rect2(c.round() + Vector2(-2, 0), Vector2(5, 1)), col)
	d.ci.draw_rect(Rect2(c.round() + Vector2(0, -2), Vector2(1, 5)), col)


static func _label(d: RefCounted, c: Vector2, s: String, col: Color) -> void:
	var f: Font = UiKit.tiny()
	var sw: float = f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.SZ_TINY).x
	var p: Vector2 = Vector2(roundf(c.x - sw * 0.5), roundf(c.y))
	d.ci.draw_string_outline(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.SZ_TINY, 2, Color(UiKit.OUTLINE, d.a))
	d.ci.draw_string(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.SZ_TINY, Color(col, d.a))
