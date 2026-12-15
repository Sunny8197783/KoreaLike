// 명두 빛 적중(M7): 빛줄기에 꿰뚫린 귀신 자리(빛줄기 위 맞은 귀신·끝·반사 연쇄 고리)에서 타오르는 빛. 원샷 7f, 1배, 피벗 = 맞은 자리(몸 가운데).
// 흰 빛줄기 위에 겹쳐도 보이게 금 고리 + 놋쇠 그늘 1px 받침(f0~2).
// f0 금 테 두른 흰 빛 덩이 + 십자 빛살 · f1 두 겹 금 고리가 터지고 가운데 십자 별 · f2 고리가 넓어지며 끊긴다
// f3~6 끊긴 고리가 식고 빛 티끌이 위로 오른다(어둠이 타서 날아감).
// 6색: #6a4a12 #a97c1b #e8b931 #f5d66b #fff1b8 #f2ece0.
import { rand, TAU } from "../../vendor/pixelfx/src/core/index.js";
import { C } from "./myeongdu_common.js";

const FPS = 20, N = 7, END = N / FPS;
export const meta = {
  name: "Myeongdu light hit (M7)",
  desc: "Where the mirror's light pierces a ghost: a gold-rimmed white blot with a cross of rays, a bursting double gold ring with a four-point star, the ring widening into broken arcs while burnt darkness drifts upward as gold motes. Brass-shadow ink keeps it readable on top of the white beam.",
  tags: ["nk2", "impact", "weapon_white", "light", "one-shot"], size: [40, 46], origin: [20, 24], duration: END, loop: false, fps: FPS, bg: "dark",
  options: { seed: 4 },
};

function colorAt(x, y, f) {
  const d = Math.hypot(x, y), ax = Math.abs(x), ay = Math.abs(y);
  const g = Math.atan2(y, x) / TAU;
  if (f === 0) {
    if (d < 3.2) return C.W;
    if (d < 4.6) return C.YH;
    if (d < 5.8) return C.Y;
    if ((ax < 0.5 || ay < 0.5) && Math.max(ax, ay) <= 11) return Math.max(ax, ay) < 8 ? C.YH : C.Y;
    return;
  }
  if (f === 1) {
    if (d < 2.2) return C.W;
    if ((ax < 0.5 || ay < 0.5) && Math.max(ax, ay) <= 14 && Math.max(ax, ay) >= 8.4) return Math.max(ax, ay) < 11 ? C.YH : C.Y;   // 해 빛살(고리 밖으로만)
    if (d < 3.6 && d >= 2.2) return C.YH;
    if (d > 7.2 && d < 8.4) return Math.floor((g + 0.125) * 8) % 2 ? C.YL : C.Y;
    return;
  }
  if (f === 2) {
    if (d < 1.6) return C.YH;
    if (d > 10.4 && d < 11.6 && Math.floor(g * 16 + 0.5) % 4 !== 3) return C.Y;
    return;
  }
  if (f === 3) {
    if (d > 12.4 && d < 13.6 && Math.floor(g * 16 + 0.8) % 2 === 0) return C.GD;
    return;
  }
  if (f === 4) {
    if (d > 13.4 && d < 14.6 && Math.floor(g * 16 + 1.1) % 4 === 0) return C.D;
  }
}

export function draw(p, t, o) {
  if (t >= END - 1e-6) return;
  const f = Math.floor(t * FPS + 1e-6);
  const seed = o.seed || 4;
  p.shade(-20, -24, 20, 22, (x0, y0) => {
    const x = x0 - 0.5, y = y0 - 0.5;                 // 가운데 = 화소 중심
    const c = colorAt(x, y, f);
    if (c) return c;
    // 받침: 바깥쪽에만(고리 안쪽은 비워 두어 바퀴·과녁처럼 보이지 않게)
    const d = Math.hypot(x, y);
    if (f === 1 && d < 8.4) return;
    if (f === 2 && d < 10) return;
    if (f <= 2) for (const [ex, ey] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) if (colorAt(x + ex, y + ey, f)) return C.D;
  });
  // 오르는 빛 티끌
  if (f >= 1) for (let i = 0; i < 8; i++) {
    const a = rand(seed, i, 1) * TAU, r0 = 4 + rand(seed, i, 2) * 5;
    const age = f - 1 - rand(seed, i, 5) * 1.5;
    if (age < 0) continue;
    if (f >= 5 && i % 2) continue;
    const x = Math.round(Math.cos(a) * (r0 + age * 1.4) + Math.sin(i + f * 0.9) * 0.6);
    const y = Math.round(Math.sin(a) * r0 * 0.6 - age * (2.2 + rand(seed, i, 3) * 1.4) - 2);
    const c = age < 1.2 ? C.W : age < 2.4 ? C.YH : age < 3.6 ? C.YL : C.Y;
    p.px(x, y, c);
    if (age < 1.5 && i < 3) p.px(x, y + 1, C.Y);
  }
}
