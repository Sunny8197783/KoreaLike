shader_type canvas_item;
render_mode unshaded;
// 첫 판 수업의 어둠 + 가르칠 것만 밝은 빛(최대 둘). 화면이 640×360 그대로라 2px 칸으로 끊어 딱딱한 픽셀 가장자리를 만든다.
// light.x: 0 없음 · 1 동그라미(중심 yz, 반지름 w) · 2 네모(중심 yz, 반폭 w, 반높이 more.x) · 3 곧은 길(지나는 점 yz, 반폭 w, 방향 more.yz)
uniform vec4 dim_col : source_color = vec4(0.055, 0.043, 0.086, 0.72);
uniform vec2 px_size = vec2(640.0, 360.0);
uniform vec4 light_a = vec4(0.0);
uniform vec4 more_a = vec4(0.0);
uniform vec4 light_b = vec4(0.0);
uniform vec4 more_b = vec4(0.0);

float dist_to(vec4 l, vec4 m, vec2 p) {
	if (l.x < 0.5) {
		return 100000.0;
	}
	vec2 v = p - l.yz;
	if (l.x < 1.5) {
		return length(v) - l.w;
	}
	if (l.x < 2.5) {
		vec2 q = abs(v) - vec2(l.w, m.x);
		return max(q.x, q.y);
	}
	return abs(v.x * m.z - v.y * m.y) - l.w;
}

void fragment() {
	vec2 p = (floor(UV * px_size / 2.0) + 0.5) * 2.0;
	float d = min(dist_to(light_a, more_a, p), dist_to(light_b, more_b, p));
	// 안 = 그대로, 가장자리 4px = 반만, 밖 = 다
	float k = d <= 0.0 ? 0.0 : (d <= 4.0 ? 0.5 : 1.0);
	COLOR = vec4(dim_col.rgb, dim_col.a * k);
}
