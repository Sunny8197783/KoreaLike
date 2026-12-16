// 노잣돈 투사체(진화 M7, feel.fx): 지전 종이돈과 같은 실루엣(긴 축 = 진행 방향, 펄럭임, 뒤끝 술) — 진화라서
// 가운데 큰 놋 엽전 + 흰 빛 윗가장자리 + 지나가는 흰 반짝 띠, 꼬리는 '엽전 꿰미'(끈에 꿴 작은 엽전 둘)와 흰 별 부스러기.
// 루프 8f @16fps. 피벗 = 탄 중심(판정 원 중심). 크기 사다리 r = 탄 판정 반경(px). 6색: hk + hw 넷 + bk.
import { clamp, TAU } from "../../vendor/pixelfx/src/core/index.js";
import { C, grid, outline, despeckle, blit, unrotate, perfect, evoBill, tinyCoin } from "./evo_nojatdon_lib.js";

const FPS = 16, N = 8;

export const meta = {
  name: "Nojatdon bill (evo M7)", desc: "Evolved paper money: the jijeon bill with one big brass coin, a white-hot top edge and sweeping glint, trailing a coin-string cord with two strung coins and white star flecks.",
  tags: ["nk2", "projectile", "weapon_white", "paper", "evolution", "loop"], size: [56, 56], origin: [28, 28], duration: N / FPS, loop: true, fps: FPS, bg: "dark",
  options: { r: 10, seed: 17 },
};

const R_OF = (r) => Math.ceil(r * 2.55) + 3;

export function frame(o) {
  const R = R_OF(o.r);
  return { size: [R * 2, R * 2], origin: [R, R] };
}

export function draw(p, t, o) {
  const th = o.angle || 0, r = o.r;
  unrotate(p);
  const f = Math.floor(t * FPS + 1e-6) % N, ph = (f / N) * TAU;
  const g = grid(R_OF(r));
  const dx = Math.cos(th), dy = Math.sin(th), nx = -dy, ny = dx;
  const hl = r * 0.84, hw = r * 0.54;
  const s = Math.cos(ph + 0.35 * Math.sin(ph));
  const wob = 0.26 * Math.sin(ph + 0.8);
  const bend = 1.5 * Math.sin(ph * 2 + 0.6) * (r / 10);
  const lift = Math.round(Math.sin(ph) * 0.8);
  const cx = nx * lift, cy = ny * lift;

  // ① 꼬리 끈 경로(엽전 꿰미): 뒤끝 가운데에서 진행 반대로, 너울이 앞에서 뒤로 흐른다
  const tail0 = hl - 0.5, tailL = r * 1.55;
  const at = (u) => {
    const d = tail0 + u * tailL, wv = Math.sin(u * 5.2 - ph) * (0.3 + 1.7 * u);
    return [cx - dx * d + nx * wv, cy - dy * d + ny * wv];
  };
  // ② 본체 + 꿴 엽전 둘(같은 격자에 그려 한 번에 외곽선)
  const body = grid(g.R);
  const glint = s > 0.45 ? clamp(((f + 1) % N) / (N * 0.5), 0, 1) : -1;
  const coinR = Math.max(2.6, hw - 1.25);
  evoBill(body, cx, cy, th + wob, hl, hw, s, bend, glint, clamp(r * 0.16, 1.5, 3), coinR);
  despeckle(body, [C.W, C.OUT]);
  for (let k = 0; k < body.c.length; k++) if (body.c[k]) g.c[k] = body.c[k];
  outline(g, C.OUT);
  // ③ 끈(1px, 외곽선 없음): 머리 흰 → 황백 → 황, 끝은 점선 매듭 + 꿴 엽전 둘(끈 위, 돌며 번쩍)
  const pts = [];
  for (let i = 0; i <= 48; i++) { const u = i / 48, [x, y] = at(u); pts.push([Math.floor(x), Math.floor(y), u]); }
  perfect(pts).forEach(([ix, iy, u], i) => {
    if (u > 0.86 && (i + f) % 2) return;
    g.under(ix, iy, u < 0.12 ? C.W : u < 0.5 ? C.YH : u < 0.8 ? C.YL : C.Y);
  });
  [0.36, 0.72].forEach((u, k) => {
    const [x, y] = at(u);
    const spin = [0, 0, 1, 2, 1, 0, 0, 0][(f + k * 3) % N];
    tinyCoin(g, x, y, spin, spin === 0 && (f + k * 3) % N === 0);
  });
  // ④ 흰 별 부스러기 둘: 꼬리 옆에서 생겨 뒤로 흘러가며 작아짐(+ → 점 → 없음), 위상 반 바퀴 엇갈림
  for (let k = 0; k < 2; k++) {
    const q = (f + k * 4) % N;
    if (q > 4) continue;
    const u = 0.15 + q * 0.17, side = (k ? -1 : 1) * (hw * 0.75 + q * 0.6);
    const [x0, y0] = at(u);
    const x = Math.floor(x0 + nx * side), y = Math.floor(y0 + ny * side);
    if (q <= 1) { g.under(x, y, C.W); g.under(x + 1, y, C.YH); g.under(x - 1, y, C.YH); g.under(x, y + 1, C.YH); g.under(x, y - 1, C.YH); }
    else if (q <= 3) g.under(x, y, q === 2 ? C.W : C.YH);
    else g.under(x, y, C.YL);
  }
  // ⑤ 앞 모서리 흰 번쩍(앞면일 때 2f 마다)
  if (s > 0.6 && f % 2 === 0) {
    const x = Math.floor(cx + dx * (hl - 1) - nx * (hw * s - 1)), y = Math.floor(cy + dy * (hl - 1) - ny * (hw * s - 1));
    if (g.get(x, y) && g.get(x, y) !== C.OUT) g.set(x, y, C.W);
  }
  blit(p, g);
}
