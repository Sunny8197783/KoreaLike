shader_type canvas_item;
// 위협 층(예고·위험 장판, CanvasLayer K.THREAT_LAYER = 7) 무당 몸 구멍 — 재설계 M1 반복 2(docs/redesign/04 §1 위계 "무당 > 위협").
// 후처리 뒤에 그리는 자홍 채움·해칭이 무당 몸 위에 얹혀 무당이 자홍으로 물들던 것을 막는다: 무당 몸 셀(아틀라스 알파 > 0.5)
// 픽셀에서만 위협 층 픽셀을 버린다 → 몸은 월드(시간대 보정 그대로) 색, 그 둘레 금 테·먹 외곽은 PLAYER_ECHO_LAYER(8), 적 탄은 9.
// 구동: vfx/threat_layer.gd sync_hole() (렌더 전용, 바뀔 때만 유니폼 전송). cell_size = 0 이면 구멍 없음.
// 무당 셰이더(actor_pixel)의 정수 스쿼시·기울기(≤ 2px)는 따르지 않는다 — 그 차이는 바깥 2px 금 테·먹 외곽이 덮는다.

uniform sampler2D body_tex : filter_nearest;
uniform vec2 body_tl = vec2(0.0);       // 몸 셀 왼쪽 위(월드 px, 정수)
uniform vec2 cell_origin = vec2(0.0);   // 아틀라스 안 셀 위치(px)
uniform vec2 cell_size = vec2(0.0);     // 셀 크기(px). 0 = 끔
uniform float flip = 0.0;               // 1 = 서쪽(좌우 반전)

varying vec2 wpos;

void vertex() {
	wpos = VERTEX;                      // 그리기 노드는 follow_viewport 층의 원점 → 로컬 = 월드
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
