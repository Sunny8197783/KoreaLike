// 베가르기 두루마리(M7, 루프 4f): 천을 풀어 나가는 앞머리(gilbe_roll.js 진화형). 원점 = 두루마리가 닿은 뒤쪽 모서리(중심선 위).
// 볕 받은 원통 + 구르는 이음매 + 양끝 금 마구리(금 원판, 짙은 금 테, 흰 심) + 두루마리 양끝에 감긴 금실 띠 + 앞쪽 바닥 그림자.
import { stepOf, squareFrame, eachPx, C, frac } from "./evo_begareugi_lib.js";

const FPS = 20, N = 4;
export const meta = {
  name: "Begareugi cloth roll (M7 evo)",
  desc: "The rolled bolt of begareugi cloth unrolling along the line: lit cylinder, rolling seam, gold spiral end caps and gold hem bands wound at both ends.",
  tags: ["nk2", "zone", "weapon_white", "cloth", "loop", "directional", "evolution"],
  size: [96, 96], origin: [48, 48], duration: N / FPS, loop: true, fps: FPS, bg: "dark",
  options: { w: 54, seed: 9 },
};

export const diam = (w) => Math.max(10, Math.min(17, Math.round(w * 0.22) + 3));
const reach = (w) => Math.hypot(diam(w) + 4, w / 2 + 5);
export function frame(o) { return squareFrame(reach(o.w)); }

export function draw(p, t, o) {
  const g = stepOf(o.angle || 0), R = reach(o.w) + 1, w = o.w, f = Math.round(t * FPS) % N;
  const D = diam(w) * g.m;
  const fwdShadow = g.ux * 0.6 + g.uy * 0.8 > 0.25;
  eachPx(p, g, R, (s, v) => {
    const e = (w / 2 + 1 - Math.abs(v)) / g.m;
    const i = s / g.m, nD = D / g.m;
    const shadowSide = v >= 0 ? g.plusShadow : g.minusShadow;
    if (i >= nD && i < nD + 1 && e >= -1 && fwdShadow) return C.K;
    if (i < 0 || i >= nD) return;
    if (e < -2) return;
    if (e < -1) return shadowSide ? C.K : undefined;
    if (e < 0) {                                          // 마구리: 짙은 금 테 · 금 겹 · 흰 심
      const mid = Math.abs(i + 0.5 - nD / 2);
      if (i < 1 || i >= nD - 1) return C.A;
      if (mid < 1) return C.W;
      return mid < 2.5 ? C.A : C.Y;
    }
    let c;
    if (i < 1) c = C.A;
    else if (i < 2) c = C.S;
    else if (i < 3) c = C.H;
    else if (i < 4) c = C.W;
    else if (i < nD - 3) c = C.H;
    else if (i < nD - 2) c = C.S;
    else if (i < nD - 1) c = C.S;
    else c = C.A;
    const span = nD - 5;
    for (const k0 of [0, 0.5]) {
      const seam = 4 + frac(f / N + k0) * span;
      if (Math.abs(i + 0.5 - seam) < 0.5 && c === C.H && e >= 3) c = C.S;
    }
    // 양끝 금실 띠(감긴 단): 끝 1px 금 테, 2..3px 금 띠(원통 음영 따라 금/짙은 금)
    if (e < 1 && c !== C.A) c = c === C.W ? C.W : C.Y;
    else if (e >= 1.5 && e < 3) c = (c === C.W || c === C.H) ? C.Y : C.A;
    return c;
  });
}
