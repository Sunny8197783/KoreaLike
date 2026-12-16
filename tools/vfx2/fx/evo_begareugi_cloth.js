// 베가르기 천 한 칸(M7, 루프): 길베 천 칸(gilbe_cloth.js)의 진화형. 코드가 c + k·S(k = 0..n-1)에 이어 붙여 판정 길이를 채운다.
// 폭 o.w = 실제 판정 폭(px, 크기 사다리 49..72 — evo width 1.68u × √도량). 원점 = 칸의 시작 모서리(천 중심선 위). 16 방향.
// 길베와 같은 흰 무명천 + 금실 단 · 천 한가운데가 갈라진 틈(속에서 흰 심·금빛이 흘러 나감) · 틈을 건너다 끊긴 올.
import { stepOf, squareFrame, eachPx, evoClothPx, SEG, FPS, TLOOP } from "./evo_begareugi_lib.js";

export const meta = {
  name: "Begareugi cloth panel (M7 evo)",
  desc: "Evolved gilbe cloth panel: white cotton with a gold-thread hem, split down the middle by a glowing gold tear whose white core pulses outward.",
  tags: ["nk2", "zone", "weapon_white", "cloth", "loop", "directional", "evolution"],
  size: [96, 96], origin: [48, 48], duration: TLOOP, loop: true, fps: FPS, bg: "dark",
  options: { w: 54, seed: 3 },
};

export const reach = (w) => Math.hypot(SEG + 1, w / 2 + 3);
export function frame(o) { return squareFrame(reach(o.w)); }

export function draw(p, t, o) {
  const g = stepOf(o.angle || 0), R = reach(o.w) + 1;
  const tt = Math.round(t * FPS) / FPS;
  eachPx(p, g, R, (s, v) => {
    if (s < 0 || s >= g.L) return;
    return evoClothPx(g, s, v, o.w, tt);
  });
}
