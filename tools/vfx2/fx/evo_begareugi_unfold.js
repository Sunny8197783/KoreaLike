// 베가르기 천 칸이 깔리는 순간(M7, 원샷 4f — 코드가 칸마다 시각을 늦춰 그린다). 원점·방향·폭은 evo_begareugi_cloth 와 같다.
//  f0 : 예고 — 칸의 두 가장자리 금 1px + 가를 자리 가운데 순백 1px(판정 길이·폭 전체가 첫 프레임에 보인다)
//  f1 : 떨어지는 천 — 칸 전체 순백 + 금 테·금 가운데 줄, 그림자 2px 떠 있음(강한 첫 프레임)
//  f2 : 내려앉음 — 금실 단, 가운데는 아직 접힌 줄(안 갈라짐)
//  f3 : 갈라짐 — 틈이 반쯤 열리며 금빛(루프 0f 직전)
import { stepOf, eachPx, evoClothPx, C } from "./evo_begareugi_lib.js";
import { reach, frame } from "./evo_begareugi_cloth.js";

const FPS = 20, N = 4;
export const meta = {
  name: "Begareugi cloth lay-down (M7 evo)",
  desc: "A begareugi cloth panel being laid: gold edge and white centre preview lines, a white drop with gold rim, the gold hem settles, then the middle splits open.",
  tags: ["nk2", "zone", "weapon_white", "cloth", "one-shot", "directional", "evolution"],
  size: [96, 96], origin: [48, 48], duration: N / FPS, loop: false, fps: FPS, bg: "dark",
  options: { w: 54, seed: 3 },
};
export { frame };

export function draw(p, t, o) {
  const f = Math.round(t * FPS);
  if (f >= N) return;
  const g = stepOf(o.angle || 0), R = reach(o.w) + 1, w = o.w;
  eachPx(p, g, R, (s, v) => {
    if (s < 0 || s >= g.L) return;
    if (f === 0) {
      const e = (w / 2 - Math.abs(v)) / g.m, a = Math.abs(v) / g.m;
      if (e >= 0 && e < 1) return C.Y;
      if (a < 1) return C.W;
      return;
    }
    if (f === 1) return evoClothPx(g, s, v, w, 0, { hot: true, still: true, lift: 2 });
    if (f === 2) return evoClothPx(g, s, v, w, 0, { flat: true, still: true, open: 0 });
    return evoClothPx(g, s, v, w, 0, { open: 0.55 });
  });
}
