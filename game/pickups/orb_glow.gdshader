shader_type canvas_item;
// 넋 구슬(경험치) 코드 그림 MultiMesh 셰이더 — 소유: pickups(M1-C, docs/redesign/04-art-direction.md §2·§4).
// 그림 파일 없이 픽셀 원판을 계산한다(정수 격자, 그라데이션 없음 — 단계 색만). 단계마다 머티리얼 1개(tier 유니폼).
//   tier 0 소 = 청록 #4fe3c1 + 흰 심          (지름 5px, 청록 빛무리)
//   tier 1 중 = 금 #ffd75a + 연금 심           (지름 7px, 금 빛무리)
//   tier 2 대 = 연금 #fff4c4 + 흰 심 + 금 고리 #e8b931 (몸 지름 7px, 고리 반지름 4.5~5px, 고리를 도는 흰 점)
//   빨강 구슬은 폐지(04 §7 "픽업에 빨강" 금지).
// 픽업은 외곽선 대신 흰 심 + 1px 반짝임(04 §4-4). 빛무리(halo)만 반투명이다 — 무리 위에서도 구슬이 떠 보이게.
// INSTANCE_CUSTOM: x = 위상 0..1(반짝임·고리 점, 게임 난수 아님 — 인스턴스 번호 + 연출 시계), z = 1 이면 병합·착지 번쩍(순백).
// 메시 quad = (−floor(N/2)) ~ (N − floor(N/2)), 원점 = 구슬 중심 픽셀의 왼쪽 위.

uniform float quad_px = 11.0;
uniform int tier = 0;

const vec3 WHITE = vec3(1.0);
// 소
const vec3 S_LIGHT = vec3(0.7216, 0.9647, 0.9020);   // #b8f6e6
const vec3 S_BODY = vec3(0.3098, 0.8902, 0.7569);    // #4fe3c1
const vec3 S_SHADE = vec3(0.1686, 0.7490, 0.6235);   // #2bbf9f
// 중
const vec3 M_CORE = vec3(1.0, 0.9569, 0.7686);       // #fff4c4
const vec3 M_BODY = vec3(1.0, 0.8431, 0.3529);       // #ffd75a
const vec3 M_SHADE = vec3(0.8784, 0.6627, 0.1725);   // #e0a92c
// 대
const vec3 L_BODY = vec3(1.0, 0.9569, 0.7686);       // #fff4c4
const vec3 L_WARM = vec3(1.0, 0.9176, 0.6275);       // #ffeaa0
const vec3 L_RING = vec3(0.9098, 0.7255, 0.1922);    // #e8b931

varying float v_phase;
varying float v_flash;

bool at(vec2 lp, float x, float y) {
	return abs(lp.x - x) < 0.5 && abs(lp.y - y) < 0.5;
}

void vertex() {
	v_phase = INSTANCE_CUSTOM.x;
	v_flash = INSTANCE_CUSTOM.z;
}

void fragment() {
	float h = floor(quad_px * 0.5);
	vec2 lp = floor(UV * quad_px) - vec2(h);
	float d = length(lp);
	vec4 o = vec4(0.0);
	bool body = false;
	bool glint = v_phase < 0.10;                     // 위상 창 10% 동안 1px 반짝임
	if (tier == 0) {
		if (d <= 0.5) { o = vec4(WHITE, 1.0); body = true; }
		else if (d <= 1.0) { o = vec4(S_LIGHT, 1.0); body = true; }
		else if (d <= 1.6) { o = vec4(S_BODY, 1.0); body = true; }
		else if (d <= 2.3) { o = vec4(S_SHADE, 1.0); body = true; }
		else if (d <= 3.4) { o = vec4(S_BODY, 0.34); }
		else if (d <= 4.5) { o = vec4(S_BODY, 0.16); }
		if (glint && (at(lp, -1.0, -1.0) || at(lp, 0.0, -3.0) || at(lp, 0.0, -4.0))) {
			o = vec4(WHITE, 1.0);
			body = true;
		}
	} else if (tier == 1) {
		if (d <= 0.5) { o = vec4(WHITE, 1.0); body = true; }
		else if (d <= 1.5) { o = vec4(M_CORE, 1.0); body = true; }
		else if (d <= 2.6) { o = vec4(M_BODY, 1.0); body = true; }
		else if (d <= 3.3) { o = vec4(M_SHADE, 1.0); body = true; }
		else if (d <= 4.3) { o = vec4(M_BODY, 0.36); }
		else if (d <= 5.4) { o = vec4(M_BODY, 0.16); }
		if (glint && (at(lp, -1.0, -1.0) || at(lp, -1.0, -2.0) || at(lp, 4.0, -4.0))) {
			o = vec4(WHITE, 1.0);
			body = true;
		}
	} else {
		if (d <= 1.0) { o = vec4(WHITE, 1.0); body = true; }
		else if (d <= 2.3) { o = vec4(L_BODY, 1.0); body = true; }
		else if (d <= 3.2) { o = vec4(L_WARM, 1.0); body = true; }
		else if (d <= 4.2) { o = vec4(L_BODY, 0.30); }
		else if (d <= 5.25) {
			// 금 고리 + 고리를 도는 흰 점 2개(위상 따라 한 바퀴)
			float ang = atan(lp.y, lp.x) / 6.2831853 + 0.5;
			float k = fract(ang - v_phase);
			o = vec4((k < 0.06 || abs(k - 0.5) < 0.03) ? WHITE : L_RING, 1.0);
			body = true;
		}
		else if (d <= 6.6) { o = vec4(L_RING, 0.18); }
	}
	if (o.a <= 0.0) {
		discard;
	}
	if (v_flash > 0.5 && body) {
		o.rgb = WHITE;                               // 병합·착지 번쩍(순백 1장)
	}
	COLOR = o;
}
