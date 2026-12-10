shader_type canvas_item;
// 오컬트 후처리(화면 전체, run.tscn PostLayer = CanvasLayer 5 의 ColorRect). 소유: vfx(M1 패키지 A). 구동: vfx/screen_fx.gd.
// 재설계 M1(docs/redesign/04 §3): 시간대 색보정이 주 보정. 그레인 끔, 비네트 약하게(0.25), 화면 전체 안개·채움 없음.
// 위협 층(적 탄·예고, CanvasLayer 6, 패키지 B)과 HUD(10+)는 이 층 '뒤에' 그려져 이 보정을 받지 않는다.
// 640×360 게임 픽셀 격자에서 계산한다. 경계는 4×4 Bayer 디더 계단(부드러운 그라데이션 금지 — 픽셀 톤).
//  1 시간대 색(TOD)  tod_tint 곱 → tod_sat 채도 → 하늘빛 tod_sky(화면 위쪽에서 내려오는 곱) → tod_bright 밝기
//                     + 시작 암전·정적(ambient < 1 일 때만 먹-청으로 더 누름)
//  2 빛            광원 안에서는 시간대 어둠을 되돌린다(밝기는 전부, 색은 절반) + 광원 색으로 살짝 데움.
//                  무당 빛(player_light)은 평평한 원판: 반경 0.55 까지 완전히 밝고 바깥으로 계단 감쇠 → 밤에도 둘레 6u 는 늘 밝다.
//                  lights[i] = (화면 px x, y, 반경 px, 강도), light_tone[i] = 0 난색(촛불) / 1 백(해원·영가) / 2 황(신명)
//  3 거리 색조     tint(약하게 — 시간대가 주인)
//  4 잉걸 테       tod_ember: 화면 가장자리(아래쪽 더 세게)에서 붉은 주황 빛이 너울댄다(불타는 밤). 가운데는 건드리지 않는다.
//  5 먹 비네트     vignette(기본 0.25) + 신령 시련색 aura + 보스 붉은 달 red_moon + 신명 색동 saekdong
//  6 한지 그레인   grain = 0 이면 계산하지 않는다(04: 그레인 금지). 값은 남겨 둔다.
uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
uniform float vignette = 0.25;
uniform float grain = 0.0;
uniform float desaturate = 0.0;              // 살기 등 추가 저채도(시간대 채도에 곱해진다)
uniform vec4 meok : source_color = vec4(0.055, 0.043, 0.086, 1.0);
uniform vec4 tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);

// 1 시간대
uniform vec4 tod_tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float tod_sat = 1.0;
uniform float tod_bright = 1.0;
uniform vec4 tod_sky : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float tod_ember = 0.0;
uniform vec4 ember_col : source_color = vec4(1.0, 0.42, 0.14, 1.0);    // #ff6b24 (장식 불 — 자홍 아님)

uniform float ambient = 1.0;                 // 1 = 추가 어둠 없음. 시작 3초·보스 정적 같은 '연출 암전'만 1 아래로 내려온다.
uniform vec4 dark_col : source_color = vec4(0.42, 0.46, 0.70, 1.0);   // 암전 곱 색(먹-청)
uniform float light_restore = 0.9;           // 광원 안에서 시간대 어둠을 되돌리는 정도
uniform vec4 warm_col : source_color = vec4(1.0, 0.70, 0.35, 1.0);    // 촛불 #ffb35a
uniform vec4 cool_col : source_color = vec4(0.949, 0.925, 0.878, 1.0); // 백 #f2ece0 (해원 빛)
uniform vec4 gold_col : source_color = vec4(0.91, 0.725, 0.19, 1.0);  // 황 #e8b931 (신명)
uniform vec4 player_light = vec4(320.0, 157.0, 0.0, 0.0);             // 무당 빛(화면 px x, y, 반경 px, 강도)
uniform int light_count = 0;
uniform vec4 lights[24];
uniform float light_tone[24];

uniform vec4 aura_col : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float aura = 0.0;                    // 신령 시련 중 0..1
uniform float saekdong = 0.0;                // 신명 오름 0..1
uniform float red_moon = 0.0;                // 보스 0..1
uniform vec2 moon_px = vec2(548.0, 40.0);    // (예비 — 달 원반은 월드 층 vfx/red_moon.gd)
uniform float moon_r = 22.0;
uniform float beat_pulse = 0.0;              // 박 머리 0..1 (색동 맥동)
uniform float fx_time = 0.0;                 // 실시간 초(스크립트 공급 — TIME 은 편집기·일시정지와 어긋난다)

// 7 용 그림자(재설계 M3 반복 2, 패키지 O — vfx/dragon_shadow.gd 가 화면 px 캡슐로 실루엣을 보낸다, screen_fx 가 전달)
//   층 < 5(땅·몹·픽업·내 공격·무당 몸 빼고)를 먹-청으로 곱해 누른다. 위협(7·9)·무당 테(8)·HUD(10+)는 이 뒤라 그 위에 그대로.
//   캡슐 합집합 SDF(머리·턱·사슴뿔·수염·갈기·몸 마디·다리·발톱·꼬리) → 가장자리 sh_soft px 에 걸쳐 4단 디더 계단.
uniform float sh_amt = 0.0;                  // 0 = 꺼짐(계산 안 함). 등장 포락선 0..1
uniform vec4 sh_bbox = vec4(0.0);            // 화면 px (x0, y0, x1, y1) — 밖은 계산하지 않는다
uniform int sh_n = 0;
uniform vec4 sh_seg[64];                     // 캡슐 끝점 (ax, ay, bx, by) 화면 px
uniform vec2 sh_rad[64];                     // 캡슐 반지름 (ra, rb) px
uniform float sh_soft = 4.0;                 // 가장자리 부드러움(px)
uniform vec4 sh_tint : source_color = vec4(0.45, 0.52, 0.70, 1.0);   // 코어 곱(먹-청, 명도 약 −48%)
uniform float sh_desat = 0.35;               // 그림자 안 채도 낮춤
uniform float sh_dim = 0.0;                  // 머리가 들어올 때 화면 전체 잠깐 어둡게(0..0.15)
uniform sampler2D body_tex : filter_nearest; // 무당 몸 셀(그림자를 받지 않는다 — threat_hole 과 같은 방식, 화면 px)
uniform vec2 body_tl = vec2(0.0);
uniform vec2 body_cell_origin = vec2(0.0);
uniform vec2 body_cell_size = vec2(0.0);     // 0 = 구멍 없음
uniform float body_flip = 0.0;

const vec3 SD0 = vec3(0.784, 0.196, 0.176);  // 적 #c8322d
const vec3 SD1 = vec3(0.961, 0.839, 0.420);  // 황 #f5d66b
const vec3 SD2 = vec3(0.333, 0.722, 0.667);  // 청록 #55b8aa
const vec3 SD3 = vec3(0.373, 0.576, 0.871);  // 청 #5f93de
const vec3 SD4 = vec3(0.914, 0.863, 0.753);  // 한지 #e9dcc0 (색동의 흰 줄 — 예약 백 대신)
const vec3 LUMA = vec3(0.299, 0.587, 0.114);

// 4×4 Bayer (0..1) — 산술형(분기 없음)
float bayer2(vec2 a) {
	a = floor(a);
	return fract(dot(a, vec2(0.5, a.y * 0.75)));
}

float bayer4(vec2 a) {
	return bayer2(0.5 * a) * 0.25 + bayer2(a) + 0.03125;
}

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

// 값 v(0..1)를 n 단계로 양자화(디더 문턱). 디더는 계단 경계 둘레 폭 BAND_DITHER 안에서만 — 넓은 면은 단색(체크무늬 잡음 금지).
const float BAND_DITHER = 0.5;
float band(float v, float n, float th) {
	return clamp(floor(v * n + 0.5 + (th - 0.5) * BAND_DITHER) / n, 0.0, 1.0);
}

vec3 saek(float k) {
	float i = mod(floor(k), 5.0);
	if (i < 0.5) return SD0;
	if (i < 1.5) return SD1;
	if (i < 2.5) return SD2;
	if (i < 3.5) return SD3;
	return SD4;
}

void fragment() {
	vec2 res = 1.0 / SCREEN_PIXEL_SIZE;
	vec2 px = floor(SCREEN_UV * res);              // 왼쪽 위 원점 게임 픽셀(FRAGCOORD 는 렌더러마다 y 방향이 달라 쓰지 않는다)
	float th = bayer4(px);
	vec3 src = texture(screen_tex, SCREEN_UV).rgb;

	// 1 시간대 색: 색(곱·채도·하늘빛) → 밝기
	vec3 hue = src * tod_tint.rgb;
	float lh = dot(hue, LUMA);
	hue = mix(vec3(lh), hue, tod_sat * (1.0 - desaturate));
	float skyk = band(clamp(1.0 - SCREEN_UV.y * 1.6, 0.0, 1.0), 8.0, th);   // 위 60% 에 걸쳐 내려오는 하늘빛(8단)
	hue *= mix(vec3(1.0), tod_sky.rgb, skyk * skyk);
	float amb_q = band(clamp(ambient, 0.0, 1.0), 6.0, th);
	vec3 amb_mul = mix(mix(vec3(1.0), dark_col.rgb, 0.65) * 0.55, vec3(1.0), amb_q);
	vec3 graded = hue * tod_bright * amb_mul;

	// 2 빛: 광원 안은 시간대 어둠을 되돌린다
	float lit = 0.0;
	vec3 glow = vec3(0.0);
	if (player_light.w > 0.001) {
		vec2 dv0 = px - player_light.xy;
		dv0.y *= 1.25;                             // 지면 원근: 빛 웅덩이는 가로로 긴 타원
		float r0 = length(dv0) / max(player_light.z, 1.0);
		float k0 = player_light.w * (1.0 - smoothstep(0.55, 1.0, r0));
		lit += k0;
		glow += warm_col.rgb * k0;
	}
	for (int i = 0; i < light_count; i++) {
		vec4 L = lights[i];
		vec2 dv = px - L.xy;
		dv.y *= 1.25;
		float q = dot(dv, dv) / (L.z * L.z);
		if (q < 1.0) {
			float k = L.w * (1.0 - q);
			lit += k;
			float tn = light_tone[i];
			vec3 lc = tn < 0.5 ? warm_col.rgb : (tn < 1.5 ? cool_col.rgb : gold_col.rgb);
			glow += lc * k;
		}
	}
	vec3 c = graded;
	if (lit > 0.001) {
		float lq = band(clamp(lit, 0.0, 1.0), 6.0, th);   // 6단 계단 + 디더 = 픽셀 톤 빛 웅덩이
		vec3 gcol = glow / lit;
		vec3 lit_col = mix(hue, src, 0.45) * amb_mul;     // 밝기는 전부, 색은 절반 되돌림(암전은 빛도 누른다)
		lit_col *= mix(vec3(1.0), gcol, 0.10);            // 광원 색으로 살짝 데움
		c = mix(graded, lit_col, lq * light_restore);
	}

	// 3 거리 색조(약하게)
	c *= tint.rgb;

	// 7 용 그림자: 화면을 가로지르는 먹-청 실루엣(위협·무당·HUD 는 이 층 뒤라 위에 남는다)
	if (sh_amt > 0.001 && px.x >= sh_bbox.x && px.y >= sh_bbox.y && px.x <= sh_bbox.z && px.y <= sh_bbox.w) {
		vec2 p = px + 0.5;
		float sd = 1e5;
		for (int i = 0; i < sh_n; i++) {
			vec4 s = sh_seg[i];
			vec2 pa = p - s.xy;
			vec2 ba = s.zw - s.xy;
			float h = clamp(dot(pa, ba) / max(dot(ba, ba), 1e-4), 0.0, 1.0);
			sd = min(sd, length(pa - ba * h) - mix(sh_rad[i].x, sh_rad[i].y, h));
		}
		float m = clamp(0.5 - sd / (2.0 * sh_soft), 0.0, 1.0);
		if (m > 0.0) {
			float hole = 0.0;
			if (body_cell_size.x > 0.5) {
				vec2 lp = floor(px - body_tl);
				if (lp.x >= 0.0 && lp.y >= 0.0 && lp.x < body_cell_size.x && lp.y < body_cell_size.y) {
					if (body_flip > 0.5) {
						lp.x = body_cell_size.x - 1.0 - lp.x;
					}
					if (texelFetch(body_tex, ivec2(body_cell_origin + lp), 0).a > 0.5) {
						hole = 1.0;
					}
				}
			}
			// 가장자리 4단 디더 계단 + 몸 속(가장자리에서 12px 안)으로 갈수록 조금 더 짙게
			float k = sh_amt * band(m, 4.0, th) * (0.8 + 0.2 * clamp(-sd / 12.0, 0.0, 1.0)) * (1.0 - hole);
			float ls = dot(c, LUMA);
			c = mix(c, vec3(ls), sh_desat * k);
			c *= mix(vec3(1.0), sh_tint.rgb, k);
		}
	}
	c *= 1.0 - sh_dim;

	vec2 d = SCREEN_UV - vec2(0.5);
	d.x *= 1.6;
	float rr = length(d);

	// 4 잉걸 테(불타는 밤): 가장자리 + 아래쪽, 느린 너울(2Hz 계단)
	if (tod_ember > 0.001) {
		float ang = atan(d.y, d.x);
		float wob = 0.80 + 0.20 * sin(ang * 5.0 + floor(fx_time * 2.0) * 0.9) + 0.10 * sin(ang * 11.0 - floor(fx_time * 2.0) * 1.7);
		float e = smoothstep(0.60, 1.02, rr * wob + max(0.0, SCREEN_UV.y - 0.72) * 0.7);
		float eq = band(e, 4.0, th);
		c = c * (1.0 - 0.10 * eq * tod_ember) + ember_col.rgb * eq * tod_ember * 0.17;
	}

	// 5 먹 비네트(+ 시련 신령색, 붉은 달, 색동)
	float vig = smoothstep(0.35, 0.95, rr);
	float vq = band(vig, 7.0, th);
	vec3 vcol = meok.rgb;
	vcol = mix(vcol, aura_col.rgb * 0.30, aura * 0.75);
	vcol = mix(vcol, vec3(0.337, 0.075, 0.094), red_moon * 0.8);     // 적 가장 어둠 #561318
	c = mix(c, vcol, vq * vignette);
	if (aura > 0.001) {
		float rim = band(smoothstep(0.30, 0.55, vig) * (1.0 - smoothstep(0.55, 0.95, vig)), 3.0, th);
		c += aura_col.rgb * rim * aura * 0.07;      // 시련: 가장자리 안쪽에 신령색 테
	}
	if (saekdong > 0.001) {
		// 색동: 가장자리에서 안쪽으로 6px 폭 5색 줄무늬(대각 45°), 박마다 한 칸씩 밀린다.
		float edge = min(min(px.x, res.x - 1.0 - px.x), min(px.y, res.y - 1.0 - px.y));
		float reach = 10.0 + 6.0 * beat_pulse;
		float e2 = clamp(1.0 - edge / reach, 0.0, 1.0);
		float eq2 = band(e2, 4.0, th);
		float stripe = floor((px.x + px.y) / 6.0 + floor(fx_time * 2.0));
		c = mix(c, saek(stripe), eq2 * saekdong * 0.62);
		c *= mix(vec3(1.0), vec3(1.06, 1.0, 0.90), saekdong);
	}

	// 6 한지 그레인(기본 꺼짐)
	if (grain > 0.0001) {
		float ft = floor(fx_time * 6.0);
		float row = px.y + ft * 7.0;
		float seg = floor((px.x + hash12(vec2(row, 3.0)) * 40.0) / (3.0 + floor(hash12(vec2(row, 9.0)) * 7.0)));
		float fibre = hash12(vec2(seg, row));
		float speck = hash12(px + ft * 13.0);
		c += ((fibre - 0.5) * 0.7 + (speck - 0.5) * 0.6) * grain;
	}
	COLOR = vec4(c, 1.0);
}
