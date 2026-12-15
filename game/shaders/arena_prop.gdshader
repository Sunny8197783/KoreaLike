shader_type canvas_item;
// 신령의 무대 둘레 소품(재설계 M6). 구동: vfx/arena_look.gd 의 ArenaRim(MultiMeshInstance2D, z −6) — 무대 하나의 그림을 아틀라스 한 장에 모아
// 소품 전부를 draw call 1번으로 그린다(소품마다 그림이 바뀌면 그리기가 끊겨 70번 남짓 되던 것). 인스턴스 자리는 무대가 열릴 때 한 번만 넣는다.
// 메시 = 0..1 사각형(UV 도 0..1), 인스턴스 변환이 그림 크기(px)로 늘린다.
// INSTANCE_CUSTOM(반정밀도 — 정수는 2048 까지 정확): x = 칸 번호(cell_rect·cell_tint), y = 난수 0..63 + 64·불 + 128·흔들림 px, z = 어둠(멀수록 0.45).
//  솟기: rise_k 0..1 동안 땅에서 솟는다(그림을 발 쪽으로 내려 아래를 자른다). 소품마다 조금씩 어긋난다.
//  흔들림: 위로 갈수록 크게, 정수 px(바닷말·깃발·꽃). 불꽃: 밝은 난색 픽셀만 주황으로 또렷이(평소 소품 prop_dim 과 같은 약속), 빛이 꺼지면 같이 꺼진다.
//  소품은 싸움보다 뒤다: 채도·명도를 낮춘다. 자홍·밝은 흰색은 쓰지 않는다.

uniform float rise_k = 0.0;
uniform float lit_k = 1.0;
uniform float fx_time = 0.0;
uniform float val_mul = 0.74;
uniform float sat_mul = 0.82;
uniform vec4 flame_col : source_color = vec4(1.0, 0.541, 0.227, 1.0);    // #ff8a3a
uniform vec4 flame_core : source_color = vec4(1.0, 0.831, 0.604, 1.0);   // #ffd49a
uniform vec4 cell_rect[24];                // 칸: 아틀라스 px (x, y, 너비, 높이)
uniform vec4 cell_tint[24];                // 칸: 색 곱(소품 정의의 tint)

varying flat vec4 v_rect;
varying flat vec3 v_tint;
varying flat vec3 v_prm;                   // 난수 0..1, 불 0/1, 흔들림 px

void vertex() {
	int ci = clamp(int(INSTANCE_CUSTOM.x + 0.5), 0, 23);
	v_rect = cell_rect[ci];
	v_tint = cell_tint[ci].rgb * INSTANCE_CUSTOM.z;
	float code = floor(INSTANCE_CUSTOM.y + 0.5);
	float sw = floor(code / 128.0);
	code -= sw * 128.0;
	float li = floor(code / 64.0);
	v_prm = vec3((code - li * 64.0) / 63.0, li, sw);
}

void fragment() {
	vec2 uv = UV;
	float rk = clamp(rise_k * 1.7 - v_prm.x * 0.7, 0.0, 1.0);
	float over = rk < 1.0 ? sin(rk * 3.1416) * 0.08 : 0.0;   // 살짝 올라섰다 앉는다
	float h = v_rect.w;
	uv.y -= floor((1.0 - rk - over * step(0.7, rk)) * h) / h;
	uv.x += floor(v_prm.z * (1.0 - uv.y) * sin(fx_time * 1.7 + v_prm.x * 6.2832 + uv.y * 3.5) + 0.5) / v_rect.z;
	vec4 tex = vec4(0.0);
	if (uv.y >= 0.0 && uv.y < 1.0 && uv.x >= 0.0 && uv.x < 1.0 && rk > 0.0) tex = texture(TEXTURE, (v_rect.xy + uv * v_rect.zw) * TEXTURE_PIXEL_SIZE);
	vec3 c = tex.rgb * v_tint;
	float l = dot(tex.rgb, vec3(0.299, 0.587, 0.114));
	if (v_prm.y > 0.5 && l > 0.66 && (tex.r - tex.b) > 0.22) {
		float fl = 0.86 + 0.14 * sin(fx_time * 11.0 + v_prm.x * 40.0);
		c = (l > 0.90 ? flame_core.rgb : flame_col.rgb) * mix(vec3(1.0), v_tint, 0.6) * fl;
		if (lit_k < 0.7) c = vec3(0.16, 0.13, 0.15);        // 꺼진 심지
	} else {
		c = mix(vec3(dot(c, vec3(0.299, 0.587, 0.114))), c, sat_mul) * val_mul;
	}
	COLOR = vec4(c * mix(0.45, 1.0, lit_k), tex.a);
}
