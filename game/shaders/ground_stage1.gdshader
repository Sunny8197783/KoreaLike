shader_type canvas_item;
// 스테이지 1 바닥(M1 패키지 A, docs/redesign/04 §2·§3). 구동: run/ground.gd. 텍스처 없음 — 월드 픽셀 좌표에서 직접 만든다.
// 원칙: 화면에서 '가장 대비가 낮은 층'. 채도 ≤ 0.18, 지형 사이 명도 대비 ≤ 1.25:1, 낮은 주파수 얼룩만(잔무늬 금지).
//  1 바탕: base_col(시간대가 정한 바탕색, ground.gd 가 후처리 보정을 미리 나눠 넣는다) 둘레 ±6 안의 네 톤
//          — 다진 흙(밝음) / 바탕 / 마른 풀(살짝 올리브) / 움푹한 곳(어두움). 큰 얼룩(220px)·중간 얼룩(70px) 두 겹 값 노이즈.
//  2 굿판 마당: 원점 둘레 타원(yard_r)은 다진 흙 쪽으로 — 장소감. 경계는 4×4 Bayer 디더(부드러운 그라데이션 금지).
//  3 잔디 포기·자갈: 16px 칸마다 확률로 2~3px 짜리 아주 낮은 대비 점(바탕 대비 ≤ 1.15).
//  4 불탄 땅(scorch 0..1): 그을음 얼룩 + 드문 잉걸불 점(주황 #ff8a3a 계열, 어둡게, 4Hz 계단 깜빡임). 장식·무해.
// 시뮬 상태와 무관(연출 전용).

uniform vec4 base_col : source_color = vec4(0.239, 0.227, 0.200, 1.0);   // #3d3a33
uniform float tone_step = 0.045;          // 톤 사이 명도 배율 간격(±4.5% → 가장 밝은/어두운 톤 비 ≈ 1.20)
uniform float olive = 0.03;               // 마른 풀 톤의 초록 기울기(채도 상한 안)
uniform vec2 yard_r = vec2(300.0, 210.0); // 굿판 마당 타원 반지름(px)
uniform float scorch = 0.0;
uniform vec4 soot_col : source_color = vec4(0.83, 0.80, 0.79, 1.0);      // 그을음 곱(명도 비 ≤ 1.25)
uniform vec4 ember_col : source_color = vec4(0.62, 0.30, 0.13, 1.0);     // 잉걸불(어두운 주황 — 배경 층이라 밝지 않게)
uniform float fx_time = 0.0;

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

void fragment() {
	vec2 p = floor(wpos);
	float th = bayer4(p);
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
	COLOR = vec4(c, 1.0);
}
