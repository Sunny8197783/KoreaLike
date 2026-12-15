// 길베 두루마리(M7, 루프 4f): 천을 풀어 나가는 앞머리. 코드가 펼쳐지는 동안 '이미 깔린 칸의 끝' c + m·S 에 그린다(소멸 때는 거꾸로 말려 들어온다).
// 원점 = 두루마리가 닿은 뒤쪽 모서리(중심선 위). 두루마리는 진행 방향으로 지름 D 만큼, 가로로 판정 폭 + 양끝 마구리.
// 구르는 이음매(볕 쪽에서 앞으로 넘어감) · 양끝 소용돌이 마구리 · 앞쪽 바닥 그림자.
import { stepOf, squareFrame, eachPx, C, frac } from "./gilbe_common.js";

const FPS = 20, N = 4;
export const meta = {
  name: "Gilbe cloth roll (M7)",
  desc: "The rolled bolt of gilbe cloth that unrolls along the line: a lit cylinder across the cloth width, a rolling seam, spiral end caps and a ground shadow.",
  tags: ["nk2", "zone", "weapon_white", "cloth", "loop", "directional"],
  size: [96, 96], origin: [48, 48], duration: N / FPS, loop: true, fps: FPS, bg: "dark",
  options: { w: 44, seed: 9 },
};

export const diam = (w) => Math.max(8, Math.min(15, Math.round(w * 0.2) + 2));
const reach = (w) => Math.hypot(diam(w) + 4, w / 2 + 5);
export function frame(o) { return squareFrame(reach(o.w)); }

export function draw(p, t, o) {
  const g = stepOf(o.angle || 0), R = reach(o.w) + 1, w = o.w, f = Math.round(t * FPS) % N;
  const D = diam(w) * g.m;                                 // 진행 방향 두께(부축 걸음 단위로 맞춤)
  const fwdShadow = g.ux * 0.6 + g.uy * 0.8 > 0.25;
  eachPx(p, g, R, (s, v) => {
    const e = (w / 2 + 1 - Math.abs(v)) / g.m;            // 두루마리는 천보다 양쪽 1px 넓다
    const i = s / g.m;                                     // 앞으로 몇 화소
    const nD = D / g.m;
    const shadowSide = v >= 0 ? g.plusShadow : g.minusShadow;
    if (i >= nD && i < nD + 1 && e >= -1 && fwdShadow) return C.K;
    if (i < 0 || i >= nD) return;
    if (e < -2) return;
    if (e < -1) return shadowSide ? C.K : undefined;
    if (e < 0) {                                          // 마구리(감긴 끝 면): 테 · 겹 · 가운데 심
      const mid = Math.abs(i + 0.5 - nD / 2);
      if (mid < 1) return C.D;
      if (i < 1 || i >= nD - 1) return C.D;
      return mid < 3 ? C.S : C.M;
    }
    // 원통 음영(뒤 → 앞): 천이 빠져나오는 뒤 골 · 뒤 비탈 · 볕 마루 · 몸 · 앞 그늘 · 앞 테
    let c;
    if (i < 1) c = C.D;
    else if (i < 2) c = C.S;
    else if (i < 3) c = C.H;
    else if (i < 4) c = C.W;
    else if (i < nD - 3) c = C.H;
    else if (i < nD - 2) c = C.M;
    else if (i < nD - 1) c = C.S;
    else c = C.D;
    // 감긴 겹: 몸 위로 겹 경계 두 줄이 프레임마다 앞으로 넘어간다(구르는 느낌). 볕 마루는 덮지 않는다.
    const span = nD - 5;
    for (const k0 of [0, 0.5]) {
      const seam = 4 + frac(f / N + k0) * span;
      if (Math.abs(i + 0.5 - seam) < 0.5 && c !== C.W && c !== C.D && e >= 1) c = c === C.H ? C.M : C.S;
    }
    // 축 방향 끝 1px 은 단(밝게) — 천 폭이 감겨 있음을 보인다
    if (e < 1 && c !== C.D) c = c === C.S ? C.M : C.W;
    return c;
  });
}
