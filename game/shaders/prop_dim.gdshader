shader_type canvas_item;
// 소품 감광(재설계 M1 패키지 A, docs/redesign/04 §1 위계 '배경 최하'). 구동: vfx/atmosphere.gd 의 Props 노드(z −6).
// 소품이 적보다 눈에 띄지 않게: 채도 × sat_mul, 명도 × val_mul.
// 불꽃 픽셀(밝은 난색 — 스프라이트의 #fff1b8 심·#f5d66b 불꽃)은 '켜진' 소품에서만 작은 주황 점으로 남긴다
// (#ff8a3a 장식 불 / 심 #ffd49a). 금 #f5d66b 는 무당 테 전용이라 소품 불꽃에서 뺀다. 자홍은 쓰지 않는다.
// 켜짐 판정: 그리기 modulate 가 흰색이면 켜짐(꺼진 소품은 먹빛 modulate 로 그린다 → 불꽃 없음).

uniform float val_mul = 0.7;
uniform float sat_mul = 0.6;
uniform vec4 flame_col : source_color = vec4(1.0, 0.541, 0.227, 1.0);    // #ff8a3a
uniform vec4 flame_core : source_color = vec4(1.0, 0.831, 0.604, 1.0);   // #ffd49a

varying vec4 v_mod;

void vertex() {
	v_mod = COLOR;
}

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	vec3 c = tex.rgb * v_mod.rgb;
	float a = tex.a * v_mod.a;
	float l = dot(tex.rgb, vec3(0.299, 0.587, 0.114));
	bool lit = v_mod.r > 0.95 && v_mod.g > 0.95 && v_mod.b > 0.95;
	bool flame = lit && l > 0.75 && (tex.r - tex.b) > 0.25;
	if (flame) {
		c = l > 0.90 ? flame_core.rgb : flame_col.rgb;
	} else {
		float lc = dot(c, vec3(0.299, 0.587, 0.114));
		c = mix(vec3(lc), c, sat_mul) * val_mul;
	}
	COLOR = vec4(c, a);
}
