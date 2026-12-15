// 신칼 되돌아옴(M7): 사거리 끝(정점)에서 칼이 돌아 나오는 순간의 'U' 호.
// 0f 정점 바깥에 황백 번쩍(여기가 사거리 끝) → 붉은 호가 정점 바깥을 시계로 반 바퀴 넘게 감아 돌고(끝은 갈고리처럼 안으로 말림),
// 꼬리부터 식는다. 호 반경 = 판정 반경 o.r + 2(사다리).
// 줄(16 방향) = 나가던 방향. 원점 = 정점의 탄 중심. 8프레임 24fps.
import { clamp, lerp, rand, ease, TAU } from "../../vendor/pixelfx/src/core/index.js";
import { C, Grid, flat, dirv, star, chip } from "./sinkal_lib.js";

const FPS = 24, N = 8;

export const meta = {
  name: "Sinkal turn (M7)", desc: "Boomerang turn mark at max range: a hot glint at the far point, a red U-arc wrapping around the apex and hooking back, cooling from the tail.",
  tags: ["nk2", "return", "weapon_red", "one-shot"], size: [64, 64], origin: [32, 32], duration: N / FPS, loop: false, fps: FPS, bg: "dark",
  options: { r: 13, seed: 7, angle: 0 },
};

export function frame(o) {
  const H = Math.ceil(o.r + 2 + 9);
  return { size: [H * 2, H * 2], origin: [H, H] };
}

export function draw(p, t, o) {
  flat(p);
  const f = Math.floor(t * FPS + 1e-6);
  if (f >= N) return;
  const r = o.r, a = o.angle || 0, F = dirv(a), S = [-F[1], F[0]], seed = o.seed;
  const g = new Grid();
  const RA = r + 2;
  // 호: 각도 a−100° 에서 시작해 시계로 a+120° 까지 감는다(앞머리 = head). 끝 20° 는 반경이 줄어 안으로 말린다.
  const A0 = a - (100 * Math.PI) / 180, SPAN = (220 * Math.PI) / 180;
  const headU = [0.45, 0.8, 1, 1, 1, 1, 1, 1][f];
  const tailU = [0, 0, 0.12, 0.35, 0.58, 0.76, 0.88, 0.95][f];
  const W = clamp(r * 0.2, 2.4, 4.2);
  if (headU - tailU > 0.02) {
    const M = 60;
    for (let i = 0; i <= M; i++) {
      const u = lerp(tailU, headU, i / M);
      const ang = A0 + SPAN * u;
      const curl = u > 0.86 ? (u - 0.86) / 0.14 : 0;
      const rad = RA - curl * curl * 5.5;
      // 두께: 앞머리 근처가 굵고 꼬리·말린 끝은 가늘다
      const rel = (u - tailU) / Math.max(0.01, headU - tailU);
      const w = Math.max(1, (0.8 + W * Math.pow(rel, 0.9)) * (1 - curl * 0.75) * (f >= 5 ? 0.7 : 1));
      for (let k = 0; k < w; k += 0.5) {
        const rr = rad - k;
        const x = Math.cos(ang) * rr, y = Math.sin(ang) * rr;
        const outer = k < 0.9;
        const hot = f <= 1 && rel > 0.75;
        g.set(x, y, hot && outer ? C.YH : outer && rel > 0.5 ? C.Y : C.R, k > 0.4);
      }
    }
  }
  // 정점 번쩍: 바깥 끝
  const fx = F[0] * (RA + 1), fy = F[1] * (RA + 1);
  if (f === 0) star(g, fx, fy, 4, C.YH, C.Y);
  else if (f === 1) star(g, fx, fy, 2, C.Y, C.R);
  g.outline(C.OUT);
  g.despeckle();
  g.flush(p);
}
