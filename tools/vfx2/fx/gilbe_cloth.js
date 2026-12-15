// 길베 천 한 칸(M7, 루프): 깔린 흰 무명천의 한 칸. 코드가 c + k·S(k = 0..n-1, S = 방향의 정수 걸음)에 이어 붙여 판정 길이를 채운다.
// 폭 o.w = 실제 판정 폭(px, 크기 사다리). 원점 = 칸의 시작 모서리(천 중심선 위). 16 방향.
// 무늬: 볕 받은 가장자리 · 접어 박은 단과 바늘땀 · 칸마다 가운데가 처진 활 모양 접힘 주름(마루 순백, 골 갈색) · 바닥 그림자.
// 살랑임: 주름과 가장자리 물결이 0.8초에 한 칸씩 바깥(진행 방향)으로 흐른다 — 무늬 주기 = 칸 길이라서 이어진 천 전체가 한 물결로 움직인다.
import { stepOf, squareFrame, eachPx, clothPx, SEG, FPS, TLOOP } from "./gilbe_common.js";

export const meta = {
  name: "Gilbe cloth panel (M7)",
  desc: "One tileable panel of the long white cotton gilbe cloth: sunlit hem with stitches, bowed accordion folds drifting outward, a ground shadow on the lower edge.",
  tags: ["nk2", "zone", "weapon_white", "cloth", "loop", "directional"],
  size: [96, 96], origin: [48, 48], duration: TLOOP, loop: true, fps: FPS, bg: "dark",
  options: { w: 44, seed: 3 },
};

export const reach = (w) => Math.hypot(SEG + 1, w / 2 + 3);
export function frame(o) { return squareFrame(reach(o.w)); }

export function draw(p, t, o) {
  const g = stepOf(o.angle || 0), R = reach(o.w) + 1;
  const tt = Math.round(t * FPS) / FPS;
  eachPx(p, g, R, (s, v) => {
    if (s < 0 || s >= g.L) return;
    return clothPx(g, s, v, o.w, tt);
  });
}
