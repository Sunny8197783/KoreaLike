shader_type canvas_item;
// 하늘 무대 바닥(기획 2026-12 3단계): 구름 위. 값 잡음 4겹을 5단계로 끊어 픽셀 그림처럼 보이게 하고 천천히 흐른다.
// 그림만(판정 없음). run/sky_stage.gd 가 t(초) · flash(번개 밝힘) · storm(2페이즈 먹구름)을 넣는다.
uniform float t = 0.0;
uniform float flash = 0.0;
uniform float storm = 0.0;
varying vec2 wp;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float fbm(vec2 p) {
	float a = 0.5;
	float s = 0.0;
	for (int k = 0; k < 4; k++) {
		s += a * vnoise(p);
		p = p * 2.03 + vec2(17.0, 9.0);
		a *= 0.5;
	}
	return s;
}

void vertex() {
	wp = VERTEX;
}

void fragment() {
	vec2 q = floor(wp / 2.0) * 2.0;                       // 2px 덩어리
	float big = fbm(q / 110.0 + vec2(t * 0.020, t * 0.006));
	float small = fbm(q / 42.0 - vec2(t * 0.034, -t * 0.004));
	float v = big * 0.68 + small * 0.32;
	float lv = floor(clamp((v - 0.30) / 0.42, 0.0, 0.999) * 5.0);
	vec3 c;
	if (lv < 0.5) {
		c = vec3(0.10, 0.13, 0.26);                        // 구름 틈(깊은 하늘)
	} else if (lv < 1.5) {
		c = vec3(0.24, 0.29, 0.44);
	} else if (lv < 2.5) {
		c = vec3(0.38, 0.44, 0.60);
	} else if (lv < 3.5) {
		c = vec3(0.54, 0.61, 0.76);
	} else {
		c = vec3(0.72, 0.78, 0.90);
	}
	// 틈에는 드문드문 별
	if (lv < 0.5 && hash(floor(wp / 3.0)) > 0.992) {
		c = vec3(0.85, 0.88, 1.0);
	}
	// 2페이즈: 먹구름(어둡고 붉게)
	vec3 sc = vec3(c.r * 0.62 + 0.05, c.g * 0.42, c.b * 0.50 + 0.02);
	c = mix(c, sc, clamp(storm, 0.0, 1.0));
	c += vec3(flash) * 0.38;
	COLOR = vec4(c, 1.0);
}
