// 지전 맞음(M7, fx_hit): 종이돈이 잡귀에 닿으면 '팅' — 엽전 하나가 번쩍 튀어 오르며 돌고, 종이가 네 조각으로 찢겨 흩날린다.
// 0f 황백 네 갈래 빛 + 엽전(둥근 몸·네모 구멍) → 1~4f 엽전이 위로 튀며 옆으로 돌고(납작해짐), 조각은 바깥으로 튀었다 처짐
// → 5~7f 엽전 끝 반짝 후 사라짐, 조각 깜빡이며 끝. 원샷 8f @20fps. 피벗 = 맞은 자리. 6색: hk 외곽 + hw 다섯 단.
import { rand, ease, lerp } from "../../vendor/pixelfx/src/core/index.js";
import { C, grid, outline, blit, unrotate, bill } from "./jijeon_common.js";

const FPS = 20, N = 8, R = 22;   // 최종 감사: 붙은 잡귀에 꽂힌 Lv1 지전이 '금 부스러기'로만 보였다 → 엽전·종이 조각을 한 단 크게

export const meta = {
  name: "Jijeon hit (M7)", desc: "Coin 'ting': a square-holed brass coin flashes and pops up spinning over a four-ray glint while the paper bill tears into four scraps that fly out and flutter down.",
  tags: ["nk2", "impact", "weapon_white", "paper", "one-shot"], size: [R * 2, R * 2], origin: [R, R], duration: N / FPS, loop: false, fps: FPS, bg: "dark",
  options: { seed: 5 },
};

function coin(g, cx, cy, rad, cs, hot) {
  const rx = Math.max(0.6, rad * Math.abs(cs)), hs = Math.max(1.1, rad * 0.25);
  for (let iy = Math.floor(cy - rad - 1); iy <= cy + rad + 1; iy++) for (let ix = Math.floor(cx - rad - 1); ix <= cx + rad + 1; ix++) {
    const x = ix + 0.5 - cx, y = iy + 0.5 - cy;
    const e = (x / rx) ** 2 + (y / rad) ** 2;
    if (e > 1) continue;
    let c = hot ? C.YH : C.YL;
    if (x / rx + y / rad > 0.75) c = hot ? C.YL : C.Y;              // 오른아래 그늘
    else if (x / rx + y / rad < -0.85 && !hot) c = C.YH;             // 왼위 빛
    if (Math.abs(cs) > 0.45 && Math.abs(x) < hs * Math.abs(cs) + 0.2 && Math.abs(y) < hs) c = C.YD;   // 네모 구멍
    else if (Math.abs(cs) > 0.6 && e > 0.55 && e < 0.85 && !hot) c = c === C.YH ? C.YL : C.YM;          // 테 안쪽 두렁
    g.set(ix, iy, c);
  }
}

export function draw(p, t, o) {
  const seed = o.seed;
  unrotate(p);
  const f = Math.floor(t * FPS + 1e-6);
  if (f >= N) return;
  const g = grid(R);
  // ① 찢긴 종이 조각 넷: 대각선 바깥으로 튀고(감속) 아래로 처지며 뒤집힘
  for (let k = 0; k < 4; k++) {
    const t0 = 0.02 + k * 0.012, u = (t - t0) / (N / FPS - t0);
    if (u < 0 || u >= 1) continue;
    if (u > 0.75 && (f + k) % 2) continue;
    const a = [0.35, Math.PI - 0.35, Math.PI + 0.45, -0.45][k] + (rand(seed, k, 1) - 0.5) * 0.3;
    const rr = 4 + lerp(10, 15, rand(seed, k, 2)) * ease.outCubic(Math.min(1, u * 1.6));
    const x = Math.cos(a) * rr, y = Math.sin(a) * rr * 0.8 + 9 * Math.max(0, u - 0.3) ** 1.6;
    const s = Math.cos((u * 3 + k * 0.4) * Math.PI), sz = u < 0.5 ? 1 : 0.8;
    bill(g, x, y, a + u * 3, 3.3 * sz, 2.1 * sz, s, 0, -1, 0, 0);
  }
  // ② 엽전: 0f 제자리 번쩍(크게) → 튀어 오르며 옆으로 돈다 → 5f 끝 반짝 → 사라짐
  if (f <= 5) {
    const lift = [0, 3, 5, 7, 7, 7][f];
    const cs = [1, 1, 0.5, 0.3, 0.6, 1][f];
    const rad = [6.6, 5.6, 5.6, 5.6, 5.2, 4.4][f];
    coin(g, 0, -lift, rad, cs, f === 0);
  }
  outline(g, C.OUT);
  // ③ 네 갈래 빛(엽전 뒤): 0f 길게 → 1f 짧게 → 2f 점
  if (f <= 2) {
    const L = [11, 7, 3][f];
    for (let i = 1; i <= L; i++) {
      const c = i <= L * 0.5 ? C.YH : C.YL;
      for (const [ax, ay] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) g.under(ax * (i + 5), ay * (i + 5), c);
      if (f === 0 && i <= 4) for (const [ax, ay] of [[1, 1], [-1, 1], [1, -1], [-1, -1]]) g.under(ax * (i + 3), ay * (i + 3), C.YL);
    }
  }
  // ④ 엽전 끝 반짝(5~6f): 엽전 왼위 모서리의 작은 십자
  if (f === 5 || f === 6) {
    const x = -4, y = -7 - 5, big = f === 5;
    g.set(x, y, C.YH);
    if (big) for (const [ax, ay] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) g.set(x + ax, y + ay, C.YL);
  }
  blit(p, g);
}
