shader_type canvas_item;
// 스테이지 1 바닥(M1 패키지 A, docs/redesign/04 §2·§3). 구동: run/ground.gd. 텍스처 없음 — 월드 픽셀 좌표에서 직접 만든다.
// 원칙: 화면에서 '가장 대비가 낮은 층'. 채도 ≤ 0.18, 지형 사이 명도 대비 ≤ 1.25:1, 낮은 주파수 얼룩만(잔무늬 금지).
//  1 바탕: base_col(시간대가 정한 바탕색, ground.gd 가 후처리 보정을 미리 나눠 넣는다) 둘레 ±6 안의 네 톤
//          — 다진 흙(밝음) / 바탕 / 마른 풀(살짝 올리브) / 움푹한 곳(어두움). 큰 얼룩(220px)·중간 얼룩(70px) 두 겹 값 노이즈.
//  2 굿판 마당: 원점 둘레 타원(yard_r)은 다진 흙 쪽으로 — 장소감. 경계는 4×4 Bayer 디더(부드러운 그라데이션 금지).
//  3 잔디 포기·자갈: 16px 칸마다 확률로 2~3px 짜리 아주 낮은 대비 점(바탕 대비 ≤ 1.15).
//  4 불탄 땅(scorch 0..1): 그을음 얼룩 + 드문 잉걸불 점(주황 #ff8a3a 계열, 어둡게, 4Hz 계단 깜빡임). 장식·무해.
//  5 신령의 무대(M6, docs/redesign/09 §3): theme_id 1..6 이면 arena_c 둘레 front px 안은 그 신령의 바닥, 밖은 계단으로 어두워진다.
//     둘레(arena_r)에는 금줄. 값은 vfx/arena_look.gd(static) → run/ground.gd 가 넣는다. 무대가 없으면(theme_id 0) 예전 그대로.
// 시뮬 상태와 무관(연출 전용).

uniform vec4 base_col : source_color = vec4(0.239, 0.227, 0.200, 1.0);   // #3d3a33
uniform float tone_step = 0.045;          // 톤 사이 명도 배율 간격(±4.5% → 가장 밝은/어두운 톤 비 ≈ 1.20)
uniform float olive = 0.03;               // 마른 풀 톤의 초록 기울기(채도 상한 안)
uniform vec2 yard_r = vec2(300.0, 210.0); // 굿판 마당 타원 반지름(px)
uniform float scorch = 0.0;
uniform vec4 soot_col : source_color = vec4(0.83, 0.80, 0.79, 1.0);      // 그을음 곱(명도 비 ≤ 1.25)
uniform vec4 ember_col : source_color = vec4(0.62, 0.30, 0.13, 1.0);     // 잉걸불(어두운 주황 — 배경 층이라 밝지 않게)
uniform float fx_time = 0.0;

// ── 신령의 무대 ──
uniform int theme_id = 0;                 // 0 없음 · 1 솔잎 · 2 물속 · 3 별밭 · 4 진영 · 5 꽃밭 · 6 멍석
uniform vec4 theme_col[8] : source_color; // 무늬 색(화면에 보일 색 — div 로 후처리 보정을 미리 나눈다)
uniform vec4 theme_out : source_color;    // 무대 밖 어둠
uniform vec4 theme_key : source_color;    // 번지는 테두리 빛
uniform vec4 rope_col[3] : source_color;  // 금줄 짚 · 어두운 꼬임 · 종이
uniform vec3 theme_div = vec3(1.0);
uniform vec2 arena_c = vec2(0.0);
uniform float arena_r = 288.0;
uniform float front = 0.0;                // 무대가 번진 반지름(px)
uniform float open_k = 0.0;               // 0..1 열린 정도(바깥 어둠)
uniform float edge_k = 0.0;               // 번지는 테두리 빛 0..1(진 시험이 걷힐 때는 0)
uniform float lit_k = 1.0;                // 무대 밝기(진 시험: 빛이 꺼진다)
uniform float rope_k = 0.0;               // 금줄이 둘러진 정도(북쪽에서 양쪽으로)
uniform vec2 near_p = vec2(0.0);          // 무당 자리(가까운 금줄이 또렷해진다)
uniform vec2 dipper[7];                   // 북두칠성 자리(월드 px)

varying vec2 wpos;

void vertex() {
	wpos = VERTEX;                          // Ground 는 World 원점·단위 변환 → 지역 좌표 = 월드 px
}

// 사인 없는 해시(큰 좌표에서도 웹 GPU 정밀도 안전)
float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float vnoise(vec2 x) {
	vec2 i = floor(x);
	vec2 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash12(i);
	float b = hash12(i + vec2(1.0, 0.0));
	float c = hash12(i + vec2(0.0, 1.0));
	float d = hash12(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float bayer2(vec2 a) {
	a = floor(a);
	return fract(dot(a, vec2(0.5, a.y * 0.75)));
}

float bayer4(vec2 a) {
	return bayer2(0.5 * a) * 0.25 + bayer2(a) + 0.03125;
}

// 계단 톤 고르기: v 0..1 → 어두움/바탕/밝음, 경계만 디더
vec3 tone3(float v, float th, vec3 dk, vec3 md, vec3 lt) {
	float k = floor(v * 3.0 + (th - 0.5) * 0.5);
	return k < 1.0 ? dk : (k < 2.0 ? md : lt);
}

// 산신: 솔잎이 덮인 숲 바닥(이끼·안개)
vec3 th_needles(vec2 p, vec2 q, float th, float t) {
	float n = vnoise(p / 58.0 + 3.7) * 0.6 + vnoise(p / 21.0 + 19.0) * 0.4;
	vec3 c = tone3(n * 1.3 - 0.15, th, theme_col[2].rgb, theme_col[0].rgb, theme_col[1].rgb);
	if (vnoise(p / 25.0 + 41.0) * 0.7 + vnoise(p / 9.0 + 13.0) * 0.3 + (th - 0.5) * 0.1 > 0.66) c = mix(c, theme_col[6].rgb, 0.75);
	for (int i = 0; i < 2; i++) {                     // 솔잎: 네 방향 5px 바늘, 두 겹
		vec2 pp = p + float(i) * vec2(4.0, 3.0);
		vec2 cl = floor(pp / 8.0);
		float h = hash12(cl + float(i) * 37.0);
		vec2 f = pp - cl * 8.0 - 3.0 - floor(vec2(hash12(cl + 5.3), hash12(cl + 9.1)) * 2.0);
		float o = floor(h * 40.0);
		float m = mod(o, 4.0);
		bool hit = m < 0.5 ? (f.y == 0.0 && abs(f.x) < 2.5) : (m < 1.5 ? (f.x == floor(f.y * 0.5) && abs(f.y) < 2.5)
			: (m < 2.5 ? (f.x == f.y && abs(f.x) < 2.5) : (f.x == -f.y && abs(f.x) < 2.5)));
		if (hit && h < 0.30 + 0.45 * n) c = hash12(cl + 71.0) > 0.72 ? theme_col[4].rgb : theme_col[3].rgb;
	}
	float far = length(q) / arena_r;                  // 안개: 가장자리로 갈수록 짙은 띠
	float ms = vnoise(p / vec2(88.0, 30.0) + vec2(t * 0.11, 2.0)) * 0.75 + vnoise(p / vec2(34.0, 13.0) + vec2(t * 0.19, 7.0)) * 0.25;
	float ml = floor(clamp((ms - 0.60 + (far - 0.55) * 0.38) * 9.0 + (th - 0.5) * 0.9, 0.0, 2.99));
	return mix(c, theme_col[5].rgb, ml * 0.24);
}

// 용왕: 바닷속 마당 — 박석, 물결 무늬 바탕돌, 일렁이는 물빛
vec3 th_water(vec2 p, vec2 q, float th, float t) {
	float row = floor(q.y / 30.0);
	float x = q.x + mod(row, 2.0) * 26.0;
	float cx = floor(x / 52.0);
	vec2 f = vec2(x - cx * 52.0, q.y - row * 30.0);
	float h = hash12(vec2(cx, row) + 11.0);
	vec3 c = h < 0.34 ? theme_col[0].rgb : (h < 0.72 ? theme_col[6].rgb : theme_col[1].rgb);
	c = mix(c, theme_col[0].rgb, 0.45);
	if (f.x < 1.0 || f.y < 1.0) c = theme_col[2].rgb;
	else if (f.y < 2.0) c = mix(c, theme_col[1].rgb, 0.7);
	float r = length(q);
	if (r < 92.0) {                                   // 가운데 큰 돌: 물결 비늘 무늬
		c = theme_col[0].rgb;
		float rr = floor(q.y / 9.0);
		for (int i = 2; i >= 0; i--) {
			float ro = rr + float(i);
			vec2 ce = vec2(0.0, ro * 9.0 + 4.0);
			ce.x = floor((q.x - mod(ro, 2.0) * 13.0) / 26.0 + 0.5) * 26.0 + mod(ro, 2.0) * 13.0;
			float d = floor(length(q - ce) + 0.5);
			if (d <= 13.0) {
				c = (d == 13.0 || d == 9.0 || d == 5.0) ? theme_col[6].rgb : theme_col[0].rgb;
				break;
			}
		}
		if (r > 88.0) c = theme_col[2].rgb;
	} else if (r < 95.0) c = mix(theme_col[7].rgb, theme_col[2].rgb, 0.45);
	float ts = floor(t * 8.0) / 8.0;                  // 물빛 그물(초당 8번 계단)
	float a = vnoise(p / vec2(27.0, 21.0) + vec2(ts * 0.42, ts * 0.17));
	float b = vnoise(p / vec2(25.0, 20.0) + vec2(-ts * 0.33, 9.0 + ts * 0.24));
	float d2 = abs(a - b);
	if (d2 < 0.028) c = (d2 < 0.012 && a > 0.62) ? mix(c, theme_col[4].rgb, 0.62) : mix(c, theme_col[3].rgb, 0.48);   // 물빛은 바닥 무늬 — 구슬·흰 길보다 어둡게
	else if (d2 < 0.07 && th < 0.5) c = mix(c, theme_col[3].rgb, 0.22);
	return c;
}

float seg_d(vec2 p, vec2 a, vec2 b) {
	vec2 ab = b - a;
	return length(p - a - ab * clamp(dot(p - a, ab) / max(1.0, dot(ab, ab)), 0.0, 1.0));
}

// 칠성: 밤하늘 별밭 — 별, 은하수, 옛 별 그림의 동그라미, 북두칠성 줄
vec3 th_stars(vec2 p, vec2 q, float th, float t) {
	float n = vnoise(p / 76.0 + 5.0) * 0.7 + vnoise(p / 26.0) * 0.3;
	vec3 c = tone3(n * 1.2 - 0.1, th, theme_col[2].rgb, theme_col[0].rgb, theme_col[1].rgb);
	float mw = abs(dot(q, vec2(0.50, 0.866)) + (vnoise(p / 46.0 + 8.0) - 0.5) * 70.0 - 24.0);   // 은하수
	float ml = floor(clamp((62.0 - mw) / 26.0 + (th - 0.5) * 0.9, 0.0, 2.99));
	if (ml > 1.5) c = mix(theme_col[5].rgb, theme_col[6].rgb, 0.35);
	else if (ml > 0.5) c = mix(c, theme_col[5].rgb, 0.65);
	float r = length(q);                              // 옛 별 그림의 동그라미
	float ring = min(abs(r - 96.0), abs(r - 208.0));
	if (ring < 0.6 && mod(floor(atan(q.y, q.x) * r / 5.0), 2.0) < 0.5) c = theme_col[6].rgb;
	vec2 cl = floor(p / 13.0);
	float h = hash12(cl + 23.0);
	vec2 f = p - cl * 13.0 - 2.0 - floor(vec2(hash12(cl + 1.7), hash12(cl + 4.9)) * 9.0);
	float dens = ml > 0.5 ? 0.62 : 0.34;
	if (h < dens) {
		float tw = hash12(cl + floor(t * 2.5 + h * 50.0));
		float md = abs(f.x) + abs(f.y);
		if (md < 0.5) c = tw > 0.25 ? theme_col[4].rgb : theme_col[3].rgb;
		else if (h < 0.055 && md < 1.5 && tw > 0.2) c = theme_col[3].rgb;
		else if (h < 0.022 && md < 2.5 && min(abs(f.x), abs(f.y)) < 0.5 && tw > 0.45) c = theme_col[6].rgb;
	}
	float dm = 1.0e6;
	float sm = 1.0e6;
	for (int i = 0; i < 7; i++) {
		vec2 sp = floor(dipper[i]);
		sm = min(sm, abs(p.x - sp.x) + abs(p.y - sp.y));
		if (i < 6) dm = min(dm, seg_d(p, sp, floor(dipper[i + 1])));
	}
	if (dm < 0.75) c = theme_col[3].rgb;
	else if (dm < 1.8) c = mix(c, theme_col[5].rgb, 0.8);
	if (sm < 4.5) c = sm < 2.5 ? theme_col[4].rgb : theme_col[3].rgb;
	return c;
}

// 장군: 다진 흙 진영 — 다섯 빛으로 그은 진 자리
vec3 th_camp(vec2 p, vec2 q, float th, float t) {
	float n = vnoise(p / 64.0 + 12.0) * 0.6 + vnoise(p / 19.0 + 2.0) * 0.4;
	vec3 c = tone3(n * 1.3 - 0.15, th, theme_col[2].rgb, theme_col[0].rgb, theme_col[1].rgb);
	vec2 cl = floor(p / 11.0);
	float h = hash12(cl + 61.0);
	vec2 f = p - cl * 11.0 - 2.0 - floor(vec2(hash12(cl + 2.3), hash12(cl + 6.1)) * 6.0);
	if (h < 0.30 && f.y == 0.0 && f.x >= 0.0 && f.x < 2.0 + floor(h * 12.0)) c = theme_col[2].rgb;      // 발자국·긁힌 자리
	else if (h > 0.86 && abs(f.x) + abs(f.y) < 1.5) c = f.y > 0.0 ? theme_col[2].rgb : mix(theme_col[1].rgb, theme_col[3].rgb, 0.4);
	float r = length(q);
	float worn = vnoise(p / 9.0 + 33.0) * 0.6 + th * 0.4;   // 밟혀서 닳은 물감
	bool ew = abs(q.x) >= abs(q.y);
	vec3 sc = ew ? (q.x > 0.0 ? theme_col[4].rgb : mix(theme_col[3].rgb, theme_col[0].rgb, 0.18)) : (q.y > 0.0 ? theme_col[5].rgb : theme_col[7].rgb);
	if (abs(abs(q.x) - abs(q.y)) < 5.0 && r > 40.0) sc = c;  // 네 빛 사이 틈
	if (r > 138.0 && r < 156.0) {
		if (r < 139.2 || r > 154.8) c = worn < 0.72 ? mix(c, theme_col[3].rgb, 0.6) : c;
		else if (worn < 0.66) c = sc;
	}
	if (r < 40.0) {
		if (r > 38.6) c = mix(c, theme_col[3].rgb, 0.6);
		else if (worn < 0.60) c = mix(c, theme_col[6].rgb, 0.72);
	}
	float ax = min(abs(q.x), abs(q.y));                // 가운데에서 네 쪽으로 뻗은 흰 줄
	if (ax < 1.0 && r > 48.0 && r < 130.0 && worn < 0.62) c = mix(c, theme_col[3].rgb, 0.55);
	if (ax < 1.0 && r > 164.0 && r < arena_r - 18.0 && worn < 0.62) c = mix(c, theme_col[3].rgb, 0.55);
	return c;
}

// 바리공주: 서천꽃밭 — 꽃 무더기 사이로 풀길. 가장자리로 갈수록 꽃이 빽빽하다
// 꽃 한 송이: 크기 sz(0 작은 꽃 · 1 다섯 잎 · 2 큰 꽃)와 가운데에서 떨어진 자리 f. 닿지 않으면 c 그대로.
vec3 bloom(vec3 c, vec2 f, float sz, vec3 fc) {
	float ax = abs(f.x);
	float ay = abs(f.y);
	float md = ax + ay;
	float mx = max(ax, ay);
	if (sz < 0.5) {                                    // 3px 꽃 + 줄기
		if (md < 0.5) return theme_col[4].rgb;
		if (md < 1.5) return fc;
		if (f.x == 0.0 && f.y > 0.0 && f.y < 4.0) return mix(theme_col[7].rgb, c, 0.3);
		return c;
	}
	float rr = sz < 1.5 ? 3.5 : 5.5;                   // 꽃잎 넷 + 사이 홈
	bool petal = sz < 1.5 ? (md < 4.5 && mx < 3.5 && !(ax == ay && ax > 1.5)) : (md < 7.5 && mx < 5.5 && !(abs(ax - ay) < 0.5 && ax > 2.5));
	if (mx < (sz < 1.5 ? 0.5 : 1.5) && md < 2.5) return theme_col[4].rgb;
	if (petal) return (f.y > 1.0 || (ax < 1.5 && ay < 1.5) || mx > rr - 1.0 && f.y > 0.0) ? mix(fc, theme_col[2].rgb, 0.36) : fc;
	if (md < rr + 4.0 && f.y > rr - 2.0 && ax < rr - 0.5) return mix(theme_col[7].rgb, theme_col[2].rgb, 0.45);   // 아래 잎 그늘
	return c;
}

vec3 th_flowers(vec2 p, vec2 q, float th, float t) {
	float n = vnoise(p / 60.0 + 8.0) * 0.6 + vnoise(p / 22.0 + 27.0) * 0.4;
	vec3 c = tone3(n * 1.3 - 0.15, th, theme_col[2].rgb, theme_col[0].rgb, theme_col[1].rgb);
	float far = length(q) / arena_r;
	float bed = vnoise(p / 40.0 + 51.0) + 0.34 * smoothstep(0.30, 0.95, far) - 0.10;   // 꽃 무더기(높을수록 빽빽)
	float bk = floor(clamp((bed - 0.46) * 7.0 + (th - 0.5) * 0.7, 0.0, 2.99));
	if (bk > 0.5) c = mix(c, theme_col[7].rgb, 0.22 * bk);                              // 무더기 밑 잎
	vec2 gc = floor(p / vec2(5.0, 7.0));               // 풀잎
	float gh = hash12(gc + 13.0);
	vec2 gf = p - gc * vec2(5.0, 7.0) - vec2(floor(gh * 50.0) - floor(gh * 10.0) * 5.0, 1.0);
	if (gh < 0.24 + 0.20 * bk && gf.x == 0.0 && gf.y >= 0.0 && gf.y < 3.0 + floor(gh * 5.0)) c = mix(c, theme_col[7].rgb, 0.65);
	for (int i = 0; i < 3; i++) {                      // 작은 꽃 → 다섯 잎 꽃 → 큰 꽃(뒤에 그린 것이 위)
		float cs = i == 0 ? 9.0 : (i == 1 ? 15.0 : 27.0);
		float need = i == 0 ? 0.56 : (i == 1 ? 0.58 : 0.66);   // 가운데(싸우는 자리)는 성기게 — 작은 꽃이 구슬·엽전과 다투지 않게
		vec2 pp = p + float(i) * vec2(7.0, 4.0);
		vec2 cl = floor(pp / cs);
		float h = hash12(cl + 91.0 + float(i) * 17.0);
		vec2 mid = (cl + 0.5) * cs - float(i) * vec2(7.0, 4.0);
		float b2 = vnoise(mid / 40.0 + 51.0) + 0.34 * smoothstep(0.30, 0.95, length(mid - floor(arena_c)) / arena_r) - 0.10;
		if (b2 < need && h > (i == 0 ? 0.03 : 0.0)) continue;
		if (h > 0.80) continue;
		float m = i == 0 ? 2.0 : (i == 1 ? 4.0 : 7.0);
		vec2 o = m + floor(vec2(hash12(cl + 3.3), hash12(cl + 8.8)) * (cs - m * 2.0 + 0.99));
		float k = floor(hash12(floor(mid / 54.0) + floor(hash12(cl + 57.0) * 1.7) * 9.0) * 3.99);   // 무더기마다 빛깔을 맞춘다
		vec3 fc = k < 1.0 ? theme_col[3].rgb : (k < 2.0 ? theme_col[4].rgb : (k < 3.0 ? theme_col[5].rgb : theme_col[6].rgb));
		c = bloom(c, pp - cl * cs - o, float(i), fc);
	}
	return c;
}

// 제석·대감: 굿상 마당 — 짚으로 짠 멍석 여러 장과 가운데 꽃자리
// 짚 결: 세로 골 8px 마다 방향이 바뀌는 빗금(물고기 뼈 무늬) — 짚을 꼬아 엮은 자리로 읽힌다(벽돌처럼 보이지 않게 가로 줄눈을 두지 않는다).
vec3 straw(vec2 f, float seed) {
	float col = floor(f.x / 8.0);
	float lx = f.x - col * 8.0;
	float dy = mod(col, 2.0) < 0.5 ? f.y + lx : f.y - lx + 8.0;
	float st = floor(dy / 3.0);
	float ly = dy - st * 3.0;
	float h = hash12(vec2(col + seed * 31.0, st + seed * 7.0));
	if (lx < 1.0) return theme_col[2].rgb;
	if (ly < 1.0) return mix(theme_col[2].rgb, theme_col[4].rgb, 0.5);
	return h < 0.2 ? mix(theme_col[1].rgb, theme_col[2].rgb, 0.5) : (h > 0.86 ? mix(theme_col[1].rgb, theme_col[3].rgb, 0.5) : theme_col[1].rgb);
}

vec3 th_mat(vec2 p, vec2 q, float th, float t) {
	float n = vnoise(p / 24.0 + 6.0);
	vec3 c = tone3(n, th, theme_col[7].rgb, theme_col[0].rgb, theme_col[0].rgb);
	// 가운데 꽃자리(굿상 앞): 붉은 띠·푸른 띠·꽃 무늬
	vec2 ch = vec2(104.0, 68.0);
	vec2 aq = abs(q + 0.5);
	float ce = min(ch.x - aq.x, ch.y - aq.y);
	if (ce >= 0.0) {
		c = straw(q + ch, 3.0);
		if (ce < 1.0) return theme_col[7].rgb;
		if (ce < 9.0) c = mix(c, theme_col[5].rgb, 0.80);
		else if (ce < 11.0) c = theme_col[3].rgb;
		else if (ce > 15.0 && ce < 18.0) c = mix(c, theme_col[6].rgb, 0.80);
		else if (ce > 22.0) {
			vec2 fl = mod(q + vec2(21.0, 19.0), vec2(42.0, 38.0)) - vec2(21.0, 19.0);
			float md = abs(fl.x) + abs(fl.y);
			float mx = max(abs(fl.x), abs(fl.y));
			bool odd = mod(floor((q.x + 21.0) / 42.0) + floor((q.y + 19.0) / 38.0), 2.0) < 0.5;
			if (mx < 1.5) c = theme_col[3].rgb;
			else if (md < 6.5 && mx < 4.5) c = mix(c, odd ? theme_col[5].rgb : theme_col[6].rgb, 0.80);
		}
		return c;
	}
	if (ce > -3.0 && q.y > 0.0) return mix(theme_col[2].rgb, theme_col[7].rgb, 0.7);                     // 꽃자리 그림자
	// 둘레 멍석: 세로로 긴 자리를 줄마다 어긋나게 깐다
	vec2 ms = vec2(126.0, 172.0);
	vec2 pq = q + ms * 0.5;
	float cx = floor(pq.x / ms.x);
	pq.y += mod(cx, 2.0) * 70.0 + hash12(vec2(cx, 4.0)) * 40.0;
	float row = floor(pq.y / ms.y);
	vec2 f = floor(pq - vec2(cx, row) * ms);
	vec2 e2 = min(f, ms - 1.0 - f);
	float e = min(e2.x, e2.y) - 3.0;
	if (e >= 0.0) {
		if (e < 1.0) c = theme_col[7].rgb;             // 마무리 새끼 테
		else if (e < 4.0) c = mod(floor((f.x + f.y) / 3.0), 2.0) < 0.5 ? mix(theme_col[3].rgb, theme_col[1].rgb, 0.4) : theme_col[2].rgb;
		else c = straw(f, cx * 3.0 + row);
		if (e > 10.0 && e < 12.0) c = mix(c, theme_col[4].rgb, 0.7);
	} else if (e > -3.0 && f.y > ms.y * 0.5) c = theme_col[7].rgb;                                      // 멍석 그림자
	return c;
}

vec3 theme_floor(vec2 p, vec2 q, float th) {
	if (theme_id == 1) return th_needles(p, q, th, fx_time);
	if (theme_id == 2) return th_water(p, q, th, fx_time);
	if (theme_id == 3) return th_stars(p, q, th, fx_time);
	if (theme_id == 4) return th_camp(p, q, th, fx_time);
	if (theme_id == 5) return th_flowers(p, q, th, fx_time);
	return th_mat(p, q, th, fx_time);
}

const float ROPE_LIFT = 11.0;                 // 기둥에 맨 높이(px)
const float ROPE_SAG = 5.0;                   // 기둥 사이 처짐
const float ROPE_POSTS = 12.0;
const float ROPE_STRIPS = 96.0;               // 종이 술 수(약 19px 마다)

float rope_lift(float an) {                   // an 0..1 (한 바퀴)
	float u = fract(an * ROPE_POSTS) * 2.0 - 1.0;
	return floor(ROPE_LIFT - ROPE_SAG * (1.0 - u * u) + 0.5);
}

// 금줄: 기둥 사이에 조금 처져 걸린 짚 새끼(왼쪽으로 꼰 무늬)와 종이 술, 땅 그림자
vec3 rope(vec3 c, vec2 p, vec2 q, float r) {
	if (abs(r - arena_r) > 26.0) return c;
	float an = fract(atan(q.y, q.x) / TAU + 1.0);
	float nk = abs(fract(an - 0.75 + 0.5) - 0.5) * 2.0;      // 북쪽 0 .. 남쪽 1
	if (nk > rope_k) return c;
	float nearp = 1.0 - clamp(length(p - near_p) / 130.0, 0.0, 1.0);
	float gl = 0.80 + 0.25 * floor(nearp * 3.0 + 0.5) / 3.0;  // 무당 가까이에서 또렷하게
	float lf = rope_lift(an);
	if (abs(r - arena_r) < 1.6) c *= 0.62;                     // 땅에 진 그림자
	vec2 ql = q + vec2(0.0, lf);
	float rl = length(ql) - arena_r;
	// 종이 술: 이웃 셋을 본다(옆쪽은 술이 줄을 따라 늘어지므로 바깥으로 3px 비켜 단다)
	float si = floor(an * ROPE_STRIPS + 0.5);
	for (float k = -1.0; k <= 1.0; k += 1.0) {
		float ia = (si + k + 0.5) / ROPE_STRIPS;
		if (mod(si + k, 2.0) < 0.5) continue;
		vec2 dr = vec2(cos(ia * TAU), sin(ia * TAU));
		vec2 at = floor(dr * arena_r - vec2(0.0, rope_lift(fract(ia))) + vec2(sign(dr.x) * 3.0 * step(0.7, abs(dr.x)), 1.0));
		vec2 f = floor(q) - at;
		float zz = mod(floor(f.y / 3.0), 2.0);                  // 지그재그로 접은 종이
		if (f.y >= 0.0 && f.y < 10.0 && f.x >= zz && f.x < zz + 3.0) {
			c = (f.y < 1.0 ? rope_col[1].rgb : (mod(f.y, 3.0) < 1.0 ? rope_col[2].rgb * 0.78 : rope_col[2].rgb)) * gl;
			return c;
		}
	}
	if (abs(rl) < 2.6) {
		float tw = mod(floor(an * TAU * arena_r / 1.5 + rl * 1.3), 4.0);
		c = (abs(rl) > 1.7 ? rope_col[1].rgb : (tw < 1.0 ? rope_col[1].rgb : rope_col[0].rgb)) * gl;
	} else if (abs(rl) < 3.6) c *= 0.45;
	return c;
}

void fragment() {
	vec2 p = floor(wpos);
	float th = bayer4(p);
	vec2 aq = p - floor(arena_c);
	float ar = 1.0e6;
	float fr = 0.0;
	if (theme_id > 0) {
		ar = length(aq);
		// 번지는 동안은 가장자리가 고르지 않다(물·안개처럼 밀려온다)
		fr = front + (open_k < 1.0 ? (vnoise(p / 26.0 + 77.0) - 0.5) * 26.0 * min(1.0, front / 60.0) : 0.0);
	}
	if (ar < fr) {
		vec3 tc = theme_floor(p, aq, th) * lit_k;
		float eb = fr - ar;                            // 테두리 빛: 또렷한 3px + 디더로 풀리는 꼬리
		if (edge_k > 0.0) {
			if (eb < 3.0) tc = mix(tc, theme_key.rgb, edge_k);
			else if (eb < 20.0 && th > eb / 20.0) tc = mix(tc, theme_key.rgb, edge_k * 0.45);
		}
		if (rope_k > 0.0) tc = rope(tc, p, aq, ar);
		COLOR = vec4(tc * theme_div, 1.0);
	} else {
		// 1 큰 얼룩 + 중간 얼룩
		float n1 = vnoise(p / 220.0 + vec2(13.7, 4.1));
		float n2 = vnoise(p / 70.0 + vec2(-7.3, 21.9));
		float m = n1 * 0.72 + n2 * 0.28;                 // 0..1 (대개 0.25..0.75)
		// 2 굿판 마당: 원점 타원 안은 다진 흙 쪽으로
		vec2 yq = p / yard_r;
		float yard = 1.0 - smoothstep(0.75, 1.15, length(yq));
		// 톤 지수 −1.5..+1.5 : 음수 = 풀/움푹, 양수 = 흙/다짐
		float v = (0.5 - m) * 5.0 + yard * 1.1;
		// 톤 경계 ±0.2 안에서만 디더(넓은 면은 단색 — 화면 전체 체크무늬 금지), 다섯 톤(−2..2)
		float tone = clamp(floor(v + 0.5 + (th - 0.5) * 0.4), -2.0, 2.0);
		vec3 c = base_col.rgb * (1.0 + tone * tone_step);
		// 마른 풀(음수 톤): 아주 약한 올리브 기울기 — 채도는 낮게 유지
		float grassy = clamp(-tone * 0.5, 0.0, 1.0);
		c *= vec3(1.0 - olive * 0.4 * grassy, 1.0 + olive * 0.35 * grassy, 1.0 - olive * grassy);
		// 3 잔디 포기·자갈(16px 칸마다 하나 이하)
		vec2 cell = floor(p / 16.0);
		float h = hash12(cell + vec2(91.0, 17.0));
		vec2 off = floor(vec2(hash12(cell + 3.1), hash12(cell + 7.7)) * 12.0) + 2.0;
		vec2 q = p - cell * 16.0 - off;
		if (h < 0.22 + 0.20 * grassy) {
			if (tone <= 0.0) {
				// 풀 포기: ˅ 모양 3px(바닥보다 살짝 어둡고 올리브)
				bool hit = (q.y == 0.0 && q.x == 0.0) || (q.y == -1.0 && (q.x == -1.0 || q.x == 1.0));
				if (hit) c *= vec3(0.90, 0.94, 0.88);
			} else {
				// 자갈: 2×1 밝은 점
				bool hit2 = q.y == 0.0 && (q.x == 0.0 || q.x == 1.0);
				if (hit2) c *= vec3(1.10, 1.09, 1.07);
			}
		}
		// 4 불탄 땅
		if (scorch > 0.001) {
			float s = vnoise(p / 120.0 + vec2(40.0, -11.0));
			float sk = clamp(floor((s - (1.0 - scorch * 0.55)) * 10.0 + 0.5 + (th - 0.5) * 0.6), 0.0, 1.0);
			c *= mix(vec3(1.0), soot_col.rgb, sk);
			// 잉걸불 점: 그을음 안에서 24px 칸마다 드물게, 4Hz 계단 깜빡임
			vec2 ec = floor(p / 24.0);
			float eh = hash12(ec + vec2(5.0, 55.0));
			vec2 eo = floor(vec2(hash12(ec + 1.3), hash12(ec + 2.9)) * 20.0) + 2.0;
			vec2 eq = p - ec * 24.0 - eo;
			if (sk > 0.5 && eh < 0.30 * scorch && abs(eq.x) + abs(eq.y) < 1.0) {
				float fl = hash12(ec + floor(fx_time * 4.0));
				c = mix(c, ember_col.rgb * (0.75 + 0.35 * fl), 0.85);
			}
		}
		// 5 무대 밖: 계단으로 어두워진다(안쪽 무대만 남는다)
		if (theme_id > 0) {
			float dl = floor(clamp((ar - fr) / 15.0 + 1.0 + (th - 0.5) * 0.9, 0.0, 5.0)) / 5.0;
			c = mix(c, theme_out.rgb * theme_div, dl * open_k * 0.94);
			if (rope_k > 0.0) c = rope(c / theme_div, p, aq, ar) * theme_div;
		}
		COLOR = vec4(c, 1.0);
	}
}
