// 일월명두 빛 적중(M7 진화): 빛 밧줄에 꿰뚫린 귀신 자리에 '해 도장'이 찍힌다. 원샷 7f, 1배, 피벗 = 맞은 자리(몸 가운데).
// 명두 적중(금 테 흰 덩이 + 십자 + 두 겹 고리)의 큰 형 — 가운데가 붉은 해(日)라 명두와 한눈에 구별된다.
// 흰 빛줄기 위에 겹쳐도 보이게 놋쇠 그늘 1px 받침(f0~2).
// f0 금 테 두른 흰 덩이 + 여덟 빛살 · f1 붉은 해 + 겹 금 고리 + 고리 밖 빛살 · f2 고리가 넓어지며 끊기고 해가 작아진다
// f3~6 끊긴 고리가 식고 어둠이 타서 빛 티끌로 위로 오른다.
// 6색: #6a4a12 #a97c1b #e8b931 #fff1b8 #f2ece0 #c8322d.
import { rand, TAU } from "../../vendor/pixelfx/src/core/index.js";
import { C } from "./evo_irwol_myeongdu_lib.js";

const FPS = 20, N = 7, END = N / FPS;
export const meta = {
  name: "Irwol Myeongdu light hit (M7 evolution)",
  desc: "A sun seal stamped on each ghost the evolved beam pierces: a gold-rimmed white blot with eight rays, then a red sun inside a double gold ring with rays outside it, the ring widening into broken arcs while burnt darkness rises as light motes. Brass ink keeps it readable on top of the beam.",
  tags: ["nk2", "impact", "weapon_white", "light", "one-shot", "evolution"], size: [44, 52], origin: [22, 28], duration: END, loop: false, fps: FPS, bg: "dark",
  options: { seed: 6 },
};

function colorAt(x, y, f) {
  const d = Math.hypot(x, y), ax = Math.abs(x), ay = Math.abs(y);
  const g = Math.atan2(y, x) / TAU;
  const card = ax < 0.5 || ay < 0.5, diag = Math.abs(ax - ay) < 0.5;
  if (f === 0) {
    if (d < 3.6) return C.W;
    if (d < 5) return C.YH;
    if (d < 6.2) return C.Y;
    if (card && Math.max(ax, ay) <= 13) return Math.max(ax, ay) < 9 ? C.YH : C.Y;
    if (diag && ax <= 8) return ax < 6 ? C.YH : C.Y;
    return;
  }
  if (f === 1) {
    if (d < 3.2) return (Math.round(x) === -1 && Math.round(y) === -1) ? C.YH : C.R;
    if (d < 4.4) return C.Y;
    if (d > 8.9 && d < 10.1) return Math.floor((g + 1 / 32) * 16) % 2 ? C.YH : C.Y;
    if (card && Math.max(ax, ay) >= 11 && Math.max(ax, ay) <= 16) return Math.max(ax, ay) < 13 ? C.W : C.Y;
    if (diag && ax >= 8 && ax <= 11) return C.Y;
    return;
  }
  if (f === 2) {
    if (d < 2.2) return C.R;
    if (d < 3.2) return C.Y;
    if (d > 12.4 && d < 13.6 && Math.floor(g * 16 + 0.5) % 4 !== 3) return C.Y;
    return;
  }
  if (f === 3) {
    if (d < 1.6) return C.Y;
    if (d > 14.4 && d < 15.6 && Math.floor(g * 16 + 0.8) % 2 === 0) return C.Y;
    return;
  }
  if (f === 4) {
    if (d > 15.4 && d < 16.6 && Math.floor(g * 16 + 1.1) % 3 === 0) return C.GD;
    return;
  }
  if (f === 5) {
    if (d > 16.4 && d < 17.6 && Math.floor(g * 16 + 1.4) % 4 === 0) return C.D;
  }
}

export function draw(p, t, o) {
  if (t >= END - 1e-6) return;
  const f = Math.floor(t * FPS + 1e-6);
  const seed = o.seed || 6;
  p.shade(-22, -28, 22, 24, (x0, y0) => {
    const x = x0 - 0.5, y = y0 - 0.5;
    const c = colorAt(x, y, f);
    if (c) return c;
    const d = Math.hypot(x, y);
    if (f === 1 && d > 4.4 && d < 9) return;               // 고리 사이는 비워 둔다(과녁처럼 꽉 차지 않게)
    if (f === 2 && d > 3.2 && d < 12) return;
    if (f <= 2) for (const [ex, ey] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) if (colorAt(x + ex, y + ey, f)) return C.D;
  });
  // 오르는 빛 티끌
  if (f >= 1) for (let i = 0; i < 10; i++) {
    const a = rand(seed, i, 1) * TAU, r0 = 5 + rand(seed, i, 2) * 6;
    const age = f - 1 - rand(seed, i, 5) * 1.5;
    if (age < 0) continue;
    if (f >= 5 && i % 2) continue;
    const x = Math.round(Math.cos(a) * (r0 + age * 1.5) + Math.sin(i + f * 0.9) * 0.6);
    const y = Math.round(Math.sin(a) * r0 * 0.6 - age * (2.4 + rand(seed, i, 3) * 1.5) - 2);
    const c = age < 1.2 ? C.W : age < 2.4 ? C.YH : age < 3.6 ? C.Y : C.GD;
    p.px(x, y, c);
    if (age < 1.5 && i < 4) p.px(x, y + 1, C.Y);
  }
}
