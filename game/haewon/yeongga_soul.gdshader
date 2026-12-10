shader_type canvas_item;
// 넋 동무(영가 행렬) 실루엣 — 소유: haewon(M1-C, docs/redesign/04-art-direction.md §2 "흰 무구(해원) — 넋 동무").
// 예전 shaders/yeongga.gdshader(따뜻한 한지·황토 α0.72, 원본 외곽선 남김)는 06:00·09:00 캡처에서 회녹색 무리로 보여
// 적처럼 읽혔고 화면을 덮었다. 새 규칙 — '내 것'이고 '뒤에 있는 것':
//   · 색: 옅은 금·백 2단(밝은 면 #fff0c8 / 어두운 면 #e6c477). 몸 안 명암 대비를 줄여 하나의 넋빛 덩어리로.
//   · 외곽선 없음: 스프라이트의 먹 외곽선(#1a1a1a 등 아주 어두운 픽셀)은 버린다 → 실루엣이 한 겹 작아진다.
//   · 반투명 ghost_alpha(≈0.5) + 아래쪽이 더 빨리 흐려진다(발 없는 넋, 몸 높이가 낮아 보인다).
// 그리기 순서는 yeongga_train.gd 가 정한다(z −1: 모든 몹·위협 아래 — 넋 동무가 적을 가리지 않는다).

uniform vec4 soul_hi : source_color = vec4(1.0, 0.9412, 0.7843, 1.0);    // #fff0c8 옅은 금백
uniform vec4 soul_lo : source_color = vec4(0.902, 0.7686, 0.4667, 1.0);   // #e6c477 옅은 금
uniform float ghost_alpha = 0.55;
uniform float outline_cut = 0.13;     // 이보다 어두운 픽셀 = 외곽선 → 버림

// 주의(예전 셰이더가 색을 못 바꾼 원인): canvas fragment 의 COLOR 초깃값은 "정점색 × texture(TEXTURE, UV)" 다.
// 거기에 곱하면 원본 스프라이트 색(살색·청록·회색)이 그대로 남는다 → 정점색(draw_texture 의 modulate)만 varying 으로 받아 곱한다.
varying vec4 v_mod;

void vertex() {
	v_mod = COLOR;
}

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	if (c.a < 0.5) {
		discard;
	}
	float l = dot(c.rgb, vec3(0.299, 0.587, 0.114));
	if (l < outline_cut) {
		discard;
	}
	vec3 g = l > 0.62 ? soul_hi.rgb : soul_lo.rgb;   // 소복(밝은 회백) = 밝은 면, 그늘·머리 = 어두운 면
	float fade_bottom = smoothstep(0.96, 0.50, UV.y);
	float a = ghost_alpha * fade_bottom;
	if (a < 0.04) {
		discard;
	}
	COLOR = vec4(g, a) * v_mod;
}
