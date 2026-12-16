// 노잣돈 연쇄 해원(진화 M7, fx_chain): 해원된 귀신(a)에서 3u 안 다른 귀신(b)으로 '엽전 꿰미'가 팽팽히 이어진다.
// 0f 흰 빛줄(a→b 전체, b 에 흰 별) = 누가 이어졌는지 한눈에 → 1~2f 빛줄이 금 끈으로 식으며 작은 엽전들이 a 에서 b 로 꿰어지고,
// b 에 흰 엽전 번쩍 + 해원 고리 → 3~5f 끈이 출렁, 엽전이 차례로 반짝, b 의 엽전이 돌며 떠오름 → 6~9f 끈이 a 쪽부터 풀려 사라지고 엽전이 처지며 깜빡.
// 원샷 10f @20fps. 16방향(a→b = 오른쪽 기준). 피벗 = a·b 가운데. 길이 사다리 len = |b − a|(px). 6색: hk + hw 넷 + bk.
import { lerp } from "../../vendor/pixelfx/src/core/index.js";
import { C, grid, outline, blit, unrotate, perfect, tinyCoin, coin, twinkle } from "./evo_nojatdon_lib.js";

const FPS = 20, N = 10;

export const meta = {
  name: "Nojatdon chain (evo M7)", desc: "Chain release: a white link flashes from the released ghost to the next one, cools into a taut gold coin-string with coins threading out to the target, a white coin and release ring pop at the target, the string ripples, coins glint in turn, then the string unravels from the source end.",
  tags: ["nk2", "chain", "weapon_white", "paper", "evolution", "one-shot"], size: [80, 80], origin: [40, 40], duration: N / FPS, loop: false, fps: FPS, bg: "dark",
  options: { len: 46, seed: 3 },
};

const R_OF = (len) => Math.ceil(len / 2) + 15;

export function frame(o) {
  const R = R_OF(o.len);
  return { size: [R * 2, R * 2], origin: [R, R] };
}

function lineCells(ax, ay, bx, by, fn) {
  const n = Math.max(1, Math.ceil(Math.max(Math.abs(bx - ax), Math.abs(by - ay)) * 2));
  const pts = [];
  for (let i = 0; i <= n; i++) { const s = i / n, [x, y] = fn(s); pts.push([Math.floor(x), Math.floor(y), s]); }
  return perfect(pts);
}

export function draw(p, t, o) {
  const th = o.angle || 0, L = o.len;
  unrotate(p);
  const f = Math.floor(t * FPS + 1e-6);
  if (f >= N) return;
  const R = R_OF(L);
  const g = grid(R);
  const dx = Math.cos(th), dy = Math.sin(th), nx = -dy, ny = dx;
  const ax = -dx * L / 2, ay = -dy * L / 2, bx = dx * L / 2, by = dy * L / 2;
  const steep = Math.abs(dy) > Math.abs(dx);
  const shx = steep ? 1 : 0, shy = steep ? 0 : 1;            // 끈 그늘(YM) 한 칸: 눕힌 줄은 아래, 선 줄은 오른쪽

  // 끈 경로: 아래로 처짐(1~5f) + 출렁(3~5f)
  const sag = f === 0 ? 0 : Math.min(3.5, L * 0.05) * (f <= 1 ? 0.5 : f <= 5 ? 1 : 1 + (f - 5) * 0.35);
  const wav = f >= 3 && f <= 6 ? 1.0 : 0;
  const path = (s) => {
    const bow = Math.sin(Math.PI * s);
    const wv = wav * Math.sin(s * Math.PI * 3 - (f - 3) * 1.8) * bow;
    return [lerp(ax, bx, s) + nx * wv, lerp(ay, by, s) + ny * wv + sag * bow];
  };
  const cells = lineCells(ax, ay, bx, by, path);
  const nC = Math.max(1, Math.round(L / 11) - 1);
  const coinS = Array.from({ length: nC }, (_, k) => (k + 1) / (nC + 1));

  // ① b 의 엽전(외곽선 있음): 1f 흰 번쩍 → 떠오르며 돈다 → 6f 끝
  if (f >= 1 && f <= 6) {
    const lift = [0, 0, 1, 3, 5, 7, 8][f], cs = [1, 1, 1, 0.5, 0.25, 0.6, 1][f], rad = [0, 4.4, 4, 3.8, 3.8, 3.5, 3][f];
    coin(g, bx, by - lift - 1, rad, cs, f === 1);
    outline(g, C.OUT);
  }

  if (f === 0) {
    // ② 뜨거운 첫 프레임: 흰 빛줄 2px(흰 심 + 황백 곁) a→b 전체
    for (const [ix, iy] of cells) { g.set(ix, iy, C.W); g.under(ix + shx, iy + shy, C.YH); g.under(ix - shx, iy - shy, C.YL); }
    twinkle(g, bx, by, 4, false);
    for (let i = 1; i <= 2; i++) for (const [qx, qy] of [[1, 1], [-1, 1], [1, -1], [-1, -1]]) g.set(Math.floor(bx) + qx * i, Math.floor(by) + qy * i, i === 1 ? C.YH : C.YL);
    twinkle(g, ax, ay, 2, false);
    blit(p, g);
    return;
  }

  // ③ 금 끈: 1f 는 a 에서 b 까지 60% 만 식고 나머지는 흰 빛, 6f 부터 a 쪽부터 풀린다
  const cool = f === 1 ? 0.6 : 1.01;
  const gone = f >= 6 ? (f - 5) * 0.25 : -1;
  cells.forEach(([ix, iy, s], i) => {
    if (s < gone) return;
    if (f >= 6 && s < gone + 0.25 && (i + f) % 2) return;     // 풀리는 앞머리는 점선
    const hot = s > cool;
    const glide = f >= 2 && f <= 5 && Math.abs(s - (f - 2) / 3) < 0.06;   // 흰 빛 한 점이 끈을 타고 a→b
    g.under(ix, iy, hot || glide ? C.W : f >= 7 ? C.Y : C.YL);
    g.under(ix + shx, iy + shy, hot ? C.YH : C.YM);
  });

  // ④ 꿴 엽전: a 에서 b 로 차례로 꿰어지고(1f 앞 절반), 3~5f 차례로 흰 반짝, 6f 부터 처지며 깜빡이다 사라진다
  coinS.forEach((s, k) => {
    if (f === 1 && s > 0.55) return;
    if (s < gone) return;
    if (f >= 7 && (f + k) % 2) return;
    let [x, y] = path(s);
    if (f >= 6) y += (f - 5) * 0.8;
    const cs = f <= 2 ? 1 : [1, 0.55, 0.2, 0.55][(f + k) % 4];
    const lit = f === 1 || (f >= 3 && f <= 5 && k === Math.floor(((f - 3) / 3) * nC));
    // 5px 둥근 엽전(가운데 1px 구멍), 픽셀 가운데에 놓아 구멍이 한 칸이 되게
    coin(g, Math.floor(x) + 0.5, Math.floor(y) + 0.5, 2.4, cs, lit, 0.3);
  });

  // ⑤ b 의 해원 고리(1~4f): 바닥 쪽으로 납작, 흰 → 황백 → 점선
  if (f >= 1 && f <= 4) {
    const rad = [0, 5, 8, 10.5, 12.5][f], col = [0, C.W, C.YH, C.YL, C.Y][f];
    for (let iy = Math.floor(by) - 14; iy <= by + 14; iy++) for (let ix = Math.floor(bx) - 14; ix <= bx + 14; ix++) {
      const x = ix + 0.5 - bx, y = (iy + 0.5 - by) / 0.75, rr = Math.hypot(x, y);
      if (Math.abs(rr - rad) > 0.55) continue;
      if (f >= 3 && Math.floor((Math.atan2(y, x) + Math.PI) * rad / 2) % 2 === 0) continue;
      g.under(ix, iy, col);
    }
  }
  // ⑥ 반짝: a 는 1f 작은 별, b 는 엽전 사라진 뒤(7~8f) 위로
  if (f === 1) twinkle(g, ax, ay, 1, false);
  if (f === 7) twinkle(g, bx, by - 10, 2, false);
  if (f === 8) twinkle(g, bx, by - 11, 1, false);
  blit(p, g);
}
