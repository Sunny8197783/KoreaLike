// 넋꽃비 꽃잎 낙하(진화, M7): 넋전이 뿌린 넋꽃이 귀신 위로 '툭' — 하늘에서 금 테 두른 흰 빛줄기가 내리꽂히는 첫 프레임에
// 판정 원(반경 r) 전체가 흰·금 고리로 번쩍이고 가운데 종이꽃 봉오리가 하얗게 달아오른다 → 고리가 산호빛 종이꽃잎 화환으로 바뀌고
// 가운데 지화 모란이 활짝 피며, 위에서 꽃잎이 비처럼 원 안으로 내려앉는다 → 꽃잎이 바깥으로 살짝 날리며 뒤집히고 꽃이 꽃잎을 떨구며 진다.
// 넋전(백 종이 인형)의 진화: 같은 종이·붉은 점에 금 테와 꽃이 핀 꼴. 원샷 11f @16fps. 피벗 = 꽃잎 판정 원 중심(낙하 지점).
// 크기 사다리 r = 꽃잎 판정 반경(px) = petal_r × 32 × area_mult(도량 · 진화 단계 1.25). 6색: 먹 · 한지 · 백 2 · 금 · 꽃.
import { C, grid, outline, blit, unrotate, flower, petal, miniFlower, glint, ring, rand, TAU } from "./evo_neokkkotbi_lib.js";

const FPS = 16, N = 11;

export const meta = {
  name: "Neokkkotbi petal strike (M7 evo)",
  desc: "A gold-edged white shaft of light stabs down, the whole hit circle flashes white and gold, the ring turns into a garland of coral paper petals while a paper peony blooms in the middle and petals rain into the circle, then drift out, flip and fall away.",
  tags: ["nkb", "evolution", "weapon_white", "paper", "flower", "one-shot"], size: [96, 140], origin: [48, 88], duration: N / FPS, loop: false, fps: FPS, bg: "dark",
  options: { r: 40, seed: 77 },
};

const shaftH = (r) => Math.round(Math.min(92, 44 + r * 0.7));
const dims = (r) => {
  const w2 = Math.round(r) + 8, top = shaftH(r) + 4, bot = Math.round(r) + 10;
  return { w2, top, bot };
};

export function frame(o) {
  const { w2, top, bot } = dims(o.r);
  return { size: [w2 * 2, top + bot], origin: [w2, top] };
}

// 화환 꽃잎(고리 위): 프레임마다 [바깥 밀림, 아래 처짐, 크기]
const GAR = [null, [0, 0, 3], [0, 0, 3], [1, 0, 3], [1, 1, 3], [2, 2, 2], [3, 4, 2], [5, 6, 1], [5, 8, 1], [5, 10, 1]];  // f9: 여덟에 하나만 남고 f10 비움

export function draw(p, t, o) {
  unrotate(p);
  const f = Math.floor(t * FPS + 1e-6);
  if (f >= N) return;
  const r = o.r, seed = o.seed || 77;
  const H = shaftH(r);
  const { w2, top, bot } = dims(r);
  const g = grid(Math.max(w2, top, bot) + 2);       // 외곽선을 두르는 층
  const late = grid(Math.max(w2, top, bot) + 2);    // 외곽 없는 층(작은 꽃잎·반짝)
  const frad = r >= 58 ? 10 : r >= 44 ? 9 : 8;      // 가운데 꽃 반지름

  // ① 빛줄기(하늘에서 내리꽂힘): f0 5칸(금|백 3|금) · f1 3칸(금|백|금) 아래 ⅔ · f2 금 1칸 토막. 위 끝은 한 칸씩 가늘어진다.
  if (f <= 2) {
    const y0 = f === 0 ? -H : f === 1 ? -Math.round(H * 0.62) : -Math.round(H * 0.4);
    for (let y = y0; y <= -frad + 1; y++) {
      const k = y - y0;                                          // 위 끝에서 몇 칸
      if (f === 0) {
        const hw = k < 6 ? 0 : k < 14 ? 1 : 2;
        for (let x = -hw; x <= hw; x++) g.set(x, y, Math.abs(x) === hw && hw > 0 ? C.G : C.W);
      } else if (f === 1) {
        const hw = k < 6 ? 0 : 1;
        for (let x = -hw; x <= hw; x++) g.set(x, y, x === 0 ? C.W : C.G);
      } else if (Math.floor(k / 4) % 2 === 0) late.set(0, y, C.G);
    }
  }

  // ② 판정 원: f0 백 실선 2칸 + 안쪽 금 한 줄(안팎 먹 받침은 외곽선) = 꽃잎이 닿는 범위 전체
  if (f === 0) ring(g, 0, 0, r, -2.5, 0.5, (d) => (d > -1.5 ? C.W : C.G));
  else if (f <= 4) ring(g, 0, 0, r, f === 1 ? -1.5 : -0.5, 0.5, (d, a) => {
    if (f === 1) return d > -0.5 ? C.W : C.G;                   // f1: 백 + 금 두 줄(아직 뜨겁다)
    if (f === 2) return C.G;                                     // f2: 금 실선
    const k = Math.floor(((a + Math.PI) / TAU) * r * TAU);
    return (f === 3 ? k % 3 !== 2 : k % 4 === 0) ? C.G : 0;     // f3 점선 · f4 성긴 점(화환 실)
  });

  // ③ 꽃잎 화환: 고리 둘레 12px 마다 한 장(f1 큰 앞면) → 바깥·아래로 날리며 뒤집히고 작아진다. 사라짐은 개수로.
  const n = Math.max(12, Math.round((TAU * r) / 12));
  const gar = GAR[f];
  if (gar) {
    const [o0, d0, sz] = gar;
    for (let k = 0; k < n; k++) {
      if (f >= 6 && k % 2) continue;
      if (f >= 8 && k % 4) continue;
      if (f >= 9 && k % 8) continue;
      const a = (k / n) * TAU + (rand(seed, k, 3) - 0.5) * 0.1;
      const j = 0.7 + rand(seed, k, 4) * 0.6;
      const x = Math.cos(a) * (r + o0 * j) - 1 + (f >= 3 ? Math.round(Math.sin(f * 1.3 + k * 2.1)) : 0);
      const y = Math.sin(a) * (r + o0 * j) - 1 + d0 * j;
      if (k % 3 === 0 && f <= 5) miniFlower(g, x + 1, y + 1, f <= 3 ? 5 : f === 4 ? 4 : 3);   // 화환 마디: 작은 종이꽃
      else petal(sz >= 2 ? g : late, x, y, sz, k + f - 1, false);
    }
  }

  // ④ 꽃비: 원 안 여기저기로 꽃잎이 위에서 떨어져 내려앉는다(f0~7). 내려앉으면 옆으로 눕고 작아진다.
  const NR = Math.round(r / 5);                                // r40: 8 · r70: 14
  for (let i = 0; i < NR; i++) {
    const start = Math.floor(rand(seed, i, 7) * 3);             // f0..2 에 떠남
    const q = f - start;
    if (q < 0 || q > 5) continue;
    const ang = (i / NR) * TAU + rand(seed, i, 8) * 0.7, rr = (0.38 + 0.4 * rand(seed, i, 9)) * r;
    const lx = Math.cos(ang) * rr, ly = Math.sin(ang) * rr;
    const h0 = 20 + rand(seed, i, 10) * 20;                     // 떨어지기 시작하는 높이
    const land = Math.min(1, q / 3);
    const y = ly - h0 * (1 - land * land * (3 - 2 * land));
    const x = lx + (land < 1 ? Math.round(Math.sin(q * 1.7 + i) * 1.5) : 0);
    if (land < 1) petal(g, x, y, q === 0 ? 2 : 3, i + q, false);
    else if (q <= 5) petal(g, x, y, 2, 2, false);               // 내려앉음: 옆면
    else petal(late, x, y, 1, 3, false);
  }

  // ⑤ 가운데 넋꽃: f0 흰 봉오리(금 테) + 금 별 → f1 반쯤 핌 → f2~5 활짝(천천히 돈다) → f6~8 꽃잎을 떨구며 오그라듦
  const fl = [
    { rad: frad - 3, open: 0, hot: true }, { rad: frad - 1, open: 0.6 }, { rad: frad, open: 1 }, { rad: frad, open: 1 },
    { rad: frad, open: 1 }, { rad: frad, open: 1 }, { rad: frad - 2, open: 1 }, { rad: frad - 4, open: 0.8 }, { rad: 2.2, open: 0.3 },
  ][f];
  if (fl) flower(g, 0, -1, fl.rad, { spin: 0.12 * f, hot: fl.hot, open: fl.open });
  if (f === 0) {                                                 // 착지 번쩍: 꽃 양옆 금 별 팔
    for (let x = frad - 2; x <= frad + 5; x++) { late.set(x, -1, x > frad + 2 ? C.G : C.W); late.set(-x, -1, x > frad + 2 ? C.G : C.W); }
  }
  // 꽃이 지며 떨군 꽃잎(f6~9): 가운데에서 바깥으로 흩어진다
  if (f >= 6 && f <= 9) {
    for (let i = 0; i < 6; i++) {
      const a = (i / 6) * TAU + 0.4, q = f - 5;
      const d = frad - 2 + q * 3.5;
      petal(q <= 2 ? g : late, Math.cos(a) * d - 1, Math.sin(a) * d * 0.8 - 2 + q, q <= 2 ? 2 : q === 3 ? 1 : 0, i + q, false);
    }
  }
  outline(g, C.OUT);

  // 금 반짝: f2~7 원 안 몇 군데(꽃비 = 빛나는 진화)
  if (f >= 2 && f <= 8) {
    for (let i = 0; i < 5; i++) {
      if ((f + i) % 3) continue;
      const a = rand(seed, i, 12) * TAU, d = r * (0.45 + 0.4 * rand(seed, i, 13));
      glint(late, Math.cos(a) * d, Math.sin(a) * d - 2, f >= 6);
    }
  }
  blit(p, g);
  blit(p, late);
}
