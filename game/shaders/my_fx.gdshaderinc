// my_fx.gdshader / my_fx_add.gdshader 공통 몸통. 소유: vfx.
#define TH_MAX 16

uniform vec2 pl = vec2(0.0);                // 무당 몸 가운데(월드 px)
uniform vec4 near_f = vec4(20.0, 52.0, 1.0, 1.2);   // x 안 반지름 · y 바깥 반지름 · z 안쪽 알파(1 = 끔) · w 세로 배율(몸이 위아래로 길다)
uniform int th_n = 0;                       // 위협 수
uniform float th_a = 0.35;                  // 위협 위 알파
uniform vec4 th_p[TH_MAX];                  // 중심 x·y, 방향 x·y
uniform vec4 th_q[TH_MAX];                  // 종류(0 원 · 1 길 · 2 부채꼴 · 3 띠) · a · b · 0

varying vec2 v_wp;

void vertex() {
	v_wp = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec2 d = v_wp - pl;
	d.y /= near_f.w;
	float k = mix(near_f.z, 1.0, smoothstep(near_f.x, near_f.y, length(d)));
	for (int i = 0; i < th_n; i++) {
		vec4 p = th_p[i];
		vec4 q = th_q[i];
		vec2 r = v_wp - p.xy;
		bool in_t = false;
		if (q.x < 0.5) {
			in_t = dot(r, r) <= q.y * q.y;
		} else if (q.x < 1.5) {
			float al = dot(r, p.zw);
			in_t = al >= -1.0 && al <= q.y && abs(dot(r, vec2(-p.w, p.z))) <= q.z;
		} else if (q.x < 2.5) {
			float l = length(r);
			in_t = l <= q.y && (l < 1.0 || dot(r / max(l, 0.001), p.zw) >= q.z);
		} else {
			in_t = abs(length(r) - q.y) <= q.z;
		}
		if (in_t) {
			k = min(k, th_a);
			break;
		}
	}
	COLOR.a *= k;
}
