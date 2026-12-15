// 길베 천 칸이 깔리는 순간(M7, 원샷 4f — 코드가 칸마다 시각을 늦춰 그린다). 원점·방향·폭은 gilbe_cloth 와 같다.
//  f0 : 예고 — 천이 닿을 칸의 두 가장자리만 순백 1px(아직 두루마리가 오지 않은 칸도 이것으로 판정 길이 전체가 첫 프레임에 보인다)
//  f1 : 떨어지는 천 — 칸 전체가 순백, 그림자가 2px 떠 있다(강한 첫 프레임)
//  f2 : 내려앉음 — 밝은 면에 단·바늘땀, 그림자 1px
//  f3 : 주름이 잡힘(루프 0f 와 같은 그림) → 이후 코드가 gilbe_cloth 루프로 넘긴다
import { stepOf, eachPx, clothPx, C } from "./gilbe_common.js";
import { reach, frame } from "./gilbe_cloth.js";

const FPS = 20, N = 4;
export const meta = {
  name: "Gilbe cloth panel lay-down (M7)",
  desc: "A gilbe cloth panel being laid: edge preview lines, a pure white drop with a lifted shadow, settling hem, then the folds set in.",
  tags: ["nk2", "zone", "weapon_white", "cloth", "one-shot", "directional"],
  size: [96, 96], origin: [48, 48], duration: N / FPS, loop: false, fps: FPS, bg: "dark",
  options: { w: 44, seed: 3 },
};
export { frame };

export function draw(p, t, o) {
  const f = Math.round(t * FPS);
  if (f >= N) return;
  const g = stepOf(o.angle || 0), R = reach(o.w) + 1, w = o.w;
  eachPx(p, g, R, (s, v) => {
    if (s < 0 || s >= g.L) return;
    if (f === 0) {
      const e = (w / 2 - Math.abs(v)) / g.m;
      return e >= 0 && e < 1 ? C.W : undefined;
    }
    if (f === 1) return clothPx(g, s, v, w, 0, { hot: true, still: true, lift: 2 });
    if (f === 2) return clothPx(g, s, v, w, 0, { flat: true, still: true });
    return clothPx(g, s, v, w, 0);
  });
}
