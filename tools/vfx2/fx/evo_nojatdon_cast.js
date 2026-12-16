// 노잣돈 뿌리기(진화 M7, fx_cast): 지전 뿌리기와 같은 부채꼴 — 진화라 더 넓고(무구 각도 60° = 반각 30°) 두 겹이며 흰 빛 심.
// 0f 손끝 흰 여덟 갈래 별 + 흰 테 부채 면(던지는 폭 전체) → 1~5f 바깥 띠가 밀려나며 식고 그 뒤를 두 번째 띠가 따라감,
// 부채 양 끝 테두리 점선 → 종이 조각 여덟 장 + 작은 엽전 셋이 부채 안으로 퍼지며 뒤집히고 처지다 사라지고, 흰 엽전 반짝 셋.
// 원샷 11f @20fps. 16방향(진행 = 오른쪽 기준). 피벗 = 손(던지는 점). 6색: hk + hw 넷 + bk.
import { rand, ease, lerp } from "../../vendor/pixelfx/src/core/index.js";
import { C, grid, outline, blit, unrotate, evoBill, tinyCoin, twinkle } from "./evo_nojatdon_lib.js";

const FPS = 20, N = 11, R = 44;
const FAN = 0.52;                // 반각 30°(진화 각도 60°)

export const meta = {
  name: "Nojatdon cast (evo M7)", desc: "Evolved paper-money throw: an 8-ray white star and a white-rimmed fan sheet across the full 60° throw, two gust bands rolling out, fan edges dotted, eight bills and three strung coins tumbling out, white coin glints.",
  tags: ["nk2", "cast", "weapon_white", "paper", "evolution", "one-shot"], size: [R * 2, R * 2], origin: [R, R], duration: N / FPS, loop: false, fps: FPS, bg: "dark",
  options: { seed: 23 },
};

// [안, 밖, 몸, 바깥 테, 안쪽 테, 점선 간격]
const BAND_A = [[2, 18, C.YH, C.W, C.W, 0], [9, 24, C.YL, C.W, C.YH, 0], [19, 28, C.Y, C.YH, C.YM, 0],
  [25, 32, 0, C.YL, C.Y, 0], [31, 35, 0, C.Y, 0, 2], [35, 37, 0, C.YM, 0, 3]];
const BAND_B = [null, [3, 10, 0, C.W, C.YH, 0], [9, 17, 0, C.YH, C.YL, 0], [16, 22, 0, C.YL, C.Y, 0],
  [22, 26, 0, C.Y, 0, 2], [26, 29, 0, C.YM, 0, 3]];

function band(w, th, spec, half) {
  if (!spec) return;
  const [ri, ro, cb, co, cin, gap] = spec;
  for (let iy = -R; iy < R; iy++) for (let ix = -R; ix < R; ix++) {
    const x = ix + 0.5, y = iy + 0.5, rr = Math.hypot(x, y);
    if (rr < ri || rr > ro + 0.5) continue;
    let a = Math.atan2(y, x) - th;
    a = Math.atan2(Math.sin(a), Math.cos(a));
    const e = Math.abs(a) / half;
    if (e > 1) continue;
    const thick = (ro - ri) * (1 - 0.55 * e * e);
    if (rr < ro - thick) continue;
    if (gap && Math.floor(a * rr) % gap !== 0) continue;
    let c = rr > ro - 1 ? co : rr < ro - thick + 1 && cin ? cin : cb;
    if (e > 0.86 && c === C.W) c = C.YH;
    if (c) w.set(ix, iy, c);
  }
}

export function draw(p, t, o) {
  const th = o.angle || 0, seed = o.seed;
  unrotate(p);
  const f = Math.floor(t * FPS + 1e-6);
  if (f >= N) return;
  const dx = Math.cos(th), dy = Math.sin(th);
  const at = (rr, a) => [Math.cos(th + a) * rr, Math.sin(th + a) * rr];

  // ① 바람 띠 두 겹(뒤 띠가 앞 띠를 따라간다)
  const w = grid(R);
  if (f < BAND_A.length) band(w, th, BAND_A[f], FAN * (1 + f * 0.035));
  if (f < BAND_B.length) band(w, th, BAND_B[f], FAN * 0.9);

  // ② 종이 조각 여덟 + 꿴 엽전 셋(외곽선)
  const g = grid(R);
  const NB = 8;
  for (let k = 0; k < NB; k++) {
    const t0 = 0.03 + ((k * 5) % NB) * 0.016, u = (t - t0) / (N / FPS - t0 - 0.02);
    if (u < 0 || u >= 1) continue;
    const a = lerp(-FAN * 1.02, FAN * 1.02, (k + 0.5) / NB) + (rand(seed, k, 2) - 0.5) * 0.08;
    const reach = 14 + 20 * ((k * 0.618 + 0.25) % 1);
    const rr = 7 + reach * ease.outCubic(Math.min(1, u * 1.25));
    const sag = 7 * Math.max(0, u - 0.3) ** 1.5;
    const [x, y] = at(rr, a);
    const s = Math.cos((u * 3.4 + rand(seed, k, 4)) * Math.PI);
    const sz = (u < 0.6 ? 1 : 0.8) * lerp(0.9, 1.2, rand(seed, k, 6));
    if (u > 0.8 && (f + k) % 2) continue;
    evoBill(g, x, y + sag, th + a + (rand(seed, k, 5) - 0.5) * 1.4 + u * 2.4, 2.6 * sz, 1.7 * sz, s, 0, -1, 0, 0);
  }
  outline(g, C.OUT);
  const sc = g.c.slice();
  for (let k = 0; k < g.c.length; k++) {
    if (sc[k] || !w.c[k]) continue;
    const S = g.S, x = k % S;
    if (f >= 2 && ((x > 0 && sc[k - 1]) || (x < S - 1 && sc[k + 1]) || sc[k - S] || sc[k + S])) continue;
    g.c[k] = w.c[k];
  }
  // 작은 엽전 셋: 조각 사이로 돌며 날아가 처진다(외곽선 없이 띠 위에)
  for (let k = 0; k < 3; k++) {
    const t0 = 0.05 + k * 0.03, u = (t - t0) / (N / FPS - t0 - 0.05);
    if (u < 0 || u >= 1) continue;
    if (u > 0.8 && (f + k) % 2) continue;
    const a = [-0.55, 0.1, 0.62][k] * FAN;
    const rr = 6 + (18 + k * 5) * ease.outCubic(Math.min(1, u * 1.3));
    const [x, y] = at(rr, a);
    const spin = [0, 1, 2, 1][(f + k) % 4];
    tinyCoin(g, x, y + 6 * Math.max(0, u - 0.35) ** 1.5, spin, spin === 0 && u < 0.5);
  }
  // ③ 부채 테두리 점선(2~5f): 던지는 폭 양 끝 — 어디까지 퍼지는지
  if (f >= 2 && f <= 5) {
    for (const sgn of [-1, 1]) {
      for (let d = 7; d <= 36; d++) {
        if ((d + f) % 3) continue;
        if (d > 10 + f * 6) break;
        if (d < 7 + (f - 2) * 6) continue;
        const [x, y] = at(d, sgn * FAN * 1.06);
        g.under(Math.floor(x), Math.floor(y), f <= 3 ? C.YH : C.Y);
      }
    }
  }
  // ④ 손끝 별(0~2f): 흰 여덟 갈래 → 십자 → 점
  if (f <= 2) {
    const arm = [5, 3, 1][f];
    const hx = Math.round(dx * 2), hy = Math.round(dy * 2);
    for (let i = -arm; i <= arm; i++) {
      const c = Math.abs(i) <= 1 ? C.W : Math.abs(i) <= 3 ? C.YH : C.YL;
      g.set(hx + i, hy, c); g.set(hx, hy + i, c);
    }
    if (f === 0) for (let i = 1; i <= 3; i++) for (const [ax, ay] of [[1, 1], [-1, 1], [1, -1], [-1, -1]]) g.set(hx + ax * i, hy + ay * i, i === 1 ? C.W : C.YL);
  }
  // ⑤ 흰 엽전 반짝 셋: 부채 안에서 차례로
  for (let k = 0; k < 3; k++) {
    const tf = 3 + k * 2;
    if (f !== tf && f !== tf + 1) continue;
    const [x, y] = at(lerp(16, 30, rand(seed, k, 7)), [-0.5, 0.15, 0.6][k] * FAN);
    if (f === tf) twinkle(g, x, y, 2, false); else g.set(Math.floor(x), Math.floor(y), C.W);
  }
  blit(p, g);
}
