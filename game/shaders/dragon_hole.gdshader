shader_type canvas_item;
// 흑룡 위협 층(7)·흰 용 층(6) 무당 몸 구멍 — 재설계 M4 반복 2(vfx/dragon_renderer.gd 전용).
// shaders/threat_hole.gdshader 와 같은 일(무당 몸 셀 픽셀에서 이 층 픽셀을 버림 → 무당이 늘 위)인데, 위치를 MODEL_MATRIX 로 구한다:
// 흑룡은 갈기 빛·균열·흰 용 몸을 캐시 메시 + 변환(draw_mesh / canvas_item_add_mesh)으로 그려서, VERTEX(메시 로컬)만 쓰면
// 구멍이 엉뚱한 자리에 생기고 균열이 무당 몸 위로 그려졌다. 삼각형 배열(변환 없음)에는 MODEL_MATRIX = 항등이라 결과가 같다.
// 구동: vfx/threat_layer.gd sync_hole() (유니폼 이름·뜻이 threat_hole 과 같다). cell_size = 0 이면 구멍 없음.

uniform sampler2D body_tex : filter_nearest;
uniform vec2 body_tl = vec2(0.0);       // 몸 셀 왼쪽 위(월드 px, 정수)
uniform vec2 cell_origin = vec2(0.0);   // 아틀라스 안 셀 위치(px)
uniform vec2 cell_size = vec2(0.0);     // 셀 크기(px). 0 = 끔
uniform float flip = 0.0;               // 1 = 서쪽(좌우 반전)

varying vec2 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;   // follow_viewport 층의 그리기 노드 원점 = 월드 원점
}

void fragment() {
	vec4 c = COLOR;
	vec2 lp = floor(wpos - body_tl);
	if (lp.x >= 0.0 && lp.y >= 0.0 && lp.x < cell_size.x && lp.y < cell_size.y) {
		if (flip > 0.5) {
			lp.x = cell_size.x - 1.0 - lp.x;
		}
		if (texelFetch(body_tex, ivec2(cell_origin + lp), 0).a > 0.5) {
			c.a = 0.0;
		}
	}
	COLOR = c;
}
