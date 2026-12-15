// 지전 뿌리기(M7, fx_cast): 손에서 노란 종이돈이 부채꼴로 확 흩어지는 순간.
// 0f 손끝 황백 별 + 부채꼴 두 겹 바람 호(던지는 폭) → 1~3f 호가 바깥으로 밀려나며 식고, 부채 양 끝 테두리 점선이 잠깐
// → 작은 종이 조각 여섯 장이 부채 안으로 퍼지며 뒤집히고 화면 아래로 살짝 처지다 사라지고, 엽전 반짝임이 두어 번.
// 원샷 9f @20fps. 16방향(진행 = 오른쪽 기준). 피벗 = 손(던지는 점). 6색: hk 외곽 + hw 다섯 단.
import { clamp, rand, ease, lerp } from "../../vendor/pixelfx/src/core/index.js";
import { C, grid, outline, blit, unrotate, bill, perfect } from "./jijeon_common.js";

const FPS = 20, N = 9, R = 34;
const FAN = 0.42;                // 부채 반각(rad) ≈ 24° — 무구 각도 40~55° 의 가운데

export const meta = {
  name: "Jijeon cast (M7)", desc: "Paper-money fan burst from the hand: hot star, two gust arcs sweeping out across the throw fan, fan edges dotted, six paper scraps tumbling out and settling, coin glints.",
  tags: ["nk2", "cast", "weapon_white", "paper", "one-shot"], size: [R * 2, R * 2], origin: [R, R], duration: N / FPS, loop: false, fps: FPS, bg: "dark",
  options: { seed: 21 },
};

export function draw(p, t, o) {
  const th = o.angle || 0, seed = o.seed;
  unrotate(p);
  const f = Math.floor(t * FPS + 1e-6);
  if (f >= N) return;
  const dx = Math.cos(th), dy = Math.sin(th), nx = -dy, ny = dx;
  const at = (rr, a) => [Math.cos(th + a) * rr, Math.sin(th + a) * rr];

  // ① 부채 바람(뜨거운 첫 프레임): 손 앞 부채꼴이 꽉 찬 황백 면으로 번쩍 → 띠가 되어 바깥으로 밀려나며 얇아지고 식는다.
  //    [안, 밖, 몸 색, 바깥 테 색, 안쪽 테 색, 구멍]
  const BAND = [[2, 15, C.YL, C.YH, C.YH, 0], [9, 19, C.YL, C.YH, C.Y, 0], [16, 23, C.Y, C.YL, C.YM, 0],
    [22, 25, 0, C.YL, C.Y, 0], [25, 27, 0, C.Y, 0, 2]];
  const w = grid(R);
  if (f < BAND.length) {
    const [ri, ro, cb, co, cin, gap] = BAND[f];
    const half = FAN * (1 + f * 0.04);
    for (let iy = -R; iy < R; iy++) for (let ix = -R; ix < R; ix++) {
      const x = ix + 0.5, y = iy + 0.5, rr = Math.hypot(x, y);
      if (rr < ri || rr > ro + 0.5) continue;
      let a = Math.atan2(y, x) - th;
      a = Math.atan2(Math.sin(a), Math.cos(a));
      const e = Math.abs(a) / half;                                   // 0 가운데 .. 1 끝
      if (e > 1) continue;
      const thick = (ro - ri) * (1 - 0.6 * e * e);                    // 끝으로 갈수록 가늘게
      if (rr < ro - thick) continue;
      if (gap && Math.floor(a * rr) % gap !== 0) continue;            // 식은 띠는 점선
      let c = rr > ro - 1 ? co : rr < ro - thick + 1 && cin ? cin : cb;
      if (e > 0.85 && c === C.YH) c = C.YL;
      if (c) w.set(ix, iy, c);
    }
  }
  // ② 종이 조각(외곽선 있음): 반경을 엇갈려 부채 안으로 퍼지며 감속, 뒤집힘, 화면 아래로 처짐
  const g = grid(R);
  const NB = 6;
  for (let k = 0; k < NB; k++) {
    const t0 = 0.02 + ((k * 4) % NB) * 0.02, u = (t - t0) / (N / FPS - t0 - 0.02);
    if (u < 0 || u >= 1) continue;
    const a = lerp(-FAN * 1.05, FAN * 1.05, (k + 0.5) / NB) + (rand(seed, k, 2) - 0.5) * 0.1;
    const reach = 12 + 17 * ((k * 0.618 + 0.3) % 1);
    const rr = 6 + reach * ease.outCubic(Math.min(1, u * 1.3));
    const sag = 6 * Math.max(0, u - 0.3) ** 1.5;
    const [x, y] = at(rr, a);
    const s = Math.cos((u * 3.2 + rand(seed, k, 4)) * Math.PI);
    const sz = (u < 0.6 ? 1 : 0.8) * lerp(0.85, 1.15, rand(seed, k, 6));
    if (u > 0.8 && (f + k) % 2) continue;                           // 끝: 깜빡이며 사라짐
    bill(g, x, y + sag, th + a + (rand(seed, k, 5) - 0.5) * 1.4 + u * 2.4, 2.4 * sz, 1.6 * sz, s, 0, -1, 0, 0);
  }
  outline(g, C.OUT);
  const sc = g.c.slice();
  for (let k = 0; k < g.c.length; k++) {
    if (sc[k] || !w.c[k]) continue;
    const S = g.S, x = k % S;
    if (f >= 2 && ((x > 0 && sc[k - 1]) || (x < S - 1 && sc[k + 1]) || sc[k - S] || sc[k + S])) continue;   // 식은 띠는 조각 둘레를 비켜 간다
    g.c[k] = w.c[k];
  }
  // ③ 부채 테두리 점선(1~3f): 손 근처에서 던지는 폭 양 끝으로 — 어디까지 퍼지는지
  if (f >= 2 && f <= 4) {
    for (const sgn of [-1, 1]) {
      for (let d = 6; d <= 28; d++) {
        if ((d + f) % 3) continue;
        if (d > 8 + f * 6) break;
        if (d < 6 + (f - 1) * 5) continue;
        const [x, y] = at(d, sgn * FAN * 1.08);
        g.under(Math.floor(x), Math.floor(y), f <= 2 ? C.YL : C.Y);
      }
    }
  }
  // ④ 손끝 별(0~2f): 황백 십자 → 작아짐
  if (f <= 2) {
    const arm = [4, 3, 1][f];
    const hx = Math.round(dx * 2), hy = Math.round(dy * 2);
    for (let i = -arm; i <= arm; i++) {
      const c = Math.abs(i) <= 1 ? C.YH : C.YL;
      g.set(hx + i, hy, c); g.set(hx, hy + i, c);
    }
    if (f === 0) for (const [ax, ay] of [[1, 1], [-1, 1], [1, -1], [-1, -1]]) g.set(hx + ax, hy + ay, C.YL);
  }
  // ⑤ 엽전 반짝임: 부채 안 두 곳에서 작은 십자가 한 번씩
  for (let k = 0; k < 2; k++) {
    const tf = 3 + k * 2;
    if (f !== tf && f !== tf + 1) continue;
    const [x, y] = at(lerp(14, 22, rand(seed, k, 7)), (k ? 1 : -1) * FAN * 0.45);
    const ix = Math.floor(x), iy = Math.floor(y), big = f === tf;
    g.set(ix, iy, C.YH);
    if (big) { g.set(ix + 1, iy, C.YL); g.set(ix - 1, iy, C.YL); g.set(ix, iy + 1, C.YL); g.set(ix, iy - 1, C.YL); }
  }
  blit(p, g);
}
