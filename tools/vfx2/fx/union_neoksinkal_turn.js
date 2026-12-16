// 넋신칼 되돌아섬(결합 fx_turn, M7 재제작): 신칼 'U' 호의 큰 형. 사거리 끝(정점)에서
// 0f 정점 바깥에 큰 황백 별(여기가 사거리 끝) → 두 겹 호(바깥 금 테 · 붉은 몸 · 안쪽 한지 테)가 정점 바깥을 반 바퀴 넘게 감아 돌고
// 끝은 갈고리처럼 안으로 말린다 → 꼬리부터 한지빛으로 식으며 감긴 자리에서 오린 넋꽃 셋이 피어 떨어진다.
// 호 반경 = 판정 반경 o.r + 2(사다리). 줄(16 방향) = 나가던 방향. 원점 = 정점의 탄 중심. 10프레임 24fps.
// 6색: 먹 외곽 · 적 · 황 · 황백 · 한지 · 한지 그늘.
import { clamp, lerp, TAU } from "../../vendor/pixelfx/src/core/index.js";
import { C, Grid, flat, dirv, star, flower } from "./union_neoksinkal_lib.js";

const FPS = 24, N = 10;

export const meta = {
  name: "Neoksinkal turn (M7)",
  desc: "Boomerang turn at max range: a big hot star at the far point, a double-rimmed red U-arc wrapping the apex and hooking back, cooling to hanji from the tail while three cut-paper flowers bloom and fall.",
  tags: ["nk2", "return", "union", "one-shot"], size: [80, 80], origin: [40, 40], duration: N / FPS, loop: false, fps: FPS, bg: "dark",
  options: { r: 23, seed: 17, angle: 0 },
};

export function frame(o) {
  const H = Math.ceil(o.r + 2 + 10);
  return { size: [H * 2, H * 2], origin: [H, H] };
}

export function draw(p, t, o) {
  flat(p);
  const f = Math.floor(t * FPS + 1e-6);
  if (f >= N) return;
  const r = o.r, a = o.angle || 0, F = dirv(a);
  const g = new Grid();
  const RA = r + 2;
  const A0 = a - (110 * Math.PI) / 180, SPAN = (240 * Math.PI) / 180;
  const headU = [0.4, 0.75, 0.95, 1, 1, 1, 1, 1, 1, 1][f];
  const tailU = [0, 0, 0, 0.1, 0.28, 0.46, 0.62, 0.76, 0.87, 0.95][f];
  const W = clamp(r * 0.24, 4, 6.5);
  if (headU - tailU > 0.02) {
    const M = Math.ceil(SPAN * RA * 2.2);
    for (let i = 0; i <= M; i++) {
      const u = lerp(tailU, headU, i / M);
      const ang = A0 + SPAN * u;
      const curl = u > 0.86 ? (u - 0.86) / 0.14 : 0;
      const rad = RA - curl * curl * 6.5;
      const rel = (u - tailU) / Math.max(0.01, headU - tailU);
      const w = Math.max(1, (0.8 + W * Math.pow(rel, 0.85)) * (1 - curl * 0.7) * (f >= 6 ? 0.65 : 1));
      for (let k = 0; k < w; k += 0.5) {
        const rr = rad - k;
        const x = Math.cos(ang) * rr, y = Math.sin(ang) * rr;
        const outer = k < 0.9, inner = k > w - 1.0 && w >= 3;
        const hot = f <= 1 && rel > 0.7;
        let c;
        if (outer) c = hot ? C.YH : rel > 0.45 ? C.Y : rel > 0.2 ? C.R : C.H;
        else if (inner) c = rel > 0.35 ? C.H : C.HD;     // 안쪽 한지 테(백) — 바깥 금 테(적)와 두 겹
        else c = rel > 0.22 ? C.R : C.HD;
        g.set(x, y, c, k > 0.4);
      }
    }
  }
  // 정점 번쩍: 바깥 끝 큰 별(0f) → 작은 별(1f) → 꽃(2f)
  const fx = F[0] * (RA + 2), fy = F[1] * (RA + 2);
  if (f === 0) star(g, fx, fy, 5, C.YH, C.Y);
  else if (f === 1) star(g, fx, fy, 3, C.YH, C.Y);
  else if (f === 2) flower(g, fx, fy, 2);
  // 넋꽃 셋: 호가 감긴 자리(정점 양옆)에서 피어(3f~) 아래로 떨어지며 진다
  for (let i = 0; i < 3; i++) {
    const t0 = 3 + i;
    const k = f - t0;
    if (k < 0 || k > 4) continue;
    const ang = a + (i - 1) * 0.75;
    const R = RA + 3 + k * 0.8;
    const x = Math.cos(ang) * R, y = Math.sin(ang) * R + k * k * 0.6;
    flower(g, x, y, k < 2 ? 2 + (k % 2) : (k + i) % 2);
  }
  g.outline(C.OUT);
  g.despeckle();
  g.flush(p);
}
