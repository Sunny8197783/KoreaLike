// 주사화전 꽂힘(진화, M7): 각궁 꽂힘(gakgung_hit)의 먹 테 십자 섬광을 이어받아, 불화살이 꿰뚫은 자리에서 불꽃이 앞으로 피어난다 — 16 방향.
// f0: 먹 테 황백 십자(화살 축으로 길게) + 3×3 흰 심 + 대각 금 빛살 = 맞은 순간
// f1~f3: 진행 방향 부채꼴(±62°)로 불 혀 다섯이 피어올라(먹 테, 흰 뿌리 → 금 → 주홍 → 적 끝) 길어지며 위로 휘고,
// f3~f7: 혀가 끊겨 불 덩이로 떠오르며 적 → 짙은 적으로 식는다. 불티 여섯이 앞으로 튀어 떨어지며 식는다.
// 피벗 = 맞은 점(적 몸 가운데). 6색: hk #1a1a1a · 짙은 적 #8c1f22 · 적 #c8322d · 주홍 #e4604f · 황 #e8b931 · 황백 #fff1b8.
import { hex, rand, lerp, ease, TAU } from "../../vendor/pixelfx/src/core/index.js";
import { dirOf } from "./evo_jusahwajeon_dirs.js";

const C = {
  OUT: hex("#1a1a1a"), RD: hex("#8c1f22"), R: hex("#c8322d"), RH: hex("#e4604f"), Y: hex("#e8b931"), W: hex("#fff1b8"),
};
const FPS = 24, N = 8, DIRS = 16;
const HALF = 30;

export const meta = {
  name: "Jusahwajeon hit (M7 evolution)",
  desc: "Fire-arrow pierce: ink-rimmed gold cross flash along the arrow axis, then five ink-rimmed flame tongues bloom forward in a fan, curl upward, break into rising flame blobs and cool, while embers spray forward and fall.",
  tags: ["nk2", "impact", "weapon_red", "arrow", "fire", "evolution", "one-shot"], size: [HALF * 2, HALF * 2], origin: [HALF, HALF],
  duration: N / FPS, loop: false, fps: FPS, bg: "dark", options: { seed: 5 },
};

const R = (x) => Math.round(x);
const key = (x, y) => x + "," + y;

export function draw(p, t, o) {
  p.place(p.tx, p.ty, false, 0);
  const f = Math.floor(t * FPS + 1e-6);
  if (f >= N) return;
  const d = dirOf(o.angle || 0);
  const a = (d * TAU) / DIRS, dx = Math.cos(a), dy = Math.sin(a), nx = -dy, ny = dx;
  const seed = o.seed;
  const cells = new Map();                       // 먹 테를 두를 덩어리
  const put = (x, y, c) => cells.set(key(R(x), R(y)), [R(x), R(y), c]);

  // ① 섬광: f0 큰 십자(축 앞 9 · 뒤 5 · 옆 6) + 3×3 심, f1 작은 십자
  if (f <= 1) {
    const la = f === 0 ? 9 : 4, lb = f === 0 ? 5 : 2, ln = f === 0 ? 6 : 3;
    for (let k = -lb; k <= la; k++) put(dx * k, dy * k, Math.abs(k) <= 1 || (f === 0 && k <= 6 && k >= -3) ? C.W : C.Y);
    for (let k = -ln; k <= ln; k++) put(nx * k, ny * k, Math.abs(k) <= (f === 0 ? 3 : 1) ? C.W : C.Y);
    if (f === 0) for (let y = -1; y <= 1; y++) for (let x = -1; x <= 1; x++) put(x, y, C.W);
  }

  // ② 불 혀: 진행 방향 부채꼴 다섯(가운데가 가장 길다). 길이는 f1 6 → f3 최대, 그 뒤 뿌리부터 끊겨 떠오른다.
  const NT = 3;
  const tongues = [];
  for (let i = 0; i < NT; i++) {
    const off = lerp(-0.9, 0.9, i / (NT - 1)) + (rand(seed, i, 1) - 0.5) * 0.1;
    const Lmax = i === 1 ? 16 : lerp(11, 12.5, rand(seed, i, 2));
    tongues.push({ off, Lmax, w: i === 1 ? 3.6 : 2.8 });
  }
  if (f >= 1 && f <= 4) {
    const grow = [0, 0.5, 0.85, 1, 0.9][f];
    const cut = [0, 0, 0, 0.25, 0.5][f];            // 뿌리 쪽이 끊기는 비율
    const lift = [0, 0, 1, 2, 3][f];
    for (const tg of tongues) {
      const sa = a + tg.off, cx = Math.cos(sa), cy = Math.sin(sa), px = -cy, py = cx;
      const L = tg.Lmax * grow, s0 = 2 + L * cut;
      for (let y = -HALF; y < HALF; y++) for (let x = -HALF; x < HALF; x++) {
        const s = x * cx + y * cy;
        if (s < s0 || s > L + 2) continue;
        const u = (s - 2) / Math.max(1, L);           // 0 뿌리 → 1 끝
        const y2 = y + lift * u * u;                   // 끝이 위로(화면 −y) 휜다
        const n2 = x * px + y2 * py;
        const wd = tg.w * Math.pow(Math.sin(Math.PI * Math.min(1, Math.max(0, u)) * 0.92 + 0.12), 0.8) * (1 - 0.35 * u);
        if (Math.abs(n2) > wd) continue;
        // 겹친 껍질(바깥 적 → 주홍 → 금 → 흰 심): 띠마다 같은 모양을 줄여 겹쳐서 안에 잡티가 없다. 프레임이 갈수록 안쪽 껍질부터 꺼진다.
        const e = Math.abs(n2) / Math.max(0.5, wd), cool = f - 1;
        const c = e < 0.42 && u < 0.5 - cool * 0.16 ? C.W : e < 0.66 && u < 0.74 - cool * 0.1 ? C.Y : e < 0.88 && u < 0.9 - cool * 0.05 ? C.RH : C.R;
        if (!cells.has(key(x, y))) put(x, y, c);
      }
    }
  }

  // ③ 불 덩이: 끊긴 혀 끝이 떠오르며 식는다(f4~f7). 위가 뾰족한 3×4 불꽃 → 2×3 → 2×2 로 줄고 주홍 → 적 → 짙은 적.
  if (f >= 4) {
    const k = (f - 4) / 3;
    for (let i = 0; i < NT; i++) {
      const tg = tongues[i];
      if (i !== 1 && f >= 7) continue;
      const sa = a + tg.off;
      const dist = tg.Lmax * lerp(0.75, 0.9, k);
      const bx = R(Math.cos(sa) * dist), by = R(Math.sin(sa) * dist - 3 - 5 * ease.outQuad(k));
      const top = k < 0.2 ? C.Y : k < 0.6 ? C.RH : C.R, mid = k < 0.6 ? C.RH : k < 0.9 ? C.R : C.RD, low = k < 0.6 ? C.R : C.RD;
      const big = i === 1 ? 1 : 0;
      if (f - big <= 4) {               // 3폭: 꼭지 1 · 몸 3×2 · 밑 1
        put(bx, by - 2, top); put(bx - 1, by - 1, mid); put(bx, by - 1, top); put(bx + 1, by - 1, mid);
        put(bx - 1, by, low); put(bx, by, mid); put(bx + 1, by, low); put(bx, by + 1, low);
      } else if (f - big <= 5) {        // 2폭
        put(bx, by - 1, top); put(bx, by, mid); put(bx + 1, by, low); put(bx, by + 1, low);
      } else { put(bx, by, mid); put(bx, by + 1, low); }
    }
  }

  // 덩어리 먹 테(f0~f5) — 회색 잡귀 위에서도 불 모양이 떨어져 보이게
  if (f <= 5) {
    for (const [x, y] of cells.values()) for (const [ex, ey] of [[1, 0], [-1, 0], [0, 1], [0, -1]])
      if (!cells.has(key(x + ex, y + ey))) p.px(x + ex, y + ey, C.OUT);
  }
  for (const [x, y, c] of cells.values()) p.px(x, y, c);

  // ④ 대각 금 빛살(f0~f1): 화살 축에서 ±45° 네 갈래 짧은 획
  if (f <= 1) {
    for (let k = 0; k < 4; k++) {
      const ra = a + Math.PI / 4 + (k * TAU) / 4, c0 = Math.cos(ra), s0 = Math.sin(ra);
      const r0 = f === 0 ? 4 : 6, r1 = f === 0 ? 7 : 9;
      p.line(c0 * r0, s0 * r0, c0 * r1, s0 * r1, f === 0 ? C.Y : C.RH);
    }
  }

  // ⑤ 불티: 진행 방향 ±70° 로 튀어 떨어지며 식는 2~3px 획 여섯(외톨이 점 없이 획인 채로 사라진다)
  const NS = 6;
  for (let i = 0; i < NS; i++) {
    const t0 = 1 + (i % 3 === 0 ? 0 : 1), last = t0 + 4 + (i % 2);
    if (f < t0 || f > last) continue;
    const k = (f - t0) / (last - t0);
    const off = lerp(-1.22, 1.22, (i + 0.5) / NS) + (rand(seed, i, 7) - 0.5) * 0.2;
    const sa = a + off;
    const far = lerp(17, 24, rand(seed, i, 8));
    const dist = lerp(7, far, ease.outQuad(k));
    const drop = 6 * k * k;
    const hx = Math.cos(sa) * dist, hy = Math.sin(sa) * dist + drop;
    const len = k < 0.5 ? 3 : 2;
    const tx = hx - Math.cos(sa) * (len - 0.4), ty = hy - Math.sin(sa) * (len - 0.4) - (k > 0.5 ? 0.8 : 0);
    const head = k < 0.25 ? C.W : k < 0.5 ? C.Y : k < 0.8 ? C.RH : C.R;
    const tailc = k < 0.25 ? C.Y : k < 0.5 ? C.RH : k < 0.8 ? C.R : C.RD;
    p.line(tx, ty, hx, hy, tailc);
    p.px(hx, hy, head);
  }
}
