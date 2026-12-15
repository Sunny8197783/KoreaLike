extends PlayerBot
## --lessons 자동 시험 봇(director 가 붙인다). 소유: L. 시각·자리는 시뮬 값만 읽는다(결정론).
##   kind  pair(기본) = 보통 봇 + 흰 길 해 보기에서는 원을 돈다
##         naive = 처음 하는 사람처럼: 떠돌며 피하고 구슬·상자를 줍는다. 해 보기에서는 2초 뒤부터 서툴게(조금 큰 원) 돈다
##         lost  = naive 인데 흰 길 해 보기를 끝내 못 한다(실패 길 시험)

var director: Node = null
var kind: String = "pair"


func input(p: Node2D) -> Vector2:
	var pos: Vector2 = p.global_position
	if director != null and StringName(director.get(&"practice")) == &"ring":
		var c: Vector2 = director.get(&"ring_c")
		if kind == "lost":
			return Vector2.ZERO
		if kind == "naive" and float(director.get(&"_do_t")) < 2.0:
			return Vector2.ZERO
		return _orbit(pos, c, 2.7 if kind == "naive" else 2.2)
	if kind == "pair":
		return super.input(p)
	return _newcomer(pos)


func _newcomer(pos: Vector2) -> Vector2:
	var t: float = Game.time_sec()
	var dr: DragonBoss = DragonBoss.active()
	if dr != null and dr.phase() <= 3:
		return _dragon_input(pos, dr)
	if t < 1.5:
		return Vector2.ZERO
	var want: Vector2 = Vector2.from_angle(floorf(t / 3.0) * 2.399963)
	var box: Vector2 = _nearest_box(pos, 14.0 * K.UNIT_PX)
	var orb: Vector2 = _nearest_orb(pos, 5.0 * K.UNIT_PX)
	if box != Vector2.INF:
		want = (box - pos).normalized()
	elif orb != Vector2.INF:
		want = (orb - pos).normalized()
	var em: EnemyManager = Game.enemies as EnemyManager
	if em == null:
		return want
	var n: int = em.query_circle(pos, 2.2 * K.UNIT_PX, _q)
	var away: Vector2 = Vector2.ZERO
	for k in n:
		var d: Vector2 = pos - em.pos_of(_q[k])
		away += d.normalized() / maxf(d.length() / K.UNIT_PX, 0.3)
	if away.length_squared() > 0.0:
		want = (want * 0.6 + away.normalized() * minf(away.length(), 1.5)).normalized()
	return want
